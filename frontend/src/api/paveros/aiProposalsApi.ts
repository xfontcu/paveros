/**
 * aiProposalsApi.ts
 * Propuestas de IA del dominio Recambios PaverOS.
 * ADR-004 Decisión 19: IA sugiere, Ingeniería/Responsable aprueba (HITL siempre).
 * ADR-004 Decisión 4 (norma oro): IA propone, humano decide — nunca automatizar sin firma.
 *
 * ─── ESTRATEGIA DE CONEXIÓN ──────────────────────────────────────────────────
 * No existe una tabla ai_proposals propia en PaverOS Fase 1.
 * Las "propuestas de IA" se mapean a master.master_data_requests, que es el
 * mecanismo Zero-Typing de escalado (ADR-004 §20-21).
 *
 * Endpoints REALES conectados:
 *   listProposals  → GET  /paveros/master-data-requests?status=pending
 *   decideProposal → POST /paveros/master-data-requests/{id}/resolve
 *
 * Endpoints SIN implementación backend (mantenidos con mock + TODO):
 *   getEvidence    → No hay endpoint específico de evidencia. Mantiene mock.
 *                    TODO: conectar a GET /ai/proposals/{id}/evidence si se crea.
 *
 * ─── DESAJUSTE DE TIPO DOCUMENTADO ──────────────────────────────────────────
 * AIProposal (tipo mock) ≠ MasterDataRequestResponse (tipo real).
 * Los campos no disponibles en el backend se rellenan con valores por defecto:
 *   tipo           → derivado de triggered_by_operation (heurística, ver _inferTipo)
 *   categoria      → 'recambio' por defecto (no existe en master_data_requests)
 *   titulo         → requested_value (lo más cercano disponible)
 *   resumen        → context_description ?? ''
 *   score_confianza → 0 (no existe en master_data_requests)
 *   modelo_ia      → 'Zero-Typing System' (es un proceso humano-IA, no un modelo)
 *   evidence_data  → {} (sin endpoint de evidencia)
 *   input_data     → { table_name, triggered_by_operation }
 *   decision       → derivado de status (resolved→approved, rejected→rejected)
 *
 * TODO: cuando exista un endpoint específico de ai.action_proposals,
 * revisar este mapeo y sustituir por llamada directa.
 */

import api, { getErrorMessage } from '../../services/api'
import { logger } from '../../utils/logger'
import { MOCK_AI_PROPOSALS } from '../../mocks/paverosDashboardMocks'
import type { AIProposal, DecisionHumana, CategoriaRecambio } from '../../mocks/paverosDashboardMocks'

// ─── Tipo real del backend ────────────────────────────────────────────────────

/** MasterDataRequestResponse (schemas/paveros.py). */
interface MasterDataRequestReal {
  id: string
  table_name: string
  requested_value: string
  context_description: string | null
  triggered_by_operation: string | null
  status: 'pending' | 'in_review' | 'resolved' | 'rejected'
  requested_by: string | null
  responsible_notified: boolean
  resolved_by: string | null
  resolved_at: string | null
  resolution_notes: string | null
  created_at: string | null
}

// ─── Interfaces públicas ──────────────────────────────────────────────────────

export interface ListProposalsParams {
  categoria?: CategoriaRecambio | 'all'
  estado?: 'pending' | 'decided' | 'all'
  tipo?: AIProposal['tipo']
}

export interface DecisionPayload {
  decision: DecisionHumana
  rationale?: string
}

export interface ProposalListResponse {
  items: AIProposal[]
  total: number
}

// ─── Mappers real → mock ──────────────────────────────────────────────────────

/**
 * Infiere el tipo de propuesta IA a partir del campo triggered_by_operation.
 * Heurística provisional — mejorar cuando exista endpoint propio de ai.action_proposals.
 */
function _inferTipo(op: string | null): AIProposal['tipo'] {
  if (!op) return 'reorder_recommendation'
  const lower = op.toLowerCase()
  if (lower.includes('wear') || lower.includes('desgaste')) return 'wear_alert'
  if (lower.includes('reorder') || lower.includes('pedido') || lower.includes('stock')) return 'reorder_recommendation'
  if (lower.includes('scrap') || lower.includes('chatarrizar')) return 'scrap_recommendation'
  if (lower.includes('minmax') || lower.includes('min_max') || lower.includes('nivel')) return 'min_max_adjustment'
  if (lower.includes('interchange') || lower.includes('intercamb')) return 'interchange_candidate'
  return 'reorder_recommendation'
}

/**
 * Mapea MasterDataRequestReal al tipo AIProposal del mock.
 * Ver documentación de desajustes de tipo en la cabecera del archivo.
 */
function mapRealToMockProposal(r: MasterDataRequestReal): AIProposal {
  const estadoMap: Record<MasterDataRequestReal['status'], AIProposal['estado']> = {
    pending:   'pending',
    in_review: 'pending',   // en revisión → sigue pendiente de decisión humana
    resolved:  'decided',
    rejected:  'decided',
  }

  const decisionMap: Partial<Record<MasterDataRequestReal['status'], DecisionHumana>> = {
    resolved: 'approved',
    rejected: 'rejected',
  }

  return {
    id: r.id,
    tipo: _inferTipo(r.triggered_by_operation),
    categoria: 'recambio',             // no existe en master_data_requests — default
    titulo: r.requested_value,
    resumen: r.context_description ?? r.triggered_by_operation ?? '',
    score_confianza: 0,               // no existe en master_data_requests
    modelo_ia: 'Zero-Typing System',  // no es un modelo IA sino el sistema de escalado
    fecha_creacion: r.created_at ?? new Date().toISOString(),
    estado: estadoMap[r.status] ?? 'pending',
    decision: decisionMap[r.status],
    evidence_data: {},                 // sin endpoint de evidencia
    input_data: {
      table_name: r.table_name,
      triggered_by_operation: r.triggered_by_operation,
      requested_by: r.requested_by,
    },
  }
}

// ─── Funciones API ────────────────────────────────────────────────────────────

/**
 * Devuelve las propuestas de IA filtradas según parámetros.
 * ADR-004 §19: Solo Ingeniería puede aprobar intercambiabilidad.
 *
 * Endpoint real: GET /paveros/master-data-requests?status=pending
 *
 * NOTA: el filtro por categoria y tipo no tiene soporte en el backend real —
 * se aplica en cliente sobre el resultado.
 */
export async function listProposals(params: ListProposalsParams = {}): Promise<ProposalListResponse> {
  try {
    // Traducimos el estado mock ('pending'/'decided') al parámetro real
    const queryParams: Record<string, string | undefined> = {}
    if (params.estado && params.estado !== 'all') {
      // 'pending' → status=pending (también queremos in_review)
      // 'decided' → no hay filtro directo: traemos todos y filtramos en cliente
      if (params.estado === 'pending') {
        queryParams.status = 'pending'
      }
      // para 'decided' no enviamos status y filtramos en cliente
    }

    const response = await api.get('/paveros/master-data-requests', { params: queryParams })
    const rawItems: MasterDataRequestReal[] = Array.isArray(response.data)
      ? response.data
      : response.data?.items ?? []

    let mapped = rawItems.map(mapRealToMockProposal)

    // Filtros en cliente
    if (params.categoria && params.categoria !== 'all') {
      mapped = mapped.filter(p => p.categoria === params.categoria)
    }
    if (params.estado && params.estado !== 'all') {
      mapped = mapped.filter(p => p.estado === params.estado)
    }
    if (params.tipo) {
      mapped = mapped.filter(p => p.tipo === params.tipo)
    }

    return { items: mapped, total: mapped.length }
  } catch (err: any) {
    if (err?.response?.status === 404 || err?.response?.status === 503) {
      logger.dev.warn('[PaverOS API no disponible] listProposals usando mocks. Error:', getErrorMessage(err))
      return _mockListProposals(params)
    }
    throw err
  }
}

/**
 * Registra la decisión humana sobre una propuesta (aprobada/rechazada/diferida).
 * ADR-004 §4: IA propone, humano decide — nunca automatizar sin firma.
 *
 * Endpoint real: POST /paveros/master-data-requests/{id}/resolve
 *
 * NOTA: el backend solo acepta resolution='approved' o 'rejected'.
 * La decisión 'deferred' no existe en MasterDataResolveRequest — se mapea
 * a 'rejected' con nota específica hasta que el backend soporte deferral.
 */
export async function decideProposal(
  id: string,
  payload: DecisionPayload
): Promise<AIProposal> {
  try {
    // Mapear decisión mock al payload real del backend
    const resolutionMap: Record<DecisionHumana, string> = {
      approved: 'approved',
      rejected: 'rejected',
      deferred: 'rejected',   // 'deferred' no existe en backend — se convierte a rejected
    }

    const backendPayload = {
      resolution: resolutionMap[payload.decision],
      resolution_notes: payload.decision === 'deferred'
        ? `[DIFERIDA] ${payload.rationale ?? 'Decisión diferida por el responsable'}`
        : payload.rationale ?? null,
    }

    // El backend devuelve ZeroTypingRequestResponse: { request_id, status, message }
    // No devuelve la propuesta completa — necesitamos reconstruirla o usar el mock
    await api.post(`/paveros/master-data-requests/${id}/resolve`, backendPayload)

    // Tras la acción exitosa, buscamos el registro actualizado para devolver AIProposal
    try {
      const refreshed = await api.get('/paveros/master-data-requests')
      const rawItems: MasterDataRequestReal[] = Array.isArray(refreshed.data)
        ? refreshed.data
        : refreshed.data?.items ?? []
      const updated = rawItems.find(r => r.id === id)
      if (updated) return mapRealToMockProposal(updated)
    } catch {
      // Si falla el refresh, devolvemos una propuesta sintética
    }

    // Propuesta sintética de confirmación (la UI solo necesita el cambio de estado)
    const syntheticProposal: AIProposal = {
      id,
      tipo: 'reorder_recommendation',
      categoria: 'recambio',
      titulo: 'Solicitud resuelta',
      resumen: backendPayload.resolution_notes ?? '',
      score_confianza: 0,
      modelo_ia: 'Zero-Typing System',
      fecha_creacion: new Date().toISOString(),
      estado: 'decided',
      decision: payload.decision,
      evidence_data: {},
      input_data: {},
    }
    return syntheticProposal
  } catch (err: any) {
    if (err?.response?.status === 404 || err?.response?.status === 503) {
      logger.dev.warn('[PaverOS API no disponible] decideProposal usando mocks. Error:', getErrorMessage(err))
      return _mockDecideProposal(id, payload)
    }
    throw err
  }
}

/**
 * Devuelve los datos de evidencia y contexto de una propuesta específica.
 * Usado por el modal "Ver evidencia" en AIProposalsInbox.
 *
 * TODO: No existe endpoint backend específico de evidencia.
 * Mantiene implementación mock hasta que se cree GET /ai/proposals/{id}/evidence
 * o similar. El campo evidence_data en master_data_requests siempre es vacío.
 */
export async function getEvidence(id: string): Promise<{
  evidence_data: Record<string, unknown>
  input_data: Record<string, unknown>
  titulo: string
  modelo_ia: string
}> {
  // Intentamos obtener los datos del backend real (al menos los disponibles)
  try {
    const response = await api.get('/paveros/master-data-requests')
    const rawItems: MasterDataRequestReal[] = Array.isArray(response.data)
      ? response.data
      : response.data?.items ?? []
    const found = rawItems.find(r => r.id === id)

    if (found) {
      return {
        evidence_data: {},             // sin endpoint de evidencia — siempre vacío
        input_data: {
          table_name: found.table_name,
          triggered_by_operation: found.triggered_by_operation,
          requested_by: found.requested_by,
          responsible_notified: found.responsible_notified,
        },
        titulo: found.requested_value,
        modelo_ia: 'Zero-Typing System',
      }
    }
  } catch {
    // Ignoramos errores — fallback a mock garantizado
  }

  // TODO: endpoint GET /ai/proposals/{id}/evidence no existe aún.
  // Fallback a mock para proposals que sí tienen evidence_data real.
  logger.dev.warn(`[PaverOS] getEvidence: sin endpoint de evidencia backend. Usando mock para id=${id}`)
  const found = MOCK_AI_PROPOSALS.find(p => p.id === id)
  if (!found) throw new Error(`Propuesta ${id} no encontrada`)

  return {
    evidence_data: found.evidence_data,
    input_data: found.input_data,
    titulo: found.titulo,
    modelo_ia: found.modelo_ia,
  }
}

// ─── Implementaciones mock (solo para fallback 404/503) ──────────────────────

function _mockListProposals(params: ListProposalsParams): ProposalListResponse {
  let items = [...MOCK_AI_PROPOSALS]
  if (params.categoria && params.categoria !== 'all') {
    items = items.filter(p => p.categoria === params.categoria)
  }
  if (params.estado && params.estado !== 'all') {
    items = items.filter(p => p.estado === params.estado)
  }
  if (params.tipo) {
    items = items.filter(p => p.tipo === params.tipo)
  }
  return { items, total: items.length }
}

function _mockDecideProposal(id: string, payload: DecisionPayload): AIProposal {
  const found = MOCK_AI_PROPOSALS.find(p => p.id === id)
  if (!found) throw new Error(`Propuesta ${id} no encontrada`)
  found.estado = 'decided'
  found.decision = payload.decision
  return { ...found }
}
