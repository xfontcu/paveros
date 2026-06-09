"""
I+D+i Router — PaverBD (Migración 054)
Endpoints para gestión de Investigación, Desarrollo e Innovación.

Experto líder: ROL 2 (Científico de Datos/IA)
Co-líderes: ROL 13 (Estampación), ROL 18 (Propiedad Industrial), ROL 21 (Financiero)
Nexus Box: Ingeniería (Pàver)
"""
import logging
from fastapi import APIRouter, Depends, HTTPException, Query
from typing import Optional, List
from app.api.error_handler_fixed import catch_api_errors
from app.api.dependencies import get_current_user, require_security_level, rls_company_filter
from app.database import db
from app.schemas.engineering import (
    ResearchProjectCreate, ResearchProjectUpdate, ExperimentCreate, ExperimentUpdate,
    StampingTrialCreate, MaterialTrialCreate, InnovationInitiativeCreate,
    IntellectualPropertyCreate, TechnologyWatchCreate, ProjectBudgetCreate,
    ProjectTeamCreate, CollaborationCreate, KnowledgeAssetCreate, LessonLearnedCreate
)

logger = logging.getLogger(__name__)
router = APIRouter()

# ══════════════════════════════════════════════════════════════════════════════
# RESEARCH PROJECTS
# ══════════════════════════════════════════════════════════════════════════════

@router.get("/research-projects")
@catch_api_errors
async def list_research_projects(
    status: Optional[str] = None,
    rdi_type: Optional[str] = None,
    trl_min: Optional[int] = None,
    trl_max: Optional[int] = None,
    confidentiality: Optional[str] = None,
    current_user: dict = Depends(require_security_level(2)),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    f"""Lista proyectos I+D con filtros opcionales."""
    sql = """SELECT id, project_code, title, rdi_type, trl_current, status,
                    confidentiality, uncertainty_level, customer_involvement,
                    budget_total_eur, actual_cost_eur, budget_consumed_pct,
                    proposed_date, start_date, target_end_date, actual_end_date,
                    expected_co2_reduction_pct, expected_scrap_reduction_pct,
                    apqp_phase, sdg_tags, company_id, created_at
             FROM rdi.research_projects WHERE is_active = 1"""
    params = []

    if status:
        sql += " AND status = ?"
        params.append(status)
    if rdi_type:
        sql += " AND rdi_type = ?"
        params.append(rdi_type)
    if trl_min:
        sql += " AND trl_current >= ?"
        params.append(trl_min)
    if trl_max:
        sql += " AND trl_current <= ?"
        params.append(trl_max)
    if confidentiality:
        sql += " AND confidentiality = ?"
        params.append(confidentiality)

    # Filtro confidencialidad: L4+ ve todo, L2-L3 no ve 'secret'
    user_level = current_user.get("security_level", 1)
    if user_level < 4:
        sql += " AND confidentiality != 'secret'"

    sql += f" AND {rls_sql}"
    params.extend(rls_params)
    sql += " ORDER BY trl_current DESC, project_code"
    rows = db.execute_query(sql, tuple(params) if params else None)
    return {"projects": rows, "count": len(rows)}

@router.get("/research-projects/{project_id}")
@catch_api_errors
async def get_research_project(
    project_id: str,
    current_user: dict = Depends(require_security_level(2)),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "pt.")
    f"""Detalle completo de un proyecto I+D con equipo, presupuesto, experimentos."""
    project = db.execute_query(
        """SELECT id, project_code, title, description, rdi_type, trl_current, status,
                  confidentiality, uncertainty_level, customer_involvement,
                  budget_total_eur, actual_cost_eur, budget_consumed_pct,
                  proposed_date, start_date, target_end_date, actual_end_date,
                  expected_co2_reduction_pct, expected_scrap_reduction_pct,
                  expected_energy_saving_pct, human_impact_assessment,
                  apqp_phase, fmea_design_id, vda_audit_required,
                  sdg_tags, company_id, created_by, created_at, modified_at, is_active
           FROM rdi.research_projects WHERE id = ? AND is_active = 1""",
        (project_id,),
    )
    if not project:
        raise HTTPException(404, "Proyecto I+D no encontrado")

    # Verificar confidencialidad
    user_level = current_user.get("security_level", 1)
    if project[0].get("confidentiality") == "secret" and user_level < 4:
        raise HTTPException(403, "Acceso denegado: proyecto clasificado como secreto")

    team = db.execute_query(
        """SELECT pt.id, pt.research_project_id, pt.staff_id, pt.company_id,
                  pt.team_role, pt.dedication_pct, pt.hours_planned, pt.hourly_cost_eur,
                  pt.is_active, pt.created_at,
                  s.first_name, s.last_name, s.employee_code
           FROM rdi.project_team pt
           LEFT JOIN box00_adn.staff s ON s.id = pt.staff_id
           WHERE pt.research_project_id = ? AND pt.is_active = 1
           ORDER BY pt.team_role""",
        (project_id,),
    )

    budget = db.execute_query(
        """SELECT id, research_project_id, budget_category, rdi_type,
                  budget_eur, actual_eur, committed_eur, deviation_eur,
                  fiscal_year, justification_notes, is_active, created_at
           FROM rdi.project_budget
           WHERE research_project_id = ? AND is_active = 1
           ORDER BY fiscal_year, budget_category""",
        (project_id,),
    )

    experiments = db.execute_query(
        """SELECT id, experiment_code, title, status, hypothesis_confirmed,
                  repeatability_score, executed_date, duration_hours
           FROM rdi.experiments
           WHERE research_project_id = ? AND is_active = 1
           ORDER BY created_at DESC""",
        (project_id,),
    )

    ip_assets = db.execute_query(
        """SELECT id, ip_code, title, ip_type, status, countries
           FROM rdi.intellectual_property
           WHERE research_project_id = ? AND is_active = 1""",
        (project_id,),
    )

    lessons = db.execute_query(
        """SELECT id, lesson_code, research_project_id, title,
                  what_happened, what_went_well, what_went_wrong,
                  root_cause, recommendation, lesson_type, impact_level,
                  submitted_by, is_active, created_at
           FROM rdi.lessons_learned
           WHERE research_project_id = ? AND is_active = 1
           ORDER BY created_at DESC""",
        (project_id,),
    )

    return {
        "project": project[0],
        "team": team,
        "budget": budget,
        "experiments": experiments,
        "ip_assets": ip_assets,
        "lessons": lessons,
    }

@router.post("/research-projects")
@catch_api_errors
async def create_research_project(
    req: ResearchProjectCreate,
    current_user: dict = Depends(require_security_level(3)),
):
    """Crea un nuevo proyecto I+D."""
    valid_types = ("research", "development", "innovation")
    if req.rdi_type not in valid_types:
        raise HTTPException(400, f"rdi_type debe ser: {', '.join(valid_types)}")

    staff_id = current_user.get("staff_id")
    db.execute_non_query(
        """INSERT INTO rdi.research_projects (
               id, project_code, title, description, company_id,
               rdi_type, confidentiality, uncertainty_level, customer_involvement,
               budget_total_eur, target_end_date,
               expected_co2_reduction_pct, expected_scrap_reduction_pct,
               expected_energy_saving_pct, human_impact_assessment, sdg_tags,
               created_by, created_at, modified_at
           ) VALUES (
               NEWID(), ?, ?, ?, 20,
               ?, ?, ?, ?,
               ?, ?,
               ?, ?,
               ?, ?, ?,
               ?, SYSDATETIME(), SYSDATETIME()
           )""",
        (
            req.project_code, req.title, req.description,
            req.rdi_type, req.confidentiality, req.uncertainty_level, req.customer_involvement,
            req.budget_total_eur, req.target_end_date,
            req.expected_co2_reduction_pct, req.expected_scrap_reduction_pct,
            req.expected_energy_saving_pct, req.human_impact_assessment, req.sdg_tags,
            staff_id,
        ),
    )
    return {"status": "created", "project_code": req.project_code}

@router.put("/research-projects/{project_id}")
@catch_api_errors
async def update_research_project(
    project_id: str,
    req: ResearchProjectUpdate,
    current_user: dict = Depends(require_security_level(3)),
):
    """Actualiza un proyecto I+D. Incluye TRL gate (trigger BD bloquea TRL6+ sin FMEA)."""
    sets = []
    params = []

    if req.title is not None:
        sets.append("title = ?"); params.append(req.title)
    if req.description is not None:
        sets.append("description = ?"); params.append(req.description)
    if req.trl_current is not None:
        sets.append("trl_current = ?"); params.append(req.trl_current)
    if req.status is not None:
        sets.append("status = ?"); params.append(req.status)
        if req.status == "active" and len(sets) == 1:
            sets.append("start_date = CAST(GETDATE() AS DATE)")
        if req.status in ("completed_success", "completed_partial", "cancelled"):
            sets.append("actual_end_date = CAST(GETDATE() AS DATE)")
    if req.confidentiality is not None:
        sets.append("confidentiality = ?"); params.append(req.confidentiality)
    if req.apqp_phase is not None:
        sets.append("apqp_phase = ?"); params.append(req.apqp_phase)
    if req.budget_total_eur is not None:
        sets.append("budget_total_eur = ?"); params.append(req.budget_total_eur)
    if req.target_end_date is not None:
        sets.append("target_end_date = ?"); params.append(req.target_end_date)
    if req.fmea_design_id is not None:
        sets.append("fmea_design_id = ?"); params.append(req.fmea_design_id)
    if req.vda_audit_required is not None:
        sets.append("vda_audit_required = ?"); params.append(1 if req.vda_audit_required else 0)

    if not sets:
        raise HTTPException(400, "No fields to update")

    params.append(project_id)
    try:
        db.execute_non_query(
            f"UPDATE rdi.research_projects SET {', '.join(sets)} WHERE id = ?",
            tuple(params),
        )
    except (TypeError, ValueError, IndexError):
        logger.warning("RDI project update: invalid data types for project %s", project_id)
        raise HTTPException(400, "Datos invalidos para actualizar proyecto")
    except Exception as e:
        error_msg = str(e)
        if "TRL Gate" in error_msg:
            logger.warning("RDI project update: TRL Gate blocked for project %s: %s", project_id, e)
            raise HTTPException(422, "TRL Gate bloqueado: no se cumplen los requisitos para avanzar de nivel")
        logger.exception("RDI project update: unexpected error updating project %s", project_id)
        raise HTTPException(500, "Error interno del servidor")

    return {"status": "updated", "project_id": project_id}

# ══════════════════════════════════════════════════════════════════════════════
# EXPERIMENTS
# ══════════════════════════════════════════════════════════════════════════════

@router.get("/experiments")
@catch_api_errors
async def list_experiments(
    project_id: Optional[str] = None,
    status: Optional[str] = None,
    current_user: dict = Depends(require_security_level(2)),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "e.")
    f"""Lista experimentos con filtros opcionales."""
    sql = """SELECT e.id, e.experiment_code, e.title, e.status,
                    e.hypothesis_confirmed, e.repeatability_score,
                    e.repetitions_count, e.executed_date, e.duration_hours,
                    rp.project_code, rp.title AS project_title
             FROM rdi.experiments e
             JOIN rdi.research_projects rp ON rp.id = e.research_project_id
             WHERE e.is_active = 1"""
    params = []

    if project_id:
        sql += " AND e.research_project_id = ?"
        params.append(project_id)
    if status:
        sql += " AND e.status = ?"
        params.append(status)

    sql += f" AND {rls_sql}"
    params.extend(rls_params)
    sql += " ORDER BY e.created_at DESC"
    rows = db.execute_query(sql, tuple(params) if params else None)
    return {"experiments": rows, "count": len(rows)}

@router.get("/experiments/{experiment_id}")
@catch_api_errors
async def get_experiment(
    experiment_id: str,
    current_user: dict = Depends(require_security_level(2)),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    f"""Detalle de un experimento con trials asociados."""
    exp = db.execute_query(
        f"""SELECT id, experiment_code, research_project_id, company_id,
                  title, hypothesis, methodology, variables_input, variables_output,
                  status, results_data, results_summary, conclusion,
                  hypothesis_confirmed, repeatability_score, repetitions_count,
                  executed_date, executed_by, duration_hours,
                  created_by, is_active, created_at, modified_at
           FROM rdi.experiments WHERE id = ? AND is_active = 1 AND {rls_sql}""",
        (experiment_id,),
    )
    if not exp:
        raise HTTPException(404, "Experimento no encontrado")

    stamping = db.execute_query(
        """SELECT id, trial_code, experiment_id, material_grade,
                  material_thickness_mm, material_width_mm,
                  press_tonnage_tn, press_speed_spm, cushion_pressure_bar,
                  lubricant_type, lubricant_quantity_g_m2,
                  die_concept, result, springback_degrees, thinning_max_pct,
                  wrinkling_detected, cracking_detected, surface_quality,
                  tonnage_measured_tn, observations,
                  executed_by, executed_date, is_active, created_at
           FROM rdi.stamping_trials WHERE experiment_id = ? AND is_active = 1 ORDER BY trial_code""",
        (experiment_id,),
    )
    materials = db.execute_query(
        """SELECT id, trial_code, experiment_id, material_grade, specimen_type,
                  yield_strength_mpa, tensile_strength_mpa, elongation_pct,
                  hardness_hv, hardness_hrc, heat_treatment, surface_treatment,
                  tested_by, tested_date, is_active, created_at
           FROM rdi.material_trials WHERE experiment_id = ? AND is_active = 1 ORDER BY trial_code""",
        (experiment_id,),
    )

    return {
        "experiment": exp[0],
        "stamping_trials": stamping,
        "material_trials": materials,
    }

@router.post("/experiments")
@catch_api_errors
async def create_experiment(
    req: ExperimentCreate,
    current_user: dict = Depends(require_security_level(2)),
):
    """Crea un nuevo experimento vinculado a un proyecto I+D."""
    staff_id = current_user.get("staff_id")
    db.execute_non_query(
        """INSERT INTO rdi.experiments (
               id, experiment_code, research_project_id, company_id,
               title, hypothesis, methodology,
               variables_input, variables_output,
               created_by, created_at, modified_at
           ) VALUES (
               NEWID(), ?, ?, 20,
               ?, ?, ?,
               ?, ?,
               ?, SYSDATETIME(), SYSDATETIME()
           )""",
        (
            req.experiment_code, req.research_project_id,
            req.title, req.hypothesis, req.methodology,
            req.variables_input, req.variables_output,
            staff_id,
        ),
    )
    return {"status": "created", "experiment_code": req.experiment_code}

@router.put("/experiments/{experiment_id}")
@catch_api_errors
async def update_experiment(
    experiment_id: str,
    req: ExperimentUpdate,
    current_user: dict = Depends(require_security_level(2)),
):
    """Actualiza un experimento (resultados, conclusiones, repeatability)."""
    sets = []
    params = []

    if req.status is not None:
        sets.append("status = ?"); params.append(req.status)
        if req.status == "in_progress":
            sets.append("executed_date = CAST(GETDATE() AS DATE)")
            sets.append("executed_by = ?"); params.append(current_user.get("staff_id"))
    if req.results_data is not None:
        sets.append("results_data = ?"); params.append(req.results_data)
    if req.results_summary is not None:
        sets.append("results_summary = ?"); params.append(req.results_summary)
    if req.conclusion is not None:
        sets.append("conclusion = ?"); params.append(req.conclusion)
    if req.hypothesis_confirmed is not None:
        sets.append("hypothesis_confirmed = ?"); params.append(1 if req.hypothesis_confirmed else 0)
    if req.repeatability_score is not None:
        sets.append("repeatability_score = ?"); params.append(req.repeatability_score)
    if req.repetitions_count is not None:
        sets.append("repetitions_count = ?"); params.append(req.repetitions_count)
    if req.duration_hours is not None:
        sets.append("duration_hours = ?"); params.append(req.duration_hours)

    if not sets:
        raise HTTPException(400, "No fields to update")

    params.append(experiment_id)
    db.execute_non_query(
        f"UPDATE rdi.experiments SET {', '.join(sets)}, modified_at = SYSDATETIME() WHERE id = ?",
        tuple(params),
    )
    return {"status": "updated", "experiment_id": experiment_id}

# ══════════════════════════════════════════════════════════════════════════════
# STAMPING TRIALS
# ══════════════════════════════════════════════════════════════════════════════

@router.get("/stamping-trials")
@catch_api_errors
async def list_stamping_trials(
    experiment_id: Optional[str] = None,
    material: Optional[str] = None,
    result: Optional[str] = None,
    current_user: dict = Depends(require_security_level(2)),
):
    """Lista ensayos de estampación."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "st.")
    sql = """SELECT st.id, st.trial_code, st.experiment_id, st.material_grade,
                    st.material_thickness_mm, st.material_width_mm,
                    st.press_tonnage_tn, st.press_speed_spm, st.cushion_pressure_bar,
                    st.lubricant_type, st.lubricant_quantity_g_m2,
                    st.die_concept, st.result, st.springback_degrees, st.thinning_max_pct,
                    st.wrinkling_detected, st.cracking_detected, st.surface_quality,
                    st.tonnage_measured_tn, st.observations,
                    st.executed_by, st.executed_date, st.is_active, st.created_at,
                    e.experiment_code, e.title AS experiment_title
             FROM rdi.stamping_trials st
             JOIN rdi.experiments e ON e.id = st.experiment_id
             WHERE st.is_active = 1"""
    params = []

    if experiment_id:
        sql += " AND st.experiment_id = ?"
        params.append(experiment_id)
    if material:
        sql += " AND st.material_grade LIKE ?"
        params.append(f"%{material}%")
    if result:
        sql += " AND st.result = ?"
        params.append(result)

    sql += f" AND {rls_sql}"
    params.extend(rls_params)
    sql += " ORDER BY st.created_at DESC"
    rows = db.execute_query(sql, tuple(params) if params else None)
    return {"trials": rows, "count": len(rows)}

@router.post("/stamping-trials")
@catch_api_errors
async def create_stamping_trial(
    req: StampingTrialCreate,
    current_user: dict = Depends(require_security_level(2)),
):
    """Registra un ensayo de estampación (GOLD TABLE per ROL 13)."""
    staff_id = current_user.get("staff_id")
    db.execute_non_query(
        """INSERT INTO rdi.stamping_trials (
               id, trial_code, experiment_id, company_id,
               material_grade, material_thickness_mm, material_width_mm,
               press_tonnage_tn, press_speed_spm, cushion_pressure_bar,
               lubricant_type, lubricant_quantity_g_m2,
               die_concept, observations,
               executed_by, executed_date,
               created_at, modified_at
           ) VALUES (
               NEWID(), ?, ?, 20,
               ?, ?, ?,
               ?, ?, ?,
               ?, ?,
               ?, ?,
               ?, CAST(GETDATE() AS DATE),
               SYSDATETIME(), SYSDATETIME()
           )""",
        (
            req.trial_code, req.experiment_id,
            req.material_grade, req.material_thickness_mm, req.material_width_mm,
            req.press_tonnage_tn, req.press_speed_spm, req.cushion_pressure_bar,
            req.lubricant_type, req.lubricant_quantity_g_m2,
            req.die_concept, req.observations,
            staff_id,
        ),
    )
    return {"status": "created", "trial_code": req.trial_code}

@router.put("/stamping-trials/{trial_id}/result")
@catch_api_errors
async def update_stamping_trial_result(
    trial_id: str,
    result: str = Query(..., pattern="^(ok|nok|partial)$"),
    springback_degrees: Optional[float] = None,
    thinning_max_pct: Optional[float] = None,
    wrinkling: bool = False,
    cracking: bool = False,
    surface_quality: Optional[str] = None,
    tonnage_measured_tn: Optional[float] = None,
    current_user: dict = Depends(require_security_level(2)),
):
    """Actualiza resultado de un ensayo de estampación."""
    db.execute_non_query(
        """UPDATE rdi.stamping_trials SET
               result = ?, springback_degrees = ?, thinning_max_pct = ?,
               wrinkling_detected = ?, cracking_detected = ?,
               surface_quality = ?, tonnage_measured_tn = ?,
               modified_at = SYSDATETIME()
           WHERE id = ?""",
        (result, springback_degrees, thinning_max_pct,
         1 if wrinkling else 0, 1 if cracking else 0,
         surface_quality, tonnage_measured_tn, trial_id),
    )
    return {"status": "updated", "trial_id": trial_id}

# ══════════════════════════════════════════════════════════════════════════════
# MATERIAL TRIALS
# ══════════════════════════════════════════════════════════════════════════════

@router.get("/material-trials")
@catch_api_errors
async def list_material_trials(
    experiment_id: Optional[str] = None,
    material: Optional[str] = None,
    current_user: dict = Depends(require_security_level(2)),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "mt.")
    f"""Lista ensayos de materiales."""
    sql = """SELECT mt.id, mt.trial_code, mt.experiment_id, mt.material_grade,
                    mt.specimen_type, mt.yield_strength_mpa, mt.tensile_strength_mpa,
                    mt.elongation_pct, mt.hardness_hv, mt.hardness_hrc,
                    mt.heat_treatment, mt.surface_treatment,
                    mt.tested_by, mt.tested_date, mt.is_active, mt.created_at,
                    e.experiment_code
             FROM rdi.material_trials mt
             JOIN rdi.experiments e ON e.id = mt.experiment_id
             WHERE mt.is_active = 1"""
    params = []

    if experiment_id:
        sql += " AND mt.experiment_id = ?"
        params.append(experiment_id)
    if material:
        sql += " AND mt.material_grade LIKE ?"
        params.append(f"%{material}%")

    sql += f" AND {rls_sql}"
    params.extend(rls_params)
    sql += " ORDER BY mt.created_at DESC"
    rows = db.execute_query(sql, tuple(params) if params else None)
    return {"trials": rows, "count": len(rows)}

@router.post("/material-trials")
@catch_api_errors
async def create_material_trial(
    req: MaterialTrialCreate,
    current_user: dict = Depends(require_security_level(2)),
):
    """Registra un ensayo de materiales."""
    staff_id = current_user.get("staff_id")
    db.execute_non_query(
        """INSERT INTO rdi.material_trials (
               id, trial_code, experiment_id, company_id,
               material_grade, specimen_type,
               yield_strength_mpa, tensile_strength_mpa, elongation_pct,
               hardness_hv, hardness_hrc,
               heat_treatment, surface_treatment,
               tested_by, tested_date,
               created_at, modified_at
           ) VALUES (
               NEWID(), ?, ?, 20,
               ?, ?,
               ?, ?, ?,
               ?, ?,
               ?, ?,
               ?, CAST(GETDATE() AS DATE),
               SYSDATETIME(), SYSDATETIME()
           )""",
        (
            req.trial_code, req.experiment_id,
            req.material_grade, req.specimen_type,
            req.yield_strength_mpa, req.tensile_strength_mpa, req.elongation_pct,
            req.hardness_hv, req.hardness_hrc,
            req.heat_treatment, req.surface_treatment,
            staff_id,
        ),
    )
    return {"status": "created", "trial_code": req.trial_code}

# ══════════════════════════════════════════════════════════════════════════════
# INNOVATION INITIATIVES
# ══════════════════════════════════════════════════════════════════════════════

@router.get("/innovation")
@catch_api_errors
async def list_innovation_initiatives(
    status: Optional[str] = None,
    innovation_type: Optional[str] = None,
    current_user: dict = Depends(require_security_level(2)),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    f"""Lista iniciativas de innovación."""
    sql = """SELECT id, initiative_code, title, description, company_id,
                    innovation_type, source, impact_area, status,
                    expected_roi_pct, expected_payback_months,
                    champion_id, submitted_date, is_active, created_at
             FROM rdi.innovation_initiatives WHERE is_active = 1"""
    params = []
    if status:
        sql += " AND status = ?"
        params.append(status)
    if innovation_type:
        sql += " AND innovation_type = ?"
        params.append(innovation_type)
    sql += f" AND {rls_sql}"
    params.extend(rls_params)
    sql += " ORDER BY submitted_date DESC"
    rows = db.execute_query(sql, tuple(params) if params else None)
    return {"initiatives": rows, "count": len(rows)}

@router.post("/innovation")
@catch_api_errors
async def create_innovation_initiative(
    req: InnovationInitiativeCreate,
    current_user: dict = Depends(require_security_level(2)),
):
    """Registra una nueva iniciativa de innovación."""
    staff_id = current_user.get("staff_id")
    db.execute_non_query(
        """INSERT INTO rdi.innovation_initiatives (
               id, initiative_code, title, description, company_id,
               innovation_type, source, impact_area,
               expected_roi_pct, expected_payback_months,
               champion_id, created_by, created_at, modified_at
           ) VALUES (
               NEWID(), ?, ?, ?, 20,
               ?, ?, ?,
               ?, ?,
               ?, ?, SYSDATETIME(), SYSDATETIME()
           )""",
        (
            req.initiative_code, req.title, req.description,
            req.innovation_type, req.source, req.impact_area,
            req.expected_roi_pct, req.expected_payback_months,
            staff_id, staff_id,
        ),
    )
    return {"status": "created", "initiative_code": req.initiative_code}

# ══════════════════════════════════════════════════════════════════════════════
# INTELLECTUAL PROPERTY
# ══════════════════════════════════════════════════════════════════════════════

@router.get("/intellectual-property")
@catch_api_errors
async def list_intellectual_property(
    ip_type: Optional[str] = None,
    status: Optional[str] = None,
    current_user: dict = Depends(require_security_level(3)),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    f"""Lista activos de propiedad intelectual. Requiere L3+."""
    sql = """SELECT id, ip_code, title, description, company_id,
                    ip_type, status, countries, confidentiality,
                    patent_agent, law_firm, priority_date,
                    research_project_id, is_active, created_at
             FROM rdi.intellectual_property WHERE is_active = 1"""
    params = []
    if ip_type:
        sql += " AND ip_type = ?"
        params.append(ip_type)
    if status:
        sql += " AND status = ?"
        params.append(status)

    # Filtro confidencialidad
    user_level = current_user.get("security_level", 1)
    if user_level < 4:
        sql += " AND confidentiality != 'secret'"

    sql += f" AND {rls_sql}"
    params.extend(rls_params)
    sql += " ORDER BY CASE WHEN priority_date IS NULL THEN 1 ELSE 0 END, priority_date DESC, ip_code"
    rows = db.execute_query(sql, tuple(params) if params else None)
    return {"ip_assets": rows, "count": len(rows)}

@router.post("/intellectual-property")
@catch_api_errors
async def create_intellectual_property(
    req: IntellectualPropertyCreate,
    current_user: dict = Depends(require_security_level(4)),
):
    """Registra un nuevo activo de propiedad intelectual. Requiere L4+."""
    staff_id = current_user.get("staff_id")
    db.execute_non_query(
        """INSERT INTO rdi.intellectual_property (
               id, ip_code, title, description, company_id,
               ip_type, status, countries, confidentiality,
               patent_agent, law_firm,
               created_by, created_at, modified_at
           ) VALUES (
               NEWID(), ?, ?, ?, 20,
               ?, ?, ?, ?,
               ?, ?,
               ?, SYSDATETIME(), SYSDATETIME()
           )""",
        (
            req.ip_code, req.title, req.description,
            req.ip_type, req.status, req.countries, req.confidentiality,
            req.patent_agent, req.law_firm,
            staff_id,
        ),
    )
    return {"status": "created", "ip_code": req.ip_code}

# ══════════════════════════════════════════════════════════════════════════════
# TECHNOLOGY WATCH
# ══════════════════════════════════════════════════════════════════════════════

@router.get("/technology-watch")
@catch_api_errors
async def list_technology_watch(
    domain: Optional[str] = None,
    relevance: Optional[str] = None,
    action: Optional[str] = None,
    current_user: dict = Depends(require_security_level(2)),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    f"""Lista items de vigilancia tecnológica."""
    sql = """SELECT id, watch_code, title, summary, company_id,
                    domain, source_type, relevance, maturity, action_required,
                    source_reference, assigned_to, is_active, created_at
             FROM rdi.technology_watch WHERE is_active = 1"""
    params = []
    if domain:
        sql += " AND domain = ?"
        params.append(domain)
    if relevance:
        sql += " AND relevance = ?"
        params.append(relevance)
    if action:
        sql += " AND action_required = ?"
        params.append(action)
    sql += f" AND {rls_sql}"
    params.extend(rls_params)
    sql += " ORDER BY CASE relevance WHEN 'critical' THEN 0 WHEN 'high' THEN 1 WHEN 'medium' THEN 2 ELSE 3 END, created_at DESC"
    rows = db.execute_query(sql, tuple(params) if params else None)
    return {"watch_items": rows, "count": len(rows)}

@router.post("/technology-watch")
@catch_api_errors
async def create_technology_watch(
    req: TechnologyWatchCreate,
    current_user: dict = Depends(require_security_level(2)),
):
    """Registra un nuevo item de vigilancia tecnológica."""
    staff_id = current_user.get("staff_id")
    db.execute_non_query(
        """INSERT INTO rdi.technology_watch (
               id, watch_code, title, summary, company_id,
               domain, source_type, relevance, maturity, action_required,
               source_reference, assigned_to,
               created_by, created_at, modified_at
           ) VALUES (
               NEWID(), ?, ?, ?, 20,
               ?, ?, ?, ?, ?,
               ?, ?,
               ?, SYSDATETIME(), SYSDATETIME()
           )""",
        (
            req.watch_code, req.title, req.summary,
            req.domain, req.source_type, req.relevance, req.maturity, req.action_required,
            req.source_reference, staff_id,
            staff_id,
        ),
    )
    return {"status": "created", "watch_code": req.watch_code}

# ══════════════════════════════════════════════════════════════════════════════
# PROJECT BUDGET & TEAM
# ══════════════════════════════════════════════════════════════════════════════

@router.get("/budget/{project_id}")
@catch_api_errors
async def get_project_budget(
    project_id: str,
    current_user: dict = Depends(require_security_level(3)),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    f"""Presupuesto desglosado de un proyecto I+D."""
    rows = db.execute_query(
        f"""SELECT id, research_project_id, budget_category, rdi_type,
                  budget_eur, actual_eur, committed_eur, deviation_eur,
                  fiscal_year, justification_notes, is_active, created_at
           FROM rdi.project_budget
           WHERE research_project_id = ? AND is_active = 1
           AND {rls_sql}
           ORDER BY fiscal_year, budget_category""",
        tuple([project_id] + rls_params),
    )
    totals = db.execute_query(
        f"""SELECT rdi_type,
                  SUM(budget_eur) AS total_budget,
                  SUM(actual_eur) AS total_actual,
                  SUM(committed_eur) AS total_committed,
                  SUM(deviation_eur) AS total_deviation
           FROM rdi.project_budget
           WHERE research_project_id = ? AND is_active = 1
           AND {rls_sql}
           GROUP BY rdi_type""",
        tuple([project_id] + rls_params),
    )
    return {"budget_lines": rows, "totals": totals}

@router.post("/budget")
@catch_api_errors
async def create_budget_line(
    req: ProjectBudgetCreate,
    current_user: dict = Depends(require_security_level(3)),
):
    """Añade una línea de presupuesto a un proyecto I+D."""
    staff_id = current_user.get("staff_id")
    db.execute_non_query(
        """INSERT INTO rdi.project_budget (
               id, research_project_id, company_id,
               budget_category, rdi_type,
               budget_eur, actual_eur,
               fiscal_year, justification_notes,
               created_by, created_at, modified_at
           ) VALUES (
               NEWID(), ?, 20,
               ?, ?,
               ?, ?,
               ISNULL(?, YEAR(GETDATE())), ?,
               ?, SYSDATETIME(), SYSDATETIME()
           )""",
        (
            req.research_project_id,
            req.budget_category, req.rdi_type,
            req.budget_eur, req.actual_eur,
            req.fiscal_year, req.justification_notes,
            staff_id,
        ),
    )
    return {"status": "created"}

@router.get("/team/{project_id}")
@catch_api_errors
async def get_project_team(
    project_id: str,
    current_user: dict = Depends(require_security_level(2)),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "pt.")
    f"""Equipo asignado a un proyecto I+D con horas y coste."""
    rows = db.execute_query(
        f"""SELECT pt.id, pt.research_project_id, pt.staff_id, pt.company_id,
                  pt.team_role, pt.dedication_pct, pt.hours_planned, pt.hourly_cost_eur,
                  pt.is_active, pt.created_at,
                  s.first_name, s.last_name, s.employee_code
           FROM rdi.project_team pt
           LEFT JOIN box00_adn.staff s ON s.id = pt.staff_id
           WHERE pt.research_project_id = ? AND pt.is_active = 1
           AND {rls_sql}
           ORDER BY pt.team_role""",
        tuple([project_id] + rls_params),
    )
    return {"team": rows, "count": len(rows)}

@router.post("/team")
@catch_api_errors
async def add_team_member(
    req: ProjectTeamCreate,
    current_user: dict = Depends(require_security_level(3)),
):
    """Añade un miembro al equipo de un proyecto I+D."""
    db.execute_non_query(
        """INSERT INTO rdi.project_team (
               id, research_project_id, staff_id, company_id,
               team_role, dedication_pct, hours_planned, hourly_cost_eur,
               created_at, modified_at
           ) VALUES (
               NEWID(), ?, ?, 20,
               ?, ?, ?, ?,
               SYSDATETIME(), SYSDATETIME()
           )""",
        (
            req.research_project_id, req.staff_id,
            req.team_role, req.dedication_pct, req.hours_planned, req.hourly_cost_eur,
        ),
    )
    return {"status": "created"}

# ══════════════════════════════════════════════════════════════════════════════
# COLLABORATIONS
# ══════════════════════════════════════════════════════════════════════════════

@router.get("/collaborations")
@catch_api_errors
async def list_collaborations(
    entity_type: Optional[str] = None,
    status: Optional[str] = None,
    current_user: dict = Depends(require_security_level(2)),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    f"""Lista colaboraciones con entidades externas."""
    sql = """SELECT id, collaboration_code, company_id,
                    entity_name, entity_type, agreement_type,
                    nda_signed, start_date, status, country,
                    funding_source, total_funding_eur, is_active, created_at
             FROM rdi.collaborations WHERE is_active = 1"""
    params = []
    if entity_type:
        sql += " AND entity_type = ?"
        params.append(entity_type)
    if status:
        sql += " AND status = ?"
        params.append(status)
    sql += f" AND {rls_sql}"
    params.extend(rls_params)
    sql += " ORDER BY start_date DESC"
    rows = db.execute_query(sql, tuple(params) if params else None)
    return {"collaborations": rows, "count": len(rows)}

@router.post("/collaborations")
@catch_api_errors
async def create_collaboration(
    req: CollaborationCreate,
    current_user: dict = Depends(require_security_level(3)),
):
    """Registra una nueva colaboración externa."""
    staff_id = current_user.get("staff_id")
    db.execute_non_query(
        """INSERT INTO rdi.collaborations (
               id, collaboration_code, company_id,
               entity_name, entity_type, agreement_type,
               nda_signed, start_date, status, country,
               funding_source, total_funding_eur,
               created_by, created_at, modified_at
           ) VALUES (
               NEWID(), ?, 20,
               ?, ?, ?,
               ?, ?, 'active', ?,
               ?, ?,
               ?, SYSDATETIME(), SYSDATETIME()
           )""",
        (
            req.collaboration_code,
            req.entity_name, req.entity_type, req.agreement_type,
            1 if req.nda_signed else 0, req.start_date, req.country,
            req.funding_source, req.total_funding_eur,
            staff_id,
        ),
    )
    return {"status": "created", "collaboration_code": req.collaboration_code}

# ══════════════════════════════════════════════════════════════════════════════
# KNOWLEDGE ASSETS & LESSONS LEARNED
# ══════════════════════════════════════════════════════════════════════════════

@router.get("/knowledge")
@catch_api_errors
async def list_knowledge_assets(
    domain: Optional[str] = None,
    asset_type: Optional[str] = None,
    current_user: dict = Depends(require_security_level(2)),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    f"""Lista activos de conocimiento."""
    sql = """SELECT id, asset_code, title, summary, company_id,
                    knowledge_domain, asset_type,
                    research_project_id, maturity_level,
                    author_id, is_active, created_at
             FROM rdi.knowledge_assets WHERE is_active = 1"""
    params = []
    if domain:
        sql += " AND knowledge_domain = ?"
        params.append(domain)
    if asset_type:
        sql += " AND asset_type = ?"
        params.append(asset_type)
    sql += f" AND {rls_sql}"
    params.extend(rls_params)
    sql += " ORDER BY created_at DESC"
    rows = db.execute_query(sql, tuple(params) if params else None)
    return {"assets": rows, "count": len(rows)}

@router.post("/knowledge")
@catch_api_errors
async def create_knowledge_asset(
    req: KnowledgeAssetCreate,
    current_user: dict = Depends(require_security_level(2)),
):
    """Registra un nuevo activo de conocimiento."""
    staff_id = current_user.get("staff_id")
    db.execute_non_query(
        """INSERT INTO rdi.knowledge_assets (
               id, asset_code, title, summary, company_id,
               knowledge_domain, asset_type,
               research_project_id, maturity_level,
               author_id, created_at, modified_at
           ) VALUES (
               NEWID(), ?, ?, ?, 20,
               ?, ?,
               ?, ?,
               ?, SYSDATETIME(), SYSDATETIME()
           )""",
        (
            req.asset_code, req.title, req.summary,
            req.knowledge_domain, req.asset_type,
            req.research_project_id, req.maturity_level,
            staff_id,
        ),
    )
    return {"status": "created", "asset_code": req.asset_code}

@router.get("/lessons-learned")
@catch_api_errors
async def list_lessons_learned(
    project_id: Optional[str] = None,
    lesson_type: Optional[str] = None,
    current_user: dict = Depends(require_security_level(2)),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "ll.")
    f"""Lista lecciones aprendidas."""
    sql = """SELECT ll.id, ll.lesson_code, ll.research_project_id, ll.title,
                    ll.what_happened, ll.what_went_well, ll.what_went_wrong,
                    ll.root_cause, ll.recommendation, ll.lesson_type, ll.impact_level,
                    ll.submitted_by, ll.is_active, ll.created_at,
                    rp.project_code
             FROM rdi.lessons_learned ll
             JOIN rdi.research_projects rp ON rp.id = ll.research_project_id
             WHERE ll.is_active = 1"""
    params = []
    if project_id:
        sql += " AND ll.research_project_id = ?"
        params.append(project_id)
    if lesson_type:
        sql += " AND ll.lesson_type = ?"
        params.append(lesson_type)
    if rls_sql:
        sql += f" AND {rls_sql}"
        params.extend(rls_params)
    sql += " ORDER BY ll.created_at DESC"
    rows = db.execute_query(sql, tuple(params) if params else None)
    return {"lessons": rows, "count": len(rows)}

@router.post("/lessons-learned")
@catch_api_errors
async def create_lesson_learned(
    req: LessonLearnedCreate,
    current_user: dict = Depends(require_security_level(2)),
):
    """Registra una lección aprendida."""
    staff_id = current_user.get("staff_id")
    db.execute_non_query(
        """INSERT INTO rdi.lessons_learned (
               id, lesson_code, research_project_id, company_id,
               title, what_happened, what_went_well, what_went_wrong,
               root_cause, recommendation,
               lesson_type, impact_level,
               submitted_by, created_at, modified_at
           ) VALUES (
               NEWID(), ?, ?, 20,
               ?, ?, ?, ?,
               ?, ?,
               ?, ?,
               ?, SYSDATETIME(), SYSDATETIME()
           )""",
        (
            req.lesson_code, req.research_project_id,
            req.title, req.what_happened, req.what_went_well, req.what_went_wrong,
            req.root_cause, req.recommendation,
            req.lesson_type, req.impact_level,
            staff_id,
        ),
    )
    return {"status": "created", "lesson_code": req.lesson_code}

# ══════════════════════════════════════════════════════════════════════════════
# DASHBOARDS & KPIs
# ══════════════════════════════════════════════════════════════════════════════

@router.get("/pipeline")
@catch_api_errors
async def get_rdi_pipeline(
    current_user: dict = Depends(require_security_level(2)),
):
    """Embudo TRL — proyectos por nivel de madurez tecnológica."""
    rows = db.execute_query(
        "SELECT * FROM rdi.v_rdi_pipeline ORDER BY trl_current"
    )
    return {"pipeline": rows}

@router.get("/kpis")
@catch_api_errors
async def get_rdi_kpis(
    current_user: dict = Depends(require_security_level(3)),
):
    """KPIs I+D: tasa éxito, time-to-market, presupuesto, IP generada."""
    rows = db.execute_query("SELECT * FROM rdi.v_rdi_kpis")
    return {"kpis": rows[0] if rows else {}}

@router.get("/knowledge-map")
@catch_api_errors
async def get_knowledge_map(
    current_user: dict = Depends(require_security_level(2)),
):
    """Mapa de conocimiento con análisis de gaps (ISO 30401)."""
    rows = db.execute_query(
        "SELECT * FROM rdi.v_knowledge_map ORDER BY gap_status, knowledge_domain"
    )
    return {"knowledge_map": rows}

@router.get("/fiscal-justification")
@catch_api_errors
async def get_fiscal_justification(
    fiscal_year: Optional[int] = None,
    current_user: dict = Depends(require_security_level(4)),
):
    """Desglose fiscal Art. 35 LIS para deducciones I+D+i. Requiere L4+."""
    sql = "SELECT * FROM rdi.v_fiscal_justification"
    params = []
    if fiscal_year:
        sql += " WHERE fiscal_year = ?"
        params.append(fiscal_year)
    sql += " ORDER BY fiscal_year DESC, rdi_type, budget_category"
    rows = db.execute_query(sql, tuple(params) if params else None)

    # Calcular totales de deducción
    total_deduction = sum(
        float(r.get("estimated_deduction_eur", 0) or 0) for r in rows
    )

    return {
        "fiscal_lines": rows,
        "total_estimated_deduction_eur": total_deduction,
        "count": len(rows),
    }
