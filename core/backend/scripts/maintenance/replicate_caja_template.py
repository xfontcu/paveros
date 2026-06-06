"""
Replicate caja template — Director 2026-05-30 escala caja-16 → 122 cajas.

Toma caja-16-recambios-paver como template + adapta por dominio:
  - Numeración + slug + empresa
  - IAs primarias (no todas las cajas entrenan modelos)
  - Normativas aplicables (legal != calidad != mantenimiento)
  - Peers mesh específicos
  - Runbooks dominio-relevantes
  - Adaptive sizing (caja-24 legal NO necesita 36 archivos como caja-16 recambios)

Uso:
  python replicate_caja_template.py --dry-run
  python replicate_caja_template.py --apply
  python replicate_caja_template.py --caja 9 --empresa paver --apply
  python replicate_caja_template.py --tier minimal --empresa paver --apply

Tiers de poblado (multi-direccional avoid over-engineering):
  full      36 archivos como caja-16 (operativas técnicas/producción)
  standard  ~20 archivos (operativas administrativas)
  minimal   ~10 archivos (cajas pequeñas: legal, marketing)
"""
from __future__ import annotations
import argparse
import shutil
import sys
from datetime import datetime
from pathlib import Path

# ── Catálogo cajas con metadata para adaptación dominio ──────────────────────

CAJAS_CATALOG = {
    1: {"slug": "direccion", "desc": "Dirección general empresa", "tier": "standard",
        "primary_iaa": [], "normativas": ["ISO 9001", "TISAX"]},
    2: {"slug": "rrhh", "desc": "Recursos Humanos + gestión talento", "tier": "standard",
        "primary_iaa": [], "normativas": ["GDPR", "LOPDGDD", "ISO 9001"]},
    3: {"slug": "finanzas", "desc": "Finanzas + contabilidad + AR/AP", "tier": "standard",
        "primary_iaa": [], "normativas": ["ISO 9001", "SOC2"]},
    4: {"slug": "comercial", "desc": "Comercial + cotizaciones + clientes", "tier": "standard",
        "primary_iaa": [], "normativas": ["ISO 9001", "GDPR"]},
    5: {"slug": "compras", "desc": "Compras + proveedores + Kraljic matrix", "tier": "full",
        "primary_iaa": ["paverbd-kraljic-classifier"],
        "normativas": ["IATF 16949 §8.4", "ISO 9001", "VDA"]},
    6: {"slug": "logistica", "desc": "Logística inputs", "tier": "standard",
        "primary_iaa": [], "normativas": ["ISO 9001", "IATF"]},
    7: {"slug": "mantenimiento", "desc": "Mantenimiento general", "tier": "full",
        "primary_iaa": ["paverbd-failure-prediction"],
        "normativas": ["IATF 16949", "ISO 22301"]},
    8: {"slug": "gmao", "desc": "GMAO (Gestión Mantenimiento Asistida Ordenador)", "tier": "full",
        "primary_iaa": ["paverbd-failure-prediction"],
        "normativas": ["IATF 16949", "ISO 22301", "Caja08 Biblia"]},
    9: {"slug": "calidad", "desc": "Calidad + IATF + 8D + NCR + Claims", "tier": "full",
        "primary_iaa": ["paverbd-spc-western-electric", "paverbd-amfe-rpn-calculator"],
        "normativas": ["IATF 16949 §8.5.2", "VDA 2 PPAP", "ISO 9001", "VDA 6.3"]},
    10: {"slug": "produccion", "desc": "Producción + OEE + Andon", "tier": "full",
         "primary_iaa": ["paverbd-tonnage-validator"],
         "normativas": ["IATF 16949", "ISO 9001", "ISO 14001", "ISO 45001"]},
    11: {"slug": "iso-14001", "desc": "Medio ambiente ISO 14001", "tier": "standard",
         "primary_iaa": [], "normativas": ["ISO 14001", "ISO 14067"]},
    12: {"slug": "iso-45001", "desc": "Seguridad y Salud Ocupacional ISO 45001", "tier": "full",
         "primary_iaa": [], "normativas": ["ISO 45001", "Reglamento UE 2016/425"]},
    13: {"slug": "tisax", "desc": "Cyber + TISAX automotive", "tier": "full",
         "primary_iaa": ["paverbd-security"],
         "normativas": ["TISAX L4", "ISO 27001", "VDA"]},
    14: {"slug": "gdpr-dpo", "desc": "GDPR + DPO + privacy", "tier": "standard",
         "primary_iaa": [],
         "normativas": ["GDPR", "LOPDGDD 3/2018", "TISAX L4"]},
    15: {"slug": "ingenieria", "desc": "Ingeniería (compartida Grupo)", "tier": "full",
         "primary_iaa": ["paverbd-mdct-classifier", "paverbd-drawing-analyzer"],
         "normativas": ["IATF 16949 §8.3", "MDCT v6.3", "ISO 9001"],
         "shared_group": True},
    16: {"slug": "recambios", "desc": "Recambios troqueles (Fase 1 PaverOS)", "tier": "full",
         "primary_iaa": ["paverbd-sku-classifier"],
         "normativas": ["IATF 16949 §8.5.2", "VDA 2 PPAP", "MDCT v6.3", "ISO 22301"]},
    17: {"slug": "stock-almacen", "desc": "Stock + almacén + inventario", "tier": "standard",
         "primary_iaa": [], "normativas": ["IATF 16949", "ISO 9001"]},
    18: {"slug": "logistica-output", "desc": "Logística outputs + envíos", "tier": "standard",
         "primary_iaa": [], "normativas": ["ISO 9001", "IATF"]},
    19: {"slug": "gmao-utillaje", "desc": "GMAO específico utillaje", "tier": "full",
         "primary_iaa": ["paverbd-wear-prediction"],
         "normativas": ["IATF 16949", "MDCT v6.3"]},
    20: {"slug": "rdi", "desc": "I+D investigación y desarrollo", "tier": "standard",
         "primary_iaa": [], "normativas": ["ISO 9001", "ISO 14001"]},
    21: {"slug": "metrologia", "desc": "Metrología + calibración ISO 17025", "tier": "full",
         "primary_iaa": ["paverbd-msa-gauge-rr"],
         "normativas": ["ISO 17025", "IATF 16949 §7.1.5", "MSA 4th Ed."]},
    22: {"slug": "comercial-postventa", "desc": "Comercial postventa + reclamaciones", "tier": "standard",
         "primary_iaa": [], "normativas": ["IATF 16949", "ISO 9001"]},
    23: {"slug": "marketing", "desc": "Marketing + comunicación", "tier": "minimal",
         "primary_iaa": [], "normativas": ["GDPR"]},
    24: {"slug": "legal", "desc": "Legal + contratos", "tier": "minimal",
         "primary_iaa": [], "normativas": ["LOPDGDD", "Compliance corporativo"]},
    25: {"slug": "facility", "desc": "Facility management + planta", "tier": "standard",
         "primary_iaa": [], "normativas": ["ISO 14001", "ISO 45001"]},
    26: {"slug": "ti-infraestructura", "desc": "TI infraestructura + carbon footprint", "tier": "full",
         "primary_iaa": [], "normativas": ["ISO 27001", "ISO 14067", "ADR-032"]},
    27: {"slug": "ti-aplicaciones", "desc": "TI aplicaciones + DevOps", "tier": "full",
         "primary_iaa": [], "normativas": ["ISO 27001", "SOC2", "OWASP A1-A10"]},
    28: {"slug": "ia-modelos", "desc": "IA modelos + entrenamiento", "tier": "full",
         "primary_iaa": ["unified:72b coordinator"],
         "normativas": ["GDPR Art. 25", "ADR-036"]},
    29: {"slug": "formacion", "desc": "Formación + ILUO matrix", "tier": "standard",
         "primary_iaa": [], "normativas": ["GDPR", "ISO 9001"]},
    30: {"slug": "auditoria-interna", "desc": "Auditoría interna + compliance", "tier": "full",
         "primary_iaa": [], "normativas": ["IATF 16949", "ISO 9001", "SOC2"]},
}

EMPRESAS = ["paver", "relem", "fontime"]

TIER_SUBDIRS = {
    "full": ["config", "secrets", "modelos-ia", "datos-locales", "telemetria-push",
             "canales-mesh", "runbooks", "experts", "invariantes", "scripts",
             "compliance/iatf_evidence", "compliance/iso_evidence",
             "ui-overrides", "logs"],
    "standard": ["config", "secrets", "modelos-ia", "datos-locales",
                 "telemetria-push", "canales-mesh", "runbooks", "experts",
                 "invariantes", "compliance", "logs"],
    "minimal": ["config", "secrets", "datos-locales", "runbooks", "experts",
                "compliance", "logs"],
}


def generate_readme(empresa: str, num: int, meta: dict, fecha: str) -> str:
    iaa_list = "\n  ".join(f"- {m}" for m in meta.get("primary_iaa", [])) or "_(consume TIER 0+1 común, no entrena primarios)_"
    normativas_list = "\n  ".join(f"- {n}" for n in meta.get("normativas", []))
    return f"""# Caja {num:02d} — {meta['slug'].replace('-', ' ').title()} ({empresa.capitalize()})

**Empresa**: {empresa.capitalize()}
**Caja constitucional**: {num:02d}
**Slug**: `{meta['slug']}`
**Descripción**: {meta['desc']}
**Tier poblado**: `{meta['tier']}`
**Responsable**: _<pendiente staff_id Director>_
**Estado**: `replicada-{fecha}` (desde template caja-16-recambios)

## Misión

{meta['desc']} para empresa {empresa.capitalize()}.

## IA primaria (entrenadora federated)

  {iaa_list}

## Normativas aplicables

  {normativas_list}

## Referencias

- Template origen: `paver/caja-16-recambios/` (modelo completo Concilio)
- ADR-025 enjambre objetivo
- ADR-036 mesh + federated
- Constitución PaverOS §{num}

---
_Generado por replicate_caja_template.py {fecha}. Pendiente poblado experto dominio + Director firma._
"""


def generate_manifest(empresa: str, num: int, meta: dict) -> str:
    iaa_yaml = "\n".join(f"    - {m}" for m in meta.get("primary_iaa", [])) or "    []"
    norm_yaml = "\n".join(f"  - {n}" for n in meta.get("normativas", []))
    return f"""# MANIFEST.yaml — Caja {num} {meta['slug']} {empresa.capitalize()}
schema_version: 1.0
caja:
  numero: {num}
  slug: {meta['slug']}
  empresa: {empresa}
  tier: {meta['tier']}
  shared_group: {str(meta.get('shared_group', False)).lower()}

primary_iaa_models:
{iaa_yaml}

normativas_compliance:
{norm_yaml}

hardware_h3:
  cpu_min_cores: {8 if meta['tier'] == 'full' else 4}
  ram_gb_min: {32 if meta['tier'] == 'full' else 16}
  gpu_vram_gb_min: {12 if meta['primary_iaa'] else 8}
  disk_gb_min: {256 if meta['tier'] == 'full' else 128}

migration_h3_status:
  estructura_folder: complete
  manifest_yaml: complete
  poblado_experto: pending
  director_signature: pending
"""


def populate_caja(
    base: Path, empresa: str, num: int, meta: dict,
    template_src: Path | None, dry_run: bool,
) -> list[Path]:
    """Genera estructura caja-{num} en {empresa}/. Retorna paths creados."""
    if meta.get("shared_group") and empresa != "grupo":
        return []  # Caja compartida solo en grupo/

    caja_dir = base / empresa / f"caja-{num:02d}-{meta['slug']}"
    created = []
    fecha = datetime.now().strftime("%Y-%m-%d")

    # 1. README
    readme_content = generate_readme(empresa, num, meta, fecha)
    created.append((caja_dir / "README.md", readme_content))

    # 2. MANIFEST
    manifest_content = generate_manifest(empresa, num, meta)
    created.append((caja_dir / "MANIFEST.yaml", manifest_content))

    # 3. Subdirs por tier
    subdirs = TIER_SUBDIRS[meta["tier"]]
    for sub in subdirs:
        gitkeep_path = caja_dir / sub / ".gitkeep"
        gitkeep_content = (
            f"# {sub} — caja {num} {meta['slug']} {empresa}\n"
            f"# Tier: {meta['tier']}\n"
            f"# Poblado pendiente experto dominio\n"
            f"# Referencia template: paver/caja-16-recambios/{sub}/\n"
        )
        created.append((gitkeep_path, gitkeep_content))

    if dry_run:
        return [p for p, _ in created]

    # Aplicar
    for path, content in created:
        path.parent.mkdir(parents=True, exist_ok=True)
        if not path.exists():
            path.write_text(content, encoding="utf-8")

    return [p for p, _ in created]


def main():
    parser = argparse.ArgumentParser(description="Replicar caja template")
    parser.add_argument("--base", type=Path, default=Path("F:/PaverOS/GrupoPaver/docs/enjambre-contracts"))
    parser.add_argument("--template", type=Path,
                        default=Path("F:/PaverOS/GrupoPaver/docs/enjambre-contracts/paver/caja-16-recambios"))
    parser.add_argument("--empresa", choices=EMPRESAS + ["grupo", "all"], default="all")
    parser.add_argument("--caja", type=int, default=None, help="Solo una caja (1-30)")
    parser.add_argument("--tier", choices=["full", "standard", "minimal"],
                        help="Override tier (default usa CAJAS_CATALOG)")
    g = parser.add_mutually_exclusive_group()
    g.add_argument("--dry-run", action="store_true", default=True)
    g.add_argument("--apply", action="store_true")
    args = parser.parse_args()

    apply = args.apply
    target_empresas = [args.empresa] if args.empresa != "all" else EMPRESAS + ["grupo"]
    target_cajas = [args.caja] if args.caja else list(CAJAS_CATALOG.keys())

    print(f"Base: {args.base}")
    print(f"Template: {args.template}")
    print(f"Empresas: {target_empresas}")
    print(f"Cajas: {len(target_cajas)}")
    print(f"Mode: {'APPLY' if apply else 'DRY-RUN'}")
    print()

    total_files = 0
    for num in target_cajas:
        if num not in CAJAS_CATALOG:
            print(f"⚠ Caja {num} no en catálogo, skip")
            continue
        meta = dict(CAJAS_CATALOG[num])
        if args.tier:
            meta["tier"] = args.tier

        for emp in target_empresas:
            if meta.get("shared_group"):
                if emp != "grupo":
                    continue  # skip non-grupo
            else:
                if emp == "grupo":
                    continue  # solo cajas no-shared en grupo

            created = populate_caja(args.base, emp, num, meta, args.template, dry_run=not apply)
            total_files += len(created)

            if not apply:
                print(f"  caja-{num:02d}-{meta['slug']} ({emp}, tier={meta['tier']}) -> {len(created)} archivos")

    print()
    print(f"Total archivos {'planificados' if not apply else 'creados'}: {total_files}")
    if not apply:
        print("(dry-run — usar --apply para ejecutar)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
