/**
 * MeetingRecorder - PaverBD
 * Live audio recording widget using MediaRecorder API.
 * Features: record/pause/stop, timer (HH:MM:SS), audio level indicator (AnalyserNode),
 * preview before upload, upload to backend via POST /meetings/{id}/upload-recording.
 */
import { useState, useRef, useCallback, useEffect } from 'react'
import { Mic, MicOff, Pause, Play, Square, Upload } from 'lucide-react'
import api from '../services/api'

type RecorderStatus = 'idle' | 'recording' | 'paused' | 'preview' | 'uploading' | 'done'

const STATUS_LABELS: Record<RecorderStatus, string> = {
  idle: '',
  recording: 'Grabando...',
  paused: 'Pausado',
  preview: 'Grabación lista',
  uploading: 'Subiendo...',
  done: 'Grabación guardada',
}

interface Props {
  meetingId: string
  onRecordingComplete?: (url: string) => void
}

function formatTime(totalSeconds: number): string {
  const h = Math.floor(totalSeconds / 3600)
  const m = Math.floor((totalSeconds % 3600) / 60)
  const s = totalSeconds % 60
  return `${h.toString().padStart(2, '0')}:${m.toString().padStart(2, '0')}:${s.toString().padStart(2, '0')}`
}

export default function MeetingRecorder({ meetingId, onRecordingComplete }: Props) {
  const [status, setStatus] = useState<RecorderStatus>('idle')
  const [elapsed, setElapsed] = useState(0)
  const [audioLevel, setAudioLevel] = useState(0)
  const [audioBlob, setAudioBlob] = useState<Blob | null>(null)
  const [audioUrl, setAudioUrl] = useState<string | null>(null)
  const [error, setError] = useState<string | null>(null)

  const mediaRecorderRef = useRef<MediaRecorder | null>(null)
  const streamRef = useRef<MediaStream | null>(null)
  const chunksRef = useRef<Blob[]>([])
  const timerRef = useRef<ReturnType<typeof setInterval> | null>(null)
  const analyserRef = useRef<AnalyserNode | null>(null)
  const animFrameRef = useRef<number>(0)
  const audioCtxRef = useRef<AudioContext | null>(null)

  // Cleanup on unmount
  useEffect(() => {
    return () => {
      if (timerRef.current) clearInterval(timerRef.current)
      if (animFrameRef.current) cancelAnimationFrame(animFrameRef.current)
      if (audioUrl) URL.revokeObjectURL(audioUrl)
      streamRef.current?.getTracks().forEach(t => t.stop())
      if (audioCtxRef.current?.state !== 'closed') {
        audioCtxRef.current?.close().catch(() => {})
      }
    }
  // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [])

  const updateAudioLevel = useCallback(() => {
    if (!analyserRef.current) return
    const data = new Uint8Array(analyserRef.current.fftSize)
    analyserRef.current.getByteTimeDomainData(data)
    let sum = 0
    for (let i = 0; i < data.length; i++) {
      const val = (data[i] - 128) / 128
      sum += val * val
    }
    const rms = Math.sqrt(sum / data.length)
    setAudioLevel(Math.min(1, rms * 3))
    animFrameRef.current = requestAnimationFrame(updateAudioLevel)
  }, [])

  const startRecording = useCallback(async () => {
    setError(null)
    try {
      const stream = await navigator.mediaDevices.getUserMedia({ audio: true })
      streamRef.current = stream

      // Setup analyser for audio level
      const audioCtx = new AudioContext()
      audioCtxRef.current = audioCtx
      const source = audioCtx.createMediaStreamSource(stream)
      const analyser = audioCtx.createAnalyser()
      analyser.fftSize = 256
      source.connect(analyser)
      analyserRef.current = analyser

      // Determine supported MIME type
      const mimeType = MediaRecorder.isTypeSupported('audio/webm;codecs=opus')
        ? 'audio/webm;codecs=opus'
        : MediaRecorder.isTypeSupported('audio/webm')
          ? 'audio/webm'
          : ''

      const options: MediaRecorderOptions = { audioBitsPerSecond: 128000 }
      if (mimeType) options.mimeType = mimeType

      const recorder = new MediaRecorder(stream, options)
      mediaRecorderRef.current = recorder
      chunksRef.current = []

      recorder.ondataavailable = (e) => {
        if (e.data.size > 0) chunksRef.current.push(e.data)
      }

      recorder.onstop = () => {
        const blob = new Blob(chunksRef.current, { type: mimeType || 'audio/webm' })
        setAudioBlob(blob)
        const url = URL.createObjectURL(blob)
        setAudioUrl(url)
        setStatus('preview')
        // Stop level animation
        if (animFrameRef.current) cancelAnimationFrame(animFrameRef.current)
        setAudioLevel(0)
      }

      recorder.start(1000) // chunks every 1 second
      setStatus('recording')
      setElapsed(0)
      timerRef.current = setInterval(() => setElapsed(t => t + 1), 1000)
      updateAudioLevel()
    } catch {
      setError('No se pudo acceder al micrófono. Verifica los permisos del navegador.')
    }
  }, [updateAudioLevel])

  const pauseRecording = useCallback(() => {
    if (mediaRecorderRef.current?.state === 'recording') {
      mediaRecorderRef.current.pause()
      setStatus('paused')
      if (timerRef.current) clearInterval(timerRef.current)
      if (animFrameRef.current) cancelAnimationFrame(animFrameRef.current)
      setAudioLevel(0)
    }
  }, [])

  const resumeRecording = useCallback(() => {
    if (mediaRecorderRef.current?.state === 'paused') {
      mediaRecorderRef.current.resume()
      setStatus('recording')
      timerRef.current = setInterval(() => setElapsed(t => t + 1), 1000)
      updateAudioLevel()
    }
  }, [updateAudioLevel])

  const stopRecording = useCallback(() => {
    if (timerRef.current) clearInterval(timerRef.current)
    mediaRecorderRef.current?.stop()
    streamRef.current?.getTracks().forEach(t => t.stop())
    if (audioCtxRef.current?.state !== 'closed') {
      audioCtxRef.current?.close().catch(() => {})
    }
  }, [])

  const discardRecording = useCallback(() => {
    if (audioUrl) URL.revokeObjectURL(audioUrl)
    setAudioBlob(null)
    setAudioUrl(null)
    setElapsed(0)
    setStatus('idle')
  }, [audioUrl])

  const uploadRecording = useCallback(async () => {
    if (!audioBlob) return
    setStatus('uploading')
    setError(null)
    try {
      const formData = new FormData()
      const ext = audioBlob.type.includes('webm') ? 'webm' : 'wav'
      formData.append('file', audioBlob, `Reunión_${meetingId}.${ext}`)
      formData.append('recording_type', 'audio')
      const resp = await api.post(`/meetings/${meetingId}/upload-recording`, formData, {
        headers: { 'Content-Type': 'multipart/form-data' },
      })
      setStatus('done')
      if (audioUrl) URL.revokeObjectURL(audioUrl)
      setAudioUrl(null)
      setAudioBlob(null)
      onRecordingComplete?.(resp.data?.file_url || '')
    } catch {
      setError('Error al subir la grabacion. Intentalo de nuevo.')
      setStatus('preview')
    }
  }, [audioBlob, audioUrl, meetingId, onRecordingComplete])

  const statusLabel = STATUS_LABELS[status]

  return (
    <div className="flex flex-col items-center gap-4 py-6">
      {/* Status message */}
      {statusLabel && (
        <div className={`text-sm font-medium px-3 py-1 rounded-full ${
          status === 'recording' ? 'bg-red-100 text-red-700' :
          status === 'paused' ? 'bg-amber-100 text-amber-700' :
          status === 'uploading' ? 'bg-blue-100 text-blue-700' :
          status === 'done' ? 'bg-green-100 text-green-700' :
          'bg-gray-100 text-gray-600'
        }`}>
          {status === 'recording' && <span className="inline-block w-2 h-2 bg-red-500 rounded-full mr-1.5 animate-pulse" />}
          {statusLabel}
        </div>
      )}

      {/* Error */}
      {error && (
        <p className="text-sm text-red-600 bg-red-50 px-3 py-1.5 rounded-lg">{error}</p>
      )}

      {/* Idle — Big red "Grabar" button */}
      {status === 'idle' && (
        <>
          <button
            onClick={startRecording}
            className="w-24 h-24 rounded-full bg-red-500 hover:bg-red-600 text-white flex flex-col items-center justify-center shadow-lg transition-all hover:scale-105 gap-1"
            title="Iniciar grabacion"
          >
            <Mic size={36} />
            <span className="text-xs font-semibold">Grabar</span>
          </button>
          <p className="text-sm text-gray-600 dark:text-gray-300">Pulsa para grabar la Reunión</p>
        </>
      )}

      {/* Recording / Paused state */}
      {(status === 'recording' || status === 'paused') && (
        <>
          {/* Animated microphone icon */}
          <div className="relative">
            <div className={`w-20 h-20 rounded-full flex items-center justify-center ${
              status === 'recording' ? 'bg-red-500 animate-pulse' : 'bg-amber-400'
            }`}>
              {status === 'recording'
                ? <Mic size={32} className="text-white" />
                : <MicOff size={32} className="text-white" />
              }
            </div>
            {status === 'recording' && (
              <span className="absolute -top-1 -right-1 w-4 h-4 bg-red-600 rounded-full animate-ping" />
            )}
          </div>

          {/* Timer */}
          <p className="text-3xl font-mono font-bold text-gray-800">{formatTime(elapsed)}</p>

          {/* Audio level indicator */}
          <div className="w-full max-w-xs">
            <div className="h-3 bg-gray-200 rounded-full overflow-hidden">
              <div
                className="h-full rounded-full transition-all duration-75"
                style={{
                  width: `${Math.max(2, audioLevel * 100)}%`,
                  backgroundColor: audioLevel > 0.7 ? '#ef4444' : audioLevel > 0.4 ? '#f59e0b' : '#22c55e',
                }}
              />
            </div>
            <p className="text-[10px] text-gray-500 dark:text-gray-400 text-center mt-1">Nivel de audio</p>
          </div>

          {/* Control buttons */}
          <div className="flex gap-3">
            {status === 'recording' ? (
              <button
                onClick={pauseRecording}
                className="flex items-center gap-2 px-5 py-2.5 bg-amber-500 text-white rounded-lg hover:bg-amber-600 transition-colors"
              >
                <Pause size={16} /> Pausar
              </button>
            ) : (
              <button
                onClick={resumeRecording}
                className="flex items-center gap-2 px-5 py-2.5 bg-green-600 text-white rounded-lg hover:bg-green-700 transition-colors"
              >
                <Play size={16} /> Reanudar
              </button>
            )}
            <button
              onClick={stopRecording}
              className="flex items-center gap-2 px-5 py-2.5 bg-gray-800 text-white rounded-lg hover:bg-gray-900 transition-colors"
            >
              <Square size={16} /> Parar
            </button>
          </div>
        </>
      )}

      {/* Preview state */}
      {status === 'preview' && audioUrl && (
        <div className="space-y-3 w-full max-w-md">
          <div className="flex items-center gap-3 p-3 bg-gray-50 rounded-lg">
            <Play size={20} className="text-gray-600 flex-shrink-0" />
            <div className="flex-1 min-w-0">
              <p className="text-sm font-medium text-gray-700">
                Grabación lista ({formatTime(elapsed)})
              </p>
              <audio controls src={audioUrl} className="w-full mt-1 h-8" />
            </div>
          </div>
          <div className="flex gap-2">
            <button
              onClick={uploadRecording}
              className="flex-1 flex items-center justify-center gap-2 px-4 py-2.5 bg-blue-600 text-white rounded-lg hover:bg-blue-700 font-medium transition-colors"
            >
              <Upload size={16} /> Guardar grabación
            </button>
            <button
              onClick={discardRecording}
              className="px-4 py-2.5 bg-gray-200 text-gray-700 rounded-lg hover:bg-gray-300 transition-colors"
            >
              Descartar
            </button>
          </div>
        </div>
      )}

      {/* Uploading state */}
      {status === 'uploading' && (
        <div className="flex flex-col items-center gap-3">
          <div className="w-12 h-12 border-4 border-blue-200 border-t-blue-600 rounded-full animate-spin" />
          <p className="text-sm text-gray-600 dark:text-gray-300">Subiendo grabación al servidor...</p>
        </div>
      )}

      {/* Done state */}
      {status === 'done' && (
        <div className="flex flex-col items-center gap-3">
          <div className="w-16 h-16 rounded-full bg-green-100 flex items-center justify-center">
            <Mic size={28} className="text-green-600" />
          </div>
          <p className="text-sm font-medium text-green-700">Grabación guardada correctamente</p>
          <button
            onClick={() => setStatus('idle')}
            className="text-sm text-blue-600 hover:text-blue-800 underline"
          >
            Grabar otra
          </button>
        </div>
      )}
    </div>
  )
}
