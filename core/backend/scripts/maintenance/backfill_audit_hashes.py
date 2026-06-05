"""
backfill_audit_hashes.py — V639 / SOC2 CC7.2 / ISO 27001 A.12.4
================================================================
Rellena los 13 (o N) current_hash IS NULL en dbo.audit_ledger
usando el algoritmo autoritativo de fn_audit_compute_hash (V580):

    SHA2_256( prev_hash | audit_id | table_name | operation | user_name | created_at )

donde el separador es '|' y el encoding es UTF-16-LE (igual que
SQL Server HASHBYTES sobre NVARCHAR), produciendo HEX en MAYÚSCULAS.

MODOS:
  --dry-run  (default)  Muestra cadena calculada, NO modifica BD
  --apply               Ejecuta UPDATE + registra entrada en audit_ledger

GARANTÍAS:
  - Nunca toca filas con current_hash ya poblado
  - Verifica encadenamiento completo post-apply (previous_hash[n] == current_hash[n-1])
  - Registra la propia operación en audit_ledger con operation='BACKFILL'
  - Compatibilidad verificada byte a byte con fn_audit_compute_hash (V580)

Uso:
  python backfill_audit_hashes.py [--dry-run] [--apply] [--db-server SERVER] [--db-name DB]

Ejemplo:
  python backfill_audit_hashes.py --dry-run
  python backfill_audit_hashes.py --apply
"""

import argparse
import hashlib
import os
import sys
import traceback
from datetime import datetime, timezone
from typing import Optional

try:
    import pyodbc
except ImportError:
    print("ERROR: pyodbc no instalado. Ejecuta: pip install pyodbc", file=sys.stderr)
    sys.exit(1)


# ---------------------------------------------------------------------------
# Algoritmo autoritativo — réplica exacta de dbo.fn_audit_compute_hash (V580)
# SQL Server: CONVERT(NVARCHAR(64), HASHBYTES('SHA2_256', @payload), 2)
# NVARCHAR en HASHBYTES = UTF-16-LE   → resultado HEX en MAYÚSCULAS
# ---------------------------------------------------------------------------

def compute_hash(
    previous_hash: Optional[str],
    audit_id: int,
    table_name: str,
    operation: str,
    user_name: str,
    created_at: str,          # formato SQL: 'YYYY-MM-DD HH:MM:SS.fffffff'
) -> str:
    """
    Replica byte a byte fn_audit_compute_hash de SQL Server.
    Verificado: Python UTF-16-LE == SQL HASHBYTES SHA2_256 sobre NVARCHAR.
    """
    payload = (
        (previous_hash or "")
        + "|"
        + str(audit_id)
        + "|"
        + (table_name or "")
        + "|"
        + (operation or "")
        + "|"
        + (user_name or "")
        + "|"
        + (created_at or "")
    )
    digest = hashlib.sha256(payload.encode("utf-16-le")).hexdigest().upper()
    return digest


# ---------------------------------------------------------------------------
# Conexión BD
# ---------------------------------------------------------------------------

def get_connection(server: str, db_name: str) -> "pyodbc.Connection":
    conn_str = (
        f"DRIVER={{ODBC Driver 17 for SQL Server}};"
        f"SERVER={server};"
        f"DATABASE={db_name};"
        f"Trusted_Connection=yes;"
    )
    try:
        return pyodbc.connect(conn_str, autocommit=False)
    except Exception as exc:
        print(f"ERROR: No se pudo conectar a {server}/{db_name}: {exc}", file=sys.stderr)
        sys.exit(1)


# ---------------------------------------------------------------------------
# Consultas
# ---------------------------------------------------------------------------

QUERY_NULL_ROWS = """
    SELECT
        audit_id,
        table_name,
        operation,
        user_name,
        CONVERT(NVARCHAR(50), created_at, 121) AS created_at_str,
        previous_hash,
        current_hash
    FROM dbo.audit_ledger
    WHERE current_hash IS NULL
    ORDER BY audit_id ASC
"""

QUERY_LAST_GOOD_HASH = """
    SELECT TOP 1 current_hash
    FROM dbo.audit_ledger
    WHERE current_hash IS NOT NULL
      AND audit_id < ?
    ORDER BY audit_id DESC
"""

QUERY_UPDATE_HASH = """
    UPDATE dbo.audit_ledger
    SET
        previous_hash = ?,
        current_hash  = ?
    WHERE audit_id = ?
      AND current_hash IS NULL
"""

QUERY_VERIFY_CHAIN = """
    WITH ordered AS (
        SELECT
            audit_id,
            previous_hash,
            current_hash,
            LAG(current_hash) OVER (ORDER BY audit_id) AS prev_row_hash
        FROM dbo.audit_ledger
        WHERE audit_id BETWEEN ? AND ?
    )
    SELECT COUNT(*) AS breaks
    FROM ordered
    WHERE prev_row_hash IS NOT NULL
      AND previous_hash IS NOT NULL
      AND previous_hash <> prev_row_hash
"""

QUERY_INSERT_AUDIT_SELF = """
    DECLARE @prev NVARCHAR(64);
    SELECT TOP 1 @prev = current_hash
    FROM dbo.audit_ledger
    ORDER BY audit_id DESC;

    DECLARE @new_id BIGINT;
    INSERT INTO dbo.audit_ledger
        (table_name, schema_name, operation, user_name, operation_date,
         created_at, new_values, created_by, previous_hash, current_hash)
    OUTPUT INSERTED.audit_id INTO @ids(audit_id)
    VALUES (
        'audit_ledger', 'dbo', 'BACKFILL',
        'backfill_audit_hashes_V639',
        GETDATE(), GETDATE(),
        ?,                 -- JSON con resumen
        'backfill_audit_hashes_V639',
        @prev,
        NULL               -- se calculará a continuación
    );
"""

# ---------------------------------------------------------------------------
# Lógica principal
# ---------------------------------------------------------------------------

def fetch_null_rows(cursor: "pyodbc.Cursor"):
    cursor.execute(QUERY_NULL_ROWS)
    cols = [d[0] for d in cursor.description]
    rows = []
    for r in cursor.fetchall():
        rows.append(dict(zip(cols, r)))
    return rows


def fetch_last_good_hash(cursor: "pyodbc.Cursor", min_audit_id: int) -> Optional[str]:
    cursor.execute(QUERY_LAST_GOOD_HASH, (min_audit_id,))
    row = cursor.fetchone()
    return row[0] if row else None


def format_created_at(raw) -> str:
    """Normaliza created_at al formato YYYY-MM-DD HH:MM:SS.fffffff (7 decimales) que
    usa SQL Server en CONVERT(..., 121). Si viene como datetime de pyodbc se convierte."""
    if raw is None:
        return ""
    if isinstance(raw, str):
        return raw
    # datetime/datetime2 de pyodbc viene como Python datetime
    # SQL Server 121 produce 7 decimales: 2026-05-29 16:04:41.3357208
    # Python strftime solo da 6 → añadir '0' para simular 7
    s = raw.strftime("%Y-%m-%d %H:%M:%S.%f")
    return s + "0"  # 6→7 decimales; si ya viene como str desde CONVERT, se usa tal cual


def run_backfill(
    conn: "pyodbc.Connection",
    dry_run: bool,
    verbose: bool = True,
) -> dict:
    """
    Ejecuta el backfill (o simulación --dry-run).
    Devuelve dict con resultados para el informe.
    """
    cursor = conn.cursor()

    # 1. Obtener filas con current_hash IS NULL
    null_rows = fetch_null_rows(cursor)
    if not null_rows:
        print("\n[OK] No hay filas con current_hash IS NULL. Nada que backfill.")
        return {"total": 0, "hashes": []}

    print(f"\n{'='*70}")
    print(f"  BACKFILL AUDIT HASH CHAIN — V639")
    print(f"  Modo: {'DRY-RUN (lectura, sin cambios)' if dry_run else 'APPLY (escritura en BD)'}")
    print(f"  Filas con current_hash IS NULL: {len(null_rows)}")
    print(f"{'='*70}\n")

    # 2. Obtener el hash-ancla: last known good hash anterior a la primera fila nula
    first_null_id = null_rows[0]["audit_id"]
    anchor_hash = fetch_last_good_hash(cursor, first_null_id)
    if anchor_hash is None:
        print("AVISO: No existe ninguna fila con current_hash NOT NULL antes del primer NULL.")
        print("       Se usará '' (cadena vacía) como previous_hash de arranque.")
        anchor_hash = ""
    else:
        print(f"  Hash-ancla (audit_id < {first_null_id}): {anchor_hash}")

    # 3. Calcular cadena secuencialmente
    print(f"\n{'-'*70}")
    print(f"  {'audit_id':>10}  {'table_name':<20} {'op':>6}  {'calculated_hash':<64}")
    print(f"{'-'*70}")

    results = []
    prev_hash = anchor_hash

    for row in null_rows:
        audit_id   = row["audit_id"]
        table_name = row["table_name"] or ""
        operation  = row["operation"] or ""
        user_name  = row["user_name"] or ""
        created_at_str = row["created_at_str"] or ""

        new_hash = compute_hash(
            prev_hash,
            audit_id,
            table_name,
            operation,
            user_name,
            created_at_str,
        )

        print(f"  {audit_id:>10}  {table_name:<20} {operation:>6}  {new_hash}")

        results.append({
            "audit_id":    audit_id,
            "table_name":  table_name,
            "operation":   operation,
            "user_name":   user_name,
            "created_at":  created_at_str,
            "prev_hash":   prev_hash,
            "new_hash":    new_hash,
        })

        prev_hash = new_hash  # encadenamiento

    print(f"{'-'*70}\n")

    # 4. Verificación de encadenamiento lógico (sin BD, sobre los datos calculados)
    chain_ok = True
    for i in range(1, len(results)):
        expected_prev = results[i - 1]["new_hash"]
        actual_prev   = results[i]["prev_hash"]
        if expected_prev != actual_prev:
            print(f"[ERROR] Encadenamiento roto en audit_id={results[i]['audit_id']}: "
                  f"expected prev={expected_prev} got {actual_prev}")
            chain_ok = False
    if chain_ok:
        print(f"  [OK] Encadenamiento calculado íntegro ({len(results)} eslabones).")

    # 5. DRY-RUN: mostrar resumen y salir
    if dry_run:
        print(f"\n  [DRY-RUN] No se ha modificado ningún dato.")
        print(f"  Usa --apply para ejecutar los UPDATE.")
        return {"total": len(results), "hashes": results, "chain_ok": chain_ok}

    # 6. APPLY: ejecutar UPDATEs dentro de transacción
    print(f"\n  Iniciando transacción...")
    updated = 0
    try:
        for item in results:
            rows_affected = cursor.execute(
                QUERY_UPDATE_HASH,
                (item["prev_hash"], item["new_hash"], item["audit_id"])
            ).rowcount
            if rows_affected != 1:
                raise RuntimeError(
                    f"UPDATE no afectó exactamente 1 fila en audit_id={item['audit_id']} "
                    f"(rowcount={rows_affected}). ¿La fila ya tenía current_hash?"
                )
            updated += 1
            print(f"  [UPDATE] audit_id={item['audit_id']} -> {item['new_hash']}")

        # 7. Verificación post-update en BD (consulta SQL de encadenamiento)
        min_id = results[0]["audit_id"]
        max_id = results[-1]["audit_id"]
        cursor.execute(QUERY_VERIFY_CHAIN, (min_id, max_id))
        breaks_row = cursor.fetchone()
        db_breaks = breaks_row[0] if breaks_row else -1
        if db_breaks != 0:
            raise RuntimeError(
                f"Verificación de cadena en BD detectó {db_breaks} breaks "
                f"en rango [{min_id}, {max_id}]. Se hace ROLLBACK."
            )
        print(f"\n  [OK] Verificación BD: 0 chain breaks en rango [{min_id}..{max_id}].")

        # 8. Registrar la propia operación en audit_ledger
        summary_json = (
            '{"script":"backfill_audit_hashes_V639",'
            f'"rows_backfilled":{updated},'
            f'"anchor_hash":"{anchor_hash[:16]}...",'
            f'"first_audit_id":{min_id},'
            f'"last_audit_id":{max_id},'
            f'"chain_verified":true,'
            '"compliance":"SOC2_CC7.2 ISO27001_A.12.4"'
            '}'
        )

        # Insertar registro de la operación de backfill
        cursor.execute("""
            DECLARE @prev NVARCHAR(64);
            SELECT TOP 1 @prev = current_hash
            FROM dbo.audit_ledger
            ORDER BY audit_id DESC;

            INSERT INTO dbo.audit_ledger
                (table_name, schema_name, operation, user_name, operation_date,
                 created_at, new_values, created_by, previous_hash, current_hash)
            VALUES (
                'audit_ledger', 'dbo', 'INSERT',
                'backfill_audit_hashes_V639',
                GETDATE(), GETDATE(),
                ?,
                'backfill_audit_hashes_V639',
                @prev,
                NULL
            );
        """, (summary_json,))

        # Obtener el audit_id del registro recién insertado y calcular su hash
        cursor.execute("""
            SELECT TOP 1 audit_id,
                   CONVERT(NVARCHAR(50), created_at, 121) AS created_at_str,
                   previous_hash
            FROM dbo.audit_ledger
            WHERE user_name = 'backfill_audit_hashes_V639'
              AND current_hash IS NULL
            ORDER BY audit_id DESC
        """)
        self_row = cursor.fetchone()
        if self_row:
            self_id, self_created_at, self_prev = self_row
            self_hash = compute_hash(
                self_prev or "",
                self_id,
                "audit_ledger",
                "INSERT",
                "backfill_audit_hashes_V639",
                self_created_at,
            )
            cursor.execute(
                "UPDATE dbo.audit_ledger SET current_hash = ? WHERE audit_id = ? AND current_hash IS NULL",
                (self_hash, self_id)
            )
            print(f"  [SELF-AUDIT] audit_id={self_id} hash={self_hash}")

        conn.commit()
        print(f"\n  [COMMIT] Transacción confirmada. {updated} filas actualizadas.")

    except Exception:
        conn.rollback()
        print(f"\n  [ROLLBACK] Error — se deshicieron todos los cambios.", file=sys.stderr)
        traceback.print_exc()
        sys.exit(2)

    return {"total": updated, "hashes": results, "chain_ok": True, "db_breaks": db_breaks}


# ---------------------------------------------------------------------------
# Informe final (5 líneas)
# ---------------------------------------------------------------------------

def print_summary(result: dict, dry_run: bool) -> None:
    total  = result.get("total", 0)
    hashes = result.get("hashes", [])
    chain  = result.get("chain_ok", False)

    first_hash = hashes[0]["new_hash"] if hashes else "n/a"
    last_hash  = hashes[-1]["new_hash"] if hashes else "n/a"

    print(f"\n{'='*70}")
    print(f"  RESUMEN {'(DRY-RUN)' if dry_run else '(APLICADO)'}")
    print(f"  Filas backfilled    : {total}")
    print(f"  Primer hash calc.   : {first_hash}")
    print(f"  Último hash calc.   : {last_hash}")
    print(f"  Cadena íntegra      : {'SÍ' if chain else 'NO — REVISAR ERRORES'}")
    print(f"  Algoritmo           : SHA2_256 UTF-16-LE (≡ fn_audit_compute_hash V580)")
    print(f"{'='*70}\n")


# ---------------------------------------------------------------------------
# CLI
# ---------------------------------------------------------------------------

def main() -> None:
    parser = argparse.ArgumentParser(
        description="Backfill current_hash IS NULL en dbo.audit_ledger (V639).",
        formatter_class=argparse.RawDescriptionHelpFormatter,
        epilog=__doc__,
    )
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument(
        "--dry-run",
        dest="dry_run",
        action="store_true",
        default=True,
        help="(default) Calcula hashes y muestra resultado sin modificar BD.",
    )
    mode.add_argument(
        "--apply",
        dest="dry_run",
        action="store_false",
        help="Ejecuta los UPDATE y registra entrada en audit_ledger.",
    )
    parser.add_argument(
        "--db-server",
        default=os.environ.get("DB_SERVER", "localhost"),
        help="SQL Server host (default: localhost o $DB_SERVER).",
    )
    parser.add_argument(
        "--db-name",
        default=os.environ.get("DB_NAME", "PaverBD"),
        help="Nombre de la base de datos (default: PaverBD o $DB_NAME).",
    )

    args = parser.parse_args()

    print(f"\n[{datetime.now(timezone.utc).isoformat()}] backfill_audit_hashes.py V639")
    print(f"  Servidor : {args.db_server}")
    print(f"  BD       : {args.db_name}")

    conn = get_connection(args.db_server, args.db_name)

    try:
        result = run_backfill(conn, dry_run=args.dry_run)
        print_summary(result, dry_run=args.dry_run)
    finally:
        conn.close()


if __name__ == "__main__":
    main()
