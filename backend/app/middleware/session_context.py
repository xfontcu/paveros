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
            payload = jwt.decode(
                token, settings.JWT_SECRET, algorithms=[settings.JWT_ALGORITHM]
            )
        except PyJWTError:
            return  # Token invalido — get_current_user lanzara 401

        staff_id = payload.get("staff_id")
        company_id = payload.get("company_id")

        if not staff_id or not company_id:
            return

        # 3. Obtener security_level desde BD (query ligero, una fila)
        security_level = self._get_security_level(staff_id, company_id)

        # 4. Establecer contexto para todas las conexiones de este request
        set_dome_session_context(
            user_id=staff_id,
            company_id=company_id,
            security_level=security_level,
        )

    def _get_security_level(self, staff_id: str, company_id: str) -> int:
        """Obtiene el security_level del usuario desde BD.

        Usa una conexion directa SIN pasar por el context manager (para evitar
        recursion, ya que connection() llama a _apply_session_context).
        """
        from app.database import db

        conn = db.get_connection()
        try:
            cur = conn.cursor()
            try:
                cur.execute("""
                    SELECT TOP 1 r.security_level
                    FROM box00_adn.staff_assignments sa
                    JOIN dome_iam.roles r ON r.id = sa.role_id AND r.is_active = 1
                    WHERE sa.staff_id = ? AND sa.company_id = ?
                      AND sa.is_active = 1 AND sa.is_primary = 1
                      AND sa.valid_from <= CAST(GETDATE() AS DATE)
                      AND (sa.valid_to IS NULL OR sa.valid_to >= CAST(GETDATE() AS DATE))
                """, [staff_id, company_id])
                row = cur.fetchone()
                return int(row[0]) if row else 1
            finally:
                cur.close()
                conn.commit()
        except Exception as e:
            logger.warning("SessionContext: error obteniendo security_level: %s", e)
            return 1  # Nivel minimo por defecto
        finally:
            db.return_connection(conn)
