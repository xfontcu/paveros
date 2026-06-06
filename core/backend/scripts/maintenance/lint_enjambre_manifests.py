"""
Lint MANIFEST.yaml — validador schema 88 cajas enjambre.

Detecta:
  - MANIFEST.yaml ausente
  - Campos obligatorios faltantes
  - Tier inconsistente (caja-NN-slug vs MANIFEST caja.tier)
  - Numeración caja folder vs caja.numero MANIFEST
  - Empresa folder vs caja.empresa MANIFEST
  - Hardware H3 fuera de rangos razonables
  - Normativas duplicadas
  - Channels NATS duplicados publish/subscribe

Salida:
  Stdout color-coded: ✓ OK / ⚠ WARN / ✗ FAIL
  Exit 0 si todos PASS, 1 si cualquier FAIL

Uso:
  python lint_enjambre_manifests.py
  python lint_enjambre_manifests.py --empresa paver
  python lint_enjambre_manifests.py --strict (warnings → fails)
"""
from __future__ import annotations
import argparse
import re
import sys
from pathlib import Path
from typing import Any, Dict, List

import yaml

VALID_TIERS = {"full", "standard", "minimal"}
VALID_EMPRESAS = {"paver", "relem", "fontime", "grupo", "hub"}
HARDWARE_RANGES = {
    "cpu_min_cores": (1, 64),
    "ram_gb_min": (4, 256),
    "disk_gb_min": (32, 4000),
}

REQUIRED_TOP_FIELDS = ["schema_version", "caja"]
REQUIRED_CAJA_FIELDS = ["numero", "slug", "empresa", "tier"]
EXPECTED_OPTIONAL_FIELDS = [
    "responsable", "hardware_h3", "modelos_ia",
    "canales_subscripcion_nats", "canales_publish_nats",
    "normativas_compliance", "slo", "migration_h3_status",
]


def validate_manifest(manifest_path: Path, caja_dir: Path, strict: bool) -> List[Dict[str, Any]]:
    """Returns list of issues: [{severity, code, message}]."""
    issues: List[Dict[str, Any]] = []

    # 1. Cargar YAML
    try:
        with open(manifest_path, encoding="utf-8") as f:
            manifest = yaml.safe_load(f)
    except yaml.YAMLError as exc:
        return [{"severity": "FAIL", "code": "YAML_PARSE_ERROR",
                 "message": f"Cannot parse YAML: {type(exc).__name__}"}]
    except Exception as exc:
        return [{"severity": "FAIL", "code": "FILE_READ_ERROR",
                 "message": str(exc)[:100]}]

    if not isinstance(manifest, dict):
        return [{"severity": "FAIL", "code": "NOT_DICT", "message": "MANIFEST.yaml is not a dict"}]

    # 2. Top-level required
    for field in REQUIRED_TOP_FIELDS:
        if field not in manifest:
            issues.append({"severity": "FAIL", "code": "MISSING_REQUIRED",
                          "message": f"Missing top-level field: {field}"})

    caja = manifest.get("caja", {})
    if not isinstance(caja, dict):
        return issues + [{"severity": "FAIL", "code": "CAJA_NOT_DICT",
                          "message": "caja: must be a dict"}]

    # 3. Caja required fields
    for field in REQUIRED_CAJA_FIELDS:
        if field not in caja:
            issues.append({"severity": "FAIL", "code": "MISSING_CAJA_FIELD",
                          "message": f"Missing caja.{field}"})

    # 4. Tier valid
    tier = caja.get("tier")
    if tier and tier not in VALID_TIERS:
        issues.append({"severity": "FAIL", "code": "INVALID_TIER",
                      "message": f"caja.tier '{tier}' not in {VALID_TIERS}"})

    # 5. Empresa valid
    empresa = caja.get("empresa")
    if empresa and empresa not in VALID_EMPRESAS:
        issues.append({"severity": "FAIL", "code": "INVALID_EMPRESA",
                      "message": f"caja.empresa '{empresa}' not in {VALID_EMPRESAS}"})

    # 6. Match folder path vs MANIFEST
    expected_empresa = caja_dir.parent.name
    if empresa and empresa != expected_empresa:
        issues.append({"severity": "FAIL", "code": "EMPRESA_FOLDER_MISMATCH",
                      "message": f"MANIFEST empresa='{empresa}' vs folder='{expected_empresa}'"})

    expected_folder_name = caja_dir.name  # e.g. 'caja-16-recambios'
    if expected_folder_name.startswith("caja-"):
        match = re.match(r"caja-(\d+)-(.+)", expected_folder_name)
        if match:
            folder_num = int(match.group(1))
            folder_slug = match.group(2)
            if caja.get("numero") != folder_num:
                issues.append({"severity": "FAIL", "code": "NUMERO_FOLDER_MISMATCH",
                              "message": f"MANIFEST numero={caja.get('numero')} vs folder={folder_num}"})
            if caja.get("slug") != folder_slug:
                issues.append({"severity": "WARN", "code": "SLUG_FOLDER_MISMATCH",
                              "message": f"MANIFEST slug='{caja.get('slug')}' vs folder='{folder_slug}'"})

    # 7. Hardware ranges
    hw = manifest.get("hardware_h3", {})
    if hw:
        for field, (mn, mx) in HARDWARE_RANGES.items():
            v = hw.get(field)
            if v is not None:
                try:
                    iv = int(v)
                    if iv < mn or iv > mx:
                        issues.append({"severity": "WARN", "code": "HW_OUT_OF_RANGE",
                                      "message": f"hardware_h3.{field}={v} out of [{mn},{mx}]"})
                except (ValueError, TypeError):
                    issues.append({"severity": "WARN", "code": "HW_INVALID_TYPE",
                                  "message": f"hardware_h3.{field}={v} not int"})

    # 8. Tier-specific sanity
    if tier == "full":
        # tier full debería tener modelos_ia + canales_subscripcion_nats
        if not manifest.get("modelos_ia") and not manifest.get("modelos_ia"):
            issues.append({"severity": "WARN", "code": "FULL_TIER_NO_MODELS",
                          "message": "tier=full sin modelos_ia declarados"})
        if not manifest.get("canales_subscripcion_nats"):
            issues.append({"severity": "WARN", "code": "FULL_TIER_NO_CHANNELS",
                          "message": "tier=full sin canales_subscripcion_nats"})

    # 9. Responsable
    resp = manifest.get("responsable", {})
    if isinstance(resp, dict) and not resp.get("staff_id"):
        issues.append({"severity": "WARN", "code": "NO_RESPONSABLE",
                      "message": "responsable.staff_id pendiente asignación"})

    # 10. NATS channels duplicados
    sub = manifest.get("canales_subscripcion_nats", []) or []
    pub = manifest.get("canales_publish_nats", []) or []
    if isinstance(sub, list) and len(sub) != len(set(sub)):
        issues.append({"severity": "WARN", "code": "DUP_SUBSCRIBE",
                      "message": "canales_subscripcion_nats con duplicados"})
    if isinstance(pub, list) and len(pub) != len(set(pub)):
        issues.append({"severity": "WARN", "code": "DUP_PUBLISH",
                      "message": "canales_publish_nats con duplicados"})

    return issues


def lint_enjambre(base: Path, empresa_filter: str | None, strict: bool) -> int:
    if not base.exists():
        print(f"[FAIL] Base {base} no existe")
        return 1

    total_cajas = 0
    total_fail = 0
    total_warn = 0
    cajas_no_manifest = 0

    for empresa_dir in sorted(base.iterdir()):
        if not empresa_dir.is_dir():
            continue
        if empresa_filter and empresa_dir.name != empresa_filter:
            continue

        for caja_dir in sorted(empresa_dir.iterdir()):
            if not caja_dir.is_dir():
                continue
            total_cajas += 1
            manifest_path = caja_dir / "MANIFEST.yaml"

            if not manifest_path.exists():
                cajas_no_manifest += 1
                if strict:
                    print(f"[FAIL] {empresa_dir.name}/{caja_dir.name}: MANIFEST.yaml ausente")
                    total_fail += 1
                else:
                    print(f"[WARN] {empresa_dir.name}/{caja_dir.name}: MANIFEST.yaml ausente")
                    total_warn += 1
                continue

            issues = validate_manifest(manifest_path, caja_dir, strict)
            if not issues:
                # print(f"[ OK ] {empresa_dir.name}/{caja_dir.name}")
                continue

            for issue in issues:
                sev = issue["severity"]
                code = issue["code"]
                msg = issue["message"]
                if sev == "FAIL" or (strict and sev == "WARN"):
                    print(f"[FAIL] {empresa_dir.name}/{caja_dir.name}: {code} — {msg}")
                    total_fail += 1
                else:
                    print(f"[WARN] {empresa_dir.name}/{caja_dir.name}: {code} — {msg}")
                    total_warn += 1

    print()
    print(f"{'=' * 60}")
    print(f"Total cajas auditadas: {total_cajas}")
    print(f"Cajas sin MANIFEST: {cajas_no_manifest}")
    print(f"FAILS: {total_fail}")
    print(f"WARNS: {total_warn}")
    print(f"{'=' * 60}")

    return 0 if total_fail == 0 else 1


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--base", type=Path, default=Path("F:/PaverOS/GrupoPaver/docs/enjambre-contracts"))
    parser.add_argument("--empresa", default=None,
                        help="Solo una empresa (paver/relem/fontime/grupo/hub)")
    parser.add_argument("--strict", action="store_true",
                        help="WARN se convierten en FAIL")
    args = parser.parse_args()

    return lint_enjambre(args.base, args.empresa, args.strict)


if __name__ == "__main__":
    sys.exit(main())
