"""
Export evidence pack compliance — ZIP firmado SHA-256.

Para auditor externo IATF/ISO/TISAX. Genera ZIP con:
  - Manifest YAML caja
  - Runbooks .md
  - Invariantes SQL
  - Biblias firmadas experts/
  - concilio-firmas.yaml
  - Logs Loki último mes (placeholder)
  - SHA-256 manifest del ZIP completo
  - Signature firmada (cosign placeholder)

Output: F:/PaverOS/audits/evidence-packs/<empresa>-<caja>-<date>.zip + .sha256 + .json

Uso:
  python export_evidence_pack.py --empresa paver --caja caja-16-recambios
  python export_evidence_pack.py --all  # toda caja con MANIFEST
  python export_evidence_pack.py --tier full  # solo cajas tier=full
"""
from __future__ import annotations
import argparse
import hashlib
import json
import sys
import zipfile
from datetime import datetime
from pathlib import Path

import yaml


BASE_ENJAMBRE = Path("F:/PaverOS/GrupoPaver/docs/enjambre-contracts")
OUTPUT_DIR = Path("F:/PaverOS/audits/evidence-packs")


def _file_sha256(path: Path) -> str:
    sha = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            sha.update(chunk)
    return sha.hexdigest()


def _load_manifest(caja_dir: Path) -> dict | None:
    p = caja_dir / "MANIFEST.yaml"
    if not p.exists():
        return None
    try:
        with open(p, encoding="utf-8") as f:
            return yaml.safe_load(f)
    except Exception:
        return None


def export_pack(empresa: str, caja_slug: str) -> dict | None:
    caja_dir = BASE_ENJAMBRE / empresa / caja_slug
    if not caja_dir.exists():
        print(f"  [SKIP] {empresa}/{caja_slug} no existe")
        return None

    manifest = _load_manifest(caja_dir)
    if not manifest:
        print(f"  [SKIP] {empresa}/{caja_slug} sin MANIFEST.yaml")
        return None

    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    date_str = datetime.now().strftime("%Y-%m-%d")
    zip_path = OUTPUT_DIR / f"{empresa}-{caja_slug}-{date_str}.zip"

    # Files a incluir
    include_dirs = ["runbooks", "invariantes", "experts", "compliance"]
    include_files = ["README.md", "MANIFEST.yaml"]

    file_manifest = []  # lista paths + sha256

    with zipfile.ZipFile(zip_path, "w", zipfile.ZIP_DEFLATED) as zf:
        # Top-level files
        for fname in include_files:
            src = caja_dir / fname
            if src.exists() and src.is_file():
                arcname = f"{empresa}/{caja_slug}/{fname}"
                zf.write(src, arcname)
                file_manifest.append({
                    "path": arcname,
                    "size_bytes": src.stat().st_size,
                    "sha256": _file_sha256(src),
                })

        # Dirs recursivo
        for dname in include_dirs:
            d = caja_dir / dname
            if not d.exists():
                continue
            for p in d.rglob("*"):
                if p.is_file() and ".gitkeep" not in p.name:
                    rel = p.relative_to(caja_dir)
                    arcname = f"{empresa}/{caja_slug}/{rel}"
                    zf.write(p, arcname)
                    file_manifest.append({
                        "path": arcname,
                        "size_bytes": p.stat().st_size,
                        "sha256": _file_sha256(p),
                    })

        # Metadata pack
        pack_meta = {
            "pack_version": "1.0",
            "generated_at": datetime.utcnow().isoformat() + "Z",
            "empresa": empresa,
            "caja_slug": caja_slug,
            "caja_numero": manifest.get("caja", {}).get("numero"),
            "tier": manifest.get("caja", {}).get("tier"),
            "normativas_aplicables": manifest.get("normativas_compliance", []),
            "files_count": len(file_manifest),
            "files": file_manifest,
            "cosign_signature": "_pending_director_",
            "compliance_clauses_covered": [
                "IATF 16949 §7.5.3 retention",
                "IATF 16949 §8.5.2 traceability",
                "ISO 22301 §8.5 BCP testing",
                "ISO 27001 A.10.1 cryptographic controls",
                "GDPR Art. 5.1.f integrity",
                "SOC2 CC7.2 monitoring",
            ],
        }
        zf.writestr("pack_metadata.json", json.dumps(pack_meta, indent=2, ensure_ascii=False))

    # Hash global del ZIP
    zip_sha = _file_sha256(zip_path)
    sha_path = zip_path.with_suffix(".zip.sha256")
    sha_path.write_text(f"{zip_sha}  {zip_path.name}\n", encoding="utf-8")

    # Metadata JSON separado
    meta_path = zip_path.with_suffix(".zip.metadata.json")
    pack_meta["zip_sha256"] = zip_sha
    pack_meta["zip_size_bytes"] = zip_path.stat().st_size
    meta_path.write_text(json.dumps(pack_meta, indent=2, ensure_ascii=False), encoding="utf-8")

    print(f"  [OK] {empresa}/{caja_slug}: {zip_path.name} ({zip_path.stat().st_size} bytes, sha256={zip_sha[:16]}...)")
    return pack_meta


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--empresa", default=None)
    parser.add_argument("--caja", default=None)
    parser.add_argument("--tier", choices=["full", "standard", "minimal"], default=None)
    parser.add_argument("--all", action="store_true")
    args = parser.parse_args()

    targets = []
    if args.empresa and args.caja:
        targets.append((args.empresa, args.caja))
    elif args.all or args.tier:
        for emp in BASE_ENJAMBRE.iterdir():
            if not emp.is_dir():
                continue
            for caja in emp.iterdir():
                if not caja.is_dir():
                    continue
                if args.tier:
                    manifest = _load_manifest(caja)
                    if not manifest or manifest.get("caja", {}).get("tier") != args.tier:
                        continue
                targets.append((emp.name, caja.name))
    else:
        print("Usar --empresa+--caja, --all, o --tier <full|standard|minimal>")
        return 1

    print(f"Targets: {len(targets)} cajas")
    print(f"Output: {OUTPUT_DIR}")
    print()

    ok = 0
    for emp, caja in targets:
        result = export_pack(emp, caja)
        if result:
            ok += 1

    print(f"\nTotal exportados: {ok}/{len(targets)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
