"""
RRHH Wellbeing Router - PaverBD
EPIs, Fatiga Cognitiva, PGO, Badges, Biometrics, Medical, ISO 45001 Safety.
Separado de rrhh.py para mantener modularidad.
"""
import logging
from uuid import UUID
from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel, Field
from typing import Optional, List
from app.api.error_handler_fixed import catch_api_errors
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level, rls_company_filter
from app.schemas.rrhh import (
    FatigueRecordCreate, BadgeCreate, BadgeAward, RecognitionCreate,
    KnowledgeShareCreate, KaizenCreate, KaizenStatusUpdate,
    CustomerSatisfactionCreate, WorkplaceIncidentCreate, SafetyIncidentUpdate,
    RiskAssessmentCreate, BiometricCreate, MedicalProfileCreate, WellbeingSurveyCreate
)

logger = logging.getLogger(__name__)
router = APIRouter()


@catch_api_errors
def _require_rrhh(current_user: dict = Depends(get_current_user)):
    """Solo nivel 4+ puede acceder a RRHH."""
    if current_user.get("security_level", 0) < 4:
        raise HTTPException(403, "Acceso restringido a nivel 4+")
    return current_user


@catch_api_errors
def _require_l2(current_user: dict = Depends(get_current_user)):
    """Nivel 2+ para datos operativos (jefe turno ve fatiga de su equipo)."""
    if current_user.get("security_level", 0) < 2:
        raise HTTPException(403, "Acceso restringido a nivel 2+")
    return current_user


@catch_api_errors
def _require_l5(current_user: dict = Depends(get_current_user)):
    """Solo nivel 5 puede acceder a datos sensibles (biometrics, medical)."""
    if current_user.get("security_level", 0) < 5:
        raise HTTPException(403, "Acceso restringido a nivel 5 (datos sensibles)")
    return current_user


# ======================================================================
# EPIs / VESTUARIO
# ======================================================================

@router.get("/epis/{staff_id}")
@catch_api_errors
def get_staff_epis(staff_id: str, db: Database = Depends(get_db), user: dict = Depends(_require_rrhh)):
    """EPIs asignados a un empleado."""
    rls_sql, rls_params = rls_company_filter(user, "s.")
    return db.execute_query(f"""
        SELECT ea.id, ea.assigned_date, ea.expiry_date, ea.size, ea.status, ea.notes,
               et.code as epi_code, et.name as epi_name, et.norm_iso,
               CASE WHEN ea.expiry_date <= CAST(SYSDATETIME() AS DATE) THEN 'expired'
                    WHEN ea.expiry_date <= DATEADD(DAY, 30, CAST(SYSDATETIME() AS DATE)) THEN 'warning'
                    ELSE 'ok' END as alert_status
        FROM rrhh.epi_assignments ea
        JOIN rrhh.epi_types et ON et.id = ea.epi_type_id
        JOIN box00_adn.staff s ON s.id = ea.staff_id
        WHERE ea.staff_id = ? AND ea.is_active = 1 AND {rls_sql}
        ORDER BY ea.expiry_date
    """, [staff_id] + rls_params)


@router.get("/epi-types")
@catch_api_errors
def list_epi_types(db: Database = Depends(get_db), user: dict = Depends(_require_rrhh)):
    return db.execute_query("SELECT id, code, name, norm_iso, validity_days FROM rrhh.epi_types WHERE is_active=1")


@router.get("/epi-alerts")
@catch_api_errors
def epi_alerts(db: Database = Depends(get_db), user: dict = Depends(_require_rrhh)):
    """EPIs caducados o por caducar en 30 dias."""
    rls_sql, rls_params = rls_company_filter(user, "s.")
    return db.execute_query(f"""
        SELECT ea.id, ea.assigned_date, ea.expiry_date, ea.size, ea.status,
               et.name as epi_name, et.norm_iso,
               CONCAT(s.first_name, ' ', s.last_name) as staff_name,
               c.name as company_name,
               DATEDIFF(DAY, CAST(SYSDATETIME() AS DATE), ea.expiry_date) as days_remaining,
               CASE WHEN ea.expiry_date <= CAST(SYSDATETIME() AS DATE) THEN 'expired'
                    ELSE 'warning' END as alert_type
        FROM rrhh.epi_assignments ea
        JOIN rrhh.epi_types et ON et.id = ea.epi_type_id
        JOIN box00_adn.staff s ON s.id = ea.staff_id
        JOIN box00_adn.companies c ON c.id = s.company_id
        WHERE ea.status = 'active' AND ea.is_active = 1
          AND ea.expiry_date <= DATEADD(DAY, 30, CAST(SYSDATETIME() AS DATE))
          AND {rls_sql}
        ORDER BY ea.expiry_date
    """, rls_params)


# ======================================================================
# FATIGA COGNITIVA
# ======================================================================

@router.get("/fatigue/{staff_id}")
@catch_api_errors
def get_staff_fatigue(staff_id: str, days: int = Query(30, ge=1, le=365),
                      db: Database = Depends(get_db), user: dict = Depends(_require_rrhh)):
    """Historial de fatiga cognitiva de un empleado."""
    rls_sql, rls_params = rls_company_filter(user, "s.")
    return db.execute_query(f"""
        SELECT fr.id, fr.record_date, fr.shift, fr.cognitive_load, fr.physical_load,
               fr.hours_worked, fr.consecutive_days, fr.risk_level, fr.recommendation
        FROM rrhh.fatigue_records fr
        JOIN box00_adn.staff s ON s.id = fr.staff_id
        WHERE fr.staff_id = ? AND fr.record_date >= DATEADD(DAY, -?, CAST(SYSDATETIME() AS DATE))
          AND {rls_sql}
        ORDER BY fr.record_date DESC
    """, [staff_id, days] + rls_params)


@router.get("/fatigue-alerts")
@catch_api_errors
def fatigue_alerts(db: Database = Depends(get_db), user: dict = Depends(_require_rrhh)):
    """Operarios con riesgo de fatiga en los ultimos 7 dias."""
    rls_sql, rls_params = rls_company_filter(user, "s.")
    return db.execute_query(f"""
        SELECT fr.staff_id, fr.record_date, fr.cognitive_load, fr.physical_load,
               fr.risk_level, fr.recommendation, fr.consecutive_days,
               CONCAT(s.first_name, ' ', s.last_name) as staff_name,
               c.name as company_name
        FROM rrhh.fatigue_records fr
        JOIN box00_adn.staff s ON s.id = fr.staff_id
        JOIN box00_adn.companies c ON c.id = s.company_id
        WHERE fr.risk_level IN ('elevated', 'high_risk')
          AND fr.record_date >= DATEADD(DAY, -7, CAST(SYSDATETIME() AS DATE))
          AND {rls_sql}
        ORDER BY fr.risk_level DESC, fr.record_date DESC
    """, rls_params)


# -- IFC Automatico desde phase_time_logs (Mig 28) --

@router.get("/staff/{staff_id}/fatigue-realtime")
@catch_api_errors
def get_staff_fatigue_realtime(
    staff_id: str,
    db: Database = Depends(get_db),
    user: dict = Depends(_require_l2),
):
    """IFC automatico calculado desde phase_time_logs (Mig 28)."""
    rls_sql, rls_params = rls_company_filter(user)
    rows = db.execute_query(f"""
        SELECT staff_id, employee_code, staff_name, company_id,
               hours_7d, days_worked_7d, consecutive_days,
               pause_count_7d, underrun_count_7d, last_activity,
               auto_ifc_score, auto_risk_level
        FROM rrhh.v_operator_fatigue_realtime
        WHERE staff_id = ? AND {rls_sql}
    """, [staff_id] + rls_params)
    if not rows:
        return {
            "staff_id": staff_id, "hours_7d": 0, "days_worked_7d": 0,
            "consecutive_days": 0, "pause_count_7d": 0, "underrun_count_7d": 0,
            "auto_ifc_score": 0, "auto_risk_level": "normal", "last_activity": None,
        }
    return rows[0]


@router.get("/fatigue-realtime")
@catch_api_errors
def list_fatigue_realtime(
    risk_level: Optional[str] = Query(None, description="Filtrar: normal|elevated|high|critical"),
    db: Database = Depends(get_db),
    user: dict = Depends(_require_l2),
):
    """IFC automatico de todos los operarios activos (Mig 28)."""
    rls_sql, rls_params = rls_company_filter(user, "", allow_cross_company_level=4)
    sql = f"""
        SELECT staff_id, employee_code, staff_name, company_id,
               hours_7d, days_worked_7d, consecutive_days,
               pause_count_7d, underrun_count_7d, last_activity,
               auto_ifc_score, auto_risk_level
        FROM rrhh.v_operator_fatigue_realtime
        WHERE {rls_sql}
    """
    params: list = list(rls_params)

    if risk_level:
        sql += " AND auto_risk_level = ?"
        params.append(risk_level)

    sql += " ORDER BY auto_ifc_score DESC"
    return db.execute_query(sql, params)


# -- Registro manual de fatiga (Mig 28) --

@router.post("/fatigue", status_code=201)
@catch_api_errors
def create_fatigue_record(
    data: FatigueRecordCreate,
    db: Database = Depends(get_db),
    user: dict = Depends(require_security_level(3)),
):
    """Registro manual de fatiga por supervisor (L3+). Mig 28."""
    if data.shift not in ('morning', 'afternoon', 'night'):
        raise HTTPException(400, "shift debe ser: morning, afternoon, night")

    staff = db.execute_query(
        "SELECT id, company_id FROM box00_adn.staff WHERE id = ? AND is_active = 1",
        [data.staff_id]
    )
    if not staff:
        raise HTTPException(404, "Empleado no encontrado")

    if user.get("security_level", 0) < 5 and staff[0]["company_id"] != user["company_id"]:
        raise HTTPException(403, "No puede registrar fatiga de otra empresa")

    result = db.execute_query("""
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO rrhh.fatigue_records
            (staff_id, record_date, shift, cognitive_load, physical_load,
             hours_worked, consecutive_days, ambient_noise_db, ambient_temp_c,
             hydration_level, commute_distance_km, recommendation,
             registered_by, company_id, created_by)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """, [
        data.staff_id, data.record_date, data.shift,
        data.cognitive_load, data.physical_load,
        data.hours_worked, data.consecutive_days,
        data.ambient_noise_db, data.ambient_temp_c,
        data.hydration_level, data.commute_distance_km,
        data.recommendation,
        user["staff_id"], staff[0]["company_id"], user["staff_id"]
    ])

    logger.info("Fatigue record created for staff=%s by=%s", data.staff_id, user["staff_id"])
    return {"id": result[0]["id"], "message": "Registro de fatiga creado"}


# ======================================================================
# PGO - INDICE GENEROSIDAD (basico)
# ======================================================================

@router.get("/pgo/staff/{staff_id}")
@catch_api_errors
def get_staff_pgo(staff_id: str, db: Database = Depends(get_db), user: dict = Depends(_require_rrhh)):
    """Evaluaciones PGO de un empleado."""
    rls_sql, rls_params = rls_company_filter(user, "s.")
    return db.execute_query(f"""
        SELECT pe.id, pe.period, pe.score, pe.category, pe.comments, pe.created_at,
               CONCAT(ev.first_name, ' ', ev.last_name) as evaluator_name
        FROM rrhh.pgo_evaluations pe
        JOIN box00_adn.staff s ON s.id = pe.staff_id
        JOIN box00_adn.staff ev ON ev.id = pe.evaluator_id
        WHERE pe.staff_id = ? AND {rls_sql}
        ORDER BY pe.period DESC, pe.category
    """, [staff_id] + rls_params)


@router.get("/pgo-ranking")
@catch_api_errors
def pgo_ranking_basic(db: Database = Depends(get_db), user: dict = Depends(_require_rrhh)):
    """Ranking PGO de todos los empleados (basico, legacy)."""
    rls_sql, rls_params = rls_company_filter(user, "s.")
    return db.execute_query(f"""
        SELECT s.id as staff_id,
               CONCAT(s.first_name, ' ', s.last_name) as staff_name,
               c.name as company_name,
               ISNULL(AVG(pe.score), 0) as avg_score,
               COUNT(pe.id) as eval_count
        FROM box00_adn.staff s
        JOIN box00_adn.companies c ON c.id = s.company_id
        LEFT JOIN rrhh.pgo_evaluations pe ON pe.staff_id = s.id
        WHERE s.is_active = 1 AND {rls_sql}
        GROUP BY s.id, s.first_name, s.last_name, c.name
        ORDER BY avg_score DESC
    """, rls_params)


# ======================================================================
# BADGES - Sistema de Reputacion PGO
# ======================================================================

_VALID_BADGE_CATEGORIES = {"generosity", "quality", "knowledge", "reliability", "safety", "innovation", "mentoring"}
_VALID_AWARD_TRIGGERS = {"automatic", "manual", "peer_vote"}


@router.get("/badges/catalog")
@catch_api_errors
def list_badge_catalog(db: Database = Depends(get_db), user: dict = Depends(_require_rrhh)):
    """Catalogo de badges de reputacion."""
    return db.execute_query("""
        SELECT id, badge_code, badge_name, description, badge_category,
               award_trigger, icon_code, points_value
        FROM rrhh.reputation_badges WHERE is_active = 1
        ORDER BY badge_category, badge_code
    """)


@router.post("/badges/catalog", status_code=201)
@catch_api_errors
def create_badge(data: BadgeCreate, db: Database = Depends(get_db), user: dict = Depends(_require_l5)):
    """Crear badge de reputacion (solo L5)."""
    if data.badge_category not in _VALID_BADGE_CATEGORIES:
        raise HTTPException(400, f"Categoria invalida. Validas: {', '.join(sorted(_VALID_BADGE_CATEGORIES))}")
    if data.award_trigger not in _VALID_AWARD_TRIGGERS:
        raise HTTPException(400, f"Trigger invalido. Validos: {', '.join(sorted(_VALID_AWARD_TRIGGERS))}")

    result = db.execute_query("""
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER, badge_code NVARCHAR(50));
        INSERT INTO rrhh.reputation_badges
            (badge_code, badge_name, description, badge_category, award_trigger, icon_code, points_value, created_by)
        OUTPUT INSERTED.id, INSERTED.badge_code INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id, badge_code FROM @tmp;
    """, [data.badge_code, data.badge_name, data.description, data.badge_category,
          data.award_trigger, data.icon_code, data.points_value, user["staff_id"]])

    logger.info("Badge %s creado por %s", data.badge_code, user["email"])
    return {"id": result[0]["id"], "badge_code": result[0]["badge_code"]}


@router.get("/badges/staff/{staff_id}")
@catch_api_errors
def get_staff_badges(staff_id: str, db: Database = Depends(get_db), user: dict = Depends(_require_rrhh)):
    """Badges otorgados a un empleado."""
    rls_sql, rls_params = rls_company_filter(user, "s.")
    return db.execute_query(f"""
        SELECT sb.id, sb.awarded_at, sb.award_context,
               sb.related_entity_type, sb.related_entity_id,
               rb.badge_code, rb.badge_name, rb.description as badge_description,
               rb.badge_category, rb.icon_code, rb.points_value,
               CONCAT(ab.first_name, ' ', ab.last_name) as awarded_by_name
        FROM rrhh.staff_badges sb
        JOIN rrhh.reputation_badges rb ON rb.id = sb.badge_id
        JOIN box00_adn.staff s ON s.id = sb.staff_id
        LEFT JOIN box00_adn.staff ab ON ab.id = sb.awarded_by
        WHERE sb.staff_id = ? AND sb.is_active = 1 AND {rls_sql}
        ORDER BY sb.awarded_at DESC
    """, [staff_id] + rls_params)


@router.post("/badges/award", status_code=201)
@catch_api_errors
def award_badge(data: BadgeAward, db: Database = Depends(get_db), user: dict = Depends(_require_rrhh)):
    """Otorgar badge a empleado. APPEND ONLY."""
    staff = db.execute_query(
        "SELECT id, company_id FROM box00_adn.staff WHERE id = ? AND is_active = 1",
        [data.staff_id]
    )
    if not staff:
        raise HTTPException(404, "Empleado no encontrado")

    badge = db.execute_query(
        "SELECT id, badge_code FROM rrhh.reputation_badges WHERE id = ? AND is_active = 1",
        [data.badge_id]
    )
    if not badge:
        raise HTTPException(404, "Badge no encontrado")

    result = db.execute_query("""
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER, awarded_at DATETIME2);
        INSERT INTO rrhh.staff_badges
            (staff_id, badge_id, awarded_by, award_context,
             related_entity_type, related_entity_id, company_id, created_by)
        OUTPUT INSERTED.id, INSERTED.awarded_at INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id, awarded_at FROM @tmp;
    """, [data.staff_id, data.badge_id, user["staff_id"], data.award_context,
          data.related_entity_type,
          data.related_entity_id,
          staff[0]["company_id"], user["staff_id"]])

    logger.info("Badge %s otorgado a staff %s por %s",
                badge[0]["badge_code"], data.staff_id, user["email"])
    return {"id": result[0]["id"], "awarded_at": result[0]["awarded_at"]}


@router.get("/badges/ranking")
@catch_api_errors
def badge_ranking(db: Database = Depends(get_db), user: dict = Depends(_require_rrhh)):
    """Ranking de empleados por puntos de badges."""
    rls_sql, rls_params = rls_company_filter(user, "s.")
    return db.execute_query(f"""
        SELECT s.id as staff_id,
               CONCAT(s.first_name, ' ', s.last_name) as staff_name,
               c.name as company_name,
               COUNT(sb.id) as total_badges,
               ISNULL(SUM(rb.points_value), 0) as total_points
        FROM box00_adn.staff s
        JOIN box00_adn.companies c ON c.id = s.company_id
        LEFT JOIN rrhh.staff_badges sb ON sb.staff_id = s.id AND sb.is_active = 1
        LEFT JOIN rrhh.reputation_badges rb ON rb.id = sb.badge_id
        WHERE s.is_active = 1 AND {rls_sql}
        GROUP BY s.id, s.first_name, s.last_name, c.name
        HAVING COUNT(sb.id) > 0
        ORDER BY total_points DESC
    """, rls_params)


# ======================================================================
# PGO — PRINCIPIO DE GENEROSIDAD OPERATIVA (completo)
# ======================================================================

# -- PGO Pillars & Obsessions --

@router.get("/pgo/pillars")
@catch_api_errors
def pgo_pillars(db: Database = Depends(get_db), user: dict = Depends(_require_rrhh)):
    """Los 3 Pilares Irrenunciables del PGO."""
    return db.execute_query("SELECT id, pillar_code, pillar_name, description, icon, color_hex, measurement, target, created_at FROM master.pgo_pillars ORDER BY id")


@router.get("/pgo/obsessions")
@catch_api_errors
def pgo_obsessions(
    pillar: Optional[str] = Query(None, description="Filter by pillar_code"),
    tribunal: Optional[str] = Query(None, description="Filter by tribunal"),
    db: Database = Depends(get_db),
    user: dict = Depends(_require_rrhh),
):
    """45 obsesiones de los expertos, opcionalmente filtradas por pilar o tribunal."""
    sql = "SELECT * FROM master.v_pgo_obsessions_by_pillar WHERE 1=1"
    params = []
    if pillar:
        sql += " AND pillar_code = ?"
        params.append(pillar)
    if tribunal:
        sql += " AND tribunal = ?"
        params.append(tribunal)
    sql += " ORDER BY expert_id"
    return db.execute_query(sql, params)


# -- PGO Pulse (3-pillar real-time) --

@router.get("/pgo/pulse")
@catch_api_errors
def pgo_pulse(db: Database = Depends(get_db), user: dict = Depends(_require_rrhh)):
    """Pulso en tiempo real de los 3 pilares."""
    return db.execute_query("SELECT * FROM master.v_pgo_pulse")


# -- PGO Companero (per-worker dashboard) --

@router.get("/pgo/companeros")
@catch_api_errors
def pgo_companeros(
    db: Database = Depends(get_db),
    user: dict = Depends(_require_rrhh),
):
    """Vista PGO de todos los companeros activos."""
    rls_sql, rls_params = rls_company_filter(user, "c.")
    return db.execute_query(f"""
        SELECT c.* FROM rrhh.v_pgo_companero c WHERE {rls_sql}
        ORDER BY c.total_points_received DESC
    """, rls_params)


@router.get("/pgo/companero/{staff_id}")
@catch_api_errors
def pgo_companero_detail(
    staff_id: UUID,
    db: Database = Depends(get_db),
    user: dict = Depends(_require_rrhh),
):
    """Dashboard PGO de un companero especifico."""
    rows = db.execute_query(
        "SELECT * FROM rrhh.v_pgo_companero WHERE staff_id = ?",
        [str(staff_id)])
    if not rows:
        raise HTTPException(404, "Companero no encontrado")
    return rows[0]


# -- PGO Ranking --

@router.get("/pgo/ranking")
@catch_api_errors
def pgo_ranking(db: Database = Depends(get_db), user: dict = Depends(_require_rrhh)):
    """Top 100 companeros por puntuacion PGO total."""
    try:
        rls_sql, rls_params = rls_company_filter(user, "r.")
        rows = db.execute_query(f"""
            SELECT TOP 100 r.* FROM rrhh.v_pgo_ranking r WHERE {rls_sql}
        """, rls_params)
        from decimal import Decimal as _Dec
        for row in rows:
            for k, v in row.items():
                if isinstance(v, _Dec):
                    row[k] = float(v)
        return rows
    except (KeyError, TypeError, ValueError):
        logger.debug("PGO ranking: invalid data structure in view")
        return []
    except Exception as _e:
        logger.debug("PGO ranking: view unavailable (may not exist yet): %s", _e)
        return []


# -- PGO Recognitions (peer-to-peer) --

@router.get("/pgo/recognitions")
@catch_api_errors
def pgo_recognitions_list(
    staff_id: Optional[str] = Query(None, description="Filter recognitions TO this staff"),
    from_staff: Optional[str] = Query(None, description="Filter recognitions FROM this staff"),
    days: int = Query(90, ge=1, le=365, description="Ultimos N dias"),
    db: Database = Depends(get_db),
    user: dict = Depends(_require_rrhh),
):
    """Lista reconocimientos PGO, filtrable por destinatario, origen, o periodo."""
    rls_sql, rls_params = rls_company_filter(user, "r.")
    sql = f"""
        SELECT r.*,
               sf.first_name + ' ' + sf.last_name as from_name,
               st.first_name + ' ' + st.last_name as to_name,
               p.pillar_name, p.pillar_code
        FROM rrhh.pgo_recognitions r
        JOIN box00_adn.staff sf ON sf.id = r.from_staff_id
        JOIN box00_adn.staff st ON st.id = r.to_staff_id
        JOIN master.pgo_pillars p ON p.id = r.pillar_id
        WHERE r.created_at >= DATEADD(DAY, -?, SYSDATETIME()) AND {rls_sql}
    """
    params = [days] + rls_params
    if staff_id:
        sql += " AND r.to_staff_id = ?"
        params.append(staff_id)
    if from_staff:
        sql += " AND r.from_staff_id = ?"
        params.append(from_staff)
    sql += " ORDER BY r.created_at DESC"
    return db.execute_query(sql, params)


@router.post("/pgo/recognitions", status_code=201)
@catch_api_errors
def pgo_recognition_create(
    data: RecognitionCreate,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Crear reconocimiento peer-to-peer. Cualquier usuario autenticado puede reconocer."""
    from_id = user.get("staff_id")
    if not from_id:
        raise HTTPException(400, "Tu usuario no tiene staff_id asociado")
    if str(from_id) == data.to_staff_id:
        raise HTTPException(400, "No puedes reconocerte a ti mismo")

    VALID_TYPES = ['thanks', 'mentoring', 'knowledge_share', 'safety_alert',
                   'process_improvement', 'teamwork', 'client_hero']
    if data.recognition_type not in VALID_TYPES:
        raise HTTPException(400, f"Tipo invalido. Validos: {VALID_TYPES}")

    POINTS_MAP = {'thanks': 5, 'mentoring': 15, 'knowledge_share': 10, 'safety_alert': 20,
                  'process_improvement': 15, 'teamwork': 10, 'client_hero': 25}
    points = POINTS_MAP.get(data.recognition_type, 5)

    result = db.execute_query("""
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO rrhh.pgo_recognitions (id, company_id, from_staff_id, to_staff_id, pillar_id,
            recognition_type, message, expert_id, points, is_public)
        OUTPUT inserted.id INTO @tmp
        VALUES (NEWID(), ?, ?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """, [user.get("company_id", 1), str(from_id), data.to_staff_id, data.pillar_id,
          data.recognition_type, data.message, data.expert_id, points, data.is_public])

    logger.info("PGO Recognition: %s -> %s tipo=%s pts=%d",
                from_id, data.to_staff_id, data.recognition_type, points)
    return {"created": True, "id": str(result[0]["id"]), "points": points}


# -- PGO Knowledge Shares --

@router.get("/pgo/knowledge-shares")
@catch_api_errors
def pgo_knowledge_shares_list(
    teacher_id: Optional[str] = Query(None),
    learner_id: Optional[str] = Query(None),
    days: int = Query(90, ge=1, le=365),
    db: Database = Depends(get_db),
    user: dict = Depends(_require_rrhh),
):
    """Lista transferencias de conocimiento."""
    rls_sql, rls_params = rls_company_filter(user, "ks.")
    sql = f"""
        SELECT ks.*,
               t.first_name + ' ' + t.last_name as teacher_name,
               l.first_name + ' ' + l.last_name as learner_name
        FROM rrhh.pgo_knowledge_shares ks
        JOIN box00_adn.staff t ON t.id = ks.teacher_id
        JOIN box00_adn.staff l ON l.id = ks.learner_id
        WHERE ks.created_at >= DATEADD(DAY, -?, SYSDATETIME()) AND {rls_sql}
    """
    params = [days] + rls_params
    if teacher_id:
        sql += " AND ks.teacher_id = ?"
        params.append(teacher_id)
    if learner_id:
        sql += " AND ks.learner_id = ?"
        params.append(learner_id)
    sql += " ORDER BY ks.created_at DESC"
    return db.execute_query(sql, params)


@router.post("/pgo/knowledge-shares", status_code=201)
@catch_api_errors
def pgo_knowledge_share_create(
    data: KnowledgeShareCreate,
    db: Database = Depends(get_db),
    user: dict = Depends(_require_rrhh),
):
    """Registrar transferencia de conocimiento."""
    teacher_id = user.get("staff_id")
    if not teacher_id:
        raise HTTPException(400, "Tu usuario no tiene staff_id asociado")

    result = db.execute_query("""
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO rrhh.pgo_knowledge_shares (id, company_id, teacher_id, learner_id,
            skill_category, topic, duration_hours, iluo_before, iluo_after, notes)
        OUTPUT inserted.id INTO @tmp
        VALUES (NEWID(), ?, ?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """, [user.get("company_id", 1), str(teacher_id), data.learner_id,
          data.skill_category, data.topic, data.duration_hours,
          data.iluo_before, data.iluo_after, data.notes])

    logger.info("PGO KnowledgeShare: %s -> %s topic=%s hours=%.1f ILUO %s->%s",
                teacher_id, data.learner_id, data.topic, data.duration_hours,
                data.iluo_before, data.iluo_after)
    return {"created": True, "id": str(result[0]["id"])}


@router.put("/pgo/knowledge-shares/{share_id}/verify", status_code=200)
@catch_api_errors
def pgo_knowledge_share_verify(
    share_id: UUID,
    db: Database = Depends(get_db),
    user: dict = Depends(_require_rrhh),
):
    """Verificar una transferencia de conocimiento (L4+)."""
    affected = db.execute_non_query("""
        UPDATE rrhh.pgo_knowledge_shares
        SET verified_by = ?, verified_at = SYSDATETIME()
        WHERE id = ? AND verified_at IS NULL
    """, [user.get("staff_id"), str(share_id)])
    if not affected:
        raise HTTPException(404, "Transferencia no encontrada o ya verificada")
    return {"verified": True, "id": str(share_id)}


# -- PGO Improvement Proposals (Kaizen) --

@router.get("/pgo/kaizen")
@catch_api_errors
def pgo_kaizen_list(
    status: Optional[str] = Query(None),
    category: Optional[str] = Query(None),
    proposer_id: Optional[str] = Query(None),
    db: Database = Depends(get_db),
    user: dict = Depends(_require_rrhh),
):
    """Lista propuestas Kaizen."""
    rls_sql, rls_params = rls_company_filter(user, "ip.")
    sql = f"""
        SELECT ip.*,
               s.first_name + ' ' + s.last_name as proposer_name,
               p.pillar_name
        FROM rrhh.pgo_improvement_proposals ip
        JOIN box00_adn.staff s ON s.id = ip.proposer_id
        JOIN master.pgo_pillars p ON p.id = ip.pillar_id
        WHERE {rls_sql}
    """
    params = list(rls_params)
    if status:
        sql += " AND ip.status = ?"
        params.append(status)
    if category:
        sql += " AND ip.category = ?"
        params.append(category)
    if proposer_id:
        sql += " AND ip.proposer_id = ?"
        params.append(proposer_id)
    sql += " ORDER BY ip.created_at DESC"
    return db.execute_query(sql, params)


@router.post("/pgo/kaizen", status_code=201)
@catch_api_errors
def pgo_kaizen_create(
    data: KaizenCreate,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Crear propuesta de mejora Kaizen."""
    proposer_id = user.get("staff_id")
    if not proposer_id:
        raise HTTPException(400, "Tu usuario no tiene staff_id asociado")

    VALID_CATS = ['safety', 'quality', 'productivity', 'cost_reduction',
                  'ergonomics', 'environment', 'communication', 'innovation']
    if data.category not in VALID_CATS:
        raise HTTPException(400, f"Categoria invalida. Validas: {VALID_CATS}")

    result = db.execute_query("""
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER, proposal_code NVARCHAR(50));
        INSERT INTO rrhh.pgo_improvement_proposals (id, company_id, proposer_id, pillar_id,
            category, title, description, expected_benefit, estimated_saving_eur, status)
        OUTPUT inserted.id, inserted.proposal_code INTO @tmp
        VALUES (NEWID(), ?, ?, ?, ?, ?, ?, ?, ?, 'submitted')
                SELECT id, proposal_code FROM @tmp;
    """, [user.get("company_id", 1), str(proposer_id), data.pillar_id,
          data.category, data.title, data.description,
          data.expected_benefit, data.estimated_saving_eur])

    logger.info("PGO Kaizen: %s propuso '%s' cat=%s pilar=%d",
                proposer_id, data.title, data.category, data.pillar_id)
    return {"created": True, "id": str(result[0]["id"]), "code": result[0]["proposal_code"]}


@router.put("/pgo/kaizen/{kaizen_id}/status", status_code=200)
@catch_api_errors
def pgo_kaizen_update_status(
    kaizen_id: UUID,
    data: KaizenStatusUpdate,
    db: Database = Depends(get_db),
    user: dict = Depends(_require_rrhh),
):
    """Actualizar estado de propuesta Kaizen (L4+ revisa/aprueba)."""
    VALID_STATUSES = ['submitted', 'under_review', 'approved', 'in_progress', 'completed', 'rejected']
    if data.status not in VALID_STATUSES:
        raise HTTPException(400, f"Estado invalido. Validos: {VALID_STATUSES}")

    sql_parts = ["status = ?", "reviewer_id = ?", "review_date = CAST(SYSDATETIME() AS DATE)"]
    params = [data.status, user.get("staff_id")]

    if data.review_notes:
        sql_parts.append("review_notes = ?")
        params.append(data.review_notes)
    if data.status == 'completed':
        sql_parts.append("completion_date = CAST(SYSDATETIME() AS DATE)")
        if data.actual_saving_eur is not None:
            sql_parts.append("actual_saving_eur = ?")
            params.append(data.actual_saving_eur)
        if data.points_awarded is not None:
            sql_parts.append("points_awarded = ?")
            params.append(data.points_awarded)

    params.append(str(kaizen_id))
    affected = db.execute_non_query(f"""
        UPDATE rrhh.pgo_improvement_proposals
        SET {', '.join(sql_parts)}
        WHERE id = ?
    """, params)
    if not affected:
        raise HTTPException(404, "Propuesta Kaizen no encontrada")

    logger.info("PGO Kaizen %s -> status=%s by %s", kaizen_id, data.status, user.get("email"))
    return {"updated": True, "id": str(kaizen_id), "status": data.status}


# -- Customer Satisfaction (Felicidad del Cliente) --

@router.get("/pgo/customer-satisfaction")
@catch_api_errors
def customer_satisfaction_list(
    year: Optional[int] = Query(None),
    survey_type: Optional[str] = Query(None),
    action_required: Optional[bool] = Query(None),
    db: Database = Depends(get_db),
    user: dict = Depends(_require_rrhh),
):
    """Lista encuestas de satisfaccion del cliente."""
    rls_sql, rls_params = rls_company_filter(user, "cs.")
    sql = f"""
        SELECT cs.* FROM quality.customer_satisfaction cs WHERE {rls_sql}
    """
    params = list(rls_params)
    if year:
        sql += " AND YEAR(cs.survey_date) = ?"
        params.append(year)
    if survey_type:
        sql += " AND cs.survey_type = ?"
        params.append(survey_type)
    if action_required is not None:
        sql += " AND cs.action_required = ?"
        params.append(1 if action_required else 0)
    sql += " ORDER BY cs.survey_date DESC"
    return db.execute_query(sql, params)


@router.post("/pgo/customer-satisfaction", status_code=201)
@catch_api_errors
def customer_satisfaction_create(
    data: CustomerSatisfactionCreate,
    db: Database = Depends(get_db),
    user: dict = Depends(_require_rrhh),
):
    """Registrar encuesta de satisfaccion del cliente."""
    VALID_TYPES = ['annual', 'semi_annual', 'quarterly', 'post_delivery', 'complaint_followup']
    if data.survey_type not in VALID_TYPES:
        raise HTTPException(400, f"Tipo invalido. Validos: {VALID_TYPES}")

    result = db.execute_query("""
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO quality.customer_satisfaction (id, company_id, customer_id, customer_name,
            survey_date, survey_type, overall_score, quality_score, delivery_score,
            communication_score, flexibility_score, nps_score, comments,
            action_required, action_notes, surveyed_by)
        OUTPUT inserted.id INTO @tmp
        VALUES (NEWID(), ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """, [user.get("company_id", 1), data.customer_id, data.customer_name,
          data.survey_date, data.survey_type, data.overall_score,
          data.quality_score, data.delivery_score, data.communication_score,
          data.flexibility_score, data.nps_score, data.comments,
          data.action_required, data.action_notes, user.get("staff_id")])

    logger.info("Customer Satisfaction: %s score=%.1f NPS=%s by %s",
                data.customer_name, data.overall_score, data.nps_score, user.get("email"))
    return {"created": True, "id": str(result[0]["id"])}


@router.get("/pgo/customer-satisfaction/summary")
@catch_api_errors
def customer_satisfaction_summary(
    db: Database = Depends(get_db),
    user: dict = Depends(_require_rrhh),
):
    """Resumen KPI satisfaccion del cliente (ultimo ano)."""
    rls_sql, rls_params = rls_company_filter(user, "cs.")
    return db.execute_query(f"""
        SELECT
            COUNT(*) as total_surveys,
            AVG(cs.overall_score) as avg_overall,
            AVG(cs.quality_score) as avg_quality,
            AVG(cs.delivery_score) as avg_delivery,
            AVG(cs.communication_score) as avg_communication,
            AVG(cs.flexibility_score) as avg_flexibility,
            AVG(CAST(cs.nps_score AS FLOAT)) as avg_nps,
            SUM(CASE WHEN cs.action_required = 1 THEN 1 ELSE 0 END) as actions_pending,
            MIN(cs.survey_date) as earliest_survey,
            MAX(cs.survey_date) as latest_survey
        FROM quality.customer_satisfaction cs
        WHERE cs.survey_date >= DATEADD(YEAR, -1, GETDATE()) AND {rls_sql}
    """, rls_params)


# ======================================================================
# ISO 45001 — SEGURIDAD Y SALUD OCUPACIONAL
# ======================================================================

# -- Workplace Incidents --

@router.get("/safety/dashboard")
@catch_api_errors
def safety_dashboard(db: Database = Depends(get_db), user: dict = Depends(_require_rrhh)):
    """Dashboard ISO 45001: accidentes, riesgos, formaciones."""
    rls_sql, rls_params = rls_company_filter(user, "sd.")
    return db.execute_query(f"SELECT sd.* FROM rrhh.v_safety_dashboard sd WHERE {rls_sql}", rls_params)


@router.get("/safety/incidents")
@catch_api_errors
def safety_incidents_list(
    incident_type: Optional[str] = Query(None),
    severity: Optional[str] = Query(None),
    status: Optional[str] = Query(None),
    days: int = Query(365, ge=1, le=3650),
    db: Database = Depends(get_db),
    user: dict = Depends(_require_rrhh),
):
    """Lista incidentes/accidentes laborales."""
    rls_sql, rls_params = rls_company_filter(user, "wi.")
    sql = f"""
        SELECT wi.*, s.first_name + ' ' + s.last_name as staff_name
        FROM rrhh.workplace_incidents wi
        LEFT JOIN box00_adn.staff s ON s.id = wi.staff_id
        WHERE wi.incident_date >= DATEADD(DAY, -?, SYSDATETIME()) AND {rls_sql}
    """
    params = [days] + rls_params
    if incident_type:
        sql += " AND wi.incident_type = ?"
        params.append(incident_type)
    if severity:
        sql += " AND wi.severity = ?"
        params.append(severity)
    if status:
        sql += " AND wi.status = ?"
        params.append(status)
    sql += " ORDER BY wi.incident_date DESC"
    return db.execute_query(sql, params)


@router.post("/safety/incidents", status_code=201)
@catch_api_errors
def safety_incident_create(
    data: WorkplaceIncidentCreate,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Reportar accidente/near-miss laboral."""
    code = f"WPI-{__import__('datetime').datetime.now().strftime('%y%m%d%H%M')}"
    result = db.execute_query("""
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO rrhh.workplace_incidents (id, company_id, incident_code, incident_date,
            incident_type, severity, staff_id, external_person_name, area, machine_id,
            specific_location, description, body_part_affected, injury_type, immediate_cause,
            reported_by, status)
        OUTPUT inserted.id INTO @tmp
        VALUES (NEWID(), ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'reported')
                SELECT id FROM @tmp;
    """, [user.get("company_id", 1), code, data.incident_date, data.incident_type,
          data.severity, data.staff_id, data.external_person_name, data.area,
          data.machine_id, data.specific_location, data.description,
          data.body_part_affected, data.injury_type, data.immediate_cause,
          user.get("staff_id")])
    logger.info("Workplace incident %s reported: type=%s severity=%s", code, data.incident_type, data.severity)
    return {"created": True, "id": str(result[0]["id"]), "code": code}


@router.put("/safety/incidents/{incident_id}", status_code=200)
@catch_api_errors
def safety_incident_update(
    incident_id: UUID,
    data: SafetyIncidentUpdate,
    db: Database = Depends(get_db),
    user: dict = Depends(_require_rrhh),
):
    """Actualizar incidente (investigacion, acciones, cierre)."""
    sets, params = [], []
    for k, v in data.model_dump(exclude_none=True).items():
        sets.append(f"{k} = ?")
        params.append(v)
    if not sets:
        raise HTTPException(400, "No hay campos validos para actualizar")
    if data.status == 'investigating':
        sets.append("investigated_by = ?")
        sets.append("investigation_date = CAST(SYSDATETIME() AS DATE)")
        params.append(user.get("staff_id"))
    sets.append("modified_at = SYSDATETIME()")
    params.append(str(incident_id))
    affected = db.execute_non_query(
        f"UPDATE rrhh.workplace_incidents SET {', '.join(sets)} WHERE id = ?", params)
    if not affected:
        raise HTTPException(404, "Incidente no encontrado")
    return {"updated": True, "id": str(incident_id)}


# -- Risk Assessments --

@router.get("/safety/risks")
@catch_api_errors
def safety_risks_list(
    risk_level: Optional[str] = Query(None),
    area: Optional[str] = Query(None),
    db: Database = Depends(get_db),
    user: dict = Depends(_require_rrhh),
):
    """Lista evaluaciones de riesgo laboral."""
    rls_sql, rls_params = rls_company_filter(user, "ra.")
    sql = f"SELECT ra.* FROM rrhh.risk_assessments ra WHERE ra.is_active=1 AND {rls_sql}"
    params = list(rls_params)
    if risk_level:
        sql += " AND ra.risk_level = ?"
        params.append(risk_level)
    if area:
        sql += " AND ra.area = ?"
        params.append(area)
    sql += " ORDER BY ra.risk_score DESC"
    return db.execute_query(sql, params)


@router.post("/safety/risks", status_code=201)
@catch_api_errors
def safety_risk_create(
    data: RiskAssessmentCreate,
    db: Database = Depends(get_db),
    user: dict = Depends(_require_rrhh),
):
    """Crear evaluacion de riesgo laboral."""
    code = f"RA-{__import__('datetime').datetime.now().strftime('%y%m%d%H%M')}"
    result = db.execute_query("""
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO rrhh.risk_assessments (id, company_id, assessment_code, assessment_date,
            area, workstation, machine_id, hazard_description, hazard_category,
            probability, severity_score, exposure, existing_controls,
            control_hierarchy, proposed_controls, assessed_by, status)
        OUTPUT inserted.id INTO @tmp
        VALUES (NEWID(), ?, ?, CAST(SYSDATETIME() AS DATE), ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'assessed')
                SELECT id FROM @tmp;
    """, [user.get("company_id", 1), code, data.area, data.workstation, data.machine_id,
          data.hazard_description, data.hazard_category, data.probability,
          data.severity_score, data.exposure, data.existing_controls,
          data.control_hierarchy, data.proposed_controls, user.get("staff_id")])
    return {"created": True, "id": str(result[0]["id"]), "code": code}


# ======================================================================
# BIOMETRICS (L5 only - datos sensibles)
# ======================================================================

_VALID_BIOMETRIC_TYPES = {"fingerprint", "iris", "face", "voice"}


@router.get("/biometrics/{staff_id}")
@catch_api_errors
def get_staff_biometrics(staff_id: str, db: Database = Depends(get_db), user: dict = Depends(_require_l5)):
    """Datos biometricos de un empleado (metadata, sin el hash real)."""
    return db.execute_query("""
        SELECT sb.id, sb.biometric_type, sb.hash_algorithm, sb.enrolled_at, sb.is_primary,
               sb.last_used_at, sb.revoked_at, sb.revocation_reason,
               CONCAT(eb.first_name, ' ', eb.last_name) as enrolled_by_name
        FROM box00_adn.staff_biometrics sb
        LEFT JOIN box00_adn.staff eb ON eb.id = sb.enrolled_by
        WHERE sb.staff_id = ? AND sb.is_active = 1
        ORDER BY sb.enrolled_at DESC
    """, [staff_id])


@router.post("/biometrics", status_code=201)
@catch_api_errors
def create_biometric(data: BiometricCreate, db: Database = Depends(get_db), user: dict = Depends(_require_l5)):
    """Registrar dato biometrico."""
    if data.biometric_type not in _VALID_BIOMETRIC_TYPES:
        raise HTTPException(400, f"Tipo invalido. Validos: {', '.join(sorted(_VALID_BIOMETRIC_TYPES))}")

    staff = db.execute_query(
        "SELECT id, company_id FROM box00_adn.staff WHERE id = ? AND is_active = 1",
        [data.staff_id]
    )
    if not staff:
        raise HTTPException(404, "Empleado no encontrado")

    result = db.execute_query("""
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO box00_adn.staff_biometrics
            (staff_id, biometric_type, biometric_hash, hash_algorithm,
             is_primary, enrolled_by, company_id, created_by)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """, [data.staff_id, data.biometric_type, data.biometric_hash,
          data.hash_algorithm, 1 if data.is_primary else 0,
          user["staff_id"], staff[0]["company_id"], user["staff_id"]])

    logger.info("Biometric %s registrado para staff %s por L5 %s",
                data.biometric_type, data.staff_id, user["email"])
    return {"id": result[0]["id"]}


@router.post("/biometrics/{biometric_id}/revoke")
@catch_api_errors
def revoke_biometric(biometric_id: str, reason: str = Query(..., min_length=5),
                     db: Database = Depends(get_db), user: dict = Depends(_require_l5)):
    """Revocar dato biometrico."""
    existing = db.execute_query(
        "SELECT id, revoked_at FROM box00_adn.staff_biometrics WHERE id = ? AND is_active = 1",
        [biometric_id]
    )
    if not existing:
        raise HTTPException(404, "Registro biometrico no encontrado")
    if existing[0].get("revoked_at"):
        raise HTTPException(400, "Ya fue revocado")

    db.execute_non_query("""
        UPDATE box00_adn.staff_biometrics
        SET revoked_at = SYSDATETIME(), revoked_by = ?, revocation_reason = ?,
            modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND is_active = 1
    """, [user["staff_id"], reason, user["staff_id"], biometric_id])

    logger.info("Biometric %s revocado por L5 %s", biometric_id, user["email"])
    return {"message": "Biometrico revocado"}


# ======================================================================
# MEDICAL PROFILE (L5 only - datos cifrados)
# ======================================================================

@router.get("/medical/{staff_id}")
@catch_api_errors
def get_staff_medical(staff_id: str, db: Database = Depends(get_db), user: dict = Depends(_require_l5)):
    """Perfil medico de un empleado (datos cifrados AES-256)."""
    result = db.execute_query("""
        SELECT id, blood_type_enc, allergies_enc, chronic_conditions_enc,
               emergency_contact_enc, medical_clearance_date, medical_clearance_expires,
               has_physical_restrictions, access_log_required
        FROM box00_adn.staff_medical_profile
        WHERE staff_id = ? AND is_active = 1
    """, [staff_id])
    if not result:
        raise HTTPException(404, "Perfil medico no encontrado")

    logger.info("Perfil medico de staff %s accedido por L5 %s", staff_id, user["email"])
    return result[0]


@router.post("/medical", status_code=201)
@catch_api_errors
def create_or_update_medical(data: MedicalProfileCreate, db: Database = Depends(get_db),
                             user: dict = Depends(_require_l5)):
    """Crear o actualizar perfil medico (UPSERT por staff_id)."""
    staff = db.execute_query(
        "SELECT id, company_id FROM box00_adn.staff WHERE id = ? AND is_active = 1",
        [data.staff_id]
    )
    if not staff:
        raise HTTPException(404, "Empleado no encontrado")

    existing = db.execute_query(
        "SELECT id FROM box00_adn.staff_medical_profile WHERE staff_id = ? AND is_active = 1",
        [data.staff_id]
    )

    if existing:
        db.execute_non_query("""
            UPDATE box00_adn.staff_medical_profile
            SET blood_type_enc = ?, allergies_enc = ?, chronic_conditions_enc = ?,
                emergency_contact_enc = ?, medical_clearance_date = ?,
                medical_clearance_expires = ?, has_physical_restrictions = ?,
                modified_at = SYSDATETIME(), modified_by = ?
            WHERE staff_id = ? AND is_active = 1
        """, [data.blood_type_enc, data.allergies_enc, data.chronic_conditions_enc,
              data.emergency_contact_enc, data.medical_clearance_date,
              data.medical_clearance_expires, 1 if data.has_physical_restrictions else 0,
              user["staff_id"], data.staff_id])
        logger.info("Perfil medico actualizado para staff %s por L5 %s", data.staff_id, user["email"])
        return {"message": "Perfil medico actualizado", "id": str(existing[0]["id"])}
    else:
        result = db.execute_query("""
            DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
            INSERT INTO box00_adn.staff_medical_profile
                (staff_id, blood_type_enc, allergies_enc, chronic_conditions_enc,
                 emergency_contact_enc, medical_clearance_date, medical_clearance_expires,
                 has_physical_restrictions, company_id, created_by)
            OUTPUT INSERTED.id INTO @tmp
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                    SELECT id FROM @tmp;
        """, [data.staff_id, data.blood_type_enc, data.allergies_enc,
              data.chronic_conditions_enc, data.emergency_contact_enc,
              data.medical_clearance_date, data.medical_clearance_expires,
              1 if data.has_physical_restrictions else 0,
              staff[0]["company_id"], user["staff_id"]])
        logger.info("Perfil medico creado para staff %s por L5 %s", data.staff_id, user["email"])
        return {"id": result[0]["id"]}


# ── Wellbeing Surveys (eNPS, Stress, Engagement) ────────────────────────


@router.get("/surveys")
@catch_api_errors
def list_surveys(
    staff_id: Optional[str] = None,
    months: int = 6,
    limit: int = 50,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """List wellbeing survey responses (L3+ managers)."""
    where = ["1=1"]
    params: list = []
    if staff_id:
        where.append("ws.staff_id = ?")
        params.append(staff_id)
    where.append("ws.survey_date >= DATEADD(MONTH, -?, GETDATE())")
    params.append(months)
    params = [limit] + params
    return db.execute_query(f"""
        SELECT TOP(?) ws.id, ws.survey_date,
               ws.enps_score, ws.stress_level, ws.engagement_score,
               ws.work_life_balance, ws.growth_satisfaction, ws.team_collaboration,
               ws.comments, ws.is_anonymous,
               CASE WHEN ws.is_anonymous = 1 THEN NULL ELSE s.first_name + ' ' + s.last_name END AS staff_name,
               s.job_title
        FROM rrhh.wellbeing_surveys ws
        LEFT JOIN box00_adn.staff s ON s.id = ws.staff_id
        WHERE {' AND '.join(where)}
        ORDER BY ws.survey_date DESC, ws.created_at DESC
    """, params)


@router.post("/surveys", status_code=201)
@catch_api_errors
def submit_survey(
    data: WellbeingSurveyCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(1)),
):
    """Submit a wellbeing survey (any authenticated user)."""
    # Check not already submitted today
    existing = db.execute_query("""
        SELECT id FROM rrhh.wellbeing_surveys
        WHERE staff_id = ? AND survey_date = CAST(GETDATE() AS DATE)
    """, [current_user["staff_id"]])
    if existing:
        raise HTTPException(400, "Ya has completado la encuesta de hoy")

    result = db.execute_query("""
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO rrhh.wellbeing_surveys
            (staff_id, survey_date, enps_score, stress_level, engagement_score,
             work_life_balance, growth_satisfaction, team_collaboration,
             comments, is_anonymous)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, CAST(GETDATE() AS DATE), ?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """, [current_user["staff_id"], data.enps_score, data.stress_level,
          data.engagement_score, data.work_life_balance,
          data.growth_satisfaction, data.team_collaboration,
          data.comments, 1 if data.is_anonymous else 0])
    return {"id": result[0]["id"], "message": "Encuesta registrada"}


@router.get("/surveys/summary/enps")
@catch_api_errors
def get_enps_summary(
    months: int = 6,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Get eNPS trend over time (L3+ managers)."""
    return db.execute_query("""
        SELECT
            FORMAT(survey_date, 'yyyy-MM') AS month,
            COUNT(*) AS responses,
            AVG(CAST(enps_score AS FLOAT)) AS avg_enps,
            SUM(CASE WHEN enps_score >= 9 THEN 1 ELSE 0 END) * 100.0
                / NULLIF(COUNT(enps_score), 0) AS promoter_pct,
            SUM(CASE WHEN enps_score <= 6 THEN 1 ELSE 0 END) * 100.0
                / NULLIF(COUNT(enps_score), 0) AS detractor_pct,
            (SUM(CASE WHEN enps_score >= 9 THEN 1 ELSE 0 END)
             - SUM(CASE WHEN enps_score <= 6 THEN 1 ELSE 0 END))
                * 100.0 / NULLIF(COUNT(enps_score), 0) AS enps
        FROM rrhh.wellbeing_surveys
        WHERE enps_score IS NOT NULL
          AND survey_date >= DATEADD(MONTH, -?, GETDATE())
        GROUP BY FORMAT(survey_date, 'yyyy-MM')
        ORDER BY month
    """, [months])


@router.get("/surveys/summary/wellness")
@catch_api_errors
def get_wellness_summary(
    months: int = 3,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Get overall wellness metrics trend."""
    return db.execute_query("""
        SELECT
            FORMAT(survey_date, 'yyyy-MM') AS month,
            COUNT(*) AS responses,
            AVG(CAST(stress_level AS FLOAT)) AS avg_stress,
            AVG(CAST(engagement_score AS FLOAT)) AS avg_engagement,
            AVG(CAST(work_life_balance AS FLOAT)) AS avg_work_life,
            AVG(CAST(growth_satisfaction AS FLOAT)) AS avg_growth,
            AVG(CAST(team_collaboration AS FLOAT)) AS avg_collaboration
        FROM rrhh.wellbeing_surveys
        WHERE survey_date >= DATEADD(MONTH, -?, GETDATE())
        GROUP BY FORMAT(survey_date, 'yyyy-MM')
        ORDER BY month
    """, [months])
