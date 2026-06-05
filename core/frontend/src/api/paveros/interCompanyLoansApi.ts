/**
 * interCompanyLoansApi.ts
 * Préstamos cross-empresa PaverOS — conectado a endpoints REALES.
 * ADR-004 Decisión 17: préstamos cross-empresa permitidos y auditables.
 * ADR-004 Decisión 18: fecha límite devolución obligatoria.
 * ADR-004 Decisión 20 (Zero-Typing): empleados solo seleccionan de maestros.
 *
 * Backend: GET/POST /api/v1/paveros/inter-company-loans
 *          POST /api/v1/paveros/inter-company-loans/{id}/{accion}
 *
 * NOTA DE TIPO: El schema real (InterCompanyLoanResponse) difiere del mock:
 *   - empresa_prestamista / empresa_prestataria  → from_company_id / to_company_id (int)
 *   - item_codigo / item_descripcion            → component_instance_id (UUID)
 *   - dias_restantes                            → calculado aquí en cliente
 *   - razon_emergencia                          → reason
 *   - fecha_solicitud                           → created_at
 *   - fecha_limite_devolucion                   → expected_return_date
 * El tipo InterCompanyLoan de los mocks se mantiene SOLO para fallback.
 * Cualquier componente que consuma este API debería adaptarse al tipo real
 * InterCompanyLoanReal cuando los mocks se eliminen definitivamente.
 */

import api, { getErrorMessage } from '../../services/api'
import { logger } from '../../utils/logger'
import { MOCK_INTER_COMPANY_LOANS } from '../../mocks/paverosDashboardMocks'
import type { InterCompanyLoan, EstadoPrestamo } from '../../mocks/paverosDashboardMocks'

// ─── Tipos del backend REAL ───────────────────────────────────────────────────

/** Estado real del préstamo según LoanStatusEnum del backend. */
export type LoanStatusReal =
  | 'pending'
  | 'approved'
  | 'shipped'
  | 'received'
  | 'returned'
  | 'consumed'
  | 'overdue'

/**
 * Respuesta real de InterCompanyLoanResponse (schemas/paveros.py).
 * Se expone para componentes que quieran migrar al tipo real.
 */
export interface InterCompanyLoanReal {
  id: string
  component_instance_id: string     // UUID del component_instance prestado
  from_company_id: number            // ID numérico empresa prestamista
  to_company_id: number              // ID numérico empresa prestataria
  quantity: number
  status: LoanStatusReal
  expected_return_date: string       // ISO date (YYYY-MM-DD)
  actual_return_date: string | null
  reason: string
  requested_by: string | null        // UUID usuario solicitante
  authorized_by: string | null       // UUID usuario autorizador
  created_at: string | null          // ISO datetime
  modified_at: string | null
}

/**
 * Mapea InterCompanyLoanReal al tipo mock InterCompanyLoan para compatibilidad
 * con los componentes UI actuales que esperan los campos del mock.
 *
 * ADVERTENCIA: empresa_prestamista / empresa_prestataria no pueden derivarse
 * de from_company_id / to_company_id sin un lookup de empresas; se rellena
 * con el ID como string como placeholder hasta que el componente migre.
 */
function mapRealToMockLoan(r: InterCompanyLoanReal): InterCompanyLoan {
  const hoy = new Date()
  const limite = new Date(r.expected_return_date)
  const diff_ms = limite.getTime() - hoy.getTime()
  const dias_restantes = Math.round(diff_ms / (1000 * 60 * 60 * 24))

  // Traducción de estados: 'shipped' del backend → 'in_transit' del mock
  const estadoMap: Record<LoanStatusReal, EstadoPrestamo> = {
    pending:  'requested',
    approved: 'approved',
    shipped:  'in_transit',
    received: 'received',
    returned: 'returned',
    consumed: 'consumed',
    overdue:  'overdue',
  }

  return {
    id: r.id,
    // El backend no guarda empresa como string — usamos el ID como label provisional
    empresa_prestamista: `Empresa-${r.from_company_id}` as 'Paver' | 'Relem' | 'Fontime',
    empresa_prestataria: `Empresa-${r.to_company_id}` as 'Paver' | 'Relem' | 'Fontime',
    // El backend trabaja con UUIDs de instancia — no con codigo+descripcion de item
    item_codigo: r.component_instance_id,
    item_descripcion: `Instancia ${r.component_instance_id.slice(0, 8)}…`,
    cantidad: r.quantity,
    estado: estadoMap[r.status] ?? 'requested',
    fecha_solicitud: r.created_at?.split('T')[0] ?? '',
    fecha_limite_devolucion: r.expected_return_date,
    razon_emergencia: r.reason,
    dias_restantes,
  }
}

// ─── Tipos de parámetros exportados ──────────────────────────────────────────

export type EmpresaPaverOS = 'Paver' | 'Relem' | 'Fontime'

export interface ListLoansParams {
  estado?: EstadoPrestamo | 'all'
  empresa_prestamista?: EmpresaPaverOS
  empresa_prestataria?: EmpresaPaverOS
  incluir_retornados?: boolean
}

export interface CreateLoanData {
  item_codigo: string
  item_descripcion: string
  cantidad: number
  empresa_prestamista: EmpresaPaverOS
  empresa_prestataria: EmpresaPaverOS
  fecha_limite_devolucion: string   // ISO date, max 6 meses desde hoy
  razon_emergencia: string
}

export interface LoanStatusAction {
  accion: 'approve' | 'mark_sent' | 'mark_received' | 'mark_returned' | 'mark_consumed'
}

export interface LoansListResponse {
  items: InterCompanyLoan[]
  total: number
  overdue_count: number
}

// ─── Traducción de acciones mock → acciones backend ──────────────────────────

/** Traduce la acción en formato mock al segmento de URL del backend real. */
const accionToEndpoint: Record<LoanStatusAction['accion'], string> = {
  approve:        'approve',
  mark_sent:      'ship',
  mark_received:  'receive',
  mark_returned:  'return',
  mark_consumed:  'consume',
}

// ─── Traducción de estados mock → parámetro ?status= del backend ─────────────

const estadoMockToReal: Partial<Record<EstadoPrestamo, LoanStatusReal>> = {
  requested:  'pending',
  approved:   'approved',
  in_transit: 'shipped',
  received:   'received',
  returned:   'returned',
  consumed:   'consumed',
  overdue:    'overdue',
}

// ─── Funciones API ────────────────────────────────────────────────────────────

/**
 * Devuelve los préstamos filtrados.
 * ADR-004 §17: auditable — siempre se muestran todos los estados salvo retornados
 * (que se ocultan por defecto para no saturar la vista).
 *
 * Endpoint real: GET /paveros/inter-company-loans?status=
 */
export async function listLoans(params: ListLoansParams = {}): Promise<LoansListResponse> {
  try {
    // Construir parámetros de query para el backend real
    const queryParams: Record<string, string | undefined> = {}

    if (params.estado && params.estado !== 'all') {
      queryParams.status = estadoMockToReal[params.estado]
    } else if (!params.incluir_retornados) {
      // El backend no filtra retornados por defecto — lo hacemos en cliente
      // (no enviamos status para traer todos y filtrar aquí)
    }

    const response = await api.get('/paveros/inter-company-loans', { params: queryParams })
    const rawItems: InterCompanyLoanReal[] = Array.isArray(response.data) ? response.data : []

    // Aplicar filtro de retornados en cliente si procede
    let mapped = rawItems.map(mapRealToMockLoan)
    if (!params.incluir_retornados && (!params.estado || params.estado === 'all')) {
      mapped = mapped.filter(l => l.estado !== 'returned')
    }

    const overdue_count = rawItems.filter(l => l.status === 'overdue').length

    return { items: mapped, total: mapped.length, overdue_count }
  } catch (err: any) {
    if (err?.response?.status === 404 || err?.response?.status === 503) {
      logger.dev.warn('[PaverOS API no disponible] listLoans usando mocks. Error:', getErrorMessage(err))
      return _mockListLoans(params)
    }
    throw err
  }
}

/**
 * Crea un nuevo préstamo cross-empresa.
 * ADR-004 §18: fecha_limite_devolucion obligatoria, máximo 6 meses.
 *
 * NOTA: El backend real requiere component_instance_id (UUID), no item_codigo.
 * Mientras los componentes UI sigan usando item_codigo (string), este endpoint
 * lo envía como component_instance_id y el backend lo validará.
 * Si el valor no es un UUID válido, el backend devolverá 422 (validación Pydantic).
 *
 * TODO: cuando los componentes UI migren, sustituir CreateLoanData por
 * InterCompanyLoanCreateRequest real que use component_instance_id (UUID).
 *
 * Endpoint real: POST /paveros/inter-company-loans
 */
export async function createLoan(data: CreateLoanData): Promise<InterCompanyLoan> {
  // Validaciones cliente (espejo de las del backend para feedback rápido)
  const hoy = new Date()
  const limite = new Date(data.fecha_limite_devolucion)
  const diff_ms = limite.getTime() - hoy.getTime()
  const diff_dias = diff_ms / (1000 * 60 * 60 * 24)

  if (diff_dias < 1) throw new Error('La fecha límite debe ser al menos mañana')
  if (diff_dias > 183) throw new Error('La fecha límite no puede superar 6 meses')
  if (data.empresa_prestamista === data.empresa_prestataria) {
    throw new Error('Prestamista y prestataria no pueden ser la misma empresa')
  }
  if (!data.razon_emergencia?.trim()) {
    throw new Error('La razón de emergencia es obligatoria')
  }

  try {
    // Mapear al payload del backend real
    const payload = {
      component_instance_id: data.item_codigo,  // hasta que UI use UUID real
      from_company_id: _empresaNameToId(data.empresa_prestamista),
      to_company_id: _empresaNameToId(data.empresa_prestataria),
      quantity: data.cantidad,
      expected_return_date: data.fecha_limite_devolucion,
      reason: data.razon_emergencia,
    }

    const response = await api.post('/paveros/inter-company-loans', payload)
    return mapRealToMockLoan(response.data as InterCompanyLoanReal)
  } catch (err: any) {
    if (err?.response?.status === 404 || err?.response?.status === 503) {
      logger.dev.warn('[PaverOS API no disponible] createLoan usando mocks. Error:', getErrorMessage(err))
      return _mockCreateLoan(data)
    }
    throw err
  }
}

/**
 * Avanza el estado de un préstamo según la acción indicada.
 * Máquina de estados: pending→approved→shipped→received→returned|consumed
 *
 * Endpoint real: POST /paveros/inter-company-loans/{id}/{accion}
 */
export async function updateLoanStatus(
  id: string,
  action: LoanStatusAction
): Promise<InterCompanyLoan> {
  const endpoint = accionToEndpoint[action.accion]
  try {
    // El backend espera un payload opcional (notes, returned_qty, consumed_qty)
    const response = await api.post(`/paveros/inter-company-loans/${id}/${endpoint}`, {})

    // La respuesta de las acciones es un objeto de confirmación, no el préstamo completo:
    // { status: "updated", loan_id, action, new_status }
    // Necesitamos releer el préstamo para devolver el tipo completo.
    if (response.data?.loan_id) {
      const loanResponse = await api.get('/paveros/inter-company-loans', {
        params: { /* no filtramos, buscamos en cliente */ },
      })
      const rawItems: InterCompanyLoanReal[] = Array.isArray(loanResponse.data) ? loanResponse.data : []
      const updated = rawItems.find(l => l.id === id)
      if (updated) return mapRealToMockLoan(updated)
    }

    // Si no podemos releer el préstamo, devolvemos un objeto mínimo
    return _mockUpdateLoanStatus(id, action)
  } catch (err: any) {
    if (err?.response?.status === 404 || err?.response?.status === 503) {
      logger.dev.warn('[PaverOS API no disponible] updateLoanStatus usando mocks. Error:', getErrorMessage(err))
      return _mockUpdateLoanStatus(id, action)
    }
    throw err
  }
}

// ─── Helpers privados ─────────────────────────────────────────────────────────

/**
 * Mapeo provisional de nombre de empresa a ID numérico.
 * TODO: sustituir por lookup dinámico cuando /paveros/companies esté disponible.
 */
function _empresaNameToId(empresa: EmpresaPaverOS): number {
  const mapa: Record<EmpresaPaverOS, number> = { Paver: 1, Relem: 2, Fontime: 3 }
  return mapa[empresa] ?? 1
}

// ─── Implementaciones mock (solo para fallback 404/503) ──────────────────────

function _mockListLoans(params: ListLoansParams): LoansListResponse {
  let items = [...MOCK_INTER_COMPANY_LOANS]
  if (params.estado && params.estado !== 'all') {
    items = items.filter(l => l.estado === params.estado)
  } else if (!params.incluir_retornados) {
    items = items.filter(l => l.estado !== 'returned')
  }
  if (params.empresa_prestamista) {
    items = items.filter(l => l.empresa_prestamista === params.empresa_prestamista)
  }
  if (params.empresa_prestataria) {
    items = items.filter(l => l.empresa_prestataria === params.empresa_prestataria)
  }
  const overdue_count = MOCK_INTER_COMPANY_LOANS.filter(l => l.estado === 'overdue').length
  return { items, total: items.length, overdue_count }
}

function _mockCreateLoan(data: CreateLoanData): InterCompanyLoan {
  const hoy = new Date()
  const limite = new Date(data.fecha_limite_devolucion)
  const diff_dias = Math.round((limite.getTime() - hoy.getTime()) / (1000 * 60 * 60 * 24))
  const nuevo: InterCompanyLoan = {
    id: `loan-${Date.now()}`,
    ...data,
    cantidad: data.cantidad,
    estado: 'requested',
    fecha_solicitud: hoy.toISOString().split('T')[0],
    dias_restantes: diff_dias,
  }
  MOCK_INTER_COMPANY_LOANS.unshift(nuevo)
  return { ...nuevo }
}

function _mockUpdateLoanStatus(id: string, action: LoanStatusAction): InterCompanyLoan {
  const found = MOCK_INTER_COMPANY_LOANS.find(l => l.id === id)
  if (!found) throw new Error(`Préstamo ${id} no encontrado`)
  const transiciones: Record<LoanStatusAction['accion'], EstadoPrestamo> = {
    approve:        'approved',
    mark_sent:      'in_transit',
    mark_received:  'received',
    mark_returned:  'returned',
    mark_consumed:  'consumed',
  }
  found.estado = transiciones[action.accion]
  if (found.estado === 'returned' || found.estado === 'consumed') {
    found.dias_restantes = 0
  }
  return { ...found }
}
