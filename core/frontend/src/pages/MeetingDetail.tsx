/**
 * MeetingDetail - PaverBD
 * Detalle de Reunión con 7 tabs: General, Orden del Dia, Grabacion, Acta, Acuerdos, Acciónes, Objetos Vinculados.
 */
import { useState } from 'react'
import { useParams, useNavigate } from 'react-router-dom'
import {
  ArrowLeft, Users, FileText, CheckCircle,
  Mic, Link2, Lightbulb, ListOrdered, Handshake, Download,
} from 'lucide-react'
import { Button } from '../components/ui'
import { useMeeting } from '../hooks/useApi'
import { useTranslation } from 'react-i18next'
import clsx from 'clsx'

import GeneralTab from '../components/MeetingDetail/GeneralTab'
import OrdenDiaTab from '../components/MeetingDetail/OrdenDiaTab'
import GrabacionTab from '../components/MeetingDetail/GrabacionTab'
import ActaTab from '../components/MeetingDetail/ActaTab'
import AcuerdosTab from '../components/MeetingDetail/AcuerdosTab'
import AccionesTab from '../components/MeetingDetail/AccionesTab'
import DecisionesTab from '../components/MeetingDetail/DecisionesTab'
import ObjetosTab from '../components/MeetingDetail/ObjetosTab'

// ---- Config ----
const meetingTypeLabels: Record<string, string> = {
  Producción: 'Producción', calidad: 'Calidad', mantenimiento: 'Mantenimiento',
  direccion: 'Dirección', diseno: 'Diseño', seguridad: 'Seguridad',
  mejora_continua: 'Mejora Continua', Fabricación: 'Fabricación',
  comercial: 'Comercial', Homologación: 'Homologación', revisión: 'Revisión',
  general: 'General',
}

type TabKey = 'general' | 'agenda' | 'grabacion' | 'acta' | 'acuerdos' | 'acciónes' | 'decisiones' | 'objetos'
const tabs: { key: TabKey; label: string; icon: typeof Users }[] = [
  { key: 'general', label: 'General', icon: Users },
  { key: 'agenda', label: 'Orden del Día', icon: ListOrdered },
  { key: 'grabacion', label: 'Grabación', icon: Mic },
  { key: 'acta', label: 'Acta', icon: FileText },
  { key: 'acuerdos', label: 'Acuerdos', icon: Handshake },
  { key: 'acciónes', label: 'Acciónes', icon: CheckCircle },
  { key: 'decisiones', label: 'Decisiones', icon: Lightbulb },
  { key: 'objetos', label: 'Objetos Vinculados', icon: Link2 },
]

export default function MeetingDetail() {
  const { t } = useTranslation()
  const { id } = useParams<{ id: string }>()
  const navigate = useNavigate()
  const { data: meeting, isLoading } = useMeeting(id!)
  const [activeTab, setActiveTab] = useState<TabKey>('general')

  if (isLoading) {
    return (
      <div className="animate-pulse space-y-4">
        <div className="h-10 bg-gray-100 rounded-lg w-1/3" />
        <div className="h-64 bg-gray-100 rounded-xl" />
      </div>
    )
  }

  const m = meeting as Record<string, unknown> | undefined
  if (!m) return <div className="text-center py-12 text-gray-500 dark:text-gray-400">{t('meetingDetail.notFound')}</div>

  return (
    <div className="space-y-4">
      {/* Header */}
      <div className="flex flex-col sm:flex-row sm:items-center gap-3">
        <Button variant="ghost" size="sm" onClick={() => navigate('/meetings')}>
          <ArrowLeft size={16} /> {t('meetings.back')}
        </Button>
        <div className="flex-1 min-w-0">
          <h1 className="text-2xl font-bold text-gray-800">{String(m.title)}</h1>
          <p className="text-sm text-gray-600 dark:text-gray-300 mt-0.5">
            {meetingTypeLabels[String(m.meeting_type)] || String(m.meeting_type || '')}
            {Boolean(m.meeting_date) && (
              <> - {new Date(String(m.meeting_date)).toLocaleDateString('es-ES', { day: '2-digit', month: 'long', year: 'numeric' })}</>
            )}
          </p>
        </div>

        {/* Recording status button */}
        <div className="flex gap-2 flex-shrink-0">
          {m.recording_file_path ? (
            <>
              <Button
                variant="secondary"
                size="sm"
                icon={<Download size={14} />}
                onClick={() => {
                  const downloadUrl = `/api/v1/meetings/${id}/download-recording`
                  window.open(downloadUrl, '_blank')
                }}
              >
                {t('meetingDetail.downloadRecording')}
              </Button>
            </>
          ) : (
            <Button
              variant="secondary"
              size="sm"
              icon={<Mic size={14} />}
              onClick={() => setActiveTab('grabacion')}
            >
              {t('meetingDetail.goToRecording')}
            </Button>
          )}
        </div>
      </div>

      {/* Tabs */}
      <div className="flex gap-1 bg-gray-100 p-1 rounded-lg overflow-x-auto">
        {tabs.map(t => {
          const Icon = t.icon
          return (
            <button
              key={t.key}
              onClick={() => setActiveTab(t.key)}
              className={clsx(
                'flex items-center gap-1.5 px-4 py-2 rounded-md text-sm font-medium transition-colors whitespace-nowrap',
                activeTab === t.key
                  ? 'bg-white text-paver-blue shadow-sm'
                  : 'text-gray-600 dark:text-gray-300 hover:text-gray-700'
              )}
            >
              <Icon size={14} />
              {t.label}
            </button>
          )
        })}
      </div>

      {/* Tab content */}
      {activeTab === 'general' && <GeneralTab m={m} />}
      {activeTab === 'agenda' && <OrdenDiaTab meetingId={id!} />}
      {activeTab === 'grabacion' && <GrabacionTab meetingId={id!} m={m} />}
      {activeTab === 'acta' && <ActaTab meetingId={id!} m={m} />}
      {activeTab === 'acuerdos' && <AcuerdosTab meetingId={id!} />}
      {activeTab === 'acciónes' && <AccionesTab meetingId={id!} />}
      {activeTab === 'decisiones' && <DecisionesTab meetingId={id!} />}
      {activeTab === 'objetos' && <ObjetosTab meetingId={id!} />}
    </div>
  )
}
