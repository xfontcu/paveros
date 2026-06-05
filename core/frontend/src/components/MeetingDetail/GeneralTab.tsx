/**
 * MeetingDetail - General Tab
 */
import { Users, Calendar, MapPin, User, CheckCircle, XCircle } from 'lucide-react'
import { Card } from '../ui'
import { normalizeApiList } from '../../utils/normalizeApiList'

const meetingTypeLabels: Record<string, string> = {
  Producción: 'Producción', calidad: 'Calidad', mantenimiento: 'Mantenimiento',
  direccion: 'Dirección', diseno: 'Diseño', seguridad: 'Seguridad',
  mejora_continua: 'Mejora Continua', Fabricación: 'Fabricación',
  comercial: 'Comercial', Homologación: 'Homologación', revisión: 'Revisión',
  general: 'General',
}

export default function GeneralTab({ m }: { m: Record<string, unknown> }) {
  const attendees = normalizeApiList<Record<string, unknown>>(m.attendees)

  return (
    <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
      <Card title="Información de la Reunión" icon={<Users size={18} />}>
        <dl className="space-y-3 text-sm">
          <div>
            <dt className="text-gray-600 dark:text-gray-300 text-xs">Titulo</dt>
            <dd className="font-medium text-gray-800">{String(m.title)}</dd>
          </div>
          <div>
            <dt className="text-gray-600 dark:text-gray-300 text-xs">Tipo</dt>
            <dd className="font-medium text-gray-800">{meetingTypeLabels[String(m.meeting_type)] || String(m.meeting_type || '-')}</dd>
          </div>
          <div>
            <dt className="text-gray-600 dark:text-gray-300 text-xs">Fecha y hora</dt>
            <dd className="font-medium text-gray-800 flex items-center gap-1.5">
              <Calendar size={14} className="text-gray-500 dark:text-gray-400" />
              {m.meeting_date
                ? new Date(String(m.meeting_date)).toLocaleString('es-ES', {
                    day: '2-digit', month: 'long', year: 'numeric', hour: '2-digit', minute: '2-digit',
                  })
                : '-'}
            </dd>
          </div>
          <div>
            <dt className="text-gray-600 dark:text-gray-300 text-xs">Lugar</dt>
            <dd className="font-medium text-gray-800 flex items-center gap-1.5">
              <MapPin size={14} className="text-gray-500 dark:text-gray-400" />
              {String(m.location || 'No especificado')}
            </dd>
          </div>
          <div>
            <dt className="text-gray-600 dark:text-gray-300 text-xs">Convocante</dt>
            <dd className="font-medium text-gray-800 flex items-center gap-1.5">
              <User size={14} className="text-gray-500 dark:text-gray-400" />
              {String(m.convocante_nombre || m.convener_name || '-')}
            </dd>
          </div>
          {Boolean(m.objectives) && (
            <div>
              <dt className="text-gray-600 dark:text-gray-300 text-xs">Objetivos</dt>
              <dd className="font-medium text-gray-800 whitespace-pre-wrap">{String(m.objectives)}</dd>
            </div>
          )}
        </dl>
      </Card>

      <Card title={`Asistentes (${attendees.length})`} icon={<Users size={18} />}>
        {attendees.length === 0 ? (
          <p className="text-sm text-gray-500 dark:text-gray-400 text-center py-4">Sin asistentes registrados</p>
        ) : (
          <div className="divide-y divide-gray-100">
            {attendees.map((a, idx) => (
              <div key={idx} className="flex items-center gap-3 py-2.5">
                <div className="w-8 h-8 rounded-full bg-paver-blue/10 flex items-center justify-center">
                  <User size={16} className="text-paver-blue" />
                </div>
                <div className="flex-1">
                  <span className="text-sm font-medium text-gray-800">{String(a.staff_name || a.external_name || a.full_name || a.name || '-')}</span>
                  {Boolean(a.role) && (
                    <span className="ml-2 text-xs text-gray-500 dark:text-gray-400">{String(a.role)}</span>
                  )}
                </div>
                {a.attended ? (
                  <CheckCircle size={14} className="text-green-500" />
                ) : (
                  <XCircle size={14} className="text-gray-300" />
                )}
              </div>
            ))}
          </div>
        )}
      </Card>
    </div>
  )
}
