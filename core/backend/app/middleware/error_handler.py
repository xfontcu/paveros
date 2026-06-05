"""Middleware de manejo de errores - PaverBD
Captura excepciones no controladas (especialmente de SQL Server) y devuelve
mensajes sanitizados al operador. NUNCA expone errores raw de BD al cliente.

Cada error genera un support_code basado en timestamp para que IT pueda
correlacionar el log completo con la incidencia reportada por planta.
"""
import time
import logging
import traceback

from starlette.middleware.base import BaseHTTPMiddleware
from starlette.requests import Request
from starlette.responses import JSONResponse

logger = logging.getLogger(__name__)

# ── Mapa de códigos de error SQL Server → mensaje amigable (ES) ──────────
_SQL_ERROR_MAP = {
    547:  "Dato no v\u00e1lido: revise los campos obligatorios",
    2627: "Este registro ya existe",
    2601: "Este registro ya existe",
    515:  "Falta un campo obligatorio",
    8152: "Texto demasiado largo",
    1205: "Conflicto temporal, reintente en unos segundos",
    4060: "Servicio no disponible temporalmente",
}

# Errores que indican problemas transitorios (el operador puede reintentar)
_TRANSIENT_CODES = {1205, 4060}


def _generate_support_code():
    """Genera un c\u00f3digo de soporte basado en timestamp para correlaci\u00f3n con logs."""
    return f"SUP-{int(time.time() * 1000) % 10_000_000_000}"


def _extract_sql_error_number(exc):
    """Extrae el n\u00famero de error de SQL Server de una excepci\u00f3n pyodbc.

    pyodbc almacena los errores en exc.args como lista de tuplas:
    [(sqlstate, native_error_code, message, ...), ...]
    """
    args = getattr(exc, "args", None)
    if not args:
        return None, None
    # pyodbc: args es una tupla (sqlstate, native_code, message)
    # o a veces una cadena
    if isinstance(args, (list, tuple)) and len(args) >= 2:
        # Primer intento: args directos (sqlstate, code, msg)
        if isinstance(args[1], int):
            return args[1], str(args[2]) if len(args) > 2 else str(exc)
    # Buscar en la cadena del error
    error_str = str(exc)
    # Patr\u00f3n com\u00fan: [Microsoft][ODBC ...][SQL Server]...(547)
    import re
    match = re.search(r"\((\d+)\)", error_str)
    if match:
        return int(match.group(1)), error_str
    return None, error_str


def _extract_constraint_name(error_msg):
    """Intenta extraer el nombre de la constraint de un mensaje de error SQL Server.

    Ejemplo: 'The INSERT statement conflicted with the CHECK constraint "CK_status_valid".'
    """
    if not error_msg:
        return None
    import re
    match = re.search(r'constraint\s+"([^"]+)"', error_msg, re.IGNORECASE)
    if match:
        return match.group(1)
    return None


def _friendly_message_for_sql(error_number, raw_message):
    """Construye un mensaje amigable a partir del c\u00f3digo de error SQL."""
    base_msg = _SQL_ERROR_MAP.get(error_number)
    if base_msg:
        # Para constraint violations (547), intentar dar m\u00e1s contexto
        if error_number == 547:
            constraint = _extract_constraint_name(raw_message)
            if constraint:
                return f"{base_msg} ({constraint})"
        return base_msg
    return None


class ErrorHandlerMiddleware(BaseHTTPMiddleware):
    """Middleware externo que captura excepciones y devuelve respuestas JSON sanitizadas.

    - Loguea el error completo server-side (con traceback).
    - Devuelve al cliente solo el mensaje amigable + support_code.
    - Para errores SQL conocidos, mapea a mensaje en espa\u00f1ol.
    - Para errores desconocidos, devuelve mensaje gen\u00e9rico.
    """

    async def dispatch(self, request: Request, call_next):
        try:
            return await call_next(request)
        except Exception as exc:
            support_code = _generate_support_code()
            status_code = 500

            # Intentar detectar error de pyodbc / SQL Server
            exc_type = type(exc).__module__ + "." + type(exc).__name__
            error_number, raw_message = _extract_sql_error_number(exc)

            friendly = None
            if error_number is not None:
                friendly = _friendly_message_for_sql(error_number, raw_message)
                # Errores de validaci\u00f3n del cliente -> 400/409
                if error_number in (547, 515, 8152):
                    status_code = 400
                elif error_number in (2627, 2601):
                    status_code = 409
                elif error_number in _TRANSIENT_CODES:
                    status_code = 503

            if not friendly:
                friendly = "Error interno del servidor. Contacte con soporte t\u00e9cnico."

            # Log completo server-side (SIEMPRE)
            logger.error(
                "ERROR NO CONTROLADO [%s] %s %s | sql_error=%s | %s\n%s",
                support_code,
                request.method,
                request.url.path,
                error_number,
                exc,
                traceback.format_exc(),
            )

            return JSONResponse(
                status_code=status_code,
                content={
                    "detail": friendly,
                    "support_code": support_code,
                },
            )
