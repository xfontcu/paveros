/**
 * STT (Speech-to-Text) API Client
 * PaverOS V710 - speech.heard_audio
 *
 * Espejo de app/schemas/stt_schemas.py y app/api/routes/stt.py.
 *
 * Endpoints backend:
 *   POST   /stt/upload      multipart audio -> encola PENDING
 *   GET    /stt/{audio_id}  detalle (RLS via SESSION_CONTEXT)
 *   GET    /stt/           lista recientes con filtro opcional
 *   DELETE /stt/{audio_id}  soft delete (processing_status='DELETED')
 *
 * Base URL: '/api/v1' (configurada en common/httpClient.ts)
 */
import { api } from './common/httpClient'

// ============================================================================
// Tipos (espejo de Pydantic schemas)
// ============================================================================

export type STTProcessingStatus =
  | 'PENDING'
  | 'PROCESSING'
  | 'DONE'
  | 'FAILED'
  | 'RETRY'
  | 'DELETED'

export interface STTUploadResponse {
  audio_id: number
  smart_code: string
  processing_status: STTProcessingStatus
  recorded_at: string // ISO 8601 UTC
}

export interface STTAudioDetail {
  audio_id: number
  smart_code: string
  processing_status: STTProcessingStatus
  recorded_at: string
  audio_format?: string | null
  duration_ms?: number | null
  sample_rate?: number | null
  transcript?: string | null
  confidence?: number | string | null // Decimal serializado
  language?: string | null
  error_message?: string | null
  retry_count: number
  file_path?: string | null
  created_at?: string | null
  modified_at?: string | null
}

export interface STTRecentItem {
  audio_id: number
  smart_code: string
  recorded_at: string
  transcript?: string | null // Truncado a 100 chars en backend
  confidence?: number | string | null
  processing_status: STTProcessingStatus
}

export interface STTDeleteResponse {
  audio_id: number
  deleted_at: string
  deleted_by: string
}

// ============================================================================
// Cliente
// ============================================================================

/**
 * Subir audio para transcripcion async.
 * Backend valida Content-Type (audio/wav, audio/x-wav, audio/mpeg) y tamano <= 5MB.
 *
 * @param file File del input/drop. Debe ser WAV o MP3 <= 5MB.
 * @returns Respuesta con audio_id, smart_code, status=PENDING y recorded_at.
 */
export async function uploadAudio(file: File): Promise<STTUploadResponse> {
  const formData = new FormData()
  formData.append('file', file)

  const response = await api.post<STTUploadResponse>('/stt/upload', formData, {
    headers: {
      // Dejar que el browser ponga el boundary multipart correcto.
      'Content-Type': 'multipart/form-data',
    },
  })
  return response.data
}

/**
 * Detalle completo de un audio (transcript, confidence, duration, etc).
 * RLS aplicado automaticamente via SESSION_CONTEXT.
 *
 * @param audioId BIGINT PK speech.heard_audio.
 * @returns Vista completa del audio. 404 si no encontrado o sin permiso RLS.
 */
export async function getAudio(audioId: number): Promise<STTAudioDetail> {
  const response = await api.get<STTAudioDetail>(`/stt/${audioId}`)
  return response.data
}

/**
 * Lista de audios recientes del usuario/departamento/empresa.
 * Excluye DELETED (soft delete). RLS automatico.
 *
 * @param limit 1-100 (default 20)
 * @param status Filtra por processing_status (whitelist backend)
 */
export async function getRecent(
  limit: number = 20,
  status?: STTProcessingStatus
): Promise<STTRecentItem[]> {
  const params: Record<string, string | number> = { limit }
  if (status && status !== 'DELETED') {
    params.status = status
  }
  const response = await api.get<STTRecentItem[]>('/stt/', { params })
  return response.data
}

/**
 * Soft delete del audio (processing_status='DELETED', audit_ledger).
 * Reversible — el registro persiste en BD pero se excluye de listados.
 *
 * @param audioId BIGINT PK speech.heard_audio.
 */
export async function deleteAudio(audioId: number): Promise<STTDeleteResponse> {
  const response = await api.delete<STTDeleteResponse>(`/stt/${audioId}`)
  return response.data
}

/**
 * Constantes utiles para componentes UI.
 */
export const STT_MAX_FILE_SIZE_BYTES = 5 * 1024 * 1024 // 5 MB hard cap
export const STT_VALID_CONTENT_TYPES = [
  'audio/wav',
  'audio/wave',
  'audio/x-wav',
  'audio/mpeg',
  'audio/mp3',
  'audio/mp4',
] as const

export const sttApi = {
  uploadAudio,
  getAudio,
  getRecent,
  deleteAudio,
}

export default sttApi
