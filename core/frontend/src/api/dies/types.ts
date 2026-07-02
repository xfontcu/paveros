/**
 * TypeScript type definitions for the Dies (Troqueles) module.
 * Mirrors Pydantic schemas from backend for 100% type safety.
 *
 * AUTO-GENERATED from backend/app/schemas/dies.py (recommended).
 * Manual maintenance: Keep in sync with backend enums + fields.
 */

// UUID type from standard TypeScript lib (string in v4)
export type UUID = string;

// ============================================================================
// ENUMERATIONS (Mirrored from backend Pydantic)
// ============================================================================

export enum DieStatusEnum {
  ACTIVE = 'active',
  DESIGN = 'design',
  MANUFACTURING = 'manufacturing',
  MAINTENANCE = 'maintenance',
  RETIRED = 'retired',
  SCRAPPED = 'scrapped',
}

export enum DieAttachmentFileTypeEnum {
  PDF = 'pdf',
  DWG = 'dwg',
  DXF = 'dxf',
  JPG = 'jpg',
  JPEG = 'jpeg',
  PNG = 'png',
  STEP = 'step',
  STP = 'stp',
}

// ============================================================================
// COMMON TYPES
// ============================================================================

export interface AuditMixin {
  created_at: ISO8601String;
  created_by?: UUID;
  modified_at?: ISO8601String;
  modified_by?: UUID;
}

export type ISO8601String = string;  // RFC 3339 format

// ============================================================================
// DIES BASE MODELS
// ============================================================================

export interface DieBase {
  process_type_id: UUID;
  press_line_id?: UUID;
  shut_height_mm?: number;  // ge=0
  strip_width_mm?: number;  // ge=0
  progression_mm?: number;  // ge=0
  num_stages?: number;      // ge=1
  status?: DieStatusEnum;
  notes?: string;           // max_length=2000
}

export interface DieCreate extends DieBase {
  company_id: UUID;         // Required (RLS)
  die_number?: string;      // auto-generated if empty, max_length=30
  process_type_id: UUID;    // Required
  press_line_id?: UUID;
  shut_height_mm?: number;
  strip_width_mm?: number;
  progression_mm?: number;
  num_stages?: number;
  status?: DieStatusEnum;
  notes?: string;
}

export interface DieUpdate {
  process_type_id?: UUID;
  press_line_id?: UUID;
  shut_height_mm?: number;
  strip_width_mm?: number;
  progression_mm?: number;
  num_stages?: number;
  status?: DieStatusEnum;
  notes?: string;
}

export interface DieResponse extends AuditMixin {
  id: UUID;
  company_id: number;        // Foreign key to companies
  die_number: string;
  process_type_id?: UUID;
  process_type_name?: string; // Denormalized (JOIN)
  process_type_code?: string;
  press_line_id?: UUID;
  press_line_name?: string;  // Denormalized (JOIN)
  press_line_tonnage_tons?: number;
  status: DieStatusEnum;
  num_stages?: number;
  shut_height_mm?: number;
  strip_width_mm?: number;
  progression_mm?: number;
  current_strokes: number;            // Calculated field
  total_strokes_lifetime: number;
  strokes_since_sharpen?: number;
  sharpen_limit_strokes?: number;
  last_maintenance_date?: ISO8601String;
  next_maintenance_due?: ISO8601String;
  notes?: string;
  is_active: boolean;
  is_demo_data?: boolean;

  // Metadata counts (from subqueries)
  components_count?: number;
  active_work_orders?: number;

  // Optimistic locking
  concurrency_token?: string;
}

export interface DieListItem {
  id: UUID;
  company_id: number;
  die_number: string;
  process_type_name?: string;
  press_line_name?: string;
  status: DieStatusEnum;
  current_strokes: number;
  total_strokes_lifetime: number;
  num_stages?: number;
  last_maintenance_date?: ISO8601String;
  next_maintenance_due?: ISO8601String;
  created_at: ISO8601String;
  modified_at?: ISO8601String;
}

export interface DieListResponse {
  items: DieListItem[];
  total: number;
  page: number;
  page_size: number;
}

export interface DieStatsResponse {
  active_dies: number;
  dies_in_maintenance: number;
  retired_dies: number;
  total_cost: number;              // Sum of cost_per_unit for active dies
}

// ============================================================================
// DIE BOM (BILL OF MATERIALS) MODELS
// ============================================================================

export interface DieBomCreate {
  component_def_id: UUID;
  stage_number?: number;            // default=1, ge=1
  position_in_stage?: string;       // max_length=20
  quantity_required?: number;       // default=1, ge=1
  is_critical?: boolean;            // default=False
  notes?: string;                   // max_length=500
}

export interface DieBomUpdate {
  component_def_id?: UUID;
  stage_number?: number;
  position_in_stage?: string;
  quantity_required?: number;
  is_critical?: boolean;
  notes?: string;
}

export interface DieBomItem extends DieBomCreate {
  id: UUID;
  die_id: UUID;
  created_at: ISO8601String;
  modified_at?: ISO8601String;
}

// ============================================================================
// DIE ATTACHMENTS MODELS
// ============================================================================

export interface DieAttachmentCreate {
  file_type: DieAttachmentFileTypeEnum;
  // File multipart/form-data handled separately
}

export interface DieAttachmentResponse {
  id: UUID;
  die_id: UUID;
  file_path: string;                // Relative path
  file_type: DieAttachmentFileTypeEnum;
  original_filename: string;
  uploaded_by: UUID;                // staff_id
  uploaded_at: ISO8601String;
  is_active: boolean;
}

// ============================================================================
// AUDIT TRAIL MODELS
// ============================================================================

export interface AuditTrailEntry {
  id: UUID;
  entity_type: 'die';              // Enum in backend
  entity_id: UUID;
  action: 'CREATE' | 'UPDATE' | 'DELETE';
  performed_by: UUID;
  performed_by_name?: string;       // Denormalized
  timestamp: ISO8601String;

  // Change tracking
  before?: Record<string, any>;      // Full state before (for DELETE/UPDATE)
  after?: Record<string, any>;       // Full state after (for CREATE/UPDATE)
  fields_changed?: Record<string, { old: any; new: any }>;  // Only changed fields

  // Metadata
  request_id?: string;              // Correlation ID
  ip_address?: string;
  user_agent?: string;
}

export interface AuditTrailResponse {
  entries: AuditTrailEntry[];
  total: number;
  page?: number;
  page_size?: number;
}

// ============================================================================
// PROCESS TYPE & PRESS LINE (Dependencies)
// ============================================================================

export interface ProcessType {
  id: UUID;
  name: string;
  code: string;
  description?: string;
  category?: string;
  is_active: boolean;
}

export interface PressLine {
  id: UUID;
  name: string;
  tonnage_tons: number;
  speed_strokes_per_min?: number;
  is_active: boolean;
}

// ============================================================================
// FORM STATE INTERFACES (Frontend-only)
// ============================================================================

export interface TroquelFormState {
  formData: DieCreate | DieUpdate;
  errors: Record<string, string>;      // Field validation errors
  touched: Record<string, boolean>;    // Touched fields (for error display)
  loading: boolean;
  submitted: boolean;
  etag?: string;                       // Optimistic locking (edit mode)
  validating?: boolean;                // During async validation
}

export interface TroquelDashboardFilters {
  status: DieStatusEnum | 'all';
  dateRange?: { from: Date; to: Date };
  searchQuery: string;
}

export interface TroquelDashboardState {
  dies: DieListItem[];
  loading: boolean;
  error: string | null;
  filters: TroquelDashboardFilters;
  pagination: {
    page: number;
    pageSize: number;
    total: number;
  };
  wearMetrics: Map<UUID, number>;    // die_id -> wear%
  kpis: DieStatsResponse;
}

// ============================================================================
// MATERIAL SELECTOR STATE
// ============================================================================

export interface MaterialOption {
  id: UUID;
  name: string;
  code: string;
  supplier?: {
    id: UUID;
    name: string;
    country?: string;
  };
  category?: string;
}

export interface MaterialSelectorState {
  items: MaterialOption[];
  loading: boolean;
  error: string | null;
  searchQuery: string;
}

// ============================================================================
// VALIDATION RULE DEFINITIONS
// ============================================================================

export interface ValidationRule {
  field: string;
  rule: (value: any, context?: any) => boolean | string | Promise<boolean | string>;  // Returns true/false or error message
  errorMessage: string;  // i18n key or literal message
  level?: 'error' | 'warning' | 'info';
  async?: boolean;       // For async validations (uniqueness, etc.)
  debounceMs?: number;   // For async rules
}

export interface AsyncValidationResult {
  field: string;
  valid: boolean;
  error?: string;
}

// ============================================================================
// API RESPONSE WRAPPERS
// ============================================================================

export interface ApiResponse<T> {
  data: T;
  status: number;
  message?: string;
}

export interface ApiErrorResponse {
  detail: string;
  status: number;
  errors?: Record<string, string[]>;  // Field-level errors
}

export interface PaginatedResponse<T> {
  items: T[];
  total: number;
  page: number;
  page_size: number;
}

// ============================================================================
// STATUS MACHINE TYPE SAFETY
// ============================================================================

export type ValidStatusTransition = Record<
  DieStatusEnum,
  DieStatusEnum[]
>;

export const VALID_DIE_TRANSITIONS: ValidStatusTransition = {
  [DieStatusEnum.DESIGN]: [DieStatusEnum.MANUFACTURING],
  [DieStatusEnum.MANUFACTURING]: [DieStatusEnum.ACTIVE],
  [DieStatusEnum.ACTIVE]: [
    DieStatusEnum.MAINTENANCE,
    DieStatusEnum.RETIRED,
  ],
  [DieStatusEnum.MAINTENANCE]: [DieStatusEnum.ACTIVE, DieStatusEnum.RETIRED],
  [DieStatusEnum.RETIRED]: [DieStatusEnum.SCRAPPED],
  [DieStatusEnum.SCRAPPED]: [],
};

// ============================================================================
// COMPUTED FIELDS / HELPERS
// ============================================================================

export interface DieWithComputedFields extends DieResponse {
  wearPercentage: number;            // (strokes_since_sharpen / sharpen_limit_strokes) * 100
  isMaintenanceDue: boolean;         // next_maintenance_due <= today
  isSharpeningDue: boolean;          // strokes_since_sharpen >= sharpen_limit_strokes
  maintenanceUrgency: 'overdue' | 'upcoming' | 'ok';
  estimatedRemainingLife: number;    // Days until next_maintenance_due
}

// ============================================================================
// HOOK RETURN TYPES (Custom Hooks)
// ============================================================================

export interface UseSparePartsDataResult {
  dies: DieListItem[];
  loading: boolean;
  error: string | null;
  refresh: () => Promise<void>;
  createDie: (data: DieCreate) => Promise<DieResponse>;
  updateDie: (id: UUID, data: DieUpdate) => Promise<DieResponse>;
  deleteDie: (id: UUID) => Promise<void>;
  stats: DieStatsResponse;
}

export interface UseAuditTrailResult {
  entries: AuditTrailEntry[];
  loading: boolean;
  error: string | null;
  filters: {
    actionType: 'all' | 'CREATE' | 'UPDATE' | 'DELETE';
    dateRange?: { from: Date; to: Date };
  };
  setFilters: (filters: Partial<UseAuditTrailResult['filters']>) => void;
  refresh: () => Promise<void>;
}

// ============================================================================
// TYPE GUARDS
// ============================================================================

export const isDieResponse = (obj: any): obj is DieResponse => {
  return (
    obj &&
    typeof obj.id === 'string' &&
    typeof obj.die_number === 'string' &&
    obj.status in DieStatusEnum
  );
};

export const isDieListItem = (obj: any): obj is DieListItem => {
  return (
    obj &&
    typeof obj.id === 'string' &&
    typeof obj.die_number === 'string' &&
    typeof obj.status === 'string'
  );
};

export const isValidStatusTransition = (
  from: DieStatusEnum,
  to: DieStatusEnum
): boolean => {
  return VALID_DIE_TRANSITIONS[from]?.includes(to) ?? false;
};

// ============================================================================
// CONSTANTS
// ============================================================================

export const DIE_NUMBER_PATTERN = /^[MC]-\d{4,5}$/;

export const DIE_FIELD_CONSTRAINTS = {
  die_number: {
    minLength: 6,  // "M-1234"
    maxLength: 7,  // "C-12345"
    pattern: DIE_NUMBER_PATTERN,
  },
  description: {
    maxLength: 500,
  },
  shut_height_mm: {
    min: 10,
    max: 500,
  },
  strip_width_mm: {
    min: 5,
    max: 2000,
  },
  num_stages: {
    min: 1,
    max: 20,
  },
  notes: {
    maxLength: 2000,
  },
  maintenance_interval_days: {
    min: 1,
  },
};

// ============================================================================
// STATUS MACHINE LABELS
// ============================================================================

export const DIE_STATUS_LABELS: Record<DieStatusEnum, string> = {
  [DieStatusEnum.ACTIVE]: 'dies.statusActive',
  [DieStatusEnum.DESIGN]: 'dies.statusDesign',
  [DieStatusEnum.MANUFACTURING]: 'dies.statusManufacturing',
  [DieStatusEnum.MAINTENANCE]: 'dies.statusMaintenance',
  [DieStatusEnum.RETIRED]: 'dies.statusRetired',
  [DieStatusEnum.SCRAPPED]: 'dies.statusScrapped',
};

export const DIE_STATUS_COLORS: Record<DieStatusEnum, string> = {
  [DieStatusEnum.ACTIVE]: 'var(--color-success)',
  [DieStatusEnum.DESIGN]: 'var(--color-info)',
  [DieStatusEnum.MANUFACTURING]: 'var(--color-primary)',
  [DieStatusEnum.MAINTENANCE]: 'var(--color-warning)',
  [DieStatusEnum.RETIRED]: 'var(--color-secondary)',
  [DieStatusEnum.SCRAPPED]: 'var(--color-danger)',
};

// ============================================================================
// ADDITIONAL TYPE EXPORTS (for API compatibility)
// ============================================================================

export type Die = DieResponse;

export interface Product {
  id: UUID;
  name: string;
  code?: string;
  description?: string;
  supplier_id?: UUID;
  is_active: boolean;
}

export interface Component {
  id: UUID;
  component_def_id: UUID;
  die_id: UUID;
  stage_number: number;
  position_in_stage?: string;
  quantity_required: number;
  is_critical: boolean;
  notes?: string;
  created_at?: ISO8601String;
  modified_at?: ISO8601String;
}

export interface DieLifecycleEvent extends AuditTrailEntry {
  id: UUID;
  die_id: UUID;
  entity_type: 'die';
  action: 'CREATE' | 'UPDATE' | 'DELETE';
  performed_by: UUID;
  performed_by_name?: string;
  timestamp: ISO8601String;
  before?: Record<string, any>;
  after?: Record<string, any>;
  request_id?: string;
  ip_address?: string;
  user_agent?: string;
}

export interface DieCheckNumberResponse {
  die_number: string;
  exists: boolean;
  similar_numbers?: string[];
}

export interface DieNextNumberResponse {
  next_number: string;
  prefix: string;
}

// ============================================================================
// EXPORT TYPE ALIASES
// ============================================================================

export type DIE_ID = UUID;
export type COMPANY_ID = UUID;
