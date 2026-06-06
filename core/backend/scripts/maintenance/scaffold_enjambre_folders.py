"""
Scaffolder estructura F:/PaverOS/GrupoPaver/docs/enjambre-contracts/ — Tarea #130 Director 2026-05-30

Genera estructura inicial folder enjambre simulando arquitectura objetivo
Hub-Cajas air-gapped (ADR-025 + ADR-036 mesh).

NO populates contenido real (modelos IA, certificados, datos) — solo
crea esqueleto + README contract templates listos para poblar.

Uso:
  cd F:/PaverOS/backend
  python scripts/maintenance/scaffold_enjambre_folders.py --dry-run
  python scripts/maintenance/scaffold_enjambre_folders.py --apply

Opciones:
  --dry-run  Lista cambios sin escribir (default seguro)
  --apply    Aplica los cambios
  --base     Path base (default F:/PaverOS/GrupoPaver/docs/enjambre-contracts)
  --empresa  Solo una empresa: paver | relem | fontime | grupo | all (default all)
  --caja     Solo una caja específica (numero) — opcional

Output: estructura folder con README.md por caja siguiendo plantilla
propuesta #130. Director valida + decide poblar.
"""
from __future__ import annotations
import argparse
import sys
from datetime import datetime
from pathlib import Path

# Cajas constitucionales numeradas (referencia: Constitución PaverOS + Biblias)
# Solo 30 cajas iniciales (subset operativo Fase 1-2), expandir en H2.
CAJAS_PRINCIPALES = [
    (1, "direccion", "Dirección general empresa"),
    (2, "rrhh", "Recursos Humanos + gestión talento"),
    (3, "finanzas", "Finanzas + contabilidad + AR/AP"),
    (4, "comercial", "Comercial + cotizaciones + clientes"),
    (5, "compras", "Compras + proveedores + Kraljic matrix"),
    (6, "logistica", "Logística inputs"),
    (7, "mantenimiento", "Mantenimiento general"),
    (8, "gmao", "GMAO (Gestión Mantenimiento Asistida Ordenador)"),
    (9, "calidad", "Calidad + IATF + 8D + NCR + Claims"),
    (10, "produccion", "Producción + OEE + Andon"),
    (11, "iso-14001", "Medio ambiente ISO 14001"),
    (12, "iso-45001", "Seguridad y Salud Ocupacional ISO 45001"),
    (13, "tisax", "Cyber + TISAX automotive"),
    (14, "gdpr-dpo", "GDPR + DPO + privacy"),
    (15, "ingenieria", "Ingeniería (compartida Grupo)"),
    (16, "recambios", "Recambios troqueles (Fase 1 PaverOS)"),
    (17, "stock-almacen", "Stock + almacén + inventario"),
    (18, "logistica-output", "Logística outputs + envíos"),
    (19, "gmao-utillaje", "GMAO específico utillaje (Caja08 Biblia)"),
    (20, "rdi", "I+D investigación y desarrollo"),
    (21, "metrologia", "Metrología + calibración ISO 17025"),
    (22, "comercial-postventa", "Comercial postventa + reclamaciones"),
    (23, "marketing", "Marketing + comunicación"),
    (24, "legal", "Legal + contratos"),
    (25, "facility", "Facility management + planta"),
    (26, "ti-infraestructura", "TI infraestructura + carbon footprint"),
    (27, "ti-aplicaciones", "TI aplicaciones + DevOps"),
    (28, "ia-modelos", "IA modelos + entrenamiento"),
    (29, "formacion", "Formación + ILUO matrix"),
    (30, "auditoria-interna", "Auditoría interna + compliance"),
]

CAJAS_COMPARTIDAS = [15]  # Solo Ingeniería compartida en propuesta inicial

CUPULA_MECANISMOS = [
    (1, "gobernanza"),
    (2, "rls-policy"),
    (3, "audit-chain"),
    (4, "tde-encryption"),
    (5, "backup-retention"),
    (6, "concilio-46-expertos"),
    (7, "constitution-enforcement"),
    (8, "invariants-bd"),
    (9, "hash-chain-integrity"),
    (10, "federated-learning"),
    (11, "ioc-propagation"),
    (12, "quarantine-mesh"),
    (13, "drill-dr-monthly"),
    (14, "carbon-footprint"),
    (15, "session-context-rls"),
    (16, "cosign-verification"),
]

EMPRESAS = ["paver", "relem", "fontime"]


def readme_template_caja(num: int, slug: str, descripcion: str, empresa: str) -> str:
    """Genera README.md para una caja."""
    fecha = datetime.now().strftime("%Y-%m-%d")
    return f"""# Caja {num:02d} — {slug.replace('-', ' ').title()}

**Empresa**: {empresa.capitalize()}
**Caja constitucional**: {num:02d}
**Descripción**: {descripcion}
**Responsable**: _<staff_id Director del departamento — pendiente asignación>_
**Estado**: `empty` (esqueleto generado {fecha})

## Misión

_{descripcion} para empresa {empresa.capitalize()}._

## Contratos I/O

### Entradas (INPUTS desde otras cajas o Hub)
- de Hub: _<qué recibe del Hub Sync Service — pendiente>_
- de caja-XX-otro: _<flujo cross-caja — pendiente>_

### Salidas (OUTPUTS a otras cajas o Hub)
- a Hub: _<telemetría push, datos consolidados — pendiente>_
- a caja-XX-otro: _<flujo cross-caja — pendiente>_

## APIs expuestas (cuando caja física exista)

- _<endpoints HTTP/MQTT/NATS — pendiente diseño>_

## Modelos IA locales

- _<modelo>: propósito + última versión + cosign hash — pendiente_

## Normativas aplicables

- _<IATF / ISO / VDA / GDPR — pendiente listado por experto normativo>_

## Runbooks

- `runbooks/operacion-diaria.md` (pendiente)
- `runbooks/incidente-XX.md` (pendiente)
- `runbooks/dr-failover.md` (pendiente)

## Telemetría push (canal inverso a Hub)

- Métricas que envía: _pendiente_
- Frecuencia: _pendiente (continua | batch)_

## Mesh + Federated (ADR-036)

- [ ] Esta caja participa en federated learning Hub↔Cajas
- [ ] Esta caja consume IoC threat intel del mesh
- [ ] SLA propagación entrante: <60s
- [ ] SLA IoC: <30s

## Estado migración H3

- [x] Estructura folder definida ({fecha})
- [ ] Responsable asignado
- [ ] Configs poblados
- [ ] Modelos IA seleccionados
- [ ] Runbooks redactados
- [ ] Probado contra simulador Hub
- [ ] Hardware H3 asignado
- [ ] Deploy producción enjambre

## Referencias

- Constitución PaverOS §<sección caja>
- ADR-025 Enjambre Hub-Cajas air-gapped (directiva permanente)
- ADR-036 Mesh + Federated Learning + IoC propagation

---
_Generado por scaffold_enjambre_folders.py {fecha} — pendiente poblado experto del dominio_
"""


def readme_template_hub() -> str:
    fecha = datetime.now().strftime("%Y-%m-%d")
    return f"""# Hub Central PaverOS

**Generado**: {fecha}
**Estado**: `empty` (esqueleto)
**HA**: activa-pasiva (ADR-027 RTO ≤60min RPO=0)

## Subcomponentes

- `cupula-cuantica/` — 16 mecanismos constitucionales
- `modelos-ia/` — modelos compartidos enjambre (paverbd-experts, unified:72b, vision)
- `sync-service/` — Hub Sync Service interno (ADR-030)
- `backups/` — backups encriptados AES-256 (ADR-031)
- `observabilidad/` — Grafana + Prometheus + Loki (ADR-032)

## Mesh role (ADR-036)

Hub coordina pero no monopoliza:
- Cajas hablan peer-to-peer entre sí
- Hub broadcast actualizaciones (modelos + reglas + IoC)
- Federated learning aggregator (FedProx)

Si Hub cae: mesh sigue degraded but operational.

---
_Generado por scaffold_enjambre_folders.py {fecha}_
"""


def readme_template_cupula_mecanismo(num: int, slug: str) -> str:
    fecha = datetime.now().strftime("%Y-%m-%d")
    return f"""# Mecanismo Cúpula {num:02d} — {slug.replace('-', ' ').title()}

**Generado**: {fecha}
**Estado**: `empty`

## Propósito

_<descripción del mecanismo según Constitución §{num}>_

## Implementación actual

_<referencia código backend / vistas BD / triggers>_

## Implementación H3 enjambre

_<cómo se traduce a hardware físico>_

---
_Generado por scaffold_enjambre_folders.py {fecha}_
"""


def make_box_subdirs(box_dir: Path):
    """Crea subdirs estándar de una caja con .gitkeep."""
    for sub in ["config", "modelos-ia", "datos-locales", "telemetria-push", "runbooks", "experts"]:
        sub_path = box_dir / sub
        sub_path.mkdir(parents=True, exist_ok=True)
        gitkeep = sub_path / ".gitkeep"
        if not gitkeep.exists():
            gitkeep.write_text(
                f"# {sub}\n# Placeholder — poblado pendiente experto dominio\n",
                encoding="utf-8",
            )


def scaffold(base: Path, empresa_filter: str, caja_filter: int | None, apply: bool):
    """Genera estructura enjambre."""
    actions: list[tuple[str, Path, str | None]] = []  # (action, path, content_preview)

    def queue(action: str, path: Path, content: str | None = None):
        actions.append((action, path, content))

    # Hub
    hub_root = base / "hub"
    queue("MKDIR", hub_root)
    queue("WRITE", hub_root / "README.md", readme_template_hub())

    cupula = hub_root / "cupula-cuantica"
    queue("MKDIR", cupula)
    for num, slug in CUPULA_MECANISMOS:
        mec_dir = cupula / f"mecanismo-{num:02d}-{slug}"
        queue("MKDIR", mec_dir)
        queue("WRITE", mec_dir / "README.md", readme_template_cupula_mecanismo(num, slug))

    for sub in ["modelos-ia", "sync-service", "backups", "observabilidad"]:
        queue("MKDIR", hub_root / sub)
        queue("WRITE", hub_root / sub / ".gitkeep", f"# {sub} hub — placeholder")

    # Grupo compartido
    if empresa_filter in ("grupo", "all"):
        grupo_root = base / "grupo"
        queue("MKDIR", grupo_root)
        queue("WRITE", grupo_root / "README.md",
              "# Grupo Pàver — recursos compartidos 3 empresas\n\n"
              "Solo cajas con responsabilidad cross-empresa (Ingeniería compartida).\n")
        for caja_num in CAJAS_COMPARTIDAS:
            entry = next((c for c in CAJAS_PRINCIPALES if c[0] == caja_num), None)
            if entry is None:
                continue
            num, slug, desc = entry
            if caja_filter and caja_filter != num:
                continue
            box_dir = grupo_root / f"caja-{num:02d}-{slug}"
            queue("MKDIR", box_dir)
            queue("WRITE", box_dir / "README.md", readme_template_caja(num, slug, desc, "grupo"))

    # Por empresa
    for empresa in EMPRESAS:
        if empresa_filter not in ("all", empresa):
            continue
        emp_root = base / empresa
        queue("MKDIR", emp_root)
        queue("WRITE", emp_root / "README.md",
              f"# Empresa {empresa.capitalize()}\n\n"
              f"Estructura cajas operativas {empresa}.\n")

        cupula_emp = emp_root / "cupula"
        queue("MKDIR", cupula_emp)
        queue("WRITE", cupula_emp / ".gitkeep",
              f"# Cúpula {empresa} — mecanismos específicos empresa (pendiente diseño)")

        for num, slug, desc in CAJAS_PRINCIPALES:
            if num in CAJAS_COMPARTIDAS:
                continue  # se gestiona en grupo/
            if caja_filter and caja_filter != num:
                continue
            box_dir = emp_root / f"caja-{num:02d}-{slug}"
            queue("MKDIR", box_dir)
            queue("WRITE", box_dir / "README.md", readme_template_caja(num, slug, desc, empresa))

    # Top-level README
    queue("WRITE", base / "README.md",
          "# Enjambre PaverOS — simulación carpetas H3\n\n"
          "Estructura objetivo arquitectura enjambre Hub-Cajas air-gapped\n"
          "(ADR-025 directiva permanente + ADR-036 mesh + federated learning).\n\n"
          "## Estructura\n\n"
          "- `hub/` — Hub central + cupula-cuantica (16 mecs) + modelos-ia + sync\n"
          "- `grupo/` — Cajas compartidas (Ingeniería 15)\n"
          "- `paver/`, `relem/`, `fontime/` — 29 cajas por empresa + cupula\n\n"
          "## Estado\n\n"
          f"Generado: {datetime.now().strftime('%Y-%m-%d')}\n"
          "Poblado: pendiente expertos dominios\n\n"
          "## Referencias\n\n"
          "- ADR-025 enjambre objetivo\n"
          "- ADR-036 mesh + federated\n"
          "- audits/2026-05-30-propuesta-enjambre-folders-structure.md\n")

    # Ejecutar
    mkdirs = sum(1 for a in actions if a[0] == "MKDIR")
    writes = sum(1 for a in actions if a[0] == "WRITE")
    print(f"\nAcciones planeadas: {mkdirs} MKDIR + {writes} WRITE")

    if apply:
        for action, path, content in actions:
            if action == "MKDIR":
                path.mkdir(parents=True, exist_ok=True)
                if path.name.startswith("caja-"):
                    make_box_subdirs(path)
            elif action == "WRITE" and content is not None:
                path.parent.mkdir(parents=True, exist_ok=True)
                if not path.exists():
                    path.write_text(content, encoding="utf-8")
        print(f"\n[OK] Estructura creada en {base}")
    else:
        print(f"\n(dry-run — no se escribió nada. Usa --apply para aplicar.)")
        for action, path, _ in actions[:20]:
            rel = path.relative_to(base.parent) if path.is_absolute() else path
            print(f"  {action:6s} {rel}")
        if len(actions) > 20:
            print(f"  ... ({len(actions) - 20} más)")


def main():
    parser = argparse.ArgumentParser(description="Scaffolder enjambre PaverOS")
    parser.add_argument("--base", type=Path, default=Path("F:/PaverOS/GrupoPaver/docs/enjambre-contracts"))
    parser.add_argument("--empresa", choices=["paver", "relem", "fontime", "grupo", "all"], default="all")
    parser.add_argument("--caja", type=int, default=None)
    g = parser.add_mutually_exclusive_group(required=False)
    g.add_argument("--dry-run", action="store_true", default=True)
    g.add_argument("--apply", action="store_true")
    args = parser.parse_args()

    apply = args.apply
    print(f"Base: {args.base}")
    print(f"Empresa filter: {args.empresa}")
    if args.caja:
        print(f"Caja filter: {args.caja}")
    print(f"Mode: {'APPLY' if apply else 'DRY-RUN'}")

    scaffold(args.base, args.empresa, args.caja, apply)
    return 0


if __name__ == "__main__":
    sys.exit(main())
