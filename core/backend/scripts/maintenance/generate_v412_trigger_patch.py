"""
Genera V412_fix_audit_triggers_global_zero_rowcount.sql con ALTER TRIGGER
para todos los triggers `tr_*_audit` que insertan a `dbo.audit_ledger` y NO
tienen el guard `IF @@ROWCOUNT = 0 RETURN`.

Causa raíz (bug sistémico):
  Cuando UPDATE o DELETE no afecta filas, `inserted` y `deleted` quedan
  vacías → @op = NULL → INSERT en audit_ledger viola NOT NULL.

Fix homogéneo:
  Tomar OBJECT_DEFINITION de cada trigger (CREATE TRIGGER ...) y producir el
  ALTER TRIGGER correspondiente:
    1. CREATE → ALTER.
    2. Insertar `IF @@ROWCOUNT = 0 RETURN;` justo después del primer
       `AS BEGIN` (o `AS\n BEGIN`).
    3. Insertar `IF @op IS NULL RETURN;` justo después del DECLARE @op
       (guard defensivo extra, por si el CASE no cubre algún caso).

Se valida que cada trigger contiene la firma típica VBA antes de patchear.
Si no encaja, se ignora con WARN (no se introduce ALTER potencialmente
dañino sin patrón verificable).
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

import pyodbc


CONN_STR = (
    "Driver={ODBC Driver 17 for SQL Server};"
    "Server=localhost;Database=PaverBD;Trusted_Connection=yes;"
)

OUT_FILE = Path(r"F:\PaverOS\GrupoPaver\core\database\migrations\V412_fix_audit_triggers_global_zero_rowcount.sql")


# Regex robustos. Toleramos variaciones de whitespace y mayúsculas.
# Captura todo desde "CREATE TRIGGER" hasta el nombre del trigger (con o sin
# schema), para reemplazarlo con "ALTER TRIGGER [schema].[name]" completo.
_RX_CREATE_TRIGGER_WITH_NAME = re.compile(
    r"\bCREATE\s+TRIGGER\s+(?:\[?(\w+)\]?\.)?\[?(\w+)\]?",
    re.IGNORECASE,
)
_RX_AS_BEGIN = re.compile(
    r"(\bAS\s+BEGIN\b)",
    re.IGNORECASE,
)
_RX_GUARD_PRESENT = re.compile(
    r"@@ROWCOUNT\s*=\s*0\s+RETURN",
    re.IGNORECASE,
)
_RX_DECLARE_OP = re.compile(
    r"(DECLARE\s+@op\s+NVARCHAR\(\d+\)\s*=\s*CASE[\s\S]*?END\b)",
    re.IGNORECASE,
)


def patch_definition(
    definition: str,
    trg_schema: str,
    trg_name: str,
) -> tuple[str | None, str]:
    """Devuelve (alter_sql, status). status ∈ {'ok','already_patched','no_pattern','no_as_begin'}.

    Reescribe `CREATE TRIGGER ...nombre...` con `ALTER TRIGGER [schema].[name]`
    forzando schema correcto (OBJECT_DEFINITION a veces omite el prefijo y SQL
    Server entonces queda en schema default, causando error 208).
    """
    if _RX_GUARD_PRESENT.search(definition):
        return None, "already_patched"

    m_create = _RX_CREATE_TRIGGER_WITH_NAME.search(definition)
    if not m_create:
        return None, "no_create_keyword"

    # Reemplazo completo: "CREATE TRIGGER ... <name>" → "ALTER TRIGGER [schema].[name]".
    altered = (
        definition[:m_create.start()]
        + f"ALTER TRIGGER [{trg_schema}].[{trg_name}]"
        + definition[m_create.end():]
    )

    # Insertar guard tras AS BEGIN.
    m_asbegin = _RX_AS_BEGIN.search(altered)
    if not m_asbegin:
        return None, "no_as_begin"

    guard = "\n    IF @@ROWCOUNT = 0 RETURN;  -- V412 fix audit 0-row\n"
    altered = altered[:m_asbegin.end()] + guard + altered[m_asbegin.end():]

    # Guard adicional tras DECLARE @op (si existe).
    m_decop = _RX_DECLARE_OP.search(altered)
    if m_decop:
        defensive = "\n    IF @op IS NULL RETURN;  -- V412 guard defensivo\n"
        altered = altered[:m_decop.end()] + defensive + altered[m_decop.end():]

    return altered.strip(), "ok"


def main() -> int:
    cn = pyodbc.connect(CONN_STR, timeout=15)
    cur = cn.cursor()
    cur.execute(
        """
        SELECT
            OBJECT_SCHEMA_NAME(t.object_id) AS trg_schema,
            t.name AS trg_name,
            OBJECT_SCHEMA_NAME(t.parent_id) AS tbl_schema,
            OBJECT_NAME(t.parent_id)        AS tbl_name,
            OBJECT_DEFINITION(t.object_id)  AS def
        FROM sys.triggers t
        WHERE t.is_disabled = 0
          AND OBJECT_DEFINITION(t.object_id) LIKE '%audit_ledger%'
        ORDER BY OBJECT_SCHEMA_NAME(t.object_id), t.name
        """
    )
    rows = cur.fetchall()
    print(f"Total triggers a evaluar: {len(rows)}", file=sys.stderr)

    out_lines: list[str] = []
    out_lines.append("-- ============================================================================")
    out_lines.append("-- V412 — Fix masivo triggers tr_*_audit sin guard @@ROWCOUNT=0")
    out_lines.append("-- ============================================================================")
    out_lines.append("-- ADR-019 BD perfecta v2 / sesión 2026-05-23.")
    out_lines.append("-- Generado automáticamente por scripts/generate_v412_trigger_patch.py.")
    out_lines.append("-- Cada ALTER TRIGGER añade 'IF @@ROWCOUNT = 0 RETURN' tras AS BEGIN y")
    out_lines.append("-- 'IF @op IS NULL RETURN' tras DECLARE @op (guard defensivo).")
    out_lines.append("-- ============================================================================")
    out_lines.append("")

    stats = {"ok": 0, "already_patched": 0, "no_create_keyword": 0, "no_as_begin": 0}
    skipped: list[str] = []

    for trg_schema, trg_name, tbl_schema, tbl_name, definition in rows:
        if definition is None:
            stats.setdefault("no_definition", 0)
            stats["no_definition"] += 1
            skipped.append(f"{trg_schema}.{trg_name}: no_definition")
            continue
        altered, status = patch_definition(definition, trg_schema, trg_name)
        stats[status] = stats.get(status, 0) + 1
        if altered is None:
            if status != "already_patched":
                skipped.append(f"{trg_schema}.{trg_name}: {status}")
            continue

        out_lines.append(f"-- [{stats['ok']}] {trg_schema}.{trg_name} ON {tbl_schema}.{tbl_name}")
        out_lines.append("GO")
        out_lines.append(altered)
        out_lines.append("GO")
        out_lines.append("")

    out_lines.append("-- Registro migration_history")
    out_lines.append("INSERT INTO dbo.migration_history")
    out_lines.append("    (version, script_name, checksum, applied_by, applied_at, success)")
    out_lines.append("VALUES")
    out_lines.append("    (412, 'V412_fix_audit_triggers_global_zero_rowcount.sql',")
    out_lines.append("     'sha256:pending', SYSTEM_USER, SYSDATETIME(), 1);")
    out_lines.append("GO")
    out_lines.append("")
    out_lines.append(f"PRINT 'V412 OK: {stats['ok']} triggers patcheados, {stats['already_patched']} ya tenían guard.';")
    out_lines.append("GO")

    OUT_FILE.parent.mkdir(parents=True, exist_ok=True)
    OUT_FILE.write_text("\n".join(out_lines), encoding="utf-8")

    print(f"\nEstadísticas:")
    for k, v in stats.items():
        print(f"  {k}: {v}")
    if skipped:
        print(f"\nSkipped ({len(skipped)}):")
        for s in skipped[:20]:
            print(f"  - {s}")

    print(f"\nMigración: {OUT_FILE}")
    print(f"Líneas: {len(out_lines)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
