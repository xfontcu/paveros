// ========== Tipos PaverBD v27 GMAO ==========

export interface PáginatedResponse<T> {
  items: T[]
  total: number
  page: number
  page_size: number
}

export interface ApiResponse<T = unknown> {
  success: boolean
  message: string
  data?: T
}

// ---- Troqueles ----
export interface Die {
  id: string
  company_id: number
  die_number: string
  process_type_id: string
  process_type_name?: string
  press_line_id?: string
  press_line_name?: string
  shut_height_mm?: number
  strip_width_mm?: number
  progression_mm?: number
  num_stages: number
  status: DieStatus
  current_strokes: number
  total_strokes_lifetime: number
  last_maintenance_date?: string
  next_maintenance_due?: string
  notes?: string
  components_count?: number
  active_wos?: number
  created_at: string
  modified_at: string
}

export type DieStatus = 'design' | 'manufacturing' | 'active' | 'maintenance' | 'retired' | 'scrapped'

export interface DieCreate {
  /**
   * company_id es OPCIONAL: el backend lo resuelve desde el JWT del usuario
   * autenticado (current_user["company_id"]) en routes/dies.py. Si se envía
   * en el body con valor 0 o ausente, CompanyMixin (base_schemas.py:107)
   * lo acepta. Si se envía valor inválido (ej. 0), pydantic ge=1 da 422.
   * Bug fix 2026-05-29: frontend ya no envía company_id.
   */
  company_id?: number
  process_type_id: string
  die_number?: string
  press_line_id?: string
  shut_height_mm?: number
  strip_width_mm?: number
  progression_mm?: number
  num_stages?: number
  status?: DieStatus
  notes?: string
  // V599 Director 2026-05-30: material a estampar condiciona componentes
  stamping_material_id?: string
}

// ---- Componentes ----
export type ComponentCategory = 'punch' | 'die' | 'spring' | 'guide' | 'ejector' | 'cutting_edge' | 'lift_pin' | 'ruler' | 'centerer' | 'holder' | 'intermediate_plate' | 'stripper' | 'other'
export type ComponentStatus = 'in_stock' | 'installed' | 'in_maintenance' | 'in_rework' | 'quality_hold' | 'discarded'

export interface ComponentDef {
  id: string
  die_id: string
  die_number?: string
  position_code: string
  revisión_code: string
  component_category: ComponentCategory
  material_name?: string
  coating_name?: string
  nominal_length_mm?: number
  minimum_safe_length_mm?: number
  grinding_allowance_mm?: number
  unit_cost_eur: number
  min_stock_level: number
  instances_count: number
  smart_code_base?: string
  // Index signature: permite tratar ComponentDef como Record<string, unknown>
  // (p.ej. al pasarlo como payload genérico a mutaciones de actualización).
  [key: string]: unknown
}

export interface ComponentInstance {
  id: string
  component_def_id: string
  barcode_id: string
  manufacturing_batch: string
  smart_code_instance?: string
  status: ComponentStatus
  current_die_id?: string
  current_die_number?: string
  installed_position?: string
  installed_at?: string
  installed_by_name?: string
  current_length_mm?: number
  regrind_count: number
  total_strokes: number
  location_name?: string
  created_at: string
}

// ---- Órdenes de Trabajo ----
export type MaintenanceType = 'preventive' | 'corrective' | 'predictive' | 'inspection'
export type WOStatus = 'draft' | 'pending' | 'assigned' | 'in_progress' | 'on_hold' | 'completed' | 'cancelled'

export interface WorkOrder {
  id: string
  company_id: number
  wo_number: string
  die_id: string
  die_number?: string
  maintenance_type: MaintenanceType
  status: WOStatus
  priority: number
  description: string
  assigned_to?: string
  assigned_to_name?: string
  scheduled_date?: string
  started_at?: string
  completed_at?: string
  root_cause?: string
  resolution?: string
  total_labor_hours: number
  total_parts_cost: number
  total_cost: number
  components_count?: number
  created_at: string
}

export interface WOCreate {
  /** Opcional: backend resuelve desde JWT current_user["company_id"]. */
  company_id?: number
  die_id: string
  maintenance_type: MaintenanceType
  priority?: number
  description: string
  scheduled_date?: string
  assigned_to?: string
}

// ---- Stock ----
export interface StockLevel {
  id: string
  company_id?: number
  component_def_id: string
  position_code?: string
  die_number?: string
  material_name?: string
  location_name?: string
  current_quantity: number
  reserved_quantity: number
  available_quantity: number
  min_stock_level: number
}

export interface StockAlert {
  component_def_id: string
  component_name?: string
  die_number?: string
  current_quantity: number
  min_stock_level: number
  deficit: number
  severity: 'low' | 'medium' | 'high' | 'critical'
}

// ---- Maestros ----
export interface Material { id: string; code: string; name: string; material_group: string }
export interface Coating { id: string; code: string; name: string; coating_type: string }
export interface Supplier { id: string; code: string; name: string; supplier_type: string; is_homologated: boolean }
export interface Location { id: string; company_id: number; code: string; name: string; location_type: string }
export interface ProcessType { id: string; code: string; name: string }
export interface PressLine { id: string; company_id: number; code: string; name: string; tonnage_tons?: number }

// ---- Dashboard ----
export interface DashboardSummary {
  active_dies: number
  open_work_orders: number
  low_stock_alerts: number
  overdue_maintenance: number
}

// ── Concilio: Ordenes de Fabricación (OF) ──
export interface ManufacturingOrder {
  id: string
  company_id: number
  of_number: string
  die_id: string
  die_number?: string
  part_number: string
  batch_size: number
  status: 'draft' | 'active' | 'paused' | 'completed' | 'cancelled'
  priority: number
  planned_start: string | null
  planned_end: string | null
  actual_start: string | null
  actual_end: string | null
  assigned_to: string | null
  assigned_to_name?: string
  press_line_id: string | null
  press_line_name?: string
  estimated_cost: number
  actual_cost: number
  estimated_hours: number
  actual_hours: number
  material_cost: number
  labor_cost: number
  overhead_cost: number
  roi_planned: number
  roi_actual: number
  margin_percentage: number
  quality_score: number | null
  quality_status: 'pending' | 'passed' | 'failed' | 'conditional'
  notes: string | null
  created_at: string
  [key: string]: unknown
}

export interface TimeSession {
  id: string
  of_id: string
  session_type: 'setup' | 'production' | 'idle' | 'breakdown' | 'quality_check' | 'changeover'
  started_at: string
  ended_at: string | null
  duration_minutes: number
  operator_id: string
  operator_name?: string
  notes: string | null
  [key: string]: unknown
}

export interface Incident {
  id: string
  of_id: string
  incident_number?: string
  company_id: number
  incident_type: string
  severity: 'low' | 'medium' | 'high' | 'critical'
  status: 'open' | 'investigating' | 'resolved' | 'closed'
  detected_at: string
  resolved_at: string | null
  detected_by_name?: string
  resolved_by_name?: string
  press_line_id: string | null
  die_id: string | null
  description: string
  root_cause: string | null
  root_cause_category: string | null
  corrective_action: string | null
  preventive_action: string | null
  downtime_minutes: number
  cost_impact: number
  ai_suggested_cause: string | null
  requires_restart_approval: boolean
  restart_approved_by: string | null
  [key: string]: unknown
}

export interface OeeSnapshot {
  id: string
  company_id: number
  press_line_id: string
  press_line_name?: string
  snapshot_date: string
  shift: string
  availability_pct: number
  performance_pct: number
  quality_pct: number
  oee_pct: number
  planned_minutes: number
  run_minutes: number
  setup_minutes: number
  breakdown_minutes: number
  total_parts: number
  good_parts: number
  rejected_parts: number
  [key: string]: unknown
}

export interface MaterialTrace {
  id: string
  component_instance_id: string
  barcode_id?: string
  of_id: string | null
  material_code: string
  material_name?: string
  heat_lot: string
  hardness_hrc: number
  spectrometry_verified: boolean
  thermal_treatment_type: string | null
  thermal_validated: boolean
  [key: string]: unknown
}

export interface IoTStatus {
  press_line_id: string
  press_line_name?: string
  device_id: string
  device_status: string
  last_heartbeat: string
  seconds_since: number
  heartbeat_missing: boolean
  spindle_power_kw: number | null
  vibration_mm_s: number | null
  temperature_c: number | null
  [key: string]: unknown
}

export interface WorkCell {
  id: string
  company_id: number
  cell_code: string
  cell_name: string
  cell_type: string
  max_operators: number
  active_press_lines?: number
  active_operators?: number
  [key: string]: unknown
}

export interface CncProgram {
  id: string
  company_id: number
  program_number: string
  die_id: string
  die_number?: string
  version_id: string
  file_hash_sha256: string | null
  status: 'draft' | 'approved' | 'active' | 'superseded' | 'retired'
  approved_by_name?: string
  machine_type: string
  [key: string]: unknown
}

// ── Badges PGO ──
export interface ReputationBadge {
  id: string
  badge_code: string
  badge_name: string
  description: string
  badge_category: 'generosity' | 'quality' | 'knowledge' | 'reliability' | 'safety' | 'innovation' | 'mentoring'
  award_trigger: 'automatic' | 'manual' | 'peer_vote'
  icon_code: string | null
  points_value: number
}

export interface StaffBadge {
  id: string
  badge_code: string
  badge_name: string
  badge_description: string
  badge_category: string
  icon_code: string | null
  points_value: number
  awarded_at: string
  awarded_by_name: string | null
  award_context: string | null
  related_entity_type: string | null
  related_entity_id: string | null
}

export interface BadgeRanking {
  staff_id: string
  staff_name: string
  company_name: string
  total_badges: number
  total_points: number
}

// ── Onboarding Kits ──
export interface OnboardingKit {
  id: string
  staff_name: string
  employee_code: string
  status: 'pending' | 'preparing' | 'ready' | 'delivered' | 'cancelled'
  target_arrival_date: string
  preparation_deadline: string
  locker_assigned: string | null
  epi_assigned: boolean
  locker_prepared: boolean
  badge_access_ready: boolean
  system_account_ready: boolean
  mentor_assigned: boolean
  mentor_name: string | null
  prepared_at: string | null
  delivered_at: string | null
  [key: string]: unknown
}

// ── Knowledge Transfer ──
export interface KnowledgeTransfer {
  id: string
  departing_name: string
  departing_code: string
  skill_code: string
  skill_name: string
  iluo_level_to_transfer: 'U' | 'O'
  status: 'pending' | 'successor_assigned' | 'in_progress' | 'validated' | 'waived'
  successor_name: string | null
  target_date: string | null
  validated_by_name: string | null
  validated_at: string | null
  waiver_reason: string | null
  waived_by_name: string | null
  notes: string | null
}

// ── Machine ILUO Requirements ──
export interface MachineIluoRequirement {
  id: string
  press_line_name: string
  skill_code: string
  skill_name: string
  required_iluo_level: 'I' | 'L' | 'U' | 'O'
  die_number: string | null
  restriction_reason: string | null
  valid_from: string
  valid_to: string | null
}

// ── IFC (Indice Fatiga Cognitiva) ──
export interface IFCRecord {
  id: string
  staff_id: string
  employee_code: string
  nombre_completo: string
  record_date: string
  shift: string
  cognitive_load: number
  physical_load: number
  hours_worked: number
  consecutive_days: number
  ambient_noise_db: number | null
  ambient_temp_c: number | null
  hydration_level: number | null
  commute_distance_km: number | null
  ifc_score: number
  ifc_risk_level: 'normal' | 'elevated' | 'high' | 'critical'
  sensors_active: number
}

// ── RCA (Root Cause Analysis) ──
export interface RCAAnalysis {
  id: string
  methodology: '5_whys' | 'ishikawa' | 'pareto' | '8d'
  analysis_status: 'draft' | 'in_progress' | 'validated' | 'closed'
  lead_analyst_name: string | null
  validated_by_name: string | null
  validated_at: string | null
  conclusion: string | null
  node_count: number
  root_cause_count: number
  created_at: string
}

export interface RCANode {
  id: string
  parent_node_id: string | null
  node_level: number
  ishikawa_branch: string | null
  description: string
  is_root_cause: boolean
  evidence: string | null
  evidence_type: string | null
  verified_by_name: string | null
  verified_at: string | null
  created_at: string
}

// ── Asset Hierarchy History ──
export interface AssetHistory {
  component_instance_id: string
  barcode_id: string
  position_code: string
  component_category: string
  die_id: string
  die_number: string
  installed_at: string
  removed_at: string | null
  days_in_die: number | null
  strokes_in_die: number | null
  status: string
  company_id: number
}

// ── Compliance RGPD ──
export interface RetentionPolicy {
  policy_code: string
  policy_name: string
  data_category: string
  schema_name: string
  retention_months: number
  legal_basis: string
  action_on_expiry: string
  responsible_role: string
  next_review_date: string | null
  is_active: boolean
}

export interface DataRightRequest {
  id: string
  requester_name: string
  requester_email: string | null
  right_type: 'access' | 'erasure' | 'portability' | 'rectification'
  request_date: string
  response_deadline: string
  status: string
  response_date: string | null
  actions_taken: string | null
  staff_id: string | null
}

export interface ComplianceAudit {
  id: string
  audit_number: string
  audit_type: string
  audit_scope: string
  status: string
  planned_date: string
  actual_date: string | null
  overall_result: string | null
  overall_score: number | null
  total_findings: number
  major_findings: number
  minor_findings: number
}

export interface AuditFinding {
  id: string
  finding_number: string
  finding_type: string
  clause_reference: string | null
  process_area: string | null
  description: string
  root_cause: string | null
  corrective_action: string | null
  status: string
  deadline: string | null
}

// ── Audit Portal ──
export interface AuditPortalAudit extends ComplianceAudit {
  standard_code: string
  standard_name: string
  my_role: string | null
  company_id: number
  duration_days: number | null
  departments_audited: string | null
  observations: number
  report_file_path: string | null
  next_audit_date: string | null
  notes: string | null
}

export interface AuditPortalAuditor {
  id: string
  auditor_type: string
  staff_id: string | null
  external_name: string | null
  external_company: string | null
  external_email: string | null
  certification_number: string | null
  certified_standards: string | null
  certification_expiry: string | null
  is_lead_auditor: boolean
  is_active: boolean
  created_at: string
}

export interface AuditPortalFinding extends AuditFinding {
  evidence: string | null
  preventive_action: string | null
  responsible_id: string | null
  closed_at: string | null
  closed_by: string | null
  ncr_id: string | null
  knowhow_id: string | null
  created_at: string
}

// M143: Compliance Dashboard types
export interface ComplianceStandard {
  standard_id: string
  standard_code: string
  standard_name: string
  version: string
  issuing_body: string
  scope: string
  cert_status: string
  audit_frequency_months: number
  last_certification_date: string | null
  next_certification_date: string | null
  certification_body: string | null
  certificate_number: string | null
  total_clausulas: number
  conformes: number
  no_conformes: number
  parciales: number
  compliance_pct: number
  compliance_status: 'cumple' | 'parcial' | 'no_cumple' | 'sin_datos'
}

export interface ComplianceSummary {
  total_standards: number
  global_pct: number
  total_clausulas: number
  total_conformes: number
  cumple: number
  parcial: number
  no_cumple: number
}

export interface ComplianceClause {
  id: string
  clause_number: string
  clause_title: string
  responsible_role: string
  compliance_level: string
  evidence_description: string
  last_review_date: string | null
}

export interface TisaxControl {
  control_id: string
  module: string
  chapter: string
  requirement: string
  maturity_target: number
  maturity_current: number
  responsible_role: string
  implementation_status: string
}

export interface AuditTeamMember {
  role: string
  auditor_type: string
  staff_id: string | null
  external_name: string | null
  external_company: string | null
  certification_number: string | null
}

export interface ComplianceMatrixEntry {
  clause_number: string
  clause_title: string
  compliance_level: string
  evidence_description: string | null
  responsible_role: string | null
  last_review_date: string | null
}

export interface AuditAccessLogEntry {
  id: string
  timestamp: string
  user_id: string | null
  action: string
  resource: string
  ip_address: string | null
  details: string | null
}

// ── Sustainability / Carbon ──
export interface CarbonMonthlySummary {
  year: number
  month: number
  company_id: number
  total_energy_kwh: number
  total_co2_kg: number
  avg_co2_per_piece: number
  total_strokes: number
  total_good_parts: number
}

export interface CarbonShift {
  shift_id: string
  machine_name: string
  machine_code: string
  shift_date: string
  shift_number: number
  energy_kwh: number
  co2_kg: number
  co2_per_piece_kg: number
  total_strokes: number
  good_parts: number
  oee_pct: number
}

export interface CarbonTarget {
  id: string
  company_id: number
  target_year: number
  target_quarter: number | null
  target_co2_tons: number
  target_kwh: number | null
  target_waste_kg: number | null
  baseline_year: number
  reduction_pct: number
  status: string
}

export interface ConsumptionRecord {
  id: string
  company_id: number
  period_month: string
  factor_name: string
  category: string
  unit: string
  quantity_consumed: number
  co2_kg_calculated: number
  cost_eur: number | null
}

export interface WasteRecord {
  id: string
  company_id: number
  waste_date: string
  waste_type: string
  material_type: string
  weight_kg: number
  destination: string
  recycler_name: string | null
  revenue_eur: number | null
}

// ── I+D+i ──
export interface ResearchProject {
  id: string
  project_code: string
  title: string
  description: string | null
  company_id: number
  rdi_type: 'research' | 'development' | 'innovation'
  trl_current: number
  status: string
  confidentiality: string
  uncertainty_level: string
  customer_involvement: string
  apqp_phase: string | null
  budget_total_eur: number | null
  actual_cost_eur: number
  budget_consumed_pct: number
  proposed_date: string
  start_date: string | null
  target_end_date: string | null
  actual_end_date: string | null
  expected_co2_reduction_pct: number | null
  expected_scrap_reduction_pct: number | null
  sdg_tags: string | null
  created_at: string
}

export interface RdiExperiment {
  id: string
  experiment_code: string
  research_project_id: string
  title: string
  hypothesis: string
  status: string
  hypothesis_confirmed: boolean | null
  repeatability_score: number | null
  repetitions_count: number
  executed_date: string | null
  duration_hours: number | null
  project_code?: string
  project_title?: string
}

export interface StampingTrial {
  id: string
  trial_code: string
  experiment_id: string
  material_grade: string
  material_thickness_mm: number
  result: string
  springback_degrees: number | null
  thinning_max_pct: number | null
  wrinkling_detected: boolean
  cracking_detected: boolean
  surface_quality: string | null
  tonnage_measured_tn: number | null
}

export interface MaterialTrial {
  id: string
  trial_code: string
  experiment_id: string
  material_grade: string
  specimen_type: string | null
  yield_strength_mpa: number | null
  tensile_strength_mpa: number | null
  elongation_pct: number | null
  hardness_hv: number | null
  result: string
}

export interface IntellectualProperty {
  id: string
  ip_code: string
  title: string
  ip_type: string
  status: string
  countries: string | null
  confidentiality: string
  priority_date: string | null
}

export interface TechnologyWatchItem {
  id: string
  watch_code: string
  title: string
  summary: string | null
  domain: string
  relevance: string
  maturity: string
  action_required: string
}

export interface InnovationInitiative {
  id: string
  initiative_code: string
  title: string
  innovation_type: string
  status: string
  impact_area: string
  expected_roi_pct: number | null
  expected_payback_months: number | null
}

export interface RdiPipeline {
  trl_current: number
  trl_label: string
  projects_count: number
  active_count: number
  total_budget_eur: number
  total_actual_eur: number
}

export interface RdiKpis {
  total_projects: number
  active_projects: number
  completed_projects: number
  success_rate_pct: number | null
  avg_time_to_market_days: number | null
  total_budget_eur: number
  total_spent_eur: number
  research_spent_eur: number
  development_spent_eur: number
  innovation_spent_eur: number
  total_ip_assets: number
  granted_patents: number
  active_collaborations: number
}

// ── AI Natural Query ──
export interface NaturalQueryResult {
  question: string
  sql: string
  result: Record<string, unknown>[]
  row_count: number
  execution_ms: number
  model: string
  schemas_used: string[]
}
