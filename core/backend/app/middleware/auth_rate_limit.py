"""
Auth Rate Limiter — A5 Implementation
======================================
Rate-limiting server-side especifico para /auth/login y /auth/dev-login:

  - 5 intentos/minuto por (IP + usuario/email)
  - Backoff exponencial: tras N intentos fallidos -> espera 2^(N-5) * 15s
  - Counters en memoria (fallback Redis si disponible)
  - Headers: X-RateLimit-Limit, X-RateLimit-Remaining, X-RateLimit-Reset, Retry-After

Algoritmo:
  1. Ventana deslizante 60s: max 5 requests por (ip, email)
  2. Si supera 5 en 60s -> 429 con Retry-After
  3. Backoff exponencial sobre fallos DB (dome_iam.login_attempts):
     - 0-4 fallos: sin penalizacion extra
     - 5 fallos (1er bloqueo): 15s wait
     - 6 fallos: 30s wait
     - 7 fallos: 60s wait
     - 8+ fallos: 120s wait (max)
  4. Respuesta 429 siempre con JSON estructurado + headers completos

Nota: Este middleware lee el body JSON para extraer "email". Solo aplica
a POST /api/v1/auth/login y /api/v1/auth/dev-login.
"""
from __future__ import annotations

import json
import logging
import time
from collections import defaultdict
from datetime import datetime

from fastapi import Request
from fastapi.responses import JSONResponse
from starlette.middleware.base import BaseHTTPMiddleware

logger = logging.getLogger("app.middleware.auth_rate_limit")

# ─── Configuracion ────────────────────────────────────────────────────────────
AUTH_PATHS = {
    "/api/v1/auth/login",
    "/api/v1/auth/dev-login",
}
WINDOW_SECONDS = 60        # Ventana deslizante
MAX_REQUESTS = 5           # Intentos maximos por (IP + email) en la ventana
BACKOFF_BASE_SECONDS = 15  # Tiempo base de backoff
BACKOFF_MAX_SECONDS = 120  # Maximo backoff

# ─── Counters en memoria ──────────────────────────────────────────────────────
# Clave: (ip, email) -> lista de timestamps (float)
_window_counters: dict[tuple[str, str], list[float]] = defaultdict(list)

# Clave: (ip, email) -> {blocked_until: float, fail_count: int, last_updated: float}
_backoff_state: dict[tuple[str, str], dict] = {}


def _get_client_ip(request: Request) -> str:
    """Extrae IP real del cliente (considera X-Forwarded-For de Nginx)."""
    forwarded = request.headers.get("X-Forwarded-For")
    if forwarded:
        return forwarded.split(",")[0].strip()
    if request.client:
        return request.client.host
    return "unknown"


def _calculate_backoff(fail_count: int) -> float:
    """Calcula tiempo de backoff exponencial segun numero de fallos.

    Esquema:
      0-4 fallos: 0s (sin penalizacion extra del backoff)
      5 fallos:   15s
      6 fallos:   30s
      7 fallos:   60s
      8+ fallos:  120s (maximo)

    Formula: min(BACKOFF_BASE * 2^(fail_count - 5), BACKOFF_MAX)
    """
    if fail_count < 5:
        return 0.0
    extra = fail_count - 5
    backoff = BACKOFF_BASE_SECONDS * (2 ** extra)
    return min(backoff, BACKOFF_MAX_SECONDS)


def check_and_record_auth_attempt(ip: str, email: str) -> tuple[bool, int, dict]:
    """
    Verifica si el intento de login esta permitido y lo registra.

    Returns:
        (allowed: bool, retry_after: int, info: dict)
        - allowed=False significa 429, retry_after indica cuanto esperar
        - info contiene datos para logging y headers
    """
    now = time.monotonic()
    key = (ip, email.lower() if email else "")

    # 1. Comprobar backoff exponencial activo
    backoff = _backoff_state.get(key)
    if backoff and backoff.get("blocked_until", 0) > now:
        wait_left = int(backoff["blocked_until"] - now) + 1
        fail_count = backoff.get("fail_count", 5)
        logger.warning(
            "AUTH_BACKOFF: ip=%s email=%s fail_count=%d blocked_for=%ds",
            ip, email, fail_count, wait_left,
        )
        return False, wait_left, {
            "reason": "exponential_backoff",
            "fail_count": fail_count,
            "retry_after": wait_left,
            "ip": ip,
            "email": email,
        }

    # 2. Ventana deslizante: limpiar entradas antiguas
    cutoff = now - WINDOW_SECONDS
    _window_counters[key] = [t for t in _window_counters[key] if t > cutoff]

    current_count = len(_window_counters[key])
    remaining = max(0, MAX_REQUESTS - current_count - 1)  # -1 por este intento

    # 3. Comprobar limite de ventana
    if current_count >= MAX_REQUESTS:
        oldest = _window_counters[key][0] if _window_counters[key] else now
        retry_after = int(WINDOW_SECONDS - (now - oldest)) + 1
        retry_after = max(retry_after, 1)

        # Actualizar backoff para siguiente bloqueo
        fail_count = _backoff_state.get(key, {}).get("fail_count", MAX_REQUESTS)
        fail_count += 1
        backoff_time = _calculate_backoff(fail_count)
        _backoff_state[key] = {
            "blocked_until": now + backoff_time if backoff_time > 0 else 0,
            "fail_count": fail_count,
            "last_updated": now,
        }
        effective_retry = max(retry_after, int(backoff_time))

        logger.warning(
            "AUTH_RATE_LIMIT: ip=%s email=%s count=%d limit=%d retry=%ds backoff=%ds",
            ip, email, current_count, MAX_REQUESTS, retry_after, backoff_time,
        )
        return False, effective_retry, {
            "reason": "rate_limit_exceeded",
            "current_count": current_count,
            "limit": MAX_REQUESTS,
            "retry_after": effective_retry,
            "backoff_seconds": backoff_time,
            "fail_count": fail_count,
            "ip": ip,
            "email": email,
        }

    # 4. Permitido: registrar intento
    _window_counters[key].append(now)

    # Calcular reset time
    if _window_counters[key]:
        oldest = _window_counters[key][0]
        reset_at = int(oldest + WINDOW_SECONDS)
    else:
        reset_at = int(now + WINDOW_SECONDS)

    return True, 0, {
        "allowed": True,
        "current_count": current_count + 1,
        "limit": MAX_REQUESTS,
        "remaining": remaining,
        "reset_at": reset_at,
        "ip": ip,
        "email": email,
    }


def record_failed_login(ip: str, email: str) -> None:
    """
    Registra un login fallido para actualizar el backoff exponencial.
    Llamar desde el endpoint de auth despues de verificar password.
    """
    now = time.monotonic()
    key = (ip, email.lower() if email else "")

    existing = _backoff_state.get(key, {})
    fail_count = existing.get("fail_count", 0) + 1
    backoff_time = _calculate_backoff(fail_count)

    _backoff_state[key] = {
        "blocked_until": now + backoff_time if backoff_time > 0 else 0,
        "fail_count": fail_count,
        "last_updated": now,
    }

    if backoff_time > 0:
        logger.warning(
            "AUTH_BACKOFF_SET: ip=%s email=%s fail_count=%d backoff=%ds until=%s",
            ip, email, fail_count, backoff_time,
            datetime.fromtimestamp(time.time() + backoff_time).strftime("%H:%M:%S"),
        )


def reset_login_backoff(ip: str, email: str) -> None:
    """Resetea el backoff tras login exitoso."""
    key = (ip, email.lower() if email else "")
    if key in _backoff_state:
        del _backoff_state[key]
    if key in _window_counters:
        _window_counters[key] = []
    logger.info("AUTH_BACKOFF_RESET: ip=%s email=%s (login exitoso)", ip, email)


def get_backoff_state(ip: str, email: str) -> dict:
    """Retorna el estado de backoff para diagnostico/test."""
    key = (ip, email.lower() if email else "")
    now = time.monotonic()
    state = _backoff_state.get(key, {})
    window = _window_counters.get(key, [])
    cutoff = now - WINDOW_SECONDS
    recent = [t for t in window if t > cutoff]

    return {
        "ip": ip,
        "email": email,
        "fail_count": state.get("fail_count", 0),
        "blocked_until": state.get("blocked_until", 0),
        "is_blocked": state.get("blocked_until", 0) > now,
        "blocked_seconds_remaining": max(0, int(state.get("blocked_until", 0) - now)),
        "window_attempts": len(recent),
        "window_remaining": max(0, MAX_REQUESTS - len(recent)),
        "next_backoff_seconds": _calculate_backoff(state.get("fail_count", 0) + 1),
    }


class AuthRateLimitMiddleware(BaseHTTPMiddleware):
    """
    Middleware de rate-limiting especifico para endpoints /auth/login.

    Implementa:
    - 5 intentos/minuto por (IP + email)
    - Backoff exponencial tras bloqueos sucesivos
    - Headers X-RateLimit-* en todas las respuestas
    - Body JSON estructurado en respuestas 429
    """

    async def dispatch(self, request: Request, call_next):
        path = request.url.path
        method = request.method

        # Solo aplicar a POST /auth/login y similares
        if method != "POST" or path not in AUTH_PATHS:
            return await call_next(request)

        ip = _get_client_ip(request)

        # Leer email del body (sin consumir el body para el endpoint)
        email = ""
        try:
            body_bytes = await request.body()
            if body_bytes:
                body = json.loads(body_bytes)
                email = body.get("email", body.get("username", ""))
            # Reconstituir body para que el endpoint pueda leerlo
            # Starlette permite esto via _body cache
            request._body = body_bytes
        except Exception:
            email = ""

        # Verificar rate limit
        allowed, retry_after, info = check_and_record_auth_attempt(ip, email)

        if not allowed:
            reason = info.get("reason", "rate_limited")
            fail_count = info.get("fail_count", 0)
            backoff_secs = info.get("backoff_seconds", 0)

            logger.warning(
                "AUTH 429: ip=%s email=%s reason=%s retry_after=%ds fail_count=%d",
                ip, email, reason, retry_after, fail_count,
            )

            response = JSONResponse(
                status_code=429,
                content={
                    "detail": f"Demasiados intentos de login. Espera {retry_after} segundos.",
                    "error": "auth_rate_limited",
                    "retry_after_seconds": retry_after,
                    "reason": reason,
                    "fail_count": fail_count,
                    "backoff_applied_seconds": backoff_secs,
                },
                headers={
                    "Retry-After": str(retry_after),
                    "X-RateLimit-Limit": str(MAX_REQUESTS),
                    "X-RateLimit-Remaining": "0",
                    "X-RateLimit-Reset": str(int(time.time() + retry_after)),
                    "X-RateLimit-Window": str(WINDOW_SECONDS),
                    "X-RateLimit-Key": f"ip:{ip}|email:{email[:20]}",
                },
            )
            return response

        # Permitido: procesar request y agregar headers informativos
        reset_at = info.get("reset_at", int(time.time() + WINDOW_SECONDS))
        remaining = info.get("remaining", MAX_REQUESTS - 1)
        key_tag = f"ip:{ip}|email:{email[:20]}"

        response = await call_next(request)

        # Agregar headers rate-limit en respuesta (200, 401, 429 del endpoint)
        response.headers["X-RateLimit-Limit"] = str(MAX_REQUESTS)
        response.headers["X-RateLimit-Remaining"] = str(remaining)
        response.headers["X-RateLimit-Reset"] = str(reset_at)
        response.headers["X-RateLimit-Window"] = str(WINDOW_SECONDS)
        response.headers["X-RateLimit-Key"] = key_tag

        # Si el endpoint devuelve 429 (brute_force de BD), enriquecer con campos A5
        if response.status_code == 429:
            # Registrar el fallo de login en backoff state
            record_failed_login(ip, email)
            # Calcular retry_after coherente
            state_info = get_backoff_state(ip, email)
            retry_after_secs = max(
                state_info.get("blocked_seconds_remaining", WINDOW_SECONDS),
                int(response.headers.get("Retry-After", WINDOW_SECONDS)),
            )
            response.headers["Retry-After"] = str(retry_after_secs)
            response.headers["X-RateLimit-Remaining"] = "0"

        return response
