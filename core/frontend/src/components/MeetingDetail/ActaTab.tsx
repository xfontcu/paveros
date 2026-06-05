/**
 * MeetingDetail - Acta Tab (with AI generation)
 */
import { useState } from 'react'
import { FileText, CheckCircle, Sparkles, AlertTriangle, Copy } from 'lucide-react'
import { Button, Card } from '../ui'
import {
  useMeetingMinutes, useUpdateMeetingMinutes, useApproveMeetingMinutes,
  useGenerateActa,
} from '../../hooks/useApi'
import { usePermissions } from '../../hooks/usePermissions'
import clsx from 'clsx'

export default function ActaTab({ meetingId, m }: { meetingId: string; m: Record<string, unknown> }) {
  const { data: minutesRaw } = useMeetingMinutes(meetingId)
  const updateMut = useUpdateMeetingMinutes()
  const approveMut = useApproveMeetingMinutes()
  const generateActaMut = useGenerateActa()
  const { canApprove } = usePermissions()

  const minutes = minutesRaw as Record<string, unknown> | undefined
  const actaStatus = String(m.acta_status || minutes?.status || 'sin_acta')
  const isEditable = actaStatus !== 'aprobada'

  const [editContent, setEditContent] = useState<string | null>(null)
  const [copiedActa, setCopiedActa] = useState(false)
  const currentContent = editContent ?? String(m.acta_text || minutes?.content || '')

  const hasRecording = Boolean(m.recording_file_path)

  const handleSave = () => {
    if (editContent === null) return
    updateMut.mutate({ id: meetingId, data: { content: editContent } }, {
      onSuccess: () => setEditContent(null),
    })
  }

  const handleApprove = () => {
    approveMut.mutate(meetingId)
  }

  const handleGenerateActa = () => {
    generateActaMut.mutate(meetingId)
  }

  const actaStatusConfig: Record<string, { label: string; bg: string; text: string }> = {
    sin_acta:        { label: 'Sin acta',        bg: 'bg-gray-100',   text: 'text-gray-600' },
    borrador_ia:     { label: 'Borrador IA',     bg: 'bg-purple-100', text: 'text-purple-700' },
    borrador_manual: { label: 'Borrador Manual', bg: 'bg-yellow-100', text: 'text-yellow-700' },
    en_revisión:     { label: 'En revisión',     bg: 'bg-blue-100',   text: 'text-blue-700' },
    aprobada:        { label: 'Aprobada',        bg: 'bg-green-100',  text: 'text-green-700' },
  }
  const stCfg = actaStatusConfig[actaStatus] || actaStatusConfig.sin_acta

  return (
    <Card title="Acta de la Reunión" icon={<FileText size={18} />}>
      <div className="space-y-4">
        <div className="flex flex-col sm:flex-row items-start sm:items-center justify-between gap-3">
          <div className="flex items-center gap-2">
            <span className="text-sm text-gray-600 dark:text-gray-300">Estado:</span>
            <span className={clsx('inline-flex px-2.5 py-1 rounded-full text-xs font-medium', stCfg.bg, stCfg.text)}>
              {stCfg.label}
            </span>
          </div>
          <div className="flex flex-wrap gap-2">
            {/* AI Generation button */}
            {isEditable && hasRecording && (
              <Button
                variant="secondary"
                size="sm"
                icon={<Sparkles size={14} />}
                loading={generateActaMut.isPending}
                onClick={handleGenerateActa}
              >
                {generateActaMut.isPending ? 'Generando con 32B...' : 'Generar Acta con IA (32B)'}
              </Button>
            )}
            {isEditable && !hasRecording && actaStatus === 'sin_acta' && (
              <div className="flex items-center gap-1.5 text-xs text-amber-600 bg-amber-50 px-3 py-1.5 rounded-lg">
                <AlertTriangle size={12} />
                Graba la Reunión para generar acta con IA
              </div>
            )}
            {isEditable && editContent !== null && (
              <Button variant="primary" size="sm" loading={updateMut.isPending} onClick={handleSave}>
                Guardar
              </Button>
            )}
            {(actaStatus === 'borrador_ia' || actaStatus === 'borrador_manual' || actaStatus === 'en_revisión') && canApprove('gmao') && (
              <Button variant="success" size="sm" icon={<CheckCircle size={14} />} loading={approveMut.isPending} onClick={handleApprove}>
                Aprobar Acta
              </Button>
            )}
          </div>
        </div>

        {/* AI generation result */}
        {generateActaMut.isSuccess && (
          <div className="flex items-center gap-2 text-green-700 bg-green-50 px-3 py-2 rounded-lg text-sm">
            <CheckCircle size={14} />
            Acta generada. Transcripcion: {String((generateActaMut.data as Record<string, unknown>)?.transcript_length ?? 0)} chars. Acuerdos extraidos: {String((generateActaMut.data as Record<string, unknown>)?.agreements_extracted ?? 0)}.
          </div>
        )}

        {generateActaMut.isError && (
          <div className="flex items-center gap-2 text-red-600 bg-red-50 px-3 py-2 rounded-lg text-sm">
            <AlertTriangle size={14} />
            Error al generar acta. Verifica que la grabacion existe y Whisper esta instalado.
          </div>
        )}

        {/* Transcript info */}
        {Boolean(m.transcript_text) && (
          <details className="border border-gray-100 rounded-lg p-3">
            <summary className="text-sm font-medium text-gray-600 cursor-pointer">
              Transcripcion ({String(m.transcript_status || 'pendiente')}) - {String(m.transcript_model || '')}
            </summary>
            <pre className="mt-2 text-xs text-gray-600 dark:text-gray-300 whitespace-pre-wrap max-h-48 overflow-y-auto">
              {String(m.transcript_text).slice(0, 3000)}
              {String(m.transcript_text).length > 3000 && '...'}
            </pre>
          </details>
        )}

        {/* Copy button */}
        {currentContent && (
          <div className="flex justify-end">
            <button
              onClick={() => {
                navigator.clipboard.writeText(currentContent)
                setCopiedActa(true)
                setTimeout(() => setCopiedActa(false), 2000)
              }}
              className="flex items-center gap-1 text-xs text-gray-600 dark:text-gray-300 hover:text-gray-700 px-2 py-1 rounded hover:bg-gray-100"
            >
              <Copy size={12} />
              {copiedActa ? 'Copiado!' : 'Copiar acta'}
            </button>
          </div>
        )}

        {isEditable ? (
          <textarea
            value={currentContent}
            onChange={e => setEditContent(e.target.value)}
            onFocus={() => { if (editContent === null) setEditContent(currentContent) }}
            rows={15}
            placeholder="Escribe el acta de la Reunión o genera una automaticamente con IA..."
            className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue resize-none"
          />
        ) : (
          <div className="bg-gray-50 rounded-lg p-4">
            <p className="text-sm text-gray-700 whitespace-pre-wrap">
              {currentContent || 'Sin contenido'}
            </p>
          </div>
        )}
      </div>
    </Card>
  )
}
