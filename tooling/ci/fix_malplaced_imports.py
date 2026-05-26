#!/usr/bin/env python3
"""Fix malplaced imports caused by bulk script"""
import re
from pathlib import Path

ROUTES_DIR = Path(r"F:\PaverBD\production\backend\app\api\routes")

def fix_file(filepath: Path) -> bool:
    """Remove catch_api_errors import from inside multi-line imports."""
    try:
        with open(filepath, "r", encoding="utf-8") as f:
            content = f.read()

        original = content

        # Find pattern: "from something import (\n... catch_api_errors..."
        pattern = r'from (app\.api\.dependencies) import \(\nfrom app\.api\.error_handler_fixed import catch_api_errors'
        replacement = r'from app.api.error_handler_fixed import catch_api_errors\nfrom \1 import ('
        content = re.sub(pattern, replacement, content)

        if content != original:
            with open(filepath, "w", encoding="utf-8") as f:
                f.write(content)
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
            print(f"[FIXED] {filepath.name}")

    print(f"\nTotal fixed: {fixed}")

if __name__ == "__main__":
    main()
