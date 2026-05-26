"""V479 VISI import con preview + audit + Director validation.

4 endpoints:
  - POST   /preview-import         crea job, extract+adapt async
  - GET    /preview-import/{job}   status + components
  - POST   /confirm-import/{job}   confirmar selección + INSERT batch
  - POST   /cancel-import/{job}    anular antes de confirmar

Flujo:
  1. preview-import → job_id=NEWGUID, status=extracting, BackgroundTask
  2. background ejecuta visi_full_extract.extract + adapter strict + INSERT job_components
  3. status pasa a ready_for_review
  4. Frontend pintar tabla preview, Director edita accepted/is_spare_part_override
  5. confirm-import → sp_visi_import_confirm BD inserta die_components en batch
  6. audit_ledger queda con trazabilidad completa
"""
import asyncio
import hashlib
import json
import logging
import os
import sys
from datetime import datetime
from pathlib import Path
from typing import Any, Optional
from uuid import UUID, uuid4

from fastapi import APIRouter, BackgroundTasks, Depends, File, Form, HTTPException, Request, UploadFile
from pydantic import BaseModel, Field

from app.api.dependencies import get_current_user
from app.api.error_handler_fixed import catch_api_errors
from app.database import db
from app.middleware.rate_limit import limiter

logger = logging.getLogger(__name__)
router = APIRouter()

# Scripts dir para importar adapter
_SCRIPTS_DIR = Path(__file__).resolve().parents[3] / "scripts" / "visi"  # V501 Fase 4 cleanup
if str(_SCRIPTS_DIR) not in sys.path:
    sys.path.insert(0, str(_SCRIPTS_DIR))


# ── Schemas ──────────────────────────────────────────────────────────────────

class PreviewImportRequest(BaseModel):
    wkf_path: str = Field(..., description="Ruta absoluta del archivo .wkf (servidor)")
    die_number_override: Optional[str] = Field(None, description="Forzar Util Nº si extractor no lo detecta")
    strict_posicion: bool = Field(True, description="True: requiere Posición Recanvis explícita. False: cascada legacy Posición→Codigo→prefix(Nomenclature)→Artículo para casos donde Posición aún no se rellena en VISI.")


class PreviewImportResponse(BaseModel):
    job_id: str
    status: str
    wkf_filename: str
    message: str


class ComponentPreview(BaseModel):
    id: str
    body_index: int
    position_code: str
    position_source: Optional[str]
    visi_body_name: Optional[str]
    descripcion: Optional[str]
    tipo_componente: Optional[str]
    material: Optional[str]
    cantidad: Optional[int]
    proveedor: Optional[str]
    bbox_x_mm: Optional[float]
    bbox_y_mm: Optional[float]
    bbox_z_mm: Optional[float]
    accepted_by_director: bool
    is_spare_part_override: Optional[bool]


class PreviewStatusResponse(BaseModel):
    job_id: str
    status: str
    wkf_filename: str
    die_number_detected: Optional[str]
    total_bodies_visi: Optional[int]
    total_with_posicion: Optional[int]
    total_skipped_extract: Optional[int]
    total_proposed_import: Optional[int]
    error_message: Optional[str]
    components: list[ComponentPreview] = []


class ConfirmImportRequest(BaseModel):
    decisions: list[dict] = Field(..., description="Lista de {component_id, accepted, is_spare_part_override?}")


class ConfirmImportResponse(BaseModel):
    job_id: str
    status: str
    inserted: int
    skipped: int


# ── Helpers ──────────────────────────────────────────────────────────────────

def _sha256_file(path: str) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def _resolve_die_id(die_number: str, company_id: str) -> Optional[str]:
    """Busca engineering.dies por die_number → id."""
    try:
        rows = db.execute_query(
            "SELECT TOP 1 id FROM engineering.dies WHERE die_number=? AND company_id=? AND is_active=1",
            [die_number, company_id]
        )
        return str(rows[0]["id"]) if rows else None
    except Exception as e:
        logger.warning("resolve_die_id error: %s", e)
        return None


def _run_extract_and_adapt(job_id: str, wkf_path: str, die_override: Optional[str], company_id: str, strict_posicion: bool = True):
    """Background task: extract VISI + adapt strict + INSERT job_components."""
    try:
        # Marcar status extracting (ya está al crear, esto es por seguridad)
        from visi_to_paverbd_adapter import adapt_extractor_payload  # noqa
        import visi_full_extract as extractor  # noqa

        logger.info("V479 job %s extract+adapt start: %s", job_id, wkf_path)

        visi, asm = extractor.open_or_reuse(wkf_path)
        keys, bodies = visi.GetVisibleEntities()
        total_bodies = len(bodies)

        # V480: búsqueda AMPLIA — extraer TODOS los bodies sin filtrar por
        # metadata visible. El adapter strict descartará los que no tengan
        # campo `Posición` rellenado.
        components_raw = []
        for i in range(1, total_bodies + 1):
            try:
                b = bodies.Item(i)
                if b is None:
                    continue
                comp = extractor.extract_component(b, asm, i)
                components_raw.append(comp)
            except Exception:
                continue

        # Auto-detectar die_number desde util_n del raw (antes del filtro strict
        # que descartaría todos los bodies y dejaría util_n_detected vacío)
        detected_die = die_override
        if not detected_die:
            for comp in components_raw:
                un = (comp.get("util_n") or "").strip()
                if un:
                    detected_die = un
                    break
        if not detected_die:
            detected_die = "UNKNOWN"

        raw_payload = {
            "wkf_file": wkf_path,
            "die_number": detected_die,
            "bodies_total": total_bodies,
            "components_count": len(components_raw),
            "components": components_raw,
        }

        # Adapter (strict configurable: True=Recanvis explícito, False=cascada legacy)
        adapted_payload, stats = adapt_extractor_payload(
            raw_payload, die_number_override=detected_die, strict_posicion_explicit=strict_posicion
        )

        # Resolver die_id
        die_id = _resolve_die_id(adapted_payload["die_number"], company_id)

        # INSERT job_components batch — los 8 campos Director + extras
        for comp in adapted_payload["components"]:
            db.execute_non_query(
                """
                INSERT INTO engineering.visi_import_job_components
                    (id, job_id, body_index, position_code, position_source,
                     revision_code, visi_body_name, descripcion,
                     component_category, tipo_componente,
                     material, tratamiento, dureza_hrc, acabado,
                     bbox_x_mm, bbox_y_mm, bbox_z_mm,
                     cantidad, proveedor, medidas_brutas,
                     image_path,
                     accepted_by_director, is_spare_part_override,
                     full_payload_json, company_id)
                VALUES (NEWID(), ?, ?, ?, ?,
                        ?, ?, ?, NULL, ?,
                        ?, ?, ?, ?,
                        ?, ?, ?,
                        ?, ?, ?,
                        ?,
                        1, NULL,
                        ?, ?)
                """,
                [
                    job_id,
                    int(comp.get("_index", 0)) if isinstance(comp.get("_index"), int) else 0,
                    comp.get("position_code"),
                    None,  # position_source — el adapter lo trae en info_extra; revisitar V481
                    comp.get("revision_code") or "//",  # MDCT 4.3.35: // = original
                    comp.get("visi_body_name"), None,  # descripcion lo trae visi_body_name
                    comp.get("tipo_componente"),
                    comp.get("material"), comp.get("tratamiento_termico"),
                    comp.get("dureza_hrc"), comp.get("recubrimiento"),
                    comp.get("bbox_x_mm"), comp.get("bbox_y_mm"), comp.get("bbox_z_mm"),
                    comp.get("cantidad"), comp.get("proveedor"), comp.get("medidas_brutas"),
                    comp.get("image_path"),  # V500: PNG path desde extractor --capture-images
                    json.dumps(comp, ensure_ascii=False, default=str),
                    company_id,
                ]
            )

        # Actualizar job a ready_for_review
        db.execute_non_query(
            """
            UPDATE engineering.visi_import_jobs
               SET status='ready_for_review',
                   die_number_detected=?,
                   die_id=?,
                   total_bodies_visi=?,
                   total_with_posicion=?,
                   total_skipped_extract=?,
                   total_proposed_import=?,
                   extracted_at=SYSUTCDATETIME(),
                   modified_at=SYSUTCDATETIME()
             WHERE id=?
            """,
            [
                adapted_payload["die_number"], die_id,
                total_bodies, len(adapted_payload["components"]),
                sum(stats.get("skipped_by_reason", {}).values()),
                len(adapted_payload["components"]),
                job_id
            ]
        )
        logger.info("V479 job %s ready_for_review: %d components", job_id, len(adapted_payload["components"]))

    except Exception as e:
        logger.exception("V479 job %s FAILED", job_id)
        try:
            db.execute_non_query(
                """
                UPDATE engineering.visi_import_jobs
                   SET status='error', error_message=?, error_stage='extract',
                       modified_at=SYSUTCDATETIME()
                 WHERE id=?
                """,
                [str(e)[:1900], job_id]
            )
        except Exception:
            pass


# ── Endpoints ────────────────────────────────────────────────────────────────

_UPLOAD_DIR = Path(r"F:\PaverOS\storage\visi\uploads")


@router.post("/preview-import-upload", response_model=PreviewImportResponse)
@limiter.limit("10/minute")
@catch_api_errors
async def preview_import_upload(
    request: Request,
    background_tasks: BackgroundTasks,
    wkf_file: UploadFile = File(...),
    die_number_override: Optional[str] = Form(None),
    current_user: dict = Depends(get_current_user),
):
    """V479+ upload multipart: guarda el .wkf en storage/visi/uploads y arranca preview."""
    if not wkf_file.filename or not wkf_file.filename.lower().endswith(".wkf"):
        raise HTTPException(400, "Solo archivos .wkf admitidos")

    company_id = str(current_user.get("company_id") or "")
    started_by = str(current_user.get("staff_id") or "")
    if not company_id or not started_by:
        raise HTTPException(401, "JWT sin staff_id/company_id")

    _UPLOAD_DIR.mkdir(parents=True, exist_ok=True)
    job_uuid = str(uuid4())
    saved_path = _UPLOAD_DIR / f"{job_uuid}_{wkf_file.filename}"

    hasher = hashlib.sha256()
    bytes_total = 0
    with saved_path.open("wb") as fh:
        while True:
            chunk = await wkf_file.read(65536)
            if not chunk:
                break
            hasher.update(chunk)
            fh.write(chunk)
            bytes_total += len(chunk)
    if bytes_total == 0:
        saved_path.unlink(missing_ok=True)
        raise HTTPException(400, "Archivo vacío")

    wkf_sha256 = hasher.hexdigest()
    rows = db.execute_query(
        """
        DECLARE @job_id UNIQUEIDENTIFIER;
        EXEC engineering.sp_visi_import_create_job
            @wkf_path=?, @wkf_filename=?, @wkf_sha256=?,
            @started_by=?, @company_id=?, @job_id=@job_id OUTPUT;
        SELECT @job_id AS job_id;
        """,
        [str(saved_path), wkf_file.filename, wkf_sha256, started_by, company_id]
    )
    job_id = str(rows[0]["job_id"])

    background_tasks.add_task(
        _run_extract_and_adapt, job_id, str(saved_path),
        die_number_override.strip() if die_number_override else None,
        company_id
    )

    return PreviewImportResponse(
        job_id=job_id, status="extracting", wkf_filename=wkf_file.filename,
        message=f"Archivo subido ({bytes_total} bytes), extract+adapt en curso."
    )


@router.post("/preview-import", response_model=PreviewImportResponse)
@limiter.limit("10/minute")
@catch_api_errors
def preview_import(
    request: Request,
    req: PreviewImportRequest,
    background_tasks: BackgroundTasks,
    current_user: dict = Depends(get_current_user),
):
    """V479 paso 1: extract+adapt async, devuelve job_id para polling."""
    wkf_path = req.wkf_path.strip()
    if not os.path.isfile(wkf_path):
        raise HTTPException(404, f"Archivo no existe: {wkf_path}")

    company_id = str(current_user.get("company_id") or "")
    started_by = str(current_user.get("staff_id") or "")
    if not company_id or not started_by:
        raise HTTPException(401, "JWT sin staff_id/company_id")

    wkf_filename = os.path.basename(wkf_path)
    wkf_sha256 = _sha256_file(wkf_path)

    # Crear job
    rows = db.execute_query(
        """
        DECLARE @job_id UNIQUEIDENTIFIER;
        EXEC engineering.sp_visi_import_create_job
            @wkf_path=?, @wkf_filename=?, @wkf_sha256=?,
            @started_by=?, @company_id=?, @job_id=@job_id OUTPUT;
        SELECT @job_id AS job_id;
        """,
        [wkf_path, wkf_filename, wkf_sha256, started_by, company_id]
    )
    job_id = str(rows[0]["job_id"])

    background_tasks.add_task(_run_extract_and_adapt, job_id, wkf_path, req.die_number_override, company_id, req.strict_posicion)

    return PreviewImportResponse(
        job_id=job_id, status="extracting", wkf_filename=wkf_filename,
        message="Job creado, extract+adapt en curso. Hacer GET /preview-import/{job_id} para polling."
    )


@router.get("/preview-import/{job_id}", response_model=PreviewStatusResponse)
@limiter.limit("60/minute")
@catch_api_errors
def preview_import_status(
    request: Request,
    job_id: str,
    current_user: dict = Depends(get_current_user),
):
    """V479 paso 2: estado del job + lista components si ready_for_review."""
    company_id = str(current_user.get("company_id") or "")

    jobs = db.execute_query(
        """
        SELECT id, wkf_filename, status, die_number_detected,
               total_bodies_visi, total_with_posicion, total_skipped_extract,
               total_proposed_import, error_message
        FROM engineering.visi_import_jobs
        WHERE id=? AND company_id=?
        """,
        [job_id, company_id]
    )
    if not jobs:
        raise HTTPException(404, f"Job {job_id} no existe o no tienes acceso")
    j = jobs[0]

    components = []
    if j["status"] == "ready_for_review":
        rows = db.execute_query(
            """
            SELECT TOP 5000 id, body_index, position_code, position_source,
                   visi_body_name, descripcion, tipo_componente,
                   material, cantidad, proveedor,
                   bbox_x_mm, bbox_y_mm, bbox_z_mm,
                   accepted_by_director, is_spare_part_override
            FROM engineering.visi_import_job_components
            WHERE job_id=?
            ORDER BY position_code
            """,
            [job_id]
        )
        components = [
            ComponentPreview(
                id=str(r["id"]),
                body_index=r.get("body_index") or 0,
                position_code=r["position_code"],
                position_source=r.get("position_source"),
                visi_body_name=r.get("visi_body_name"),
                descripcion=r.get("descripcion"),
                tipo_componente=r.get("tipo_componente"),
                material=r.get("material"),
                cantidad=r.get("cantidad"),
                proveedor=r.get("proveedor"),
                bbox_x_mm=float(r["bbox_x_mm"]) if r.get("bbox_x_mm") is not None else None,
                bbox_y_mm=float(r["bbox_y_mm"]) if r.get("bbox_y_mm") is not None else None,
                bbox_z_mm=float(r["bbox_z_mm"]) if r.get("bbox_z_mm") is not None else None,
                accepted_by_director=bool(r.get("accepted_by_director", True)),
                is_spare_part_override=r.get("is_spare_part_override"),
            )
            for r in rows
        ]

    return PreviewStatusResponse(
        job_id=job_id,
        status=j["status"],
        wkf_filename=j["wkf_filename"],
        die_number_detected=j.get("die_number_detected"),
        total_bodies_visi=j.get("total_bodies_visi"),
        total_with_posicion=j.get("total_with_posicion"),
        total_skipped_extract=j.get("total_skipped_extract"),
        total_proposed_import=j.get("total_proposed_import"),
        error_message=j.get("error_message"),
        components=components,
    )


@router.post("/confirm-import/{job_id}", response_model=ConfirmImportResponse)
@limiter.limit("5/minute")
@catch_api_errors
def confirm_import(
    request: Request,
    job_id: str,
    req: ConfirmImportRequest,
    current_user: dict = Depends(get_current_user),
):
    """V479 paso 3: aplicar decisiones + INSERT batch + audit."""
    company_id = str(current_user.get("company_id") or "")
    confirmed_by = str(current_user.get("staff_id") or "")

    # Verificar job existe + es del tenant
    jobs = db.execute_query(
        "SELECT status, die_id FROM engineering.visi_import_jobs WHERE id=? AND company_id=?",
        [job_id, company_id]
    )
    if not jobs:
        raise HTTPException(404, "Job no existe")
    if jobs[0]["status"] != "ready_for_review":
        raise HTTPException(409, f"Job status={jobs[0]['status']}, debe ser ready_for_review")

    # Aplicar decisiones del Director
    for d in req.decisions:
        cid = d.get("component_id")
        if not cid:
            continue
        db.execute_non_query(
            """
            UPDATE engineering.visi_import_job_components
               SET accepted_by_director = ?,
                   is_spare_part_override = ?
             WHERE id=? AND job_id=?
            """,
            [
                1 if d.get("accepted", True) else 0,
                d.get("is_spare_part_override"),
                cid, job_id
            ]
        )

    # Ejecutar SP confirm
    result = db.execute_query(
        "EXEC engineering.sp_visi_import_confirm @job_id=?, @confirmed_by=?",
        [job_id, confirmed_by]
    )
    inserted = result[0]["inserted"] if result else 0

    # Skipped count
    skip_rows = db.execute_query(
        "SELECT COUNT(*) AS c FROM engineering.visi_import_job_components WHERE job_id=? AND insert_status='skipped'",
        [job_id]
    )
    skipped = skip_rows[0]["c"] if skip_rows else 0

    return ConfirmImportResponse(
        job_id=job_id, status="confirmed", inserted=inserted, skipped=skipped
    )


@router.post("/cancel-import/{job_id}")
@limiter.limit("10/minute")
@catch_api_errors
def cancel_import(
    request: Request,
    job_id: str,
    current_user: dict = Depends(get_current_user),
):
    """V479 paso 4: anular job antes de confirmar."""
    company_id = str(current_user.get("company_id") or "")
    cancelled_by = str(current_user.get("staff_id") or "")

    rows = db.execute_query(
        "SELECT status FROM engineering.visi_import_jobs WHERE id=? AND company_id=?",
        [job_id, company_id]
    )
    if not rows:
        raise HTTPException(404, "Job no existe")
    if rows[0]["status"] in ("confirmed", "cancelled"):
        raise HTTPException(409, f"Job ya en estado {rows[0]['status']}")

    db.execute_non_query(
        """
        UPDATE engineering.visi_import_jobs
           SET status='cancelled', cancelled_at=SYSUTCDATETIME(),
               cancel_reason='Director canceló antes de confirmar',
               modified_at=SYSUTCDATETIME(), modified_by=?
         WHERE id=?
        """,
        [cancelled_by, job_id]
    )
    # audit_ledger soft-locked V430; trazabilidad en visi_import_jobs.cancelled_at + cancel_reason

    return {"job_id": job_id, "status": "cancelled"}
