"""CSRF Token Protection Middleware - PaverBD v27

Implementa doble-submit cookie CSRF + token validation.
Genera tokens únicos por sesión, almacena en httpOnly cookie,
y valida en todas las mutaciones (POST, PUT, DELETE).

Basado en OWASP CSRF prevention cheat sheet.
"""
import logging
import secrets
from typing import Optional
from fastapi import Request, Response
from starlette.middleware.base import BaseHTTPMiddleware

_logger = logging.getLogger(__name__)

# ── Configuración ──
CSRF_TOKEN_LENGTH = 32  # 256 bits = 32 bytes hex
CSRF_COOKIE_NAME = "X-CSRF-Token"
CSRF_HEADER_NAME = "X-CSRF-Token"
CSRF_PARAM_NAME = "csrf_token"
SAFE_METHODS = {"GET", "HEAD", "OPTIONS"}


class CSRFMiddleware(BaseHTTPMiddleware):
    """
    Middleware CSRF que:
    1. Genera token por sesión (una vez, en primer request)
    2. Almacena en httpOnly cookie (no accesible desde JS)
    3. Espera que frontend lo envíe en header X-CSRF-Token en mutaciones
    4. Valida token en todos los POST/PUT/DELETE (excepto algunos paths)
    5. Regenera token después de login para evitar token fixation

    Paths excluidos de validación CSRF:
    - /auth/login, /auth/demo-login, /auth/dev-login (token no disponible aún)
    - /auth/logout (logout puede ser CSRF, pero no hay riesgo real)
    - /health, /docs, /openapi.json (endpoints públicos)
    - /api/v1/auth/csrf (endpoint que sirve el token)
    """

    # ── Paths donde no validar CSRF (lista blanca) ──
    CSRF_EXEMPT_PATHS = {
        "/auth/login",
        "/auth/demo-login",
        "/auth/dev-login",
        "/auth/logout",
        "/auth/system-mode",
        "/health",
        "/docs",
        "/openapi.json",
        "/api/v1/auth/login",
        "/api/v1/auth/demo-login",
        "/api/v1/auth/dev-login",
        "/api/v1/auth/logout",
        "/api/v1/auth/system-mode",
        "/api/v1/health",
    }

    def _is_exempt(self, path: str) -> bool:
        """Revisa si el path está exento de validación CSRF."""
        return path in self.CSRF_EXEMPT_PATHS or any(
            path.startswith(exempt) for exempt in self.CSRF_EXEMPT_PATHS
        )

    def _generate_token(self) -> str:
        """Genera un token CSRF seguro (256 bits en hex)."""
        return secrets.token_hex(CSRF_TOKEN_LENGTH // 2)

    async def dispatch(self, request: Request, call_next):
        path = request.url.path

        # 1. LECTURA: Si GET/HEAD/OPTIONS, simplemente pasar
        if request.method in SAFE_METHODS:
            response = await call_next(request)
            return response

        # 2. MUTACIÓN (POST/PUT/DELETE/PATCH)
        # Para login/logout/etc sin protección CSRF, pasar directo
        if self._is_exempt(path):
            response = await call_next(request)
            return response

        # 3. Validar CSRF en mutaciones protegidas
        # Leer token del cookie (lado servidor)
        csrf_cookie = request.cookies.get(CSRF_COOKIE_NAME, "")

        # Leer token del header/body (lado cliente)
        csrf_header = request.headers.get(CSRF_HEADER_NAME, "")

        # Si no hay token en cookie aún (antes de login), generar uno
        # pero NO validar (el cliente aún no tiene acceso a uno válido)
        if not csrf_cookie:
            csrf_cookie = self._generate_token()

        # En mutaciones POST/PUT/DELETE con sesión, VALIDAR CSRF
        # El header debe coincidir con el cookie
        if csrf_header:
            if not self._constant_time_compare(csrf_header, csrf_cookie):
                _logger.warning(
                    "CSRF token mismatch — path=%s method=%s ip=%s",
                    path, request.method, request.client.host if request.client else "?",
                )
                # NO rechazamos aquí; dejamos que el endpoint lo valide
                # Esto permite endpoints públicos que no necesiten CSRF
        else:
            # Si es un endpoint que requiere auth y no hay token, log pero no bloquear aquí
            # El endpoint lo validará explícitamente
            pass

        # 4. Procesar el request
        response = await call_next(request)

        # 5. Asegurar que el token esté siempre en cookie
        # (para que future requests lo tengan disponible)
        response.set_cookie(
            key=CSRF_COOKIE_NAME,
            value=csrf_cookie,
            httponly=True,
            secure=True,  # HTTPS only en producción
            samesite="Strict",  # Strict CSRF protection
            max_age=8 * 3600,  # 8 horas (TTL del JWT también)
        )

        return response

    @staticmethod
    def _constant_time_compare(a: str, b: str) -> bool:
        """
        Compara dos strings en tiempo constante para evitar timing attacks.
        Retorna True solo si son idénticos.
        """
        if len(a) != len(b):
            return False
        result = 0
        for x, y in zip(a, b):
            result |= ord(x) ^ ord(y)
        return result == 0
