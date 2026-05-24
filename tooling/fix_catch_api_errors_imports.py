#!/usr/bin/env python3
"""
Fix catch_api_errors imports script
Agrega import de catch_api_errors a todos los archivos que lo usan pero no lo importan.
"""
import re
from pathlib import Path

ROUTES_DIR = Path(r"F:\PaverBD\production\backend\app\api\routes")

def fix_imports(filepath: Path) -> bool:
    """Agrega import de catch_api_errors si falta. Retorna True si se modificó."""
    try:
        with open(filepath, "r", encoding="utf-8") as f:
            content = f.read()

        # Verificar si tiene @catch_api_errors
        if "@catch_api_errors" not in content:
            return False

        # Verificar si ya tiene import
        if "from app.api.error_handler_fixed import catch_api_errors" in content or \
           "from app.api.error_handler import catch_api_errors" in content or \
           "import catch_api_errors" in content:
            return False  # Ya tiene import

        # Encontrar última línea de imports
        lines = content.split("\n")
        last_import_idx = -1
        for i, line in enumerate(lines):
            if line.startswith(("import ", "from ")):
                last_import_idx = i

        if last_import_idx < 0:
            # No hay imports, insertar después de docstring
            for i, line in enumerate(lines):
                if '"""' in line and i > 0:  # Final del docstring
                    lines.insert(i + 1, "from app.api.error_handler_fixed import catch_api_errors")
                    break
        else:
            # Insertar después del último import
            lines.insert(last_import_idx + 1, "from app.api.error_handler_fixed import catch_api_errors")

        # Escribir
        with open(filepath, "w", encoding="utf-8") as f:
            f.write("\n".join(lines))

        return True

    except Exception as e:
        print(f"  ERROR {filepath.name}: {e}")
        return False

def main():
    print("=" * 70)
    print("FIX CATCH_API_ERRORS IMPORTS")
    print("=" * 70)

    files = sorted(ROUTES_DIR.glob("*.py"))
    fixed = 0
    already_ok = 0
    no_decorator = 0

    for filepath in files:
        if fix_imports(filepath):
            fixed += 1
            print(f"[FIXED] {filepath.name}")
        else:
            # Check why
            try:
                with open(filepath, "r", encoding="utf-8") as f:
                    if "@catch_api_errors" in f.read():
                        already_ok += 1
                    else:
                        no_decorator += 1
            except:
                no_decorator += 1

    print("\n" + "=" * 70)
    print(f"RESULTADO: {fixed} archivos arreglados, {already_ok} ya OK, {no_decorator} sin decorator")
    print("=" * 70)

if __name__ == "__main__":
    main()
