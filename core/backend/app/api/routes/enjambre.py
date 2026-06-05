"""Enjambre introspection endpoints — Director 2026-05-30.

Lee filesystem F:/PaverOS/enjambre/ y expone:
  GET /enjambre/inventory                  Resumen cajas por empresa + tier
  GET /enjambre/cajas/{empresa}            Lista cajas de una empresa
  GET /enjambre/caja/{empresa}/{caja_slug}/manifest    Manifest YAML caja
  GET /enjambre/caja/{empresa}/{caja_slug}/status      Estado migration H3
  GET /enjambre/health                     Health global enjambre

Acceso: require security_level=5+ (Director + jefes departamento).
"""
import os
from pathlib import Path
from typing import Any, Dict, List, Optional

import yaml
from fastapi import APIRouter, Depends, HTTPException

from app.api.dependencies import get_current_user, require_security_level
from app.api.error_handler_fixed import catch_api_errors

router = APIRouter()

ENJAMBRE_BASE = Path(os.environ.get("ENJAMBRE_BASE", "F:/PaverOS/enjambre"))


def _safe_caja_path(empresa: str, caja_slug: str) -> Path:
    """Sanitiza path (anti-directory traversal)."""
    if "/" in empresa or ".." in empresa:
        raise HTTPException(400, "empresa inválida")
    if "/" in caja_slug or ".." in caja_slug:
        raise HTTPException(400, "caja_slug inválida")
    if not caja_slug.startswith("caja-"):
        # Permitir hub/cupula-cuantica/etc
        full = ENJAMBRE_BASE / empresa / caja_slug
    else:
        full = ENJAMBRE_BASE / empresa / caja_slug
    return full


def _load_manifest(caja_dir: Path) -> Optional[Dict[str, Any]]:
    manifest_path = caja_dir / "MANIFEST.yaml"
    if not manifest_path.exists():
        return None
    try:
        with open(manifest_path, encoding="utf-8") as f:
            return yaml.safe_load(f)
    except Exception:
        return None


def _count_subdirs(caja_dir: Path) -> int:
    if not caja_dir.exists():
        return 0
    return sum(1 for c in caja_dir.iterdir() if c.is_dir())


def _count_files(caja_dir: Path) -> int:
    if not caja_dir.exists():
        return 0
    return sum(1 for p in caja_dir.rglob("*") if p.is_file() and ".gitkeep" not in p.name)


def _migration_status(manifest: Optional[Dict[str, Any]]) -> Dict[str, Any]:
    if not manifest:
        return {"complete_pct": 0, "checklist": []}
    mig = manifest.get("migration_h3_status", {})
    items = list(mig.items())
    if not items:
        return {"complete_pct": 0, "checklist": []}
    complete = sum(1 for _, v in items if v == "complete")
    return {
        "complete_pct": round(100 * complete / len(items), 1),
        "checklist": [{"item": k, "status": v} for k, v in items],
    }


# ── Endpoints ─────────────────────────────────────────────────────────────────


@router.get("/enjambre/inventory")
@catch_api_errors
async def enjambre_inventory(current_user: dict = Depends(require_security_level(5))):
    """Resumen global enjambre: cajas por empresa + tiers + completitud."""
    if not ENJAMBRE_BASE.exists():
        return {"empresas": [], "total_cajas": 0, "note": "enjambre/ folder no existe"}

    summary: Dict[str, Any] = {"empresas": [], "total_cajas": 0, "total_files": 0}

    for empresa_dir in sorted(ENJAMBRE_BASE.iterdir()):
        if not empresa_dir.is_dir():
            continue
        empresa_name = empresa_dir.name
        cajas: List[Dict[str, Any]] = []
        for caja_dir in sorted(empresa_dir.iterdir()):
            if not caja_dir.is_dir():
                continue
            manifest = _load_manifest(caja_dir)
            cajas.append({
                "name": caja_dir.name,
                "tier": manifest.get("caja", {}).get("tier") if manifest else "unknown",
                "subdirs": _count_subdirs(caja_dir),
                "files": _count_files(caja_dir),
                "has_manifest": manifest is not None,
                "responsable_assigned": bool(
                    manifest and manifest.get("responsable", {}).get("staff_id")
                ) if manifest else False,
            })
        summary["empresas"].append({
            "name": empresa_name,
            "cajas_count": len(cajas),
            "cajas": cajas,
        })
        summary["total_cajas"] += len(cajas)
        summary["total_files"] += sum(c["files"] for c in cajas)

    return summary


@router.get("/enjambre/cajas/{empresa}")
@catch_api_errors
async def list_cajas_empresa(
    empresa: str,
    current_user: dict = Depends(require_security_level(5)),
):
    """Lista cajas de una empresa (paver/relem/fontime/grupo/hub)."""
    empresa_dir = ENJAMBRE_BASE / empresa
    if "/" in empresa or ".." in empresa:
        raise HTTPException(400, "empresa inválida")
    if not empresa_dir.exists() or not empresa_dir.is_dir():
        raise HTTPException(404, f"Empresa {empresa} no encontrada en enjambre")

    cajas = []
    for caja_dir in sorted(empresa_dir.iterdir()):
        if not caja_dir.is_dir():
            continue
        manifest = _load_manifest(caja_dir)
        cajas.append({
            "slug": caja_dir.name,
            "subdirs": _count_subdirs(caja_dir),
            "files": _count_files(caja_dir),
            "tier": manifest.get("caja", {}).get("tier") if manifest else None,
            "migration": _migration_status(manifest),
        })
    return {"empresa": empresa, "total": len(cajas), "cajas": cajas}


@router.get("/enjambre/caja/{empresa}/{caja_slug}/manifest")
@catch_api_errors
async def caja_manifest(
    empresa: str,
    caja_slug: str,
    current_user: dict = Depends(require_security_level(5)),
):
    """Manifest YAML completo de una caja."""
    caja_dir = _safe_caja_path(empresa, caja_slug)
    if not caja_dir.exists():
        raise HTTPException(404, f"Caja {empresa}/{caja_slug} no encontrada")
    manifest = _load_manifest(caja_dir)
    if not manifest:
        raise HTTPException(404, "MANIFEST.yaml no presente en esta caja")
    return manifest


@router.get("/enjambre/caja/{empresa}/{caja_slug}/status")
@catch_api_errors
async def caja_status(
    empresa: str,
    caja_slug: str,
    current_user: dict = Depends(require_security_level(5)),
):
    """Estado completo caja: manifest + migration + files inventory."""
    caja_dir = _safe_caja_path(empresa, caja_slug)
    if not caja_dir.exists():
        raise HTTPException(404, f"Caja {empresa}/{caja_slug} no encontrada")

    manifest = _load_manifest(caja_dir)
    subdirs_detail = []
    for sub in sorted(caja_dir.iterdir()):
        if sub.is_dir():
            files = [p.name for p in sub.iterdir() if p.is_file() and ".gitkeep" not in p.name]
            subdirs_detail.append({
                "subdir": sub.name,
                "files_count": len(files),
                "files_sample": files[:5],
            })

    return {
        "empresa": empresa,
        "caja_slug": caja_slug,
        "manifest_present": manifest is not None,
        "manifest_summary": {
            "tier": manifest.get("caja", {}).get("tier") if manifest else None,
            "numero": manifest.get("caja", {}).get("numero") if manifest else None,
            "responsable": manifest.get("responsable", {}) if manifest else None,
        } if manifest else None,
        "migration_h3": _migration_status(manifest),
        "subdirs": subdirs_detail,
        "total_files": _count_files(caja_dir),
    }


@router.get("/enjambre/health")
@catch_api_errors
async def enjambre_health(current_user: dict = Depends(require_security_level(5))):
    """Health global enjambre — alertas si cajas sin manifest / sin responsable."""
    if not ENJAMBRE_BASE.exists():
        return {"status": "not_initialized", "reason": "enjambre/ folder no existe"}

    issues = []
    total_cajas = 0
    cajas_complete = 0

    for empresa_dir in ENJAMBRE_BASE.iterdir():
        if not empresa_dir.is_dir():
            continue
        for caja_dir in empresa_dir.iterdir():
            if not caja_dir.is_dir():
                continue
            total_cajas += 1
            manifest = _load_manifest(caja_dir)
            if not manifest:
                issues.append({
                    "caja": f"{empresa_dir.name}/{caja_dir.name}",
                    "issue": "MANIFEST_MISSING",
                    "severity": "MEDIUM",
                })
                continue
            responsable = manifest.get("responsable", {}).get("staff_id")
            if not responsable:
                issues.append({
                    "caja": f"{empresa_dir.name}/{caja_dir.name}",
                    "issue": "RESPONSABLE_NOT_ASSIGNED",
                    "severity": "MEDIUM",
                })
            migration = _migration_status(manifest)
            if migration.get("complete_pct", 0) >= 70:
                cajas_complete += 1

    completeness_pct = round(100 * cajas_complete / total_cajas, 1) if total_cajas else 0
    status = "healthy" if completeness_pct >= 50 else "degraded" if completeness_pct >= 20 else "initial"
    return {
        "status": status,
        "total_cajas": total_cajas,
        "cajas_complete_pct": completeness_pct,
        "issues_count": len(issues),
        "issues_top_10": issues[:10],
    }
