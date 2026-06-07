"""Utilidades de bloqueo optimista para PaverOS.

Implementa el patron ETag / If-Match descrito en ADR-010 R1 y ADR-014:
  - GET retorna ETag: <base64(token_bytes)>
  - PUT/PATCH recibe If-Match: <base64>
  - Backend valida contra BD antes de ejecutar el UPDATE
  - Mismatch -> 409 Conflict con token actual en el body
  - Ausencia de If-Match en modo strict -> 428 Precondition Required

Modo de enforcement controlado por variable de entorno:
  OPTIMISTIC_LOCK_ENFORCEMENT=strict      -> If-Match obligatorio (NORMAL prod)
  OPTIMISTIC_LOCK_ENFORCEMENT=permissive  -> If-Match opcional (DEV/migracion)

Default: "strict" si SYSTEM_MODE=NORMAL, "permissive" en otro caso.
"""

import base64
import logging
import os
from typing import Optional

from fastapi import HTTPException, Request, Response

from app.database import Database
from app.utils.optimistic_locking_tables import OPTIMISTIC_LOCKING_TABLES

logger = logging.getLogger(__name__)

# Longitud esperada del token en bytes (BINARY(8) / TIMESTAMP / ROWVERSION)
_TOKEN_BYTES = 8


def _enforcement_mode() -> str:
    """Devuelve 'strict' o 'permissive' segun configuracion.

    Prioridad:
      1. settings.OPTIMISTIC_LOCK_ENFORCEMENT (cargado desde .env via pydantic) -> respetar.
      2. os.environ.OPTIMISTIC_LOCK_ENFORCEMENT (override runtime) -> respetar.
      3. os.environ.SYSTEM_MODE=NORMAL -> 'strict'.
      4. Resto -> 'permissive' (DEV, implementacion, sin setting).
    """
    try:
        from app.config import settings
        cfg = (settings.OPTIMISTIC_LOCK_ENFORCEMENT or "").lower().strip()
        if cfg in ("strict", "permissive"):
            return cfg
    except Exception:
        pass
    explicit = os.environ.get("OPTIMISTIC_LOCK_ENFORCEMENT", "").lower().strip()
    if explicit in ("strict", "permissive"):
        return explicit
    system_mode = os.environ.get("SYSTEM_MODE", "").lower().strip()
    # 2026-06-07: producción = 'normal' (legacy) o 'real' (valor del endpoint) → strict.
    return "strict" if system_mode in ("normal", "real") else "permissive"


def encode_token(token_bytes: bytes) -> str:
    """Convierte los 8 bytes del token a cadena base64 URL-safe.

    Args:
        token_bytes: Valor BINARY(8) leido de la BD.

    Returns:
        Cadena base64 estandar (con padding) para usar como ETag o If-Match.
    """
    return base64.b64encode(token_bytes).decode("ascii")


def decode_token(b64_value: str) -> bytes:
    """Decodifica una cadena base64 al bytes del token y valida longitud.

    Args:
        b64_value: Valor base64 recibido en header If-Match.

    Returns:
        bytes de 8 elementos.

    Raises:
        ValueError: Si el base64 es invalido o no tiene exactamente 8 bytes.
    """
    try:
        token_bytes = base64.b64decode(b64_value)
    except Exception as exc:
        raise ValueError(f"If-Match no es base64 valido: {b64_value!r}") from exc
    if len(token_bytes) != _TOKEN_BYTES:
        raise ValueError(
            f"If-Match decodifica a {len(token_bytes)} bytes, se esperan {_TOKEN_BYTES}"
        )
    return token_bytes


class ConflictError(HTTPException):
    """HTTP 409 Conflict — la fila fue modificada por otro usuario/proceso.

    Body estandar segun ADR-014:
        {
          "detail": "Conflict: row modified by another user",
          "current_token": "<base64_actual>",
          "table": "<schema.table>",
          "id": "<id>"
        }
    """

    def __init__(self, table: str, record_id: str, current_token: bytes) -> None:
        detail = {
            "detail": "Conflict: row modified by another user",
            "current_token": encode_token(current_token),
            "table": table,
            "id": str(record_id),
        }
        super().__init__(status_code=409, detail=detail)


def add_etag_header(response: Response, token_value: Optional[bytes]) -> None:
    """Agrega el header ETag al response con el token de concurrencia codificado.

    Si token_value es None (la tabla aun no tiene la columna o la fila no existe),
    el header no se agrega y se registra un warning de diagnostico.

    Args:
        response: Objeto Response de FastAPI.
        token_value: Bytes del token (BINARY(8)) o None.
    """
    if token_value is None:
        logger.debug("add_etag_header: token_value es None, ETag no agregado")
        return
    response.headers["ETag"] = encode_token(token_value)


def set_etag_from_row(
    response: Response,
    row: dict,
    lock_column: str = "row_version",
) -> dict:
    """Extrae lock_column del row, lo añade como ETag header y devuelve row sin esa clave.

    Patron canonico cero parches: el token de concurrencia va en el HEADER (ETag),
    NUNCA en el body JSON. Devolverlo en el body causa UnicodeDecodeError al
    serializar bytes a JSON (ej. byte 0xae en BINARY(8) no es UTF-8 valido).

    Args:
        response: Objeto Response de FastAPI.
        row: dict resultado de db.execute_query()[0]. Mutado in-place (se hace pop).
        lock_column: nombre de la columna ('row_version' o 'concurrency_token').

    Returns:
        El mismo dict row, sin la columna lock_column.
    """
    token = row.pop(lock_column, None)
    if token is not None:
        response.headers["ETag"] = encode_token(token)
    else:
        logger.debug(
            "set_etag_from_row: columna %s no presente o None en row, ETag no agregado",
            lock_column,
        )
    return row


def _fetch_current_token(
    db: Database, full_table: str, record_id: str
) -> Optional[bytes]:
    """Obtiene el token de concurrencia actual de la BD para una fila.

    Args:
        db: Instancia singleton de Database.
        full_table: 'schema.tabla' (ej. 'maintenance.work_orders').
        record_id: Valor de la clave primaria (se convierte a str).

    Returns:
        bytes del token actual, o None si la fila no existe.

    Raises:
        KeyError: Si la tabla no esta en OPTIMISTIC_LOCKING_TABLES.
        RuntimeError: Si hay error de BD al leer el token.
    """
    if full_table not in OPTIMISTIC_LOCKING_TABLES:
        raise KeyError(
            f"Tabla '{full_table}' no esta en OPTIMISTIC_LOCKING_TABLES. "
            "Registrala antes de usar validate_if_match_for()."
        )
    config = OPTIMISTIC_LOCKING_TABLES[full_table]
    lock_column = config["lock_column"]
    pk_column = config["pk_column"]
    # pyodbc devuelve ROWVERSION/TIMESTAMP como bytes
    sql = f"SELECT {lock_column} FROM {full_table} WHERE {pk_column} = ?"
    try:
        rows = db.execute_query(sql, [str(record_id)])
    except Exception as exc:
        raise RuntimeError(
            f"Error al leer token de concurrencia de {full_table}: {exc}"
        ) from exc
    if not rows:
        return None
    raw = rows[0][lock_column]
    if raw is None:
        return None
    # pyodbc puede devolver bytes o bytearray
    return bytes(raw)


def validate_if_match_for(
    request: Request,
    db: Database,
    full_table: str,
    record_id: str,
) -> None:
    """Valida el header If-Match contra el token actual en BD.

    Logica:
        1. Si If-Match esta ausente: permite continuar pero registra warning
           (compatibilidad con clientes que aun no implementan el header).
        2. Si If-Match presente y coincide con BD: OK, continua.
        3. Si If-Match presente y NO coincide con BD: raise ConflictError 409.
        4. Si la fila no existe en BD: raise HTTPException 404.

    Args:
        request: Request actual de FastAPI (para leer headers).
        db: Instancia singleton de Database.
        full_table: Clave en OPTIMISTIC_LOCKING_TABLES, p.ej. 'maintenance.work_orders'.
        record_id: Identificador de la fila a proteger.

    Raises:
        ConflictError: 409 si los tokens no coinciden.
        HTTPException 404: Si la fila no existe en BD.
        HTTPException 400: Si el header If-Match tiene formato invalido.
        HTTPException 500: Si hay error interno al leer BD.
    """
    if_match_header: Optional[str] = request.headers.get("If-Match")

    if if_match_header is None:
        mode = _enforcement_mode()
        if mode == "strict":
            raise HTTPException(
                status_code=428,
                detail={
                    "detail": "Precondition Required: If-Match header missing",
                    "table": full_table,
                    "id": str(record_id),
                    "hint": "Client must perform GET first to obtain ETag, then resend with If-Match header.",
                },
            )
        logger.info(
            "If-Match ausente en PUT/PATCH sobre %s id=%s (mode=permissive)",
            full_table,
            record_id,
        )
        return

    # Decodificar token enviado por cliente
    try:
        client_token = decode_token(if_match_header)
    except ValueError as exc:
        raise HTTPException(
            status_code=400,
            detail=f"Header If-Match invalido: {exc}",
        ) from exc

    # Leer token actual de BD
    try:
        db_token = _fetch_current_token(db, full_table, record_id)
    except KeyError as exc:
        logger.error("validate_if_match_for: %s", exc)
        raise HTTPException(
            status_code=500,
            detail=f"Tabla no configurada para bloqueo optimista: {full_table}",
        ) from exc
    except RuntimeError as exc:
        logger.error("validate_if_match_for: %s", exc)
        raise HTTPException(
            status_code=500,
            detail="Error interno al verificar concurrencia",
        ) from exc

    if db_token is None:
        raise HTTPException(
            status_code=404,
            detail=f"Recurso no encontrado: {full_table} id={record_id}",
        )

    if client_token != db_token:
        raise ConflictError(
            table=full_table,
            record_id=str(record_id),
            current_token=db_token,
        )
