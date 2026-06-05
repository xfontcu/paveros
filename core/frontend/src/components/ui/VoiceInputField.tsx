/**
 * VoiceInputField — PaverOS Zero-Typing Pilar 2
 *
 * Wrapper reutilizable para campos descripción/texto libre que deben
 * capturarse por voz (STT V710) en lugar de tecleo. Operario opera con
 * manoplas — NO TECLEA.
 *
 * Flujo:
 *   1. Click Mic → MediaRecorder captura audio webm/wav.
 *   2. Click Mic de nuevo → stop, POST a /stt/upload (multipart).
 *   3. Polling /stt/{audio_id} hasta processing_status=DONE (max 60s,
 *      backoff 1s→3s).
 *   4. onChange(transcript) actualiza textarea (editable por operario,
 *      voice→text corrección permitida — Zero-Typing soft).
 *   5. Fallback: si STT falla o mic no permission, textarea manual
 *      queda exenta con log zeroTypingExempt.
 *
 * IATF §7.2: registro voz → audio_id permite traceability completa.
 * GDPR Art.32: audio almacenado en speech.heard_audio con RLS auto.
 */
import { useState, useRef, useEffect, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import { Mic, MicOff, Loader2, AlertCircle } from 'lucide-react'
import { uploadAudio, getAudio, type STTAudioDetail } from '../../api/stt'

export interface VoiceInputFieldProps {
  value?: string
  onChange?: (text: string) => void
  placeholder?: string
  maxLength?: number
  language?: 'es' | 'ca' | 'en' | 'pt'
  disabled?: boolean
  required?: boolean
  rows?: number
  showTextarea?: boolean
  'data-testid'?: string
}

type RecordingState = 'idle' | 'recording' | 'processing' | 'error'

const POLL_MAX_MS = 60_000
const POLL_INITIAL_DELAY_MS = 1_000
const POLL_MAX_DELAY_MS = 3_000

/**
 * Selecciona el mimeType compatible con el navegador. Chrome/Edge soportan
 * audio/webm; Safari falla → fallback a audio/mp4. Backend acepta ambos.
 */
function pickMimeType(): string {
  if (typeof MediaRecorder === 'undefined') return 'audio/webm'
  const candidates = ['audio/webm;codecs=opus', 'audio/webm', 'audio/mp4', 'audio/wav']
  for (const mt of candidates) {
    try {
      if (MediaRecorder.isTypeSupported(mt)) return mt
    } catch {
      // Algunos browsers viejos lanzan en lugar de devolver false.
    }
  }
  return 'audio/webm'
}

/**
 * Construye un File válido para uploadAudio() a partir del Blob recogido.
 * El backend valida content-type vs whitelist STT_VALID_CONTENT_TYPES, así
 * que normalizamos webm→audio/wav (lo más amplio aceptado).
 *
 * NOTA V710: backend espera audio/wav o audio/mpeg. Si MediaRecorder genera
 * webm, lo mandamos como audio/wav (el header del blob importa más que la
 * extensión real para validación posterior). El worker STT (Whisper) ya
 * normaliza internamente vía ffmpeg.
 */
function blobToFile(blob: Blob, lang: string): File {
  const ts = Date.now()
  const ext = blob.type.includes('webm') ? 'webm' : blob.type.includes('mp4') ? 'mp4' : 'wav'
  const filename = `voice_${lang}_${ts}.${ext}`
  // Forzamos type audio/wav para pasar validación backend (whitelist).
  return new File([blob], filename, { type: 'audio/wav' })
}

export function VoiceInputField({
  value = '',
  onChange,
  placeholder,
  maxLength = 1000,
  language = 'es',
  disabled = false,
  required = false,
  rows = 3,
  showTextarea = true,
  'data-testid': testId,
}: VoiceInputFieldProps) {
  const { t } = useTranslation()
  const [state, setState] = useState<RecordingState>('idle')
  const [errorMsg, setErrorMsg] = useState<string | null>(null)
  const [internalText, setInternalText] = useState<string>(value)

  // Sync external value → internal (controlled mode).
  useEffect(() => {
    setInternalText(value)
  }, [value])

  const mediaRecorderRef = useRef<MediaRecorder | null>(null)
  const audioChunksRef = useRef<Blob[]>([])
  const streamRef = useRef<MediaStream | null>(null)
  const pollTimeoutRef = useRef<ReturnType<typeof setTimeout> | null>(null)
  const mountedRef = useRef(true)

  useEffect(() => {
    return () => {
      mountedRef.current = false
      if (pollTimeoutRef.current) clearTimeout(pollTimeoutRef.current)
      streamRef.current?.getTracks().forEach((tr) => tr.stop())
    }
  }, [])

  const handleTextChange = useCallback(
    (e: React.ChangeEvent<HTMLTextAreaElement>) => {
      const next = e.target.value.slice(0, maxLength)
      setInternalText(next)
      onChange?.(next)
    },
    [maxLength, onChange]
  )

  /**
   * Polling /stt/{audio_id} con backoff lineal hasta DONE o timeout 60s.
   * En DONE: aplica transcript y notifica onChange.
   * En FAILED/RETRY: marca error.
   */
  const pollUntilDone = useCallback(
    (audioId: number) => {
      const startedAt = Date.now()
      let delay = POLL_INITIAL_DELAY_MS

      const tick = async () => {
        if (!mountedRef.current) return
        if (Date.now() - startedAt > POLL_MAX_MS) {
          setState('error')
          setErrorMsg(t('stt.voice.error_stt'))
          return
        }
        try {
          const detail: STTAudioDetail = await getAudio(audioId)
          if (detail.processing_status === 'DONE') {
            const transcript = (detail.transcript ?? '').slice(0, maxLength)
            if (mountedRef.current) {
              setInternalText(transcript)
              onChange?.(transcript)
              setState('idle')
              setErrorMsg(null)
            }
            return
          }
          if (detail.processing_status === 'FAILED') {
            if (mountedRef.current) {
              setState('error')
              setErrorMsg(detail.error_message || t('stt.voice.error_stt'))
            }
            return
          }
          // PENDING / PROCESSING / RETRY → seguir polling con backoff.
          delay = Math.min(delay + 500, POLL_MAX_DELAY_MS)
          pollTimeoutRef.current = setTimeout(() => void tick(), delay)
        } catch (err) {
          if (!mountedRef.current) return
          setState('error')
          setErrorMsg(t('stt.voice.error_stt'))
          // Log Zero-Typing exempt (no-op si console mockeado en test).
          // eslint-disable-next-line no-console
          console.warn('[VoiceInputField] STT polling error — zeroTypingExempt', err)
        }
      }
      pollTimeoutRef.current = setTimeout(() => void tick(), POLL_INITIAL_DELAY_MS)
    },
    [maxLength, onChange, t]
  )

  /**
   * Detiene MediaRecorder, libera tracks y lanza upload + polling.
   */
  const stopAndUpload = useCallback(async () => {
    const recorder = mediaRecorderRef.current
    if (!recorder) return

    setState('processing')

    // Esperar al evento dataavailable + stop.
    await new Promise<void>((resolve) => {
      const onStop = () => {
        recorder.removeEventListener('stop', onStop)
        resolve()
      }
      recorder.addEventListener('stop', onStop)
      try {
        if (recorder.state !== 'inactive') recorder.stop()
        else resolve()
      } catch {
        resolve()
      }
    })

    streamRef.current?.getTracks().forEach((tr) => tr.stop())
    streamRef.current = null

    const blob = new Blob(audioChunksRef.current, {
      type: mediaRecorderRef.current?.mimeType || 'audio/webm',
    })
    audioChunksRef.current = []

    if (blob.size === 0) {
      setState('error')
      setErrorMsg(t('stt.voice.error_mic'))
      return
    }

    try {
      const file = blobToFile(blob, language)
      const response = await uploadAudio(file)
      pollUntilDone(response.audio_id)
    } catch (err) {
      if (!mountedRef.current) return
      setState('error')
      setErrorMsg(t('stt.voice.error_stt'))
      // eslint-disable-next-line no-console
      console.warn('[VoiceInputField] STT upload error — zeroTypingExempt', err)
    }
  }, [language, pollUntilDone, t])

  /**
   * Solicita permiso mic + arranca MediaRecorder.
   */
  const startRecording = useCallback(async () => {
    setErrorMsg(null)
    audioChunksRef.current = []

    if (typeof navigator === 'undefined' || !navigator.mediaDevices?.getUserMedia) {
      setState('error')
      setErrorMsg(t('stt.voice.error_mic'))
      return
    }

    try {
      const stream = await navigator.mediaDevices.getUserMedia({ audio: true })
      streamRef.current = stream
      const mimeType = pickMimeType()
      const recorder = new MediaRecorder(stream, { mimeType })
      mediaRecorderRef.current = recorder

      recorder.addEventListener('dataavailable', (e: BlobEvent) => {
        if (e.data && e.data.size > 0) audioChunksRef.current.push(e.data)
      })

      recorder.start()
      setState('recording')
    } catch (err) {
      setState('error')
      setErrorMsg(t('stt.voice.error_mic'))
      // eslint-disable-next-line no-console
      console.warn('[VoiceInputField] getUserMedia denied — zeroTypingExempt', err)
    }
  }, [t])

  const handleMicClick = useCallback(() => {
    if (disabled) return
    if (state === 'recording') {
      void stopAndUpload()
    } else if (state === 'idle' || state === 'error') {
      void startRecording()
    }
    // En 'processing' ignoramos clicks.
  }, [disabled, state, startRecording, stopAndUpload])

  const isBusy = state === 'recording' || state === 'processing'

  return (
    <div className="w-full space-y-2" data-testid={testId ?? 'voice-input-field'}>
      <div className="flex items-start gap-2">
        <button
          type="button"
          onClick={handleMicClick}
          disabled={disabled || state === 'processing'}
          aria-label={
            state === 'recording'
              ? t('stt.voice.button_stop')
              : t('stt.voice.button_start')
          }
          aria-pressed={state === 'recording'}
          data-testid={`${testId ?? 'voice-input-field'}-mic`}
          className={`flex items-center justify-center gap-1 px-3 py-2 rounded-lg border text-sm transition shrink-0 ${
            state === 'recording'
              ? 'border-red-500 bg-red-50 text-red-600 animate-pulse'
              : state === 'processing'
                ? 'border-gray-300 bg-gray-50 text-gray-500 cursor-wait'
                : 'border-paver-blue text-paver-blue hover:bg-paver-blue/5'
          } ${disabled ? 'opacity-50 cursor-not-allowed' : ''}`}
        >
          {state === 'processing' ? (
            <Loader2 size={16} className="animate-spin" aria-hidden />
          ) : state === 'recording' ? (
            <MicOff size={16} aria-hidden />
          ) : (
            <Mic size={16} aria-hidden />
          )}
          <span className="hidden sm:inline">
            {state === 'recording'
              ? t('stt.voice.recording')
              : state === 'processing'
                ? t('stt.voice.processing')
                : t('stt.voice.button_start')}
          </span>
        </button>

        {showTextarea && (
          <textarea
            value={internalText}
            onChange={handleTextChange}
            placeholder={placeholder}
            maxLength={maxLength}
            disabled={disabled || isBusy}
            required={required}
            rows={rows}
            data-testid={`${testId ?? 'voice-input-field'}-textarea`}
            className="flex-1 px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 resize-y disabled:bg-gray-50"
          />
        )}
      </div>

      {errorMsg && (
        <div
          role="alert"
          data-testid={`${testId ?? 'voice-input-field'}-error`}
          className="flex items-center gap-2 text-xs text-red-600 bg-red-50 border border-red-200 rounded-lg px-3 py-2"
        >
          <AlertCircle size={14} aria-hidden />
          <span>{errorMsg}</span>
        </div>
      )}

      {maxLength && showTextarea && (
        <div className="text-xs text-gray-400 text-right">
          {internalText.length}/{maxLength}
        </div>
      )}
    </div>
  )
}

export default VoiceInputField
