"""
Esquemas Pydantic para el Modulo de Calidad.
No conformidades, 8D, AQL, FMEA, Control Plans, SPC, CAPA,
MSA, PPAP y estudios de capacidad (MFU/PFU).
"""

from typing import Optional, List

from pydantic import BaseModel, Field


# ══════════════════════════════════════════════════════════════════════════
# NON-CONFORMITIES (quality_reactive.py)
# ══════════════════════════════════════════════════════════════════════════

class NcCreate(BaseModel):
    company_id: int = 1
    source_type: str = Field(..., description="medicion_nok|control_visual|control_funcional|auditoria|cliente|proveedor|interno")
    title: str = Field(..., min_length=3, max_length=300)
    description: Optional[str] = None
    defect_type: Optional[str] = None
    severity: str = "menor"
    die_id: Optional[str] = None
    product_id: Optional[str] = None
    machine_id: Optional[str] = None
    operator_id: Optional[str] = None
    customer_id: Optional[str] = None
    source_of_id: Optional[str] = None
    source_wo_id: Optional[str] = None
    source_measurement_id: Optional[str] = None
    stroke_number: Optional[int] = None
    quantity_affected: Optional[int] = None


class NcUpdate(BaseModel):
    title: Optional[str] = None
    description: Optional[str] = None
    defect_type: Optional[str] = None
    severity: Optional[str] = None
    quantity_affected: Optional[int] = None
    quantity_quarantined: Optional[int] = None
    quantity_scrapped: Optional[int] = None
    quantity_reworked: Optional[int] = None
    cost_scrap_eur: Optional[float] = None
    cost_rework_eur: Optional[float] = None
    cost_sorting_eur: Optional[float] = None
    status: Optional[str] = None


class ContainmentAction(BaseModel):
    containment_action: str = Field(..., min_length=3, max_length=1000)
    containment_by: Optional[str] = None


# ══════════════════════════════════════════════════════════════════════════
# AQL (quality_reactive.py)
# ══════════════════════════════════════════════════════════════════════════

class AqlCreate(BaseModel):
    company_id: int = 1
    of_id: str
    lot_size: int = Field(..., gt=0)
    inspection_level: str = "II"
    aql_value: float = 1.0


class AqlUpdate(BaseModel):
    defects_found: Optional[int] = None
    result: Optional[str] = None
    inspection_data: Optional[str] = None
    inspected_by: Optional[str] = None


class DisciplineUpdate(BaseModel):
    content: str = Field(..., min_length=1)


# ══════════════════════════════════════════════════════════════════════════
# FMEA (quality_advanced.py)
# ══════════════════════════════════════════════════════════════════════════

class FmeaHeaderCreate(BaseModel):
    company_id: int
    fmea_type: str = Field(..., description="design|process|system")
    title: str = Field(..., min_length=3, max_length=300)
    product_id: Optional[str] = None
    die_id: Optional[str] = None
    process_name: Optional[str] = None
    responsible_id: Optional[str] = None
    notes: Optional[str] = None


class FmeaHeaderUpdate(BaseModel):
    title: Optional[str] = None
    status: Optional[str] = None
    fmea_type: Optional[str] = None
    process_name: Optional[str] = None
    responsible_id: Optional[str] = None
    notes: Optional[str] = None


class FmeaItemCreate(BaseModel):
    process_step: str = Field(..., min_length=1, max_length=200)
    potential_failure_mode: str = Field(..., min_length=1, max_length=500)
    potential_effect: str = Field(..., min_length=1, max_length=500)
    potential_cause: str = Field(..., min_length=1, max_length=500)
    severity: int = Field(..., ge=1, le=10)
    occurrence: int = Field(..., ge=1, le=10)
    detection: int = Field(..., ge=1, le=10)
    current_prevention: Optional[str] = None
    current_detection: Optional[str] = None
    recommended_action: Optional[str] = None
    action_responsible_id: Optional[str] = None
    action_deadline: Optional[str] = None


class FmeaItemUpdate(BaseModel):
    process_step: Optional[str] = None
    potential_failure_mode: Optional[str] = None
    potential_effect: Optional[str] = None
    potential_cause: Optional[str] = None
    severity: Optional[int] = Field(None, ge=1, le=10)
    occurrence: Optional[int] = Field(None, ge=1, le=10)
    detection: Optional[int] = Field(None, ge=1, le=10)
    current_prevention: Optional[str] = None
    current_detection: Optional[str] = None
    recommended_action: Optional[str] = None
    action_responsible_id: Optional[str] = None
    action_deadline: Optional[str] = None
    action_taken: Optional[str] = None
    new_severity: Optional[int] = Field(None, ge=1, le=10)
    new_occurrence: Optional[int] = Field(None, ge=1, le=10)
    new_detection: Optional[int] = Field(None, ge=1, le=10)


# ══════════════════════════════════════════════════════════════════════════
# CONTROL PLANS (quality_advanced.py)
# ══════════════════════════════════════════════════════════════════════════

class ControlPlanHeaderCreate(BaseModel):
    company_id: int
    title: str = Field(..., min_length=3, max_length=300)
    plan_type: str = Field(default="production", description="prototype|pre_series|production")
    product_id: Optional[str] = None
    die_id: Optional[str] = None
    fmea_id: Optional[str] = None
    notes: Optional[str] = None


class ControlPlanItemCreate(BaseModel):
    process_step: str = Field(..., min_length=1, max_length=200)
    characteristic_name: str = Field(..., min_length=1, max_length=200)
    characteristic_type: str = Field(default="variable", description="variable|attribute")
    specification: Optional[str] = None
    nominal_value: Optional[float] = None
    upper_limit: Optional[float] = None
    lower_limit: Optional[float] = None
    measurement_method: Optional[str] = None
    sample_size: Optional[int] = None
    sample_frequency: Optional[str] = None
    reaction_plan: Optional[str] = None


# ══════════════════════════════════════════════════════════════════════════
# SPC (quality_advanced.py)
# ══════════════════════════════════════════════════════════════════════════

class SpcChartCreate(BaseModel):
    company_id: int
    chart_name: str = Field(..., min_length=3, max_length=200)
    chart_type: str = Field(default="xbar_r", description="xbar_r|xbar_s|p|np|c|u|imr")
    characteristic_name: str = Field(..., min_length=1, max_length=200)
    control_plan_id: Optional[str] = None
    die_id: Optional[str] = None
    product_id: Optional[str] = None
    nominal_value: Optional[float] = None
    upper_spec_limit: Optional[float] = None
    lower_spec_limit: Optional[float] = None
    ucl: Optional[float] = None
    lcl: Optional[float] = None
    center_line: Optional[float] = None
    sample_size: int = Field(default=5, ge=1, le=50)


class SpcReadingCreate(BaseModel):
    values: List[float] = Field(..., min_length=1)
    operator_id: Optional[str] = None
    notes: Optional[str] = None


# ══════════════════════════════════════════════════════════════════════════
# 8D REPORTS (quality_advanced.py)
# ══════════════════════════════════════════════════════════════════════════

class Report8DCreate(BaseModel):
    company_id: int
    title: str = Field(..., min_length=5, max_length=500)
    problem_description: str = Field(..., min_length=5)
    severity: str = Field(default="major", description="minor|major|critical")
    source: str = Field(default="internal", description="internal|supplier|customer|audit")
    product_id: Optional[str] = None
    die_id: Optional[str] = None
    manufacturing_order_id: Optional[str] = None
    customer_id: Optional[str] = None
    responsible_id: Optional[str] = None


class Report8DStepUpdate(BaseModel):
    step: int = Field(..., ge=1, le=8, description="D1-D8 step number")
    d1_team: Optional[str] = None
    d2_problem_description: Optional[str] = None
    d3_containment_action: Optional[str] = None
    d4_root_cause: Optional[str] = None
    d5_corrective_action: Optional[str] = None
    d6_implementation: Optional[str] = None
    d7_preventive_action: Optional[str] = None
    d8_closure_notes: Optional[str] = None


# ══════════════════════════════════════════════════════════════════════════
# CAPA (quality_advanced.py)
# ══════════════════════════════════════════════════════════════════════════

class CapaCreate(BaseModel):
    company_id: int
    capa_type: str = Field(default="corrective", description="corrective|preventive")
    title: str = Field(..., min_length=5, max_length=500)
    description: str = Field(..., min_length=5)
    source_type: Optional[str] = None
    source_id: Optional[str] = None
    responsible_id: Optional[str] = None
    due_date: Optional[str] = None
    priority: str = Field(default="medium", description="low|medium|high|critical")


class CapaUpdate(BaseModel):
    # B4 fix: aligned with real quality.corrective_actions columns
    status: Optional[str] = None
    title: Optional[str] = None
    description: Optional[str] = None
    root_cause: Optional[str] = None
    action_plan: Optional[str] = None
    effectiveness_check: Optional[str] = None
    target_date: Optional[str] = None
    completed_date: Optional[str] = None
    effectiveness_date: Optional[str] = None
    is_effective: Optional[bool] = None
    responsible_id: Optional[str] = None


# ══════════════════════════════════════════════════════════════════════════
# MSA STUDIES (quality_advanced.py)
# ══════════════════════════════════════════════════════════════════════════

class MsaStudyCreate(BaseModel):
    study_type: str = Field(..., description="gage_rr|bias|linearity|stability|attribute_agreement")
    study_date: str
    instrument_name: str = Field(..., max_length=200)
    characteristic: str = Field(..., max_length=200)
    usl: Optional[float] = None
    lsl: Optional[float] = None
    num_operators: Optional[int] = None
    num_parts: Optional[int] = None
    num_trials: Optional[int] = None
    company_id: int = 20


class MsaStudyResultsUpdate(BaseModel):
    grr_percent: Optional[float] = Field(default=None, ge=0, le=100)
    repeatability_pct: Optional[float] = Field(default=None, ge=0, le=100)
    reproducibility_pct: Optional[float] = Field(default=None, ge=0, le=100)
    part_variation_pct: Optional[float] = Field(default=None, ge=0, le=100)
    ndc: Optional[int] = Field(default=None, ge=0)
    bias_value: Optional[float] = None
    bias_percent: Optional[float] = None
    linearity_slope: Optional[float] = None
    linearity_r_squared: Optional[float] = Field(default=None, ge=0, le=1)
    kappa_value: Optional[float] = Field(default=None, ge=0, le=1)
    effectiveness_pct: Optional[float] = Field(default=None, ge=0, le=100)
    verdict: Optional[str] = Field(default=None, max_length=50)
    corrective_action: Optional[str] = Field(default=None, max_length=2000)


# ══════════════════════════════════════════════════════════════════════════
# PPAP (quality_advanced.py)
# ══════════════════════════════════════════════════════════════════════════

class PpapCreate(BaseModel):
    submission_level: int = Field(3, ge=1, le=5)
    submission_date: str
    product_name: str = Field(..., max_length=200)
    part_number: str = Field(..., max_length=50)
    customer_name: str = Field(..., max_length=200)
    revision: Optional[str] = None
    company_id: int = 20


class PpapElementValue(BaseModel):
    """Valor de un elemento PPAP: OK, NOK, N/A, PND."""
    model_config = {"extra": "allow"}

    e01: Optional[str] = Field(default=None, pattern=r'^(OK|NOK|N/A|PND)$')
    e02: Optional[str] = Field(default=None, pattern=r'^(OK|NOK|N/A|PND)$')
    e03: Optional[str] = Field(default=None, pattern=r'^(OK|NOK|N/A|PND)$')
    e04: Optional[str] = Field(default=None, pattern=r'^(OK|NOK|N/A|PND)$')
    e05: Optional[str] = Field(default=None, pattern=r'^(OK|NOK|N/A|PND)$')
    e06: Optional[str] = Field(default=None, pattern=r'^(OK|NOK|N/A|PND)$')
    e07: Optional[str] = Field(default=None, pattern=r'^(OK|NOK|N/A|PND)$')
    e08: Optional[str] = Field(default=None, pattern=r'^(OK|NOK|N/A|PND)$')
    e09: Optional[str] = Field(default=None, pattern=r'^(OK|NOK|N/A|PND)$')
    e10: Optional[str] = Field(default=None, pattern=r'^(OK|NOK|N/A|PND)$')
    e11: Optional[str] = Field(default=None, pattern=r'^(OK|NOK|N/A|PND)$')
    e12: Optional[str] = Field(default=None, pattern=r'^(OK|NOK|N/A|PND)$')
    e13: Optional[str] = Field(default=None, pattern=r'^(OK|NOK|N/A|PND)$')
    e14: Optional[str] = Field(default=None, pattern=r'^(OK|NOK|N/A|PND)$')
    e15: Optional[str] = Field(default=None, pattern=r'^(OK|NOK|N/A|PND)$')
    e16: Optional[str] = Field(default=None, pattern=r'^(OK|NOK|N/A|PND)$')
    e17: Optional[str] = Field(default=None, pattern=r'^(OK|NOK|N/A|PND)$')
    e18: Optional[str] = Field(default=None, pattern=r'^(OK|NOK|N/A|PND)$')
    status: Optional[str] = Field(default=None, max_length=50)
    customer_decision: Optional[str] = Field(default=None, max_length=50)
    customer_decision_date: Optional[str] = Field(default=None, max_length=20)
    customer_comments: Optional[str] = Field(default=None, max_length=2000)
    psw_number: Optional[str] = Field(default=None, max_length=50)
    psw_weight: Optional[str] = Field(default=None, max_length=50)
    psw_material: Optional[str] = Field(default=None, max_length=100)


# ══════════════════════════════════════════════════════════════════════════
# CAPABILITY STUDIES (quality_advanced.py)
# ══════════════════════════════════════════════════════════════════════════

class CapabilityStudyCreate(BaseModel):
    study_type: str = Field(..., description="mfu|pfu|ppk|cpk_initial")
    study_date: str
    machine_id: Optional[str] = None
    process_name: str = Field(..., max_length=200)
    characteristic: str = Field(..., max_length=200)
    usl: float
    lsl: float
    sample_size: int = Field(..., ge=5)
    min_cpk_required: float = 1.67
    company_id: int = 20


class CapabilityStudyResultsUpdate(BaseModel):
    mean_value: Optional[float] = None
    std_deviation: Optional[float] = Field(default=None, ge=0)
    cp: Optional[float] = None
    cpk: Optional[float] = None
    pp: Optional[float] = None
    ppk: Optional[float] = None
    cm: Optional[float] = None
    cmk: Optional[float] = None
    ppm_estimated: Optional[float] = Field(default=None, ge=0)
    sigma_level: Optional[float] = Field(default=None, ge=0)
    verdict: Optional[str] = Field(default=None, max_length=50)
    corrective_action: Optional[str] = Field(default=None, max_length=2000)
