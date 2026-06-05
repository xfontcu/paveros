#!/usr/bin/env python3
"""Fix all malplaced imports in route files"""
import re
from pathlib import Path

ROUTES_DIR = Path(r"F:\PaverBD\production\backend\app\api\routes")

def fix_file(filepath: Path) -> bool:
    """Fix malplaced imports by moving them before multi-line imports."""
    try:
        with open(filepath, "r", encoding="utf-8") as f:
            lines = f.readlines()

        modified = False
        fixed_lines = []
        pending_imports = []
        in_multiline_import = False
        import_start_line = -1

        for i, line in enumerate(lines):
            # Detect start of multi-line import
            if re.match(r'^from .* import \($', line.rstrip()):
                in_multiline_import = True
                import_start_line = i

                # Add pending imports before this
                fixed_lines.extend(pending_imports)
                pending_imports = []

                fixed_lines.append(line)
                modified = modified or len(pending_imports) > 0

            # Detect end of multi-line import
            elif in_multiline_import and line.strip() == ')':
                in_multiline_import = False
                fixed_lines.append(line)

            # Detect imports that should be outside multi-line
            elif in_multiline_import and re.match(r'^(from|import) ', line):
                # This is an import inside a multi-line import - move it out
                pending_imports.append(line)
                modified = True

            else:
                fixed_lines.append(line)

        if modified:
            with open(filepath, "w", encoding="utf-8") as f:
                f.writelines(fixed_lines)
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
