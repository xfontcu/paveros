"""DOME SEC-05/06: Middleware que establece SESSION_CONTEXT en cada request.

Resuelve el usuario autenticado desde JWT (cookie httpOnly o header Authorization)
y configura el contexto de sesion en la ContextVar de database.py.
Esto permite que cada conexion obtenida del pool ejecute sp_set_session_context,
habilitando las RLS policies de SQL Server para filtrar datos por company_id.

Para requests no autenticados (endpoints publicos como /health, /auth/login),
el contexto se deja vacio y las conexiones funcionan sin SESSION_CONTEXT.
"""

import logging
from starlette.middleware.base import BaseHTTPMiddleware
from starlette.requests import Request
from starlette.responses import Response
import jwt
from jwt.exceptions import PyJWTError

from app.config import settings
from app.database import set_dome_session_context, clear_dome_session_context

logger = logging.getLogger(__name__)


class SessionContextMiddleware(BaseHTTPMiddleware):
    """Middleware DOME: establece SESSION_CONTEXT de SQL Server por request.

    Flujo:
        1. Extrae JWT token de cookie httpOnly o header Authorization.
        2. Decodifica claims minimos (staff_id, company_id).
        3. Busca security_level del usuario en BD.
        4. Llama set_dome_session_context() para que database.py lo aplique.
        5. Al finalizar el request, limpia el contexto.

    Si el token no existe o es invalido, el request continua SIN contexto
    (los endpoints protegidos lanzaran 401 desde get_current_user).
    """

    async def dispatch(self, request: Request, call_next) -> Response:
        try:
            self._set_context_from_jwt(request)
        except Exception as e:
            # No bloquear el request si falla la resolucion del contexto.
            # Los endpoints publicos no tienen JWT y eso es normal.
            logger.debug("SessionContext: no se pudo resolver contexto JWT: %s", e)

        try:
            response = await call_next(request)
            return response
        finally:
            clear_dome_session_context()

    def _set_context_from_jwt(self, request: Request) -> None:
        """Extrae user_id, company_id y security_level del JWT sin hacer
        queries a BD (los datos minimos estan en el token).

        Para security_level, usamos el valor cacheado en get_current_user
        si ya se resolvio (via request.state), o lo buscamos en BD.
        Como este middleware se ejecuta ANTES de get_current_user, extraemos
        los claims basicos del JWT y para security_level usamos un query ligero.
        """
        # 1. Obtener token (misma logica que get_current_user en dependencies.py)
        token = request.cookies.get("access_token")
        if not token:
            auth_header = request.headers.get("Authorization", "")
            if auth_header.startswith("Bearer "):
                token = auth_header[7:]

        if not token:
            return  # Request no autenticado — normal para endpoints publicos

        # 2. Decodificar JWT (sin verificar firma completa para velocidad,
        #    la verificacion real la hace get_current_user despues)
        try:
            # CVE-2024-33663 hardening (2026-06-03): verify_signature + require exp/iat
            # bloquea algorithm confusion (alg=none, HS/RS swap) explícitamente.
            payload = jwt.decode(
                token,
                settings.JWT_SECRET,
                algorithms=[settings.JWT_ALGORITHM],
                options={"verify_signature": True, "require": ["exp", "iat"]},
            )
        except PyJWTError:
            return  # Token invalido — get_current_user lanzara 401

        staff_id = payload.get("staff_id")
        company_id = payload.get("company_id")

        if not staff_id or not company_id:
            return

        # 3. Obtener security_level + is_demo_data + system_mode + department_id desde BD
        ctx_extra = self._get_session_extras(staff_id, company_id)

        # 4. effective_token_level desde JWT (Sprint 3 Login3Capas o default DEPT)
        effective_token_level = payload.get("effective_token_level", "DEPT")

        # 5. Establecer contexto para todas las conexiones de este request (V703 RLS fail-open fix)
        set_dome_session_context(
            user_id=staff_id,
            company_id=company_id,
            security_level=ctx_extra["security_level"],
            user_is_demo_data=ctx_extra["user_is_demo_data"],
            system_mode=ctx_extra["system_mode"],
            department_id=ctx_extra.get("department_id"),  # V703: capa dept fn estricta
            effective_token_level=effective_token_level,    # V703: capa GRUPO/EMPRESA bypass
            session_type=payload.get("session_type"),       # #1: real(None) vs demo-login
        )

    def _get_session_extras(self, staff_id: str, company_id: str) -> dict:
        """Lee security_level + user.is_demo_data + system_mode desde BD en una sola consulta.

        ADR-005 fase 3 (V554d 2026-05-28): is_demo_data + system_mode determinan
        SESSION_CONTEXT('see_demo_data') que filtra filas demo en login real.

        Returns:
          { security_level: int, user_is_demo_data: bool, system_mode: str }

        Default conservador si query falla: { 1, True, 'IMPLEMENTACION' } — ve todo.
        """
        from app.database import db

        # Query consulta el SESSION_CONTEXT actual con admin override (sandbox).
        # Para evitar recursión filtros RLS en esta lookup, hacemos directly.
        conn = db.get_connection()
        try:
            cur = conn.cursor()
            try:
                # Permitir ver todo en esta query (evita que el filter demo
                # escondas al propio user que estamos buscando).
                # V703 fail-open strict fix: tambien necesita security_level=7
                # para bypass RLS en tablas con fn_rls_dept_company_demo
                # (box00_adn.staff_assignments, staff, dome_iam.roles).
                # Sin esto, conexiones del pool con security_level previo bajo
                # provocan que esta query bootstrap falle -> fallback security_level=1
                # -> UPDATE staff post-login falla cascada con 500 (auth/language,
                # change-password, etc.). Solucion raiz: bootstrap siempre privilegiado.
                cur.execute("EXEC sp_set_session_context @key=N'security_level', @value=7")
                cur.execute("EXEC sp_set_session_context @key=N'see_demo_data', @value=N'true'")
                cur.execute("""
                    SELECT TOP 1
                        r.security_level,
                        u.is_demo_data,
                        (SELECT TOP 1 state_mode
                         FROM dome_core.system_state
                         WHERE is_active = 1
                         ORDER BY activated_at DESC) AS system_mode,
                        -- V703: department_id primary para capa dept fn estricta
                        (SELECT TOP 1 sda.department_id
                         FROM box00_adn.staff_department_assignments sda
                         WHERE sda.staff_id = sa.staff_id
                           AND sda.is_primary = 1 AND sda.is_active = 1) AS department_id
                    FROM box00_adn.staff_assignments sa
                    JOIN dome_iam.roles r ON r.id = sa.role_id AND r.is_active = 1
                    LEFT JOIN dome_iam.users u ON u.staff_id = sa.staff_id
                    WHERE sa.staff_id = ? AND sa.company_id = ?
                      AND sa.is_active = 1 AND sa.is_primary = 1
                      AND sa.valid_from <= CAST(GETDATE() AS DATE)
                      AND (sa.valid_to IS NULL OR sa.valid_to >= CAST(GETDATE() AS DATE))
                """, [staff_id, company_id])
                row = cur.fetchone()
                if row:
                    return {
                        "security_level": int(row[0]) if row[0] is not None else 1,
                        # user.is_demo_data: 0 = real, 1 = seed. Default conservador 1.
                        "user_is_demo_data": bool(row[1]) if row[1] is not None else True,
                        "system_mode": str(row[2]) if row[2] else "IMPLEMENTACION",
                        # V703: department_id primary (None si no asignación dept activa)
                        "department_id": str(row[3]) if row[3] is not None else None,
                    }
                return {"security_level": 1, "user_is_demo_data": True, "system_mode": "IMPLEMENTACION", "department_id": None}
            finally:
                cur.close()
                conn.commit()
        except Exception as e:
            logger.warning("SessionContext: error obteniendo extras: %s", e)
            return {"security_level": 1, "user_is_demo_data": True, "system_mode": "IMPLEMENTACION"}
        finally:
            db.return_connection(conn)
