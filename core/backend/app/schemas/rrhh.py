"""
Esquemas Pydantic para el Modulo RRHH.
ILUO, fatiga, badges, onboarding, knowledge transfer, PGO,
seguridad (ISO 45001), biometria, perfiles medicos y convenio.
"""

from typing import Optional, List, Dict, Any
from uuid import UUID
from enum import Enum

from pydantic import BaseModel, Field, field_validator, ConfigDict
from app.schemas.base_schemas import CompanyMixin


# ══════════════════════════════════════════════════════════════════════════
# ILUO
# ══════════════════════════════════════════════════════════════════════════

class IluoAssign(CompanyMixin):
    """Assign ILUO skill qualification to staff (company-specific, RLS enforced).

    Fields:
        staff_id: Staff member identifier
        skill_id: Skill/machine identifier (min_length enforced)
        iluo_level: Qualification level (I=Instructor, L=Lead, U=Authorized, O=Observer)
        notes: Assignment notes (optional)
        company_id: Company isolation (RLS enforced)
    """
    staff_id: str = Field(..., min_length=1, max_length=100)
    skill_id: str = Field(..., min_length=1, max_length=100)
    iluo_level: str = Field(..., pattern=r"^[ILUO]$", max_length=1)
    notes: Optional[str] = None

    model_config = ConfigDict(from_attributes=True)


class ILUOQualificationCreate(CompanyMixin):
    """Create ILUO qualification record for staff on phase type (RLS enforced).

    Fields:
        staff_id: Staff identifier
        phase_type_id: Phase type UUID
        level: Qualification level (I, L, U, O)
        required_level: Required minimum level (optional)
        certified_at: Certification date (YYYY-MM-DD, optional)
        expiry_date: Expiration date (YYYY-MM-DD, optional)
        notes: Qualification notes (optional)
        company_id: Company isolation (RLS enforced)
    """
    staff_id: str = Field(..., min_length=1, max_length=100)
    phase_type_id: str = Field(..., min_length=1, max_length=36)
    level: str = Field(..., pattern=r"^[ILUO]$", max_length=1)
    required_level: Optional[str] = Field(None, pattern=r"^[ILUO]?$", max_length=1)
    certified_at: Optional[str] = None
    expiry_date: Optional[str] = None
    notes: Optional[str] = None

    model_config = ConfigDict(from_attributes=True)


class ILUOQualificationUpdate(BaseModel):
    """Update ILUO qualification record."""
    level: str = Field(..., pattern=r"^[ILUO]$", max_length=1)
    required_level: Optional[str] = Field(None, pattern=r"^[ILUO]?$", max_length=1)
    expiry_date: Optional[str] = None
    notes: Optional[str] = None

    model_config = ConfigDict(from_attributes=True)


class MachineIluoCreate(CompanyMixin):
    """Create machine/press ILUO requirement specification (RLS enforced).

    Fields:
        press_line_id: Press/machine identifier
        skill_id: Required skill identifier
        required_iluo_level: Minimum level (I, L, U, O)
        die_id: Die/tool identifier (optional)
        restriction_reason: Reason for restriction (optional)
        valid_from: Validity start date (optional)
        valid_to: Validity end date (optional)
        company_id: Company isolation (RLS enforced)
    """
    press_line_id: str = Field(..., min_length=1, max_length=100)
    skill_id: str = Field(..., min_length=1, max_length=100)
    required_iluo_level: str = Field(..., pattern=r"^[ILUO]$", max_length=1)
    die_id: Optional[str] = Field(None, max_length=100)
    restriction_reason: Optional[str] = None
    valid_from: Optional[str] = None
    valid_to: Optional[str] = None

    model_config = ConfigDict(from_attributes=True)


class MachineIluoUpdate(BaseModel):
    """Update machine ILUO requirement."""
    required_iluo_level: Optional[str] = Field(None, pattern=r"^[ILUO]?$", max_length=1)
    restriction_reason: Optional[str] = None
    valid_to: Optional[str] = None

    model_config = ConfigDict(from_attributes=True)


# ══════════════════════════════════════════════════════════════════════════
# FATIGA (IFC)
# ══════════════════════════════════════════════════════════════════════════

class FatigueRecordCreate(BaseModel):
    """Record staff fatigue/workload assessment (IFC — Índice de Fatiga Cognitiva).

    Fields:
        staff_id: Staff member identifier
        record_date: Assessment date (YYYY-MM-DD)
        shift: Shift period (morning, afternoon, night)
        cognitive_load: Cognitive workload (1-10 scale)
        physical_load: Physical exertion (1-10 scale)
        hours_worked: Hours worked (0-24)
        consecutive_days: Consecutive work days (1-30)
        ambient_noise_db: Ambient noise level (dB, optional)
        ambient_temp_c: Ambient temperature (Celsius, optional)
        hydration_level: Hydration status (optional)
        commute_distance_km: Commute distance (km, optional)
        recommendation: Fatigue management recommendation (optional)
    """
    staff_id: str = Field(..., min_length=1, max_length=100)
    record_date: str = Field(...)
    shift: str = Field("morning", min_length=1, max_length=30)
    cognitive_load: int = Field(..., ge=1, le=10)
    physical_load: int = Field(5, ge=1, le=10)
    hours_worked: float = Field(8.0, ge=0, le=24)
    consecutive_days: int = Field(1, ge=1, le=30)
    ambient_noise_db: Optional[float] = None
    ambient_temp_c: Optional[float] = None
    hydration_level: Optional[int] = None
    commute_distance_km: Optional[float] = None
    recommendation: Optional[str] = None

    model_config = ConfigDict(from_attributes=True)


# ══════════════════════════════════════════════════════════════════════════
# GCT PERSONAL
# ══════════════════════════════════════════════════════════════════════════

class GctPersonalUpdate(BaseModel):
    """Update staff GCT (personal capability/development) with annual training cost."""
    coste_formacion_anual: float = Field(..., ge=0, description="Annual training cost (EUR)")

    model_config = ConfigDict(from_attributes=True)


# ══════════════════════════════════════════════════════════════════════════
# BADGES (REPUTACION PGO)
# ══════════════════════════════════════════════════════════════════════════

class BadgeCreate(BaseModel):
    """Create reputation badge for PGO (Personal Growth Objectives) system."""
    badge_code: str = Field(..., min_length=1, max_length=30)
    badge_name: str = Field(..., min_length=1, max_length=100)
    description: str = Field(..., min_length=1, max_length=500)
    badge_category: str = Field(..., min_length=1, max_length=50)
    award_trigger: str = Field(..., min_length=1, max_length=100)
    icon_code: Optional[str] = Field(None, max_length=50)
    points_value: int = Field(0, ge=0)

    model_config = ConfigDict(from_attributes=True)


class BadgeAward(BaseModel):
    """Award badge to staff member with context tracking."""
    staff_id: str = Field(..., min_length=1, max_length=100)
    badge_id: str = Field(..., min_length=1, max_length=36)
    award_context: Optional[str] = None
    related_entity_type: Optional[str] = Field(None, max_length=50)
    related_entity_id: Optional[str] = Field(None, max_length=36)

    model_config = ConfigDict(from_attributes=True)


# ══════════════════════════════════════════════════════════════════════════
# ONBOARDING
# ══════════════════════════════════════════════════════════════════════════

class OnboardingCreate(BaseModel):
    """Create onboarding process for new staff member."""
    staff_id: str = Field(..., min_length=1, max_length=100)
    target_arrival_date: str = Field(...)
    preparation_deadline: str = Field(...)
    locker_assigned: Optional[str] = Field(None, max_length=50)
    mentor_staff_id: Optional[str] = Field(None, max_length=100)
    notes: Optional[str] = None

    model_config = ConfigDict(from_attributes=True)


class OnboardingUpdate(BaseModel):
    """Update onboarding progress and checklist items."""
    status: Optional[str] = Field(None, max_length=30)
    locker_assigned: Optional[str] = Field(None, max_length=50)
    epi_assigned: Optional[bool] = None
    locker_prepared: Optional[bool] = None
    badge_access_ready: Optional[bool] = None
    system_account_ready: Optional[bool] = None
    mentor_assigned: Optional[bool] = None
    mentor_staff_id: Optional[str] = Field(None, max_length=100)
    notes: Optional[str] = None

    model_config = ConfigDict(from_attributes=True)


# ══════════════════════════════════════════════════════════════════════════
# KNOWLEDGE TRANSFER
# ══════════════════════════════════════════════════════════════════════════

class KTCreate(BaseModel):
    """Create knowledge transfer (KT) process for staff transition."""
    departing_staff_id: str = Field(..., min_length=1, max_length=100)
    skill_id: str = Field(..., min_length=1, max_length=100)
    iluo_level_to_transfer: str = Field(..., pattern=r"^[UO]$", max_length=1)
    successor_staff_id: Optional[str] = Field(None, max_length=100)
    target_date: Optional[str] = None
    notes: Optional[str] = None

    model_config = ConfigDict(from_attributes=True)


class KTUpdate(BaseModel):
    """Update knowledge transfer progress."""
    successor_staff_id: Optional[str] = Field(None, max_length=100)
    status: Optional[str] = Field(None, max_length=30)
    target_date: Optional[str] = None
    notes: Optional[str] = None

    model_config = ConfigDict(from_attributes=True)


# ══════════════════════════════════════════════════════════════════════════
# BIOMETRICS & MEDICAL (L5)
# ══════════════════════════════════════════════════════════════════════════

class BiometricCreate(BaseModel):
    """Create biometric enrollment record (fingerprint, facial, iris hash)."""
    staff_id: str = Field(..., min_length=1, max_length=100)
    biometric_type: str = Field(..., min_length=1, max_length=50)
    biometric_hash: str = Field(..., min_length=64, max_length=128)
    hash_algorithm: str = Field("SHA-512", max_length=50)
    is_primary: bool = Field(True)

    model_config = ConfigDict(from_attributes=True)


class MedicalProfileCreate(BaseModel):
    """Create encrypted medical profile for staff member."""
    staff_id: str = Field(..., min_length=1, max_length=100)
    blood_type_enc: Optional[str] = None
    allergies_enc: Optional[str] = None
    chronic_conditions_enc: Optional[str] = None
    emergency_contact_enc: Optional[str] = None
    medical_clearance_date: Optional[str] = None
    medical_clearance_expires: Optional[str] = None
    has_physical_restrictions: bool = Field(False)

    model_config = ConfigDict(from_attributes=True)


# ══════════════════════════════════════════════════════════════════════════
# STAFF ASSIGNMENTS (CROSS-COMPANY)
# ══════════════════════════════════════════════════════════════════════════

class StaffAssignmentCreate(CompanyMixin):
    """Create cross-company staff assignment (home_company → working_company, RLS enforced).

    Fields:
        staff_id: Staff member identifier
        home_company_id: Home/parent company (RLS isolation)
        working_company_id: Working/assigned company
        start_date: Assignment start date (YYYY-MM-DD)
        end_date: Assignment end date (YYYY-MM-DD, optional)
        assignment_type: Type (permanent, temporary_pgo, training, emergency)
        approved_by: Approver identifier (optional)
        notes: Assignment notes (optional)
        company_id: Primary company for RLS (inherited from CompanyMixin)
    """
    staff_id: str = Field(..., min_length=1, max_length=100)
    home_company_id: int = Field(..., ge=1)
    working_company_id: int = Field(..., ge=1)
    start_date: str = Field(...)
    end_date: Optional[str] = None
    assignment_type: str = Field(..., min_length=1, max_length=50)
    approved_by: Optional[str] = Field(None, max_length=100)
    notes: Optional[str] = None

    model_config = ConfigDict(from_attributes=True)


# ══════════════════════════════════════════════════════════════════════════
# PGO: RECOGNITIONS, KNOWLEDGE SHARES, KAIZEN, CUSTOMER SATISFACTION
# ══════════════════════════════════════════════════════════════════════════

class RecognitionCreate(BaseModel):
    to_staff_id: str = Field(..., description="UUID del empleado reconocido")
    pillar_id: int = Field(..., ge=1, le=3, description="1=Financial, 2=Client, 3=Worker")
    recognition_type: str = Field(..., description="thanks|mentoring|knowledge_share|safety_alert|process_improvement|teamwork|client_hero")
    message: str = Field(..., max_length=500, description="Mensaje de reconocimiento")
    expert_id: Optional[int] = Field(None, description="ID del experto PGO vinculado (1-45)")
    is_public: bool = Field(True, description="Visible para todos?")


class KnowledgeShareCreate(BaseModel):
    learner_id: str = Field(..., description="UUID del aprendiz")
    skill_category: str = Field(..., max_length=50)
    topic: str = Field(..., max_length=200)
    duration_hours: float = Field(..., gt=0, le=40)
    iluo_before: str = Field(..., pattern="^[ILUO]$")
    iluo_after: str = Field(..., pattern="^[ILUO]$")
    notes: Optional[str] = Field(None, max_length=500)


class KaizenCreate(BaseModel):
    pillar_id: int = Field(..., ge=1, le=3)
    category: str = Field(..., description="safety|quality|productivity|cost_reduction|ergonomics|environment|communication|innovation")
    title: str = Field(..., max_length=200)
    description: str = Field(..., max_length=2000)
    expected_benefit: str = Field(..., max_length=500)
    estimated_saving_eur: Optional[float] = Field(None, ge=0)


class KaizenStatusUpdate(BaseModel):
    status: str = Field(..., description="submitted|under_review|approved|in_progress|completed|rejected")
    review_notes: Optional[str] = Field(None, max_length=500)
    actual_saving_eur: Optional[float] = Field(None, ge=0)
    points_awarded: Optional[int] = Field(None, ge=0)


class CustomerSatisfactionCreate(BaseModel):
    customer_id: Optional[str] = Field(None, description="UUID del cliente")
    customer_name: str = Field(..., max_length=200)
    survey_date: str = Field(..., description="YYYY-MM-DD")
    survey_type: str = Field(..., description="annual|semi_annual|quarterly|post_delivery|complaint_followup")
    overall_score: float = Field(..., ge=0, le=10)
    quality_score: Optional[float] = Field(None, ge=0, le=10)
    delivery_score: Optional[float] = Field(None, ge=0, le=10)
    communication_score: Optional[float] = Field(None, ge=0, le=10)
    flexibility_score: Optional[float] = Field(None, ge=0, le=10)
    nps_score: Optional[int] = Field(None, ge=-100, le=100)
    comments: Optional[str] = Field(None, max_length=2000)
    action_required: bool = Field(False)
    action_notes: Optional[str] = Field(None, max_length=500)


# ══════════════════════════════════════════════════════════════════════════
# ISO 45001 — SEGURIDAD Y SALUD OCUPACIONAL
# ══════════════════════════════════════════════════════════════════════════

class WorkplaceIncidentCreate(BaseModel):
    incident_date: str = Field(..., description="ISO datetime")
    incident_type: str = Field(..., description="accident|near_miss|first_aid|medical_treatment|lost_time|fatality|occupational_disease|property_damage")
    severity: str = Field('low', description="low|medium|high|critical")
    staff_id: Optional[str] = None
    external_person_name: Optional[str] = None
    area: str = Field(..., max_length=100)
    machine_id: Optional[str] = None
    specific_location: Optional[str] = None
    description: str = Field(..., max_length=2000)
    body_part_affected: Optional[str] = None
    injury_type: Optional[str] = None
    immediate_cause: Optional[str] = None


class SafetyIncidentUpdate(BaseModel):
    status: Optional[str] = Field(default=None, max_length=50)
    root_cause: Optional[str] = Field(default=None, max_length=2000)
    root_cause_category: Optional[str] = Field(default=None, max_length=100)
    corrective_actions: Optional[str] = Field(default=None, max_length=2000)
    preventive_actions: Optional[str] = Field(default=None, max_length=2000)
    actions_deadline: Optional[str] = Field(default=None, max_length=20)
    investigation_notes: Optional[str] = Field(default=None, max_length=4000)
    days_lost: Optional[int] = Field(default=None, ge=0)
    actions_completed: Optional[bool] = None
    notified_authority: Optional[bool] = None
    authority_reference: Optional[str] = Field(default=None, max_length=100)


class RiskAssessmentCreate(BaseModel):
    area: str = Field(..., max_length=100)
    workstation: Optional[str] = None
    machine_id: Optional[str] = None
    hazard_description: str = Field(..., max_length=500)
    hazard_category: str
    probability: int = Field(..., ge=1, le=5)
    severity_score: int = Field(..., ge=1, le=5)
    exposure: int = Field(1, ge=1, le=5)
    existing_controls: Optional[str] = None
    control_hierarchy: Optional[str] = None
    proposed_controls: Optional[str] = None


class SafetyTrainingCreate(BaseModel):
    training_type: str
    title: str = Field(..., max_length=200)
    description: Optional[str] = None
    scheduled_date: str
    duration_hours: float = Field(..., gt=0)
    trainer_name: Optional[str] = None
    trainer_external: bool = False
    location: Optional[str] = None
    max_participants: Optional[int] = None
    is_mandatory: bool = True
    recurrence_months: Optional[int] = None


# ══════════════════════════════════════════════════════════════════════════
# CONVENIO COLECTIVO
# ══════════════════════════════════════════════════════════════════════════

class SalaryGroupAssign(BaseModel):
    salary_group_id: str = Field(..., description="UUID del grupo salarial")
    voluntary_improvement_monthly_eur: Optional[float] = Field(
        None, ge=0, description="Mejora voluntaria mensual en EUR (0 = sin mejora)"
    )


class SalaryGroupCreate(BaseModel):
    group_code: str = Field(..., pattern="^(GP[1-7])$", description="Código del grupo: GP1-GP7")
    group_name: str = Field(..., max_length=100, description="Nombre del grupo profesional")
    description: Optional[str] = Field(None, max_length=500)
    base_salary_annual_eur: float = Field(..., gt=0, description="Salario base anual en EUR")
    extra_payments_eur: float = Field(default=0, ge=0, description="Pagas extra anuales")
    transport_plus_eur: float = Field(default=0, ge=0, description="Plus transporte anual")
    seniority_plus_per_year_eur: float = Field(default=0, ge=0, description="Plus antigüedad por año")
    effective_from: str = Field(..., description="Fecha inicio en formato YYYY-MM-DD")
    effective_to: Optional[str] = Field(None, description="Fecha fin en formato YYYY-MM-DD")
    convenio_name: Optional[str] = Field(
        default="Convenio Colectivo Siderometalúrgico Barcelona",
        max_length=200
    )
    is_active: bool = Field(default=True)


class SalaryGroupUpdate(BaseModel):
    group_name: Optional[str] = Field(None, max_length=100)
    description: Optional[str] = Field(None, max_length=500)
    base_salary_annual_eur: Optional[float] = Field(None, gt=0)
    extra_payments_eur: Optional[float] = Field(None, ge=0)
    transport_plus_eur: Optional[float] = Field(None, ge=0)
    seniority_plus_per_year_eur: Optional[float] = Field(None, ge=0)
    effective_to: Optional[str] = Field(None, description="Fecha fin en formato YYYY-MM-DD")
    is_active: Optional[bool] = None


class StaffSalaryAssign(BaseModel):
    salary_group_id: Optional[str] = Field(None, description="UUID del grupo salarial")
    voluntary_improvement_eur: float = Field(default=0, ge=0, description="Mejora voluntaria anual en EUR")


class SalaryBreakdownRow(BaseModel):
    id: str
    full_name: str
    employee_code: str
    group_code: str
    group_name: str
    base_salary_annual_eur: float
    extra_payments_eur: float
    transport_plus_eur: float
    voluntary_improvement_eur: float
    total_annual_eur: float
    monthly_eur: float
    convenio_name: str
    effective_from: str
    effective_to: Optional[str]
    is_active: bool
    company_id: int
    department_id: Optional[str]


class StaffSalaryCalculation(BaseModel):
    id: str
    full_name: str
    employee_code: str
    group_code: str
    group_name: str
    base_salary_annual_eur: float
    extra_payments_eur: float
    transport_plus_eur: float
    voluntary_improvement_eur: float
    years_of_service: int
    seniority_total_eur: float
    total_annual_bruto_eur: float
    monthly_bruto_eur: float
    convenio_name: str
    effective_from: str
    calculation_date: str


# ══════════════════════════════════════════════════════════════════════════
# WELLBEING & ERGONOMÍA — Extracted from rrhh_wellbeing.py (Phase 0.6)
# Fatiga, badges, reconocimientos, kaizen, seguridad ISO 45001
# ══════════════════════════════════════════════════════════════════════════

# ── Wellbeing Domain Enums ────────────────────────────────────────────────

class ShiftEnum(str, Enum):
    """Shift classification."""
    MORNING = "morning"
    AFTERNOON = "afternoon"
    NIGHT = "night"


class BadgeCategoryEnum(str, Enum):
    """Badge reputation category."""
    GENEROSITY = "generosity"
    QUALITY = "quality"
    KNOWLEDGE = "knowledge"
    RELIABILITY = "reliability"
    SAFETY = "safety"
    INNOVATION = "innovation"
    MENTORING = "mentoring"


class AwardTriggerEnum(str, Enum):
    """Badge award trigger type."""
    AUTOMATIC = "automatic"
    MANUAL = "manual"
    PEER_VOTE = "peer_vote"


class RecognitionTypeEnum(str, Enum):
    """PGO recognition type."""
    THANKS = "thanks"
    MENTORING = "mentoring"
    KNOWLEDGE_SHARE = "knowledge_share"
    SAFETY_ALERT = "safety_alert"
    PROCESS_IMPROVEMENT = "process_improvement"
    TEAMWORK = "teamwork"
    CLIENT_HERO = "client_hero"


class KaizenCategoryEnum(str, Enum):
    """Kaizen improvement category."""
    SAFETY = "safety"
    QUALITY = "quality"
    PRODUCTIVITY = "productivity"
    COST_REDUCTION = "cost_reduction"
    ERGONOMICS = "ergonomics"
    ENVIRONMENT = "environment"
    COMMUNICATION = "communication"
    INNOVATION = "innovation"


class KaizenStatusEnum(str, Enum):
    """Kaizen proposal status."""
    SUBMITTED = "submitted"
    UNDER_REVIEW = "under_review"
    APPROVED = "approved"
    IN_PROGRESS = "in_progress"
    COMPLETED = "completed"
    REJECTED = "rejected"


class IncidentTypeEnum(str, Enum):
    """Workplace incident type."""
    ACCIDENT = "accident"
    NEAR_MISS = "near_miss"
    FIRST_AID = "first_aid"
    MEDICAL_TREATMENT = "medical_treatment"
    LOST_TIME = "lost_time"
    FATALITY = "fatality"
    OCCUPATIONAL_DISEASE = "occupational_disease"
    PROPERTY_DAMAGE = "property_damage"


class IncidentSeverityEnum(str, Enum):
    """Incident severity level."""
    LOW = "low"
    MEDIUM = "medium"
    HIGH = "high"
    CRITICAL = "critical"


class SurveyTypeEnum(str, Enum):
    """Customer satisfaction survey type."""
    ANNUAL = "annual"
    SEMI_ANNUAL = "semi_annual"
    QUARTERLY = "quarterly"
    POST_DELIVERY = "post_delivery"
    COMPLAINT_FOLLOWUP = "complaint_followup"


class BiometricTypeEnum(str, Enum):
    """Biometric enrollment type."""
    FINGERPRINT = "fingerprint"
    IRIS = "iris"
    FACE = "face"
    VOICE = "voice"


class ILUOLevelEnum(str, Enum):
    """ILUO qualification level."""
    INFORMED = "I"
    LEARNED = "L"
    USED = "U"
    OPERATED = "O"


# ── Fatigue Management ────────────────────────────────────────────────────

class FatigueRecordCreate(BaseModel):
    """Register fatigue assessment for staff member."""
    staff_id: str = Field(..., description="UUID of staff member")
    record_date: str = Field(..., description="ISO date")
    shift: str = Field(default="morning", description="Shift type")
    cognitive_load: int = Field(..., ge=1, le=10, description="Cognitive load 1-10")
    physical_load: int = Field(default=5, ge=1, le=10)
    hours_worked: float = Field(default=8.0, ge=0, le=24)
    consecutive_days: int = Field(default=1, ge=1, le=30)
    ambient_noise_db: Optional[float] = None
    ambient_temp_c: Optional[float] = None
    hydration_level: Optional[int] = None
    commute_distance_km: Optional[float] = None
    recommendation: Optional[str] = None

    model_config = ConfigDict(from_attributes=True)


# ── Reputation Badges ─────────────────────────────────────────────────────

class BadgeCreate(BaseModel):
    """Create reputation badge definition."""
    badge_code: str = Field(..., min_length=1, max_length=30)
    badge_name: str = Field(..., min_length=1, max_length=100)
    description: str = Field(..., min_length=1, max_length=500)
    badge_category: str = Field(..., description="From BadgeCategoryEnum")
    award_trigger: str = Field(..., description="From AwardTriggerEnum")
    icon_code: Optional[str] = None
    points_value: int = Field(default=0, ge=0)

    model_config = ConfigDict(from_attributes=True)


class BadgeAward(BaseModel):
    """Award badge to staff member."""
    staff_id: str = Field(...)
    badge_id: str = Field(...)
    award_context: Optional[str] = None
    related_entity_type: Optional[str] = None
    related_entity_id: Optional[str] = None

    model_config = ConfigDict(from_attributes=True)


# ── PGO Recognitions (Peer-to-peer) ───────────────────────────────────────

class RecognitionCreate(BaseModel):
    """Create peer-to-peer recognition."""
    to_staff_id: str = Field(..., description="UUID of recognized person")
    pillar_id: int = Field(..., ge=1, le=3, description="1=Financial, 2=Client, 3=Worker")
    recognition_type: str = Field(..., description="From RecognitionTypeEnum")
    message: str = Field(..., min_length=1, max_length=500)
    expert_id: Optional[int] = Field(None, ge=1, le=45, description="PGO expert 1-45")
    is_public: bool = Field(default=True)

    model_config = ConfigDict(from_attributes=True)


# ── Knowledge Sharing ─────────────────────────────────────────────────────

class KnowledgeShareCreate(BaseModel):
    """Register knowledge transfer between staff."""
    learner_id: str = Field(...)
    skill_category: str = Field(..., max_length=50)
    topic: str = Field(..., max_length=200)
    duration_hours: float = Field(..., gt=0, le=40)
    iluo_before: str = Field(..., pattern="^[ILUO]$")
    iluo_after: str = Field(..., pattern="^[ILUO]$")
    notes: Optional[str] = Field(None, max_length=500)

    model_config = ConfigDict(from_attributes=True)


# ── Kaizen Improvement Proposals ──────────────────────────────────────────

class KaizenCreate(BaseModel):
    """Submit Kaizen improvement proposal."""
    pillar_id: int = Field(..., ge=1, le=3)
    category: str = Field(..., description="From KaizenCategoryEnum")
    title: str = Field(..., min_length=1, max_length=200)
    description: str = Field(..., min_length=1, max_length=2000)
    expected_benefit: str = Field(..., max_length=500)
    estimated_saving_eur: Optional[float] = Field(None, ge=0)

    model_config = ConfigDict(from_attributes=True)


class KaizenStatusUpdate(BaseModel):
    """Update Kaizen proposal status."""
    status: str = Field(..., description="From KaizenStatusEnum")
    review_notes: Optional[str] = Field(None, max_length=500)
    actual_saving_eur: Optional[float] = Field(None, ge=0)
    points_awarded: Optional[int] = Field(None, ge=0)

    model_config = ConfigDict(from_attributes=True)


# ── Customer Satisfaction ─────────────────────────────────────────────────

class CustomerSatisfactionCreate(BaseModel):
    """Record customer satisfaction survey."""
    customer_id: Optional[str] = None
    customer_name: str = Field(..., max_length=200)
    survey_date: str = Field(..., description="ISO date")
    survey_type: str = Field(..., description="From SurveyTypeEnum")
    overall_score: float = Field(..., ge=0, le=10)
    quality_score: Optional[float] = Field(None, ge=0, le=10)
    delivery_score: Optional[float] = Field(None, ge=0, le=10)
    communication_score: Optional[float] = Field(None, ge=0, le=10)
    flexibility_score: Optional[float] = Field(None, ge=0, le=10)
    nps_score: Optional[int] = Field(None, ge=-100, le=100)
    comments: Optional[str] = Field(None, max_length=2000)
    action_required: bool = Field(default=False)
    action_notes: Optional[str] = Field(None, max_length=500)

    model_config = ConfigDict(from_attributes=True)


# ── ISO 45001 Workplace Safety ────────────────────────────────────────────

class WorkplaceIncidentCreate(BaseModel):
    """Report workplace incident or accident."""
    incident_date: str = Field(..., description="ISO datetime")
    incident_type: str = Field(..., description="From IncidentTypeEnum")
    severity: str = Field(default="low", description="From IncidentSeverityEnum")
    staff_id: Optional[str] = None
    external_person_name: Optional[str] = None
    area: str = Field(..., max_length=100)
    machine_id: Optional[str] = None
    specific_location: Optional[str] = None
    description: str = Field(..., max_length=2000)
    body_part_affected: Optional[str] = None
    injury_type: Optional[str] = None
    immediate_cause: Optional[str] = None

    model_config = ConfigDict(from_attributes=True)


class SafetyIncidentUpdate(BaseModel):
    """Update incident investigation and closure."""
    status: Optional[str] = Field(None, max_length=50)
    root_cause: Optional[str] = Field(None, max_length=2000)
    root_cause_category: Optional[str] = Field(None, max_length=100)
    corrective_actions: Optional[str] = Field(None, max_length=2000)
    preventive_actions: Optional[str] = Field(None, max_length=2000)
    actions_deadline: Optional[str] = None
    investigation_notes: Optional[str] = Field(None, max_length=4000)
    days_lost: Optional[int] = Field(None, ge=0)
    actions_completed: Optional[bool] = None
    notified_authority: Optional[bool] = None
    authority_reference: Optional[str] = Field(None, max_length=100)

    model_config = ConfigDict(from_attributes=True)


class RiskAssessmentCreate(BaseModel):
    """Create workplace risk assessment."""
    area: str = Field(..., max_length=100)
    workstation: Optional[str] = None
    machine_id: Optional[str] = None
    hazard_description: str = Field(..., max_length=500)
    hazard_category: str
    probability: int = Field(..., ge=1, le=5, description="1-5 scale")
    severity_score: int = Field(..., ge=1, le=5)
    exposure: int = Field(default=1, ge=1, le=5)
    existing_controls: Optional[str] = None
    control_hierarchy: Optional[str] = None
    proposed_controls: Optional[str] = None

    model_config = ConfigDict(from_attributes=True)


# ── Biometric Management (L5 only) ────────────────────────────────────────

class BiometricCreate(BaseModel):
    """Enroll biometric data (sensitive - L5 only)."""
    staff_id: str
    biometric_type: str = Field(..., description="From BiometricTypeEnum")
    biometric_hash: str = Field(..., min_length=64, max_length=128)
    hash_algorithm: str = Field(default="SHA-512", max_length=20)
    is_primary: bool = Field(default=True)

    model_config = ConfigDict(from_attributes=True)


# ── Medical Profile (L5 only, encrypted) ──────────────────────────────────

class MedicalProfileCreate(BaseModel):
    """Create/update medical profile (AES-256 encrypted - L5 only)."""
    staff_id: str
    blood_type_enc: Optional[str] = None
    allergies_enc: Optional[str] = None
    chronic_conditions_enc: Optional[str] = None
    emergency_contact_enc: Optional[str] = None
    medical_clearance_date: Optional[str] = None
    medical_clearance_expires: Optional[str] = None
    has_physical_restrictions: bool = Field(default=False)

    model_config = ConfigDict(from_attributes=True)


# ── Wellbeing Surveys ─────────────────────────────────────────────────────

class WellbeingSurveyCreate(BaseModel):
    """Submit anonymous or attributed wellbeing survey."""
    enps_score: Optional[int] = Field(None, ge=0, le=10, description="eNPS score 0-10")
    stress_level: Optional[int] = Field(None, ge=1, le=5)
    engagement_score: Optional[int] = Field(None, ge=1, le=5)
    work_life_balance: Optional[int] = Field(None, ge=1, le=5)
    growth_satisfaction: Optional[int] = Field(None, ge=1, le=5)
    team_collaboration: Optional[int] = Field(None, ge=1, le=5)
    comments: Optional[str] = None
    is_anonymous: bool = Field(default=False)

    model_config = ConfigDict(from_attributes=True)
