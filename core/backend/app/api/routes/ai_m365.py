"""
AI Microsoft 365 Integration Router — PaverBD
OAuth2 delegated permissions (per-user authorization).

Endpoints:
  GET  /ai/m365/status        — Config status + user connection status
  GET  /ai/m365/connect       — Returns Microsoft auth URL for popup
  GET  /ai/m365/callback      — OAuth callback (exchanges code, stores tokens, closes popup)
  POST /ai/m365/disconnect    — Removes user's M365 tokens
  GET  /ai/m365/search-emails — Search user's emails
  GET  /ai/m365/calendar      — User's calendar events
  GET  /ai/m365/search-docs   — Search user's OneDrive/SharePoint files
"""
import logging
from typing import Optional

from fastapi import APIRouter, Depends, HTTPException, Query, Request
from fastapi.responses import HTMLResponse

from app.api.dependencies import get_current_user, require_security_level
from app.services.m365_service import m365_service
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)

router = APIRouter()


# ── GET /m365/status ─────────────────────────────────────────────────────────

@router.get("/m365/status")
@catch_api_errors
async def m365_status(current_user: dict = Depends(get_current_user)):
    """M365 configuration and per-user connection status."""
    staff_id = current_user.get("staff_id")
    return m365_service.get_status(staff_id=staff_id)


# ── GET /m365/connect ────────────────────────────────────────────────────────

@router.get("/m365/connect")
@catch_api_errors
async def m365_connect(current_user: dict = Depends(get_current_user)):
    """Returns the Microsoft OAuth2 authorization URL.
    Frontend opens this URL in a popup window."""
    if not m365_service.is_configured:
        return {
            "configured": False,
            "auth_url": None,
            "message": "M365 integration not configured. Contact administrator.",
        }

    staff_id = current_user.get("staff_id")
    auth_url = m365_service.get_auth_url(staff_id)

    if not auth_url:
        raise HTTPException(
            status_code=500,
            detail="No se pudo generar la URL de autorizacion M365",
        )

    return {"auth_url": auth_url}


# ── GET /m365/callback ───────────────────────────────────────────────────────

@router.get("/m365/callback", response_class=HTMLResponse)
@catch_api_errors
async def m365_callback(
    request: Request,
    code: str = Query(None),
    state: str = Query(None),
    error: str = Query(None),
    error_description: str = Query(None),
):
    """OAuth2 callback from Microsoft. Exchanges code for tokens.
    Returns HTML that shows status and auto-closes the popup."""

    if error:
        logger.warning("M365 OAuth error: %s - %s", error, error_description)
        return HTMLResponse(content=f"""<!DOCTYPE html>
<html><head><title>PaverBD - M365</title>
<style>
  body {{ font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif;
         background: #0f172a; color: #f1f5f9; display: flex; align-items: center;
         justify-content: center; height: 100vh; margin: 0; }}
  .card {{ background: #1e293b; border: 1px solid #991b1b; border-radius: 12px;
           padding: 2rem; text-align: center; max-width: 400px; }}
  h2 {{ color: #fbbf24; margin-bottom: 0.5rem; }}
  p {{ color: #94a3b8; font-size: 0.875rem; }}
  .error {{ color: #f87171; font-size: 0.75rem; margin-top: 1rem; }}
</style></head>
<body><div class="card">
  <h2>Error de conexion</h2>
  <p>{error_description or error}</p>
  <p class="error">Esta ventana se cerrara automaticamente...</p>
</div>
<script>setTimeout(function(){{ window.close(); }}, 4000);</script>
</body></html>""", status_code=200)

    if not code or not state:
        return HTMLResponse(content="""<!DOCTYPE html>
<html><head><title>PaverBD - M365</title>
<style>
  body { font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif;
         background: #0f172a; color: #f1f5f9; display: flex; align-items: center;
         justify-content: center; height: 100vh; margin: 0; }
  .card { background: #1e293b; border: 1px solid #991b1b; border-radius: 12px;
          padding: 2rem; text-align: center; max-width: 400px; }
  h2 { color: #fbbf24; }
  p { color: #94a3b8; }
</style></head>
<body><div class="card">
  <h2>Parametros invalidos</h2>
  <p>Falta el codigo de autorizacion.</p>
</div>
<script>setTimeout(function(){ window.close(); }, 3000);</script>
</body></html>""", status_code=400)

    # Exchange code for tokens
    result = m365_service.handle_callback(code=code, state=state)

    if result.get("success"):
        display_name = result.get("display_name", "")
        email = result.get("email", "")
        return HTMLResponse(content=f"""<!DOCTYPE html>
<html><head><title>PaverBD - M365 Conectado</title>
<style>
  body {{ font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif;
         background: #0f172a; color: #f1f5f9; display: flex; align-items: center;
         justify-content: center; height: 100vh; margin: 0; }}
  .card {{ background: #1e293b; border: 1px solid #166534; border-radius: 12px;
           padding: 2rem; text-align: center; max-width: 400px; }}
  h2 {{ color: #4ade80; margin-bottom: 0.5rem; }}
  .icon {{ font-size: 3rem; margin-bottom: 1rem; }}
  p {{ color: #94a3b8; font-size: 0.875rem; }}
  .email {{ color: #fbbf24; font-weight: 600; }}
</style></head>
<body><div class="card">
  <div class="icon">&#10003;</div>
  <h2>Conectado!</h2>
  <p>{display_name}</p>
  <p class="email">{email}</p>
  <p>Esta ventana se cerrara automaticamente...</p>
</div>
<script>setTimeout(function(){{ window.close(); }}, 2000);</script>
</body></html>""", status_code=200)
    else:
        error_msg = result.get("error", "Error desconocido")
        return HTMLResponse(content=f"""<!DOCTYPE html>
<html><head><title>PaverBD - M365</title>
<style>
  body {{ font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif;
         background: #0f172a; color: #f1f5f9; display: flex; align-items: center;
         justify-content: center; height: 100vh; margin: 0; }}
  .card {{ background: #1e293b; border: 1px solid #991b1b; border-radius: 12px;
           padding: 2rem; text-align: center; max-width: 400px; }}
  h2 {{ color: #f87171; }}
  p {{ color: #94a3b8; font-size: 0.875rem; }}
</style></head>
<body><div class="card">
  <h2>Error al conectar</h2>
  <p>{error_msg}</p>
  <p>Esta ventana se cerrara automaticamente...</p>
</div>
<script>setTimeout(function(){{ window.close(); }}, 4000);</script>
</body></html>""", status_code=200)


# ── POST /m365/disconnect ────────────────────────────────────────────────────

@router.post("/m365/disconnect")
@catch_api_errors
async def m365_disconnect(current_user: dict = Depends(get_current_user)):
    """Remove M365 tokens for the current user."""
    staff_id = current_user.get("staff_id")
    success = m365_service.disconnect(staff_id)
    return {"success": success}


# ── GET /m365/search-emails ──────────────────────────────────────────────────

@router.get("/m365/search-emails")
@catch_api_errors
async def search_emails(
    q: str = Query(..., min_length=2, max_length=200, description="Termino de busqueda"),
    top: int = Query(5, ge=1, le=25, description="Numero maximo de resultados"),
    current_user: dict = Depends(require_security_level(3)),
):
    """Search the current user's M365 emails.
    Requires security_level >= 3 (supervisor)."""
    if not m365_service.is_configured:
        raise HTTPException(
            status_code=503,
            detail="Microsoft 365 no esta configurado. Configure M365_TENANT_ID, M365_CLIENT_ID, M365_CLIENT_SECRET en .env",
        )

    staff_id = current_user.get("staff_id")
    results = await m365_service.search_emails(staff_id=staff_id, query=q, top=top)
    return {
        "query": q,
        "count": len(results),
        "emails": results,
    }


# ── GET /m365/calendar ───────────────────────────────────────────────────────

@router.get("/m365/calendar")
@catch_api_errors
async def get_calendar(
    days: int = Query(7, ge=1, le=30, description="Dias hacia adelante"),
    current_user: dict = Depends(get_current_user),
):
    """Get current user's M365 calendar events."""
    if not m365_service.is_configured:
        return {
            "days_ahead": days,
            "count": 0,
            "events": [],
            "message": "M365 integration not configured",
        }

    staff_id = current_user.get("staff_id")
    events = await m365_service.get_calendar(staff_id=staff_id, days=days)
    return {
        "days_ahead": days,
        "count": len(events),
        "events": events,
    }


# ── GET /m365/search-docs ───────────────────────────────────────────────────

@router.get("/m365/search-docs")
@catch_api_errors
async def search_docs(
    q: str = Query(..., min_length=2, max_length=200, description="Termino de busqueda"),
    current_user: dict = Depends(require_security_level(3)),
):
    """Search current user's OneDrive/SharePoint files.
    Requires security_level >= 3 (supervisor)."""
    if not m365_service.is_configured:
        raise HTTPException(
            status_code=503,
            detail="Microsoft 365 no esta configurado",
        )

    staff_id = current_user.get("staff_id")
    results = await m365_service.search_files(staff_id=staff_id, query=q)
    return {
        "query": q,
        "count": len(results),
        "documents": results,
    }
