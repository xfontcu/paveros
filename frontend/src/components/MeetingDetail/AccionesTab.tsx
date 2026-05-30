/**
 * MeetingDetail - Acciónes Tab
 */
import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { CheckCircle, XCircle, Plus, Play, User, Clock } from 'lucide-react'
import { Button, Card } from '../ui'
import {
  useMeetingActions, useCreateMeetingAction, useStartMeetingAction,
  useCompleteMeetingAction, useCancelMeetingAction,
} from '../../hooks/useApi'
import clsx from 'clsx'
import { extractItems } from '../../services/api'

export default function AccionesTab({ meetingId }: { meetingId: string }) {
  const { t } = useTranslation()
  const { data: actionsRaw } = useMeetingActions(meetingId)
  const createMut = useCreateMeetingAction()
  const startMut = useStartMeetingAction()
  const completeMut = useCompleteMeetingAction()
  const cancelMut = useCancelMeetingAction()

  const actions = extractItems<Record<string, unknown>>(actionsRaw)

  const [showForm, setShowForm] = useState(false)
  const [newAction, setNewAction] = useState({ description: '', responsible_id: '', deadline: '' })

  const handleCreate = () => {
    if (!newAction.description.trim()) return
    const payload: Record<string, unknown> = { description: newAction.description.trim() }
    if (newAction.responsible_id) payload.responsible_id = newAction.responsible_id
    if (newAction.deadline) payload.deadline = newAction.deadline
    createMut.mutate({ id: meetingId, data: payload }, {
      onSuccess: () => { setNewAction({ description: '', responsible_id: '', deadline: '' }); setShowForm(false) },
    })
  }

  const getUrgencyBadge = (action: Record<string, unknown>) => {
    const status = String(action.status || '')
    if (status === 'completada' || status === 'cancelada') return null
    const deadline = action.deadline ? new Date(String(action.deadline)) : null
    if (!deadline) return null
    const now = new Date()
    const diff = Math.ceil((deadline.getTime() - now.getTime()) / (1000 * 60 * 60 * 24))
    if (diff < 0) return { label: 'Vencida', className: 'bg-red-100 text-red-700' }
    if (diff <= 3) return { label: 'Urgente', className: 'bg-orange-100 text-orange-700' }
    return { label: 'En plazo', className: 'bg-green-100 text-green-700' }
  }

  const actionStatusConfig: Record<string, { label: string; bg: string; text: string }> = {
    pendiente:   { label: 'Pendiente',   bg: 'bg-gray-100',   text: 'text-gray-600' },
    en_curso:    { label: 'En curso',    bg: 'bg-blue-100',   text: 'text-blue-700' },
    en_progreso: { label: 'En progreso', bg: 'bg-blue-100',   text: 'text-blue-700' },
    completada:  { label: 'Completada',  bg: 'bg-green-100',  text: 'text-green-700' },
    cancelada:   { label: 'Cancelada',   bg: 'bg-red-100',    text: 'text-red-700' },
    vencida:     { label: 'Vencida',     bg: 'bg-orange-100', text: 'text-orange-700' },
  }

  const anyPending = startMut.isPending || completeMut.isPending || cancelMut.isPending

  return (
    <Card title={`Acciónes (${actions.length})`} icon={<CheckCircle size={18} />}>
      <div className="space-y-3">
        {actions.length === 0 && !showForm && (
          <p className="text-sm text-gray-500 dark:text-gray-400 text-center py-4">Sin acciónes registradas</p>
        )}

        {actions.map((action, idx) => {
          const st = String(action.status || 'pendiente')
          const stCfg = actionStatusConfig[st] || actionStatusConfig.pendiente
          const urgency = getUrgencyBadge(action)
          return (
            <div key={idx} className="border border-gray-100 rounded-lg p-4">
              <div className="flex items-start justify-between gap-2 mb-2">
                <p className="text-sm font-medium text-gray-800 flex-1">{String(action.description)}</p>
                <div className="flex items-center gap-1.5 flex-shrink-0">
                  {urgency && (
                    <span className={clsx('inline-flex px-2 py-0.5 rounded-full text-xs font-medium', urgency.className)}>
                      {urgency.label}
                    </span>
                  )}
                  <span className={clsx('inline-flex px-2 py-0.5 rounded-full text-xs font-medium', stCfg.bg, stCfg.text)}>
                    {stCfg.label}
                  </span>
                </div>
              </div>
              <div className="flex flex-wrap items-center gap-3 text-xs text-gray-600 dark:text-gray-300 mb-2">
                {Boolean(action.responsable || action.responsible_name) && (
                  <span className="flex items-center gap-1"><User size={10} /> {String(action.responsable || action.responsible_name)}</span>
                )}
                {Boolean(action.deadline) && (
                  <span className="flex items-center gap-1"><Clock size={10} /> {new Date(String(action.deadline)).toLocaleDateString('es-ES')}</span>
                )}
              </div>
              {/* Flow buttons */}
              {st !== 'completada' && st !== 'cancelada' && (
                <div className="flex gap-2">
                  {st === 'pendiente' && (
                    <Button variant="primary" size="sm" icon={<Play size={12} />} disabled={anyPending}
                      loading={startMut.isPending}
                      onClick={() => startMut.mutate({ meetingId, actionId: String(action.id) })}>
                      Iniciar
                    </Button>
                  )}
                  {(st === 'pendiente' || st === 'en_curso' || st === 'en_progreso' || st === 'vencida') && (
                    <Button variant="success" size="sm" icon={<CheckCircle size={12} />} disabled={anyPending}
                      loading={completeMut.isPending}
                      onClick={() => completeMut.mutate({ meetingId, actionId: String(action.id) })}>
                      Completar
                    </Button>
                  )}
                  <Button variant="danger" size="sm" icon={<XCircle size={12} />} disabled={anyPending}
                    loading={cancelMut.isPending}
                    onClick={() => cancelMut.mutate({ meetingId, actionId: String(action.id) })}>
                    Cancelar
                  </Button>
                </div>
              )}
            </div>
          )
        })}

        {/* New action form */}
        {showForm && (
          <div className="border border-paver-blue/20 bg-paver-blue/5 rounded-lg p-4 space-y-3">
            <input
              type="text"
              value={newAction.description}
              onChange={e => setNewAction(prev => ({ ...prev, description: e.target.value }))}
              placeholder="Descripción de la acción..."
              className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
            />
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
              <input
                type="text"
                value={newAction.responsible_id}
                onChange={e => setNewAction(prev => ({ ...prev, responsible_id: e.target.value }))}
                placeholder="ID del responsable..."
                className="px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
              />
              <input
                type="date"
                value={newAction.deadline}
                onChange={e => setNewAction(prev => ({ ...prev, deadline: e.target.value }))}
                className="px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
              />
            </div>
            <div className="flex gap-2 justify-end">
              <Button variant="ghost" size="sm" onClick={() => setShowForm(false)}>{t('common.cancel')}</Button>
              <Button variant="primary" size="sm" loading={createMut.isPending} disabled={!newAction.description.trim()} onClick={handleCreate}>
                {t('hardcoded.createAction')}
              </Button>
            </div>
          </div>
        )}

        {!showForm && (
          <Button variant="secondary" size="sm" icon={<Plus size={14} />} onClick={() => setShowForm(true)}>
            Anadir acción
          </Button>
        )}
      </div>
    </Card>
  )
}
