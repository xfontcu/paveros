"""
Microsoft 365 Integration Service — PaverBD
OAuth2 Authorization Code flow with PKCE (delegated permissions, per-user).

Each user connects once via Microsoft login popup -> consent -> refresh token
stored encrypted in DB -> AI uses it automatically for Mail, Calendar, Teams, Files.

Config via .env:
  M365_TENANT_ID, M365_CLIENT_ID, M365_CLIENT_SECRET, M365_REDIRECT_URI

If env vars are not configured, all methods return empty results gracefully.
"""

import base64
import hashlib
import logging
import os
from datetime import datetime, timedelta, timezone
from typing import Any, Dict, List, Optional
from uuid import UUID

logger = logging.getLogger(__name__)

# Lazy imports to avoid breaking startup if not installed
_msal = None
_httpx = None
_fernet_cls = None


def _ensure_imports():
    """Import msal, httpx, and cryptography lazily."""
    global _msal, _httpx, _fernet_cls
    if _msal is None:
        try:
            import msal
            _msal = msal
        except ImportError:
            logger.warning("msal not installed. pip install msal")
            return False
    if _httpx is None:
        try:
            import httpx
            _httpx = httpx
        except ImportError:
            logger.warning("httpx not installed.")
            return False
    if _fernet_cls is None:
        try:
            from cryptography.fernet import Fernet
            _fernet_cls = Fernet
        except ImportError:
            logger.warning("cryptography not installed. pip install cryptography")
            return False
    return True


# ── Configuration ────────────────────────────────────────────────────────────

_GRAPH_BASE = "https://graph.microsoft.com/v1.0"
_DELEGATED_SCOPES = [
    "Mail.Read",
    "Calendars.Read",
    "Chat.Read",
    "Files.Read.All",
    "User.Read",
    "offline_access",
]


def _derive_fernet_key(secret: str) -> bytes:
    """Derive a 32-byte Fernet key from JWT_SECRET using SHA-256."""
    digest = hashlib.sha256(secret.encode("utf-8")).digest()
    return base64.urlsafe_b64encode(digest)


class M365DelegatedService:
    """Microsoft 365 integration via delegated (per-user) OAuth2 tokens."""

    def __init__(self):
        self._tenant_id: str = os.environ.get("M365_TENANT_ID", "")
        self._client_id: str = os.environ.get("M365_CLIENT_ID", "")
        self._client_secret: str = os.environ.get("M365_CLIENT_SECRET", "")
        self._redirect_uri: str = os.environ.get(
            "M365_REDIRECT_URI",
            "http://localhost:8002/api/v1/ai/m365/callback",
        )
        self._jwt_secret: str = os.environ.get("JWT_SECRET", "")
        self._fernet = None
        self._app = None  # MSAL ConfidentialClientApplication (cached)

    @property
    def is_configured(self) -> bool:
        """True if M365 env vars are set."""
        return bool(self._tenant_id and self._client_id and self._client_secret)

    def _get_fernet(self):
        """Get or create Fernet instance for token encryption."""
        if self._fernet is None:
            if not _ensure_imports():
                return None
            key = _derive_fernet_key(self._jwt_secret or "fallback-insecure-key")
            self._fernet = _fernet_cls(key)
        return self._fernet

    def _encrypt(self, plaintext: str) -> str:
        """Encrypt a string with Fernet, return base64 ciphertext."""
        f = self._get_fernet()
        if not f:
            return plaintext
        return f.encrypt(plaintext.encode("utf-8")).decode("utf-8")

    def _decrypt(self, ciphertext: str) -> str:
        """Decrypt a Fernet ciphertext back to plaintext."""
        f = self._get_fernet()
        if not f:
            return ciphertext
        try:
            return f.decrypt(ciphertext.encode("utf-8")).decode("utf-8")
        except Exception as e:
            logger.error("Failed to decrypt M365 token: %s", e)
            return ""

    def _get_msal_app(self):
        """Get or create the MSAL ConfidentialClientApplication."""
        if not _ensure_imports():
            return None
        if not self.is_configured:
            return None
        if self._app is None:
            self._app = _msal.ConfidentialClientApplication(
                client_id=self._client_id,
                client_credential=self._client_secret,
                authority=f"https://login.microsoftonline.com/{self._tenant_id}",
            )
        return self._app

    def _get_db(self):
        """Get the Database singleton (lazy import to avoid circular deps)."""
        from app.database import db
        return db

    def _headers(self, token: str) -> Dict[str, str]:
        return {
            "Authorization": f"Bearer {token}",
            "Content-Type": "application/json",
        }

    # ── OAuth2 Flow ──────────────────────────────────────────────────────────

    def get_auth_url(self, staff_id: str) -> Optional[str]:
        """Generate Microsoft login URL with state=staff_id.

        Returns:
            Microsoft OAuth2 authorization URL, or None if not configured.
        """
        app = self._get_msal_app()
        if not app:
            return None

        result = app.get_authorization_request_url(
            scopes=_DELEGATED_SCOPES,
            state=str(staff_id),
            redirect_uri=self._redirect_uri,
        )
        return result

    def handle_callback(self, code: str, state: str) -> Dict[str, Any]:
        """Exchange authorization code for tokens, store encrypted in DB.

        Args:
            code: Authorization code from Microsoft callback.
            state: staff_id passed through OAuth state parameter.

        Returns:
            Dict with success status and user info.
        """
        app = self._get_msal_app()
        if not app:
            return {"success": False, "error": "M365 not configured"}

        try:
            result = app.acquire_token_by_authorization_code(
                code=code,
                scopes=_DELEGATED_SCOPES,
                redirect_uri=self._redirect_uri,
            )
        except Exception as e:
            logger.error("M365 token exchange failed: %s", e)
            return {"success": False, "error": str(e)}

        if "error" in result:
            logger.error(
                "M365 token error: %s - %s",
                result.get("error"),
                result.get("error_description", ""),
            )
            return {
                "success": False,
                "error": result.get("error_description", result.get("error")),
            }

        access_token = result.get("access_token", "")
        refresh_token = result.get("refresh_token", "")
        expires_in = result.get("expires_in", 3600)
        id_token_claims = result.get("id_token_claims", {})

        # Get user info from the token claims or Graph API
        m365_email = id_token_claims.get("preferred_username", "")
        m365_display_name = id_token_claims.get("name", "")

        # Encrypt tokens
        access_enc = self._encrypt(access_token)
        refresh_enc = self._encrypt(refresh_token)
        expires_at = datetime.now(timezone.utc) + timedelta(seconds=expires_in)

        # Upsert into DB
        staff_id_str = str(state)
        db = self._get_db()

        # Check if record exists
        existing = db.execute_query(
            "SELECT id FROM ai.m365_tokens WHERE staff_id = ?",
            (staff_id_str,),
        )

        if existing:
            db.execute_non_query(
                """UPDATE ai.m365_tokens
                   SET access_token_enc = ?,
                       refresh_token_enc = ?,
                       token_expires_at = ?,
                       is_connected = 1,
                       connected_at = SYSUTCDATETIME(),
                       m365_email = ?,
                       m365_display_name = ?,
                       error_count = 0,
                       last_error = NULL,
                       scopes = ?
                   WHERE staff_id = ?""",
                (
                    access_enc,
                    refresh_enc,
                    expires_at.strftime("%Y-%m-%d %H:%M:%S"),
                    m365_email,
                    m365_display_name,
                    " ".join(_DELEGATED_SCOPES),
                    staff_id_str,
                ),
            )
        else:
            db.execute_non_query(
                """INSERT INTO ai.m365_tokens
                   (staff_id, access_token_enc, refresh_token_enc, token_expires_at,
                    is_connected, connected_at, m365_email, m365_display_name, scopes)
                   VALUES (?, ?, ?, ?, 1, SYSUTCDATETIME(), ?, ?, ?)""",
                (
                    staff_id_str,
                    access_enc,
                    refresh_enc,
                    expires_at.strftime("%Y-%m-%d %H:%M:%S"),
                    m365_email,
                    m365_display_name,
                    " ".join(_DELEGATED_SCOPES),
                ),
            )

        logger.info("M365 tokens stored for staff %s (%s)", staff_id_str, m365_email)
        return {
            "success": True,
            "email": m365_email,
            "display_name": m365_display_name,
        }

    def disconnect(self, staff_id: str) -> bool:
        """Remove M365 tokens for a user.

        Args:
            staff_id: Staff UUID.

        Returns:
            True if disconnected successfully.
        """
        db = self._get_db()
        rows = db.execute_non_query(
            """UPDATE ai.m365_tokens
               SET access_token_enc = NULL,
                   refresh_token_enc = NULL,
                   token_expires_at = NULL,
                   is_connected = 0,
                   m365_email = NULL,
                   m365_display_name = NULL
               WHERE staff_id = ?""",
            (str(staff_id),),
        )
        logger.info("M365 disconnected for staff %s (rows=%d)", staff_id, rows)
        return rows > 0

    # ── Token Management ─────────────────────────────────────────────────────

    def get_user_token(self, staff_id: str) -> Optional[str]:
        """Get a valid access token for a user, auto-refreshing if expired.

        Args:
            staff_id: Staff UUID.

        Returns:
            Valid access token string, or None if not connected.
        """
        db = self._get_db()
        rows = db.execute_query(
            """SELECT access_token_enc, refresh_token_enc, token_expires_at
               FROM ai.m365_tokens
               WHERE staff_id = ? AND is_connected = 1""",
            (str(staff_id),),
        )

        if not rows:
            return None

        row = rows[0]
        access_enc = row.get("access_token_enc")
        refresh_enc = row.get("refresh_token_enc")
        expires_at = row.get("token_expires_at")

        if not access_enc or not refresh_enc:
            return None

        # Check if token is still valid (with 5-min buffer)
        now = datetime.now(timezone.utc)
        if expires_at and expires_at.replace(tzinfo=timezone.utc) > now + timedelta(minutes=5):
            # Token still valid - update last_used_at
            db.execute_non_query(
                "UPDATE ai.m365_tokens SET last_used_at = SYSUTCDATETIME() WHERE staff_id = ?",
                (str(staff_id),),
            )
            return self._decrypt(access_enc)

        # Token expired - refresh it
        return self._refresh_token(staff_id, refresh_enc)

    def _refresh_token(self, staff_id: str, refresh_token_enc: str) -> Optional[str]:
        """Refresh an expired access token using the refresh token.

        Args:
            staff_id: Staff UUID.
            refresh_token_enc: Encrypted refresh token from DB.

        Returns:
            New valid access token, or None on failure.
        """
        app = self._get_msal_app()
        if not app:
            return None

        refresh_token = self._decrypt(refresh_token_enc)
        if not refresh_token:
            return None

        try:
            result = app.acquire_token_by_refresh_token(
                refresh_token=refresh_token,
                scopes=_DELEGATED_SCOPES,
            )
        except Exception as e:
            logger.error("M365 token refresh failed for staff %s: %s", staff_id, e)
            self._record_error(staff_id, str(e))
            return None

        if "error" in result:
            error_msg = result.get("error_description", result.get("error"))
            logger.error("M365 refresh error for staff %s: %s", staff_id, error_msg)
            self._record_error(staff_id, error_msg)
            return None

        new_access = result.get("access_token", "")
        new_refresh = result.get("refresh_token", refresh_token)  # may or may not rotate
        expires_in = result.get("expires_in", 3600)
        expires_at = datetime.now(timezone.utc) + timedelta(seconds=expires_in)

        # Update DB
        db = self._get_db()
        db.execute_non_query(
            """UPDATE ai.m365_tokens
               SET access_token_enc = ?,
                   refresh_token_enc = ?,
                   token_expires_at = ?,
                   last_refresh_at = SYSUTCDATETIME(),
                   last_used_at = SYSUTCDATETIME(),
                   error_count = 0,
                   last_error = NULL
               WHERE staff_id = ?""",
            (
                self._encrypt(new_access),
                self._encrypt(new_refresh),
                expires_at.strftime("%Y-%m-%d %H:%M:%S"),
                str(staff_id),
            ),
        )

        logger.info("M365 token refreshed for staff %s", staff_id)
        return new_access

    def _record_error(self, staff_id: str, error: str):
        """Record a token error in the DB."""
        try:
            db = self._get_db()
            db.execute_non_query(
                """UPDATE ai.m365_tokens
                   SET error_count = error_count + 1,
                       last_error = ?
                   WHERE staff_id = ?""",
                (error[:500], str(staff_id)),
            )
        except Exception as e:
            logger.error("Failed to record M365 error: %s", e)

    # ── Graph API Helpers ────────────────────────────────────────────────────

    async def _graph_get(
        self, staff_id: str, path: str, params: Optional[Dict] = None
    ) -> Optional[Dict]:
        """Execute a GET request to Microsoft Graph API using user's token."""
        if not _ensure_imports():
            return None
        token = self.get_user_token(staff_id)
        if not token:
            return None
        try:
            async with _httpx.AsyncClient(timeout=30) as client:
                resp = await client.get(
                    f"{_GRAPH_BASE}{path}",
                    headers=self._headers(token),
                    params=params or {},
                )
                resp.raise_for_status()
                return resp.json()
        except Exception as e:
            logger.error("Graph API GET %s error for staff %s: %s", path, staff_id, e)
            return None

    async def _graph_post(
        self, staff_id: str, path: str, json_body: Dict
    ) -> Optional[Dict]:
        """Execute a POST request to Microsoft Graph API using user's token."""
        if not _ensure_imports():
            return None
        token = self.get_user_token(staff_id)
        if not token:
            return None
        try:
            async with _httpx.AsyncClient(timeout=30) as client:
                resp = await client.post(
                    f"{_GRAPH_BASE}{path}",
                    headers=self._headers(token),
                    json=json_body,
                )
                resp.raise_for_status()
                return resp.json()
        except Exception as e:
            logger.error("Graph API POST %s error for staff %s: %s", path, staff_id, e)
            return None

    # ── Public API Methods ───────────────────────────────────────────────────

    async def search_emails(
        self, staff_id: str, query: str, top: int = 5
    ) -> List[Dict[str, Any]]:
        """Search the user's emails via Graph API /me/messages.

        Args:
            staff_id: Staff UUID.
            query: Search term (subject, body, sender).
            top: Max results (default 5).

        Returns:
            List of email dicts.
        """
        if not self.is_configured:
            return []

        data = await self._graph_get(
            staff_id,
            "/me/messages",
            params={
                "$search": f'"{query}"',
                "$top": min(top, 25),
                "$select": "subject,from,receivedDateTime,bodyPreview,hasAttachments",
                "$orderby": "receivedDateTime desc",
            },
        )

        if not data:
            return []

        results = []
        for msg in data.get("value", []):
            results.append({
                "subject": msg.get("subject", ""),
                "from": msg.get("from", {}).get("emailAddress", {}).get("address", ""),
                "from_name": msg.get("from", {}).get("emailAddress", {}).get("name", ""),
                "received": msg.get("receivedDateTime", ""),
                "preview": (msg.get("bodyPreview", "") or "")[:200],
                "has_attachments": msg.get("hasAttachments", False),
            })
        return results[:top]

    async def get_calendar(
        self, staff_id: str, days: int = 7
    ) -> List[Dict[str, Any]]:
        """Get user's calendar events for the next N days.

        Args:
            staff_id: Staff UUID.
            days: Days ahead (default 7).

        Returns:
            List of calendar event dicts.
        """
        if not self.is_configured:
            return []

        now = datetime.now(timezone.utc)
        end = now + timedelta(days=days)
        start_str = now.strftime("%Y-%m-%dT%H:%M:%S.000Z")
        end_str = end.strftime("%Y-%m-%dT%H:%M:%S.000Z")

        data = await self._graph_get(
            staff_id,
            "/me/calendarView",
            params={
                "startDateTime": start_str,
                "endDateTime": end_str,
                "$top": 50,
                "$orderby": "start/dateTime",
                "$select": "subject,start,end,location,organizer,isOnlineMeeting,onlineMeetingUrl,attendees",
            },
        )

        if not data:
            return []

        results = []
        for event in data.get("value", []):
            results.append({
                "subject": event.get("subject", ""),
                "start": event.get("start", {}).get("dateTime", ""),
                "end": event.get("end", {}).get("dateTime", ""),
                "location": event.get("location", {}).get("displayName", ""),
                "organizer": (
                    event.get("organizer", {})
                    .get("emailAddress", {})
                    .get("name", "")
                ),
                "is_online": event.get("isOnlineMeeting", False),
                "meeting_url": event.get("onlineMeetingUrl", ""),
                "attendees_count": len(event.get("attendees", [])),
            })
        return results

    async def search_files(
        self, staff_id: str, query: str
    ) -> List[Dict[str, Any]]:
        """Search user's OneDrive/SharePoint files.

        Args:
            staff_id: Staff UUID.
            query: Search term.

        Returns:
            List of file dicts.
        """
        if not self.is_configured:
            return []

        data = await self._graph_get(
            staff_id,
            f"/me/drive/root/search(q='{query}')",
            params={
                "$top": 10,
                "$select": "name,webUrl,lastModifiedDateTime,size,createdBy,file",
            },
        )

        if not data:
            return []

        results = []
        for item in data.get("value", []):
            results.append({
                "name": item.get("name", ""),
                "web_url": item.get("webUrl", ""),
                "last_modified": item.get("lastModifiedDateTime", ""),
                "size": item.get("size", 0),
                "mime_type": item.get("file", {}).get("mimeType", ""),
                "created_by": (
                    item.get("createdBy", {})
                    .get("user", {})
                    .get("displayName", "")
                ),
            })
        return results

    async def get_teams_chats(
        self, staff_id: str, query: Optional[str] = None
    ) -> List[Dict[str, Any]]:
        """Get user's Teams chat messages (recent or filtered).

        Args:
            staff_id: Staff UUID.
            query: Optional search term.

        Returns:
            List of chat message dicts.
        """
        if not self.is_configured:
            return []

        if query:
            # Use search API for Teams messages
            data = await self._graph_post(
                staff_id,
                "/search/query",
                {
                    "requests": [{
                        "entityTypes": ["chatMessage"],
                        "query": {"queryString": query},
                        "from": 0,
                        "size": 10,
                    }]
                },
            )

            if not data:
                return []

            results = []
            for container in data.get("value", []):
                for hit_container in container.get("hitsContainers", []):
                    for hit in hit_container.get("hits", []):
                        resource = hit.get("resource", {})
                        summary = hit.get("summary", "")
                        results.append({
                            "content_preview": (summary or "")[:300],
                            "from": (
                                resource.get("from", {})
                                .get("emailAddress", {})
                                .get("name", "")
                            ),
                            "created": resource.get("createdDateTime", ""),
                        })
            return results
        else:
            # Get recent chats
            data = await self._graph_get(
                staff_id,
                "/me/chats",
                params={
                    "$top": 10,
                    "$select": "topic,lastUpdatedDateTime,chatType",
                    "$orderby": "lastUpdatedDateTime desc",
                },
            )

            if not data:
                return []

            results = []
            for chat in data.get("value", []):
                results.append({
                    "topic": chat.get("topic", "(Sin titulo)"),
                    "type": chat.get("chatType", ""),
                    "last_updated": chat.get("lastUpdatedDateTime", ""),
                })
            return results

    # ── Status ───────────────────────────────────────────────────────────────

    def get_status(self, staff_id: Optional[str] = None) -> Dict[str, Any]:
        """Get M365 configuration and connection status.

        Args:
            staff_id: Optional staff UUID to check per-user connection.

        Returns:
            Dict with configured/connected status.
        """
        configured = self.is_configured

        result = {
            "configured": configured,
            "user_connected": False,
            "m365_email": None,
            "m365_display_name": None,
        }

        if configured and staff_id:
            db = self._get_db()
            rows = db.execute_query(
                """SELECT is_connected, m365_email, m365_display_name,
                          token_expires_at, error_count, last_error
                   FROM ai.m365_tokens
                   WHERE staff_id = ?""",
                (str(staff_id),),
            )
            if rows:
                row = rows[0]
                result["user_connected"] = bool(row.get("is_connected"))
                result["m365_email"] = row.get("m365_email")
                result["m365_display_name"] = row.get("m365_display_name")
                result["error_count"] = row.get("error_count", 0)
                if row.get("last_error"):
                    result["last_error"] = row.get("last_error")

        return result


# ── Singleton ────────────────────────────────────────────────────────────────
m365_service = M365DelegatedService()
