"""
Deploy Biblias existentes a sus cajas correspondientes — quick wins #130.

Mapeo manual experto → caja destino:
  BIBLIA_MANTENIMIENTO_TROQUELES → caja-08-gmao + caja-19-gmao-utillaje + grupo/caja-15-ingenieria
  BIBLIA_MECANIZADOS              → caja-10-produccion + grupo/caja-15-ingenieria
  BIBLIA_RRHH_GESTION_TALENTO    → caja-02-rrhh + caja-29-formacion
  Caja08_GMAO_Biblia              → caja-08-gmao (todos empresas)
  CONSTITUCION_PAVER              → hub/cupula-cuantica/mecanismo-07-constitution-enforcement
  BIBLIA_V27_INNOVACIONES_TECNICAS_BD → hub/cupula-cuantica/mecanismo-01-gobernanza

Multi-direccional:
  Reversibilidad: copy (no move) — originales preservados
  Idempotente: si existe, no sobreescribe
  Compliance: experts/concilio-firmas.yaml registra origen
"""
from __future__ import annotations
import argparse
import shutil
import sys
from pathlib import Path

# 2026-06-02: docs/legacy-history movido a D:\PaverBD\PaverOS\historico\... (ADR-043 reorganizacion)
# Fallback automatico para sources legacy: si no existe en base (F:\PaverOS), buscar en D:.
LEGACY_HISTORY_FALLBACK = Path(
    r"D:\PaverBD\PaverOS\historico\2026-06-02-pre-grupopaver-reorg\from-F-PaverOS"
)


def resolve_source(base: Path, source_rel: str) -> Path:
    """Resuelve un source path. Si no existe en `base`, busca en fallback historico."""
    primary = base / source_rel
    if primary.exists():
        return primary
    if source_rel.startswith("docs/legacy-history"):
        fallback = LEGACY_HISTORY_FALLBACK / source_rel
        if fallback.exists():
            return fallback
    return primary  # devuelve primary aunque no exista (el caller registra MISSING)


# Mapeo Biblia → cajas destino
BIBLIAS_MAPPING = [
    {
        "source": "docs/biblias/BIBLIA_MANTENIMIENTO_TROQUELES_V26_EXCELENCIA_ABSORUTA.md",
        "destinations": [
            "enjambre/grupo/caja-15-ingenieria/experts/BIBLIA_MANTENIMIENTO_TROQUELES_V26.md",
            "enjambre/paver/caja-08-gmao/experts/BIBLIA_MANTENIMIENTO_TROQUELES_V26.md",
            "enjambre/paver/caja-19-gmao-utillaje/experts/BIBLIA_MANTENIMIENTO_TROQUELES_V26.md",
            "enjambre/relem/caja-08-gmao/experts/BIBLIA_MANTENIMIENTO_TROQUELES_V26.md",
            "enjambre/relem/caja-19-gmao-utillaje/experts/BIBLIA_MANTENIMIENTO_TROQUELES_V26.md",
            "enjambre/fontime/caja-08-gmao/experts/BIBLIA_MANTENIMIENTO_TROQUELES_V26.md",
            "enjambre/fontime/caja-19-gmao-utillaje/experts/BIBLIA_MANTENIMIENTO_TROQUELES_V26.md",
        ],
        "expertos": [18, 19, 41],
    },
    {
        "source": "docs/biblias/BIBLIA_MECANIZADOS_V26_EXCELENCIA_ABSORUTA.md",
        "destinations": [
            "enjambre/grupo/caja-15-ingenieria/experts/BIBLIA_MECANIZADOS_V26.md",
            "enjambre/paver/caja-10-produccion/experts/BIBLIA_MECANIZADOS_V26.md",
            "enjambre/relem/caja-10-produccion/experts/BIBLIA_MECANIZADOS_V26.md",
            "enjambre/fontime/caja-10-produccion/experts/BIBLIA_MECANIZADOS_V26.md",
        ],
        "expertos": [23, 41],
    },
    {
        "source": "docs/biblias/BIBLIA_RRHH_GESTION_TALENTO_V26_EXCELENCIA.md",
        "destinations": [
            "enjambre/paver/caja-02-rrhh/experts/BIBLIA_RRHH_GESTION_TALENTO_V26.md",
            "enjambre/paver/caja-29-formacion/experts/BIBLIA_RRHH_GESTION_TALENTO_V26.md",
            "enjambre/relem/caja-02-rrhh/experts/BIBLIA_RRHH_GESTION_TALENTO_V26.md",
            "enjambre/relem/caja-29-formacion/experts/BIBLIA_RRHH_GESTION_TALENTO_V26.md",
            "enjambre/fontime/caja-02-rrhh/experts/BIBLIA_RRHH_GESTION_TALENTO_V26.md",
            "enjambre/fontime/caja-29-formacion/experts/BIBLIA_RRHH_GESTION_TALENTO_V26.md",
        ],
        "expertos": [20, 40],
    },
    {
        "source": "docs/legacy-history/paverbd-production-2026-05-21/docs/legacy/Knowledge_Base/01-Documentacio/Caixes/Caja08_GMAO_Biblia.md",
        "destinations": [
            "enjambre/paver/caja-08-gmao/experts/Caja08_GMAO_Biblia.md",
            "enjambre/relem/caja-08-gmao/experts/Caja08_GMAO_Biblia.md",
            "enjambre/fontime/caja-08-gmao/experts/Caja08_GMAO_Biblia.md",
        ],
        "expertos": [18],
    },
    {
        "source": "docs/legacy-history/paverbd-production-2026-05-21/docs/legacy/Knowledge_Base/01-Documentacio/CONSTITUCION_PAVER.md",
        "destinations": [
            "enjambre/hub/cupula-cuantica/mecanismo-07-constitution-enforcement/CONSTITUCION_PAVER.md",
        ],
        "expertos": [1],  # Director firma
    },
    {
        "source": "docs/biblias/BIBLIA_V27_INNOVACIONES_TECNICAS_BD_2026_05_12.md",
        "destinations": [
            "enjambre/hub/cupula-cuantica/mecanismo-01-gobernanza/BIBLIA_V27_INNOVACIONES_TECNICAS_BD.md",
        ],
        "expertos": [30, 31],
    },
]


def deploy(base: Path, dry_run: bool) -> tuple[int, int, int]:
    """Returns (copied, skipped_exists, missing_source)."""
    copied = 0
    skipped = 0
    missing = 0

    for mapping in BIBLIAS_MAPPING:
        src = resolve_source(base, mapping["source"])
        if not src.exists():
            print(f"  [MISSING] {mapping['source']}")
            missing += 1
            continue

        for dest_rel in mapping["destinations"]:
            dest = base / dest_rel
            if dest.exists():
                print(f"  [SKIP exists] {dest_rel}")
                skipped += 1
                continue

            if dry_run:
                print(f"  [DRY] {src.name} -> {dest_rel}")
                copied += 1
                continue

            # Crear destino + copiar
            dest.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(src, dest)
            print(f"  [OK] {src.name} -> {dest_rel}")
            copied += 1

    return copied, skipped, missing


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--base", type=Path, default=Path("F:/PaverOS"))
    g = parser.add_mutually_exclusive_group()
    g.add_argument("--dry-run", action="store_true", default=True)
    g.add_argument("--apply", action="store_true")
    args = parser.parse_args()

    print(f"Base: {args.base}")
    print(f"Mode: {'APPLY' if args.apply else 'DRY-RUN'}")
    print()

    copied, skipped, missing = deploy(args.base, dry_run=not args.apply)

    print()
    print(f"Total {'planificadas' if not args.apply else 'copiadas'}: {copied}")
    print(f"Skipped (ya existen): {skipped}")
    print(f"Missing sources: {missing}")
    return 0 if missing == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
