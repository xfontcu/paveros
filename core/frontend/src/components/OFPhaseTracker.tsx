/**
 * OFPhaseTracker — Timeline visual de fases de fabricación en una OF.
 * Muestra estado, tiempo real vs estimado, operario, subcontratación.
 */
import { useState } from 'react'
import {
  Play, CheckCircle, SkipForward, Clock, Truck, User, Loader2, Pause, Pencil, Plus, Trash2
} from 'lucide-react'
import { useOFComponentPhases, useStartPhase, useCompletePhase, useSkipPhase, usePhaseTypes } from '../hooks/useApi'
import api from '../services/api'
import { useQueryClient } from '@tanstack/react-query'

interface Props {
  ofId: string
  lineId: string
}

const STATUS_CONFIG: Record<string, { label: string; color: string; bg: string }> = {
  pending: { label: 'Pendiente', color: 'text-gray-500', bg: 'bg-gray-100' },
  in_progress: { label: 'En curso', color: 'text-blue-600', bg: 'bg-blue-100' },
  completed: { label: 'Completada', color: 'text-green-600', bg: 'bg-green-100' },
  skipped: { label: 'Saltada', color: 'text-orange-500', bg: 'bg-orange-100' },
  on_hold: { label: 'Pausada', color: 'text-yellow-600', bg: 'bg-yellow-100' },
}

export default function OFPhaseTracker({ ofId, lineId }: Props) {
  const queryClient = useQueryClient()
  const { data: phases, isLoading } = useOFComponentPhases(ofId, lineId)
  const { data: phaseTypes } = usePhaseTypes()
  const startMut = useStartPhase()
  const completeMut = useCompletePhase()
  const skipMut = useSkipPhase()
  const [completingId, setCompletingId] = useState<string | null>(null)
  const [actualMinutes, setActualMinutes] = useState('')
  const [editingEstId, setEditingEstId] = useState<string | null>(null)
  const [editEstValue, setEditEstValue] = useState('')
  const [showAddPhase, setShowAddPhase] = useState(false)
  const [newPhaseTypeId, setNewPhaseTypeId] = useState('')
  const [newPhaseEst, setNewPhaseEst] = useState('')
  const [saving, setSaving] = useState(false)

  interface TrackerPhase {
    id: string
    phase_type_id?: string
    phase_name: string
    status: string
    sequence_order?: number
    estimated_minutes?: number
    actual_minutes?: number
    is_subcontracted?: boolean
    supplier_name?: string
    material_provided_by_paver?: boolean
    operator_name?: string
  }
  const phaseList: TrackerPhase[] = (phases as TrackerPhase[]) || []

  const completed = phaseList.filter(p => p.status === 'completed' || p.status === 'skipped').length
  const total = phaseList.length

  const handleStart = (phaseId: string) => {
    startMut.mutate({ ofId, lineId, phaseId })
  }

  const handleComplete = (phaseId: string) => {
    if (!actualMinutes || parseInt(actualMinutes) <= 0) return
    completeMut.mutate(
      { ofId, lineId, phaseId, data: { actual_minutes: parseInt(actualMinutes) } },
      { onSuccess: () => { setCompletingId(null); setActualMinutes('') } }
    )
  }

  const handleSkip = (phaseId: string) => {
    if (confirm('¿Saltar esta fase? Se requiere nivel 3.')) {
      skipMut.mutate({ ofId, lineId, phaseId })
    }
  }

  const invalidate = () => queryClient.invalidateQueries({ queryKey: ['of-phases', ofId, lineId] })

  const handleUpdateEstimated = async (phaseId: string) => {
    const val = parseInt(editEstValue)
    if (!val || val <= 0) return
    setSaving(true)
    try {
      await api.put(`/manufacturing-orders/${ofId}/components/${lineId}/phases/${phaseId}`, {
        estimated_minutes: val,
      })
      invalidate()
    } catch { /* handled by error boundary */ }
    setSaving(false)
    setEditingEstId(null)
  }

  const handleAddPhase = async () => {
    if (!newPhaseTypeId) return
    setSaving(true)
    try {
      await api.post(`/manufacturing-orders/${ofId}/components/${lineId}/phases`, {
        phase_type_id: newPhaseTypeId,
        sequence_order: (phaseList.length + 1) * 10,
        estimated_minutes: newPhaseEst ? parseInt(newPhaseEst) : null,
      })
      invalidate()
      setShowAddPhase(false)
      setNewPhaseTypeId('')
      setNewPhaseEst('')
    } catch { /* handled by error boundary */ }
    setSaving(false)
  }

  const handleDeletePhase = async (phaseId: string) => {
    if (!confirm('¿Eliminar esta fase?')) return
    setSaving(true)
    try {
      await api.delete(`/manufacturing-orders/${ofId}/components/${lineId}/phases/${phaseId}`)
      invalidate()
    } catch { /* handled by error boundary */ }
    setSaving(false)
  }

  const usedTypeIds = new Set(phaseList.map((p: { phase_type_id?: string }) => p.phase_type_id).filter(Boolean))
  const availableTypes = (phaseTypes as Array<{ id: string; name: string }> || []).filter(pt => !usedTypeIds.has(pt.id))

  if (isLoading) return <div className="text-xs text-gray-500 dark:text-gray-400">Cargando fases...</div>
  if (total === 0 && !showAddPhase) return (
    <div className="text-xs text-gray-500 dark:text-gray-400 italic flex items-center gap-2">
      Sin fases definidas
      <button onClick={() => setShowAddPhase(true)} className="text-blue-500 hover:text-blue-700">
        <Plus className="w-3 h-3 inline" /> Añadir
      </button>
    </div>
  )

  return (
    <div className="space-y-2">
      {/* Progress bar */}
      <div className="flex items-center gap-2 text-xs text-gray-600 dark:text-gray-300">
        <div className="flex-1 h-2 bg-gray-200 rounded-full overflow-hidden">
          <div
            className="h-full bg-green-500 rounded-full transition-all duration-300"
            style={{ width: `${total > 0 ? (completed / total) * 100 : 0}%` }}
          />
        </div>
        <span className="font-mono">{completed}/{total}</span>
      </div>

      {/* Phase list */}
      <div className="space-y-1">
        {phaseList.map((phase) => {
          const cfg = STATUS_CONFIG[phase.status] || STATUS_CONFIG.pending
          const isCompleting = completingId === phase.id

          return (
            <div key={phase.id} className="flex items-center gap-2 text-sm border rounded px-3 py-1.5 bg-white">
              {/* Status indicator */}
              <div className={`w-2 h-2 rounded-full ${
                phase.status === 'completed' ? 'bg-green-500' :
                phase.status === 'in_progress' ? 'bg-blue-500 animate-pulse' :
                phase.status === 'skipped' ? 'bg-orange-400' :
                'bg-gray-300'
              }`} />

              {/* Sequence */}
              <span className="text-xs font-mono text-gray-500 dark:text-gray-400 w-4">{phase.sequence_order}</span>

              {/* Phase name */}
              <span className={`flex-1 ${phase.status === 'skipped' ? 'line-through text-gray-500 dark:text-gray-400' : ''}`}>
                {phase.phase_name}
              </span>

              {/* Subcontract badge */}
              {phase.is_subcontracted ? (
                <span className="text-xs bg-purple-50 text-purple-600 px-1.5 py-0.5 rounded flex items-center gap-0.5">
                  <Truck className="w-3 h-3" />
                  {phase.supplier_name || 'Ext.'}
                  {phase.material_provided_by_paver ? ' (mat. Pàver)' : ''}
                </span>
              ) : null}

              {/* Operator */}
              {phase.operator_name && phase.operator_name.trim() && (
                <span className="text-xs text-gray-500 dark:text-gray-400 flex items-center gap-0.5">
                  <User className="w-3 h-3" /> {phase.operator_name.trim().split(' ')[0]}
                </span>
              )}

              {/* Time display (editable estimated) */}
              <div className="flex items-center gap-1 text-xs min-w-[80px] justify-end">
                <Clock className="w-3 h-3 text-gray-500 dark:text-gray-400" />
                {phase.actual_minutes ? (
                  <span className={phase.estimated_minutes && phase.actual_minutes > phase.estimated_minutes ? 'text-red-500 font-semibold' : 'text-green-600'}>
                    {phase.actual_minutes}m
                  </span>
                ) : editingEstId === phase.id ? (
                  <div className="flex items-center gap-0.5">
                    <input
                      type="number"
                      value={editEstValue}
                      onChange={e => setEditEstValue(e.target.value)}
                      className="w-12 text-xs border rounded px-1 py-0.5"
                      autoFocus
                      onKeyDown={e => e.key === 'Enter' && handleUpdateEstimated(phase.id)}
                    />
                    <button onClick={() => handleUpdateEstimated(phase.id)} disabled={saving} className="text-green-600 text-xs">✓</button>
                    <button onClick={() => setEditingEstId(null)} className="text-gray-500 dark:text-gray-400 text-xs">✗</button>
                  </div>
                ) : (
                  <span
                    className="text-gray-500 dark:text-gray-400 cursor-pointer hover:text-blue-500 group"
                    onClick={() => { setEditingEstId(phase.id); setEditEstValue(phase.estimated_minutes?.toString() || '') }}
                    title="Editar tiempo estimado"
                  >
                    {phase.estimated_minutes ? `~${phase.estimated_minutes}m` : '—'}
                    <Pencil className="w-2.5 h-2.5 inline ml-0.5 opacity-0 group-hover:opacity-100" />
                  </span>
                )}
                {phase.actual_minutes && phase.estimated_minutes ? (
                  <span className="text-gray-300">/ {phase.estimated_minutes}m</span>
                ) : null}
              </div>

              {/* Status badge */}
              <span className={`text-xs px-1.5 py-0.5 rounded ${cfg.bg} ${cfg.color} min-w-[70px] text-center`}>
                {cfg.label}
              </span>

              {/* Actions */}
              <div className="flex items-center gap-1 min-w-[60px] justify-end">
                {phase.status === 'pending' && (
                  <>
                    <button
                      onClick={() => handleStart(phase.id)}
                      disabled={startMut.isPending}
                      className="text-blue-500 hover:text-blue-700 p-0.5"
                      title="Iniciar fase"
                    >
                      <Play className="w-4 h-4" />
                    </button>
                    <button
                      onClick={() => handleSkip(phase.id)}
                      className="text-orange-400 hover:text-orange-600 p-0.5"
                      title="Saltar fase"
                    >
                      <SkipForward className="w-4 h-4" />
                    </button>
                    <button
                      onClick={() => handleDeletePhase(phase.id)}
                      disabled={saving}
                      className="text-red-300 hover:text-red-500 p-0.5"
                      title="Eliminar fase"
                    >
                      <Trash2 className="w-3.5 h-3.5" />
                    </button>
                  </>
                )}
                {phase.status === 'in_progress' && !isCompleting && (
                  <button
                    onClick={() => { setCompletingId(phase.id); setActualMinutes(phase.estimated_minutes?.toString() || '') }}
                    className="text-green-500 hover:text-green-700 p-0.5"
                    title="Completar fase"
                  >
                    <CheckCircle className="w-4 h-4" />
                  </button>
                )}
                {phase.status === 'in_progress' && isCompleting && (
                  <div className="flex items-center gap-1">
                    <input
                      type="number"
                      value={actualMinutes}
                      onChange={e => setActualMinutes(e.target.value)}
                      placeholder="min"
                      className="w-14 text-xs border rounded px-1 py-0.5"
                      autoFocus
                      onKeyDown={e => e.key === 'Enter' && handleComplete(phase.id)}
                    />
                    <button
                      onClick={() => handleComplete(phase.id)}
                      disabled={completeMut.isPending}
                      className="text-green-600 text-xs"
                    >
                      {completeMut.isPending ? <Loader2 className="w-3 h-3 animate-spin" /> : '✓'}
                    </button>
                    <button onClick={() => setCompletingId(null)} className="text-gray-500 dark:text-gray-400 text-xs">✗</button>
                  </div>
                )}
                {phase.status === 'on_hold' && (
                  <button
                    onClick={() => handleStart(phase.id)}
                    className="text-blue-500 hover:text-blue-700 p-0.5"
                    title="Reanudar"
                  >
                    <Pause className="w-4 h-4" />
                  </button>
                )}
              </div>
            </div>
          )
        })}
      </div>

      {/* Add phase button & form */}
      {showAddPhase ? (
        <div className="flex items-center gap-2 text-xs border border-dashed border-blue-300 rounded px-3 py-2 bg-blue-50">
          <select
            value={newPhaseTypeId}
            onChange={e => setNewPhaseTypeId(e.target.value)}
            className="text-xs border rounded px-1 py-0.5 flex-1"
          >
            <option value="">Tipo de fase...</option>
            {availableTypes.map(pt => (
              <option key={pt.id} value={pt.id}>{pt.name}</option>
            ))}
          </select>
          <input
            type="number"
            value={newPhaseEst}
            onChange={e => setNewPhaseEst(e.target.value)}
            placeholder="Est. min"
            className="w-16 text-xs border rounded px-1 py-0.5"
          />
          <button onClick={handleAddPhase} disabled={saving || !newPhaseTypeId} className="text-green-600 hover:text-green-800 text-xs font-medium">
            {saving ? <Loader2 className="w-3 h-3 animate-spin" /> : 'Añadir'}
          </button>
          <button onClick={() => setShowAddPhase(false)} className="text-gray-500 dark:text-gray-400 hover:text-gray-600 text-xs">Cancelar</button>
        </div>
      ) : (
        <button
          onClick={() => setShowAddPhase(true)}
          className="text-xs text-blue-500 hover:text-blue-700 flex items-center gap-0.5"
        >
          <Plus className="w-3 h-3" /> Añadir fase
        </button>
      )}
    </div>
  )
}
