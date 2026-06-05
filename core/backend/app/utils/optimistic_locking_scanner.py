"""Auto-scanner de endpoints protegidos por validate_if_match_for.

Escanea las rutas FastAPI en runtime y popula dbo.optimistic_locking_endpoints_registry
con los endpoints PUT/PATCH/DELETE que invocan validate_if_match_for. Garantiza
coherencia codigo <-> BD sin manual INSERTs.

Invocado desde main.py startup_handler tras la inicializacion del pool BD.
"""
from __future__ import annotations

import inspect
import json
import logging
import re
from typing import Optional

from fastapi import FastAPI
from fastapi.routing import APIRoute

from app.database import Database

logger = logging.getLogger(__name__)

# Captura: validate_if_match_for(request, db, "schema.table", id) — soporta " o '
_VALIDATE_PATTERN = re.compile(
    r"""validate_if_match_for\s*\(\s*[^,]+,\s*[^,]+,\s*["']([^"']+)["']""",
    re.MULTILINE,
)

_WRITE_METHODS = {"PUT", "PATCH", "DELETE"}


def scan_protected_endpoints(app: FastAPI) -> list[dict]:
    """Escanea rutas FastAPI y extrae endpoints con validate_if_match_for.

    Returns lista de dicts con keys: schema_name, table_name, http_method,
    endpoint_path, source_file, source_function.
    """
    protected: list[dict] = []
    seen: set[tuple[str, str]] = set()

    for route in app.routes:
        if not isinstance(route, APIRoute):
            continue
        if not route.methods:
            continue
        write_methods = route.methods & _WRITE_METHODS
        if not write_methods:
            continue
        # Unwrap decoradores (@catch_api_errors, @handle_api_error, etc.) para
        # obtener la funcion real del endpoint — sin esto getsource/getsourcefile
        # devuelven el wrapper (e.g. error_handler_fixed.py) en lugar del router.
        try:
            real_endpoint = inspect.unwrap(route.endpoint)
        except ValueError:
            real_endpoint = route.endpoint

        try:
            source = inspect.getsource(real_endpoint)
        except (OSError, TypeError):
            continue
        matches = list(_VALIDATE_PATTERN.finditer(source))
        if not matches:
            continue

        try:
            source_file_abs = inspect.getsourcefile(real_endpoint) or ""
        except TypeError:
            source_file_abs = ""
        source_file = _normalize_source(source_file_abs)
        function_name = real_endpoint.__name__

        for method in sorted(write_methods):
            for match in matches:
                full_table = match.group(1)
                if "." not in full_table:
                    continue
                schema, table = full_table.split(".", 1)
                key = (method, route.path)
                if key in seen:
                    continue
                seen.add(key)
                protected.append({
                    "schema_name": schema,
                    "table_name": table,
                    "http_method": method,
                    "endpoint_path": route.path,
                    "source_file": source_file,
                    "source_function": function_name,
                })
    return protected


def _normalize_source(absolute_path: str) -> str:
    """Reduce path absoluto a relativo desde routes/ (estable cross-machine)."""
    if not absolute_path:
        return ""
    norm = absolute_path.replace("\\", "/")
    marker = "/routes/"
    idx = norm.find(marker)
    if idx >= 0:
        return norm[idx + 1:]  # "routes/work_orders.py"
    return norm.rsplit("/", 1)[-1]


def sync_registry_to_db(db: Database, scanned: list[dict]) -> dict:
    """Sync bidireccional: upsert + delete orphans (codigo es fuente de verdad).

    MERGE con WHEN NOT MATCHED BY SOURCE elimina entradas en BD que ya no
    existen en codigo (paths cambiados, endpoints removidos, etc.). Garantiza
    que el registry refleja exactamente el codigo en runtime.

    Returns dict con: scanned_count, total_in_db, removed_orphans.
    """
    if not scanned:
        # Si scan vacio, NO borrar nada de BD (probable bug en scanner)
        rows = db.execute_query("SELECT COUNT(*) AS cnt FROM dbo.optimistic_locking_endpoints_registry")
        total = rows[0]["cnt"] if rows else 0
        return {"scanned_count": 0, "total_in_db": total, "removed_orphans": 0, "warning": "scanned vacio, sync skipped"}

    payload = json.dumps(scanned)
    sql_merge = """
        MERGE dbo.optimistic_locking_endpoints_registry AS tgt
        USING (
            SELECT
                j.schema_name, j.table_name, j.http_method,
                j.endpoint_path, j.source_file, j.source_function
            FROM OPENJSON(?) WITH (
                schema_name     NVARCHAR(128) '$.schema_name',
                table_name      NVARCHAR(128) '$.table_name',
                http_method     VARCHAR(10)   '$.http_method',
                endpoint_path   NVARCHAR(300) '$.endpoint_path',
                source_file     NVARCHAR(300) '$.source_file',
                source_function NVARCHAR(150) '$.source_function'
            ) j
        ) AS src
        ON tgt.http_method = src.http_method AND tgt.endpoint_path = src.endpoint_path
        WHEN MATCHED AND (
            tgt.schema_name     <> src.schema_name OR
            tgt.table_name      <> src.table_name OR
            tgt.source_file     <> src.source_file OR
            tgt.source_function <> src.source_function
        ) THEN UPDATE SET
            schema_name     = src.schema_name,
            table_name      = src.table_name,
            source_file     = src.source_file,
            source_function = src.source_function,
            notes           = N'Auto-sync startup'
        WHEN NOT MATCHED BY TARGET THEN
            INSERT (schema_name, table_name, http_method, endpoint_path, source_file, source_function, notes)
            VALUES (src.schema_name, src.table_name, src.http_method, src.endpoint_path, src.source_file, src.source_function, N'Auto-sync startup')
        WHEN NOT MATCHED BY SOURCE THEN
            DELETE;
    """
    try:
        db.execute_non_query(sql_merge, [payload])
    except Exception as exc:
        logger.error("optimistic_locking_scanner sync MERGE failed: %s", exc)
        return {"scanned_count": len(scanned), "total_in_db": -1, "removed_orphans": -1, "error": str(exc)}

    rows = db.execute_query("SELECT COUNT(*) AS cnt FROM dbo.optimistic_locking_endpoints_registry")
    total = rows[0]["cnt"] if rows else 0
    return {
        "scanned_count": len(scanned),
        "total_in_db": total,
    }


def run_startup_sync(app: FastAPI, db: Database) -> Optional[dict]:
    """Punto de entrada para main.py startup_handler.

    NO levanta excepcion para no bloquear startup si la BD esta caida o tabla
    no existe (ej. ambiente sin V406 aplicada). Log warning y continuar.
    """
    try:
        scanned = scan_protected_endpoints(app)
    except Exception as exc:
        logger.warning("optimistic_locking_scanner scan failed: %s", exc)
        return None
    try:
        result = sync_registry_to_db(db, scanned)
        logger.info(
            "Optimistic locking registry sync: scanned=%d, total_in_db=%d",
            result.get("scanned_count", 0), result.get("total_in_db", 0),
        )
        return result
    except Exception as exc:
        logger.warning("optimistic_locking_scanner sync failed: %s", exc)
        return None
