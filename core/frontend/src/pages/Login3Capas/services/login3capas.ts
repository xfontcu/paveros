/**
 * services/login3capas.ts - Sprint 3 UI Login3Capas
 *
 * Cliente API tipado para los 4 endpoints del wizard 3 capas:
 *   GET  /api/v1/auth/departments-available?email=...
 *   POST /api/v1/auth/login                       (capa DEPT)
 *   POST /api/v1/auth/escalate-empresa            (capa EMPRESA)
 *   POST /api/v1/auth/escalate-grupo              (capa GRUPO)
 *
 * Importa SOLO desde services/api/core (pre-login chunk, sin barrel api.ts).
 */
import { axiosInstance } from '../../../services/api/core'
import type {
  LoginDeptRequest,
  LoginDeptResponse,
  EscalateEmpresaRequest,
  EscalateEmpresaResponse,
  EscalateGrupoRequest,
  EscalateGrupoResponse,
  DepartmentsAvailableResponse,
} from '../types/login3capas.types'

export const login3capasApi = {
  /**
   * Devuelve los departamentos a los que el usuario (por email) tiene asignacion
   * activa via staff_dept_assignments. Zero-Typing: dropdown obligatorio.
   */
  departmentsAvailable: async (email: string): Promise<DepartmentsAvailableResponse> => {
    const res = await axiosInstance.get<DepartmentsAvailableResponse>(
      '/auth/departments-available',
      { params: { email } },
    )
    return res.data
  },

  /**
   * Paso 1 (obligatorio): login normal. Setea cookie httpOnly + retorna dept_token JWT.
   * Backend ya extiende JWT con department_id + see_demo_data + effective_token_level
   * segun Sprint 2.A.
   */
  loginDept: async (payload: LoginDeptRequest): Promise<LoginDeptResponse> => {
    const res = await axiosInstance.post<LoginDeptResponse>('/auth/login', payload)
    return res.data
  },

  /**
   * Paso 2 (opcional, security_level >= 5): escalada cross-dept misma empresa.
   * Requiere dept_token + TOTP. Token resultante TTL 30 min, NO refrescable.
   */
  escalateEmpresa: async (
    payload: EscalateEmpresaRequest,
  ): Promise<EscalateEmpresaResponse> => {
    const res = await axiosInstance.post<EscalateEmpresaResponse>(
      '/auth/escalate-empresa',
      payload,
    )
    return res.data
  },

  /**
   * Paso 3 (opcional, security_level >= 7 = Director ROL47): escalada cross-empresa.
   * Requiere empresa_token + TOTP + biometric_proof. TTL 30 min, NO refrescable.
   */
  escalateGrupo: async (
    payload: EscalateGrupoRequest,
  ): Promise<EscalateGrupoResponse> => {
    const res = await axiosInstance.post<EscalateGrupoResponse>(
      '/auth/escalate-grupo',
      payload,
    )
    return res.data
  },

  /**
   * Refresh dept_token (TTL 8h). NO disponible para empresa/grupo tokens
   * (que requieren re-escalada explicita).
   */
  refreshDept: async (deptToken: string): Promise<LoginDeptResponse> => {
    const res = await axiosInstance.post<LoginDeptResponse>('/auth/refresh-dept', {
      dept_token: deptToken,
    })
    return res.data
  },
}

export default login3capasApi
