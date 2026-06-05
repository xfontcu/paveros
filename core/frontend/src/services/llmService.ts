/**
 * llmService.ts — Cliente frontend para endpoints LLM departamentales
 *
 * Consume los endpoints expuestos por Sonnet AA en el backend:
 *  - /api/v1/ingenieria-chat/*  → RAG sobre corpus Ingeniería (Caja 15)
 *  - /api/v1/security-ai/*       → IA defensiva análisis seguridad (Caja 40)
 *
 * Arquitectura:
 *  - Reutiliza axiosInstance compartido (httpOnly cookies + interceptors auth + ETag)
 *  - Timeout ampliado (LLM puede tardar 30-120s en respuestas largas)
 *  - getErrorMessage centralizado para toast user-facing
 *
 * Referencias:
 *  - Constitución PaverOS §16 Caja 15 (Ingeniería) + §40 Caja Ciberseguridad
 *  - ADR-025 Enjambre Hub-Cajas (IAs locales por dept)
 *  - feedback_ia_secundaria_todas_cajas_tier_completo.md
 */
import { axiosInstance as api, getErrorMessage } from './api/core'

// ─── Tipos públicos ─────────────────────────────────────────────────────────

/** Petición chat Ingeniería */
export interface ChatQuery {
  query: string
  topK?: number
}

/** Fuente citada en la respuesta del chat (chunk del corpus indexado) */
export interface ChatSource {
  sourcePath: string
  chunkIdx: number
  similarity: number
}

/** Respuesta chat Ingeniería con cite-sources */
export interface ChatResponse {
  answer: string
  sources: ChatSource[]
  model: string
  msTotal: number
}

/** Petición al modelo defensivo Security-AI */
export interface SecurityAIQuery {
  prompt: string
  context?: string
}

/** Respuesta del modelo defensivo Security-AI */
export interface SecurityAIResponse {
  response: string
  model: string
  msTotal: number
  safetyChecked: boolean
  classification?: string
  adrReferences?: string[]
}

/** Health de un endpoint LLM */
export interface LlmHealthStatus {
  ok: boolean
  model: string | null
  modelLoaded: boolean
  lastError: string | null
  msResponseAvg: number | null
}

/** Stats del corpus indexado del chat Ingeniería */
export interface ChatStats {
  chunksIndexed: number
  dbSizeBytes: number
  lastIndexedAt: string | null
  embeddingModel: string
  collectionCount: number
}

/** Resultado combinado de getLlmHealth */
export interface LlmHealthCombined {
  securityAi: LlmHealthStatus
  ingenieriaChat: LlmHealthStatus
}

// ─── Snake-case → camelCase adapters ───────────────────────────────────────
// El backend FastAPI/Pydantic responde snake_case por defecto. El frontend
// trabaja en camelCase. Adaptamos en el cliente para no exponer snake al UI.

interface RawChatSource {
  source_path: string
  chunk_idx: number
  similarity: number
}

interface RawChatResponse {
  answer: string
  sources: RawChatSource[]
  model: string
  ms_total: number
}

interface RawSecurityAIResponse {
  response: string
  model: string
  ms_total: number
  safety_checked: boolean
  classification?: string
  adr_references?: string[]
}

interface RawLlmHealth {
  ok: boolean
  model: string | null
  model_loaded: boolean
  last_error: string | null
  ms_response_avg: number | null
}

interface RawChatStats {
  chunks_indexed: number
  db_size_bytes: number
  last_indexed_at: string | null
  embedding_model: string
  collection_count: number
}

function toChatResponse(raw: RawChatResponse): ChatResponse {
  return {
    answer: raw.answer,
    model: raw.model,
    msTotal: raw.ms_total,
    sources: (raw.sources ?? []).map((s) => ({
      sourcePath: s.source_path,
      chunkIdx: s.chunk_idx,
      similarity: s.similarity,
    })),
  }
}

function toSecurityAIResponse(raw: RawSecurityAIResponse): SecurityAIResponse {
  return {
    response: raw.response,
    model: raw.model,
    msTotal: raw.ms_total,
    safetyChecked: raw.safety_checked,
    classification: raw.classification,
    adrReferences: raw.adr_references,
  }
}

function toLlmHealth(raw: RawLlmHealth): LlmHealthStatus {
  return {
    ok: raw.ok,
    model: raw.model,
    modelLoaded: raw.model_loaded,
    lastError: raw.last_error,
    msResponseAvg: raw.ms_response_avg,
  }
}

function toChatStats(raw: RawChatStats): ChatStats {
  return {
    chunksIndexed: raw.chunks_indexed,
    dbSizeBytes: raw.db_size_bytes,
    lastIndexedAt: raw.last_indexed_at,
    embeddingModel: raw.embedding_model,
    collectionCount: raw.collection_count,
  }
}

// ─── Configuración timeouts LLM ────────────────────────────────────────────
// Las llamadas a LLM locales (Ollama) pueden tardar bastante. El cliente base
// tiene timeout 30s, pero LLM puede pasarse. Overrideamos por petición.
const LLM_TIMEOUT_MS = 120_000  // 2 min — generoso para queries RAG complejas
const LLM_HEALTH_TIMEOUT_MS = 5_000  // health check rápido

// ─── Endpoints públicos ────────────────────────────────────────────────────

export const llmService = {
  /**
   * Consulta el chat RAG de Ingeniería.
   * Recupera top-K chunks similares del corpus y los pasa al LLM como contexto.
   *
   * @param query texto en lenguaje natural
   * @param topK número de chunks a recuperar (default 4, max recomendado 10)
   * @throws Error con mensaje user-friendly extraído de detail
   */
  queryIngenieriaChat: async (query: string, topK = 4): Promise<ChatResponse> => {
    const payload: { query: string; top_k: number } = { query, top_k: topK }
    const res = await api.post<RawChatResponse>('/ingenieria-chat/query', payload, {
      timeout: LLM_TIMEOUT_MS,
    })
    return toChatResponse(res.data)
  },

  /**
   * Consulta el modelo defensivo Security-AI.
   * Solo para roles con security_level alto (Director + cross-empresa).
   * El backend valida el rol; el frontend solo previene UX innecesaria.
   *
   * @param prompt prompt del analista (en castellano o inglés)
   * @param context contexto opcional (IoC, log fragment, ADR id, etc.)
   */
  querySecurityAI: async (prompt: string, context?: string): Promise<SecurityAIResponse> => {
    const payload: { prompt: string; context?: string } = { prompt }
    if (context) payload.context = context
    const res = await api.post<RawSecurityAIResponse>('/security-ai/query', payload, {
      timeout: LLM_TIMEOUT_MS,
    })
    return toSecurityAIResponse(res.data)
  },

  /**
   * Health combinado de los 2 endpoints LLM (Promise.allSettled para no fallar
   * si una caja LLM está caída — la otra debe seguir visible en UI).
   */
  getLlmHealth: async (): Promise<LlmHealthCombined> => {
    const [secRes, ingRes] = await Promise.allSettled([
      api.get<RawLlmHealth>('/security-ai/health', { timeout: LLM_HEALTH_TIMEOUT_MS }),
      api.get<RawLlmHealth>('/ingenieria-chat/health', { timeout: LLM_HEALTH_TIMEOUT_MS }),
    ])

    const fallback: LlmHealthStatus = {
      ok: false,
      model: null,
      modelLoaded: false,
      lastError: 'unreachable',
      msResponseAvg: null,
    }

    return {
      securityAi: secRes.status === 'fulfilled' ? toLlmHealth(secRes.value.data) : fallback,
      ingenieriaChat: ingRes.status === 'fulfilled' ? toLlmHealth(ingRes.value.data) : fallback,
    }
  },

  /**
   * Estadísticas del corpus indexado (chunks, tamaño DB, último indexado).
   * Mostrado en sidebar de IngenieriaChat.
   */
  getChatStats: async (): Promise<ChatStats> => {
    const res = await api.get<RawChatStats>('/ingenieria-chat/stats', {
      timeout: LLM_HEALTH_TIMEOUT_MS,
    })
    return toChatStats(res.data)
  },
}

// ─── Re-export helper para que componentes usen el mismo extractor ─────────
export { getErrorMessage }

// ─── Helper: clasificar error en status code para toast user-facing ────────
export interface LlmErrorInfo {
  status: number | null
  message: string
  // Mensajes castellano user-friendly por categoría
  userMessage: string
}

export function classifyLlmError(err: unknown): LlmErrorInfo {
  const e = err as {
    response?: { status?: number }
    code?: string
  }
  const status = e?.response?.status ?? null
  const message = getErrorMessage(err)

  let userMessage = 'Error inesperado consultando la IA.'
  if (e?.code === 'ECONNABORTED') {
    userMessage = 'La IA tardó demasiado en responder. Reformula la consulta o intenta más tarde.'
  } else if (status === 401) {
    userMessage = 'Sesión expirada. Inicia sesión de nuevo.'
  } else if (status === 403) {
    userMessage = 'No tienes permiso para consultar este servicio IA.'
  } else if (status === 404) {
    userMessage = 'El servicio IA no está disponible (endpoint no encontrado).'
  } else if (status === 429) {
    userMessage = 'Demasiadas consultas. Espera unos segundos y vuelve a intentarlo.'
  } else if (status === 503) {
    userMessage = 'El modelo IA está cargándose o sobrecargado. Reintenta en unos segundos.'
  } else if (status && status >= 500) {
    userMessage = 'Error interno del servicio IA. Avisa al equipo si persiste.'
  }

  return { status, message, userMessage }
}
