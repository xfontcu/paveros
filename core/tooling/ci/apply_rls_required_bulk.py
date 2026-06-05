#!/usr/bin/env python3
"""
Bulk RLS Enforcement Script
Agrega @rls_required decorator a endpoints que faltan RLS coverage.
Ejecutado como parte de SONNET security audit (2026-04-18).
"""
import re
import sys
from pathlib import Path
from typing import Tuple, List

# Files a procesar y tabla/schema default
TARGETS = {
    "ai_analysis.py": "ai.analysis_results",
    "ai_chat.py": "ai.chat_sessions",
    "ai_vision.py": "ai.vision_inspections",
    "ai_db_admin.py": "dome_iam.database_admin_logs",
}

ROUTES_DIR = Path(r"F:\PaverBD\production\backend\app\api\routes")

def add_rls_import(content: str) -> str:
    """Agrega import de rls_required si no existe."""
    if "from app.security.rls_decorator import rls_required" in content:
        return content

    # Encontrar última línea de imports
    lines = content.split("\n")
    last_import_idx = -1
    for i, line in enumerate(lines):
        if line.startswith(("import ", "from ")):
            last_import_idx = i

    if last_import_idx >= 0:
        lines.insert(last_import_idx + 1, "from app.security.rls_decorator import rls_required")
        return "\n".join(lines)

    return content

def add_rls_decorators(content: str, table_name: str) -> str:
    """Agrega @rls_required a endpoints que no lo tienen."""
    lines = content.split("\n")
    modified_lines = []
    i = 0

    while i < len(lines):
        line = lines[i]
        modified_lines.append(line)

        # Detectar @router.get / @router.post / @router.patch / @router.delete
        if re.match(r'^\s*@router\.(get|post|patch|delete|put)\(', line):
            # Mirar siguiente línea
            if i + 1 < len(lines):
                next_line = lines[i + 1]
                # Si siguiente línea NO es @rls_required, insertarlo
                if not "@rls_required" in next_line:
                    indent = len(line) - len(line.lstrip())
                    modified_lines.append(f"{' ' * indent}@rls_required(\"{table_name}\")")

        i += 1

    return "\n".join(modified_lines)

def process_file(filepath: Path, table_name: str) -> Tuple[int, int, str]:
    """Procesa un archivo. Retorna (decoradores_agregados, ya_existentes, error_msg)."""
    try:
        with open(filepath, "r", encoding="utf-8") as f:
            content = f.read()

        original_count = content.count("@rls_required")

        # Agregar import
        content = add_rls_import(content)

        # Agregar decoradores
        content = add_rls_decorators(content, table_name)

        new_count = content.count("@rls_required")
        added = new_count - original_count

        # Escribir
        with open(filepath, "w", encoding="utf-8") as f:
            f.write(content)

        return (added, original_count, "")

    except Exception as e:
        return (0, 0, str(e))

def main():
    print("=" * 70)
    print("RLS ENFORCEMENT BULK SCRIPT — Agregando @rls_required")
    print("=" * 70)

    total_added = 0
    total_existing = 0
    errors = []

    for filename, table_name in TARGETS.items():
        filepath = ROUTES_DIR / filename

        if not filepath.exists():
            print(f"[SKIP] {filename} — archivo no encontrado")
            continue

        print(f"\n[PROCESS] {filename}")
        print(f"  Table: {table_name}")

        added, existing, error_msg = process_file(filepath, table_name)

        if error_msg:
            print(f"  [ERROR] {error_msg}")
            errors.append((filename, error_msg))
        else:
            print(f"  [OK] Agregados: {added}, Ya existentes: {existing}")
            total_added += added
            total_existing += existing

    print("\n" + "=" * 70)
    print(f"RESUMEN")
    print(f"  Decoradores agregados: {total_added}")
    print(f"  Decoradores ya existentes: {total_existing}")
    print(f"  Archivos procesados: {len(TARGETS)}")
    if errors:
        print(f"  Errores: {len(errors)}")
        for fname, err in errors:
            print(f"    - {fname}: {err}")
    print("=" * 70)

    return 0 if not errors else 1

if __name__ == "__main__":
    sys.exit(main())
