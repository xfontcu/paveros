"""Explorador de Datos (read-only) — apartado 'Datos' tipo Access (#11, 2026-06-06).

Tres endpoints SOLO LECTURA para el explorador del Frontend:
  GET /db/tables                              -> esquemas+tablas con MS_Description
  GET /db/table-meta/{schema}/{table}         -> columnas (MS_Description), PK, FKs (in/out)
  GET /db/table-data/{schema}/{table}?page=N  -> filas paginadas (RLS via execute_query)

SEGURIDAD:
  - L5+ (Soberano/admin) requerido — explorar el esquema es funcion de poder.
  - schema/table SIEMPRE validados contra sys.tables antes de interpolar (anti-inyeccion).
  - SELECT exclusivamente. Sin INSERT/UPDATE/DELETE/DDL.
  - execute_query aplica SESSION_CONTEXT -> las RLS policies filtran por tenant del usuario.
  - Columnas binarias (varbinary/image/timestamp) se serializan como marcador (no JSON-safe).

RENDIMIENTO (medido en SSMS, 1001 tablas):
  - JOIN a sys.extended_properties POR FILA = 36 s (nested-loop sobre vista de metadatos).
  - row_count via sys.dm_db_partition_stats GROUP BY = +8 s.
  -> Patron: tablas/columnas SIN ep (174ms / 403ms) + descripciones en UNA query (68ms / 8ms),
     merge en Python por object_id / column_id. row_count NO en la lista (aparece al abrir
     la tabla via 'total' de table-data, estilo Access). Lista completa ~250 ms.
"""
from typing import Optional
from fastapi import APIRouter, Depends, Query, HTTPException
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level
from app.api.error_handler_fixed import catch_api_errors

router = APIRouter()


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
    """Lista esquemas+tablas con su MS_Description (merge en Python; sin ep JOIN por fila)."""
    rows = db.execute_query(
        """SELECT t.object_id AS oid, s.name AS schema_name, t.name AS table_name
           FROM sys.tables t
           JOIN sys.schemas s ON t.schema_id = s.schema_id
           WHERE t.is_ms_shipped = 0
           ORDER BY s.name, t.name"""
    )
    descs = db.execute_query(
        """SELECT major_id AS oid, CAST(value AS NVARCHAR(500)) AS description
           FROM sys.extended_properties
           WHERE class = 1 AND minor_id = 0 AND name = 'MS_Description'"""
    )
    dmap = {d["oid"]: d["description"] for d in descs}
    tables = [
        {
            "schema_name": r["schema_name"],
            "table_name": r["table_name"],
            "description": dmap.get(r["oid"], ""),
        }
        for r in rows
    ]
    if search:
        s = search.lower()
        tables = [
            t for t in tables
            if s in f"{t['schema_name']}.{t['table_name']}".lower()
            or s in (t["description"] or "").lower()
        ]
    return {"tables": tables, "total": len(tables)}


@router.get("/table-meta/{schema_name}/{table_name}")
@catch_api_errors
def table_meta(
    schema_name: str,
    table_name: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
    _lvl=Depends(require_security_level(5)),
):
    """Columnas (con MS_Description), PK y FKs (in/out). Descripciones via merge (sin ep JOIN)."""
    if not _validate_table(db, schema_name, table_name):
        raise HTTPException(status_code=404, detail="Tabla no encontrada")
    obj = f"{schema_name}.{table_name}"
    columns = db.execute_query(
        """SELECT c.column_id, c.name AS column_name, ty.name AS data_type,
                  c.max_length, c.is_nullable,
                  CASE WHEN pk.column_id IS NOT NULL THEN 1 ELSE 0 END AS is_pk,
                  CASE WHEN fk.parent_column_id IS NOT NULL THEN 1 ELSE 0 END AS is_fk,
                  ISNULL(OBJECT_SCHEMA_NAME(fk.referenced_object_id) + '.'
                         + OBJECT_NAME(fk.referenced_object_id), '') AS fk_references
           FROM sys.columns c
           JOIN sys.types ty ON c.user_type_id = ty.user_type_id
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
    # Descripciones de tabla (minor_id=0) y columnas (minor_id=column_id) en UNA query.
    descs = db.execute_query(
        """SELECT minor_id, CAST(value AS NVARCHAR(1000)) AS description
           FROM sys.extended_properties
           WHERE major_id = OBJECT_ID(?) AND class = 1 AND name = 'MS_Description'""",
        [obj],
    )
    dmap = {d["minor_id"]: d["description"] for d in descs}
    for c in columns:
        c["description"] = dmap.get(c["column_id"], "")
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
        "description": dmap.get(0, ""),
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
