#!/usr/bin/env python3
"""Guardia de dependencias (ADR-041).

Escanea todos los imports de terceros en app/ y comprueba que cada distribución
esté declarada en requirements.txt o requirements-optional.txt.

Falla (exit 1) si hay imports no declarados. Así un import nuevo sin declarar
no llega a producción sin que CI lo marque.

Uso:  python scripts/check_declared_deps.py   (desde backend/)
"""
from __future__ import annotations

import ast
import re
import sys
from pathlib import Path

BACKEND = Path(__file__).resolve().parent.parent
APP = BACKEND / "app"
REQ_FILES = [BACKEND / "requirements.txt", BACKEND / "requirements-optional.txt"]

# módulo importable -> distribución PyPI (normalizada a minúsculas)
MODULE_TO_DIST = {
    "bs4": "beautifulsoup4", "cv2": "opencv-python-headless", "docx": "python-docx",
    "dotenv": "python-dotenv", "fitz": "pymupdf", "fpdf": "fpdf2", "jose": "python-jose",
    "jwt": "pyjwt", "multipart": "python-multipart", "OCP": "cadquery", "paho": "paho-mqtt",
    "PIL": "pillow", "PyPDF2": "pypdf2", "starlette": "fastapi", "win32com": "pywin32",
    "yaml": "pyyaml", "opentelemetry": "opentelemetry-api", "sqlalchemy": "sqlalchemy", "greenlet": "sqlalchemy",
}

# Excepciones documentadas (no bloquean CI). Cada una tiene motivo.
EXEMPT = {
    # Import dentro de try en geometry_service.py; se instala con conda, no pip (ver requirements-optional.txt).
    "OCC": "pythonocc-core: opcional, sin distribución pip en Linux",
}


def _normalize(name: str) -> str:
    return re.sub(r"[-_.]+", "-", name).lower()


def _declared() -> set[str]:
    names: set[str] = set()
    for req in REQ_FILES:
        if not req.exists():
            continue
        for raw in req.read_text(encoding="utf-8").splitlines():
            line = raw.split("#", 1)[0].strip()
            if not line:
                continue
            m = re.match(r"^([A-Za-z0-9_.\-]+)", line)
            if m:
                names.add(_normalize(m.group(1)))
    return names


def _stdlib_and_local() -> tuple[set[str], set[str]]:
    stdlib = set(sys.stdlib_module_names)
    local = {p.stem for p in APP.rglob("*.py")} | {p.name for p in APP.iterdir() if p.is_dir()}
    # Scripts del backend (p.ej. scripts/visi/*) se importan vía _visi_import_path: son locales.
    local |= {p.stem for p in (BACKEND / "scripts").rglob("*.py")}
    return stdlib, local | {"app"}


def _third_party_imports() -> dict[str, list[str]]:
    stdlib, local = _stdlib_and_local()
    found: dict[str, list[str]] = {}
    for f in APP.rglob("*.py"):
        tree = ast.parse(f.read_text(encoding="utf-8"), filename=str(f))
        for node in ast.walk(tree):
            mods: list[str] = []
            if isinstance(node, ast.Import):
                mods = [a.name for a in node.names]
            elif isinstance(node, ast.ImportFrom) and node.level == 0 and node.module:
                mods = [node.module]
            for m in mods:
                top = m.split(".")[0]
                if top in stdlib or top in local or top == "__future__":
                    continue
                found.setdefault(top, []).append(f"{f.relative_to(BACKEND)}:{node.lineno}")
    return found


def main() -> int:
    declared = _declared()
    missing: list[tuple[str, str, list[str]]] = []
    exempt_hits: list[str] = []
    for module, where in sorted(_third_party_imports().items()):
        if module in EXEMPT:
            exempt_hits.append(f"  {module}: {EXEMPT[module]}")
            continue
        dist = _normalize(MODULE_TO_DIST.get(module, module))
        if dist not in declared:
            missing.append((module, dist, where))

    if exempt_hits:
        print("Excepciones documentadas:")
        print("\n".join(exempt_hits))
    if missing:
        print("\nIMPORTS NO DECLARADOS (añadir a requirements.txt o requirements-optional.txt):")
        for module, dist, where in missing:
            print(f"  {module} -> {dist}   usado en {where[0]}" + (f" (+{len(where)-1} más)" if len(where) > 1 else ""))
        return 1
    print("OK: todos los imports de terceros de app/ están declarados.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
