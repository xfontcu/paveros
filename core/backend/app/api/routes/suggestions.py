r"""
Suggestions Router - PaverBD
Buzon de Sugerencias Anonimo.
Cualquier usuario autenticado (L1+) puede crear sugerencias.
L3+ puede cambiar estado, L4+ puede responder.
Adjuntos se guardan en <STORAGE_ROOT>\bustia\{suggestion_id}\ (override: BUSTIA_STORAGE_DIR).
Migration 079.
"""
import logging
import os
import uuid as uuid_mod
from uuid import UUID
from fastapi import APIRouter, Depends, HTTPException, Query, File, UploadFile
from pydantic import BaseModel, Field
from typing import Optional, List
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors

# Almacenamiento de adjuntos del buzón.
# Default = <STORAGE_ROOT>\bustia (dentro del repo, portable). Override: BUSTIA_STORAGE_DIR.
from app.config import settings as _settings
_BUSTIA_STORAGE_DIR = os.environ.get(
    "BUSTIA_STORAGE_DIR",
    os.path.join(_settings.STORAGE_ROOT, "bustia"),
)
_MAX_ATTACHMENT_SIZE = 50 * 1024 * 1024  # 50 MB

logger = logging.getLogger(__name__)
router = APIRouter()


# ── Pydantic models ──

class SuggestionCreate(BaseModel):
    title: str = Field(..., min_length=5, max_length=200)
    description: str = Field(..., min_length=10, max_length=4000)
    category: str = Field(..., description="safety|quality|productivity|ergonomics|environment|cost_reduction|communication|training")
    expected_benefit: Optional[str] = Field(None, max_length=2000)
    estimated_saving_eur: Optional[float] = Field(None, ge=0)
    is_anonymous: bool = Field(True, description="True = anonimo (default), False = mostrar nombre")
    entry_type: str = Field("mejora", description="mejora|queja|denuncia|seguridad")
    priority: str = Field("media", description="baja|media|alta|critica")
    involves_department_head: bool = Field(False, description="True = bypass jefe depto, escalar a Gerencia+RRHH")


class SuggestionRespond(BaseModel):
    response_text: str = Field(..., min_length=5, max_length=4000)


class SuggestionStatusUpdate(BaseModel):
    status: str = Field(..., description="submitted|under_review|approved|in_progress|implementing|completed|rejected")


# ── Valid values ──

VALID_CATEGORIES = [
    'safety', 'quality', 'productivity', 'ergonomics',
    'environment', 'cost_reduction', 'communication', 'training',
    'base_de_datos', 'it', 'mantenimiento', 'produccion', 'logistica', 'general',
]

VALID_STATUSES = [
    'submitted', 'under_review', 'approved', 'in_progress',
    'implementing', 'completed', 'rejected',
]

VALID_ENTRY_TYPES = ['mejora', 'queja', 'denuncia', 'seguridad']
VALID_PRIORITIES = ['baja', 'media', 'alta', 'critica']


# ── Endpoints ──

@router.get("")
@catch_api_errors
def suggestions_list(
    category: Optional[str] = Query(None),
    status: Optional[str] = Query(None),
    entry_type: Optional[str] = Query(None),
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """List all public suggestions. Anonymous ones NEVER expose proposer info."""
    rls_sql, rls_params = rls_company_filter(user, "ip.")

    sql = f"""
        SELECT
            ip.id,
            ip.proposal_code,
            ip.title,
            ip.description,
            ip.category,
            ip.status,
            ip.entry_type,
            ip.priority,
            ip.expected_benefit,
            ip.estimated_saving_eur,
            ip.actual_saving_eur,
            ip.is_anonymous,
            ip.is_public,
            ip.involves_department_head,
            ip.action_taken,
            ip.completion_date,
            ip.response_text,
            ip.responded_at,
            ip.created_at,
            CASE
                WHEN ip.is_anonymous = 1 THEN NULL
                ELSE ip.proposer_id
            END as proposer_id,
            CASE
                WHEN ip.is_anonymous = 1 THEN N'Anonimo'
                ELSE ISNULL(s.first_name + ' ' + s.last_name, N'Anonimo')
            END as proposer_name,
            CASE
                WHEN ip.responded_by IS NOT NULL THEN r.first_name + ' ' + r.last_name
                ELSE NULL
            END as responder_name
        FROM rrhh.pgo_improvement_proposals ip
        LEFT JOIN box00_adn.staff s ON s.id = ip.proposer_id
        LEFT JOIN box00_adn.staff r ON r.id = ip.responded_by
        WHERE ip.is_public = 1 AND {rls_sql}
    """
    params = list(rls_params)

    if category:
        sql += " AND ip.category = ?"
        params.append(category)
    if status:
        sql += " AND ip.status = ?"
        params.append(status)
    if entry_type:
        sql += " AND ip.entry_type = ?"
        params.append(entry_type)

    # RLS "Juez y Parte": si el usuario NO es L4+ (Gerencia/RRHH),
    # ocultar entradas donde involves_department_head = 1
    user_level = user.get("security_level", 1)
    if user_level < 4:
        sql += " AND (ip.involves_department_head = 0 OR ip.involves_department_head IS NULL)"

    sql += " ORDER BY ip.created_at DESC"
    return db.execute_query(sql, params)


@router.get("/wall")
@catch_api_errors
def suggestion_wall(
    db: Database = Depends(get_db),
):
    """Muro publico de sugerencias — no requiere autenticacion.
    Solo muestra entradas con is_public = 1 y texto sanitizado."""
    rows = db.execute_query("""
        SELECT
            p.id, p.proposal_code, p.entry_type, p.priority, p.category,
            ISNULL(p.public_title, p.title) AS display_title,
            ISNULL(p.public_description, LEFT(p.description, 200)) AS display_description,
            p.status, p.action_taken, p.response_text,
            p.actual_saving_eur, p.created_at, p.completion_date, p.responded_at,
            CASE WHEN p.is_anonymous = 1 THEN N'Anonimo' ELSE s.first_name + ' ' + s.last_name END AS proposer_display,
            d.name AS affected_department,
            pia.efficacy_level,
            pia.annual_impact_eur,
            CASE
                WHEN p.status = 'completed' AND pia.efficacy_level IN ('total','supera_expectativas') THEN 'success'
                WHEN p.status = 'completed' THEN 'resolved'
                WHEN p.status = 'rejected' THEN 'rejected'
                WHEN p.status IN ('in_progress','implementing') THEN 'in_progress'
                ELSE 'pending'
            END AS wall_status
        FROM rrhh.pgo_improvement_proposals p
        LEFT JOIN box00_adn.staff s ON s.id = p.proposer_id
        LEFT JOIN box00_adn.departments d ON d.id = p.affected_department_id
        LEFT JOIN rrhh.proposal_impact_assessments pia ON pia.proposal_id = p.id AND pia.is_active = 1
        WHERE p.is_public = 1
        ORDER BY p.created_at DESC
    """)
    return {"entries": rows, "count": len(rows)}


@router.get("/{suggestion_id}")
@catch_api_errors
def suggestion_detail(
    suggestion_id: UUID,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Get suggestion detail. Anonymous ones NEVER expose proposer info."""
    rows = db.execute_query("""
        SELECT
            ip.id,
            ip.proposal_code,
            ip.title,
            ip.description,
            ip.category,
            ip.status,
            ip.entry_type,
            ip.priority,
            ip.expected_benefit,
            ip.estimated_saving_eur,
            ip.actual_saving_eur,
            ip.is_anonymous,
            ip.is_public,
            ip.involves_department_head,
            ip.action_taken,
            ip.completion_date,
            ip.public_title,
            ip.public_description,
            ip.response_text,
            ip.responded_at,
            ip.created_at,
            ip.pillar_id,
            CASE
                WHEN ip.is_anonymous = 1 THEN NULL
                ELSE ip.proposer_id
            END as proposer_id,
            CASE
                WHEN ip.is_anonymous = 1 THEN N'Anonimo'
                ELSE ISNULL(s.first_name + ' ' + s.last_name, N'Anonimo')
            END as proposer_name,
            CASE
                WHEN ip.responded_by IS NOT NULL THEN r.first_name + ' ' + r.last_name
                ELSE NULL
            END as responder_name
        FROM rrhh.pgo_improvement_proposals ip
        LEFT JOIN box00_adn.staff s ON s.id = ip.proposer_id
        LEFT JOIN box00_adn.staff r ON r.id = ip.responded_by
        WHERE ip.id = ?
    """, [str(suggestion_id)])

    if not rows:
        raise HTTPException(404, "Sugerencia no encontrada")
    return rows[0]


@router.post("", status_code=201)
@catch_api_errors
def suggestion_create(
    data: SuggestionCreate,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Create a suggestion. If is_anonymous=True (default), proposer_id=NULL."""
    if data.category not in VALID_CATEGORIES:
        raise HTTPException(400, f"Categoria invalida. Validas: {VALID_CATEGORIES}")
    if data.entry_type not in VALID_ENTRY_TYPES:
        raise HTTPException(400, f"Tipo entrada invalido. Validos: {VALID_ENTRY_TYPES}")
    if data.priority not in VALID_PRIORITIES:
        raise HTTPException(400, f"Prioridad invalida. Validas: {VALID_PRIORITIES}")

    proposer_id = None
    if not data.is_anonymous:
        proposer_id = user.get("staff_id")
        if not proposer_id:
            raise HTTPException(400, "Tu usuario no tiene staff_id asociado")

    # Use first pillar as default (suggestions don't require pillar selection)
    pillar_id = db.execute_scalar("SELECT TOP 1 id FROM master.pgo_pillars")
    if not pillar_id:
        raise HTTPException(500, "No hay pilares PGO configurados")

    result = db.execute_query("""
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER, proposal_code NVARCHAR(50));
        INSERT INTO rrhh.pgo_improvement_proposals (
            id, company_id, proposer_id, pillar_id,
            category, title, description, expected_benefit,
            estimated_saving_eur, status,
            is_anonymous, is_public,
            entry_type, priority, involves_department_head
        )
        OUTPUT inserted.id, inserted.proposal_code INTO @tmp
        VALUES (
            NEWID(), ?, ?, ?,
            ?, ?, ?, ?,
            ?, 'submitted',
            ?, 1,
            ?, ?, ?
        )
                SELECT id, proposal_code FROM @tmp;
    """, [
        user.get("company_id", 1),
        str(proposer_id) if proposer_id else None,
        str(pillar_id),
        data.category,
        data.title,
        data.description,
        data.expected_benefit,
        data.estimated_saving_eur,
        1 if data.is_anonymous else 0,
        data.entry_type,
        data.priority,
        1 if data.involves_department_head else 0,
    ])

    logger.info(
        "Suggestion created: '%s' cat=%s anonymous=%s by user=%s",
        data.title, data.category, data.is_anonymous, user.get("email")
    )
    return {
        "created": True,
        "id": str(result[0]["id"]),
        "code": result[0]["proposal_code"],
    }


@router.post("/{suggestion_id}/respond", status_code=200)
@catch_api_errors
def suggestion_respond(
    suggestion_id: UUID,
    data: SuggestionRespond,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Management response to a suggestion. Requires L4+."""
    if user.get("security_level", 0) < 4:
        raise HTTPException(403, "Responder sugerencias requiere nivel 4+")

    responder_id = user.get("staff_id")
    if not responder_id:
        raise HTTPException(400, "Tu usuario no tiene staff_id asociado")

    affected = db.execute_non_query("""
        UPDATE rrhh.pgo_improvement_proposals
        SET response_text = ?,
            responded_by = ?,
            responded_at = SYSDATETIME()
        WHERE id = ?
    """, [data.response_text, str(responder_id), str(suggestion_id)])

    if not affected:
        raise HTTPException(404, "Sugerencia no encontrada")

    logger.info("Suggestion %s responded by %s", suggestion_id, user.get("email"))
    return {"responded": True, "id": str(suggestion_id)}


@router.put("/{suggestion_id}/status", status_code=200)
@catch_api_errors
def suggestion_update_status(
    suggestion_id: UUID,
    data: SuggestionStatusUpdate,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Change suggestion status. Requires L3+."""
    if user.get("security_level", 0) < 3:
        raise HTTPException(403, "Cambiar estado de sugerencias requiere nivel 3+")

    if data.status not in VALID_STATUSES:
        raise HTTPException(400, f"Estado invalido. Validos: {VALID_STATUSES}")

    affected = db.execute_non_query("""
        UPDATE rrhh.pgo_improvement_proposals
        SET status = ?
        WHERE id = ?
    """, [data.status, str(suggestion_id)])

    if not affected:
        raise HTTPException(404, "Sugerencia no encontrada")

    logger.info("Suggestion %s -> status=%s by %s", suggestion_id, data.status, user.get("email"))
    return {"updated": True, "id": str(suggestion_id), "status": data.status}


# ── Adjuntos del buzón (Bustia) ──────────────────────────────────────

@router.post("/{suggestion_id}/upload-attachment", status_code=201)
@catch_api_errors
async def upload_suggestion_attachment(
    suggestion_id: UUID,
    file: UploadFile = File(..., description="Archivo adjunto (imagen, PDF, documento)"),
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Subir adjunto a una sugerencia. Se guarda en <STORAGE_ROOT>\\bustia\\{id}\\."""
    # Verificar que la sugerencia existe
    rows = db.execute_query(
        "SELECT id FROM rrhh.pgo_improvement_proposals WHERE id = ?",
        [str(suggestion_id)]
    )
    if not rows:
        raise HTTPException(404, "Sugerencia no encontrada")

    if not file.filename:
        raise HTTPException(400, "Nombre de archivo requerido")

    content = await file.read()
    if len(content) > _MAX_ATTACHMENT_SIZE:
        raise HTTPException(413, f"Archivo demasiado grande. Maximo: {_MAX_ATTACHMENT_SIZE // (1024*1024)} MB")

    # Crear directorio
    suggestion_dir = os.path.join(_BUSTIA_STORAGE_DIR, str(suggestion_id))
    os.makedirs(suggestion_dir, exist_ok=True)

    # Guardar con nombre único
    ext = os.path.splitext(file.filename)[1].lower() or ".bin"
    safe_name = f"adjunto_{uuid_mod.uuid4().hex[:8]}{ext}"
    file_path = os.path.join(suggestion_dir, safe_name)

    with open(file_path, "wb") as f:
        f.write(content)

    logger.info("Bustia attachment: %s -> %s (%d bytes)", suggestion_id, safe_name, len(content))
    return {
        "filename": safe_name,
        "original_name": file.filename,
        "size_bytes": len(content),
        "path": file_path,
    }


@router.get("/{suggestion_id}/attachments")
@catch_api_errors
def list_suggestion_attachments(
    suggestion_id: UUID,
    user: dict = Depends(get_current_user),
):
    """Listar adjuntos de una sugerencia."""
    suggestion_dir = os.path.join(_BUSTIA_STORAGE_DIR, str(suggestion_id))
    if not os.path.exists(suggestion_dir):
        return {"attachments": []}

    files = []
    for fname in os.listdir(suggestion_dir):
        fpath = os.path.join(suggestion_dir, fname)
        files.append({
            "filename": fname,
            "size_bytes": os.path.getsize(fpath),
            "path": fpath,
        })
    return {"attachments": files}
