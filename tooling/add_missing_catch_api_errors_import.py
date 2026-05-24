#!/usr/bin/env python3
"""Add missing catch_api_errors import to all files that use the decorator"""
from pathlib import Path

ROUTES_DIR = Path(r"F:\PaverBD\production\backend\app\api\routes")
IMPORT_LINE = "from app.api.error_handler_fixed import catch_api_errors\n"

def fix_file(filepath: Path) -> bool:
    """Add catch_api_errors import if missing."""
    try:
        with open(filepath, "r", encoding="utf-8") as f:
            content = f.read()

        # Check if file uses @catch_api_errors
        if "@catch_api_errors" not in content:
            return False

        # Check if import already exists
        if "catch_api_errors" in content and "import" in content:
            # Already has import
            return False

        # Find insertion point (after last "from" or "import" line)
        lines = content.split("\n")
        insert_idx = -1

        for i, line in enumerate(lines):
            if line.strip().startswith(("import ", "from ")):
                insert_idx = i

        if insert_idx >= 0:
            lines.insert(insert_idx + 1, IMPORT_LINE.rstrip())
            with open(filepath, "w", encoding="utf-8") as f:
                f.write("\n".join(lines))
            return True

        return False

    except Exception as e:
        print(f"ERROR {filepath.name}: {e}")
        return False

def main():
    files = sorted(ROUTES_DIR.glob("*.py"))
    fixed = 0

    for filepath in files:
        if fix_file(filepath):
            fixed += 1
            print(f"[ADDED IMPORT] {filepath.name}")

    print(f"\nTotal files fixed: {fixed}")

if __name__ == "__main__":
    main()
