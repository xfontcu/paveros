"""Explorador de Datos (read-only) — apartado 'Datos' tipo Access (#11, 2026-06-06).

Tres endpoints SOLO LECTURA para el explorador del Frontend:
  GET /db/tables                              -> esquemas+tablas con MS_Description y nº filas
  GET /db/table-meta/{schema}/{table}         -> columnas (MS_Description), PK, FKs (in/out)
  GET /db/table-data/{schema}/{table}?page=N  -> filas paginadas (RLS via execute_query)

SEGURIDAD:
  - L5+ (Soberano/admin) requerido — explorar el esquema es funcion de poder.
  - schema/table SIEMPRE validados contra sys.tables antes de interpolar (anti-inyeccion).
  - SELECT exclusivamente. Sin INSERT/UPDATE/DELETE/DDL.
  - execute_query aplica SESSION_CONTEXT -> las RLS policies filtran por tenant del usuario.
  - Columnas binarias (varbinary/image/timestamp) se serializan como marcador (no JSON-safe).
"""
from typing import Optional
from fastapi import APIRouter, Depends, Query, HTTPException
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level
from app.api.error_handler_fixed import catch_api_errors

router = APIRouter()

_BINARY_TYPES = {"varbinary", "binary", "image", "timestamp", "rowversion"}


def _validate_table(db: Database, schema: str, table: str) -> bool:
    """True si schema.table existe como tabla de usuario (anti-inyeccion)."""
    row = db.execute_scalar(
        """SELECT 1 FROM sys.tables t
           JOIN sys.schemas s ON t.schema_id = s.schema_id
           WHERE s.name = ? AND t.name = ? AND t.is_ms_shipped = 0""",
        [schema, table],
    )
    return row is not None


def _sanitize_rows(rows: list) -> list:
    """Convierte valores no serializables a JSON (bytes -> marcador hex truncado)."""
    out = []
    for r in rows:
        clean = {}
        for k, v in r.items():
            if isinstance(v, (bytes, bytearray, memoryview)):
                b = bytes(v)
                clean[k] = f"0x{b[:8].hex().upper()}… ({len(b)} bytes)" if b else None
            else:
                clean[k] = v
        out.append(clean)
    return out


@router.get("/tables")
@catch_api_errors
def list_tables(
    search: Optional[str] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
    _lvl=Depends(require_security_level(5)),
):
    """Lista esquemas+tablas con su MS_Description y nº de filas (fisico, sys.partitions)."""
    rows = db.execute_query(
        """SELECT s.name AS schema_name, t.name AS table_name,
                  CAST(ISNULL(ep.value, '') AS NVARCHAR(500)) AS description,
                  ISNULL(SUM(CASE WHEN p.index_id IN (0,1) THEN p.rows ELSE 0 END), 0) AS row_count
           FROM sys.tables t
           JOIN sys.schemas s ON t.schema_id = s.schema_id
           LEFT JOIN sys.extended_properties ep
                  ON ep.major_id = t.object_id AND ep.minor_id = 0 AND ep.name = 'MS_Description'
           LEFT JOIN sys.partitions p ON p.object_id = t.object_id
           WHERE t.is_ms_shipped = 0
           GROUP BY s.name, t.name, CAST(ISNULL(ep.value, '') AS NVARCHAR(500))
           ORDER BY s.name, t.name"""
    )
    if search:
        s = search.lower()
        rows = [
            r for r in rows
            if s in f"{r['schema_name']}.{r['table_name']}".lower()
            or s in (r.get("description") or "").lower()
        ]
    return {"tables": rows, "total": len(rows)}


@router.get("/table-meta/{schema_name}/{table_name}")
@catch_api_errors
def table_meta(
    schema_name: str,
    table_name: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
    _lvl=Depends(require_security_level(5)),
):
    """Columnas (con MS_Description), PK y FKs (salientes) de la tabla."""
    if not _validate_table(db, schema_name, table_name):
        raise HTTPException(status_code=404, detail="Tabla no encontrada")
    obj = f"{schema_name}.{table_name}"
    columns = db.execute_query(
        """SELECT c.column_id, c.name AS column_name, ty.name AS data_type,
                  c.max_length, c.is_nullable,
                  CAST(ISNULL(ep.value, '') AS NVARCHAR(1000)) AS description,
                  CASE WHEN pk.column_id IS NOT NULL THEN 1 ELSE 0 END AS is_pk,
                  CASE WHEN fk.parent_column_id IS NOT NULL THEN 1 ELSE 0 END AS is_fk,
                  ISNULL(OBJECT_SCHEMA_NAME(fk.referenced_object_id) + '.'
                         + OBJECT_NAME(fk.referenced_object_id), '') AS fk_references
           FROM sys.columns c
           JOIN sys.types ty ON c.user_type_id = ty.user_type_id
           LEFT JOIN sys.extended_properties ep
                  ON ep.major_id = c.object_id AND ep.minor_id = c.column_id AND ep.name = 'MS_Description'
           LEFT JOIN (
                SELECT ic.object_id, ic.column_id
                FROM sys.index_columns ic
                JOIN sys.indexes i ON i.object_id = ic.object_id AND i.index_id = ic.index_id
                WHERE i.is_primary_key = 1
           ) pk ON pk.object_id = c.object_id AND pk.column_id = c.column_id
           LEFT JOIN sys.foreign_key_columns fk
                  ON fk.parent_object_id = c.object_id AND fk.parent_column_id = c.column_id
           WHERE c.object_id = OBJECT_ID(?)
           ORDER BY c.column_id""",
        [obj],
    )
    table_desc = db.execute_scalar(
        """SELECT CAST(value AS NVARCHAR(1000)) FROM sys.extended_properties
           WHERE major_id = OBJECT_ID(?) AND minor_id = 0 AND name = 'MS_Description'""",
        [obj],
    )
    fk_in = db.execute_query(
        """SELECT OBJECT_SCHEMA_NAME(fk.parent_object_id) + '.'
                  + OBJECT_NAME(fk.parent_object_id) AS referencing_table
           FROM sys.foreign_keys fk
           WHERE fk.referenced_object_id = OBJECT_ID(?)""",
        [obj],
    )
    return {
        "schema": schema_name,
        "table": table_name,
        "description": table_desc or "",
        "columns": columns,
        "referenced_by": [r["referencing_table"] for r in fk_in],
    }


@router.get("/table-data/{schema_name}/{table_name}")
@catch_api_errors
def table_data(
    schema_name: str,
    table_name: str,
    page: int = Query(1, ge=1),
    page_size: int = Query(25, ge=1, le=100),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
    _lvl=Depends(require_security_level(5)),
):
    """Filas paginadas de la tabla (RLS via SESSION_CONTEXT; binario serializado seguro)."""
    if not _validate_table(db, schema_name, table_name):
        raise HTTPException(status_code=404, detail="Tabla no encontrada")
    # Validado contra sys.tables -> seguro interpolar con QUOTENAME-equivalente [..].
    obj = f"[{schema_name}].[{table_name}]"
    offset = (page - 1) * page_size
    total = db.execute_scalar(f"SELECT COUNT(*) AS n FROM {obj}") or 0
    rows = db.execute_query(
        f"SELECT * FROM {obj} ORDER BY (SELECT 1) OFFSET {offset} ROWS FETCH NEXT {page_size} ROWS ONLY"
    )
    return {
        "schema": schema_name,
        "table": table_name,
        "rows": _sanitize_rows(rows),
        "total": total,
        "page": page,
        "page_size": page_size,
    }
