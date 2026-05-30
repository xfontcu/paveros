/**
 * MeetingDetail - Grabación Tab
 * Uses MeetingRecorder for live recording + file upload fallback.
 */
import { useState, useRef, useCallback } from 'react'
import { CheckCircle, Mic, Upload, Download, FileText, Copy, Loader2, AlertTriangle } from 'lucide-react'
import { Card, Button } from '../ui'
import api from '../../services/api'
import MeetingRecorder from '../MeetingRecorder'
import { useTranscribeMeeting } from '../../hooks/useApi'

export default function GrabacionTab({ meetingId, m }: { meetingId: string; m: Record<string, unknown> }) {
  const [uploading, setUploading] = useState(false)
  const [uploadSuccess, setUploadSuccess] = useState(false)
  const [copied, setCopied] = useState(false)
  const fileInputRef = useRef<HTMLInputElement>(null)
  const transcribeMut = useTranscribeMeeting()

  const hasRecording = Boolean(m.recording_file_path) || uploadSuccess

  const handleFileUpload = useCallback(async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0]
    if (!file) return
    setUploading(true)
    try {
      const formData = new FormData()
      formData.append('file', file)
      formData.append('recording_type', file.type.startsWith('video') ? 'video' : 'audio')
      await api.post(`/meetings/${meetingId}/upload-recording`, formData, {
        headers: { 'Content-Type': 'multipart/form-data' },
      })
      setUploadSuccess(true)
    } catch {
      alert('Error al subir el archivo')
    }
    setUploading(false)
  }, [meetingId])

  const handleRecordingComplete = useCallback(() => {
    setUploadSuccess(true)
  }, [])

  return (
    <div className="space-y-4">
      {/* Estado actual */}
      {hasRecording && (
        <Card title="Grabación guardada" icon={<CheckCircle size={18} className="text-green-500" />}>
          <div className="flex items-center gap-3">
            <div className="w-10 h-10 rounded-full bg-green-100 flex items-center justify-center">
              <Mic size={20} className="text-green-600" />
            </div>
            <div>
              <p className="text-sm font-medium text-gray-800">Grabación disponible</p>
              <p className="text-xs text-gray-600 dark:text-gray-300">
                {String(m.recording_type || 'audio')} -- Guardada en servidor
              </p>
            </div>
            {Boolean(m.recording_file_path) && (
              <a
                href={`/api/v1/meetings/${meetingId}/download-recording`}
                className="ml-auto flex items-center gap-1 text-sm text-blue-600 hover:text-blue-800"
              >
                <Download size={14} /> Descargar
              </a>
            )}
          </div>
        </Card>
      )}

      {/* Grabar en directo */}
      <Card title="Grabar Reunión" icon={<Mic size={18} />}>
        <MeetingRecorder
          meetingId={meetingId}
          onRecordingComplete={handleRecordingComplete}
        />
      </Card>

      {/* Transcripcion Whisper */}
      {hasRecording && (
        <Card title="Transcripcion (Whisper)" icon={<FileText size={18} />}>
          <div className="space-y-3">
            <div className="flex items-center gap-3">
              <Button
                variant="secondary"
                size="sm"
                icon={transcribeMut.isPending ? <Loader2 size={14} className="animate-spin" /> : <FileText size={14} />}
                loading={transcribeMut.isPending}
                onClick={() => transcribeMut.mutate(meetingId)}
                disabled={transcribeMut.isPending}
              >
                {transcribeMut.isPending ? 'Transcribiendo...' : m.transcript_text ? 'Re-transcribir' : 'Transcribir con Whisper'}
              </Button>
              {Boolean(m.transcript_status) && (
                <span className={`text-xs px-2 py-1 rounded-full font-medium ${
                  m.transcript_status === 'completada'
                    ? 'bg-green-100 text-green-700'
                    : 'bg-yellow-100 text-yellow-700'
                }`}>
                  {String(m.transcript_status)}
                </span>
              )}
            </div>

            {transcribeMut.isSuccess && (
              <div className="flex items-center gap-2 text-green-700 bg-green-50 px-3 py-2 rounded-lg text-sm">
                <CheckCircle size={14} />
                Transcripcion completada ({String((transcribeMut.data as Record<string, unknown>)?.transcript_length ?? 0)} caracteres, modelo: {String((transcribeMut.data as Record<string, unknown>)?.model || 'whisper-base')})
              </div>
            )}

            {transcribeMut.isError && (
              <div className="flex items-center gap-2 text-red-600 bg-red-50 px-3 py-2 rounded-lg text-sm">
                <AlertTriangle size={14} />
                Error al transcribir. Verifica que Whisper esta instalado (pip install openai-whisper).
              </div>
            )}

            {/* Mostrar transcripcion */}
            {(Boolean(m.transcript_text) || transcribeMut.isSuccess) && (
              <div className="relative">
                <div className="flex items-center justify-between mb-1">
                  <span className="text-xs font-medium text-gray-600 dark:text-gray-300">
                    Transcripcion {m.transcript_model ? `(${String(m.transcript_model)})` : ''}
                  </span>
                  <button
                    onClick={() => {
                      const text = String(
                        (transcribeMut.data as Record<string, unknown>)?.transcript || m.transcript_text || ''
                      )
                      navigator.clipboard.writeText(text)
                      setCopied(true)
                      setTimeout(() => setCopied(false), 2000)
                    }}
                    className="flex items-center gap-1 text-xs text-gray-600 dark:text-gray-300 hover:text-gray-700 px-2 py-1 rounded hover:bg-gray-100"
                  >
                    <Copy size={12} />
                    {copied ? 'Copiado!' : 'Copiar'}
                  </button>
                </div>
                <pre className="text-sm text-gray-700 whitespace-pre-wrap bg-gray-50 rounded-lg p-4 max-h-64 overflow-y-auto border border-gray-100">
                  {String(
                    (transcribeMut.data as Record<string, unknown>)?.transcript || m.transcript_text || ''
                  ).slice(0, 5000)}
                  {String(m.transcript_text || '').length > 5000 && '\n\n... (truncado)'}
                </pre>
              </div>
            )}
          </div>
        </Card>
      )}

      {/* Subir archivo existente */}
      <Card title="Subir grabacion existente" icon={<Upload size={18} />}>
        <div className="flex items-center gap-4">
          <input
            ref={fileInputRef}
            type="file"
            accept="audio/*,video/*"
            onChange={handleFileUpload}
            className="hidden"
          />
          <button
            onClick={() => fileInputRef.current?.click()}
            disabled={uploading}
            className="flex items-center gap-2 px-4 py-2 border border-gray-300 rounded-lg text-sm text-gray-700 hover:bg-gray-50 disabled:opacity-50"
          >
            <Upload size={16} /> {uploading ? 'Subiendo...' : 'Selecciónar archivo de audio/video'}
          </button>
          <p className="text-xs text-gray-500 dark:text-gray-400">MP3, WAV, WebM, MP4, etc.</p>
        </div>
      </Card>
    </div>
  )
}
