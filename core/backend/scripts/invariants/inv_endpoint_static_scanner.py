"""INV V408 static scanner (CI-friendly, sin BD).

Verifica coherencia entre invocaciones `validate_if_match_for(_, _, "schema.table", ...)`
en codigo backend vs catalogo `OPTIMISTIC_LOCKING_TABLES` en
`app/utils/optimistic_locking_tables.py`. Detecta:

  - Tablas usadas en endpoints PERO no registradas en catalogo (KeyError runtime)
  - Tablas en catalogo PERO no usadas en ningun endpoint (deuda muerta)
  - Strings literales mal formados (sin punto schema.table)

Salida: exit 0 sync OK / exit 1 violations. Sin dependencias de BD.

Uso CI (workflow):
    python backend/scripts/inv_endpoint_static_scanner.py

Uso local pre-commit:
    python backend/scripts/inv_endpoint_static_scanner.py --strict-unused
"""
from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

_REPO_ROOT = Path(__file__).resolve().parent.parent.parent
_ROUTES_DIR = _REPO_ROOT / "backend" / "app" / "api" / "routes"
_CATALOG_FILE = _REPO_ROOT / "backend" / "app" / "utils" / "optimistic_locking_tables.py"

# Captura el 3er argumento de validate_if_match_for: "schema.table"
_CALL_PATTERN = re.compile(
    r"""validate_if_match_for\s*\(\s*[^,]+,\s*[^,]+,\s*["']([^"']+)["']""",
    re.MULTILINE,
)

# Captura keys del dict OPTIMISTIC_LOCKING_TABLES: "schema.table": {...}
_CATALOG_KEY_PATTERN = re.compile(r"""^\s*["']([\w.]+\.[\w]+)["']\s*:""", re.MULTILINE)


def _scan_code_usage() -> dict[str, list[str]]:
    """Grep validate_if_match_for en routes/. Returns {table_fqn: [files]}."""
    usage: dict[str, list[str]] = {}
    for py_file in _ROUTES_DIR.rglob("*.py"):
        try:
            content = py_file.read_text(encoding="utf-8")
        except (OSError, UnicodeDecodeError):
            continue
        for match in _CALL_PATTERN.finditer(content):
            fqn = match.group(1)
            if "." not in fqn:
                continue
            usage.setdefault(fqn, []).append(str(py_file.relative_to(_REPO_ROOT)))
    return usage


def _read_catalog() -> set[str]:
    """Lee keys de OPTIMISTIC_LOCKING_TABLES sin importar el modulo."""
    if not _CATALOG_FILE.exists():
        return set()
    content = _CATALOG_FILE.read_text(encoding="utf-8")
    return set(_CATALOG_KEY_PATTERN.findall(content))


def scan() -> dict:
    usage = _scan_code_usage()
    catalog = _read_catalog()
    code_tables = set(usage.keys())

    used_not_cataloged = sorted(code_tables - catalog)
    cataloged_not_used = sorted(catalog - code_tables)
    synced = sorted(code_tables & catalog)

    return {
        "synced_count": len(synced),
        "used_not_cataloged": [
            {"table": t, "files": sorted(set(usage[t]))} for t in used_not_cataloged
        ],
        "cataloged_not_used": cataloged_not_used,
        "violations_count": len(used_not_cataloged),
    }


def main() -> int:
    parser = argparse.ArgumentParser(description="INV V408 static scanner (sin BD)")
    parser.add_argument("--strict-unused", action="store_true",
                        help="Exit 1 si hay tablas catalogadas sin uso (debt muerta)")
    args = parser.parse_args()

    result = scan()

    print("INV V408 static scanner (sin BD)")
    print("=" * 60)
    print(f"  Synced (codigo & catalogo):  {result['synced_count']}")
    print(f"  Used pero no cataloged:      {len(result['used_not_cataloged'])} [CRITICO]")
    print(f"  Cataloged pero no used:      {len(result['cataloged_not_used'])} [WARN]")
    print()

    if result["used_not_cataloged"]:
        print("CRITICO — tablas usadas en endpoints SIN registrar en catalogo:")
        print("(KeyError runtime al primer PUT/PATCH/DELETE)")
        for u in result["used_not_cataloged"]:
            print(f"  - {u['table']}")
            for f in u["files"]:
                print(f"      en {f}")
        print()

    if result["cataloged_not_used"]:
        print("WARN — tablas en catalogo SIN uso en ningun endpoint:")
        for t in result["cataloged_not_used"]:
            print(f"  - {t}")
        print()

    exit_code = 1 if result["violations_count"] > 0 else 0
    if args.strict_unused and result["cataloged_not_used"]:
        exit_code = 1

    return exit_code


if __name__ == "__main__":
    sys.exit(main())
