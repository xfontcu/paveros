/**
 * API Service - PaverBD
 *
 * Axios configurado con:
 * - withCredentials: true → envía cookie httpOnly con cada petición
 * - Interceptor RESPONSE: dispatch auth:expired en 401 (token expirado/invalido)
 *
 * SEGURIDAD: El JWT NUNCA se Almacéna en localStorage.
 * Se transmite exclusivamente como cookie httpOnly gestionada por el backend.
 */
import axios from 'axios'
import type { DieCreate, WOCreate, StockLevel, StockAlert, DashboardSummary } from './types'
import { installOptimisticLock } from './optimisticLock'
import { logger } from '../utils/logger'

// En dev el proxy de Vite redirige /api/v1 al backend; en Producción nginx hace lo mismo
const API_BASE = import.meta.env.VITE_API_BASE || '/api/v1'

const api = axios.create({
  baseURL: API_BASE,
  headers: { 'Content-Type': 'application/json' },
  withCredentials: true,  // Enviar cookies httpOnly con cada request
  // ADR-011 / sesion 2026-05-20: sin timeout default, una respuesta colgada del
  // Vite proxy (ECONNRESET tras restart backend) dejaba AuthContext en
  // "Verificando sesion..." infinito. 30s es generoso para queries normales;
  // endpoints largos (e.g. AI chat) overridean este timeout (ver llamadas con timeout: 600000 etc.).
  timeout: 30000,
})

// ---- Helper: extraer mensaje de error legible de cualquier error Axios/API ----
// Uso: catch (err) { alert(getErrorMessage(err)) }
export function getErrorMessage(err: unknown, fallback = 'Error inesperado'): string {
  if (!err || typeof err !== 'object') return fallback
  const e = err as { response?: { data?: { detail?: string | { msg: string; loc?: unknown[] }[] }; status?: number }; message?: string }
  const detail = e.response?.data?.detail
  if (typeof detail === 'string') return detail
  if (Array.isArray(detail) && detail.length > 0) {
    // Pydantic v2 validation errors: [{msg, loc, ...}]
    return detail.map(d => {
      const field = Array.isArray(d.loc) ? d.loc.slice(1).join(' > ') : ''
      return field ? `${field}: ${d.msg}` : d.msg
    }).join(' | ')
  }
  if (e.message) return e.message
  return fallback
}

/**
 * Extract an array from an API response that may be:
 *  - a plain array
 *  - an object with { items: T[] }
 *  - an object with a custom key containing T[]
 * Avoids `as any` throughout the codebase.
 */
export function extractItems<T>(
  data: unknown,
  key: string = 'items',
): T[] {
  if (Array.isArray(data)) return data as T[]
  if (data && typeof data === 'object' && key in data) {
    const val = (data as Record<string, unknown>)[key]
    if (Array.isArray(val)) return val as T[]
  }
  return []
}

// ---- Guard: evitar auth:expired mientras se restaura la sesión ----
// AuthContext activa este flag durante restore() para evitar que 401 tempranos
// causen logout antes de que la cookie se haya verificado.
let _authRestoring = true  // true al inicio (antes de que AuthContext monte)
let _auth401Count = 0      // Contador de 401 consecutivos
let _auth401Timer: ReturnType<typeof setTimeout> | null = null

export function setAuthRestoring(v: boolean) {
  _authRestoring = v
  if (!v) _auth401Count = 0
}

// ---- Optimistic locking interceptors (ETag cache + If-Match injection + 409/428) ----
installOptimisticLock(api)

// ---- RESPONSE interceptor: maneja errores y 401 ----
api.interceptors.response.use(
  (r) => {
    // Cualquier respuesta OK resetea el counter y cancela el timer
    _auth401Count = 0
    if (_auth401Timer) { clearTimeout(_auth401Timer); _auth401Timer = null }
    return r
  },
  (err) => {
    const status = err.response?.status
    if (status === 401) {
      // NO disparar auth:expired si:
      // 1. Estamos en la página de login
      // 2. AuthContext aún está restaurando la sesión
      if (!window.location.pathname.includes('/login') && !_authRestoring) {
        _auth401Count++
        // Solo disparar después de 3+ 401s consecutivos con debounce de 2s
        // Esto evita logout por race conditions al navegar rápido por el sidebar
        if (_auth401Count >= 3 && !_auth401Timer) {
          _auth401Timer = setTimeout(() => {
            // Verificar que seguimos con 401s (no se resolvió solo)
            if (_auth401Count >= 3) {
              logger.warn('[API 401] auth:expired dispatched after', _auth401Count, '401s')
              window.dispatchEvent(new Event('auth:expired'))
            }
            _auth401Timer = null
          }, 2000)
        }
      }
    }
    // No loguear 404 (rutas que no existen aún) ni 401 en login
    if (status !== 404 && (status !== 401 || !window.location.pathname.includes('/login'))) {
      logger.error('API Error:', status, err.config?.url, err.response?.data?.detail || err.message)
    }
    return Promise.reject(err)
  }
)

// ---- Troqueles ----
export const dies = {
  list: (params?: Record<string, unknown>) => api.get('/dies/', { params }).then(r => r.data),
  get: (id: string) => api.get(`/dies/${id}`).then(r => r.data),
  create: (data: DieCreate) => api.post('/dies/', data).then(r => r.data),
  update: (id: string, data: Record<string, unknown>) => api.put(`/dies/${id}`, data).then(r => r.data),
  checkNumber: (die_number: string) => api.get('/dies/check-number', { params: { die_number } }).then(r => r.data) as Promise<{ exists: boolean; die_number: string }>,
  nextNumber: (prefix?: string) => api.get('/dies/next-number', { params: { prefix: prefix || 'M' } }).then(r => r.data) as Promise<{ die_number: string }>,
  getProducts: (id: string) => api.get(`/dies/${id}/products`).then(r => r.data),
  addProduct: (id: string, params: { product_id: string; cavities?: number; parts_per_stroke?: number; is_primary?: boolean }) =>
    api.post(`/dies/${id}/products`, null, { params }).then(r => r.data),
  removeProduct: (id: string, mapId: string) => api.delete(`/dies/${id}/products/${mapId}`).then(r => r.data),
  getComponents: (id: string) => api.get(`/dies/${id}/components`).then(r => r.data),
  getBom: (id: string) => api.get(`/dies/${id}/bom`).then(r => r.data),
  getWorkOrders: (id: string) => api.get(`/dies/${id}/work-orders`).then(r => r.data),
  getLifecycle: (id: string) => api.get(`/dies/${id}/lifecycle`).then(r => r.data),
}

// ---- Componentes ----
export const components = {
  list: (params?: Record<string, unknown>) => api.get('/components/', { params }).then(r => r.data),
  get: (id: string) => api.get(`/components/${id}`).then(r => r.data),
  create: (data: Record<string, unknown>) => api.post('/components/', data).then(r => r.data),
  update: (id: string, data: Record<string, unknown>) => api.put(`/components/${id}`, data).then(r => r.data),
  getInstances: (id: string) => api.get(`/components/${id}/instances`).then(r => r.data),
  createInstance: (id: string, data: Record<string, unknown>) => api.post(`/components/${id}/instances`, data).then(r => r.data),
  installInstance: (instanceId: string, dieId: string, position: string) =>
    api.post(`/components/instances/${instanceId}/install`, null, { params: { die_id: dieId, position } }).then(r => r.data),
  removeInstance: (instanceId: string) => api.post(`/components/instances/${instanceId}/remove`).then(r => r.data),
  instanceHistory: (instanceId: string) => api.get(`/components/instances/${instanceId}/history`).then(r => r.data),
  instanceWearHistory: (instanceId: string) => api.get(`/components/instances/${instanceId}/wear-history`).then(r => r.data),
  // Modelos 3D
  list3dModels: (id: string) => api.get(`/components/${id}/3d-models`).then(r => r.data),
  upload3dModel: (id: string, formData: FormData) => api.post(`/components/${id}/3d-models`, formData, { headers: { 'Content-Type': 'multipart/form-data' } }).then(r => r.data),
  delete3dModel: (id: string, modelId: string) => api.delete(`/components/${id}/3d-models/${modelId}`).then(r => r.data),
  setPrimary3dModel: (id: string, modelId: string) => api.put(`/components/${id}/3d-models/${modelId}/set-primary`).then(r => r.data),
  get3dModelDownloadUrl: (id: string, modelId: string) => `/api/v1/components/${id}/3d-models/${modelId}/download`,
}

// ---- Ordenes de Trabajo ----
export const workOrders = {
  list: (params?: Record<string, unknown>) => api.get('/work-orders/', { params }).then(r => r.data),
  get: (id: string) => api.get(`/work-orders/${id}`).then(r => r.data),
  create: (data: WOCreate) => api.post('/work-orders/', data).then(r => r.data),
  iatfCheck: (dieId: string) => api.get(`/work-orders/iatf-check/${dieId}`).then(r => r.data),
  update: (id: string, data: Record<string, unknown>) => api.put(`/work-orders/${id}`, data).then(r => r.data),
  addComponent: (id: string, data: Record<string, unknown>) => api.post(`/work-orders/${id}/components`, data).then(r => r.data),
  listComponents: (id: string) => api.get(`/work-orders/${id}/components`).then(r => r.data),
  // Flujo de estado
  assign: (id: string, data: { assigned_to: string; scheduled_date?: string }) => api.post(`/work-orders/${id}/assign`, data).then(r => r.data),
  start: (id: string) => api.post(`/work-orders/${id}/start`).then(r => r.data),
  hold: (id: string) => api.post(`/work-orders/${id}/hold`).then(r => r.data),
  resume: (id: string) => api.post(`/work-orders/${id}/resume`).then(r => r.data),
  cancel: (id: string, reason: string) => api.post(`/work-orders/${id}/cancel`, { reason }).then(r => r.data),
  complete: (id: string) => api.post(`/work-orders/${id}/complete`).then(r => r.data),
  // Operations CRUD
  listOperations: (woId: string) => api.get(`/work-orders/${woId}/operations`).then(r => r.data),
  createOperation: (woId: string, data: Record<string, unknown>) => api.post(`/work-orders/${woId}/operations`, data).then(r => r.data),
  updateOperation: (woId: string, opId: string, data: Record<string, unknown>) => api.put(`/work-orders/${woId}/operations/${opId}`, data).then(r => r.data),
  deleteOperation: (woId: string, opId: string) => api.delete(`/work-orders/${woId}/operations/${opId}`).then(r => r.data),
  reorderOperations: (woId: string, operations: Array<{ operation_id: string; sequence_order: number }>) =>
    api.put(`/work-orders/${woId}/operations-reorder`, { operations }).then(r => r.data),
  applyTemplate: (woId: string, templateId: string, clearExisting?: boolean) =>
    api.post(`/work-orders/${woId}/apply-template/${templateId}?clear_existing=${clearExisting || false}`).then(r => r.data),
  // Hoja de mantenimiento
  maintenanceSheet: (id: string) => api.get(`/work-orders/${id}/maintenance-sheet`).then(r => r.data),
  availableReplacements: (woId: string, compDefId: string) =>
    api.get(`/work-orders/${woId}/available-replacements/${compDefId}`).then(r => r.data),
  // CAM Programs by die
  listCamPrograms: (dieId: string) => api.get(`/cnc-programs/`, { params: { die_id: dieId } }).then(r => r.data),
}

// ---- Stock ----
export const stock = {
  getLevels: (params?: Record<string, unknown>) => api.get<StockLevel[]>('/stock/levels', { params }).then(r => r.data),
  getAlerts: (companyId?: number) => api.get<StockAlert[]>('/stock/alerts', { params: { company_id: companyId } }).then(r => r.data),
  createMovement: (data: Record<string, unknown>) => api.post('/stock/movements', data).then(r => r.data),
  getMovements: (params?: Record<string, unknown>) => api.get('/stock/movements', { params }).then(r => r.data),
}

// ---- Maestros ----
export const masters = {
  getMaterials: () => api.get('/masters/materials').then(r => r.data),
  getCoatings: () => api.get('/masters/coatings').then(r => r.data),
  getSuppliers: () => api.get('/masters/suppliers').then(r => r.data),
  getLocations: () => api.get('/masters/locations').then(r => r.data),
  getProcessTypes: () => api.get('/masters/process-types').then(r => r.data),
  getPressLines: () => api.get('/masters/press-lines').then(r => r.data),
}

// ---- Dashboard ----
export const dashboard = {
  getSummary: () => api.get<DashboardSummary>('/dashboard/gmao-summary').then(r => r.data),
  getDieStatus: () => api.get('/dashboard/die-status-distribution').then(r => r.data),
  getWoByPriority: () => api.get('/dashboard/wo-by-priority').then(r => r.data),
  getRecentActivity: () => api.get('/dashboard/recent-activity').then(r => r.data),
  getStockAlerts: () => api.get('/dashboard/stock-alerts-summary').then(r => r.data),
  // Fase 4: KPIs avanzados
  getMtbfMttr: (months?: number) => api.get('/dashboard/kpi/mtbf-mttr', { params: { months } }).then(r => r.data),
  getCostTrends: (months?: number) => api.get('/dashboard/kpi/cost-trends', { params: { months } }).then(r => r.data),
  getComponentWear: (dieId?: string) => api.get('/dashboard/kpi/component-wear', { params: { die_id: dieId } }).then(r => r.data),
  getWoFlowStats: (months?: number) => api.get('/dashboard/kpi/wo-flow-stats', { params: { months } }).then(r => r.data),
  getPredictiveAlerts: () => api.get('/dashboard/kpi/predictive-alerts').then(r => r.data),
  getExecutiveSummary: () => api.get('/dashboard/executive-summary').then(r => r.data),
}

// ---- Cúpula Cuántica ----
export const dome = {
  getSystemState: () => api.get('/dome/system-state').then(r => r.data),
  updateSystemState: (data: { state_mode: string; reason: string }) => api.put('/dome/system-state', data).then(r => r.data),
  getRoles: () => api.get('/dome/roles').then(r => r.data),
  getMyPermissions: () => api.get('/dome/my-permissions').then(r => r.data),
  getAuditLedger: (params?: Record<string, unknown>) => api.get('/dome/audit-ledger', { params }).then(r => r.data),
  // Simulación
  createSimulation: (data: { scenario_name: string; description?: string }) => api.post('/dome/simulations', data).then(r => r.data),
  listSimulations: (params?: Record<string, unknown>) => api.get('/dome/simulations', { params }).then(r => r.data),
  getSimulation: (id: string) => api.get(`/dome/simulations/${id}`).then(r => r.data),
  updateSimulationWO: (scenarioId: string, data: Record<string, unknown>) => api.put(`/dome/simulations/${scenarioId}/work-orders`, data).then(r => r.data),
  updateSimulationStock: (scenarioId: string, data: Record<string, unknown>) => api.put(`/dome/simulations/${scenarioId}/stock`, data).then(r => r.data),
  compareSimulation: (id: string) => api.post(`/dome/simulations/${id}/compare`).then(r => r.data),
  closeSimulation: (id: string) => api.put(`/dome/simulations/${id}/close`).then(r => r.data),
  activateSimulation: (id: string) => api.post(`/dome/simulations/${id}/activate`).then(r => r.data),
  deactivateSimulation: (id: string) => api.post(`/dome/simulations/${id}/deactivate`).then(r => r.data),
  deleteSimulation: (id: string) => api.delete(`/dome/simulations/${id}`).then(r => r.data),
  askSimulationAI: (id: string, data: { question: string; context_type?: string }) => api.post(`/dome/simulations/${id}/ask-ai`, data).then(r => r.data),
  getSimulationTemplates: () => api.get('/simulations/templates').then(r => r.data),
  cloneSimulation: (id: string, data: { new_name: string; description?: string }) => api.post(`/dome/simulations/${id}/clone`, data).then(r => r.data),
  getSimulationImpact: (id: string) => api.get(`/dome/simulations/${id}/impact`).then(r => r.data),
  capacitySimulation: (data: { period_months?: number; target_oee?: number; new_dies?: number; new_machines?: number; question?: string }) =>
    api.post('/ai/capacity-simulation', data).then(r => r.data),
  getPortalData: () => api.get('/dome/portal-data').then(r => r.data),
}

// ---- Ordenes de Fabricación (Concilio) ----
export const manufacturingOrders = {
  list: (params?: Record<string, unknown>) => api.get('/manufacturing-orders/', { params }).then(r => r.data),
  get: (id: string) => api.get(`/manufacturing-orders/${id}`).then(r => r.data),
  create: (data: Record<string, unknown>) => api.post('/manufacturing-orders/', data).then(r => r.data),
  update: (id: string, data: Record<string, unknown>) => api.put(`/manufacturing-orders/${id}`, data).then(r => r.data),
  activate: (id: string) => api.post(`/manufacturing-orders/${id}/activate`).then(r => r.data),
  pause: (id: string) => api.post(`/manufacturing-orders/${id}/pause`).then(r => r.data),
  complete: (id: string, data: { quality_score: number }) => api.post(`/manufacturing-orders/${id}/complete`, data).then(r => r.data),
  cancel: (id: string, reason: string) => api.post(`/manufacturing-orders/${id}/cancel`, { reason }).then(r => r.data),
  hermes: (id: string) => api.get(`/manufacturing-orders/${id}/hermes`).then(r => r.data),
  listSessions: (id: string) => api.get(`/manufacturing-orders/${id}/time-sessions`).then(r => r.data),
  startSession: (id: string, data: { session_type: string; notes?: string }) => api.post(`/manufacturing-orders/${id}/time-sessions`, data).then(r => r.data),
  closeSession: (id: string, sessionId: string) => api.put(`/manufacturing-orders/${id}/time-sessions/${sessionId}/close`).then(r => r.data),
  // OF Components
  listComponents: (id: string) => api.get(`/manufacturing-orders/${id}/components`).then(r => r.data),
  addComponent: (id: string, data: Record<string, unknown>) => api.post(`/manufacturing-orders/${id}/components`, data).then(r => r.data),
  updateComponent: (id: string, lineId: string, data: Record<string, unknown>) => api.put(`/manufacturing-orders/${id}/components/${lineId}`, data).then(r => r.data),
  deleteComponent: (id: string, lineId: string) => api.delete(`/manufacturing-orders/${id}/components/${lineId}`).then(r => r.data),
  completeComponent: (id: string, lineId: string, data: Record<string, unknown>) => api.post(`/manufacturing-orders/${id}/components/${lineId}/complete`, data).then(r => r.data),
  // Inspección Dimensional
  getInspection: (ofId: string, lineId: string) => api.get(`/manufacturing-orders/${ofId}/components/${lineId}/inspection`).then(r => r.data),
  createInspection: (ofId: string, lineId: string, data: Record<string, unknown>) => api.post(`/manufacturing-orders/${ofId}/components/${lineId}/inspection`, data).then(r => r.data),
  updateInspection: (ofId: string, lineId: string, reportId: string, data: Record<string, unknown>) => api.put(`/manufacturing-orders/${ofId}/components/${lineId}/inspection/${reportId}`, data).then(r => r.data),
  getMeasurements: (ofId: string, lineId: string, reportId: string) => api.get(`/manufacturing-orders/${ofId}/components/${lineId}/inspection/${reportId}/measurements`).then(r => r.data),
  addMeasurements: (ofId: string, lineId: string, reportId: string, data: Record<string, unknown>) => api.post(`/manufacturing-orders/${ofId}/components/${lineId}/inspection/${reportId}/measurements`, data).then(r => r.data),
  updateMeasurement: (ofId: string, lineId: string, reportId: string, measId: string, data: Record<string, unknown>) => api.put(`/manufacturing-orders/${ofId}/components/${lineId}/inspection/${reportId}/measurements/${measId}`, data).then(r => r.data),
  // Pre-Production Gate (Mig 29)
  preproductionCheck: (ofId: string) => api.post(`/manufacturing-orders/${ofId}/preproduction-check`).then(r => r.data),
}

// ---- Incidencias ACR ----
export const incidents = {
  list: (params?: Record<string, unknown>) => api.get('/incidents/', { params }).then(r => r.data),
  get: (id: string) => api.get(`/incidents/${id}`).then(r => r.data),
  create: (data: Record<string, unknown>) => api.post('/incidents/', data).then(r => r.data),
  update: (id: string, data: Record<string, unknown>) => api.put(`/incidents/${id}`, data).then(r => r.data),
  resolve: (id: string, data: Record<string, unknown>) => api.post(`/incidents/${id}/resolve`, data).then(r => r.data),
  close: (id: string) => api.post(`/incidents/${id}/close`).then(r => r.data),
  approveRestart: (id: string) => api.post(`/incidents/${id}/approve-restart`).then(r => r.data),
  stats: (params?: Record<string, unknown>) => api.get('/incidents/stats', { params }).then(r => r.data),
  // RCA
  listRCA: (id: string) => api.get(`/incidents/${id}/rca`).then(r => r.data),
  createRCA: (id: string, data: Record<string, unknown>) => api.post(`/incidents/${id}/rca`, data).then(r => r.data),
  updateRCA: (rcaId: string, data: Record<string, unknown>) => api.put(`/incidents/rca/${rcaId}`, data).then(r => r.data),
  validateRCA: (rcaId: string) => api.post(`/incidents/rca/${rcaId}/validate`).then(r => r.data),
  listRCANodes: (rcaId: string) => api.get(`/incidents/rca/${rcaId}/nodes`).then(r => r.data),
  createRCANode: (rcaId: string, data: Record<string, unknown>) => api.post(`/incidents/rca/${rcaId}/nodes`, data).then(r => r.data),
  updateRCANode: (nodeId: string, data: Record<string, unknown>) => api.put(`/incidents/rca/nodes/${nodeId}`, data).then(r => r.data),
}

// ---- OEE ----
export const oee = {
  snapshots: (params?: Record<string, unknown>) => api.get('/oee/snapshots', { params }).then(r => r.data),
  createSnapshot: (data: Record<string, unknown>) => api.post('/oee/snapshots', data).then(r => r.data),
  getSnapshot: (id: string) => api.get(`/oee/snapshots/${id}`).then(r => r.data),
  byPressLine: (params?: Record<string, unknown>) => api.get('/oee/by-press-line', { params }).then(r => r.data),
  trends: (params?: Record<string, unknown>) => api.get('/oee/trends', { params }).then(r => r.data),
  calculateFromSessions: (data: Record<string, unknown>) => api.post('/oee/calculate-from-sessions', data).then(r => r.data),
}

// ---- Trazabilidad ----
export const traceability = {
  list: (params?: Record<string, unknown>) => api.get('/traceability/', { params }).then(r => r.data),
  get: (id: string) => api.get(`/traceability/${id}`).then(r => r.data),
  create: (data: Record<string, unknown>) => api.post('/traceability/', data).then(r => r.data),
  recordSpectrometry: (id: string, data: Record<string, unknown>) => api.put(`/traceability/${id}/spectrometry`, data).then(r => r.data),
  recordThermal: (id: string, data: Record<string, unknown>) => api.put(`/traceability/${id}/thermal`, data).then(r => r.data),
  validate: (instanceId: string) => api.get(`/traceability/validate/${instanceId}`).then(r => r.data),
}

// ---- IoT ----
export const iot = {
  status: () => api.get('/iot/status').then(r => r.data),
  statusByLine: (pressLineId: string, params?: Record<string, unknown>) => api.get(`/iot/status/${pressLineId}`, { params }).then(r => r.data),
  anomalies: (params?: Record<string, unknown>) => api.get('/iot/anomalies', { params }).then(r => r.data),
  heartbeatGaps: (params?: Record<string, unknown>) => api.get('/iot/heartbeat-gaps', { params }).then(r => r.data),
}

// ---- Células de Trabajo ----
export const workCells = {
  list: () => api.get('/work-cells/').then(r => r.data),
  get: (id: string) => api.get(`/work-cells/${id}`).then(r => r.data),
  create: (data: Record<string, unknown>) => api.post('/work-cells/', data).then(r => r.data),
  update: (id: string, data: Record<string, unknown>) => api.put(`/work-cells/${id}`, data).then(r => r.data),
  assign: (id: string, data: Record<string, unknown>) => api.post(`/work-cells/${id}/assign`, data).then(r => r.data),
  release: (cellId: string, assignmentId: string) => api.post(`/work-cells/${cellId}/release/${assignmentId}`).then(r => r.data),
  saturation: (id: string) => api.get(`/work-cells/${id}/saturation`).then(r => r.data),
  operatorWorkload: (operatorId: string) => api.get(`/work-cells/operator/${operatorId}/workload`).then(r => r.data),
}

// ---- Programas CNC ----
export const cncPrograms = {
  list: (params?: Record<string, unknown>) => api.get('/cnc-programs/', { params }).then(r => r.data),
  get: (id: string) => api.get(`/cnc-programs/${id}`).then(r => r.data),
  create: (data: Record<string, unknown>) => api.post('/cnc-programs/', data).then(r => r.data),
  update: (id: string, data: Record<string, unknown>) => api.put(`/cnc-programs/${id}`, data).then(r => r.data),
  approve: (id: string, data: { approval_method: string }) => api.post(`/cnc-programs/${id}/approve`, data).then(r => r.data),
  activate: (id: string) => api.post(`/cnc-programs/${id}/activate`).then(r => r.data),
  retire: (id: string) => api.post(`/cnc-programs/${id}/retire`).then(r => r.data),
  validate: (id: string) => api.get(`/cnc-programs/${id}/validate`).then(r => r.data),
}

// ---- Emergencia ----
export const emergency = {
  generateCode: (data: { authorized_for: string; reason: string }) => api.post('/emergency/generate-code', data).then(r => r.data),
  useCode: (data: { code: string; reason: string }) => api.post('/emergency/use-code', data).then(r => r.data),
  audit: () => api.get('/emergency/audit').then(r => r.data),
  active: () => api.get('/emergency/active').then(r => r.data),
}

// ---- Busqueda global ----
export const search = {
  global: (q: string) => api.get('/dashboard/search', { params: { q } }).then(r => r.data),
}

// ---- Exports adicionales ----
export const exports = {
  pdfKpi: (months: number) => api.get(`/exports/pdf/kpi-report`, { params: { months }, responseType: 'blob' }),
  excelKpi: (months: number) => api.get(`/exports/excel/kpi-report`, { params: { months }, responseType: 'blob' }),
  excelDies: () => api.get('/exports/excel/dies', { responseType: 'blob' }),
  excelWorkOrders: (months?: number) => api.get('/exports/excel/work-orders', { params: { months }, responseType: 'blob' }),
  excelStock: () => api.get('/exports/excel/stock', { responseType: 'blob' }),
}

// ---- Auth ----
export const auth = {
  changePassword: (data: { current_password: string; new_password: string }) =>
    api.post('/auth/change-password', data).then(r => r.data),
}

// ---- Usuarios ----
export const users = {
  list: (params?: Record<string, unknown>) => api.get('/users/', { params }).then(r => r.data),
  get: (id: string) => api.get(`/users/${id}`).then(r => r.data),
  create: (data: Record<string, unknown>) => api.post('/users/', data).then(r => r.data),
  update: (id: string, data: Record<string, unknown>) => api.put(`/users/${id}`, data).then(r => r.data),
  deactivate: (id: string) => api.put(`/users/${id}/deactivate`).then(r => r.data),
  activate: (id: string) => api.put(`/users/${id}/activate`).then(r => r.data),
  assignRole: (staffId: string, roleId: string) => api.put(`/users/${staffId}/assign-role`, { role_id: roleId }).then(r => r.data),
}

// ---- Bulk Operations ----
export const bulk = {
  grind: (data: { instances: { instance_id: string; amount_mm: number }[] }) =>
    api.post('/bulk/grind', data).then(r => r.data),
  stockMovements: (data: { movement_type: string; movements: Record<string, unknown>[] }) =>
    api.post('/bulk/stock-movements', data).then(r => r.data),
  closeWorkOrders: (data: { work_order_ids: string[]; labor_hours?: number }) =>
    api.post('/bulk/close-work-orders', data).then(r => r.data),
  discardInstances: (data: { instance_ids: string[]; reason?: string }) =>
    api.post('/bulk/discard-instances', data).then(r => r.data),
}

// ---- Fases de Fabricación ----
export const phases = {
  listTypes: () => api.get('/phases/types').then(r => r.data),
  createType: (data: Record<string, unknown>) => api.post('/phases/types', data).then(r => r.data),
  updateType: (id: string, data: Record<string, unknown>) => api.put(`/phases/types/${id}`, data).then(r => r.data),
  deleteType: (id: string) => api.delete(`/phases/types/${id}`).then(r => r.data),
  // Component phase templates
  listTemplates: (componentId: string) => api.get(`/components/${componentId}/phases`).then(r => r.data),
  addTemplate: (componentId: string, data: Record<string, unknown>) =>
    api.post(`/components/${componentId}/phases`, data).then(r => r.data),
  updateTemplate: (componentId: string, templateId: string, data: Record<string, unknown>) =>
    api.put(`/components/${componentId}/phases/${templateId}`, data).then(r => r.data),
  deleteTemplate: (componentId: string, templateId: string) =>
    api.delete(`/components/${componentId}/phases/${templateId}`).then(r => r.data),
  reorderTemplates: (componentId: string, items: { id: string; sequence_order: number }[]) =>
    api.post(`/components/${componentId}/phases/reorder`, items).then(r => r.data),
  getAverages: (componentId: string) =>
    api.get(`/components/${componentId}/phases/averages`).then(r => r.data),
  // OF component phases
  listOFPhases: (ofId: string, lineId: string) =>
    api.get(`/manufacturing-orders/${ofId}/components/${lineId}/phases`).then(r => r.data),
  updateOFPhase: (ofId: string, lineId: string, phaseId: string, data: Record<string, unknown>) =>
    api.put(`/manufacturing-orders/${ofId}/components/${lineId}/phases/${phaseId}`, data).then(r => r.data),
  startPhase: (ofId: string, lineId: string, phaseId: string) =>
    api.post(`/manufacturing-orders/${ofId}/components/${lineId}/phases/${phaseId}/start`).then(r => r.data),
  completePhase: (ofId: string, lineId: string, phaseId: string, data: { actual_minutes: number; notes?: string }) =>
    api.post(`/manufacturing-orders/${ofId}/components/${lineId}/phases/${phaseId}/complete`, data).then(r => r.data),
  skipPhase: (ofId: string, lineId: string, phaseId: string) =>
    api.post(`/manufacturing-orders/${ofId}/components/${lineId}/phases/${phaseId}/skip`).then(r => r.data),
  // Fichaje corrido (Migración 14 + 22)
  checkin: (ofId: string, lineId: string, phaseId: string, data?: { is_training_session?: boolean }) =>
    api.post(`/manufacturing-orders/${ofId}/components/${lineId}/phases/${phaseId}/checkin`, data ?? {}).then(r => r.data),
  checkout: (ofId: string, lineId: string, phaseId: string, data: {
    phase_completed: boolean
    notes?: string
    checkout_reason?: string  // normal | end_of_shift | maintenance_pause | machine_issue | other
  }) =>
    api.post(`/manufacturing-orders/${ofId}/components/${lineId}/phases/${phaseId}/checkout`, data).then(r => r.data),
  listTimeLogs: (ofId: string, lineId: string, phaseId: string) =>
    api.get(`/manufacturing-orders/${ofId}/components/${lineId}/phases/${phaseId}/time-logs`).then(r => r.data),
  // Consumibles
  listConsumables: (ofId: string, lineId: string, phaseId: string) =>
    api.get(`/manufacturing-orders/${ofId}/components/${lineId}/phases/${phaseId}/consumables`).then(r => r.data),
  addConsumable: (ofId: string, lineId: string, phaseId: string, data: { description: string; quantity: number; unit_cost_eur: number }) =>
    api.post(`/manufacturing-orders/${ofId}/components/${lineId}/phases/${phaseId}/consumables`, data).then(r => r.data),
  updateConsumable: (ofId: string, lineId: string, phaseId: string, consumableId: string, data: Record<string, unknown>) =>
    api.put(`/manufacturing-orders/${ofId}/components/${lineId}/phases/${phaseId}/consumables/${consumableId}`, data).then(r => r.data),
  deleteConsumable: (ofId: string, lineId: string, phaseId: string, consumableId: string) =>
    api.delete(`/manufacturing-orders/${ofId}/components/${lineId}/phases/${phaseId}/consumables/${consumableId}`).then(r => r.data),
  // Desglose de costes OF
  costBreakdown: (ofId: string) =>
    api.get(`/manufacturing-orders/${ofId}/cost-breakdown`).then(r => r.data),
}

// ---- Gestión Documental ----
export const documents = {
  list: (params?: Record<string, unknown>) => api.get('/documents', { params }).then(r => r.data),
  get: (id: string) => api.get(`/documents/${id}`).then(r => r.data),
  upload: (formData: FormData) =>
    api.post('/documents/upload', formData, { headers: { 'Content-Type': 'multipart/form-data' } }).then(r => r.data),
  update: (id: string, data: Record<string, unknown>) => api.put(`/documents/${id}`, data).then(r => r.data),
  delete: (id: string) => api.delete(`/documents/${id}`).then(r => r.data),
  download: (id: string) => `/api/v1/documents/${id}/download`,
  uploadNewVersion: (id: string, formData: FormData) =>
    api.post(`/documents/${id}/new-version`, formData, { headers: { 'Content-Type': 'multipart/form-data' } }).then(r => r.data),
  versions: (id: string) => api.get(`/documents/${id}/versions`).then(r => r.data),
}

// ---- RRHH Badges ----
export const rrhhBadges = {
  catalog: () => api.get('/rrhh/badges/catalog').then(r => r.data),
  createBadge: (data: Record<string, unknown>) => api.post('/rrhh/badges/catalog', data).then(r => r.data),
  staffBadges: (staffId: string) => api.get(`/rrhh/badges/staff/${staffId}`).then(r => r.data),
  award: (data: Record<string, unknown>) => api.post('/rrhh/badges/award', data).then(r => r.data),
  ranking: () => api.get('/rrhh/badges/ranking').then(r => r.data),
}

// ---- RRHH Onboarding ----
export const rrhhOnboarding = {
  list: (params?: Record<string, unknown>) => api.get('/rrhh/onboarding', { params }).then(r => r.data),
  get: (staffId: string) => api.get(`/rrhh/onboarding/${staffId}`).then(r => r.data),
  create: (data: Record<string, unknown>) => api.post('/rrhh/onboarding', data).then(r => r.data),
  update: (id: string, data: Record<string, unknown>) => api.put(`/rrhh/onboarding/${id}`, data).then(r => r.data),
  deliver: (id: string) => api.post(`/rrhh/onboarding/${id}/deliver`).then(r => r.data),
}

// ---- RRHH Knowledge Transfer ----
export const rrhhKT = {
  list: (params?: Record<string, unknown>) => api.get('/rrhh/knowledge-transfer', { params }).then(r => r.data),
  getByStaff: (staffId: string) => api.get(`/rrhh/knowledge-transfer/${staffId}`).then(r => r.data),
  create: (data: Record<string, unknown>) => api.post('/rrhh/knowledge-transfer', data).then(r => r.data),
  update: (id: string, data: Record<string, unknown>) => api.put(`/rrhh/knowledge-transfer/${id}`, data).then(r => r.data),
  validate: (id: string) => api.post(`/rrhh/knowledge-transfer/${id}/validate`).then(r => r.data),
  waive: (id: string, reason: string) => api.post(`/rrhh/knowledge-transfer/${id}/waive`, null, { params: { reason } }).then(r => r.data),
}

// ---- RRHH Machine ILUO ----
export const rrhhMachineIluo = {
  list: () => api.get('/rrhh/machine-iluo').then(r => r.data),
  create: (data: Record<string, unknown>) => api.post('/rrhh/machine-iluo', data).then(r => r.data),
  update: (id: string, data: Record<string, unknown>) => api.put(`/rrhh/machine-iluo/${id}`, data).then(r => r.data),
}

// ---- RRHH IFC ----
export const rrhhIFC = {
  list: (days?: number) => api.get('/rrhh/ifc', { params: { days } }).then(r => r.data),
  byStaff: (staffId: string, days?: number) => api.get(`/rrhh/ifc/${staffId}`, { params: { days } }).then(r => r.data),
  alerts: () => api.get('/rrhh/ifc/alerts').then(r => r.data),
}

// ---- RRHH Fatigue Realtime (Mig 28) ----
export const rrhhFatigue = {
  realtime: (staffId: string) => api.get(`/rrhh/staff/${staffId}/fatigue-realtime`).then(r => r.data),
  realtimeAll: (riskLevel?: string) =>
    api.get('/rrhh/fatigue-realtime', { params: riskLevel ? { risk_level: riskLevel } : {} }).then(r => r.data),
  create: (data: Record<string, unknown>) => api.post('/rrhh/fatigue', data).then(r => r.data),
}

// ---- Auth Biometric (Mig 28) ----
export const authBiometric = {
  checkin: (data: { biometric_hash: string; biometric_type: string }) =>
    api.post('/auth/biometric-checkin', data).then(r => r.data),
}

// ---- Visual Management — LED Balizas (Sprint 2 / V246, V254) ----
export const visualManagement = {
  /** Lista dispositivos LED, filtrando opcionalmente por machine_id y company_id. */
  getLEDDevices: (filter?: { machine_id?: string; company_id?: string }) =>
    api.get('/visual/led-devices', { params: filter }).then(r => r.data),

  /** Estado actual (color, patrón, ack) de una baliza. */
  getLEDStates: (deviceId: string) =>
    api.get(`/visual/led-states/${deviceId}`).then(r => r.data),

  /** Publica un comando de color/patrón a una baliza. */
  publishLEDCommand: (params: {
    device_id: string
    color: string
    pattern?: string
    duration_ms?: number
  }) => api.post('/visual/led-command', params).then(r => r.data),

  /** Vista consolidada v_visual_status. */
  getVisualStatus: (companyId?: string) =>
    api.get('/visual/visual-status', { params: companyId ? { company_id: companyId } : {} }).then(r => r.data),
}

// ---- PLC & Edge AI (Sprint 2 / V252) ----
export const plc = {
  /** Solicita autorización de arranque de prensa (Triple Check). */
  armRequest: (params: {
    machine_id: string
    entity_type: string
    entity_id: string
  }) => api.post('/plc/arm-request', params).then(r => r.data),

  /** Registra un evento Edge AI de parada/anomalía. */
  edgeAIEvent: (params: {
    machine_id: string
    anomaly_type: string
    score: number
    decision: string
    latency_ms: number
    payload?: unknown
  }) => api.post('/plc/edge-ai-event', params).then(r => r.data),

  /** Obtiene los últimos eventos Edge AI de una máquina. */
  getEdgeAIEvents: (machineId?: string, days = 1) =>
    api.get('/plc/edge-ai-events', {
      params: { ...(machineId ? { machine_id: machineId } : {}), days },
    }).then(r => r.data),
}

// ---- RRHH GCT ----
export const rrhhGct = {
  cet: () => api.get('/rrhh/gct/cet').then(r => r.data),
  updateFormacion: (gctId: string, coste: number) =>
    api.patch(`/rrhh/gct/personal/${gctId}`, { coste_formacion_anual: coste }).then(r => r.data),
}

// ---- RRHH ILUO Qualifications (Mig 27) ----
export const rrhhIluoQualifications = {
  list: (staffId: string) => api.get(`/rrhh/staff/${staffId}/iluo-qualifications`).then(r => r.data),
  upsert: (staffId: string, data: Record<string, unknown>) =>
    api.post(`/rrhh/staff/${staffId}/iluo-qualifications`, data).then(r => r.data),
  delete: (staffId: string, phaseTypeId: string) =>
    api.delete(`/rrhh/staff/${staffId}/iluo-qualifications/${phaseTypeId}`).then(r => r.data),
}

// ---- RRHH Onboarding Tasks (Mig 27) ----
export const rrhhOnboardingTasks = {
  get: (staffId: string) => api.get(`/rrhh/staff/${staffId}/onboarding`).then(r => r.data),
  complete: (staffId: string, taskType: string, notes?: string) =>
    api.post(`/rrhh/staff/${staffId}/onboarding/${taskType}/complete`, {}, { params: notes ? { notes } : {} }).then(r => r.data),
}

// ---- RRHH Staff Assignments (Mig 27) ----
export const rrhhStaffAssignments = {
  list: (params?: Record<string, unknown>) => api.get('/rrhh/staff-assignments', { params }).then(r => r.data),
  create: (data: Record<string, unknown>) => api.post('/rrhh/staff-assignments', data).then(r => r.data),
  end: (id: string, endDate?: string) =>
    api.put(`/rrhh/staff-assignments/${id}/end`, {}, { params: endDate ? { end_date: endDate } : {} }).then(r => r.data),
  deactivate: (id: string) => api.put(`/rrhh/staff-assignments/${id}/deactivate`).then(r => r.data),
}

// ---- History & Time-Travel ----
export const history = {
  timeTravel: (table: string, date: string) => api.get(`/history/${table}/at`, { params: { date } }).then(r => r.data),
  changes: (table: string, id: string) => api.get(`/history/${table}/changes`, { params: { id } }).then(r => r.data),
  assetHierarchy: (params?: Record<string, unknown>) => api.get('/history/asset-hierarchy', { params }).then(r => r.data),
  componentHistory: (instanceId: string) => api.get(`/history/asset-hierarchy/${instanceId}`).then(r => r.data),
}

// ---- Parque de Maquinaria ----
export const machines = {
  list: (params?: Record<string, unknown>) => api.get('/machines/', { params }).then(r => r.data),
  get: (id: string) => api.get(`/machines/${id}`).then(r => r.data),
  create: (data: Record<string, unknown>) => api.post('/machines/', data).then(r => r.data),
  update: (id: string, data: Record<string, unknown>) => api.put(`/machines/${id}`, data).then(r => r.data),
  delete: (id: string) => api.delete(`/machines/${id}`).then(r => r.data),
  // Fases asignadas
  listPhases: (id: string) => api.get(`/machines/${id}/phases`).then(r => r.data),
  assignPhase: (id: string, data: Record<string, unknown>) => api.post(`/machines/${id}/phases`, data).then(r => r.data),
  unassignPhase: (id: string, phaseTypeId: string) => api.delete(`/machines/${id}/phases/${phaseTypeId}`).then(r => r.data),
  // Mantenimiento
  listMaintenance: (id: string) => api.get(`/machines/${id}/maintenance`).then(r => r.data),
  createMaintenance: (id: string, data: Record<string, unknown>) => api.post(`/machines/${id}/maintenance`, data).then(r => r.data),
  // Calibraciónes
  listCalibrations: (id: string) => api.get(`/machines/${id}/calibrations`).then(r => r.data),
  createCalibration: (id: string, data: Record<string, unknown>) => api.post(`/machines/${id}/calibrations`, data).then(r => r.data),
  // Utilidades
  categories: () => api.get('/machines/categories/list').then(r => r.data),
  alerts: () => api.get('/machines/alerts/dashboard').then(r => r.data),
  // Lookup: empresas y departamentos
  lookupCompanies: () => api.get('/machines/lookup/companies').then(r => r.data),
  lookupDepartments: (companyId?: number) =>
    api.get('/machines/lookup/departments', { params: companyId ? { company_id: companyId } : {} }).then(r => r.data),
  // Especificaciónes tecnicas por categoria (Migracion 046)
  specCategories: () => api.get('/machines/specs/categories').then(r => r.data),
  specFields: (category: string) => api.get(`/machines/specs/fields/${category}`).then(r => r.data),
  specCompleteness: () => api.get('/machines/specs/completeness').then(r => r.data),
  getSpecs: (id: string) => api.get(`/machines/${id}/specs`).then(r => r.data),
  updateSpecs: (id: string, specs: { field_name: string; field_value: string }[]) =>
    api.put(`/machines/${id}/specs`, specs).then(r => r.data),
}

// ---- MTM Standard Times (Migración 23) ----
export const mtm = {
  list: (params?: Record<string, unknown>) => api.get('/mtm-standards', { params }).then(r => r.data),
  create: (data: Record<string, unknown>) => api.post('/mtm-standards', data).then(r => r.data),
  update: (id: string, data: Record<string, unknown>) => api.put(`/mtm-standards/${id}`, data).then(r => r.data),
  delete: (id: string) => api.delete(`/mtm-standards/${id}`).then(r => r.data),
  compare: (phaseId: string, complexity?: string) =>
    api.get(`/mtm-standards/compare/${phaseId}`, { params: { complexity } }).then(r => r.data),
}

// ---- Quality Flags (Migración 23) ----
export const qualityFlags = {
  list: (params?: Record<string, unknown>) => api.get('/quality-flags', { params }).then(r => r.data),
  dashboard: () => api.get('/quality-flags/dashboard').then(r => r.data),
  acknowledge: (flagId: string) => api.post(`/quality-flags/${flagId}/acknowledge`).then(r => r.data),
  byOF: (ofId: string) => api.get(`/manufacturing-orders/${ofId}/quality-flags`).then(r => r.data),
}

// ---- Telemetría IoT + Machine OEE (Migración 23) ----
export const telemetry = {
  dashboard: (params?: Record<string, unknown>) => api.get('/telemetry/dashboard', { params }).then(r => r.data),
  machineHeartbeats: (machineId: string, params?: { limit?: number; hours?: number }) =>
    api.get(`/machines/${machineId}/telemetry`, { params }).then(r => r.data),
  machineLatest: (machineId: string) =>
    api.get(`/machines/${machineId}/telemetry/latest`).then(r => r.data),
  machineSignals: (machineId: string, params?: { signal_type?: string; hours?: number; limit?: number }) =>
    api.get(`/machines/${machineId}/signals`, { params }).then(r => r.data),
  machineOEE: (machineId: string, params?: { start_date?: string; end_date?: string; limit?: number }) =>
    api.get(`/machines/${machineId}/oee`, { params }).then(r => r.data),
  createOEE: (machineId: string, data: Record<string, unknown>) =>
    api.post(`/machines/${machineId}/oee`, data).then(r => r.data),

  // ── Mig 30: Nexus Box + Telemetry Aggregation ──
  oeeDashboard: (params?: { shift_date?: string }) =>
    api.get('/telemetry/oee-dashboard', { params }).then(r => r.data),
  oeeShifts: (params?: { machine_id?: string; start_date?: string; end_date?: string; limit?: number }) =>
    api.get('/telemetry/oee-shifts', { params }).then(r => r.data),
  dailySummaries: (params?: { machine_id?: string; start_date?: string; end_date?: string; limit?: number }) =>
    api.get('/telemetry/daily-summaries', { params }).then(r => r.data),
  pressConfigs: () =>
    api.get('/telemetry/press-configs').then(r => r.data),
  updatePressConfig: (configId: string, params: Record<string, unknown>) =>
    api.put(`/telemetry/press-configs/${configId}`, null, { params }).then(r => r.data),
  nexusHealth: () =>
    api.get('/telemetry/nexus-health').then(r => r.data),

  // ── Token management (L5 only) ──
  tokens: () => api.get('/telemetry/tokens').then(r => r.data),
  createToken: (data: { token_name: string; service_name?: string; expires_days?: number; company_id?: number | null }) =>
    api.post('/telemetry/tokens', data).then(r => r.data),
  revokeToken: (tokenId: string) =>
    api.delete(`/telemetry/tokens/${tokenId}`).then(r => r.data),
  rotateToken: (data: { old_token_id: string; new_token_name?: string; expires_days?: number }) =>
    api.post('/telemetry/tokens/rotate', data).then(r => r.data),
}

// ---- Productos / Ingeniería (Mig 33) ----
export const customers = {
  list: (params?: Record<string, unknown>) => api.get('/products/customers', { params }).then(r => r.data),
  get: (id: string) => api.get(`/products/customers/${id}`).then(r => r.data),
  create: (data: Record<string, unknown>) => api.post('/products/customers', data).then(r => r.data),
  update: (id: string, data: Record<string, unknown>) => api.put(`/products/customers/${id}`, data).then(r => r.data),
  delete: (id: string) => api.delete(`/products/customers/${id}`).then(r => r.data),
}

export const products = {
  list: (params?: Record<string, unknown>) => api.get('/products/', { params }).then(r => r.data),
  get: (id: string) => api.get(`/products/${id}`).then(r => r.data),
  create: (data: Record<string, unknown>) => api.post('/products/', data).then(r => r.data),
  families: () => api.get('/products/families').then(r => r.data) as Promise<string[]>,
  projects: () => api.get('/products/projects').then(r => r.data) as Promise<{ id: string; project_code: string; description: string }[]>,
  extractFromDrawing: (file: File) => {
    const formData = new FormData()
    formData.append('file', file)
    return api.post('/products/extract-from-drawing', formData, { headers: { 'Content-Type': 'multipart/form-data' } }).then(r => r.data)
  },
  update: (id: string, data: Record<string, unknown>) => api.put(`/products/${id}`, data).then(r => r.data),
  delete: (id: string) => api.delete(`/products/${id}`).then(r => r.data),
  // Versiones / Niveles
  listVersions: (id: string) => api.get(`/products/${id}/versions`).then(r => r.data),
  levelsComplete: (id: string) => api.get(`/products/${id}/levels-complete`).then(r => r.data),
  createVersion: (id: string, data: Record<string, unknown>) => api.post(`/products/${id}/versions`, data).then(r => r.data),
  updateVersion: (id: string, versionId: string, data: Record<string, unknown>) => api.put(`/products/${id}/versions/${versionId}`, data).then(r => r.data),
  // Materia prima
  getRawMaterial: (id: string, versionId: string) => api.get(`/products/${id}/versions/${versionId}/raw-material`).then(r => r.data),
  setRawMaterial: (id: string, versionId: string, data: Record<string, unknown>) => api.post(`/products/${id}/versions/${versionId}/raw-material`, data).then(r => r.data),
  // Packaging
  listPackaging: (id: string) => api.get(`/products/${id}/packaging`).then(r => r.data),
  createPackaging: (id: string, data: Record<string, unknown>) => api.post(`/products/${id}/packaging`, data).then(r => r.data),
  deletePackaging: (id: string, packId: string) => api.delete(`/products/${id}/packaging/${packId}`).then(r => r.data),
  // Die production map
  listDieMap: (id: string) => api.get(`/products/${id}/dies`).then(r => r.data),
  createDieMap: (id: string, data: Record<string, unknown>) => api.post(`/products/${id}/dies`, data).then(r => r.data),
  deleteDieMap: (id: string, mapId: string) => api.delete(`/products/${id}/dies/${mapId}`).then(r => r.data),
  // Time-travel & ficha de vida
  timeline: (id: string, asOf: string) => api.get(`/products/${id}/timeline`, { params: { as_of: asOf } }).then(r => r.data),
  fichaVida: (id: string) => api.get(`/products/${id}/ficha-vida`).then(r => r.data),
}

// ---- Base de Conocimiento (Know-How) ----
export const knowledge = {
  list: (params?: Record<string, unknown>) => api.get('/knowledge/', { params }).then(r => r.data),
  get: (id: string) => api.get(`/knowledge/${id}`).then(r => r.data),
  create: (data: Record<string, unknown>) => api.post('/knowledge/', data).then(r => r.data),
  update: (id: string, data: Record<string, unknown>) => api.put(`/knowledge/${id}`, data).then(r => r.data),
  // TODO: backend endpoint missing — DELETE /knowledge/{id} does not exist (only attachment/link deletes)
  delete: (id: string) => api.delete(`/knowledge/${id}`).then(r => r.data).catch(() => ({ error: 'endpoint not available' })),
  // Adjuntos
  listAttachments: (id: string) => api.get(`/knowledge/${id}/attachments`).then(r => r.data),
  uploadAttachment: (id: string, formData: FormData) =>
    api.post(`/knowledge/${id}/attachments`, formData, { headers: { 'Content-Type': 'multipart/form-data' } }).then(r => r.data),
  deleteAttachment: (id: string, attachmentId: string) => api.delete(`/knowledge/${id}/attachments/${attachmentId}`).then(r => r.data),
  downloadAttachment: (id: string, attachmentId: string) => `/api/v1/knowledge/${id}/attachments/${attachmentId}/download`,
  // Valoraciones
  listRatings: (id: string) => api.get(`/knowledge/${id}/ratings`).then(r => r.data),
  rate: (id: string, data: { score: number; comment?: string }) => api.post(`/knowledge/${id}/ratings`, data).then(r => r.data),
  // Objetos vinculados
  listLinkedObjects: (id: string) => api.get(`/knowledge/${id}/links`).then(r => r.data),
  linkObject: (id: string, data: { object_type: string; object_id: string }) => api.post(`/knowledge/${id}/links`, data).then(r => r.data),
  unlinkObject: (id: string, linkId: string) => api.delete(`/knowledge/${id}/links/${linkId}`).then(r => r.data),
}

// ---- Reuniónes ----
export const meetings = {
  list: (params?: Record<string, unknown>) => api.get('/meetings/', { params }).then(r => r.data),
  get: (id: string) => api.get(`/meetings/${id}`).then(r => r.data),
  create: (data: Record<string, unknown>) => api.post('/meetings/', data).then(r => r.data),
  update: (id: string, data: Record<string, unknown>) => api.put(`/meetings/${id}`, data).then(r => r.data),
  // TODO: backend endpoint missing — DELETE /meetings/{id} does not exist (only attendee/linked-object deletes)
  delete: (id: string) => api.delete(`/meetings/${id}`).then(r => r.data).catch(() => ({ error: 'endpoint not available' })),
  // Acta
  getMinutes: (id: string) => api.get(`/meetings/${id}/minutes`).then(r => r.data),
  updateMinutes: (id: string, data: { content: string }) => api.put(`/meetings/${id}/minutes`, data).then(r => r.data),
  approveMinutes: (id: string) => api.post(`/meetings/${id}/minutes/approve`).then(r => r.data),
  // Acciónes
  listActions: (id: string) => api.get(`/meetings/${id}/actions`).then(r => r.data),
  createAction: (id: string, data: Record<string, unknown>) => api.post(`/meetings/${id}/actions`, data).then(r => r.data),
  updateAction: (id: string, actionId: string, data: Record<string, unknown>) => api.put(`/meetings/${id}/actions/${actionId}`, data).then(r => r.data),
  startAction: (id: string, actionId: string) => api.post(`/meetings/${id}/actions/${actionId}/start`).then(r => r.data),
  completeAction: (id: string, actionId: string) => api.post(`/meetings/${id}/actions/${actionId}/complete`).then(r => r.data),
  cancelAction: (id: string, actionId: string) => api.post(`/meetings/${id}/actions/${actionId}/cancel`).then(r => r.data),
  // Decisiones
  listDecisions: (id: string) => api.get(`/meetings/${id}/decisions`).then(r => r.data),
  createDecision: (id: string, data: Record<string, unknown>) => api.post(`/meetings/${id}/decisions`, data).then(r => r.data),
  // Objetos vinculados
  listLinkedObjects: (id: string) => api.get(`/meetings/${id}/linked-objects`).then(r => r.data),
  linkObject: (id: string, data: { object_type: string; object_id: string }) => api.post(`/meetings/${id}/linked-objects`, data).then(r => r.data),
  unlinkObject: (id: string, linkId: string) => api.delete(`/meetings/${id}/linked-objects/${linkId}`).then(r => r.data),
  // Acciónes pendientes del usuario
  myPendingActions: (params?: Record<string, unknown>) => api.get('/meetings/actions/my-pending', { params }).then(r => r.data),
  // Staff lookup
  staffList: () => api.get('/meetings/staff-lookup').then(r => r.data),
  // Plantillas
  listTemplates: () => api.get('/meetings/templates/list').then(r => r.data),
  getTemplateAgenda: (templateId: string) => api.get(`/meetings/templates/${templateId}/agenda`).then(r => r.data),
  createTemplate: (data: Record<string, unknown>) => api.post('/meetings/templates', data).then(r => r.data),
  applyTemplate: (meetingId: string, templateId: string) => api.post(`/meetings/${meetingId}/apply-template/${templateId}`).then(r => r.data),
  // Orden del dia
  getAgenda: (id: string) => api.get(`/meetings/${id}/agenda`).then(r => r.data),
  addAgendaItem: (id: string, data: Record<string, unknown>) => api.post(`/meetings/${id}/agenda`, data).then(r => r.data),
  // Acuerdos
  getAgreements: (id: string) => api.get(`/meetings/${id}/agreements`).then(r => r.data),
  // IA
  transcribe: (id: string) => api.post(`/meetings/${id}/transcribe`).then(r => r.data),
  generateActa: (id: string) => api.post(`/meetings/${id}/ai-generate-acta`).then(r => r.data),
}

// ── Diagnostics (System Health) ──
export const diagnostics = {
  check: () => api.get('/ai/system-health').then(r => r.data),
  autoFix: () => api.post('/ai/system-health/auto-fix').then(r => r.data),
}

// ---- Proyectos Externos (Ingeniería Avanzada) ----
export const externalProjects = {
  list: (params?: Record<string, unknown>) => api.get('/external-projects/', { params }).then(r => r.data),
  get: (id: string) => api.get(`/external-projects/${id}`).then(r => r.data),
  create: (data: Record<string, unknown>) => api.post('/external-projects/', data).then(r => r.data),
  update: (id: string, data: Record<string, unknown>) => api.put(`/external-projects/${id}`, data).then(r => r.data),
  // TODO: backend endpoint missing — DELETE /external-projects/{id} does not exist
  delete: (id: string) => api.delete(`/external-projects/${id}`).then(r => r.data).catch(() => ({ error: 'endpoint not available' })),
  // Hitos
  listMilestones: (id: string) => api.get(`/external-projects/${id}/milestones`).then(r => r.data),
  createMilestone: (id: string, data: Record<string, unknown>) => api.post(`/external-projects/${id}/milestones`, data).then(r => r.data),
  completeMilestone: (id: string, milestoneId: string) => api.post(`/external-projects/${id}/milestones/${milestoneId}/complete`).then(r => r.data),
  // TODO: backend endpoint missing — POST /external-projects/{id}/milestones/{id}/delay does not exist
  delayMilestone: (id: string, milestoneId: string) => api.post(`/external-projects/${id}/milestones/${milestoneId}/delay`).then(r => r.data).catch(() => ({ error: 'endpoint not available' })),
  // Documentos
  listDocuments: (id: string) => api.get(`/external-projects/${id}/documents`).then(r => r.data),
  uploadDocument: (id: string, formData: FormData) =>
    api.post(`/external-projects/${id}/documents`, formData, { headers: { 'Content-Type': 'multipart/form-data' } }).then(r => r.data),
  // Costes
  listCosts: (id: string) => api.get(`/external-projects/${id}/costs`).then(r => r.data),
  createCost: (id: string, data: Record<string, unknown>) => api.post(`/external-projects/${id}/costs`, data).then(r => r.data),
}

// ---- Materia Prima (Lotes) ----
export const rawMaterials = {
  list: (params?: Record<string, unknown>) => api.get('/raw-materials/', { params }).then(r => r.data),
  get: (id: string) => api.get(`/raw-materials/${id}`).then(r => r.data),
  create: (data: Record<string, unknown>) => api.post('/raw-materials/', data).then(r => r.data),
  update: (id: string, data: Record<string, unknown>) => api.put(`/raw-materials/${id}`, data).then(r => r.data),
  // Inspección
  getInspection: (id: string) => api.get(`/raw-materials/${id}/inspection`).then(r => r.data),
  approve: (id: string, data: Record<string, unknown>) => api.post(`/raw-materials/${id}/approve`, data).then(r => r.data),
  reject: (id: string, data: Record<string, unknown>) => api.post(`/raw-materials/${id}/reject`, data).then(r => r.data),
  conditional: (id: string, data: Record<string, unknown>) => api.post(`/raw-materials/${id}/conditional`, data).then(r => r.data),
  // Trazabilidad
  traceability: (id: string) => api.get(`/raw-materials/${id}/traceability`).then(r => r.data),
}

// ---- Comercial (Ofertas, Pedidos, DNA Match) ----
export const commercial = {
  // Quotations
  listQuotations: (params?: Record<string, unknown>) => api.get('/commercial/quotations', { params }).then(r => r.data),
  getQuotation: (id: string) => api.get(`/commercial/quotations/${id}`).then(r => r.data),
  createQuotation: (data: Record<string, unknown>) => api.post('/commercial/quotations', data).then(r => r.data),
  updateQuotation: (id: string, data: Record<string, unknown>) => api.put(`/commercial/quotations/${id}`, data).then(r => r.data),
  sendQuotation: (id: string) => api.post(`/commercial/quotations/${id}/send`).then(r => r.data),
  winQuotation: (id: string) => api.post(`/commercial/quotations/${id}/win`).then(r => r.data),
  loseQuotation: (id: string, data: Record<string, unknown>) => api.post(`/commercial/quotations/${id}/lose`, data).then(r => r.data),
  // Quotation Lines
  listLines: (quotationId: string) => api.get(`/commercial/quotations/${quotationId}/lines`).then(r => r.data),
  createLine: (quotationId: string, data: Record<string, unknown>) => api.post(`/commercial/quotations/${quotationId}/lines`, data).then(r => r.data),
  updateLine: (lineId: string, data: Record<string, unknown>) => api.put(`/commercial/quotations/lines/${lineId}`, data).then(r => r.data),
  // DNA Match
  dnaMatch: (quotationId: string, data: Record<string, unknown>) => api.post(`/commercial/quotations/${quotationId}/dna-match`, data).then(r => r.data),
  // Orders
  listOrders: (params?: Record<string, unknown>) => api.get('/commercial/orders', { params }).then(r => r.data),
  getOrder: (id: string) => api.get(`/commercial/orders/${id}`).then(r => r.data),
  createOrder: (data: Record<string, unknown>) => api.post('/commercial/orders', data).then(r => r.data),
  updateOrder: (id: string, data: Record<string, unknown>) => api.put(`/commercial/orders/${id}`, data).then(r => r.data),
  // Contacts
  listContacts: (customerId: string) => api.get(`/commercial/contacts/${customerId}`).then(r => r.data),
  createContact: (customerId: string, data: Record<string, unknown>) => api.post(`/commercial/contacts/${customerId}`, data).then(r => r.data),
  // Activity
  listActivity: (entityType: string, entityId: string, params?: Record<string, unknown>) =>
    api.get(`/commercial/activity/${entityType}/${entityId}`, { params }).then(r => r.data),
  createActivity: (data: Record<string, unknown>) => api.post('/commercial/activity', data).then(r => r.data),
  // Pipeline
  pipeline: () => api.get('/commercial/pipeline').then(r => r.data),
  // Escandallo
  listCostEstimates: (params?: Record<string, unknown>) => api.get('/commercial/cost-estimates', { params }).then(r => r.data),
  getCostEstimate: (id: string) => api.get(`/commercial/cost-estimates/${id}`).then(r => r.data),
  createCostEstimate: (data: Record<string, unknown>) => api.post('/commercial/cost-estimates', data).then(r => r.data),
  updateCostEstimate: (id: string, data: Record<string, unknown>) => api.put(`/commercial/cost-estimates/${id}`, data).then(r => r.data),
  approveCostEstimate: (id: string) => api.put(`/commercial/cost-estimates/${id}/approve`).then(r => r.data),
  closeCostEstimate: (id: string, data: Record<string, unknown>) => api.put(`/commercial/cost-estimates/${id}/close`, data).then(r => r.data),
  costVariance: () => api.get('/commercial/cost-variance').then(r => r.data),
}

// ---- Commercial V2 (Complete Module: Opportunities, Quotations v2, Client Orders, etc.) ----
export const commercialV2 = {
  // Opportunities
  listOpportunities: (params?: Record<string, unknown>) => api.get('/commercial/v2/opportunities', { params }).then(r => r.data),
  getOpportunity: (id: string) => api.get(`/commercial/v2/opportunities/${id}`).then(r => r.data),
  createOpportunity: (data: Record<string, unknown>) => api.post('/commercial/v2/opportunities', data).then(r => r.data),
  updateOpportunity: (id: string, data: Record<string, unknown>) => api.put(`/commercial/v2/opportunities/${id}`, data).then(r => r.data),
  changeOpportunityStatus: (id: string, status: string, lostReason?: string) =>
    api.post(`/commercial/v2/opportunities/${id}/status`, null, { params: { status, lost_reason: lostReason } }).then(r => r.data),
  // Quotations V2
  listQuotationsV2: (params?: Record<string, unknown>) => api.get('/commercial/v2/quotations-v2', { params }).then(r => r.data),
  getQuotationV2: (id: string) => api.get(`/commercial/v2/quotations-v2/${id}`).then(r => r.data),
  createQuotationV2: (data: Record<string, unknown>) => api.post('/commercial/v2/quotations-v2', data).then(r => r.data),
  updateQuotationV2: (id: string, data: Record<string, unknown>) => api.put(`/commercial/v2/quotations-v2/${id}`, data).then(r => r.data),
  sendQuotationV2: (id: string) => api.post(`/commercial/v2/quotations-v2/${id}/send`).then(r => r.data),
  acceptQuotationV2: (id: string) => api.post(`/commercial/v2/quotations-v2/${id}/accept`).then(r => r.data),
  rejectQuotationV2: (id: string) => api.post(`/commercial/v2/quotations-v2/${id}/reject`).then(r => r.data),
  newRevisionQuotationV2: (id: string) => api.post(`/commercial/v2/quotations-v2/${id}/new-revision`).then(r => r.data),
  // Client Orders
  listClientOrders: (params?: Record<string, unknown>) => api.get('/commercial/v2/client-orders', { params }).then(r => r.data),
  getClientOrder: (id: string) => api.get(`/commercial/v2/client-orders/${id}`).then(r => r.data),
  createClientOrder: (data: Record<string, unknown>) => api.post('/commercial/v2/client-orders', data).then(r => r.data),
  createOrderFromQuotation: (qId: string, quantity: number) =>
    api.post(`/commercial/v2/client-orders/from-quotation/${qId}`, null, { params: { quantity } }).then(r => r.data),
  updateClientOrder: (id: string, data: Record<string, unknown>) => api.put(`/commercial/v2/client-orders/${id}`, data).then(r => r.data),
  linkOrderToOf: (orderId: string, ofId: string) =>
    api.post(`/commercial/v2/client-orders/${orderId}/link-of`, null, { params: { of_id: ofId } }).then(r => r.data),
  // Delivery Notes
  listDeliveryNotes: (params?: Record<string, unknown>) => api.get('/commercial/v2/delivery-notes', { params }).then(r => r.data),
  getDeliveryNote: (id: string) => api.get(`/commercial/v2/delivery-notes/${id}`).then(r => r.data),
  createDeliveryNote: (data: Record<string, unknown>) => api.post('/commercial/v2/delivery-notes', data).then(r => r.data),
  shipDeliveryNote: (id: string) => api.post(`/commercial/v2/delivery-notes/${id}/ship`).then(r => r.data),
  deliverDeliveryNote: (id: string) => api.post(`/commercial/v2/delivery-notes/${id}/deliver`).then(r => r.data),
  signDeliveryNote: (id: string, signedBy: string) =>
    api.post(`/commercial/v2/delivery-notes/${id}/sign`, null, { params: { signed_by: signedBy } }).then(r => r.data),
  // Invoices V2
  listInvoicesV2: (params?: Record<string, unknown>) => api.get('/commercial/v2/invoices-v2', { params }).then(r => r.data),
  getInvoiceV2: (id: string) => api.get(`/commercial/v2/invoices-v2/${id}`).then(r => r.data),
  createInvoiceV2: (data: Record<string, unknown>) => api.post('/commercial/v2/invoices-v2', data).then(r => r.data),
  sendInvoiceV2: (id: string) => api.post(`/commercial/v2/invoices-v2/${id}/send`).then(r => r.data),
  markInvoicePaid: (id: string, paidAmount: number) =>
    api.post(`/commercial/v2/invoices-v2/${id}/mark-paid`, null, { params: { paid_amount_eur: paidAmount } }).then(r => r.data),
  // Claims
  listClaims: (params?: Record<string, unknown>) => api.get('/commercial/v2/claims', { params }).then(r => r.data),
  getClaim: (id: string) => api.get(`/commercial/v2/claims/${id}`).then(r => r.data),
  createClaim: (data: Record<string, unknown>) => api.post('/commercial/v2/claims', data).then(r => r.data),
  updateClaim: (id: string, data: Record<string, unknown>) => api.put(`/commercial/v2/claims/${id}`, data).then(r => r.data),
  linkClaimToNc: (id: string, ncId: string) =>
    api.post(`/commercial/v2/claims/${id}/link-nc`, null, { params: { nc_id: ncId } }).then(r => r.data),
  respondClaim: (id: string, responseText: string) =>
    api.post(`/commercial/v2/claims/${id}/respond`, null, { params: { response_text: responseText } }).then(r => r.data),
  closeClaim: (id: string, rootCause?: string, correctiveAction?: string) =>
    api.post(`/commercial/v2/claims/${id}/close`, null, { params: { root_cause: rootCause, corrective_action: correctiveAction } }).then(r => r.data),
  // Profitability
  getProfitabilityByOrder: (orderId: string) => api.get(`/commercial/v2/profitability/order/${orderId}`).then(r => r.data),
  upsertProfitability: (orderId: string, data: Record<string, unknown>) =>
    api.post(`/commercial/v2/profitability/order/${orderId}`, data).then(r => r.data),
  profitabilityByCustomer: (params?: Record<string, unknown>) => api.get('/commercial/v2/profitability/by-customer', { params }).then(r => r.data),
  profitabilityByProduct: (params?: Record<string, unknown>) => api.get('/commercial/v2/profitability/by-product', { params }).then(r => r.data),
  profitabilityDashboard: (params?: Record<string, unknown>) => api.get('/commercial/v2/profitability/dashboard', { params }).then(r => r.data),
  // Pipeline
  salesPipeline: (params?: Record<string, unknown>) => api.get('/commercial/v2/sales-pipeline', { params }).then(r => r.data),
  orderTracking: (params?: Record<string, unknown>) => api.get('/commercial/v2/order-tracking', { params }).then(r => r.data),
  // Integration (M110)
  createOfFromOrder: (orderId: string) => api.post(`/commercial/v2/client-orders/${orderId}/create-of`).then(r => r.data),
  orderTraceability: (orderId: string) => api.get(`/commercial/v2/traceability/${orderId}`).then(r => r.data),
  profitabilityAuto: () => api.get('/commercial/v2/profitability-auto').then(r => r.data),
}

// ---- VISI (CAM Integration) ----
export const visi = {
  syncs: (params?: Record<string, unknown>) => api.get('/visi/syncs', { params }).then(r => r.data),
  templates: (params?: Record<string, unknown>) => api.get('/visi/templates', { params }).then(r => r.data),
  executions: (params?: Record<string, unknown>) => api.get('/visi/executions', { params }).then(r => r.data),
  executeTemplate: (templateId: string, data: Record<string, unknown>) =>
    api.post(`/visi/templates/${templateId}/execute`, data).then(r => r.data),
  syncDie: (dieId: string) => api.post(`/visi/sync/${dieId}`).then(r => r.data),
  // Part Analysis + Machining Estimate (Migration 020)
  importAnalysis: (data: { die_number: string; components: Record<string, unknown>[] }) =>
    api.post('/visi/import-analysis', data).then(r => r.data),
  machiningEstimate: (dieId: string) => api.get(`/visi/machining-estimate/${dieId}`).then(r => r.data),
  machiningEstimates: (params?: Record<string, unknown>) => api.get('/visi/machining-estimate', { params }).then(r => r.data),
  rateFactors: () => api.get('/visi/rate-factors').then(r => r.data),
  updateRateFactor: (factorId: string, data: Record<string, unknown>) =>
    api.put(`/visi/rate-factors/${factorId}`, null, { params: data }).then(r => r.data),
  // Color Standards (Migration 023)
  colorStandards: (params?: Record<string, unknown>) => api.get('/visi/color-standards', { params }).then(r => r.data),
  colorStandard: (colorId: number) => api.get(`/visi/color-standards/${colorId}`).then(r => r.data),
  createColorStandard: (data: Record<string, unknown>) => api.post('/visi/color-standards', data).then(r => r.data),
  updateColorStandard: (colorId: number, data: Record<string, unknown>) =>
    api.put(`/visi/color-standards/${colorId}`, data).then(r => r.data),
  analyzeColors: (data: Record<string, unknown>) => api.post('/visi/analyze-colors', data).then(r => r.data),
  machiningByColor: (params?: Record<string, unknown>) => api.get('/visi/machining-by-color', { params }).then(r => r.data),
  dimensionalReports: (instanceId: string) =>
    api.get(`/visi/spare-parts/instances/${instanceId}/dimensional-reports`).then(r => r.data),
  uploadWkfAnalyze: (file: File, dieNumber?: string) => {
    const formData = new FormData()
    formData.append('wkf_file', file)
    if (dieNumber) formData.append('die_number', dieNumber)
    return api.post('/visi/upload-wkf-analyze', formData, {
      headers: { 'Content-Type': 'multipart/form-data' },
    }).then(r => r.data)
  },
  uploadWkfImport: (data: Record<string, unknown>) =>
    api.post('/visi/upload-wkf-import', data).then(r => r.data),

  // V479 Preview+Audit Import flow
  previewImport: (data: { wkf_path: string; die_number_override?: string }) =>
    api.post('/visi/preview-import', data).then(r => r.data) as Promise<{
      job_id: string; status: string; wkf_filename: string; message: string
    }>,
  previewImportUpload: (file: File, dieNumberOverride?: string, onProgress?: (pct: number) => void) => {
    const formData = new FormData()
    formData.append('wkf_file', file)
    if (dieNumberOverride) formData.append('die_number_override', dieNumberOverride)
    return api.post('/visi/preview-import-upload', formData, {
      headers: { 'Content-Type': 'multipart/form-data' },
      timeout: 600_000,  // 10 min para .wkf grandes (302MB M-2395 tarda ~1-2 min)
      onUploadProgress: (e) => {
        if (onProgress && e.total) {
          onProgress(Math.round((e.loaded / e.total) * 100))
        }
      },
    }).then(r => r.data) as Promise<{
      job_id: string; status: string; wkf_filename: string; message: string
    }>
  },
  previewImportStatus: (jobId: string) =>
    api.get(`/visi/preview-import/${jobId}`).then(r => r.data) as Promise<{
      job_id: string; status: string; wkf_filename: string;
      die_number_detected?: string; total_bodies_visi?: number;
      total_with_posicion?: number; total_skipped_extract?: number;
      total_proposed_import?: number; error_message?: string;
      components: Array<{
        id: string; body_index: number; position_code: string;
        position_source?: string; visi_body_name?: string;
        descripcion?: string; tipo_componente?: string;
        material?: string; cantidad?: number; proveedor?: string;
        bbox_x_mm?: number; bbox_y_mm?: number; bbox_z_mm?: number;
        accepted_by_director: boolean; is_spare_part_override?: boolean | null;
      }>
    }>,
  confirmImport: (jobId: string, decisions: Array<{
    component_id: string; accepted: boolean; is_spare_part_override?: boolean | null
  }>) =>
    api.post(`/visi/confirm-import/${jobId}`, { decisions }).then(r => r.data) as Promise<{
      job_id: string; status: string; inserted: number; skipped: number
    }>,
  cancelImport: (jobId: string) =>
    api.post(`/visi/cancel-import/${jobId}`).then(r => r.data),
}

// ---- Product Versions (complemento Mig 33) ----
export const productVersions = {
  list: (productId: string, params?: Record<string, unknown>) =>
    api.get(`/products/${productId}/versions`, { params }).then(r => r.data),
  get: (productId: string, versionId: string) =>
    api.get(`/products/${productId}/versions/${versionId}`).then(r => r.data),
  create: (productId: string, data: Record<string, unknown>) =>
    api.post(`/products/${productId}/versions`, data).then(r => r.data),
  update: (productId: string, versionId: string, data: Record<string, unknown>) =>
    api.put(`/products/${productId}/versions/${versionId}`, data).then(r => r.data),
  activate: (productId: string, versionId: string) =>
    api.post(`/products/${productId}/versions/${versionId}/activate`).then(r => r.data),
}

// ---- Modulo Calidad ----
export const qualityModule = {
  // AMFE
  listAmfe: (params?: Record<string, unknown>) => api.get('/quality/amfe', { params }).then(r => r.data),
  getAmfe: (id: string) => api.get(`/quality/amfe/${id}`).then(r => r.data),
  createAmfe: (data: Record<string, unknown>) => api.post('/quality/amfe', data).then(r => r.data),
  createAmfeLine: (amfeId: string, data: Record<string, unknown>) =>
    api.post(`/quality/amfe/${amfeId}/lines`, data).then(r => r.data),
  // Planes de Control
  listControlPlans: (params?: Record<string, unknown>) => api.get('/quality/control-plans', { params }).then(r => r.data),
  createControlPlan: (data: Record<string, unknown>) => api.post('/quality/control-plans', data).then(r => r.data),
  // NCR
  listNcr: (params?: Record<string, unknown>) => api.get('/quality/ncr', { params }).then(r => r.data),
  getNcr: (id: string) => api.get(`/quality/ncr/${id}`).then(r => r.data),
  createNcr: (data: Record<string, unknown>) => api.post('/quality/ncr', data).then(r => r.data),
  updateNcr: (id: string, data: Record<string, unknown>) => api.put(`/quality/ncr/${id}`, data).then(r => r.data),
  closeNcr: (id: string) => api.post(`/quality/ncr/${id}/close`).then(r => r.data),
  // SPC
  getSpc: (dieId: string, params?: Record<string, unknown>) =>
    api.get(`/quality/spc/${dieId}`, { params }).then(r => r.data),
  createSpc: (data: Record<string, unknown>) => api.post('/quality/spc', data).then(r => r.data),
  // Certificados
  listCertificates: (params?: Record<string, unknown>) => api.get('/quality/certificates', { params }).then(r => r.data),
  createCertificate: (data: Record<string, unknown>) => api.post('/quality/certificates', data).then(r => r.data),
}

// ---- Módulo Producción ----
export const productionModule = {
  // Ordenes
  listOrders: (params?: Record<string, unknown>) => api.get('/production/orders', { params }).then(r => r.data),
  getOrder: (id: string) => api.get(`/production/orders/${id}`).then(r => r.data),
  createOrder: (data: Record<string, unknown>) => api.post('/production/orders', data).then(r => r.data),
  updateOrder: (id: string, data: Record<string, unknown>) => api.put(`/production/orders/${id}`, data).then(r => r.data),
  startOrder: (id: string) => api.post(`/production/orders/${id}/start`).then(r => r.data),
  completeOrder: (id: string) => api.post(`/production/orders/${id}/complete`).then(r => r.data),
  // Workcenters
  listWorkcenters: () => api.get('/production/workcenters').then(r => r.data),
  createWorkcenter: (data: Record<string, unknown>) => api.post('/production/workcenters', data).then(r => r.data),
  // Time entries
  listTimeEntries: () => api.get('/production/time-entries').then(r => r.data),
  createTimeEntry: (data: Record<string, unknown>) => api.post('/production/time-entries', data).then(r => r.data),
  getActiveEntry: () => api.get('/production/time-entries/active').then(r => r.data),
  // Shifts
  listShifts: () => api.get('/production/shifts').then(r => r.data),
  // Downtime
  listDowntime: (params?: Record<string, unknown>) => api.get('/production/downtime', { params }).then(r => r.data),
  createDowntime: (data: Record<string, unknown>) => api.post('/production/downtime', data).then(r => r.data),
  // Dashboard
  getDashboard: () => api.get('/production/dashboard').then(r => r.data),
  getStaffTime: () => api.get('/production/staff-time').then(r => r.data),
  // Production Readiness Validation
  validateReadiness: (orderId: string) => api.post(`/production/validate-readiness/${orderId}`).then(r => r.data),
  // TODO: backend endpoint missing — /production/approve-action/{id} does not exist
  approveAction: (orderId: string, checkId: string, action: string) =>
    api.post(`/production/approve-action/${orderId}`, { check_id: checkId, action }).then(r => r.data).catch(() => ({ error: 'endpoint not available' })),
}

// ---- DocVault (Gestor Documental) ----
export const docvault = {
  // Repositorios
  listRepositories: () => api.get('/docvault/repositories').then(r => r.data),
  // Documentos
  listDocuments: (params?: Record<string, unknown>) => api.get('/docvault/documents', { params }).then(r => r.data),
  getDocument: (id: string) => api.get(`/docvault/documents/${id}`).then(r => r.data),
  uploadDocument: (formData: FormData) =>
    api.post('/docvault/documents', formData, { headers: { 'Content-Type': 'multipart/form-data' } }).then(r => r.data),
  updateDocument: (id: string, data: Record<string, unknown>) => api.put(`/docvault/documents/${id}`, data).then(r => r.data),
  // Versiones
  uploadNewVersion: (id: string, formData: FormData) =>
    api.post(`/docvault/documents/${id}/new-version`, formData, { headers: { 'Content-Type': 'multipart/form-data' } }).then(r => r.data),
  listVersions: (id: string) => api.get(`/docvault/documents/${id}/versions`).then(r => r.data),
  // Aprobar / Archivar
  approve: (id: string) => api.post(`/docvault/documents/${id}/approve`).then(r => r.data),
  archive: (id: string) => api.post(`/docvault/documents/${id}/archive`).then(r => r.data),
  // Vinculos
  listLinks: (id: string) => api.get(`/docvault/documents/${id}/links`).then(r => r.data),
  addLink: (id: string, data: { entity_type: string; entity_id: string; link_type?: string }) =>
    api.post(`/docvault/documents/${id}/links`, data).then(r => r.data),
  // Tags
  listTags: (id: string) => api.get(`/docvault/documents/${id}/tags`).then(r => r.data),
  addTag: (id: string, tag: string) => api.post(`/docvault/documents/${id}/tags`, { tag }).then(r => r.data),
  removeTag: (id: string, tagId: string) => api.delete(`/docvault/documents/${id}/tags/${tagId}`).then(r => r.data),
  // Workflow
  getWorkflow: (id: string) => api.get(`/docvault/documents/${id}/workflow`).then(r => r.data),
  defineWorkflow: (id: string, data: { steps: Array<{ approver_id: string; role_required?: string }> }) =>
    api.post(`/docvault/documents/${id}/workflow`, data).then(r => r.data),
  // Busqueda
  search: (params?: Record<string, unknown>) => api.get('/docvault/search', { params }).then(r => r.data),
}

// ---- Homologation Checklists (Migración 013) ----
export const homologation = {
  list: (dieId?: string) => api.get('/quality/homologation', { params: dieId ? { die_id: dieId } : {} }).then(r => r.data),
  get: (id: string) => api.get(`/quality/homologation/${id}`).then(r => r.data),
  create: (data: { die_id: string; product_id?: string; checklist_type?: string; notes?: string; use_template?: boolean }) =>
    api.post('/quality/homologation', data).then(r => r.data),
  updateItem: (itemId: string, data: { result: string; notes?: string; evidence_file_path?: string }) =>
    api.put(`/quality/homologation/items/${itemId}`, data).then(r => r.data),
  approve: (checklistId: string, overall_result: string) =>
    api.post(`/quality/homologation/${checklistId}/approve`, null, { params: { overall_result } }).then(r => r.data),
  templateItems: () => api.get('/quality/homologation/templates/items').then(r => r.data),
}

// ---- PGO — Principio de Generosidad Operativa ----
export const pgo = {
  // Pilares & Obsesiones
  pillars: () => api.get('/rrhh/pgo/pillars').then(r => r.data),
  obsessions: (params?: { pillar?: string; tribunal?: string }) => api.get('/rrhh/pgo/obsessions', { params }).then(r => r.data),
  // Pulso 3 pilares
  pulse: () => api.get('/rrhh/pgo/pulse').then(r => r.data),
  // Compañeros
  Compañeros: () => api.get('/rrhh/pgo/Compañeros').then(r => r.data),
  Compañero: (staffId: string) => api.get(`/rrhh/pgo/Compañero/${staffId}`).then(r => r.data),
  // Ranking
  ranking: () => api.get('/rrhh/pgo/ranking').then(r => r.data),
  // Reconocimientos
  recognitions: (params?: { staff_id?: string; from_staff?: string; days?: number }) =>
    api.get('/rrhh/pgo/recognitions', { params }).then(r => r.data),
  createRecognition: (data: { to_staff_id: string; pillar_id: number; recognition_type: string; message: string; expert_id?: number; is_public?: boolean }) =>
    api.post('/rrhh/pgo/recognitions', data).then(r => r.data),
  // Knowledge Shares
  knowledgeShares: (params?: { teacher_id?: string; learner_id?: string; days?: number }) =>
    api.get('/rrhh/pgo/knowledge-shares', { params }).then(r => r.data),
  createKnowledgeShare: (data: { learner_id: string; skill_category: string; topic: string; duration_hours: number; iluo_before: string; iluo_after: string; notes?: string }) =>
    api.post('/rrhh/pgo/knowledge-shares', data).then(r => r.data),
  verifyKnowledgeShare: (shareId: string) =>
    api.put(`/rrhh/pgo/knowledge-shares/${shareId}/verify`).then(r => r.data),
  // Kaizen
  kaizen: (params?: { status?: string; category?: string; proposer_id?: string }) =>
    api.get('/rrhh/pgo/kaizen', { params }).then(r => r.data),
  createKaizen: (data: { pillar_id: number; category: string; title: string; description: string; expected_benefit: string; estimated_saving_eur?: number }) =>
    api.post('/rrhh/pgo/kaizen', data).then(r => r.data),
  updateKaizenStatus: (kaizenId: string, data: { status: string; review_notes?: string; actual_saving_eur?: number; points_awarded?: number }) =>
    api.put(`/rrhh/pgo/kaizen/${kaizenId}/status`, data).then(r => r.data),
  // Customer Satisfaction
  customerSatisfaction: (params?: { year?: number; survey_type?: string; action_required?: boolean }) =>
    api.get('/rrhh/pgo/customer-satisfaction', { params }).then(r => r.data),
  createCustomerSatisfaction: (data: { customer_name: string; survey_date: string; survey_type: string; overall_score: number; quality_score?: number; delivery_score?: number; communication_score?: number; flexibility_score?: number; nps_score?: number; comments?: string; action_required?: boolean; action_notes?: string; customer_id?: string }) =>
    api.post('/rrhh/pgo/customer-satisfaction', data).then(r => r.data),
  customerSatisfactionSummary: () =>
    api.get('/rrhh/pgo/customer-satisfaction/summary').then(r => r.data),
}

// Legacy alias
export const pgoRankings = {
  get: () => pgo.ranking(),
}

// ---- ISO 45001: Safety & Health ----
export const safety = {
  dashboard: () => api.get('/rrhh/safety/dashboard').then(r => r.data),
  // Workplace Incidents
  incidents: (params?: { incident_type?: string; severity?: string; status?: string; days?: number }) =>
    api.get('/rrhh/safety/incidents', { params }).then(r => r.data),
  createIncident: (data: Record<string, unknown>) =>
    api.post('/rrhh/safety/incidents', data).then(r => r.data),
  updateIncident: (id: string, data: Record<string, unknown>) =>
    api.put(`/rrhh/safety/incidents/${id}`, data).then(r => r.data),
  // Risk Assessments
  risks: (params?: { risk_level?: string; area?: string }) =>
    api.get('/rrhh/safety/risks', { params }).then(r => r.data),
  createRisk: (data: Record<string, unknown>) =>
    api.post('/rrhh/safety/risks', data).then(r => r.data),
  // Safety Trainings
  trainings: (params?: { status?: string; training_type?: string }) =>
    api.get('/rrhh/safety/trainings', { params }).then(r => r.data),
  createTraining: (data: Record<string, unknown>) =>
    api.post('/rrhh/safety/trainings', data).then(r => r.data),
  addAttendees: (trainingId: string, staffIds: string[]) =>
    api.post(`/rrhh/safety/trainings/${trainingId}/attendees`, staffIds).then(r => r.data),
  getAttendees: (trainingId: string) =>
    api.get(`/rrhh/safety/trainings/${trainingId}/attendees`).then(r => r.data),
}

// ---- IATF 16949 + VDA 6.3: Automotive Quality ----
export const automotive = {
  readiness: () => api.get('/quality-advanced/automotive-readiness').then(r => r.data),
  // MSA Studies
  msaStudies: (params?: { study_type?: string; verdict?: string }) =>
    api.get('/quality-advanced/msa-studies', { params }).then(r => r.data),
  createMsa: (data: Record<string, unknown>) =>
    api.post('/quality-advanced/msa-studies', data).then(r => r.data),
  updateMsaResults: (id: string, data: Record<string, unknown>) =>
    api.put(`/quality-advanced/msa-studies/${id}/results`, data).then(r => r.data),
  // PPAP
  ppapList: (params?: { status?: string; customer?: string }) =>
    api.get('/quality-advanced/ppap', { params }).then(r => r.data),
  ppapDetail: (id: string) => api.get(`/quality-advanced/ppap/${id}`).then(r => r.data),
  createPpap: (data: Record<string, unknown>) =>
    api.post('/quality-advanced/ppap', data).then(r => r.data),
  updatePpapElements: (id: string, data: Record<string, unknown>) =>
    api.put(`/quality-advanced/ppap/${id}/elements`, data).then(r => r.data),
  // Capability Studies
  capabilityStudies: (params?: { study_type?: string; verdict?: string }) =>
    api.get('/quality-advanced/capability-studies', { params }).then(r => r.data),
  createCapability: (data: Record<string, unknown>) =>
    api.post('/quality-advanced/capability-studies', data).then(r => r.data),
  updateCapabilityResults: (id: string, data: Record<string, unknown>) =>
    api.put(`/quality-advanced/capability-studies/${id}/results`, data).then(r => r.data),
}

// ---- Motor Hermes / Costing ----
export const costing = {
  hourlyRate: (params?: Record<string, unknown>) => api.get('/costing/hourly-rate', { params }).then(r => r.data),
  costCenters: (params?: Record<string, unknown>) => api.get('/costing/cost-centers', { params }).then(r => r.data),
  createCostCenter: (data: Record<string, unknown>) => api.post('/costing/cost-centers', data).then(r => r.data),
  expenses: (year: number, params?: Record<string, unknown>) => api.get(`/costing/expenses/${year}`, { params }).then(r => r.data),
  createExpense: (data: Record<string, unknown>) => api.post('/costing/expenses', data).then(r => r.data),
  salaries: (year: number, params?: Record<string, unknown>) => api.get(`/costing/salaries/${year}`, { params }).then(r => r.data),
  createSalary: (data: Record<string, unknown>) => api.post('/costing/salaries', data).then(r => r.data),
  dieCost: (dieId: string) => api.get(`/costing/die-cost/${dieId}`).then(r => r.data),
  profitability: (params?: Record<string, unknown>) => api.get('/costing/project-profitability', { params }).then(r => r.data),
  dashboard: (params?: Record<string, unknown>) => api.get('/costing/dashboard', { params }).then(r => r.data),
}

// ---- Logística ----
export const logistics = {
  shipments: (params?: Record<string, unknown>) => api.get('/logistics/shipments', { params }).then(r => r.data),
  createShipment: (data: Record<string, unknown>) => api.post('/logistics/shipments', data).then(r => r.data),
  shipment: (id: string) => api.get(`/logistics/shipments/${id}`).then(r => r.data),
  dispatchShipment: (id: string, params?: Record<string, unknown>) => api.post(`/logistics/shipments/${id}/dispatch`, null, { params }).then(r => r.data),
  deliverShipment: (id: string, params?: Record<string, unknown>) => api.post(`/logistics/shipments/${id}/deliver`, null, { params }).then(r => r.data),
  deliveryNotes: (params?: Record<string, unknown>) => api.get('/logistics/delivery-notes', { params }).then(r => r.data),
  createDeliveryNote: (data: Record<string, unknown>) => api.post('/logistics/delivery-notes', data).then(r => r.data),
  returns: (params?: Record<string, unknown>) => api.get('/logistics/returns', { params }).then(r => r.data),
  createReturn: (data: Record<string, unknown>) => api.post('/logistics/returns', data).then(r => r.data),
}

// ---- Financiero ----
export const financial = {
  invoices: (params?: Record<string, unknown>) => api.get('/financial/invoices', { params }).then(r => r.data),
  createInvoice: (data: Record<string, unknown>) => api.post('/financial/invoices', data).then(r => r.data),
  invoice: (id: string) => api.get(`/financial/invoices/${id}`).then(r => r.data),
  sendInvoice: (id: string) => api.post(`/financial/invoices/${id}/send`).then(r => r.data),
  payInvoice: (id: string, data: Record<string, unknown>) => api.post(`/financial/invoices/${id}/pay`, data).then(r => r.data),
  payments: (params?: Record<string, unknown>) => api.get('/financial/payments', { params }).then(r => r.data),
  accountsReceivable: (params?: Record<string, unknown>) => api.get('/financial/accounts-receivable', { params }).then(r => r.data),
  revenueByCustomer: (params?: Record<string, unknown>) => api.get('/financial/revenue-by-customer', { params }).then(r => r.data),
  dashboard: (params?: Record<string, unknown>) => api.get('/financial/dashboard', { params }).then(r => r.data),
}

// ---- Diseño de Banda ----
export const stripDesigns = {
  list: (params?: Record<string, unknown>) => api.get('/strip-designs/', { params }).then(r => r.data),
  get: (id: string) => api.get(`/strip-designs/${id}`).then(r => r.data),
  create: (data: Record<string, unknown>) => api.post('/strip-designs/', data).then(r => r.data),
  update: (id: string, data: Record<string, unknown>) => api.put(`/strip-designs/${id}`, data).then(r => r.data),
  approve: (id: string) => api.post(`/strip-designs/${id}/approve`).then(r => r.data),
  setQuality: (id: string, data: Record<string, unknown>) => api.post(`/strip-designs/${id}/set-quality`, data).then(r => r.data),
  searchSimilar: (params?: Record<string, unknown>) => api.get('/strip-designs/search-similar', { params }).then(r => r.data),
  iaProposal: (params: Record<string, unknown>) => api.get('/strip-designs/ia-proposal', { params }).then(r => r.data),
  uploadImage: (id: string, file: File) => {
    const formData = new FormData()
    formData.append('file', file)
    return api.post(`/strip-designs/${id}/upload-image`, formData, {
      headers: { 'Content-Type': 'multipart/form-data' },
    }).then(r => r.data)
  },
  analyzeFiles: (files: File[]) => {
    const formData = new FormData()
    files.forEach(f => formData.append('files', f))
    return api.post('/strip-designs/analyze-files', formData, {
      headers: { 'Content-Type': 'multipart/form-data' },
      timeout: 600000,
    }).then(r => r.data)
  },
  // Strip Analyzer (M-084)
  analyzeStrip: (file: File, materialCode?: string, thicknessMm?: number, stripDesignId?: string) => {
    const formData = new FormData()
    formData.append('file', file)
    if (materialCode) formData.append('material_code', materialCode)
    if (thicknessMm) formData.append('thickness_mm', String(thicknessMm))
    if (stripDesignId) formData.append('strip_design_id', stripDesignId)
    return api.post('/strip-designs/analyze-strip', formData, {
      headers: { 'Content-Type': 'multipart/form-data' },
      timeout: 300000,
    }).then(r => r.data)
  },
  stampingMaterials: (params?: Record<string, unknown>) =>
    api.get('/strip-designs/stamping-materials', { params }).then(r => r.data),
  getAnalysis: (id: string) =>
    api.get(`/strip-designs/${id}/analysis`).then(r => r.data),
}

// ---- Permisos RAG ----
export const ragPermissions = {
  topics: () => api.get('/ai/rag-topics').then(r => r.data),
  myPermissions: () => api.get('/ai/rag-permissions/my').then(r => r.data),
  userPermissions: (staffId: string) => api.get(`/ai/rag-permissions/${staffId}`).then(r => r.data),
  grant: (data: { staff_id: string; topic_code: string; notes?: string }) =>
    api.post('/ai/rag-permissions', data).then(r => r.data),
  revoke: (permissionId: string) => api.delete(`/ai/rag-permissions/${permissionId}`).then(r => r.data),
  staffLookup: () => api.get('/ai/rag-staff-lookup').then(r => r.data),
}

// ---- GCT Precio Hora ----
export const gctApi = {
  summary: (params?: Record<string, unknown>) => api.get('/gct/summary', { params }).then(r => r.data),
  department: (deptId: string, year: number) => api.get(`/gct/department/${deptId}/${year}`).then(r => r.data),
  company: (companyId: number, year: number) => api.get(`/gct/company/${companyId}/${year}`).then(r => r.data),
  group: (year: number) => api.get(`/gct/group/${year}`).then(r => r.data),
  getConfig: (deptId: string, year: number) => api.get(`/gct/config/${deptId}/${year}`).then(r => r.data),
  updateConfig: (deptId: string, year: number, data: Record<string, unknown>) => api.put(`/gct/config/${deptId}/${year}`, data).then(r => r.data),
  staffCosts: (deptId: string, year: number) => api.get(`/gct/staff-costs/${deptId}/${year}`).then(r => r.data),
  upsertStaffCost: (data: Record<string, unknown>) => api.post('/gct/staff-costs', data).then(r => r.data),
  deleteStaffCost: (id: string) => api.delete(`/gct/staff-costs/${id}`).then(r => r.data),
  assets: (deptId: string) => api.get(`/gct/assets/${deptId}`).then(r => r.data),
  upsertAsset: (data: Record<string, unknown>) => api.post('/gct/assets', data).then(r => r.data),
  deleteAsset: (id: string) => api.delete(`/gct/assets/${id}`).then(r => r.data),
  expenses: (companyId: number, year: number) => api.get(`/gct/expenses/${companyId}/${year}`).then(r => r.data),
  upsertExpense: (data: Record<string, unknown>) => api.post('/gct/expenses', data).then(r => r.data),
  deleteExpense: (id: string) => api.delete(`/gct/expenses/${id}`).then(r => r.data),
  compare: (params?: Record<string, unknown>) => api.get('/gct/compare', { params }).then(r => r.data),
}

// ---- Compliance RGPD ----
export const complianceApi = {
  retentionPolicies: () => api.get('/compliance/retention-policies').then(r => r.data),
  dataRights: () => api.get('/compliance/data-rights').then(r => r.data),
  createDataRight: (data: { requester_name: string; requester_email?: string; right_type: string; staff_id?: string }) =>
    api.post('/compliance/data-rights', data).then(r => r.data),
  exerciseRight: (requestId: string) => api.post(`/compliance/data-rights/${requestId}/exercise`).then(r => r.data),
  anonymize: (data: { staff_id: string; request_id?: string; dry_run?: boolean }) =>
    api.post('/compliance/anonymize', data).then(r => r.data),
  audits: () => api.get('/compliance/audits').then(r => r.data),
  auditFindings: (auditId: string) => api.get(`/compliance/audits/${auditId}/findings`).then(r => r.data),
  // M143: Dashboard cumplimiento normativo
  dashboard: () => api.get('/compliance/dashboard').then(r => r.data),
  standardDetail: (code: string) => api.get(`/compliance/standard/${code}`).then(r => r.data),
}

// ---- Sustainability / Carbon ----
export const sustainabilityApi = {
  carbonDashboard: (year?: number) => api.get('/sustainability/carbon/dashboard', { params: year ? { year } : {} }).then(r => r.data),
  carbonShifts: (params?: { machine_id?: string; date_from?: string; date_to?: string }) =>
    api.get('/sustainability/carbon/shifts', { params }).then(r => r.data),
  carbonTargets: () => api.get('/sustainability/carbon/targets').then(r => r.data),
  createCarbonTarget: (data: Record<string, unknown>) => api.post('/sustainability/carbon/targets', data).then(r => r.data),
  consumption: (year?: number) => api.get('/sustainability/consumption', { params: year ? { year } : {} }).then(r => r.data),
  waste: () => api.get('/sustainability/waste').then(r => r.data),
  productCarbon: () => api.get('/sustainability/carbon/products').then(r => r.data),
}

// ---- AI Natural Query ----
export const aiNaturalQuery = {
  query: (question: string, model?: string) =>
    api.post('/ai/natural-query', { question, model: model || 'paverbd-experts:7b' }).then(r => r.data),
}

// ---- Procurement (Compras M38) ----
export const procurementApi = {
  suppliers: () => api.get('/procurement/suppliers').then(r => r.data),
  supplier: (id: string) => api.get(`/procurement/suppliers/${id}`).then(r => r.data),
  updateRating: (id: string, data: Record<string, number>) => api.put(`/procurement/suppliers/${id}/rating`, data).then(r => r.data),
  purchaseOrders: (status?: string) => api.get('/procurement/purchase-orders', { params: status ? { status } : {} }).then(r => r.data),
  openPurchaseOrders: () => api.get('/procurement/purchase-orders/open').then(r => r.data),
  createPO: (data: { supplier_id: string; company_id: number; currency?: string; notes?: string }) =>
    api.post('/procurement/purchase-orders', data).then(r => r.data),
  addPOLine: (poId: string, data: { material_desc: string; quantity: number; unit?: string; unit_price: number }) =>
    api.post(`/procurement/purchase-orders/${poId}/lines`, data).then(r => r.data),
  goodsReceipts: (poId?: string) => api.get('/procurement/goods-receipts', { params: poId ? { po_id: poId } : {} }).then(r => r.data),
  priceFormulas: () => api.get('/procurement/price-formulas').then(r => r.data),
  vendorRefs: (supplierId?: string) => api.get('/procurement/vendor-references', { params: supplierId ? { supplier_id: supplierId } : {} }).then(r => r.data),
}

// ---- Security AEGIS (M38) ----
export const securityApi = {
  aegisAlerts: (severity?: string, resolved?: boolean) =>
    api.get('/security/aegis/alerts', { params: { severity, resolved: resolved ?? false } }).then(r => r.data),
  resolveAlert: (id: string) => api.post(`/security/aegis/alerts/${id}/resolve`).then(r => r.data),
  threatPatterns: () => api.get('/security/aegis/threat-patterns').then(r => r.data),
  sentryObjects: () => api.get('/security/sentry/objects').then(r => r.data),
  sentryVerify: () => api.post('/security/sentry/verify').then(r => r.data),
  sentryRefresh: () => api.post('/security/sentry/refresh').then(r => r.data),
  quorumRequests: (status?: string) => api.get('/security/quorum/requests', { params: status ? { status } : {} }).then(r => r.data),
  createQuorum: (data: { action_type: string; action_detail: string; required_approvals?: number }) =>
    api.post('/security/quorum/request', data).then(r => r.data),
  approveQuorum: (id: string, comment?: string) => api.post(`/security/quorum/${id}/approve`, { comment }).then(r => r.data),
  sessionAnomalies: () => api.get('/security/session-anomalies').then(r => r.data),
  behavioralProfiles: () => api.get('/security/behavioral-profiles').then(r => r.data),
  geofencing: () => api.get('/security/geofencing').then(r => r.data),
  ddlAudit: () => api.get('/security/ddl-audit').then(r => r.data),
  maintenanceWindows: () => api.get('/security/maintenance-windows').then(r => r.data),
  rateLimits: () => api.get('/security/rate-limits').then(r => r.data),
  escrow: () => api.get('/security/escrow').then(r => r.data),
  survivalJournal: () => api.get('/security/survival-journal').then(r => r.data),
  heartbeats: () => api.get('/security/heartbeat').then(r => r.data),
  clockAnomalies: () => api.get('/security/clock-anomalies').then(r => r.data),
}

// ---- Engineering & Operations (M38) ----
export const engineeringApi = {
  ecos: (status?: string) => api.get('/engineering/eco', { params: status ? { status } : {} }).then(r => r.data),
  createEco: (data: { eco_number: string; title: string; description?: string; change_type?: string; priority?: string }) =>
    api.post('/engineering/eco', data).then(r => r.data),
  approveEco: (id: string) => api.put(`/engineering/eco/${id}/approve`).then(r => r.data),
  calibration: () => api.get('/engineering/calibration').then(r => r.data),
  calibrationDue: () => api.get('/engineering/calibration/due').then(r => r.data),
  shiftHandovers: (machineId?: string) => api.get('/engineering/shift-handover', { params: machineId ? { machine_id: machineId } : {} }).then(r => r.data),
  createHandover: (data: { machine_id?: string; shift_from: string; shift_to: string; pending_issues?: string; notes?: string }) =>
    api.post('/engineering/shift-handover', data).then(r => r.data),
  demandForecasts: (productId?: string) => api.get('/engineering/demand-forecast', { params: productId ? { product_id: productId } : {} }).then(r => r.data),
  createForecast: (data: { product_id: string; forecast_month: string; forecast_qty: number; confidence_pct?: number; source?: string }) =>
    api.post('/engineering/demand-forecast', data).then(r => r.data),
  materialScans: (orderId?: string) => api.get('/engineering/material-scans', { params: orderId ? { order_id: orderId } : {} }).then(r => r.data),
  validateScan: (data: { scanned_barcode: string; expected_barcode?: string; manufacturing_order_id?: string }) =>
    api.post('/engineering/material-scan', data).then(r => r.data),
  containers: (status?: string) => api.get('/engineering/containers', { params: status ? { status } : {} }).then(r => r.data),
  woEscalationRules: () => api.get('/engineering/wo-escalation-rules').then(r => r.data),
  // Strip Study & Machining Estimates (VISI)
  stripStudiesByDie: (dieId: string) => api.get(`/engineering/strip-studies/${dieId}`).then(r => r.data),
  machiningEstimatesByDie: (dieId: string, componentDefId?: string) =>
    api.get(`/engineering/machining-estimates/${dieId}`, { params: componentDefId ? { component_def_id: componentDefId } : {} }).then(r => r.data),
  runMachiningEstimation: (dieId: string, params?: Record<string, string>) =>
    api.post(`/engineering/estimate-machining/${dieId}`, null, { params }).then(r => r.data),
  analyzeWkf: (wkfPath: string, dieId?: string) =>
    api.post('/engineering/analyze-wkf', null, { params: { wkf_path: wkfPath, ...(dieId ? { die_id: dieId } : {}) } }).then(r => r.data),
  visiImport: (data: { die_number: string; components: Record<string, unknown>[]; strip_study?: Record<string, unknown> }) =>
    api.post('/engineering/visi_import', data).then(r => r.data),
}

// ---- Quality Advanced SPC/FMEA/8D (M42) ----
export const qualityAdvancedApi = {
  fmeas: (params?: Record<string, unknown>) => api.get('/quality/fmea', { params }).then(r => r.data),
  fmea: (id: number) => api.get(`/quality/fmea/${id}`).then(r => r.data),
  createFmea: (data: Record<string, unknown>) => api.post('/quality/fmea', data).then(r => r.data),
  updateFmea: (id: number, data: Record<string, unknown>) => api.put(`/quality/fmea/${id}`, data).then(r => r.data),
  addFmeaItem: (id: number, data: Record<string, unknown>) => api.post(`/quality/fmea/${id}/items`, data).then(r => r.data),
  updateFmeaItem: (itemId: number, data: Record<string, unknown>) => api.put(`/quality/fmea/items/${itemId}`, data).then(r => r.data),
  fmeaRiskSummary: () => api.get('/quality/fmea/risk-summary').then(r => r.data),
  controlPlansAdv: (params?: Record<string, unknown>) => api.get('/quality/control-plans-advanced', { params }).then(r => r.data),
  createControlPlanAdv: (data: Record<string, unknown>) => api.post('/quality/control-plans-advanced', data).then(r => r.data),
  addControlPlanItem: (cpId: number, data: Record<string, unknown>) => api.post(`/quality/control-plans-advanced/${cpId}/items`, data).then(r => r.data),
  spcCharts: (params?: Record<string, unknown>) => api.get('/quality/spc/charts', { params }).then(r => r.data),
  createSpcChart: (data: Record<string, unknown>) => api.post('/quality/spc/charts', data).then(r => r.data),
  spcReadings: (chartId: number, params?: Record<string, unknown>) => api.get(`/quality/spc/charts/${chartId}/readings`, { params }).then(r => r.data),
  addSpcReading: (chartId: number, data: Record<string, unknown>) => api.post(`/quality/spc/charts/${chartId}/readings`, data).then(r => r.data),
  spcCapability: (chartId: number) => api.get(`/quality/spc/charts/${chartId}/capability`).then(r => r.data),
  spcStatus: () => api.get('/quality/spc/status').then(r => r.data),
  reports8d: (params?: Record<string, unknown>) => api.get('/quality/8d', { params }).then(r => r.data),
  report8d: (id: number) => api.get(`/quality/8d/${id}`).then(r => r.data),
  create8d: (data: Record<string, unknown>) => api.post('/quality/8d', data).then(r => r.data),
  advance8dStep: (id: number, data: Record<string, unknown>) => api.put(`/quality/8d/${id}/step`, data).then(r => r.data),
  capas: (params?: Record<string, unknown>) => api.get('/quality/capa', { params }).then(r => r.data),
  createCapa: (data: Record<string, unknown>) => api.post('/quality/capa', data).then(r => r.data),
  updateCapa: (id: number, data: Record<string, unknown>) => api.put(`/quality/capa/${id}`, data).then(r => r.data),
  capaStatus: () => api.get('/quality/capa/status').then(r => r.data),
}

// ---- Supply Chain (M43) ----
export const supplyChainApi = {
  suppliers: (params?: Record<string, unknown>) => api.get('/supply/suppliers', { params }).then(r => r.data),
  supplier: (id: number) => api.get(`/supply/suppliers/${id}`).then(r => r.data),
  createSupplier: (data: Record<string, unknown>) => api.post('/supply/suppliers', data).then(r => r.data),
  updateSupplier: (id: number, data: Record<string, unknown>) => api.put(`/supply/suppliers/${id}`, data).then(r => r.data),
  scorecard: () => api.get('/supply/suppliers/scorecard').then(r => r.data),
  materials: (params?: Record<string, unknown>) => api.get('/supply/materials', { params }).then(r => r.data),
  createMaterial: (data: Record<string, unknown>) => api.post('/supply/materials', data).then(r => r.data),
  updateMaterial: (id: number, data: Record<string, unknown>) => api.put(`/supply/materials/${id}`, data).then(r => r.data),
  risks: (params?: Record<string, unknown>) => api.get('/supply/risks', { params }).then(r => r.data),
  createRisk: (data: Record<string, unknown>) => api.post('/supply/risks', data).then(r => r.data),
  updateRisk: (id: number, data: Record<string, unknown>) => api.put(`/supply/risks/${id}`, data).then(r => r.data),
  performance: (supplierId: number) => api.get(`/supply/performance/${supplierId}`).then(r => r.data),
  createPerformance: (data: Record<string, unknown>) => api.post('/supply/performance', data).then(r => r.data),
  criticality: () => api.get('/supply/criticality').then(r => r.data),
  createCriticality: (data: Record<string, unknown>) => api.post('/supply/criticality', data).then(r => r.data),
  dashboard: () => api.get('/supply/dashboard').then(r => r.data),
}

// ---- Sustainability ESG (M44) ----
// Router mounted at API_PREFIX (no /sustainability sub-prefix) in sustainability_esg.py
export const sustainabilityEsgApi = {
  energy: (params?: Record<string, unknown>) => api.get('/energy', { params }).then(r => r.data),
  createEnergy: (data: Record<string, unknown>) => api.post('/energy', data).then(r => r.data),
  energySummary: (params?: Record<string, unknown>) => api.get('/energy/summary', { params }).then(r => r.data),
  carbon: (params?: Record<string, unknown>) => api.get('/carbon', { params }).then(r => r.data),
  pcf: (params?: Record<string, unknown>) => api.get('/pcf', { params }).then(r => r.data),
  createPcf: (data: Record<string, unknown>) => api.post('/pcf', data).then(r => r.data),
  targets: () => api.get('/targets').then(r => r.data),
  updateTarget: (id: number, data: Record<string, unknown>) => api.put(`/targets/${id}`, data).then(r => r.data),
  scorecard: () => api.get('/scorecard').then(r => r.data),
  waste: (params?: Record<string, unknown>) => api.get('/waste', { params }).then(r => r.data),
  createWaste: (data: Record<string, unknown>) => api.post('/waste', data).then(r => r.data),
  wasteSummary: (params?: Record<string, unknown>) => api.get('/waste/summary', { params }).then(r => r.data),
  water: (params?: Record<string, unknown>) => api.get('/water', { params }).then(r => r.data),
  createWater: (data: Record<string, unknown>) => api.post('/water', data).then(r => r.data),
  supplierEsg: (params?: Record<string, unknown>) => api.get('/supplier-esg', { params }).then(r => r.data),
  createSupplierEsg: (data: Record<string, unknown>) => api.post('/supplier-esg', data).then(r => r.data),
  emissionFactors: () => api.get('/emission-factors').then(r => r.data),
  exportPcf: (pcfId: string, format: 'json' | 'pdf') =>
    api.get(`/pcf/${pcfId}/export`, {
      params: { format },
      responseType: format === 'pdf' ? 'blob' : 'json',
    }).then(r => r.data),
}

// ---- Digital Thread & System (M45) ----
export const digitalThreadApi = {
  links: (params?: Record<string, unknown>) => api.get('/digital-thread/links', { params }).then(r => r.data),
  createLink: (data: Record<string, unknown>) => api.post('/digital-thread/links', data).then(r => r.data),
  entityLinks: (schema: string, table: string, id: number) => api.get(`/digital-thread/links/${schema}/${table}/${id}`).then(r => r.data),
  graph: () => api.get('/digital-thread/graph').then(r => r.data),
  capabilities: (params?: Record<string, unknown>) => api.get('/digital-thread/capabilities', { params }).then(r => r.data),
  createCapability: (data: Record<string, unknown>) => api.post('/digital-thread/capabilities', data).then(r => r.data),
  updateCapability: (id: number, data: Record<string, unknown>) => api.put(`/digital-thread/capabilities/${id}`, data).then(r => r.data),
  performanceMatrix: (params?: Record<string, unknown>) => api.get('/digital-thread/performance', { params }).then(r => r.data),
  createPerformance: (data: Record<string, unknown>) => api.post('/digital-thread/performance', data).then(r => r.data),
  handovers: (params?: Record<string, unknown>) => api.get('/digital-thread/handovers', { params }).then(r => r.data),
  createHandover: (data: Record<string, unknown>) => api.post('/digital-thread/handovers', data).then(r => r.data),
  acknowledgeHandover: (id: number) => api.put(`/digital-thread/handovers/${id}/acknowledge`).then(r => r.data),
  parameters: (params?: Record<string, unknown>) => api.get('/digital-thread/parameters', { params }).then(r => r.data),
  createParameter: (data: Record<string, unknown>) => api.post('/digital-thread/parameters', data).then(r => r.data),
  updateParameter: (id: number, data: Record<string, unknown>) => api.put(`/digital-thread/parameters/${id}`, data).then(r => r.data),
  systemCensus: () => api.get('/digital-thread/system-census').then(r => r.data),
  schemaSummary: () => api.get('/digital-thread/schema-summary').then(r => r.data),
  expensiveQueries: () => api.get('/digital-thread/expensive-queries').then(r => r.data),
  indexUsage: () => api.get('/digital-thread/index-usage').then(r => r.data),
  compression: () => api.get('/digital-thread/compression').then(r => r.data),
  waitStats: () => api.get('/digital-thread/wait-stats').then(r => r.data),
  securityPosture: () => api.get('/digital-thread/security-posture').then(r => r.data),
}

// ── AI Reasoning Engine ──
export const aiReasoningAPI = {
  // Decision Rationales (el PORQUÉ)
  listRationales: (domain?: string, limit?: number) =>
    api.get('/ai/reasoning/rationales', { params: { domain, limit } }).then(r => r.data),
  createRationale: (data: Record<string, unknown>) =>
    api.post('/ai/reasoning/rationales', data).then(r => r.data),

  // Causal Patterns
  listPatterns: (domain?: string, status?: string) =>
    api.get('/ai/reasoning/patterns', { params: { domain, status } }).then(r => r.data),
  validatePattern: (patternId: string, approved: boolean, notes?: string) =>
    api.put(`/ai/reasoning/patterns/${patternId}/validate`, null, { params: { approved, notes } }).then(r => r.data),

  // Action Proposals
  listProposals: (status?: string, domain?: string) =>
    api.get('/ai/reasoning/proposals', { params: { status, domain } }).then(r => r.data),
  createProposal: (data: Record<string, unknown>) =>
    api.post('/ai/reasoning/proposals', data).then(r => r.data),
  decideProposal: (proposalId: string, decision: string, rationale?: string) =>
    api.put(`/ai/reasoning/proposals/${proposalId}/decide`, { decision, rationale }).then(r => r.data),

  // Learning Feedback
  createFeedback: (data: Record<string, unknown>) =>
    api.post('/ai/reasoning/feedback', data).then(r => r.data),

  // Model Maturity
  maturity: () => api.get('/ai/reasoning/maturity').then(r => r.data),
  learningLoop: (domain?: string, limit?: number) =>
    api.get('/ai/reasoning/loop', { params: { domain, limit } }).then(r => r.data),

  // Norm Guardian
  normRules: (domain?: string) =>
    api.get('/ai/norm-guardian/rules', { params: { domain } }).then(r => r.data),
  normAlerts: (status?: string) =>
    api.get('/ai/norm-guardian/alerts', { params: { status } }).then(r => r.data),
  acknowledgeAlert: (alertId: string, notes?: string) =>
    api.put(`/ai/norm-guardian/alerts/${alertId}/acknowledge`, null, { params: { notes } }).then(r => r.data),
  resolveAlert: (alertId: string, notes?: string) =>
    api.put(`/ai/norm-guardian/alerts/${alertId}/resolve`, null, { params: { notes } }).then(r => r.data),
  runNormChecks: (frequency?: string) =>
    api.post('/ai/norm-guardian/run-checks', null, { params: { frequency: frequency || 'daily' } }).then(r => r.data),
}

// ═══════════════════════════════════════════════════════════════
// LIFECYCLE — Ciclo de Vida Completo (Migración 050)
// ═══════════════════════════════════════════════════════════════
export const lifecycleAPI = {
  // Proyectos
  projects: (params?: Record<string, unknown>) =>
    api.get('/lifecycle/projects', { params }).then(r => r.data),
  projects360: () =>
    api.get('/lifecycle/projects/360').then(r => r.data),
  project: (id: string) =>
    api.get(`/lifecycle/projects/${id}`).then(r => r.data),
  createProject: (data: Record<string, unknown>) =>
    api.post('/lifecycle/projects', data).then(r => r.data),
  updateProject: (id: string, data: Record<string, unknown>) =>
    api.put(`/lifecycle/projects/${id}`, data).then(r => r.data),
  milestones: (projectId: string) =>
    api.get(`/lifecycle/projects/${projectId}/milestones`).then(r => r.data),
  updateMilestone: (projectId: string, milestoneId: string, status: string) =>
    api.put(`/lifecycle/projects/${projectId}/milestones/${milestoneId}`, null, { params: { status } }).then(r => r.data),

  // Factibilidad
  feasibility: (projectId?: string) =>
    api.get('/lifecycle/feasibility', { params: { project_id: projectId } }).then(r => r.data),
  createFeasibility: (data: Record<string, unknown>) =>
    api.post('/lifecycle/feasibility', data).then(r => r.data),
  decideFeasibility: (id: string, result: string) =>
    api.put(`/lifecycle/feasibility/${id}/decide`, null, { params: { result } }).then(r => r.data),

  // Tryouts
  tryouts: (params?: Record<string, unknown>) =>
    api.get('/lifecycle/tryouts', { params }).then(r => r.data),
  createTryout: (data: Record<string, unknown>) =>
    api.post('/lifecycle/tryouts', data).then(r => r.data),
  updateTryoutResult: (id: string, result: string) =>
    api.put(`/lifecycle/tryouts/${id}/result`, null, { params: { overall_result: result } }).then(r => r.data),
  tryoutMeasurements: (id: string) =>
    api.get(`/lifecycle/tryouts/${id}/measurements`).then(r => r.data),
  tryoutAdjustments: (id: string) =>
    api.get(`/lifecycle/tryouts/${id}/adjustments`).then(r => r.data),

  // Claims
  claims: (params?: Record<string, unknown>) =>
    api.get('/lifecycle/claims', { params }).then(r => r.data),
  createClaim: (data: Record<string, unknown>) =>
    api.post('/lifecycle/claims', data).then(r => r.data),
  updateClaimStatus: (id: string, status: string) =>
    api.put(`/lifecycle/claims/${id}/status`, null, { params: { status } }).then(r => r.data),
  containmentActions: (claimId: string) =>
    api.get(`/lifecycle/claims/${claimId}/containment`).then(r => r.data),

  // 3 Botones
  threeButtonStart: (data: Record<string, unknown>) =>
    api.post('/lifecycle/three-buttons/start', data).then(r => r.data),
  threeButtonEnd: (sessionId: string, partsAtEnd?: number) =>
    api.put(`/lifecycle/three-buttons/${sessionId}/end`, null, { params: { parts_at_end: partsAtEnd } }).then(r => r.data),
  threeButtonIncident: (data: Record<string, unknown>) =>
    api.post('/lifecycle/three-buttons/incident', data).then(r => r.data),
  activeSessions: () =>
    api.get('/lifecycle/three-buttons/active').then(r => r.data),
  activeIncidents: () =>
    api.get('/lifecycle/three-buttons/incidents').then(r => r.data),
  resolveIncident: (id: string, resolution: string) =>
    api.put(`/lifecycle/three-buttons/incidents/${id}/resolve`, null, { params: { resolution } }).then(r => r.data),

  // Modificaciónes Troquel
  dieModifications: (params?: Record<string, unknown>) =>
    api.get('/lifecycle/die-modifications', { params }).then(r => r.data),
  activeDieModifications: () =>
    api.get('/lifecycle/die-modifications/active').then(r => r.data),
  createDieModification: (data: Record<string, unknown>) =>
    api.post('/lifecycle/die-modifications', data).then(r => r.data),
  updateDieModStatus: (id: string, status: string) =>
    api.put(`/lifecycle/die-modifications/${id}/status`, null, { params: { status } }).then(r => r.data),
  dieModTasks: (modId: string) =>
    api.get(`/lifecycle/die-modifications/${modId}/tasks`).then(r => r.data),

  // Incidencias Calidad Troquel
  dieQualityIncidents: (params?: Record<string, unknown>) =>
    api.get('/lifecycle/die-quality-incidents', { params }).then(r => r.data),
  openDieQualityIncidents: () =>
    api.get('/lifecycle/die-quality-incidents/open').then(r => r.data),
  createDieQualityIncident: (data: Record<string, unknown>) =>
    api.post('/lifecycle/die-quality-incidents', data).then(r => r.data),
  analyzeDieQualityIncident: (id: string, rootCause: string, detail: string) =>
    api.put(`/lifecycle/die-quality-incidents/${id}/analyze`, null, { params: { root_cause_category: rootCause, root_cause_detail: detail } }).then(r => r.data),
  closeDieQualityIncident: (id: string) =>
    api.put(`/lifecycle/die-quality-incidents/${id}/close`).then(r => r.data),

  // Mejoras Troquel
  dieImprovements: (params?: Record<string, unknown>) =>
    api.get('/lifecycle/die-improvements', { params }).then(r => r.data),
  createDieImprovement: (data: Record<string, unknown>) =>
    api.post('/lifecycle/die-improvements', data).then(r => r.data),
  approveDieImprovement: (id: string, approvedBy: string) =>
    api.put(`/lifecycle/die-improvements/${id}/approve`, null, { params: { approved_by: approvedBy } }).then(r => r.data),
  verifyDieImprovement: (id: string, savings?: number) =>
    api.put(`/lifecycle/die-improvements/${id}/verify`, null, { params: { actual_cost_saving_eur: savings } }).then(r => r.data),

  // Cola de Tareas
  taskQueue: (params?: Record<string, unknown>) =>
    api.get('/lifecycle/task-queue', { params }).then(r => r.data),
  createTask: (data: Record<string, unknown>) =>
    api.post('/lifecycle/task-queue', data).then(r => r.data),
  startTask: (id: string) =>
    api.put(`/lifecycle/task-queue/${id}/start`).then(r => r.data),
  completeTask: (id: string, result?: string) =>
    api.put(`/lifecycle/task-queue/${id}/complete`, null, { params: { result: result || 'ok' } }).then(r => r.data),

  // Subcontratación & Afilado
  subcontracting: (status?: string) =>
    api.get('/lifecycle/subcontracting', { params: { status } }).then(r => r.data),
  sharpeningHistory: (dieId: string) =>
    api.get(`/lifecycle/sharpening/${dieId}`).then(r => r.data),

  // Rentabilidad & Riesgo
  profitability: () =>
    api.get('/lifecycle/profitability').then(r => r.data),
  projectProfitability: (projectId: string) =>
    api.get(`/lifecycle/profitability/${projectId}`).then(r => r.data),
  riskScenarios: (projectId: string) =>
    api.get(`/lifecycle/risk-scenarios/${projectId}`).then(r => r.data),

  // Design Reviews & Simulación
  designReviews: (projectId?: string) =>
    api.get('/lifecycle/design-reviews', { params: { project_id: projectId } }).then(r => r.data),
  simulations: (projectId?: string) =>
    api.get('/lifecycle/simulations', { params: { project_id: projectId } }).then(r => r.data),
  processParameters: (dieId: string) =>
    api.get(`/lifecycle/process-parameters/${dieId}`).then(r => r.data),
  dieStations: (dieId: string) =>
    api.get(`/lifecycle/die-stations/${dieId}`).then(r => r.data),

  // Logística
  warehouseLocations: (zone?: string) =>
    api.get('/lifecycle/warehouse-locations', { params: { zone } }).then(r => r.data),
  deliverySchedules: (params?: Record<string, unknown>) =>
    api.get('/lifecycle/delivery-schedules', { params }).then(r => r.data),
  costBreakdown: (quotationId: string) =>
    api.get(`/lifecycle/cost-breakdown/${quotationId}`).then(r => r.data),
}

// ══════════════════════════════════════════════════════════════════════
// I+D+i — Investigación, Desarrollo e Innovación
// ══════════════════════════════════════════════════════════════════════
export const rdiApi = {
  // Research Projects
  projects: (params?: Record<string, unknown>) =>
    api.get('/rdi/research-projects', { params }).then(r => r.data),
  projectDetail: (id: string) =>
    api.get(`/rdi/research-projects/${id}`).then(r => r.data),
  createProject: (data: Record<string, unknown>) =>
    api.post('/rdi/research-projects', data).then(r => r.data),
  updateProject: (id: string, data: Record<string, unknown>) =>
    api.put(`/rdi/research-projects/${id}`, data).then(r => r.data),

  // Experiments
  experiments: (params?: Record<string, unknown>) =>
    api.get('/rdi/experiments', { params }).then(r => r.data),
  experimentDetail: (id: string) =>
    api.get(`/rdi/experiments/${id}`).then(r => r.data),
  createExperiment: (data: Record<string, unknown>) =>
    api.post('/rdi/experiments', data).then(r => r.data),
  updateExperiment: (id: string, data: Record<string, unknown>) =>
    api.put(`/rdi/experiments/${id}`, data).then(r => r.data),

  // Stamping Trials
  stampingTrials: (params?: Record<string, unknown>) =>
    api.get('/rdi/stamping-trials', { params }).then(r => r.data),
  createStampingTrial: (data: Record<string, unknown>) =>
    api.post('/rdi/stamping-trials', data).then(r => r.data),
  updateStampingResult: (id: string, params: Record<string, unknown>) =>
    api.put(`/rdi/stamping-trials/${id}/result`, null, { params }).then(r => r.data),

  // Material Trials
  materialTrials: (params?: Record<string, unknown>) =>
    api.get('/rdi/material-trials', { params }).then(r => r.data),
  createMaterialTrial: (data: Record<string, unknown>) =>
    api.post('/rdi/material-trials', data).then(r => r.data),

  // Innovation
  innovations: (params?: Record<string, unknown>) =>
    api.get('/rdi/innovation', { params }).then(r => r.data),
  createInnovation: (data: Record<string, unknown>) =>
    api.post('/rdi/innovation', data).then(r => r.data),

  // Intellectual Property
  ipAssets: (params?: Record<string, unknown>) =>
    api.get('/rdi/intellectual-property', { params }).then(r => r.data),
  createIpAsset: (data: Record<string, unknown>) =>
    api.post('/rdi/intellectual-property', data).then(r => r.data),

  // Technology Watch
  techWatch: (params?: Record<string, unknown>) =>
    api.get('/rdi/technology-watch', { params }).then(r => r.data),
  createTechWatch: (data: Record<string, unknown>) =>
    api.post('/rdi/technology-watch', data).then(r => r.data),

  // Budget & Team
  budget: (projectId: string) =>
    api.get(`/rdi/budget/${projectId}`).then(r => r.data),
  createBudgetLine: (data: Record<string, unknown>) =>
    api.post('/rdi/budget', data).then(r => r.data),
  team: (projectId: string) =>
    api.get(`/rdi/team/${projectId}`).then(r => r.data),
  addTeamMember: (data: Record<string, unknown>) =>
    api.post('/rdi/team', data).then(r => r.data),

  // Collaborations
  collaborations: (params?: Record<string, unknown>) =>
    api.get('/rdi/collaborations', { params }).then(r => r.data),
  createCollaboration: (data: Record<string, unknown>) =>
    api.post('/rdi/collaborations', data).then(r => r.data),

  // Knowledge & Lessons
  knowledge: (params?: Record<string, unknown>) =>
    api.get('/rdi/knowledge', { params }).then(r => r.data),
  createKnowledge: (data: Record<string, unknown>) =>
    api.post('/rdi/knowledge', data).then(r => r.data),
  lessons: (params?: Record<string, unknown>) =>
    api.get('/rdi/lessons-learned', { params }).then(r => r.data),
  createLesson: (data: Record<string, unknown>) =>
    api.post('/rdi/lessons-learned', data).then(r => r.data),

  // Dashboards & KPIs
  pipeline: () => api.get('/rdi/pipeline').then(r => r.data),
  kpis: () => api.get('/rdi/kpis').then(r => r.data),
  knowledgeMap: () => api.get('/rdi/knowledge-map').then(r => r.data),
  fiscalJustification: (year?: number) =>
    api.get('/rdi/fiscal-justification', { params: year ? { fiscal_year: year } : {} }).then(r => r.data),
}

// ---- HIM Intervenciónes Matriceria ----
export const himApi = {
  list: (params?: Record<string, unknown>) => api.get('/him/interventions', { params }).then(r => r.data),
  detail: (id: string) => api.get(`/him/interventions/${id}`).then(r => r.data),
  create: (data: Record<string, unknown>) => api.post('/him/interventions', data).then(r => r.data),
  update: (id: string, data: Record<string, unknown>) => api.put(`/him/interventions/${id}`, data).then(r => r.data),
  addTask: (id: string, data: Record<string, unknown>) => api.post(`/him/interventions/${id}/tasks`, data).then(r => r.data),
  approve: (id: string, data: Record<string, unknown>) => api.post(`/him/interventions/${id}/approve`, data).then(r => r.data),
  verify: (id: string, data: Record<string, unknown>) => api.post(`/him/interventions/${id}/verify`, data).then(r => r.data),
  dieHistory: (dieId: string) => api.get(`/him/interventions/die/${dieId}/history`).then(r => r.data),
  dropdowns: () => api.get('/him/dropdowns').then(r => r.data),
}

// ---- Audit Portal ----
export const auditPortalApi = {
  myAudits: (params?: { status?: string }) =>
    api.get('/audit-portal/my-audits', { params }).then(r => r.data),
  auditors: (params?: { auditor_type?: string }) =>
    api.get('/audit-portal/auditors', { params }).then(r => r.data),
  createAuditor: (data: Record<string, unknown>) =>
    api.post('/audit-portal/auditors', data).then(r => r.data),
  auditSummary: (auditId: string) =>
    api.get(`/audit-portal/audit/${auditId}/summary`).then(r => r.data),
  auditFindings: (auditId: string, params?: { finding_type?: string; status?: string }) =>
    api.get(`/audit-portal/audit/${auditId}/findings`, { params }).then(r => r.data),
  createFinding: (auditId: string, data: Record<string, unknown>) =>
    api.post(`/audit-portal/audit/${auditId}/findings`, data).then(r => r.data),
  auditEvidence: (auditId: string) =>
    api.get(`/audit-portal/audit/${auditId}/evidence`).then(r => r.data),
  accessLog: (limit?: number) =>
    api.get('/audit-portal/access-log', { params: limit ? { limit } : {} }).then(r => r.data),
  generateReport: (auditId: string, params?: { date_from?: string; date_to?: string }) =>
    api.post(`/audit-portal/audit/${auditId}/report`, null, { params }).then(r => r.data),
}

// ---- Buzón de Sugerencias ----
export const suggestionsApi = {
  list: (params?: Record<string, unknown>) => api.get('/suggestions', { params }).then(r => r.data),
  detail: (id: string) => api.get(`/suggestions/${id}`).then(r => r.data),
  create: (data: Record<string, unknown>) => api.post('/suggestions', data).then(r => r.data),
  respond: (id: string, data: Record<string, unknown>) => api.post(`/suggestions/${id}/respond`, data).then(r => r.data),
  updateStatus: (id: string, data: Record<string, unknown>) => api.put(`/suggestions/${id}/status`, data).then(r => r.data),
}

// ---- Geometry & Feature Learning (M-081 + M-082) ----
export const geometryApi = {
  // M-081: Geometry Analysis
  analyses: (params?: Record<string, unknown>) =>
    api.get('/geometry/analyses', { params }).then(r => r.data),
  analysisDetail: (id: string) =>
    api.get(`/geometry/analyses/${id}`).then(r => r.data),
  stats: () => api.get('/geometry/stats').then(r => r.data),

  // M-082: Feature Learning
  features: (analysisId: string, params?: { status?: string }) =>
    api.get(`/geometry/analyses/${analysisId}/features`, { params }).then(r => r.data),
  validateFeature: (featureId: string, data: { validated_feature_type: string; expert_notes?: string }) =>
    api.put(`/geometry/features/${featureId}/validate`, data).then(r => r.data),
  learningStats: () =>
    api.get('/geometry/learning-stats').then(r => r.data),
  rules: (params?: { feature_type?: string; active_only?: boolean }) =>
    api.get('/geometry/rules', { params }).then(r => r.data),
}

// ---- Kanban ----
export const kanban = {
  byMachine: (params?: Record<string, unknown>) =>
    api.get('/kanban/by-machine', { params }).then(r => r.data),
  byOperator: (params?: Record<string, unknown>) =>
    api.get('/kanban/by-operator', { params }).then(r => r.data),
  reorder: (data: Record<string, unknown>) =>
    api.put('/kanban/reorder', data).then(r => r.data),
  workloadSummary: (params?: Record<string, unknown>) =>
    api.get('/kanban/workload-summary', { params }).then(r => r.data),
}

// ---- Maintenance Kanban ----
export const maintenanceKanban = {
  board: (params?: Record<string, unknown>) =>
    api.get('/maintenance-kanban/board', { params }).then(r => r.data),
  schedules: (params?: Record<string, unknown>) =>
    api.get('/maintenance-kanban/schedules', { params }).then(r => r.data),
  alerts: () =>
    api.get('/maintenance-kanban/alerts').then(r => r.data),
  technicianWorkload: () =>
    api.get('/maintenance-kanban/technician-workload').then(r => r.data),
  taskStandards: (params?: Record<string, unknown>) =>
    api.get('/maintenance-kanban/task-standards', { params }).then(r => r.data),
  createFromSchedule: (scheduleId: string) =>
    api.post(`/maintenance-kanban/create-from-schedule/${scheduleId}`).then(r => r.data),
  reorder: (data: Record<string, unknown>) =>
    api.put('/maintenance-kanban/reorder', data).then(r => r.data),
}

// ---- Approval Engine ----
export const approvalsApi = {
  pending: (params?: Record<string, string>) => api.get('/approvals/pending', { params }).then(r => r.data),
  dashboard: () => api.get('/approvals/dashboard').then(r => r.data),
  detail: (id: string) => api.get(`/approvals/${id}`).then(r => r.data),
  approve: (id: string) => api.post(`/approvals/${id}/approve`).then(r => r.data),
  reject: (id: string, data: { reason: string }) => api.post(`/approvals/${id}/reject`, data).then(r => r.data),
  modify: (id: string, data: { notes: string }) => api.post(`/approvals/${id}/modify`, data).then(r => r.data),
  comments: (id: string) => api.get(`/approvals/${id}/comments`).then(r => r.data),
  addComment: (id: string, data: { text: string }) => api.post(`/approvals/${id}/comments`, data).then(r => r.data),
  checkOf: (ofId: string) => api.post(`/approvals/check-of/${ofId}`).then(r => r.data),
  history: (params?: Record<string, string>) => api.get('/approvals/history', { params }).then(r => r.data),
}

// ---- Phase Preview ----
export const phasePreview = {
  get: (params: { die_id: string; component_def_id: string }) =>
    api.get('/work-orders/0/component-phases-preview', { params }).then(r => r.data),
}

// ---- Document Cascade Chain (Migration 103) ----
export const documentChainApi = {
  tree: (rootId: string) => api.get(`/document-chain/tree/${rootId}`).then(r => r.data),
  trace: (docId: string) => api.get(`/document-chain/trace/${docId}`).then(r => r.data),
  children: (docId: string) => api.get(`/document-chain/children/${docId}`).then(r => r.data),
  create: (data: Record<string, unknown>) => api.post('/document-chain/', data).then(r => r.data),
  detail: (docId: string) => api.get(`/document-chain/${docId}`).then(r => r.data),
  // Migration 111 — Cascade Automation
  types: (category?: string) => api.get('/document-chain/types', { params: category ? { category } : {} }).then(r => r.data),
  updateType: (typeId: number, data: Record<string, unknown>) => api.put(`/document-chain/types/${typeId}`, data).then(r => r.data),
  generateOtCascade: (woId: string) => api.post(`/document-chain/generate-ot-cascade/${woId}`).then(r => r.data),
  generateOfCascade: (ofId: string) => api.post(`/document-chain/generate-of-cascade/${ofId}`).then(r => r.data),
  generateChildren: (docId: string) => api.post(`/document-chain/generate-children/${docId}`).then(r => r.data),
  cascadePreview: (docId: string) => api.get(`/document-chain/cascade-preview/${docId}`).then(r => r.data),
  progress: () => api.get('/document-chain/progress').then(r => r.data),
  closeOt: (woId: string) => api.post(`/document-chain/close-ot/${woId}`).then(r => r.data),
  updateStatus: (docId: string, status: string) => api.put(`/document-chain/${docId}/status`, null, { params: { status } }).then(r => r.data),
}

export const controlPlansApi = {
  list: (params?: Record<string, string>) => api.get('/control-plans/', { params }).then(r => r.data),
  detail: (id: string) => api.get(`/control-plans/${id}`).then(r => r.data),
  update: (id: string, data: Record<string, unknown>) => api.put(`/control-plans/${id}`, data).then(r => r.data),
  addItem: (planId: string, data: Record<string, unknown>) => api.post(`/control-plans/${planId}/items`, data).then(r => r.data),
  updateItem: (itemId: number, data: Record<string, unknown>) => api.put(`/control-plans/items/${itemId}`, data).then(r => r.data),
  deleteItem: (itemId: number) => api.delete(`/control-plans/items/${itemId}`).then(r => r.data),
  approve: (id: string) => api.post(`/control-plans/${id}/approve`).then(r => r.data),
  newRevision: (id: string) => api.post(`/control-plans/${id}/new-revision`).then(r => r.data),
}

export const measurementsApi = {
  record: (data: Record<string, unknown>) => api.post('/measurements/', data).then(r => r.data),
  byOf: (ofId: string) => api.get(`/measurements/by-of/${ofId}`).then(r => r.data),
  spc: (planItemId: number) => api.get(`/measurements/spc/${planItemId}`).then(r => r.data),
}

export const productionRegistersApi = {
  create: (data: Record<string, unknown>) => api.post('/production-registers/', data).then(r => r.data),
  byOf: (ofId: string) => api.get(`/production-registers/by-of/${ofId}`).then(r => r.data),
  summary: (ofId: string) => api.get(`/production-registers/by-of/${ofId}/summary`).then(r => r.data),
}

export const productionKioskApi = {
  startRun: (data: Record<string, unknown>) => api.post('/production-kiosk/start-run', data).then(r => r.data),
  initialSeries: (runId: string, data: Record<string, unknown>) => api.post(`/production-kiosk/runs/${runId}/initial-series`, data).then(r => r.data),
  approveInitial: (runId: string) => api.post(`/production-kiosk/runs/${runId}/approve-initial`).then(r => r.data),
  recordStrokes: (runId: string, data: Record<string, unknown>) => api.post(`/production-kiosk/runs/${runId}/record-strokes`, data).then(r => r.data),
  recordMeasurement: (runId: string, data: Record<string, unknown>) => api.post(`/production-kiosk/runs/${runId}/record-measurement`, data).then(r => r.data),
  recordVisual: (runId: string, data: Record<string, unknown>) => api.post(`/production-kiosk/runs/${runId}/record-visual`, data).then(r => r.data),
  stop: (runId: string, data: Record<string, unknown>) => api.post(`/production-kiosk/runs/${runId}/stop`, data).then(r => r.data),
  resume: (runId: string) => api.post(`/production-kiosk/runs/${runId}/resume`).then(r => r.data),
  finish: (runId: string) => api.post(`/production-kiosk/runs/${runId}/finish`).then(r => r.data),
  status: (runId: string) => api.get(`/production-kiosk/runs/${runId}/status`).then(r => r.data),
  controls: (runId: string) => api.get(`/production-kiosk/runs/${runId}/controls`).then(r => r.data),
  activeRuns: () => api.get('/production-kiosk/active-runs').then(r => r.data),
  shiftReport: (runId: string) => api.get(`/production-kiosk/shift-report/${runId}`).then(r => r.data),
}

// ---- Machining Templates (Migration 104 REDESIGN) ----
export const machiningTemplatesApi = {
  list: (params?: Record<string, unknown>) => api.get('/machining/templates', { params }).then(r => r.data),
  get: (id: string) => api.get(`/machining/templates/${id}`).then(r => r.data),
  create: (data: Record<string, unknown>) => api.post('/machining/templates', data).then(r => r.data),
  update: (id: string, data: Record<string, unknown>) => api.put(`/machining/templates/${id}`, data).then(r => r.data),
  addPhase: (templateId: string, data: Record<string, unknown>) =>
    api.post(`/machining/templates/${templateId}/phases`, data).then(r => r.data),
  updatePhase: (phaseId: string, data: Record<string, unknown>) =>
    api.put(`/machining/templates/phases/${phaseId}`, data).then(r => r.data),
  deletePhase: (phaseId: string) => api.delete(`/machining/templates/phases/${phaseId}`).then(r => r.data),
  duplicate: (id: string) => api.post(`/machining/templates/${id}/duplicate`).then(r => r.data),
  byCategory: (category: string) => api.get(`/machining/templates/by-category/${category}`).then(r => r.data),
  applyToWo: (woId: string, templateId?: string) =>
    api.post(`/machining/templates/apply-to-wo/${woId}`, null, { params: templateId ? { template_id: templateId } : {} }).then(r => r.data),
  categories: () => api.get('/machining/categories').then(r => r.data),
  phaseTypes: () => api.get('/machining/phase-types').then(r => r.data),
}

// ---- Engineering Workflow (M106) ----
export const engineeringWorkflowApi = {
  // Feasibility
  feasibilityList: (params?: Record<string, unknown>) =>
    api.get('/engineering-workflow/feasibility', { params }).then(r => r.data),
  feasibilityGet: (id: string) =>
    api.get(`/engineering-workflow/feasibility/${id}`).then(r => r.data),
  feasibilityCreate: (data: Record<string, unknown>) =>
    api.post('/engineering-workflow/feasibility', data).then(r => r.data),
  feasibilityUpdate: (id: string, data: Record<string, unknown>) =>
    api.put(`/engineering-workflow/feasibility/${id}`, data).then(r => r.data),
  feasibilityApprove: (id: string) =>
    api.post(`/engineering-workflow/feasibility/${id}/approve`).then(r => r.data),
  // Strip Studies
  stripStudiesList: (params?: Record<string, unknown>) =>
    api.get('/engineering-workflow/strip-studies', { params }).then(r => r.data),
  stripStudyGet: (id: string) =>
    api.get(`/engineering-workflow/strip-studies/${id}`).then(r => r.data),
  stripStudyCreate: (data: Record<string, unknown>) =>
    api.post('/engineering-workflow/strip-studies', data).then(r => r.data),
  stripStudyUpdate: (id: string, data: Record<string, unknown>) =>
    api.put(`/engineering-workflow/strip-studies/${id}`, data).then(r => r.data),
  stripStudyTimeEstimate: (id: string) =>
    api.get(`/engineering-workflow/strip-studies/${id}/time-estimate`).then(r => r.data),
  stripStudyVisualization: (id: string) =>
    api.get(`/engineering-workflow/strip-studies/${id}/visualization`).then(r => r.data),
  // CAM Import
  importCamProgram: (data: Record<string, unknown>) =>
    api.post('/engineering-workflow/import-cam-program', data).then(r => r.data),
  camProgramsByDie: (dieId: string) =>
    api.get(`/engineering-workflow/cam-programs/${dieId}`).then(r => r.data),
  // Drawings
  drawingsList: (params?: Record<string, unknown>) =>
    api.get('/engineering-workflow/drawings', { params }).then(r => r.data),
  drawingGet: (id: string) =>
    api.get(`/engineering-workflow/drawings/${id}`).then(r => r.data),
  drawingCreate: (data: Record<string, unknown>) =>
    api.post('/engineering-workflow/drawings', data).then(r => r.data),
  drawingUpdate: (id: string, data: Record<string, unknown>) =>
    api.put(`/engineering-workflow/drawings/${id}`, data).then(r => r.data),
  drawingUpload: (id: string, file: File) => {
    const fd = new FormData()
    fd.append('file', file)
    return api.post(`/engineering-workflow/drawings/${id}/upload`, fd, {
      headers: { 'Content-Type': 'multipart/form-data' },
    }).then(r => r.data)
  },
  drawingNewRevision: (id: string) =>
    api.post(`/engineering-workflow/drawings/${id}/new-revision`).then(r => r.data),
  drawingApprove: (id: string) =>
    api.post(`/engineering-workflow/drawings/${id}/approve`).then(r => r.data),
  // Budgets
  budgetsList: (params?: Record<string, unknown>) =>
    api.get('/engineering-workflow/budgets', { params }).then(r => r.data),
  budgetGet: (id: string) =>
    api.get(`/engineering-workflow/budgets/${id}`).then(r => r.data),
  budgetCalculate: (dieId: string) =>
    api.post(`/engineering-workflow/budgets/${dieId}/calculate`).then(r => r.data),
  budgetUpdate: (id: string, data: Record<string, unknown>) =>
    api.put(`/engineering-workflow/budgets/${id}`, data).then(r => r.data),
  budgetApprove: (id: string) =>
    api.post(`/engineering-workflow/budgets/${id}/approve`).then(r => r.data),
  budgetComparison: (dieId: string) =>
    api.get(`/engineering-workflow/budgets/${dieId}/comparison`).then(r => r.data),
  budgetLatestByDie: (dieId: string) =>
    api.get(`/engineering-workflow/budgets/by-die/${dieId}/latest`).then(r => r.data),
  // BOM
  bomWithTemplates: (dieId: string) =>
    api.get(`/engineering-workflow/bom/${dieId}`).then(r => r.data),
  bomGenerateWos: (data: { die_id: string; priority?: number; scheduled_date?: string }) =>
    api.post('/engineering-workflow/bom/generate-wos', data).then(r => r.data),
  // Dashboard
  workflowDashboard: (companyId?: number) =>
    api.get('/engineering-workflow/workflow/dashboard', { params: { company_id: companyId || 1 } }).then(r => r.data),
}

// ---- Multi-Machine Operator Control (M109) ----
export const operatorMachines = {
  getCurrent: () =>
    api.get('/operator-machines/current').then(r => r.data),
  getOperatorAssignments: (operatorId: string) =>
    api.get(`/operator-machines/operator/${operatorId}`).then(r => r.data),
  getMachineOperators: (machineId: string) =>
    api.get(`/operator-machines/machine/${machineId}`).then(r => r.data),
  assign: (data: { operator_id: string; machine_id: string; role?: string; wo_id?: string; of_id?: string; run_id?: string }) =>
    api.post('/operator-machines/assign', data).then(r => r.data),
  endSession: (data: { session_id?: string; operator_id?: string; machine_id?: string }) =>
    api.post('/operator-machines/end', data).then(r => r.data),
  getCapacityRules: () =>
    api.get('/operator-machines/capacity-rules').then(r => r.data),
  updateCapacityRule: (id: string, data: Record<string, unknown>) =>
    api.put(`/operator-machines/capacity-rules/${id}`, data).then(r => r.data),
  getHistory: (params?: Record<string, unknown>) =>
    api.get('/operator-machines/history', { params }).then(r => r.data),
  getCostReport: (params?: Record<string, unknown>) =>
    api.get('/operator-machines/cost-report', { params }).then(r => r.data),
  getMachinesAvailable: () =>
    api.get('/operator-machines/machines-available').then(r => r.data),
  getOperatorsOnShift: () =>
    api.get('/operator-machines/operators-on-shift').then(r => r.data),
}

// ---- Supplier Management ----
export const suppliersApi = {
  // Dashboard
  dashboard: () =>
    api.get('/suppliers/dashboard').then(r => r.data),
  // List / Detail
  list: (params?: Record<string, unknown>) =>
    api.get('/suppliers/', { params }).then(r => r.data),
  get: (id: string) =>
    api.get(`/suppliers/${id}`).then(r => r.data),
  create: (data: Record<string, unknown>) =>
    api.post('/suppliers/', data).then(r => r.data),
  update: (id: string, data: Record<string, unknown>) =>
    api.put(`/suppliers/${id}`, data).then(r => r.data),
  remove: (id: string) =>
    api.delete(`/suppliers/${id}`).then(r => r.data),
  // Services
  services: (id: string) =>
    api.get(`/suppliers/${id}/services`).then(r => r.data),
  addService: (id: string, data: Record<string, unknown>) =>
    api.post(`/suppliers/${id}/services`, data).then(r => r.data),
  updateService: (serviceId: string, data: Record<string, unknown>) =>
    api.put(`/suppliers/services/${serviceId}`, data).then(r => r.data),
  deleteService: (serviceId: string) =>
    api.delete(`/suppliers/services/${serviceId}`).then(r => r.data),
  // Ratings
  ratings: (id: string) =>
    api.get(`/suppliers/${id}/ratings`).then(r => r.data),
  addRating: (id: string, data: Record<string, unknown>) =>
    api.post(`/suppliers/${id}/ratings`, data).then(r => r.data),
  // Performance
  performance: (id: string) =>
    api.get(`/suppliers/${id}/performance`).then(r => r.data),
  // Incidents
  incidents: (id: string) =>
    api.get(`/suppliers/${id}/incidents`).then(r => r.data),
  addIncident: (id: string, data: Record<string, unknown>) =>
    api.post(`/suppliers/${id}/incidents`, data).then(r => r.data),
  // Materials
  materials: (id: string) =>
    api.get(`/suppliers/${id}/materials`).then(r => r.data),
  // ESG
  esg: (id: string) =>
    api.get(`/suppliers/${id}/esg`).then(r => r.data),
  // By service category
  byService: (category: string) =>
    api.get(`/suppliers/by-service/${category}`).then(r => r.data),
  preferred: (category: string) =>
    api.get(`/suppliers/preferred/${category}`).then(r => r.data),
}

// ---- Spare Parts Management (Mig 112) ----
export const spareParts = {
  // Inventory
  list: (params?: Record<string, unknown>) => api.get('/spare-parts/', { params }).then(r => r.data),
  detail: (id: string) => api.get(`/spare-parts/detail/${id}`).then(r => r.data),
  create: (data: Record<string, unknown>) => api.post('/spare-parts/', data).then(r => r.data),
  update: (id: string, data: Record<string, unknown>) => api.put(`/spare-parts/${id}`, data).then(r => r.data),
  // Movements
  move: (id: string, data: Record<string, unknown>) => api.post(`/spare-parts/${id}/move`, data).then(r => r.data),
  movements: (id: string) => api.get(`/spare-parts/${id}/movements`).then(r => r.data),
  recentMovements: (params?: Record<string, unknown>) => api.get('/spare-parts/movements/recent', { params }).then(r => r.data),
  // Stock
  stockStatus: (params?: Record<string, unknown>) => api.get('/spare-parts/stock-status', { params }).then(r => r.data),
  stockCheck: (dieId: string) => api.get(`/spare-parts/stock-check/${dieId}`).then(r => r.data),
  alerts: (params?: Record<string, unknown>) => api.get('/spare-parts/alerts', { params }).then(r => r.data),
  belowMinimum: () => api.get('/spare-parts/below-minimum').then(r => r.data),
  // Locations
  locations: (params?: Record<string, unknown>) => api.get('/spare-parts/locations', { params }).then(r => r.data),
  createLocation: (data: Record<string, unknown>) => api.post('/spare-parts/locations', data).then(r => r.data),
  updateLocation: (id: string, data: Record<string, unknown>) => api.put(`/spare-parts/locations/${id}`, data).then(r => r.data),
  // Minimum stock rules
  minimumRules: () => api.get('/spare-parts/minimum-rules').then(r => r.data),
  createMinRule: (data: Record<string, unknown>) => api.post('/spare-parts/minimum-rules', data).then(r => r.data),
  updateMinRule: (id: string, data: Record<string, unknown>) => api.put(`/spare-parts/minimum-rules/${id}`, data).then(r => r.data),
  // Dashboard & Reports
  dashboard: () => api.get('/spare-parts/dashboard').then(r => r.data),
  consumption: (params?: Record<string, unknown>) => api.get('/spare-parts/consumption', { params }).then(r => r.data),
  traceability: (id: string) => api.get(`/spare-parts/traceability/${id}`).then(r => r.data),
  costByCategory: () => api.get('/spare-parts/dashboard/cost-by-category').then(r => r.data),
  wearPrediction: (dieId?: string) => api.get('/spare-parts/wear-prediction', { params: dieId ? { die_id: dieId } : {} }).then(r => r.data),
  costPerRegrind: (spareId: string) => api.get(`/spare-parts/${spareId}/cost-per-regrind`).then(r => r.data),
  supplierPerformance: () => api.get('/spare-parts/supplier-performance').then(r => r.data),
  // Reorder Drafts (GAP 2)
  reorderDrafts: (params?: Record<string, unknown>) => api.get('/spare-parts/reorder-drafts', { params }).then(r => r.data),
  generateReorderDrafts: () => api.post('/spare-parts/reorder-drafts/generate').then(r => r.data),
  updateDraftStatus: (id: string, status: string) => api.put(`/spare-parts/reorder-drafts/${id}/status`, null, { params: { status } }).then(r => r.data),
  // Certificates (GAP 4)
  certificates: (params?: Record<string, unknown>) => api.get('/spare-parts/certificates', { params }).then(r => r.data),
  createCertificate: (data: Record<string, unknown>) => api.post('/spare-parts/certificates', data).then(r => r.data),
  verifyCertificate: (id: string, status: string) => api.put(`/spare-parts/certificates/${id}/verify`, null, { params: { status } }).then(r => r.data),
  // KPI Dashboard & Analytics (Mig 179)
  kpiDashboard: () => api.get('/spare-parts/kpi-dashboard').then(r => r.data),
  fillRate: () => api.get('/spare-parts/fill-rate').then(r => r.data),
  obsolescence: () => api.get('/spare-parts/obsolescence').then(r => r.data),
  pressSemaphore: () => api.get('/spare-parts/press-semaphore').then(r => r.data),
  weightedAvgCost: () => api.get('/spare-parts/weighted-avg-cost').then(r => r.data),
  preventiveVsCorrective: () => api.get('/spare-parts/preventive-vs-corrective').then(r => r.data),
  updateStrokes: (id: string, data: {current_strokes: number, strokes_since_sharpening: number}) => api.put(`/spare-parts/${id}/strokes`, data).then(r => r.data),
  approveInterchangeable: (id: string) => api.put(`/spare-parts/interchangeable/${id}/approve`).then(r => r.data),
  rejectInterchangeable: (id: string, reason: string) => api.put(`/spare-parts/interchangeable/${id}/reject`, {rejection_reason: reason}).then(r => r.data),
  obsolescenceDecide: (id: string, data: {decision: string, decision_reason: string}) => api.put(`/spare-parts/obsolescence/${id}/decide`, data).then(r => r.data),
  detectObsolescence: (params?: {months_threshold?: number, min_value_eur?: number}) => api.post('/spare-parts/obsolescence/detect', params || {}).then(r => r.data),
  downtimeSpare: (data: Record<string, unknown>) => api.post('/spare-parts/downtime-spare', data).then(r => r.data),
  autoConsume: (woId: string) => api.post(`/spare-parts/auto-consume/${woId}`).then(r => r.data),
  // Lifecycle Data (Mig 182)
  lifecycleStatus: (params?: { status?: string; die_number?: string }) =>
    api.get('/api/spare-parts/lifecycle-status', { params }).then(r => r.data),
  sharpeningHistory: (spareId: string) =>
    api.get(`/api/spare-parts/${spareId}/sharpening-history`).then(r => r.data),
  registerSharpening: (spareId: string, data: { material_removed_mm: number; surface_roughness_ra?: number; result?: string; notes?: string }) =>
    api.post(`/api/spare-parts/${spareId}/register-sharpening`, data).then(r => r.data),
  movementCosts: (spareId: string) =>
    api.get(`/api/spare-parts/${spareId}/movement-costs`).then(r => r.data),
  lifecycleSignalsSummary: () =>
    api.get('/api/spare-parts/lifecycle-signals-summary').then(r => r.data),
}

// ---- Inter-Company ----
export const interCompany = {
  companies: () => api.get('/inter-company/companies').then(r => r.data),
  summary: (params?: Record<string, unknown>) => api.get('/inter-company/summary', { params }).then(r => r.data),
  marginByCompany: (params?: Record<string, unknown>) => api.get('/inter-company/margin-by-company', { params }).then(r => r.data),
  // Internal Invoices
  invoices: (params?: Record<string, unknown>) => api.get('/internal-invoices/', { params }).then(r => r.data),
  invoice: (id: string) => api.get(`/internal-invoices/${id}`).then(r => r.data),
  create: (data: Record<string, unknown>) => api.post('/internal-invoices/', data).then(r => r.data),
  autoGenerate: (ofId: string) => api.post(`/internal-invoices/auto-generate/${ofId}`).then(r => r.data),
  update: (id: string, data: Record<string, unknown>) => api.put(`/internal-invoices/${id}`, data).then(r => r.data),
  send: (id: string) => api.post(`/internal-invoices/${id}/send`).then(r => r.data),
  accept: (id: string) => api.post(`/internal-invoices/${id}/accept`).then(r => r.data),
  pay: (id: string) => api.post(`/internal-invoices/${id}/pay`).then(r => r.data),
}

// ── Images Management ───────────────────────────────────────────────────────
export const imagesApi = {
  list: (entityType: string, entityId: string, imageType?: string) =>
    api.get(`/images/${entityType}/${entityId}`, { params: imageType ? { image_type: imageType } : undefined }).then(r => r.data),
  upload: (entityType: string, entityId: string, file: File, options?: { image_type?: string; alt_text?: string; is_primary?: boolean }) => {
    const formData = new FormData()
    formData.append('file', file)
    if (options?.image_type) formData.append('image_type', options.image_type)
    if (options?.alt_text) formData.append('alt_text', options.alt_text)
    if (options?.is_primary !== undefined) formData.append('is_primary', String(options.is_primary))
    return api.post(`/images/${entityType}/${entityId}`, formData, {
      headers: { 'Content-Type': 'multipart/form-data' },
    }).then(r => r.data)
  },
  delete: (imageId: string) =>
    api.delete(`/images/${imageId}`).then(r => r.data),
  setPrimary: (imageId: string) =>
    api.put(`/images/${imageId}/primary`).then(r => r.data),
  /** URL para servir imagen por ID */
  fileUrl: (imageId: string) => `/api/images/file/${imageId}`,
}

// ── Sage ERP Integration ──
export const sageApi = {
  syncStatus: () => api.get('/sage/sync-status').then(r => r.data),
  pendingExports: (limit?: number, statusFilter?: string) =>
    api.get('/sage/pending-exports', { params: { limit, status_filter: statusFilter } }).then(r => r.data),
  entityMap: (entityName?: string, limit?: number) =>
    api.get('/sage/entity-map', { params: { entity_name: entityName, limit } }).then(r => r.data),
  syncInvoices: () => api.post('/sage/sync-invoices').then(r => r.data),
  syncSuppliers: () => api.post('/sage/sync-suppliers').then(r => r.data),
}

// ── Reports ──
export const reportsApi = {
  templates: () => api.get('/reports/templates').then(r => r.data),
  dailySummary: (targetDate?: string) =>
    api.get('/reports/daily-summary', { params: { target_date: targetDate } }).then(r => r.data),
  weeklySummary: () => api.get('/reports/weekly-summary').then(r => r.data),
  monthlySummary: () => api.get('/reports/monthly-summary').then(r => r.data),
  generate: (templateName: string, entityId: string, companyId?: number) =>
    api.get(`/reports/generate/${templateName}/${entityId}`, {
      params: { company_id: companyId },
      responseType: 'blob',
    }).then(r => r.data),
}

// ── Department Relations & CHR ──
export const departmentRelationsApi = {
  listRelations: (activeOnly?: boolean) =>
    api.get('/departments/relations', { params: { active_only: activeOnly } }).then(r => r.data),
  createRelation: (data: Record<string, unknown>) =>
    api.post('/departments/relations', data).then(r => r.data),
  deleteRelation: (id: string) =>
    api.delete(`/departments/relations/${id}`).then(r => r.data),
  departmentClients: (deptId: string) =>
    api.get(`/departments/${deptId}/clients`).then(r => r.data),
  departmentSuppliers: (deptId: string) =>
    api.get(`/departments/${deptId}/suppliers`).then(r => r.data),
  chrByDepartment: () =>
    api.get('/departments/chr').then(r => r.data),
  chrDetail: (deptId: string) =>
    api.get(`/departments/${deptId}/chr`).then(r => r.data),
}

// ── Staff Management ──
export const staffManagementApi = {
  directory: (params?: Record<string, unknown>) =>
    api.get('/staff-management/directory', { params }).then(r => r.data?.data ?? r.data),
  gdprStatus: (staffId: string) =>
    api.get(`/staff-management/${staffId}/gdpr-status`).then(r => r.data),
  anonymize: (staffId: string) =>
    api.post(`/staff-management/${staffId}/anonymize`).then(r => r.data),
  updateRetention: (staffId: string, years: number) =>
    api.put(`/staff-management/${staffId}/retention`, { years }).then(r => r.data),
  equipmentAssignments: () =>
    api.get('/staff-management/equipment-assignments').then(r => r.data),
  staffEquipment: (staffId: string) =>
    api.get(`/staff-management/${staffId}/equipment`).then(r => r.data),
  assignEquipment: (data: Record<string, unknown>) =>
    api.post('/staff-management/equipment-assignments', data).then(r => r.data),
  returnEquipment: (assignmentId: string) =>
    api.delete(`/staff-management/equipment-assignments/${assignmentId}`).then(r => r.data),
  staffCosts: (staffId: string, year?: number) =>
    api.get(`/staff-management/${staffId}/costs`, { params: { year } }).then(r => r.data),
  hourlyCost: (staffId: string) =>
    api.get(`/staff-management/${staffId}/hourly-cost`).then(r => r.data),
  addCost: (staffId: string, data: Record<string, unknown>) =>
    api.post(`/staff-management/${staffId}/costs`, data).then(r => r.data),
  computers: () =>
    api.get('/staff-management/computers').then(r => r.data),
  avgHourlyCost: (params?: Record<string, unknown>) =>
    api.get('/staff-management/avg-hourly-cost', { params }).then(r => r.data),
}

// ---- Cascade Documental ----
export const cascadeApi = {
  // Chain
  getChain: (entityType: string, entityId: string) => api.get(`/cascade/chain/${entityType}/${entityId}`).then(r => r.data),
  getDocument: (docId: string) => api.get(`/cascade/document/${docId}`).then(r => r.data),
  createDocument: (data: Record<string, unknown>) => api.post('/cascade/document', data).then(r => r.data),
  approveDocument: (docId: string) => api.put(`/cascade/document/${docId}/approve`).then(r => r.data),
  getTypes: () => api.get('/cascade/types').then(r => r.data),
  getProgress: (entityType: string, entityId: string) => api.get(`/cascade/progress/${entityType}/${entityId}`).then(r => r.data),
  // Gates
  getGates: (entityType: string, entityId: string) => api.get(`/cascade/gates/${entityType}/${entityId}`).then(r => r.data),
  evaluateGates: (entityType: string, entityId: string) => api.post(`/cascade/gates/${entityType}/${entityId}/evaluate`).then(r => r.data),
  passGate: (gateId: string, data?: Record<string, unknown>) => api.post(`/cascade/gates/${gateId}/pass`, data).then(r => r.data),
  overrideGate: (gateId: string, data: Record<string, unknown>) => api.post(`/cascade/gates/${gateId}/override`, data).then(r => r.data),
  getPressClearance: (ofId: string) => api.get(`/cascade/gates/press-clearance/${ofId}`).then(r => r.data),
  // Control Plans
  getControlPlan: (planId: string) => api.get(`/cascade/control-plans/${planId}`).then(r => r.data),
  addCharacteristic: (planId: string, data: Record<string, unknown>) => api.post(`/cascade/control-plans/${planId}/characteristics`, data).then(r => r.data),
  approveControlPlan: (planId: string) => api.put(`/cascade/control-plans/${planId}/approve`).then(r => r.data),
  // Measurements
  recordMeasurement: (data: Record<string, unknown>) => api.post('/cascade/measurements', data).then(r => r.data),
  getMeasurements: (ofId: string) => api.get(`/cascade/measurements/${ofId}`).then(r => r.data),
  // Registers
  createRegister: (data: Record<string, unknown>) => api.post('/cascade/registers', data).then(r => r.data),
  getRegisters: (ofId: string) => api.get(`/cascade/registers/${ofId}`).then(r => r.data),
  // Traceability
  getTraceability: (entityType: string, entityId: string) => api.get(`/cascade/traceability/${entityType}/${entityId}`).then(r => r.data),
  // Dashboard
  getDashboard: (params?: Record<string, unknown>) => api.get('/cascade/dashboard', { params }).then(r => r.data),
}

// ── BD Maintenance Dashboard ─────────────────────────────────────
export const maintenanceBdApi = {
  status: () => api.get('/maintenance-bd/bd-status').then(r => r.data),
  runHealthCheck: () => api.post('/maintenance-bd/run-health-check').then(r => r.data),
  alerts: (activeOnly = true) => api.get(`/maintenance-bd/bd-alerts?active_only=${activeOnly}`).then(r => r.data),
  acknowledgeAlert: (id: number) => api.put(`/maintenance-bd/bd-alerts/${id}/acknowledge`).then(r => r.data),
  generateAlerts: () => api.post('/maintenance-bd/generate-alerts').then(r => r.data),
  monthlyReport: () => api.post('/maintenance-bd/monthly-report').then(r => r.data),
  schedules: () => api.get('/maintenance-bd/schedules').then(r => r.data),
  updateSchedule: (jobName: string, data: { enabled?: boolean; start_hour?: number; start_minute?: number; freq_type?: number; freq_interval?: number }) =>
    api.put(`/maintenance-bd/schedules/${encodeURIComponent(jobName)}`, data).then(r => r.data),
  reports: (page = 1, pageSize = 20, operationType?: string) =>
    api.get(`/maintenance-bd/reports?page=${page}&page_size=${pageSize}${operationType ? `&operation_type=${operationType}` : ''}`).then(r => r.data),
  reportDetail: (id: number) => api.get(`/maintenance-bd/reports/${id}`).then(r => r.data),
  runJob: (jobName: string) => api.put(`/maintenance-bd/run-job/${encodeURIComponent(jobName)}`).then(r => r.data),
  summary: () => api.get('/maintenance-bd/maintenance-summary').then(r => r.data),
}

// ── Convenio Colectivo Siderometalúrgico ─────────────────────────
export const convenio = {
  salaryGroups: () => api.get('/convenio/salary-groups').then(r => r.data),
  salaryGroup: (id: string) => api.get(`/convenio/salary-groups/${id}`).then(r => r.data),
  staffBreakdown: (params?: Record<string, unknown>) => api.get('/convenio/staff-breakdown', { params }).then(r => r.data),
  summary: () => api.get('/convenio/summary').then(r => r.data),
  assignGroup: (staffId: string, data: { salary_group_id: string; voluntary_improvement_monthly_eur?: number | null }) =>
    api.put(`/convenio/staff/${staffId}/salary-group`, data).then(r => r.data),
  staffSalary: (staffId: string) => api.get(`/convenio/staff/${staffId}/salary`).then(r => r.data),
  bulkAssign: (salaryGroupId: string, opts?: { only_unassigned?: boolean; department_id?: string }) =>
    api.put('/convenio/bulk-assign', null, { params: { salary_group_id: salaryGroupId, ...opts } }).then(r => r.data),
}

// ── Wire EDM Calculator ─────────────────────────────────────────
export const wireEdm = {
  calculations: (params?: Record<string, unknown>) =>
    api.get('/wire-edm/calculations', { params }).then(r => r.data),
  materials: () => api.get('/wire-edm/materials').then(r => r.data),
  machines: () => api.get('/wire-edm/machines').then(r => r.data),
  speedPresets: () => api.get('/wire-edm/speed-presets').then(r => r.data),
  createCalc: (data: Record<string, unknown>) =>
    api.post('/wire-edm/calculations', data).then(r => r.data),
  deleteCalc: (id: string) => api.delete(`/wire-edm/calculations/${id}`).then(r => r.data),
  machineSpeeds: (machineId: string) =>
    api.get(`/wire-edm/machines/${machineId}/speeds`).then(r => r.data),
  updateMachineSpeeds: (machineId: string, data: Record<string, unknown>[]) =>
    api.put(`/wire-edm/machines/${machineId}/speeds`, data).then(r => r.data),
  interpolateSpeed: (machineId: string, height: number, passType: string) =>
    api.get(`/wire-edm/machines/${machineId}/interpolate-speed`, { params: { height_mm: height, pass_type: passType } }).then(r => r.data),
  analyzeFiles: (files: File[]) => {
    const formData = new FormData()
    files.forEach(f => formData.append('files', f))
    return api.post('/wire-edm/analyze-files', formData, {
      headers: { 'Content-Type': 'multipart/form-data' },
      timeout: 120000,
    }).then(r => r.data)
  },
}

// ── Andon IoT ─────────────────────────────────────────────────────────────
export const andon = {
  call: (params: {
    event_category: string
    urgency: string
    machine_id?: string
    message?: string
  }) => api.post('/andon/call', params).then(r => r.data) as Promise<{ andon_event_id: string; message: string }>,

  getActive: (companyId?: string) =>
    api.get('/andon/active', { params: companyId ? { company_id: companyId } : undefined })
       .then(r => r.data),

  acknowledge: (andonId: string, acknowledgedBy: string) =>
    api.put(`/andon/${andonId}/acknowledge`, { acknowledged_by: acknowledgedBy }).then(r => r.data),

  resolve: (andonId: string, resolutionNotes?: string) =>
    api.put(`/andon/${andonId}/resolve`, { resolution_notes: resolutionNotes }).then(r => r.data),

  iotFilter: (params: {
    department_id: string
    machine_id?: string
    event_type: string
    severity: string
    payload_json?: unknown
  }) => api.post('/andon/iot/filter', params).then(r => r.data),
}

// ── Triple Check ──────────────────────────────────────────────────────────
export const tripleCheck = {
  evaluate: (params: { entity_type: string; entity_id: string }) =>
    api.post('/triple-check/evaluate', params).then(r => r.data),

  plcArmRequest: (params: { machine_id: string; entity_type: string; entity_id: string }) =>
    api.post('/triple-check/plc-arm-request', params).then(r => r.data),

  history: (machineId: string, days = 7) =>
    api.get('/triple-check/history', { params: { machine_id: machineId, days } }).then(r => r.data),
}

// ── Dashboards por rol (V243) ──────────────────────────────────────────────
export const roleDashboards = {
  operator:   () => api.get('/dashboard/role/operator').then(r => r.data),
  supervisor: () => api.get('/dashboard/role/supervisor').then(r => r.data),
  controller: () => api.get('/dashboard/role/controller').then(r => r.data),
  auditor:    () => api.get('/dashboard/role/auditor').then(r => r.data),
  director:   () => api.get('/dashboard/role/director').then(r => r.data),
  admin:      () => api.get('/dashboard/role/admin').then(r => r.data),
  alerts:     () => api.get('/dashboard/alerts/active').then(r => r.data),
}

// ── Nexus Fractal Queues (Sprint 3) ──────────────────────────────────────────
export const nexusApi = {
  // Nivel 1 — Departamento
  enqueue: (data: {
    department_id: string
    task_type: string
    priority?: number
    payload_json?: Record<string, unknown>
    assigned_to?: string
    machine_id?: string
  }) => api.post('/nexus/department/enqueue', data).then(r => r.data),

  nexusGetNext: (departmentId: string) =>
    api.post(`/nexus/department/get-next/${departmentId}`).then(r => r.data),

  departmentQueue: (departmentId: string, params?: { limit?: number; status?: string }) =>
    api.get(`/nexus/department/${departmentId}/queue`, { params }).then(r => r.data),

  // Nivel 2 — Empresa
  nexusDetectBottleneck: (companyId: string, threshold = 20) =>
    api.post(`/nexus/company/detect-bottleneck/${companyId}`, null, {
      params: { threshold },
    }).then(r => r.data),

  companyQueue: (companyId: string, params?: { limit?: number }) =>
    api.get(`/nexus/company/${companyId}/queue`, { params }).then(r => r.data),

  // Nivel 3 — Holding
  nexusConsolidate: (data?: { company_id?: string }) =>
    api.post('/nexus/holding/consolidate', data || {}).then(r => r.data),

  nexusOrchestrate: () =>
    api.post('/nexus/holding/orchestrate').then(r => r.data),

  holdingQueue: (params?: { limit?: number }) =>
    api.get('/nexus/holding/queue', { params }).then(r => r.data),

  // Salud global
  nexusQueueHealth: () =>
    api.get('/nexus/queue-health').then(r => r.data),
}

// ── Notary RFC 3161 (Sprint 3) ────────────────────────────────────────────────
export const notaryApi = {
  notaryValidate: (data: {
    level_scope: string
    scope_id: string
    entity_type: string
    entity_id: string
    validation_type: string
    validation_result: string
    validation_method: string
    evidence_payload?: Record<string, unknown>
  }) => api.post('/notary/validate', data).then(r => r.data),

  notaryTimestampSeal: (data: {
    entity_type: string
    entity_id: string
    content_hash?: string
    tsa_url?: string
  }) => api.post('/notary/timestamp/seal', data).then(r => r.data),

  notaryVerifyChain: (data?: { limit?: number }) =>
    api.post('/notary/verify-chain', data || {}).then(r => r.data),

  notaryGetValidations: (params?: {
    entity_type?: string
    entity_id?: string
    limit?: number
  }) => api.get('/notary/validations', { params }).then(r => r.data),

  notaryDashboard: (companyId?: string) =>
    api.get('/notary/dashboard', {
      params: companyId ? { company_id: companyId } : {},
    }).then(r => r.data),

  notaryAuditConsolidated: (params?: { days?: number; company_id?: string }) =>
    api.get('/notary/audit-consolidated', { params }).then(r => r.data),
}

// ── Dashboards V243 fractal completo (Sprint 3) ───────────────────────────────
export const dashboardsV243Api = {
  operator: () =>
    api.get('/dashboard/role/operator').then(r => r.data),
  supervisor: (companyId?: string) =>
    api.get('/dashboard/role/supervisor', {
      params: companyId ? { company_id: companyId } : {},
    }).then(r => r.data),
  controller: () =>
    api.get('/dashboard/role/controller').then(r => r.data),
  dashboardAuditor: () =>
    api.get('/dashboard/role/auditor').then(r => r.data),
  director: () =>
    api.get('/dashboard/role/director').then(r => r.data),
  admin: () =>
    api.get('/dashboard/role/admin').then(r => r.data),
  alertsActive: (params?: { severity?: string; limit?: number }) =>
    api.get('/dashboard/alerts/active', { params }).then(r => r.data),
  fractalCompliance: (params?: { company_id?: string }) =>
    api.get('/dashboard/fractal-compliance', { params }).then(r => r.data),
}

// ── WebAuthn FIDO2 Real (Sprint 4) ───────────────────────────────────────────
export const webauthnApi = {
  /** Paso 1 registro: obtener challenge y opciones del servidor */
  registerBegin: (staffId: string) =>
    api.post('/webauthn/register/begin', { staff_id: staffId }).then(r => r.data),

  /** Paso 2 registro: enviar attestation y confirmar credencial */
  registerComplete: (data: {
    staff_id: string
    credential_id: string
    client_data_json: string
    attestation_object: string
    public_key_cose: string
    authenticator_data: string
    device_name?: string
  }) => api.post('/webauthn/register/complete', data).then(r => r.data),

  /** Paso 1 autenticación: obtener challenge + allowed credentials */
  authenticateBegin: (staffId?: string) =>
    api.post('/webauthn/authenticate/begin', { staff_id: staffId ?? null }).then(r => r.data),

  /** Paso 2 autenticación: verificar assertion */
  authenticateComplete: (data: {
    credential_id: string
    client_data_json: string
    authenticator_data: string
    signature: string
    user_handle?: string
  }) => api.post('/webauthn/authenticate/complete', data).then(r => r.data),

  /** Lista credenciales WebAuthn activas del operario */
  credentialsList: (staffId: string) =>
    api.get(`/webauthn/credentials/${staffId}`).then(r => r.data),

  /** Revoca una credencial WebAuthn */
  credentialsRevoke: (credentialId: string, data: { reason?: string; requester_id?: string }) =>
    api.post(`/webauthn/credentials/revoke/${encodeURIComponent(credentialId)}`, data).then(r => r.data),
}

// ── GDPR Workflow (Sprint 4) ──────────────────────────────────────────────────
export const gdprApi = {
  /** Anonimiza datos personales del operario (L4+) */
  anonymize: (staffId: string, data: { requester_id: string; reason: string }) =>
    api.post(`/gdpr/anonymize/${staffId}`, data).then(r => r.data),

  /** Obtiene pseudónimo GDPR del operario */
  pseudonym: (staffId: string) =>
    api.get(`/gdpr/staff/${staffId}/pseudonym`).then(r => r.data),

  /** Registra consentimiento GDPR */
  consentGrant: (data: {
    staff_id: string
    consent_type: string
    evidence_url?: string
    notes?: string
    valid_until?: string
  }) => api.post('/gdpr/consent/grant', data).then(r => r.data),

  /** Revoca un consentimiento GDPR */
  consentRevoke: (consentId: number, data?: { revocation_reason?: string }) =>
    api.post(`/gdpr/consent/revoke/${consentId}`, data ?? {}).then(r => r.data),

  /** Lista consentimientos del operario */
  listConsents: (staffId: string, activeOnly = false) =>
    api.get(`/gdpr/consents/${staffId}`, { params: { active_only: activeOnly } }).then(r => r.data),

  /** Lista solicitudes de borrado de datos */
  listErasureRequests: (params?: { company_id?: string; status_filter?: string; limit?: number }) =>
    api.get('/gdpr/erasure-requests', { params }).then(r => r.data),

  /** Crea solicitud de borrado (derecho al olvido) */
  createErasureRequest: (data: { staff_id: string; reason: string; requested_by_staff?: boolean }) =>
    api.post('/gdpr/erasure-request', data).then(r => r.data),

  /** Dashboard de métricas GDPR */
  dashboard: (companyId?: string) =>
    api.get('/gdpr/dashboard', { params: { company_id: companyId } }).then(r => r.data),
}

// ── Tipificación Tiempo V247 (Sprint 4) ──────────────────────────────────────
export const sessionsApi = {
  /** Cambia la categoría de tiempo de la sesión activa */
  changeTimeCategory: (sessionId: string, data: { operator_id: string; new_category: string; notes?: string }) =>
    api.put(`/sessions/${sessionId}/time-category`, data).then(r => r.data),

  /** Obtiene desglose de tiempo por categoría de la sesión */
  timeSegments: (sessionId: string) =>
    api.get(`/sessions/${sessionId}/time-segments`).then(r => r.data),
}

// ── IA HITL V247 (Sprint 4) ───────────────────────────────────────────────────
export const aiHitlApi = {
  /** Crea sugerencia IA pendiente de revisión */
  createSuggestion: (data: {
    suggestion_type: string
    target_entity_type: string
    target_entity_id?: string
    ai_model: string
    confidence: number
    payload: Record<string, unknown>
    rationale?: string
    ttl_hours?: number
    company_id?: string
  }) => api.post('/ai/suggestions/create', data).then(r => r.data),

  /** Lista sugerencias pendientes de revisión */
  suggestionsPending: (params?: { company_id?: string; suggestion_type?: string; limit?: number }) =>
    api.get('/ai/suggestions/pending', { params }).then(r => r.data),

  /** Revisa una sugerencia IA (aprueba/rechaza/edita/escala) */
  reviewSuggestion: (id: number, data: {
    reviewer_id: string
    action: 'approved' | 'rejected' | 'edited' | 'escalated'
    reason?: string
    edited_payload?: Record<string, unknown>
  }) => api.post(`/ai/suggestions/${id}/review`, data).then(r => r.data),
}

// ── RRHH ILUO API (Sprint 4, para ILUODashboard) ─────────────────────────────
export const rrhhIluoApi = {
  /** Matriz ILUO: operarios × fases con nivel */
  matrix: (params?: { company_id?: string; department?: string; expired_only?: boolean }) =>
    api.get('/rrhh/iluo/matrix', { params }).then(r => r.data),

  /** Certifica un nuevo nivel ILUO para un operario */
  certifyLevel: (data: {
    staff_id: string
    phase_code: string
    iluo_level: string
    notes?: string
  }) => api.post('/rrhh/iluo/certify', data).then(r => r.data),
}

// ---- Master Data — CSR Requirements + Interchangeability Groups ----
export const masterApi = {
  csrRequirements: () => api.get('/master/csr-requirements').then(r => r.data),
  interchangeabilityGroups: () => api.get('/engineering/interchangeability-groups').then(r => r.data),
  interchangeabilityGroupMembers: (groupId: string) =>
    api.get(`/engineering/interchangeability-groups/${groupId}/members`).then(r => r.data),
}

export default api
