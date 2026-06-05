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

from app.api.dependencies import get_current_user, require_permission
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

        # V507: capturar foto isométrica por body en F:/PaverOS/GrupoPaver/storage/visi/images/{job_id}/
        # El extractor escribe PNG; el path va al INSERT job_components.image_path.
        image_out_dir = Path(r"F:/PaverOS/GrupoPaver/storage/visi/images") / job_id
        image_out_dir.mkdir(parents=True, exist_ok=True)

        # V509 2026-05-27: dump Administrador de Ensamble XML 1 vez por archivo.
        # Director clarificó que `Posición` no está en Atributos sino en árbol
        # BOM. La estrategia C (XML dump) es la más fiable y solo cuesta 1 call.
        tree_xml_path = Path(r"F:/PaverOS/GrupoPaver/storage/visi/extracts") / f"{job_id}_tree.xml"
        posiciones_tree = extractor.dump_assembly_tree_posiciones(asm, out_path=tree_xml_path)
        logger.info("V479 job %s Administrador de Ensamble: %d posiciones extraídas del XML tree", job_id, len(posiciones_tree))

        # V480: búsqueda AMPLIA — extraer TODOS los bodies sin filtrar por
        # metadata visible. El adapter strict descartará los que no tengan
        # campo `Posición` rellenado.
        components_raw = []
        for i in range(1, total_bodies + 1):
            try:
                b = bodies.Item(i)
                if b is None:
                    continue
                comp = extractor.extract_component(b, asm, i, visi=visi, image_out_dir=image_out_dir)
                # V509: si no se obtuvo posición vía Atributos/GetValueBy/GetEntityPosition,
                # usar el XML tree del Administrador de Ensamble como fallback fiable.
                if not comp.get("posicion") and comp.get("body_id"):
                    pos_from_tree = posiciones_tree.get(int(comp["body_id"]))
                    if pos_from_tree:
                        comp["posicion"] = pos_from_tree
                        comp["_posicion_source"] = "AssemblyTreeXML"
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

        # V515c 2026-05-27 — INSERT job_components con TODOS los fields VISI (Sonnet audit)
        for comp in adapted_payload["components"]:
            # Convertir geometría VISI (cm³/cm²) → mm³/mm² para coherencia con bbox_*_mm
            vol_cm3 = comp.get("volumen_cm3")
            volume_mm3 = float(vol_cm3) * 1000.0 if vol_cm3 not in (None, "") else None
            area_cm2 = comp.get("area_total_cm2")
            surface_area_mm2 = float(area_cm2) * 100.0 if area_cm2 not in (None, "") else None
            mass_kg = comp.get("mass")  # body.Mass() VISI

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
                     volume_mm3, surface_area_mm2, mass_kg,
                     n_plano, part_number, cliente,
                     accepted_by_director, is_spare_part_override,
                     full_payload_json, company_id)
                VALUES (NEWID(), ?, ?, ?, ?,
                        ?, ?, ?, NULL, ?,
                        ?, ?, ?, ?,
                        ?, ?, ?,
                        ?, ?, ?,
                        ?,
                        ?, ?, ?,
                        ?, ?, ?,
                        1, NULL,
                        ?, ?)
                """,
                [
                    job_id,
                    int(comp.get("_index", 0)) if isinstance(comp.get("_index"), int) else 0,
                    comp.get("position_code"),
                    comp.get("_posicion_source"),  # V515c fix: ya no NULL hardcoded — extractor V509 lo provee
                    comp.get("revision_code") or "//",  # MDCT 4.3.35: // = original
                    comp.get("visi_body_name"), None,  # descripcion lo trae visi_body_name
                    comp.get("tipo_componente"),
                    comp.get("material"), comp.get("tratamiento_termico"),
                    comp.get("dureza_hrc"), comp.get("recubrimiento"),
                    comp.get("bbox_x_mm"), comp.get("bbox_y_mm"), comp.get("bbox_z_mm"),
                    comp.get("cantidad"), comp.get("proveedor"), comp.get("medidas_brutas"),
                    comp.get("image_path"),  # V500: PNG path desde extractor --capture-images
                    # V515c 2026-05-27: geometría completa + plantilla Recanvis fields
                    volume_mm3, surface_area_mm2, mass_kg,
                    comp.get("n_plano"), comp.get("part_number"), comp.get("cliente"),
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

_UPLOAD_DIR = Path(r"F:\PaverOS\GrupoPaver\storage\visi\uploads")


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


# ─── V510 (2026-05-27): BD selecciona archivo + import automática ────────────

class AvailableFile(BaseModel):
    filename: str
    full_path: str
    size_mb: float
    modified_at: datetime
    last_import_job_id: Optional[str] = None
    last_import_status: Optional[str] = None
    last_import_at: Optional[datetime] = None
    last_components_inserted: Optional[int] = None
    die_components_active: Optional[int] = None
    has_dies_record: bool = False


class TriggerFromBdRequest(BaseModel):
    wkf_path: Optional[str] = Field(None, description="Ruta absoluta al archivo .wkf (preferred — folders dinámicos)")
    wkf_filename: Optional[str] = Field(None, description="DEPRECATED: nombre relativo a VISI_WATCH_PATH. Use wkf_path absoluto.")
    die_number_override: Optional[str] = None
    strict_posicion: bool = Field(True, description="True: requiere Posición Recanvis explícita (V509 Administrador Ensamble).")


class BrowseFolderEntry(BaseModel):
    name: str
    full_path: str
    is_dir: bool
    is_wkf: bool
    size_mb: Optional[float] = None
    modified_at: Optional[datetime] = None


class BrowseFolderResponse(BaseModel):
    cwd: str
    parent: Optional[str]
    drives: list[str]
    entries: list[BrowseFolderEntry]


@router.get("/available-files", response_model=list[AvailableFile])
@limiter.limit("30/minute")
@catch_api_errors
def list_available_files(request: Request, current_user: dict = Depends(get_current_user)):
    """V510: lista archivos .wkf en VISI_WATCH_PATH cross-referenciados con jobs+components.

    Permite a la BD/UI mostrar al Director todos los troqueles disponibles para
    importación con su histórico (último import, status, # componentes activos).
    """
    from app.config import settings  # lazy import
    watch_dir = Path(settings.VISI_WATCH_PATH)
    if not watch_dir.is_absolute():
        watch_dir = (Path(r"F:/PaverOS/backend") / watch_dir).resolve()
    if not watch_dir.is_dir():
        raise HTTPException(404, f"VISI_WATCH_PATH no existe: {watch_dir}")

    company_id = str(current_user.get("company_id") or "")
    if not company_id:
        raise HTTPException(401, "JWT sin company_id")

    # 1. Listar .wkf en folder
    wkf_files: list[Path] = sorted(
        p for p in watch_dir.iterdir()
        if p.is_file() and p.suffix.lower() == ".wkf"
    )

    # 2. Cross-ref con visi_import_jobs (último confirmed por filename)
    jobs_by_filename: dict[str, dict[str, Any]] = {}
    if wkf_files:
        filenames = [p.name for p in wkf_files]
        placeholders = ",".join("?" for _ in filenames)
        rows = db.execute_query(
            f"""
            WITH latest_job AS (
                SELECT j.*, ROW_NUMBER() OVER (
                    PARTITION BY j.wkf_filename ORDER BY j.created_at DESC
                ) AS rn
                FROM engineering.visi_import_jobs j
                WHERE j.wkf_filename IN ({placeholders}) AND j.company_id = ?
            )
            SELECT id, wkf_filename, die_number_detected, status, total_inserted, created_at
            FROM latest_job WHERE rn = 1
            """,
            filenames + [company_id]
        )
        for r in rows:
            jobs_by_filename[r["wkf_filename"]] = dict(r)

    # 3. Cross-ref con die_components activos por die_number
    die_components_count: dict[str, int] = {}
    die_known: set[str] = set()
    if jobs_by_filename:
        die_numbers = list({j["die_number_detected"] for j in jobs_by_filename.values() if j.get("die_number_detected")})
        if die_numbers:
            ph = ",".join("?" for _ in die_numbers)
            comp_rows = db.execute_query(
                f"""
                SELECT die_number_cache AS die_, COUNT(*) AS cnt
                FROM engineering.die_components
                WHERE die_number_cache IN ({ph}) AND is_active = 1 AND company_id = ?
                GROUP BY die_number_cache
                """,
                die_numbers + [company_id]
            )
            for r in comp_rows:
                die_components_count[r["die_"]] = r["cnt"]
            dies_rows = db.execute_query(
                f"SELECT die_number FROM engineering.dies WHERE die_number IN ({ph}) AND company_id = ?",
                die_numbers + [company_id]
            )
            die_known = {r["die_number"] for r in dies_rows}

    # 4. Construir respuesta
    result: list[AvailableFile] = []
    for p in wkf_files:
        stat = p.stat()
        job = jobs_by_filename.get(p.name)
        die_num = job.get("die_number_detected") if job else None
        result.append(AvailableFile(
            filename=p.name,
            full_path=str(p),
            size_mb=round(stat.st_size / (1024 * 1024), 2),
            modified_at=datetime.fromtimestamp(stat.st_mtime),
            last_import_job_id=str(job["id"]) if job else None,
            last_import_status=job["status"] if job else None,
            last_import_at=job["created_at"] if job else None,
            last_components_inserted=job.get("total_inserted") if job else None,
            die_components_active=die_components_count.get(die_num) if die_num else None,
            has_dies_record=(die_num in die_known) if die_num else False,
        ))
    return result


@router.post("/trigger-from-bd")
@limiter.limit("20/minute")
@catch_api_errors
def trigger_from_bd(
    request: Request,
    req: TriggerFromBdRequest,
    current_user: dict = Depends(require_permission("engineering.visi_import")),
):
    """V510: Director (o cualquier UI) selecciona un wkf (path absoluto preferido,
    o filename relativo a VISI_WATCH_PATH legacy) y se crea un trigger JSON que el
    worker `visi_trigger_worker` procesa. Sin HTTP a /preview-import: el worker
    llama la pipeline interna directamente.

    Validación path absoluto: debe existir + ser .wkf real + dentro de drives
    permitidos (C:/D:/E:/F:/) — evita acceso a network shares no autorizados.
    """
    from app.config import settings

    # Resolver wkf_path: preferred path absoluto, fallback filename legacy
    if req.wkf_path:
        wkf_path = Path(req.wkf_path).resolve()
    elif req.wkf_filename:
        filename = req.wkf_filename.strip()
        if not filename or "/" in filename or "\\" in filename or ".." in filename:
            raise HTTPException(400, "wkf_filename inválido (sin path separators ni '..')")
        watch_dir = Path(settings.VISI_WATCH_PATH)
        if not watch_dir.is_absolute():
            watch_dir = (Path(r"F:/PaverOS/backend") / watch_dir).resolve()
        wkf_path = watch_dir / filename
    else:
        raise HTTPException(400, "Se requiere wkf_path o wkf_filename")

    # Validaciones absolutas
    if not wkf_path.is_file():
        raise HTTPException(404, f"Archivo no existe: {wkf_path}")
    if wkf_path.suffix.lower() != ".wkf":
        raise HTTPException(400, "Solo archivos .wkf admitidos")
    # Drives permitidos (Windows) — defense in depth
    drive = wkf_path.drive.upper() if wkf_path.drive else ""
    if drive not in ("C:", "D:", "E:", "F:", "G:", ""):
        raise HTTPException(403, f"Drive no autorizado: {drive}")

    company_id = str(current_user.get("company_id") or "")
    started_by = str(current_user.get("staff_id") or "")
    if not company_id or not started_by:
        raise HTTPException(401, "JWT sin staff_id/company_id")

    # Escribir trigger JSON
    trigger_dir = Path(r"F:/PaverOS/GrupoPaver/storage/visi/trigger")
    trigger_dir.mkdir(parents=True, exist_ok=True)
    stamp = datetime.utcnow().strftime("%Y%m%dT%H%M%S%f")
    trigger_path = trigger_dir / f"bd_trigger_{stamp}_{filename}.json"
    payload = {
        "wkf_path": str(wkf_path),
        "die_number_override": req.die_number_override,
        "strict_posicion": req.strict_posicion,
        "started_by": started_by,
        "company_id": company_id,
        "source": "bd-frontend-trigger",
        "triggered_at": stamp,
    }
    trigger_path.write_text(json.dumps(payload, ensure_ascii=False, indent=2), encoding="utf-8")

    logger.info("V510 trigger creado desde BD: %s -> %s", started_by, trigger_path)

    return {
        "trigger_filename": trigger_path.name,
        "trigger_path": str(trigger_path),
        "wkf_path": str(wkf_path),
        "status": "queued",
        "message": "Trigger creado, worker procesará en 1-2s. Polling /api/v1/visi/jobs/active para detectar job_id."
    }


@router.get("/browse-folder", response_model=BrowseFolderResponse)
@limiter.limit("60/minute")
@catch_api_errors
def browse_folder(request: Request, path: Optional[str] = None, current_user: dict = Depends(get_current_user)):
    """V510: navegación filesystem server-side para selección de .wkf desde
    cualquier folder. Director puede explorar C:/, D:/, F:/ y subcarpetas para
    encontrar troqueles ad-hoc (no requiere folder fijo VISI_WATCH_PATH).

    Seguridad:
    - Solo drives C/D/E/F/G permitidos
    - Path debe ser absoluto válido
    - .wkf marcados explícitamente (frontend filtra)
    - Símbolos / archivos system no listados (PermissionError silenciados)
    """
    import platform

    # Drives disponibles (Windows)
    drives: list[str] = []
    if platform.system() == "Windows":
        import string
        for letter in string.ascii_uppercase:
            d = f"{letter}:/"
            if Path(d).exists():
                drives.append(d)

    if not path:
        # Sin path: devolver lista de drives + folders típicos
        if drives:
            cwd = drives[0]  # default primer drive
        else:
            cwd = "/"
        return BrowseFolderResponse(cwd=cwd, parent=None, drives=drives, entries=[])

    cwd_path = Path(path).resolve()

    # Validación drive
    drive = cwd_path.drive.upper() if cwd_path.drive else ""
    if drive and drive[:2] not in ("C:", "D:", "E:", "F:", "G:"):
        raise HTTPException(403, f"Drive no autorizado: {drive}")

    if not cwd_path.is_dir():
        raise HTTPException(404, f"Folder no existe: {cwd_path}")

    entries: list[BrowseFolderEntry] = []
    try:
        for item in sorted(cwd_path.iterdir(), key=lambda p: (not p.is_dir(), p.name.lower())):
            try:
                stat = item.stat()
                is_wkf = item.is_file() and item.suffix.lower() == ".wkf"
                # Filtrar: solo dirs + .wkf (no spam de otros archivos)
                if not item.is_dir() and not is_wkf:
                    continue
                # Saltar hidden
                if item.name.startswith(".") or item.name.startswith("$"):
                    continue
                entries.append(BrowseFolderEntry(
                    name=item.name,
                    full_path=str(item),
                    is_dir=item.is_dir(),
                    is_wkf=is_wkf,
                    size_mb=round(stat.st_size / (1024 * 1024), 2) if is_wkf else None,
                    modified_at=datetime.fromtimestamp(stat.st_mtime) if is_wkf else None,
                ))
            except (PermissionError, OSError):
                continue
    except PermissionError:
        raise HTTPException(403, f"Sin permiso para listar: {cwd_path}")

    parent = str(cwd_path.parent) if cwd_path.parent != cwd_path else None

    return BrowseFolderResponse(
        cwd=str(cwd_path),
        parent=parent,
        drives=drives,
        entries=entries,
    )


@router.get("/jobs/active")
@limiter.limit("60/minute")
@catch_api_errors
def list_active_jobs(request: Request, current_user: dict = Depends(get_current_user)):
    """V510: lista jobs activos del usuario (extracting / ready_for_review)
    útil tras trigger-from-bd para poll detectar el job_id recién creado."""
    company_id = str(current_user.get("company_id") or "")
    if not company_id:
        raise HTTPException(401, "JWT sin company_id")

    rows = db.execute_query(
        """
        SELECT TOP 20 id, wkf_filename, die_number_detected, status,
               total_bodies_visi, total_proposed_import, total_inserted,
               created_at, extracted_at
        FROM engineering.visi_import_jobs
        WHERE company_id = ? AND status IN ('extracting','ready_for_review','confirming')
        ORDER BY created_at DESC
        """,
        [company_id]
    )
    return [dict(r) for r in rows]
