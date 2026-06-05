"""
generate_v383b_recompile.py - Genera V383b SQL estatico con CREATE OR ALTER

Lee dome_sentry.sql_modules_pre_v383 (snapshot pre-V383),
sustituye CREATE -> CREATE OR ALTER con regex robusta (cualquier whitespace),
genera F:/PaverOS/database/migrations/V383b_recompile_quoted_identifier_fix.sql

Patron resuelve el bug de V383 que no manejaba multiples espacios entre
CREATE y TRIGGER/PROCEDURE/FUNCTION/VIEW.
"""
import pyodbc
import re
import sys
from pathlib import Path

CONN_STR = (
    "Driver={ODBC Driver 17 for SQL Server};"
    "Server=PAVER-TEC-6;"
    "Database=PaverBD;"
    "Trusted_Connection=yes;"
)
OUTPUT_SQL = Path(r"F:/PaverOS/database/migrations/V383b_recompile_quoted_identifier_fix.sql")

# Regex robusta: CREATE (whitespace+) (TRIGGER|PROCEDURE|FUNCTION|VIEW)
PATTERN = re.compile(
    r'\bCREATE(\s+)(TRIGGER|PROCEDURE|PROC|FUNCTION|VIEW)\b',
    re.IGNORECASE,
)


def transform_create(definition: str, schema_name: str, object_name: str) -> tuple[str, bool]:
    """Reemplaza el primer CREATE TRIGGER/PROC/FN/VIEW por CREATE OR ALTER.
    Tambien inyecta schema en el nombre del objeto si no lo tiene
    (necesario porque CREATE OR ALTER TRIGGER sin schema lo crea en dbo
    y choca con triggers existentes en otros schemas).
    Retorna (definition_modificada, did_match)."""
    did_match = [False]

    def repl(m):
        if did_match[0]:
            return m.group(0)
        did_match[0] = True
        kw = m.group(2).upper()
        if kw == "PROC":
            kw = "PROCEDURE"
        return f"CREATE OR ALTER {kw}"

    new_def = PATTERN.sub(repl, definition, count=1)

    if not did_match[0]:
        return new_def, False

    # Inyectar schema en el nombre del objeto si no esta especificado.
    # Patrones a manejar:
    #   CREATE OR ALTER TRIGGER [name] ...     -> [schema].[name]
    #   CREATE OR ALTER TRIGGER name ...       -> [schema].[name]
    # NO tocar si ya tiene schema:
    #   CREATE OR ALTER TRIGGER [schema].[name]
    #   CREATE OR ALTER TRIGGER schema.name
    name_with_schema = f"[{schema_name}].[{object_name}]"

    # Regex que captura el nombre del objeto inmediatamente despues de OR ALTER <kw>
    # Patron 1: bracketed sin schema [name]
    pat_bracketed = re.compile(
        r'(CREATE OR ALTER (?:TRIGGER|PROCEDURE|FUNCTION|VIEW)\s+)\[' + re.escape(object_name) + r'\](?!\s*\.)',
        re.IGNORECASE,
    )
    new_def, n_b = pat_bracketed.subn(r'\1' + name_with_schema, new_def, count=1)

    if n_b == 0:
        # Patron 2: sin brackets (palabra simple)
        pat_plain = re.compile(
            r'(CREATE OR ALTER (?:TRIGGER|PROCEDURE|FUNCTION|VIEW)\s+)' + re.escape(object_name) + r'(\s|\(|\r|\n)',
            re.IGNORECASE,
        )
        new_def, n_p = pat_plain.subn(r'\1' + name_with_schema + r'\2', new_def, count=1)

    return new_def, True


def main():
    print("[INFO] Conectando a PaverBD...")
    conn = pyodbc.connect(CONN_STR)
    conn.autocommit = True
    cur = conn.cursor()

    # Leer solo los que aun tienen QI=0 (los que fallaron en V383)
    cur.execute("""
        SET QUOTED_IDENTIFIER ON;
        SELECT
            m.object_id,
            OBJECT_SCHEMA_NAME(m.object_id) + '.' + OBJECT_NAME(m.object_id),
            CASE
                WHEN OBJECTPROPERTY(m.object_id, 'IsTrigger') = 1 THEN 'TRIGGER'
                WHEN OBJECTPROPERTY(m.object_id, 'IsProcedure') = 1 THEN 'PROCEDURE'
                WHEN OBJECTPROPERTY(m.object_id, 'IsScalarFunction') = 1 THEN 'FUNCTION_SCALAR'
                WHEN OBJECTPROPERTY(m.object_id, 'IsInlineFunction') = 1 THEN 'FUNCTION_INLINE'
                WHEN OBJECTPROPERTY(m.object_id, 'IsTableFunction') = 1 THEN 'FUNCTION_TABLE'
                WHEN OBJECTPROPERTY(m.object_id, 'IsView') = 1 THEN 'VIEW'
                ELSE 'OTHER'
            END,
            m.definition
        FROM sys.sql_modules m
        WHERE m.uses_quoted_identifier = 0
          AND m.definition IS NOT NULL
          AND OBJECT_SCHEMA_NAME(m.object_id) NOT IN ('sys','dome_sentry')
        ORDER BY
            CASE
                WHEN OBJECTPROPERTY(m.object_id, 'IsScalarFunction') = 1 THEN 1
                WHEN OBJECTPROPERTY(m.object_id, 'IsInlineFunction') = 1 THEN 2
                WHEN OBJECTPROPERTY(m.object_id, 'IsTableFunction') = 1 THEN 3
                WHEN OBJECTPROPERTY(m.object_id, 'IsView') = 1 THEN 4
                WHEN OBJECTPROPERTY(m.object_id, 'IsProcedure') = 1 THEN 5
                WHEN OBJECTPROPERTY(m.object_id, 'IsTrigger') = 1 THEN 6
                ELSE 99
            END,
            OBJECT_SCHEMA_NAME(m.object_id),
            OBJECT_NAME(m.object_id)
    """)

    rows = cur.fetchall()
    print(f"[INFO] {len(rows)} objetos pendientes con QI=0 a recompilar")

    matched = 0
    not_matched = []

    blocks = []
    blocks.append("/*")
    blocks.append("V383b - Fix recompilacion QI ON con regex robusta (multiples espacios)")
    blocks.append(f"Generado por tooling/generate_v383b_recompile.py")
    blocks.append(f"Objetos a recompilar: {len(rows)}")
    blocks.append("*/")
    blocks.append("SET QUOTED_IDENTIFIER ON;")
    blocks.append("SET ANSI_NULLS ON;")
    blocks.append("SET CONCAT_NULL_YIELDS_NULL ON;")
    blocks.append("SET ANSI_WARNINGS ON;")
    blocks.append("SET ANSI_PADDING ON;")
    blocks.append("SET ARITHABORT ON;")
    blocks.append("GO")
    blocks.append("")
    blocks.append("PRINT '==> V383b inicio';")
    blocks.append("GO")
    blocks.append("")

    for obj_id, obj_full_name, obj_type, definition in rows:
        schema_name, object_name = obj_full_name.split('.', 1)
        new_def, did_match = transform_create(definition, schema_name, object_name)
        if not did_match:
            not_matched.append((obj_full_name, obj_type, definition[:200]))
            continue

        matched += 1
        # CRITICO: CREATE OR ALTER debe ser PRIMERA sentencia del batch.
        # NO se puede envolver en BEGIN TRY. Cada objeto va en su propio GO-batch.
        # sqlcmd sin -b continua tras error: errores quedan en stderr/stdout.
        blocks.append(f"-- [{matched}] {obj_full_name} ({obj_type})")
        blocks.append(new_def.rstrip().rstrip(";"))
        blocks.append("GO")
        blocks.append("")

    blocks.append("PRINT '==> V383b fin';")
    blocks.append("GO")
    blocks.append("")
    blocks.append("-- Resumen post")
    blocks.append("DECLARE @qi0_final INT = (SELECT COUNT(*) FROM sys.sql_modules WHERE uses_quoted_identifier = 0 AND OBJECT_SCHEMA_NAME(object_id) NOT IN ('sys','dome_sentry'));")
    blocks.append("PRINT CONCAT('Objetos restantes con QI=0: ', @qi0_final);")
    blocks.append("GO")
    blocks.append("")
    blocks.append("IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE script_name LIKE 'V383b%')")
    blocks.append("    INSERT INTO dbo.migration_history (version, script_name, applied_by, applied_at, success, checksum)")
    blocks.append("    VALUES ('383b', 'V383b_recompile_quoted_identifier_fix.sql', SYSTEM_USER, SYSDATETIME(), 1, '');")
    blocks.append("GO")

    OUTPUT_SQL.parent.mkdir(parents=True, exist_ok=True)
    OUTPUT_SQL.write_text("\n".join(blocks), encoding="utf-8")
    print(f"[OK] V383b SQL escrito en {OUTPUT_SQL}")
    print(f"     Matched: {matched}")
    print(f"     Not matched: {len(not_matched)}")
    if not_matched[:5]:
        print("[WARN] Primeros 5 not-matched (regex no encontro CREATE):")
        for nm in not_matched[:5]:
            print(f"   - {nm[0]} ({nm[1]}): {nm[2][:80]!r}")


if __name__ == "__main__":
    main()
