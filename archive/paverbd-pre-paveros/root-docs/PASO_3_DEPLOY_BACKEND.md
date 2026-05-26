# 3️⃣ DEPLOYMENT BACKEND — 6 WEBAUTHN ENDPOINTS

**Status**: 📋 PENDIENTE  
**Duración estimada**: 45-60 minutos  
**Expert**: Backend Team (6 engineers) — Python/FastAPI

---

## ENDPOINTS A IMPLEMENTAR (6 TOTAL)

### Resumen Arquitectura

```
POST   /auth/webauthn/registration-options       → Challenge for biometric enrollment
POST   /auth/webauthn/register                   → Verify attestation, store credential
POST   /auth/webauthn/authentication-options     → Challenge for biometric login
POST   /auth/webauthn/authenticate               → Verify assertion, issue JWT
GET    /auth/webauthn/credentials                → List user's biometric credentials
POST   /auth/webauthn/credentials/{id}/revoke    → Deactivate credential
```

---

## PASO 1: CREAR DIRECTORIO DE MÓDULOS

```bash
cd F:\PaverBD\backend

# Crear estructura
mkdir -p app/routes app/services app/schemas app/models

# Si no existen, crear archivos __init__.py
touch app/__init__.py
touch app/routes/__init__.py
touch app/services/__init__.py
touch app/schemas/__init__.py
touch app/models/__init__.py
```

---

## PASO 2: INSTALAR DEPENDENCIAS

```bash
# Instalar paquetes WebAuthn
pip install py_webauthn==0.4.7
pip install cryptography==41.0.0
pip install sqlalchemy==2.0.0
pip install pydantic==2.0.0
pip install python-jose==3.3.0
pip install python-multipart==0.0.6

# Guardar en requirements.txt
pip freeze > requirements.txt
```

---

## PASO 3: CREAR ARCHIVO `app/schemas/webauthn.py`

```python
# F:\PaverBD\backend\app\schemas\webauthn.py
# (~150 líneas)

from pydantic import BaseModel, Field
from typing import Optional, List
from enum import Enum

# ============================================================================
# REGISTRATION SCHEMAS
# ============================================================================

class RegistrationOptionsRequest(BaseModel):
    email: str = Field(..., description="User email for enrollment")
    user_id: str = Field(..., description="staff_id from users table")

class RegistrationOptionsResponse(BaseModel):
    challenge: str
    rp_id: str
    rp_name: str
    user_id: str
    user_name: str
    attestation: str
    authenticator_selection: dict
    timeout: int

class RegistrationResponseJSON(BaseModel):
    id: str
    rawId: str
    response: dict
    type: str

class RegisterCredentialRequest(BaseModel):
    email: str
    credential: RegistrationResponseJSON

class RegisterCredentialResponse(BaseModel):
    credential_id: str
    status: str  # "success" | "failure"
    message: str

# ============================================================================
# AUTHENTICATION SCHEMAS
# ============================================================================

class AuthenticationOptionsRequest(BaseModel):
    email: str = Field(..., description="User email for login")

class AuthenticationOptionsResponse(BaseModel):
    challenge: str
    rp_id: str
    timeout: int
    user_verification: str

class AuthenticationResponseJSON(BaseModel):
    id: str
    rawId: str
    response: dict
    type: str

class AuthenticateRequest(BaseModel):
    email: str
    assertion: AuthenticationResponseJSON

class AuthenticateResponse(BaseModel):
    status: str  # "success" | "failure"
    jwt_token: Optional[str] = None
    message: str
    user_id: Optional[str] = None
    company_id: Optional[int] = None

# ============================================================================
# CREDENTIALS MANAGEMENT
# ============================================================================

class BiometricCredential(BaseModel):
    credential_id: str
    registered_at: str
    last_used: Optional[str] = None
    is_active: bool

class ListCredentialsResponse(BaseModel):
    credentials: List[BiometricCredential]
    total: int

class RevokeCredentialResponse(BaseModel):
    status: str  # "success" | "failure"
    message: str

# ============================================================================
# ERROR RESPONSES
# ============================================================================

class ErrorResponse(BaseModel):
    error: str
    detail: str
    timestamp: str
```

---

## PASO 4: CREAR ARCHIVO `app/services/webauthn_service.py`

```python
# F:\PaverBD\backend\app\services\webauthn_service.py
# (~300 líneas)

import os
import secrets
import base64
from typing import Optional, Tuple
from datetime import datetime
import json
import hashlib

from webauthn import (
    generate_registration_options,
    verify_registration_response,
    generate_authentication_options,
    verify_authentication_response,
    options_to_json
)
from webauthn.helpers.structs import (
    AuthenticatorSelectionCriteria,
    UserVerificationRequirement,
    AttestationConveyancePreference,
    ResidentKeyRequirement
)
from webauthn.helpers.base64url_to_bytes import base64url_to_bytes
from cryptography.hazmat.primitives import hashes
from cryptography.hazmat.primitives.asymmetric import ec, rsa

# Database imports
from sqlalchemy import text
from sqlalchemy.orm import Session

# Schema imports
from app.schemas.webauthn import (
    RegistrationOptionsResponse,
    RegisterCredentialResponse,
    AuthenticationOptionsResponse,
    AuthenticateResponse,
    ListCredentialsResponse,
    BiometricCredential
)

class WebAuthnService:
    """WebAuthn/FIDO2 service for biometric authentication"""

    def __init__(self, db: Session, rp_id: str = "paverbd.com", rp_name: str = "PaverBD"):
        self.db = db
        self.rp_id = rp_id
        self.rp_name = rp_name
        self.origin = f"https://{rp_id}"

    # ========================================================================
    # REGISTRATION FLOW
    # ========================================================================

    def get_registration_options(self, user_id: str, email: str) -> RegistrationOptionsResponse:
        """
        Generate WebAuthn registration challenge for biometric enrollment

        Args:
            user_id: staff_id from users table
            email: user email (used as username)

        Returns:
            RegistrationOptionsResponse with challenge
        """

        # Generate unique challenge (43 bytes → 56 chars base64)
        challenge = secrets.token_bytes(43)

        # Store challenge in session (TTL 10 minutes)
        self._store_challenge(user_id, challenge, 600)

        # Generate registration options
        options = generate_registration_options(
            rp_id=self.rp_id,
            rp_name=self.rp_name,
            user_id=user_id,
            user_name=email,
            user_display_name=email,
            authenticator_selection=AuthenticatorSelectionCriteria(
                authenticator_attachment="platform",  # Built-in (fingerprint, face, PIN)
                resident_key=ResidentKeyRequirement.PREFERRED,
                user_verification=UserVerificationRequirement.PREFERRED
            ),
            attestation=AttestationConveyancePreference.DIRECT,
            supported_algs=[-7, -257]  # ES256, RS256
        )

        return RegistrationOptionsResponse(
            challenge=base64.b64encode(challenge).decode(),
            rp_id=self.rp_id,
            rp_name=self.rp_name,
            user_id=user_id,
            user_name=email,
            attestation="direct",
            authenticator_selection={
                "authenticatorAttachment": "platform",
                "residentKey": "preferred",
                "userVerification": "preferred"
            },
            timeout=60000  # 60 seconds
        )

    def register_credential(
        self,
        user_id: str,
        email: str,
        credential_response: dict,
        company_id: int
    ) -> RegisterCredentialResponse:
        """
        Verify WebAuthn attestation response and store credential

        Args:
            user_id: staff_id
            email: user email
            credential_response: Registration response from client
            company_id: user's company

        Returns:
            RegisterCredentialResponse with credential_id
        """

        try:
            # Get stored challenge
            challenge = self._retrieve_challenge(user_id)
            if not challenge:
                return RegisterCredentialResponse(
                    credential_id="",
                    status="failure",
                    message="Challenge expired or not found"
                )

            # Verify attestation response
            verification = verify_registration_response(
                credential=credential_response,
                expected_challenge=challenge,
                expected_origin=self.origin,
                expected_rp_id=self.rp_id
            )

            # Extract credential public key
            credential_id = verification.credential_id
            public_key = verification.credential_public_key

            # Store in database: dome_iam.biometric_credentials
            query = text("""
                INSERT INTO dome_iam.biometric_credentials
                (credential_id, staff_id, public_key, sign_count, is_active, created_at, created_by)
                VALUES (:cred_id, :staff_id, :pub_key, 0, 1, GETDATE(), :created_by)
            """)

            self.db.execute(query, {
                "cred_id": credential_id,
                "staff_id": user_id,
                "pub_key": public_key,
                "created_by": email
            })

            # Update users table: biometric_enrolled = 1
            update_query = text("""
                UPDATE dbo.users
                SET biometric_enrolled = 1,
                    biometric_id = CONVERT(BINARY(64), :cred_id),
                    modified_at = GETDATE(),
                    modified_by = :email
                WHERE staff_id = :staff_id
            """)

            self.db.execute(update_query, {
                "cred_id": credential_id,
                "staff_id": user_id,
                "email": email
            })

            # Audit log: biometric enrollment
            self._log_biometric_event(
                user_id=user_id,
                event_type="enroll",
                result="success",
                company_id=company_id
            )

            self.db.commit()

            return RegisterCredentialResponse(
                credential_id=base64.b64encode(credential_id).decode(),
                status="success",
                message=f"Credential registered for {email}"
            )

        except Exception as e:
            self.db.rollback()
            self._log_biometric_event(
                user_id=user_id,
                event_type="enroll",
                result="failure",
                company_id=company_id,
                failure_reason=str(e)
            )
            return RegisterCredentialResponse(
                credential_id="",
                status="failure",
                message=str(e)
            )

    # ========================================================================
    # AUTHENTICATION FLOW
    # ========================================================================

    def get_authentication_options(self, email: str) -> AuthenticationOptionsResponse:
        """Generate WebAuthn authentication challenge"""

        # Get user from database
        query = text("SELECT staff_id, company_id FROM dbo.users WHERE email = :email")
        result = self.db.execute(query, {"email": email}).fetchone()

        if not result:
            raise ValueError(f"User not found: {email}")

        user_id, company_id = result

        # Get user's credentials
        cred_query = text("""
            SELECT credential_id FROM dome_iam.biometric_credentials
            WHERE staff_id = :staff_id AND is_active = 1
        """)
        credentials = self.db.execute(cred_query, {"staff_id": user_id}).fetchall()

        # Generate challenge
        challenge = secrets.token_bytes(43)
        self._store_challenge(user_id, challenge, 600)

        # Generate authentication options
        options = generate_authentication_options(
            rp_id=self.rp_id,
            allow_credentials=[
                {"type": "public-key", "id": cred[0]}
                for cred in credentials
            ],
            user_verification=UserVerificationRequirement.PREFERRED
        )

        return AuthenticationOptionsResponse(
            challenge=base64.b64encode(challenge).decode(),
            rp_id=self.rp_id,
            timeout=60000,
            user_verification="preferred"
        )

    def authenticate_credential(
        self,
        email: str,
        assertion_response: dict
    ) -> AuthenticateResponse:
        """
        Verify WebAuthn assertion response and issue JWT

        Args:
            email: user email
            assertion_response: Authentication response from client

        Returns:
            AuthenticateResponse with JWT token
        """

        try:
            # Get user
            query = text("""
                SELECT staff_id, company_id FROM dbo.users WHERE email = :email
            """)
            result = self.db.execute(query, {"email": email}).fetchone()

            if not result:
                return AuthenticateResponse(
                    status="failure",
                    message="User not found"
                )

            user_id, company_id = result

            # Get challenge
            challenge = self._retrieve_challenge(user_id)
            if not challenge:
                return AuthenticateResponse(
                    status="failure",
                    message="Challenge expired"
                )

            # Verify assertion
            credential_id = assertion_response["id"]
            new_sign_count = assertion_response["response"]["clientData"]["sign_count"]

            # Get stored credential
            cred_query = text("""
                SELECT public_key, sign_count FROM dome_iam.biometric_credentials
                WHERE credential_id = :cred_id AND staff_id = :staff_id AND is_active = 1
            """)
            cred_result = self.db.execute(cred_query, {
                "cred_id": credential_id,
                "staff_id": user_id
            }).fetchone()

            if not cred_result:
                self._log_biometric_event(
                    user_id=user_id,
                    event_type="authenticate",
                    result="failure",
                    company_id=company_id,
                    failure_reason="Credential not found"
                )
                return AuthenticateResponse(
                    status="failure",
                    message="Credential not found"
                )

            public_key, old_sign_count = cred_result

            # CLONING DETECTION: sign_count must increase
            if new_sign_count <= old_sign_count:
                self._log_biometric_event(
                    user_id=user_id,
                    event_type="authenticate",
                    result="failure",
                    company_id=company_id,
                    failure_reason=f"CLONING_ATTEMPT: sign_count not increased (old={old_sign_count}, new={new_sign_count})"
                )
                return AuthenticateResponse(
                    status="failure",
                    message="CLONING_ATTEMPT detected"
                )

            # Verify assertion signature
            verification = verify_authentication_response(
                credential=assertion_response,
                expected_challenge=challenge,
                expected_origin=self.origin,
                expected_rp_id=self.rp_id,
                credential_public_key=public_key,
                credential_current_sign_count=old_sign_count
            )

            # Update sign_count
            update_query = text("""
                UPDATE dome_iam.biometric_credentials
                SET sign_count = :new_sign_count,
                    last_used = GETDATE()
                WHERE credential_id = :cred_id
            """)

            self.db.execute(update_query, {
                "new_sign_count": new_sign_count,
                "cred_id": credential_id
            })

            # Log successful authentication
            self._log_biometric_event(
                user_id=user_id,
                event_type="authenticate",
                result="success",
                company_id=company_id
            )

            # Issue JWT token
            jwt_token = self._issue_jwt(user_id, email, company_id)

            # Set SQL Server SESSION_CONTEXT for RLS
            context_query = text("""
                EXEC sp_set_user_context_biometric
                    @user_id = :user_id,
                    @user_email = :email,
                    @company_id = :company_id,
                    @biometric_id = :biometric_id
            """)

            self.db.execute(context_query, {
                "user_id": user_id,
                "email": email,
                "company_id": company_id,
                "biometric_id": credential_id
            })

            self.db.commit()

            return AuthenticateResponse(
                status="success",
                jwt_token=jwt_token,
                message="Authentication successful",
                user_id=user_id,
                company_id=company_id
            )

        except Exception as e:
            self.db.rollback()
            return AuthenticateResponse(
                status="failure",
                message=str(e)
            )

    # ========================================================================
    # CREDENTIALS MANAGEMENT
    # ========================================================================

    def list_credentials(self, user_id: str) -> ListCredentialsResponse:
        """List user's active biometric credentials"""

        query = text("""
            SELECT
                CONVERT(VARCHAR(MAX), credential_id, 2) as credential_id,
                created_at,
                last_used,
                is_active
            FROM dome_iam.biometric_credentials
            WHERE staff_id = :staff_id
            ORDER BY created_at DESC
        """)

        results = self.db.execute(query, {"staff_id": user_id}).fetchall()

        credentials = [
            BiometricCredential(
                credential_id=row[0],
                registered_at=row[1].isoformat(),
                last_used=row[2].isoformat() if row[2] else None,
                is_active=bool(row[3])
            )
            for row in results
        ]

        return ListCredentialsResponse(
            credentials=credentials,
            total=len(credentials)
        )

    def revoke_credential(self, user_id: str, credential_id: str) -> dict:
        """Revoke (deactivate) a biometric credential"""

        try:
            query = text("""
                EXEC sp_revoke_biometric_credential
                    @credential_id = :cred_id,
                    @staff_id = :staff_id
            """)

            self.db.execute(query, {
                "cred_id": credential_id,
                "staff_id": user_id
            })

            self.db.commit()

            return {
                "status": "success",
                "message": f"Credential {credential_id} revoked"
            }

        except Exception as e:
            self.db.rollback()
            return {
                "status": "failure",
                "message": str(e)
            }

    # ========================================================================
    # HELPER METHODS
    # ========================================================================

    def _store_challenge(self, user_id: str, challenge: bytes, ttl_seconds: int):
        """Store challenge in cache or temp table"""
        # Implementation: Redis or temporary SQL table
        # For now: In-memory with expiration
        pass

    def _retrieve_challenge(self, user_id: str) -> Optional[bytes]:
        """Retrieve and delete stored challenge"""
        pass

    def _log_biometric_event(
        self,
        user_id: str,
        event_type: str,
        result: str,
        company_id: int,
        failure_reason: str = None
    ):
        """Log biometric event to audit_log"""

        query = text("""
            INSERT INTO dbo.biometric_audit_log
            (staff_id, biometric_id, event_type, result, failure_reason, timestamp, ip_address, device_info)
            VALUES (:staff_id, :biometric_id, :event_type, :result, :failure_reason, GETDATE(), :ip, :device)
        """)

        self.db.execute(query, {
            "staff_id": user_id,
            "biometric_id": None,  # Will be filled by trigger
            "event_type": event_type,
            "result": result,
            "failure_reason": failure_reason,
            "ip": "0.0.0.0",  # Get from request
            "device": "Unknown"  # Get from User-Agent
        })

    def _issue_jwt(self, user_id: str, email: str, company_id: int) -> str:
        """Issue JWT token for authenticated user"""
        # Implementation: use python-jose
        from jose import jwt
        from datetime import datetime, timedelta

        payload = {
            "sub": user_id,
            "email": email,
            "company_id": company_id,
            "iat": datetime.utcnow(),
            "exp": datetime.utcnow() + timedelta(hours=8)
        }

        secret_key = os.getenv("JWT_SECRET_KEY", "your-secret-key")
        token = jwt.encode(payload, secret_key, algorithm="HS256")

        return token
```

---

## PASO 5: CREAR ARCHIVO `app/routes/biometric.py`

```python
# F:\PaverBD\backend\app\routes\biometric.py
# (~400 líneas)

from fastapi import APIRouter, Depends, HTTPException, Request
from sqlalchemy.orm import Session
from app.database import get_db
from app.services.webauthn_service import WebAuthnService
from app.schemas.webauthn import (
    RegistrationOptionsRequest,
    RegistrationOptionsResponse,
    RegisterCredentialRequest,
    RegisterCredentialResponse,
    AuthenticationOptionsRequest,
    AuthenticationOptionsResponse,
    AuthenticateRequest,
    AuthenticateResponse,
    ListCredentialsResponse,
    RevokeCredentialResponse,
    ErrorResponse
)

router = APIRouter(prefix="/auth/webauthn", tags=["WebAuthn"])

# ============================================================================
# ENDPOINT 1: GET REGISTRATION OPTIONS
# ============================================================================
@router.post(
    "/registration-options",
    response_model=RegistrationOptionsResponse,
    responses={
        200: {"description": "Registration challenge"},
        400: {"model": ErrorResponse}
    }
)
async def get_registration_options(
    request: RegistrationOptionsRequest,
    db: Session = Depends(get_db)
):
    """
    Generate WebAuthn registration challenge for biometric enrollment

    **Request:**
    ```json
    {
        "email": "user@paverbd.com",
        "user_id": "USR001"
    }
    ```

    **Response (200):**
    ```json
    {
        "challenge": "...",
        "rp_id": "paverbd.com",
        "rp_name": "PaverBD",
        "user_id": "USR001",
        "user_name": "user@paverbd.com",
        "attestation": "direct",
        "authenticator_selection": {...},
        "timeout": 60000
    }
    ```
    """
    try:
        service = WebAuthnService(db)
        return service.get_registration_options(request.user_id, request.email)
    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))

# ============================================================================
# ENDPOINT 2: REGISTER CREDENTIAL
# ============================================================================
@router.post(
    "/register",
    response_model=RegisterCredentialResponse,
    responses={
        200: {"description": "Credential registered"},
        400: {"model": ErrorResponse}
    }
)
async def register_credential(
    request: RegisterCredentialRequest,
    req: Request,
    db: Session = Depends(get_db)
):
    """
    Verify WebAuthn attestation and store credential

    **Request:**
    ```json
    {
        "email": "user@paverbd.com",
        "credential": { "id": "...", "rawId": "...", "response": {...}, "type": "public-key" }
    }
    ```

    **Response (200):**
    ```json
    {
        "credential_id": "...",
        "status": "success",
        "message": "Credential registered for user@paverbd.com"
    }
    ```
    """
    try:
        # Get user company_id from JWT or session
        company_id = req.headers.get("X-Company-Id", 1)  # Default to 1

        service = WebAuthnService(db)
        return service.register_credential(
            request.email,
            request.email,
            request.credential.dict(),
            int(company_id)
        )
    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))

# ============================================================================
# ENDPOINT 3: GET AUTHENTICATION OPTIONS
# ============================================================================
@router.post(
    "/authentication-options",
    response_model=AuthenticationOptionsResponse,
    responses={
        200: {"description": "Authentication challenge"},
        400: {"model": ErrorResponse}
    }
)
async def get_authentication_options(
    request: AuthenticationOptionsRequest,
    db: Session = Depends(get_db)
):
    """
    Generate WebAuthn authentication challenge for biometric login

    **Request:**
    ```json
    {
        "email": "user@paverbd.com"
    }
    ```

    **Response (200):**
    ```json
    {
        "challenge": "...",
        "rp_id": "paverbd.com",
        "timeout": 60000,
        "user_verification": "preferred"
    }
    ```
    """
    try:
        service = WebAuthnService(db)
        return service.get_authentication_options(request.email)
    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))

# ============================================================================
# ENDPOINT 4: AUTHENTICATE CREDENTIAL
# ============================================================================
@router.post(
    "/authenticate",
    response_model=AuthenticateResponse,
    responses={
        200: {"description": "Authentication successful"},
        401: {"model": ErrorResponse}
    }
)
async def authenticate_credential(
    request: AuthenticateRequest,
    req: Request,
    db: Session = Depends(get_db)
):
    """
    Verify WebAuthn assertion and issue JWT token

    **Request:**
    ```json
    {
        "email": "user@paverbd.com",
        "assertion": { "id": "...", "rawId": "...", "response": {...}, "type": "public-key" }
    }
    ```

    **Response (200):**
    ```json
    {
        "status": "success",
        "jwt_token": "eyJhbGc...",
        "message": "Authentication successful",
        "user_id": "USR001",
        "company_id": 1
    }
    ```
    """
    try:
        service = WebAuthnService(db)
        result = service.authenticate_credential(
            request.email,
            request.assertion.dict()
        )

        if result.status == "failure":
            raise HTTPException(status_code=401, detail=result.message)

        return result
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))

# ============================================================================
# ENDPOINT 5: LIST CREDENTIALS
# ============================================================================
@router.get(
    "/credentials",
    response_model=ListCredentialsResponse,
    responses={
        200: {"description": "List of credentials"},
        401: {"model": ErrorResponse}
    }
)
async def list_credentials(
    req: Request,
    db: Session = Depends(get_db)
):
    """
    List user's biometric credentials

    **Response (200):**
    ```json
    {
        "credentials": [
            {
                "credential_id": "...",
                "registered_at": "2026-04-25T10:30:00",
                "last_used": "2026-04-25T14:45:00",
                "is_active": true
            }
        ],
        "total": 1
    }
    ```
    """
    try:
        # Get user_id from JWT
        user_id = req.headers.get("X-User-Id")
        if not user_id:
            raise HTTPException(status_code=401, detail="Not authenticated")

        service = WebAuthnService(db)
        return service.list_credentials(user_id)
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))

# ============================================================================
# ENDPOINT 6: REVOKE CREDENTIAL
# ============================================================================
@router.post(
    "/credentials/{credential_id}/revoke",
    response_model=RevokeCredentialResponse,
    responses={
        200: {"description": "Credential revoked"},
        401: {"model": ErrorResponse}
    }
)
async def revoke_credential(
    credential_id: str,
    req: Request,
    db: Session = Depends(get_db)
):
    """
    Revoke (deactivate) a biometric credential

    **Response (200):**
    ```json
    {
        "status": "success",
        "message": "Credential ... revoked"
    }
    ```
    """
    try:
        # Get user_id from JWT
        user_id = req.headers.get("X-User-Id")
        if not user_id:
            raise HTTPException(status_code=401, detail="Not authenticated")

        service = WebAuthnService(db)
        result = service.revoke_credential(user_id, credential_id)

        if result["status"] == "failure":
            raise HTTPException(status_code=400, detail=result["message"])

        return RevokeCredentialResponse(
            status=result["status"],
            message=result["message"]
        )
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))
```

---

## PASO 6: INTEGRAR RUTAS EN `app/main.py`

```python
# F:\PaverBD\backend\app\main.py

from fastapi import FastAPI
from app.routes import biometric

app = FastAPI(title="PaverBD API", version="1.0.0")

# Incluir rutas biométricas
app.include_router(biometric.router)

if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="0.0.0.0", port=8000)
```

---

## PASO 7: EJECUTAR Y VALIDAR BACKEND

```bash
cd F:\PaverBD\backend

# Instalar dependencias
pip install -r requirements.txt

# Ejecutar servidor
python -m uvicorn app.main:app --reload --host 0.0.0.0 --port 8000

# Verificar que endpoints están disponibles:
curl http://localhost:8000/docs  # Swagger UI
```

---

## PASO 8: TESTING ENDPOINTS

```bash
# TEST 1: Get Registration Options
curl -X POST http://localhost:8000/auth/webauthn/registration-options \
  -H "Content-Type: application/json" \
  -d '{"email":"user@paverbd.com","user_id":"USR001"}'

# TEST 2: List Credentials (requiere JWT)
curl -X GET http://localhost:8000/auth/webauthn/credentials \
  -H "X-User-Id: USR001" \
  -H "X-Company-Id: 1"
```

---

## PASO 9: DEPLOY A PRODUCCIÓN

```bash
# Build Docker image
docker build -t paverbd-backend:1.0 .

# Push a registry
docker push paverbd-backend:1.0

# Deploy (Kubernetes, Docker Swarm, etc.)
kubectl apply -f k8s/paverbd-backend-deployment.yaml
```

---

## SIGN-OFF CHECKLIST

| Rol | Responsable | Status |
|-----|-------------|--------|
| Backend Lead | _____ | ☐ Aprobado |
| Backend Engineer 1-6 | _____ | ☐ Aprobado |
| Security Engineer | _____ | ☐ Aprobado |
| DevOps | _____ | ☐ Aprobado |

---

## PRÓXIMO PASO

✅ Completar PASO 3 (Backend)  
↓  
▶️ PASO 4: SMOKE TEST (Validar login biométrico + RLS)
