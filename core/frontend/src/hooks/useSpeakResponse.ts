/**
 * useSpeakResponse — BD habla V501 fase F4 (2026-05-27).
 *
 * Pipeline:
 *   1. POST /api/v1/ai/speak con response_text → recibe utterance_id
 *   2. Poll GET /api/v1/ai/speak/{id} hasta status='ready' o 'error' (max 30s)
 *   3. Cuando ready: setea audioUrl /api/v1/ai/audio/{id} para <audio> tag
 *
 * Estados:
 *   - idle:         sin nada en curso
 *   - synthesizing: TTS en proceso (worker Piper)
 *   - ready:        audio disponible, audioUrl set
 *   - playing:      reproduciéndose (controlado por <audio>)
 *   - error:        TTS falló (Piper no disponible o texto inválido)
 */
import { useCallback, useEffect, useRef, useState } from 'react'
import api from '../services/api'

export type SpeakStatus = 'idle' | 'synthesizing' | 'ready' | 'playing' | 'error'

export interface SpeakOptions {
  language?: 'es-ES' | 'es-MX' | 'ca-ES' | 'en-US' | 'pt-PT' | 'en-GB'
  contextType?: string
  triggeredBy?: 'manual' | 'alert' | 'report' | 'assistant' | 'disparador' | 'low_stock' | 'oee_drop' | 'quality_ncr'
  isTrainingEligible?: boolean
}

interface SpeakStateResponse {
  id: string
  status: 'pending' | 'synthesizing' | 'ready' | 'spoken' | 'error' | 'cancelled'
  audio_url: string | null
  audio_path: string | null
  duration_ms: number | null
  response_text: string
  error_message: string | null
}

const POLL_INTERVAL_MS = 800
const POLL_TIMEOUT_MS = 30_000

export default function useSpeakResponse() {
  const [status, setStatus] = useState<SpeakStatus>('idle')
  const [audioUrl, setAudioUrl] = useState<string | null>(null)
  const [error, setError] = useState<string | null>(null)
  const [durationMs, setDurationMs] = useState<number | null>(null)
  const pollIntervalRef = useRef<ReturnType<typeof setInterval> | null>(null)
  const cancelledRef = useRef(false)

  const cleanup = useCallback(() => {
    if (pollIntervalRef.current) {
      clearInterval(pollIntervalRef.current)
      pollIntervalRef.current = null
    }
  }, [])

  useEffect(() => cleanup, [cleanup])

  // Revoke blob URL al desmontar / cambiar (evita memory leak)
  useEffect(() => {
    return () => {
      if (audioUrl && audioUrl.startsWith('blob:')) {
        URL.revokeObjectURL(audioUrl)
      }
    }
  }, [audioUrl])

  const speak = useCallback(
    async (responseText: string, opts: SpeakOptions = {}) => {
      if (!responseText.trim()) {
        setError('Texto vacío')
        setStatus('error')
        return
      }

      cancelledRef.current = false
      setStatus('synthesizing')
      setAudioUrl(null)
      setError(null)
      setDurationMs(null)

      try {
        const enq = await api.post('/api/v1/ai/speak', {
          response_text: responseText,
          language: opts.language ?? 'es-ES',
          context_type: opts.contextType,
          triggered_by: opts.triggeredBy ?? 'manual',
          is_training_eligible: opts.isTrainingEligible ?? true,
        })
        const utteranceId: string = enq.data.id

        const startedAt = Date.now()
        return new Promise<void>((resolve) => {
          pollIntervalRef.current = setInterval(async () => {
            if (cancelledRef.current) {
              cleanup()
              resolve()
              return
            }
            if (Date.now() - startedAt > POLL_TIMEOUT_MS) {
              cleanup()
              setError(`Timeout (>${POLL_TIMEOUT_MS / 1000}s) esperando TTS`)
              setStatus('error')
              resolve()
              return
            }
            try {
              const resp = await api.get<SpeakStateResponse>(`/api/v1/ai/speak/${utteranceId}`)
              const s = resp.data.status
              if (s === 'ready' || s === 'spoken') {
                cleanup()
                // Fetch audio binary con axios (incluye cookie httpOnly auth) → blob URL.
                // El tag <audio src="/api/..."> HTML hace GET nativo SIN cookies → 403.
                // Sonnet bootstrap 2026-05-27 fix audio silencioso.
                try {
                  const audioResp = await api.get(`/api/v1/ai/audio/${utteranceId}`, { responseType: 'blob' })
                  const blobUrl = URL.createObjectURL(audioResp.data as Blob)
                  setAudioUrl(blobUrl)
                } catch (audioErr) {
                  const msg = audioErr instanceof Error ? audioErr.message : 'Error fetch audio'
                  setError(msg)
                  setStatus('error')
                  resolve()
                  return
                }
                setDurationMs(resp.data.duration_ms)
                setStatus('ready')
                resolve()
              } else if (s === 'error' || s === 'cancelled') {
                cleanup()
                setError(resp.data.error_message ?? `Status=${s}`)
                setStatus('error')
                resolve()
              }
            } catch (err: unknown) {
              cleanup()
              const msg = err instanceof Error ? err.message : 'Error polling status'
              setError(msg)
              setStatus('error')
              resolve()
            }
          }, POLL_INTERVAL_MS)
        })
      } catch (err: unknown) {
        const msg = err instanceof Error ? err.message : 'Error encolando TTS'
        setError(msg)
        setStatus('error')
      }
    },
    [cleanup]
  )

  const cancel = useCallback(() => {
    cancelledRef.current = true
    cleanup()
    setStatus('idle')
  }, [cleanup])

  return { status, audioUrl, error, durationMs, speak, cancel }
}
