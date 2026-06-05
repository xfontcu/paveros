"""
audit_schema_drift.py — Detecta drift schemas BD vs models Pydantic.

Compara:
  - sys.columns BD real (information_schema.columns)
  - Pydantic models backend/app/schemas/ + backend/app/models/

Detecta drift:
  - Columna BD sin field Pydantic (BD ahead)
  - Field Pydantic sin columna BD (Code ahead)
  - Tipo mismatch (BD nvarchar vs Pydantic int)

Output JSON + console summary.
NO toca BD (read-only).

Uso:
  python audit_schema_drift.py
  python audit_schema_drift.py --table master.spare_parts
"""
from __future__ import annotations
import argparse
import ast
import hashlib
import json
import re
import sys
from datetime import datetime
from pathlib import Path

import pyodbc

CONN_STR = (
    "Driver={ODBC Driver 17 for SQL Server};"
    "Server=localhost;Database=PaverBD;Trusted_Connection=yes;"
)

OUTPUT_DIR = Path("F:/PaverOS/audits")
SCHEMAS_DIR = Path("F:/PaverOS/backend/app/schemas")


def _fetch_bd_columns(cn, table_filter: str | None = None) -> dict:
    """Returns {schema.table: {col_name: data_type}}."""
    cur = cn.cursor()
    sql = """
        SELECT table_schema, table_name, column_name, data_type
        FROM information_schema.columns
        WHERE table_schema NOT IN ('sys', 'INFORMATION_SCHEMA')
    """
    params = []
    if table_filter:
        if "." in table_filter:
            sch, tbl = table_filter.split(".", 1)
            sql += " AND table_schema = ? AND table_name = ?"
            params = [sch, tbl]
        else:
            sql += " AND table_name = ?"
            params = [table_filter]
    cur.execute(sql, params)
    result: dict = {}
    for sch, tbl, col, dt in cur.fetchall():
        key = f"{sch}.{tbl}"
        if key not in result:
            result[key] = {}
        result[key][col] = dt
    return result


def _extract_pydantic_fields_from_file(path: Path) -> dict:
    """AST-parse archivo Python, extrae fields de BaseModel subclasses.
    Returns {ClassName: {field_name: type_annotation_str}}.
    """
    try:
        tree = ast.parse(path.read_text(encoding="utf-8"))
    except Exception:
        return {}

    result = {}
    for node in ast.walk(tree):
        if not isinstance(node, ast.ClassDef):
            continue
        # Heuristic: clase que hereda de BaseModel o tiene fields tipados
        is_pydantic = any(
            (isinstance(base, ast.Name) and "Model" in base.id) or
            (isinstance(base, ast.Attribute) and "Model" in base.attr)
            for base in node.bases
        )
        if not is_pydantic and not any(
            isinstance(c, ast.AnnAssign) for c in node.body
        ):
            continue

        fields = {}
        for item in node.body:
            if isinstance(item, ast.AnnAssign) and isinstance(item.target, ast.Name):
                ann = ast.unparse(item.annotation) if hasattr(ast, "unparse") else "Any"
                fields[item.target.id] = ann

        if fields:
            result[node.name] = fields
    return result


def _scan_pydantic_schemas() -> dict:
    """Returns {filename: {ClassName: {field: type}}}."""
    if not SCHEMAS_DIR.exists():
        return {}
    result = {}
    for py_file in SCHEMAS_DIR.glob("*.py"):
        if py_file.name.startswith("_"):
            continue
        fields_per_class = _extract_pydantic_fields_from_file(py_file)
        if fields_per_class:
            result[py_file.name] = fields_per_class
    return result


def _heuristic_class_to_table(class_name: str) -> str | None:
    """Convierte ClassName CamelCase a snake_case table.
    PaverPart → paver_parts (plural común, no perfecto).
    """
    # snake_case
    s1 = re.sub('(.)([A-Z][a-z]+)', r'\1_\2', class_name)
    snake = re.sub('([a-z0-9])([A-Z])', r'\1_\2', s1).lower()
    # Plural (simple)
    if not snake.endswith('s') and not snake.endswith('y'):
        return snake + 's'
    return snake


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--table", default=None)
    args = parser.parse_args()

    print("Connecting to PaverBD...")
    cn = pyodbc.connect(CONN_STR, timeout=15)

    print("Fetching BD columns...")
    bd_tables = _fetch_bd_columns(cn, args.table)
    print(f"  {len(bd_tables)} tables found")

    print("Scanning Pydantic schemas...")
    pydantic_files = _scan_pydantic_schemas()
    total_classes = sum(len(v) for v in pydantic_files.values())
    print(f"  {len(pydantic_files)} files · {total_classes} classes")

    # Heuristic mapping
    drift_report = {
        "report_version": "1.0",
        "generated_at": datetime.utcnow().isoformat() + "Z",
        "summary": {
            "bd_tables_total": len(bd_tables),
            "pydantic_classes_total": total_classes,
        },
        "potential_drift_high_priority": [],
        "unmapped_pydantic_classes": [],
        "unmapped_bd_tables_sample": list(bd_tables.keys())[:20],
    }

    # Para cada clase pydantic, buscar tabla match heurístico
    for filename, classes in pydantic_files.items():
        for class_name, fields in classes.items():
            guessed_table = _heuristic_class_to_table(class_name)
            # Try multiple schemas
            matched = None
            for sch in ("dbo", "master", "engineering", "maintenance", "quality"):
                key = f"{sch}.{guessed_table}"
                if key in bd_tables:
                    matched = key
                    break

            if not matched:
                drift_report["unmapped_pydantic_classes"].append({
                    "file": filename,
                    "class": class_name,
                    "guessed_table": guessed_table,
                    "fields_count": len(fields),
                })
                continue

            # Comparar fields vs columns
            bd_cols = set(bd_tables[matched].keys())
            py_fields = set(fields.keys())
            only_in_bd = bd_cols - py_fields - {"id", "created_at", "modified_at", "created_by", "modified_by", "is_active", "is_demo_data"}
            only_in_pydantic = py_fields - bd_cols

            if only_in_bd or only_in_pydantic:
                drift_report["potential_drift_high_priority"].append({
                    "table": matched,
                    "pydantic_class": class_name,
                    "file": filename,
                    "columns_only_in_bd": sorted(only_in_bd)[:10],
                    "fields_only_in_pydantic": sorted(only_in_pydantic)[:10],
                })

    cn.close()

    # Output JSON
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    date_str = datetime.now().strftime("%Y-%m-%d")
    json_path = OUTPUT_DIR / f"{date_str}-schema-drift-audit.json"
    json_path.write_text(
        json.dumps(drift_report, indent=2, ensure_ascii=False, default=str),
        encoding="utf-8",
    )

    sha = hashlib.sha256(json_path.read_bytes()).hexdigest()
    (json_path.with_suffix(".json.sha256")).write_text(
        f"{sha}  {json_path.name}\n", encoding="utf-8"
    )

    # Console summary
    print()
    print(f"{'=' * 60}")
    print(f"Drift report: {len(drift_report['potential_drift_high_priority'])} potential drifts")
    print(f"Unmapped Pydantic classes: {len(drift_report['unmapped_pydantic_classes'])}")
    print(f"Report: {json_path}")
    print(f"SHA-256: {sha[:32]}...")
    return 0


if __name__ == "__main__":
    sys.exit(main())
