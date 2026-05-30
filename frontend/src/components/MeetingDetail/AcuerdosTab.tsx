/**
 * MeetingDetail - Acuerdos Tab
 */
import { Handshake, Sparkles, User, Clock, Loader2 } from 'lucide-react'
import { Card } from '../ui'
import { useMeetingAgreements } from '../../hooks/useApi'
import clsx from 'clsx'
import { extractItems } from '../../services/api'

export default function AcuerdosTab({ meetingId }: { meetingId: string }) {
  const { data: agreementsRaw, isLoading } = useMeetingAgreements(meetingId)

  const agreements = extractItems<Record<string, unknown>>(agreementsRaw, 'agreements')

  const priorityConfig: Record<string, { label: string; bg: string; text: string }> = {
    low:      { label: 'Baja',     bg: 'bg-gray-100',   text: 'text-gray-600' },
    medium:   { label: 'Media',    bg: 'bg-blue-100',   text: 'text-blue-700' },
    high:     { label: 'Alta',     bg: 'bg-orange-100', text: 'text-orange-700' },
    critical: { label: 'Critica',  bg: 'bg-red-100',    text: 'text-red-700' },
  }

  const statusConfig: Record<string, { label: string; bg: string; text: string }> = {
    pendiente:  { label: 'Pendiente',  bg: 'bg-gray-100',   text: 'text-gray-600' },
    en_curso:   { label: 'En curso',   bg: 'bg-blue-100',   text: 'text-blue-700' },
    completado: { label: 'Completado', bg: 'bg-green-100',  text: 'text-green-700' },
    vencido:    { label: 'Vencido',    bg: 'bg-red-100',    text: 'text-red-700' },
    cancelado:  { label: 'Cancelado',  bg: 'bg-gray-100',   text: 'text-gray-500' },
  }

  return (
    <Card title={`Acuerdos (${agreements.length})`} icon={<Handshake size={18} />}>
      <div className="space-y-3">
        {isLoading ? (
          <div className="flex items-center justify-center py-8">
            <Loader2 className="animate-spin text-gray-500 dark:text-gray-400" size={24} />
          </div>
        ) : agreements.length === 0 ? (
          <div className="text-center py-6">
            <Handshake size={32} className="mx-auto text-gray-300 mb-2" />
            <p className="text-sm text-gray-500 dark:text-gray-400">Sin acuerdos registrados</p>
            <p className="text-xs text-gray-300 mt-1">Los acuerdos se generan automaticamente al crear el acta con IA</p>
          </div>
        ) : (
          agreements.map((agr, idx) => {
            const priority = String(agr.priority || 'medium')
            const status = String(agr.status || 'pendiente')
            const prCfg = priorityConfig[priority] || priorityConfig.medium
            const stCfg = statusConfig[status] || statusConfig.pendiente
            const source = String(agr.source || 'manual')

            return (
              <div key={idx} className="border border-gray-100 rounded-lg p-4">
                <div className="flex items-start justify-between gap-2 mb-2">
                  <p className="text-sm font-medium text-gray-800 flex-1">{String(agr.agreement_text)}</p>
                  <div className="flex items-center gap-1.5 flex-shrink-0">
                    {source === 'ai' && (
                      <span className="inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-xs font-medium bg-purple-100 text-purple-700">
                        <Sparkles size={10} /> IA
                      </span>
                    )}
                    <span className={clsx('inline-flex px-2 py-0.5 rounded-full text-xs font-medium', prCfg.bg, prCfg.text)}>
                      {prCfg.label}
                    </span>
                    <span className={clsx('inline-flex px-2 py-0.5 rounded-full text-xs font-medium', stCfg.bg, stCfg.text)}>
                      {stCfg.label}
                    </span>
                  </div>
                </div>
                <div className="flex flex-wrap items-center gap-3 text-xs text-gray-600 dark:text-gray-300">
                  {Boolean(agr.responsible_full_name || agr.responsible_name) && (
                    <span className="flex items-center gap-1">
                      <User size={10} /> {String(agr.responsible_full_name || agr.responsible_name)}
                    </span>
                  )}
                  {Boolean(agr.deadline) && (
                    <span className="flex items-center gap-1">
                      <Clock size={10} /> {new Date(String(agr.deadline)).toLocaleDateString('es-ES')}
                    </span>
                  )}
                  {Boolean(agr.confidence_score) && (
                    <span className="text-purple-400">
                      Confianza: {Math.round(Number(agr.confidence_score) * 100)}%
                    </span>
                  )}
                </div>
              </div>
            )
          })
        )}
      </div>
    </Card>
  )
}
