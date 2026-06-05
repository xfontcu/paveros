/**
 * login3capas.types.ts - Sprint 3 UI Login3Capas
 *
 * Tipos TypeScript estrictos para wizard 3 capas:
 *   - DEPT   (paso 1, obligatorio, TTL 8h, sessionStorage)
 *   - EMPRESA (paso 2, opcional, TTL 30 min, memoria React)
 *   - GRUPO  (paso 3, opcional, TTL 30 min + biometric, memoria React)
 *
 * Cumple ADR-043 + Sprint 2.A middleware SESSION_CONTEXT.
 */

/** Pasos del wizard. */
export type LoginStep = 'dept' | 'empresa' | 'grupo' | 'success'

/** Nivel efectivo del token resultante del wizard. */
export type EffectiveTokenLevel = 'DEPT' | 'EMPRESA' | 'GRUPO'

/** Usuario emitido por el backend tras /auth/login. Mismo shape que AuthContext.AuthUser
 *  pero mantenido aparte aqui para no acoplar el wizard al contexto global. */
export interface Login3CapasUser {
  staff_id: string
  email: string
  full_name: string
  company_id: string
  company_name: string
  department_id: string | null
  department_name: string | null
  security_level: number
  see_demo_data: boolean
  language?: string
}

/** Departamento disponible para el email introducido (dropdown Zero-Typing). */
export interface DepartmentOption {
  id: string
  code: string
  name: string
  is_primary: boolean
}

/** Empresa visible al usuario tras autorizarse EMPRESA. */
export interface CompanyOption {
  id: string
  code: string
  name: string
}

// ---------- Payload requests ----------

export interface LoginDeptRequest {
  email: string
  password: string
  department_id: string
}

export interface EscalateEmpresaRequest {
  dept_token: string
  totp_code: string
}

export interface EscalateGrupoRequest {
  empresa_token: string
  totp_code: string
  biometric_proof: BiometricProof
}

/** Salida de BiometricFingerprintInput (WebAuthn assertion serializada). */
export interface BiometricProof {
  /** "webauthn" | "fallback-mock" (cuando hardware no soporta). */
  method: 'webauthn' | 'fallback-mock'
  /** Credential ID base64url. */
  credential_id?: string
  /** Authenticator response serializada. */
  assertion?: {
    clientDataJSON: string
    authenticatorData: string
    signature: string
    userHandle?: string | null
  }
  /** Timestamp de captura (ms epoch). */
  captured_at: number
}

// ---------- Payload responses ----------

export interface LoginDeptResponse {
  dept_token: string
  user: Login3CapasUser
  effective_token_level: 'DEPT'
  /** Segundos hasta expiracion (TTL 8h = 28800). */
  expires_in: number
}

export interface EscalateEmpresaResponse {
  empresa_token: string
  effective_token_level: 'EMPRESA'
  /** Segundos hasta expiracion (TTL 30 min = 1800). */
  expires_in: number
}

export interface EscalateGrupoResponse {
  grupo_token: string
  effective_token_level: 'GRUPO'
  /** Segundos hasta expiracion (TTL 30 min = 1800). */
  expires_in: number
}

export interface DepartmentsAvailableResponse {
  email: string
  departments: DepartmentOption[]
}

// ---------- Estado interno del wizard ----------

export interface Login3CapasState {
  step: LoginStep
  email: string
  password: string
  department_id: string
  deptToken: string | null
  empresaToken: string | null
  grupoToken: string | null
  effective_token_level: EffectiveTokenLevel
  user: Login3CapasUser | null
  /** Empresas disponibles (solo tras EMPRESA / GRUPO). */
  companiesAvailable: CompanyOption[]
  /** Departamentos disponibles para email actual. */
  departmentsAvailable: DepartmentOption[]
  loading: boolean
  error: string | null
}

export const INITIAL_STATE: Login3CapasState = {
  step: 'dept',
  email: '',
  password: '',
  department_id: '',
  deptToken: null,
  empresaToken: null,
  grupoToken: null,
  effective_token_level: 'DEPT',
  user: null,
  companiesAvailable: [],
  departmentsAvailable: [],
  loading: false,
  error: null,
}

/** Threshold security_level para mostrar boton EMPRESA. */
export const SECURITY_LEVEL_EMPRESA = 5

/** Threshold security_level para mostrar boton GRUPO (Director ROL47 = 7). */
export const SECURITY_LEVEL_GRUPO = 7

/** Key en sessionStorage para dept_token (NUNCA localStorage). */
export const DEPT_TOKEN_STORAGE_KEY = 'paver_dept_token'
