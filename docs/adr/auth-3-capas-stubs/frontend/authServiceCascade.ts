/**
 * ADR-043 implementación — Service frontend para auth 3 capas cascade.
 *
 * SKELETON — NO APLICAR. Propuesta para Sprint 3.
 *
 * Todas las requests envían `credentials: 'include'` para que las cookies
 * httpOnly viajen (access_token_dept, access_token_empresa, access_token_grupo).
 * El frontend NO ve ni manipula los tokens directamente.
 */
import api from './api'  // axios instance existente

export type AuthLevel = 'DEPT' | 'EMPRESA' | 'GRUPO'

export interface DeptInfo {
  id: string
  code: string
  name: string
}

export interface CompanyInfo {
  id: string
  code: string
  name: string
}

export interface GroupInfo {
  companies: CompanyInfo[]
}

export interface LoginDeptRequest {
  email: string
  password: string
  department_id?: string
  webauthn_response?: object
}

export interface LoginDeptResponse {
  level: 'DEPT'
  department: DeptInfo
  next_step: string
}

export interface UpgradeEmpresaRequest {
  company_id?: string
}

export interface UpgradeEmpresaResponse {
  level: 'EMPRESA'
  company: CompanyInfo
  can_upgrade_grupo: boolean
  next_step: string | null
}

export interface UpgradeGrupoResponse {
  level: 'GRUPO'
  companies: CompanyInfo[]
}

export interface WhoAmIResponse {
  staff_id: string
  level: AuthLevel
  department: DeptInfo | null
  company: CompanyInfo | null
  group: GroupInfo | null
  tokens: {
    dept: { jti: string; exp: string; valid: boolean } | null
    empresa: { jti: string; exp: string; valid: boolean } | null
    grupo: { jti: string; exp: string; valid: boolean } | null
  }
  permissions: string[]
  role_code: string
}

const BASE = '/auth-cascade'

export const authServiceCascade = {
  /**
   * Capa 1 — login departamental con FIDO2 + sign_count check.
   */
  async loginDept(req: LoginDeptRequest): Promise<LoginDeptResponse> {
    const { data } = await api.post(`${BASE}/login-dept`, req, {
      withCredentials: true,
    })
    return data
  },

  /**
   * Capa 2 — upgrade desde token-dept (cookie) a token-empresa.
   */
  async upgradeEmpresa(req: UpgradeEmpresaRequest): Promise<UpgradeEmpresaResponse> {
    const { data } = await api.post(`${BASE}/upgrade-empresa`, req, {
      withCredentials: true,
    })
    return data
  },

  /**
   * Capa 3 — upgrade desde token-empresa (cookie) a token-grupo.
   * Audit ledger severity=CRITICAL en backend.
   */
  async upgradeGrupo(): Promise<UpgradeGrupoResponse> {
    const { data } = await api.post(`${BASE}/upgrade-grupo`, {}, {
      withCredentials: true,
    })
    return data
  },

  /**
   * Renueva sólo token-dept (y re-cascade empresa+grupo).
   */
  async refreshDept(): Promise<void> {
    await api.post(`${BASE}/refresh-dept`, {}, { withCredentials: true })
  },

  async refreshEmpresa(): Promise<void> {
    await api.post(`${BASE}/refresh-empresa`, {}, { withCredentials: true })
  },

  async refreshGrupo(): Promise<void> {
    await api.post(`${BASE}/refresh-grupo`, {}, { withCredentials: true })
  },

  /**
   * Optimización: renueva las 3 capas en 1 request (evita 3 round-trips cada 8h).
   */
  async refreshAll(): Promise<void> {
    await api.post(`${BASE}/refresh-all`, {}, { withCredentials: true })
  },

  /**
   * Estado actual cascade. Usado por RequireTokenLevel guard + Zustand store.
   */
  async whoami(): Promise<WhoAmIResponse> {
    const { data } = await api.get(`${BASE}/whoami`, { withCredentials: true })
    return data
  },

  /**
   * Borra las 3 cookies access + 3 cookies refresh.
   */
  async logoutAll(): Promise<void> {
    await api.post(`${BASE}/logout-all`, {}, { withCredentials: true })
  },
}

/**
 * Helper: nivel ordinal para comparaciones.
 */
export const AuthLevelOrdinal: Record<AuthLevel, number> = {
  DEPT: 1,
  EMPRESA: 2,
  GRUPO: 3,
}

export function hasMinimumLevel(current: AuthLevel | null, required: AuthLevel): boolean {
  if (!current) return false
  return AuthLevelOrdinal[current] >= AuthLevelOrdinal[required]
}
