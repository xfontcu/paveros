"""INV V408 — Endpoint coverage scanner CI (BD ↔ código).

Compara `dbo.optimistic_locking_endpoints_registry` con el escaneo en runtime
de FastAPI rutas + grep `validate_if_match_for` en código backend. Detecta:

  - Entradas fantasma en BD: endpoints registry que NO existen en código
  - Drift de path: endpoint en código + BD pero `endpoint_path` o `source_*` distinto
  - Drift de table: endpoint protege tabla distinta entre código y registry

Salida JSON + exit code 0 (sync OK) / 1 (drift detectado).

Uso CI:
    python scripts/inv_endpoint_coverage_scanner.py
    # Exit 0: sync, exit 1: drift (CI falla)

Uso local:
    python scripts/inv_endpoint_coverage_scanner.py --verbose
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

# Permitir ejecución directa (sin -m)
_ROOT = Path(__file__).resolve().parent.parent
if str(_ROOT) not in sys.path:
    sys.path.insert(0, str(_ROOT))

from app.database import db
from app.main import app
from app.utils.optimistic_locking_scanner import scan_protected_endpoints


def _fetch_registry_from_db() -> list[dict]:
    """Lee registry actual de BD."""
    rows = db.execute_query(
        "SELECT schema_name, table_name, http_method, endpoint_path, "
        "source_file, source_function FROM dbo.optimistic_locking_endpoints_registry"
    )
    return rows or []


def _normalize_for_compare(entry: dict) -> tuple:
    """Tupla canónica para comparar entries entre BD y código (case-sensitive)."""
    return (
        entry["http_method"].upper(),
        entry["endpoint_path"],
        f"{entry['schema_name']}.{entry['table_name']}",
    )


def scan_drift() -> dict:
    """Detecta drift entre código (FastAPI runtime) y BD registry.

    Returns dict con:
      - synced: list[dict] endpoints en ambos lados
      - phantom_in_db: list[dict] entradas BD sin endpoint en código
      - missing_in_db: list[dict] endpoints código sin entrada BD
      - drift_metadata: list[dict] endpoints en ambos lados pero con
        `source_file` / `source_function` diferente (sync auto-corrige al startup)
      - violations_count: total críticos (phantom + missing)
    """
    code_scan = scan_protected_endpoints(app)
    db_rows = _fetch_registry_from_db()

    code_index = {_normalize_for_compare(e): e for e in code_scan}
    db_index = {_normalize_for_compare(e): e for e in db_rows}

    code_keys = set(code_index.keys())
    db_keys = set(db_index.keys())

    phantom_in_db = sorted(db_keys - code_keys)
    missing_in_db = sorted(code_keys - db_keys)
    in_both = sorted(code_keys & db_keys)

    drift_metadata: list[dict] = []
    for key in in_both:
        c = code_index[key]
        d = db_index[key]
        if c["source_file"] != d["source_file"] or c["source_function"] != d["source_function"]:
            drift_metadata.append({
                "key": list(key),
                "code": {"source_file": c["source_file"], "source_function": c["source_function"]},
                "db": {"source_file": d["source_file"], "source_function": d["source_function"]},
            })

    return {
        "synced_count": len(in_both),
        "phantom_in_db": [
            {"http_method": k[0], "endpoint_path": k[1], "table": k[2], **db_index[k]}
            for k in phantom_in_db
        ],
        "missing_in_db": [
            {"http_method": k[0], "endpoint_path": k[1], "table": k[2], **code_index[k]}
            for k in missing_in_db
        ],
        "drift_metadata": drift_metadata,
        "violations_count": len(phantom_in_db) + len(missing_in_db),
    }


def main() -> int:
    parser = argparse.ArgumentParser(description="INV V408 endpoint coverage scanner")
    parser.add_argument("--verbose", "-v", action="store_true", help="Imprime detalle synced")
    parser.add_argument("--json", action="store_true", help="Salida JSON (machine-readable)")
    args = parser.parse_args()

    result = scan_drift()

    if args.json:
        print(json.dumps(result, indent=2, default=str))
    else:
        print(f"INV V408 endpoint coverage scanner")
        print(f"=" * 60)
        print(f"  Synced (BD <-> codigo):     {result['synced_count']}")
        print(f"  Phantom en BD (sobra BD):   {len(result['phantom_in_db'])}")
        print(f"  Missing en BD (falta BD):   {len(result['missing_in_db'])}")
        print(f"  Drift metadata (warnings):  {len(result['drift_metadata'])}")
        print(f"  Violations criticas total:  {result['violations_count']}")
        print()

        if result["phantom_in_db"]:
            print("PHANTOM en BD (endpoints NO existen en codigo):")
            for e in result["phantom_in_db"]:
                print(f"  - [{e['http_method']}] {e['endpoint_path']} -> {e['table']} (source: {e['source_file']}:{e['source_function']})")
            print()

        if result["missing_in_db"]:
            print("MISSING en BD (endpoints en codigo sin registro BD — startup sync deberia corregir):")
            for e in result["missing_in_db"]:
                print(f"  - [{e['http_method']}] {e['endpoint_path']} -> {e['table']} (source: {e['source_file']}:{e['source_function']})")
            print()

        if args.verbose and result["drift_metadata"]:
            print("DRIFT metadata (mismo endpoint+tabla, distinto source):")
            for d in result["drift_metadata"]:
                print(f"  - {d['key']}: codigo={d['code']} vs db={d['db']}")
            print()

    return 1 if result["violations_count"] > 0 else 0


if __name__ == "__main__":
    sys.exit(main())
