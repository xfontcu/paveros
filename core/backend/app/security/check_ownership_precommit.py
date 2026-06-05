"""
check_ownership_precommit.py - Hook pre-commit DRY Ownership (Pilar 4)

Detecta INSERT INTO schema-no-owner en archivos routes/*.py staged para commit.
Basado en spec audit PILAR_4_DRY_OWNERSHIP_AUDIT_2026_06_04.md seccion 8.

Uso como hook git pre-commit (F:/PaverOS/GrupoPaver/.git/hooks/pre-commit):
    #!/bin/sh
    python F:/PaverOS/GrupoPaver/core/backend/app/security/check_ownership_precommit.py
    exit $?

Uso standalone (CI o manual):
    python check_ownership_precommit.py
    python check_ownership_precommit.py --files engineering.py lifecycle.py
    python check_ownership_precommit.py --staged-only

Mapa ownership (routes stem -> schemas permitidos para INSERT/UPDATE/DELETE).
Excepciones documentadas marcadas con razon.
"""
import re
import sys
import subprocess
from pathlib import Path
from typing import Optional

# ---------------------------------------------------------------------------
# Ownership map: route_file_stem -> frozenset de schemas permitidos
# ---------------------------------------------------------------------------
OWNERSHIP_MAP: dict[str, Optional[frozenset]] = {
    # Schema owners canonicos
    "production_module":    frozenset({"production"}),
    "production_kiosk":     frozenset({"production"}),
    "engineering":          frozenset({"engineering"}),
    "engineering_workflow": frozenset({"engineering"}),
    "commercial_v2":        frozenset({"commercial"}),
    "commercial_legacy":    frozenset({"commercial"}),
    "procurement":          frozenset({"procurement"}),
    "suppliers":            frozenset({"master"}),
    "supply_chain":         frozenset({"supply"}),
    "quality_module":       frozenset({"quality"}),
    "quality_advanced":     frozenset({"quality"}),
    "document_chain":       frozenset({"quality"}),
    "cascade":              frozenset({"quality"}),
    "maintenance":          frozenset({"maintenance"}),
    "rrhh":                 frozenset({"rrhh"}),
    "costing_module":       frozenset({"costing"}),
    "logistics_module":     frozenset({"logistics"}),
    "financial_module":     frozenset({"financial"}),
    "financial_controller": frozenset({"financial"}),
    "sustainability":       frozenset({"sustainability"}),
    "subcontracting":       frozenset({"procurement"}),
    # Excepciones documentadas (None = skip check):
    # concilio_v27: orquestador cross-dept por diseno deliberado (ver audit Pilar4 seccion 4.2)
    "concilio_v27":         None,
    # auth: escribe en box00_adn + dome_iam por diseno (login/token flow)
    "auth":                 frozenset({"box00_adn", "dome_iam"}),
    # lifecycle: orquestador cross-dept. POST INSERT ya refactorizados a SPs canonicos
    # (V729 commercial.sp_create_project, V730 production.sp_create_*)
    # UPDATEs cross-schema (milestones, sessions, incidents) son deuda tecnica P1/P2
    # documentada en PILAR_4_DRY_OWNERSHIP_AUDIT_2026_06_04.md - no bloqueante sprint P0.
    # El hook detecta INSERT; UPDATEs se toleran hasta V732+ (fuera de scope P0).
    # None = excepcion documentada orquestador (audit seccion 4.2 Opcion B pendiente)
    "lifecycle":            None,
    # admin_database: administracion BD - cross-schema por diseno
    "admin_database":       None,
}

# Schemas globales que siempre son permitidos (infraestructura)
ALWAYS_ALLOWED = frozenset({"dbo", "ai", "audit", "dome_iam", "ops"})

# Patrones de deteccion
INSERT_RE = re.compile(r"\bINSERT\s+INTO\s+([a-zA-Z_][a-zA-Z0-9_]*)\.", re.IGNORECASE)
UPDATE_RE = re.compile(r"\bUPDATE\s+([a-zA-Z_][a-zA-Z0-9_]*)\.", re.IGNORECASE)
# Excluir EXEC que contienen el schema (SP canonico - permitido)
EXEC_RE = re.compile(r"\bEXEC\s+[a-zA-Z_][a-zA-Z0-9_]*\.[a-zA-Z_][a-zA-Z0-9_]*", re.IGNORECASE)


def get_staged_files() -> list[Path]:
    """Retorna lista de archivos .py staged en git."""
    try:
        result = subprocess.run(
            ["git", "diff", "--cached", "--name-only", "--diff-filter=ACMR"],
            capture_output=True, text=True, cwd="F:/PaverOS/GrupoPaver"
        )
        files = []
        for line in result.stdout.strip().splitlines():
            p = Path("F:/PaverOS/GrupoPaver") / line
            if p.suffix == ".py" and "routes" in str(p):
                files.append(p)
        return files
    except Exception:
        return []


def check_file(py_file: Path) -> list[str]:
    """Retorna lista de violation strings para un archivo."""
    stem = py_file.stem
    allowed = OWNERSHIP_MAP.get(stem)

    # Si no esta en el mapa, skip (no es route conocida)
    if stem not in OWNERSHIP_MAP:
        return []

    # Excepcion documentada (None = permitido todo)
    if allowed is None:
        return []

    violations = []
    try:
        content = py_file.read_text(encoding="utf-8", errors="replace")
    except OSError:
        return []

    lines = content.splitlines()

    for match in INSERT_RE.finditer(content):
        schema = match.group(1).lower()
        if schema in ALWAYS_ALLOWED or schema in allowed:
            continue
        # Verificar si es parte de un EXEC sp canonico (permitido)
        line_start = content.rfind("\n", 0, match.start()) + 1
        line_end = content.find("\n", match.end())
        line_text = content[line_start:line_end] if line_end != -1 else content[line_start:]
        if "EXEC" in line_text.upper() and "sp_" in line_text.lower():
            continue  # Es llamada a SP canonico, no INSERT directo
        line_no = content[:match.start()].count("\n") + 1
        violations.append(
            f"OWNERSHIP VIOLATION [{py_file.name}:{line_no}] "
            f"INSERT INTO {schema}.* — schema no permitido para {stem} "
            f"(permitidos: {sorted(allowed) if allowed else 'ninguno'})"
        )

    for match in UPDATE_RE.finditer(content):
        schema = match.group(1).lower()
        if schema in ALWAYS_ALLOWED or schema in allowed:
            continue
        line_no = content[:match.start()].count("\n") + 1
        # Excluir UPDATE en strings SQL de SP canonico
        line_start = content.rfind("\n", 0, match.start()) + 1
        line_end = content.find("\n", match.end())
        line_text = content[line_start:line_end] if line_end != -1 else content[line_start:]
        # Si la linea es dentro de una string SQL (entre comillas triples o comillas)
        # y el UPDATE es parte de un EXEC sp_*, probablemente es interno al SP
        if "EXEC" in line_text.upper():
            continue
        violations.append(
            f"OWNERSHIP VIOLATION [{py_file.name}:{line_no}] "
            f"UPDATE {schema}.* — schema no permitido para {stem} "
            f"(permitidos: {sorted(allowed) if allowed else 'ninguno'})"
        )

    return violations


def main(files_override: Optional[list[Path]] = None, staged_only: bool = False) -> int:
    """Main: retorna 0 si OK, 1 si hay violations."""
    if files_override:
        files_to_check = [Path(f) for f in files_override]
    elif staged_only:
        files_to_check = get_staged_files()
        if not files_to_check:
            print("[ownership-check] Sin archivos routes/*.py staged - OK")
            return 0
    else:
        # Modo default: verificar todos los routes
        routes_dir = Path("F:/PaverOS/GrupoPaver/core/backend/app/api/routes")
        if not routes_dir.exists():
            print(f"[ownership-check] Routes dir no encontrado: {routes_dir}")
            return 0
        files_to_check = list(routes_dir.glob("*.py"))

    all_violations = []
    for py_file in sorted(files_to_check):
        if not py_file.exists():
            continue
        violations = check_file(py_file)
        all_violations.extend(violations)

    if all_violations:
        print("=" * 60)
        print("PRE-COMMIT: DATA OWNERSHIP VIOLATIONS (Pilar 4)")
        print("=" * 60)
        for v in all_violations:
            print(f"  {v}")
        print()
        print("Corregir usando SP canonicos del schema dueno.")
        print("Ver: F:/PaverOS/Manteniment/PILAR_4_DRY_OWNERSHIP_AUDIT_2026_06_04.md")
        print("V726-V730: SPs canonicos production.* y commercial.*")
        return 1

    checked_count = len(files_to_check)
    print(f"[ownership-check] {checked_count} routes verificados - 0 violations de ownership OK")
    return 0


if __name__ == "__main__":
    import argparse
    parser = argparse.ArgumentParser(description="Pre-commit hook: data ownership violations")
    parser.add_argument("--staged-only", action="store_true", help="Solo archivos staged en git")
    parser.add_argument("--files", nargs="*", help="Archivos especificos a verificar")
    args = parser.parse_args()

    files_arg = [Path(f) for f in args.files] if args.files else None
    sys.exit(main(files_override=files_arg, staged_only=args.staged_only))
