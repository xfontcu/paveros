#!/usr/bin/env python3
# -*- coding: utf-8 -*-
import sys
import io
sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding='utf-8')
"""
Bulk Apply @catch_api_errors Decorator to All Endpoints
Automates standardization of exception handling across 137 route files
DATE: 2026-04-18
"""

import os
import re
from pathlib import Path
from typing import List, Tuple

ROUTES_DIR = Path(r"F:\PaverBD\production\backend\app\api\routes")
DECORATOR = "@catch_api_errors"
IMPORT_LINE = "from app.api.error_handler_fixed import catch_api_errors"

def get_route_files() -> List[Path]:
    """Get all Python route files (exclude __init__, __pycache__)."""
    files = []
    for f in ROUTES_DIR.glob("*.py"):
        if f.name not in ("__init__.py",) and not f.name.startswith("_"):
            files.append(f)
    return sorted(files)

def has_catch_errors_import(content: str) -> bool:
    """Check if file already imports catch_api_errors."""
    return "catch_api_errors" in content or "from app.api.error_handler" in content

def add_import(content: str) -> str:
    """Add import for catch_api_errors if missing."""
    if has_catch_errors_import(content):
        return content  # Already imported

    # Find first import line
    lines = content.split("\n")
    insert_idx = 0
    for i, line in enumerate(lines):
        if line.startswith("import ") or line.startswith("from "):
            insert_idx = i + 1

    # Insert import after last existing import
    lines.insert(insert_idx, IMPORT_LINE)
    return "\n".join(lines)

def should_add_decorator(line: str) -> bool:
    """Check if this line is an endpoint decorator (async def)."""
    return (
        line.strip().startswith("async def ") or
        (line.strip().startswith("def ") and "async" not in line.split("def ")[0])
    )

def add_decorator_to_endpoint(lines: List[str], start_idx: int) -> int:
    """Add @catch_api_errors decorator above endpoint definition."""
    # Look backward for the @router.post/@router.get line
    i = start_idx - 1
    while i >= 0:
        line = lines[i].strip()
        if line.startswith("@router.") or line.startswith("@app."):
            # Found route decorator, add catch_api_errors above it
            # But check if it's not already there
            if DECORATOR not in lines[i-1]:
                # Insert @catch_api_errors before @router
                indent = len(lines[i]) - len(lines[i].lstrip())
                lines.insert(i, " " * indent + DECORATOR)
            return i + 1
        elif line.startswith("@") and not line.startswith("@router") and not line.startswith("@app"):
            # Other decorator, keep looking
            i -= 1
        else:
            break

    return start_idx

def process_file(filepath: Path) -> Tuple[int, int]:
    """Apply decorator to all endpoints in a file. Returns (added, skipped)."""
    with open(filepath, "r", encoding="utf-8") as f:
        content = f.read()

    # Add import if needed
    content = add_import(content)

    lines = content.split("\n")
    added_count = 0
    skipped_count = 0

    i = 0
    while i < len(lines):
        line = lines[i]

        # Check if this is an endpoint definition (async def or def)
        if should_add_decorator(line) and "def " in line:
            # Check if decorator already exists
            if i > 0 and DECORATOR in lines[i-1]:
                skipped_count += 1
            else:
                # Add the decorator
                indent = len(line) - len(line.lstrip())
                lines.insert(i, " " * indent + DECORATOR)
                added_count += 1
                i += 1  # Skip the decorator we just added

        i += 1

    # Write back
    new_content = "\n".join(lines)
    with open(filepath, "w", encoding="utf-8") as f:
        f.write(new_content)

    return added_count, skipped_count

def main():
    """Apply @catch_api_errors to all endpoints."""
    print("=" * 70)
    print("APPLYING @catch_api_errors DECORATOR TO ALL ENDPOINTS")
    print("=" * 70)

    files = get_route_files()
    total_added = 0
    total_skipped = 0
    errors = []

    for i, filepath in enumerate(files, 1):
        try:
            added, skipped = process_file(filepath)
            total_added += added
            total_skipped += skipped

            status = "[OK]" if added > 0 else "[--]"
            print(f"{status} {filepath.name:40s} +{added} decorators, {skipped} already present")

        except Exception as e:
            errors.append((filepath.name, str(e)))
            print(f"❌ {filepath.name:40s} ERROR: {e}")

    print("\n" + "=" * 70)
    print(f"SUMMARY")
    print("=" * 70)
    print(f"[OK] Decorators added:       {total_added}")
    print(f"[--] Already present:       {total_skipped}")
    print(f"[ER] Errors encountered:     {len(errors)}")
    print(f"[FI] Total files processed:  {len(files)}")

    if errors:
        print("\nERRORS:")
        for fname, err in errors:
            print(f"  - {fname}: {err}")

    print("\n[OK] BULK APPLICATION COMPLETE")
    print("   Run: git diff to review changes")
    print("   Run: python -m black ... to format")
    print("   Run: pytest to verify no regressions")

if __name__ == "__main__":
    main()
