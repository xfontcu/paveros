"""Middleware de sanitizacion de inputs — PaverBD v27

Aplica TRIM a todos los campos string en el body de POST/PUT/PATCH.
Elimina caracteres de control (tabs, newlines) de campos single-line.
Previene codigos con espacios fantasma (spare_parts, work_orders, dies, etc.).

Se aplica ANTES de que la request llegue al router.
"""
import json
import logging
import re
from starlette.middleware.base import BaseHTTPMiddleware
from starlette.requests import Request
from starlette.responses import Response

logger = logging.getLogger(__name__)

# Caracteres de control a eliminar en campos single-line (no multilinea)
_CONTROL_CHARS_RE = re.compile(r"[\x00-\x08\x0b\x0c\x0e-\x1f\x7f]")

# Campos que pueden ser multilinea (description, notes, comments, etc.)
_MULTILINE_FIELDS = frozenset({
    "description", "notes", "sim_notes", "comment", "comments",
    "observation", "observations", "remarks", "detail", "details",
    "reason", "body", "content", "text", "message", "resolution",
    "instructions", "procedure", "corrective_action", "root_cause",
    "preventive_action", "action_plan", "findings", "recommendation",
})


def _sanitize_value(key: str, value):
    """Sanitiza un valor string: TRIM + limpieza de control chars."""
    if not isinstance(value, str):
        return value

    # 1. Siempre TRIM
    result = value.strip()

    # 2. Para campos single-line, eliminar tabs/newlines interiores
    key_lower = key.lower() if key else ""
    if key_lower not in _MULTILINE_FIELDS:
        # Reemplazar newlines y tabs por espacio simple
        result = result.replace("\r\n", " ").replace("\n", " ").replace("\r", " ").replace("\t", " ")
        # Eliminar caracteres de control
        result = _CONTROL_CHARS_RE.sub("", result)
        # Colapsar espacios multiples en uno solo
        result = re.sub(r" {2,}", " ", result)

    return result


def _sanitize_dict(data: dict) -> dict:
    """Recursivamente sanitiza todos los strings en un dict."""
    sanitized = {}
    for key, value in data.items():
        if isinstance(value, str):
            sanitized[key] = _sanitize_value(key, value)
        elif isinstance(value, dict):
            sanitized[key] = _sanitize_dict(value)
        elif isinstance(value, list):
            sanitized[key] = _sanitize_list(key, value)
        else:
            sanitized[key] = value
    return sanitized


def _sanitize_list(parent_key: str, data: list) -> list:
    """Recursivamente sanitiza strings dentro de una lista."""
    result = []
    for item in data:
        if isinstance(item, str):
            result.append(_sanitize_value(parent_key, item))
        elif isinstance(item, dict):
            result.append(_sanitize_dict(item))
        elif isinstance(item, list):
            result.append(_sanitize_list(parent_key, item))
        else:
            result.append(item)
    return result


class SanitizeMiddleware(BaseHTTPMiddleware):
    """Middleware que sanitiza (TRIM + control chars) todos los strings
    en el body JSON de requests POST, PUT y PATCH."""

    async def dispatch(self, request: Request, call_next) -> Response:
        if request.method in ("POST", "PUT", "PATCH"):
            content_type = request.headers.get("content-type", "")
            if "application/json" in content_type:
                try:
                    body_bytes = await request.body()
                    if body_bytes:
                        body_data = json.loads(body_bytes)
                        if isinstance(body_data, dict):
                            sanitized = _sanitize_dict(body_data)
                        elif isinstance(body_data, list):
                            sanitized = _sanitize_list("", body_data)
                        else:
                            sanitized = body_data

                        sanitized_bytes = json.dumps(sanitized, ensure_ascii=False).encode("utf-8")

                        # Recrear request con body sanitizado
                        async def receive():
                            return {"type": "http.request", "body": sanitized_bytes}

                        request._receive = receive
                except (json.JSONDecodeError, UnicodeDecodeError):
                    # Si el body no es JSON valido, dejar pasar sin cambios
                    pass
                except Exception as e:
                    logger.debug("Sanitize middleware skip: %s", e)

        return await call_next(request)
