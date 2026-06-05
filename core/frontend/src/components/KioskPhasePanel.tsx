/**
 * KioskPhasePanel — Panel de fichaje corrido optimizado para terminal de taller.
 * Diseñado para operarios con guantes: botones grandes, información clara a 2 m.
 * Usa checkin/checkout (phase_time_logs) — NO el start/complete de gestión.
 *
 * Flujo PGO:
 *  PENDIENTE  → [INICIAR]       → llama checkin (crea time_log, arranca fase si pending)
 *  EN CURSO   → [COMPLETAR ✓]   → llama checkout con phase_completed=true (cierra fase)
 *  EN CURSO   → [PAUSAR]        → muestra selector de motivo → checkout reason≠normal
 *  COMPLETADA → solo muestra estado
 *
 * Migración 22: checkout_reason (motivo pausa) + is_training_session (formación)
 */
import { useState, useEffect } from 'react'
import { normalizeApiList } from '../utils/normalizeApiList'
import {
  Play, CheckCircle2, LogOut, Loader2, Clock, AlertCircle,
  GraduationCap, Wrench, Zap, CalendarClock, HelpCircle, X, Brain,
} from 'lucide-react'
import { useOFComponentPhases, useCheckin, useCheckout, useOFQualityFlags, useAcknowledgeFlag, useOperatorFatigueRealtime } from '../hooks/useApi'
import MTMComparisonBar from './MTMComparisonBar'

interface FatigueData {
  auto_risk_level?: string
  auto_ifc_score?: number
  hours_7d?: number
  consecutive_days?: number
}

interface QualityFlagItem {
  id: string
  flag_id: string
  flag_type: string
  severity: 'info' | 'warning' | 'critical'
  title: string
  detail?: string
  metric_value?: number
  metric_threshold?: number
  is_acknowledged: boolean
  flag_created_at: string
  of_component_phase_id?: string
}

interface PhaseItem {
  id: string
  phase_id: string
  phase_type_id: string
  phase_name: string
  status: string
  sequence_order?: number
  estimated_minutes?: number
  actual_minutes?: number
  elapsed_minutes?: number
  active_sessions?: number
  started_at?: string
  mtm_standard_minutes?: number
  mtm_tolerance_pct?: number
  of_component_phase_id?: string
}
import QualityFlagBadge from './QualityFlagBadge'
import CriticalAlarmBanner, { type CriticalAlarm } from './CriticalAlarmBanner'
import { useAuth } from '../contexts/AuthContext'

interface Props {
  ofId: string
  lineId: string
  componentName?: string
}

// Motivos de pausa (sincronizados con ck_ptl_checkout_reason en DB)
const PAUSE_REASONS = [
  { value: 'end_of_shift',      label: 'Fin de turno',     icon: CalendarClock, color: 'bg-blue-700 hover:bg-blue-600' },
  { value: 'maintenance_pause', label: 'Mantenimiento',    icon: Wrench,        color: 'bg-yellow-700 hover:bg-yellow-600' },
  { value: 'machine_issue',     label: 'Avería máquina',   icon: Zap,           color: 'bg-red-700 hover:bg-red-600' },
  { value: 'other',             label: 'Otro motivo',      icon: HelpCircle,    color: 'bg-gray-600 hover:bg-gray-500' },
] as const

type PauseReason = typeof PAUSE_REASONS[number]['value']

function ElapsedTimer({ startedAt }: { startedAt: string }) {
  const [elapsed, setElapsed] = useState(0)

  useEffect(() => {
    const base = new Date(startedAt).getTime()
    const tick = () => setElapsed(Math.floor((Date.now() - base) / 1000))
    tick()
    const id = setInterval(tick, 1000)
    return () => clearInterval(id)
  }, [startedAt])

  const h = Math.floor(elapsed / 3600)
  const m = Math.floor((elapsed % 3600) / 60)
  const s = elapsed % 60
  return (
    <span className="font-mono text-3xl font-black text-green-400 tabular-nums">
      {h > 0 ? `${h}:` : ''}{String(m).padStart(2, '0')}:{String(s).padStart(2, '0')}
    </span>
  )
}

export default function KioskPhasePanel({ ofId, lineId, componentName }: Props) {
  const { data, isLoading, refetch } = useOFComponentPhases(ofId, lineId)
  const checkin = useCheckin()
  const checkout = useCheckout()
  const { data: ofFlags } = useOFQualityFlags(ofId)
  const ackFlag = useAcknowledgeFlag()
  const { user: authUser } = useAuth()
  const { data: fatigueData } = useOperatorFatigueRealtime(authUser?.staff_id ?? '')

  const allFlags = normalizeApiList<QualityFlagItem>(ofFlags)
  const criticalAlarms = allFlags.filter(
    (f): f is QualityFlagItem & CriticalAlarm => f.severity === 'critical' && !f.is_acknowledged && !!f.id && !!f.flag_type
  ) as CriticalAlarm[]

  const [error, setError] = useState<string | null>(null)
  const [confirmComplete, setConfirmComplete] = useState<string | null>(null)  // phaseId pidiendo confirmación
  const [pauseSelect, setPauseSelect] = useState<string | null>(null)          // phaseId en selector de motivo
  const [trainingPhase, setTrainingPhase] = useState<Set<string>>(new Set())   // fases marcadas como formación

  const phases: PhaseItem[] = normalizeApiList<PhaseItem>(data)
  const completed = phases.filter(p => p.status === 'completed' || p.status === 'skipped').length
  const total = phases.length
  const isBusy = checkin.isPending || checkout.isPending

  const toggleTraining = (phaseId: string) => {
    setTrainingPhase(prev => {
      const next = new Set(prev)
      if (next.has(phaseId)) next.delete(phaseId)
      else next.add(phaseId)
      return next
    })
  }

  const handleCheckin = (phaseId: string) => {
    setError(null)
    const isTraining = trainingPhase.has(phaseId)
    checkin.mutate(
      { ofId, lineId, phaseId, data: { is_training_session: isTraining } },
      {
        onSuccess: () => {
          setTrainingPhase(prev => { const n = new Set(prev); n.delete(phaseId); return n })
          refetch()
        },
        onError: (e: unknown) => setError((e as Error).message || 'Error al registrar entrada'),
      }
    )
  }

  const handleCheckout = (phaseId: string, phaseCompleted: boolean, reason: string = 'normal') => {
    setError(null)
    setConfirmComplete(null)
    setPauseSelect(null)
    checkout.mutate(
      { ofId, lineId, phaseId, data: { phase_completed: phaseCompleted, checkout_reason: reason } },
      {
        onSuccess: () => refetch(),
        onError: (e: unknown) => {
          const msg = (e as Error).message || ''
          if (msg.includes('409') || msg.includes('cerrada por otro')) {
            setError('La sesión fue cerrada por otro proceso. Estado actualizado.')
            refetch()
          } else {
            setError(msg || 'Error al registrar salida')
          }
        },
      }
    )
  }

  if (isLoading) {
    return (
      <div className="flex items-center justify-center py-16 text-gray-600 dark:text-gray-300">
        <Loader2 className="w-8 h-8 animate-spin mr-3" />
        <span className="text-lg">Cargando fases...</span>
      </div>
    )
  }

  if (total === 0) {
    return (
      <div className="text-center py-12 text-gray-600">
        <AlertCircle className="w-12 h-12 mx-auto mb-3 opacity-40" />
        <p className="text-lg">Sin fases definidas para este componente</p>
      </div>
    )
  }

  return (
    <div className="space-y-3">
      {/* Critical Alarm Banner — fixed at top, impossible to miss (Expert #11) */}
      <CriticalAlarmBanner
        alarms={criticalAlarms}
        onAcknowledge={(flagId) => ackFlag.mutate(flagId)}
        isAcknowledging={ackFlag.isPending}
      />
      {/* Spacer when banner is visible to prevent content overlap */}
      {criticalAlarms.length > 0 && <div style={{ height: 96 }} />}

      {/* Header componente + progreso */}
      <div className="flex items-center justify-between mb-2">
        {componentName && (
          <span className="text-xs text-gray-500 dark:text-gray-400 font-bold uppercase tracking-widest">
            {componentName}
          </span>
        )}
        <div className="flex items-center gap-3 ml-auto">
          <div className="h-2 w-40 bg-gray-700 rounded-full overflow-hidden">
            <div
              className="h-full bg-green-500 rounded-full transition-all duration-500"
              style={{ width: `${total > 0 ? (completed / total) * 100 : 0}%` }}
            />
          </div>
          <span className="text-sm font-mono text-gray-500 dark:text-gray-400">{completed}/{total}</span>
        </div>
      </div>

      {/* Error banner */}
      {error && (
        <div className="bg-red-900/30 border border-red-700 text-red-300 rounded-xl px-4 py-3 flex items-center gap-3">
          <AlertCircle className="w-5 h-5 flex-shrink-0" />
          <span className="text-sm">{error}</span>
          <button onClick={() => setError(null)} className="ml-auto text-red-400 hover:text-red-200 text-xl leading-none">×</button>
        </div>
      )}

      {/* Fatigue banner (Mig 28) */}
      {fatigueData && (fatigueData as FatigueData).auto_risk_level === 'critical' && (
        <div className="bg-red-900/40 border border-red-600 text-red-200 rounded-xl px-4 py-3 flex items-center gap-3">
          <Brain className="w-6 h-6 flex-shrink-0 text-red-400" />
          <div>
            <p className="font-bold text-sm">Fatiga Critica — Se recomienda relevo</p>
            <p className="text-xs text-red-300">
              IFC: {(fatigueData as FatigueData).auto_ifc_score?.toFixed(0)}/100 | {(fatigueData as FatigueData).hours_7d?.toFixed(1)}h (7d) | {(fatigueData as FatigueData).consecutive_days} dias consecutivos
            </p>
          </div>
        </div>
      )}
      {fatigueData && (fatigueData as FatigueData).auto_risk_level === 'high' && (
        <div className="bg-yellow-900/30 border border-yellow-700 text-yellow-200 rounded-xl px-4 py-3 flex items-center gap-3">
          <Brain className="w-6 h-6 flex-shrink-0 text-yellow-400" />
          <div>
            <p className="font-bold text-sm">Fatiga Elevada — Considere una pausa</p>
            <p className="text-xs text-yellow-300">
              IFC: {(fatigueData as FatigueData).auto_ifc_score?.toFixed(0)}/100 | {(fatigueData as FatigueData).hours_7d?.toFixed(1)}h (7d) | {(fatigueData as FatigueData).consecutive_days} dias consecutivos
            </p>
          </div>
        </div>
      )}

      {/* Lista de fases */}
      {phases.map((phase) => {
        const isPending    = phase.status === 'pending'
        const isInProgress = phase.status === 'in_progress'
        const isDone       = phase.status === 'completed' || phase.status === 'skipped'
        const isTraining   = trainingPhase.has(phase.id)
        const inPauseMode  = pauseSelect === phase.id
        const inConfirm    = confirmComplete === phase.id

        return (
          <div
            key={phase.id}
            className={`rounded-2xl border-2 p-5 transition-all duration-200 ${
              isInProgress
                ? 'border-green-500 bg-green-950/30 shadow-lg shadow-green-900/20'
                : isDone
                  ? 'border-gray-700 bg-gray-800/30 opacity-60'
                  : 'border-gray-700 bg-gray-800'
            }`}
          >
            <div className="flex items-start gap-4">
              {/* Número de secuencia */}
              <div className={`w-10 h-10 rounded-xl flex items-center justify-center text-lg font-black flex-shrink-0 ${
                isInProgress ? 'bg-green-500 text-white' :
                isDone       ? 'bg-gray-600 text-gray-500 dark:text-gray-400' :
                               'bg-gray-700 text-gray-500 dark:text-gray-400'
              }`}>
                {isDone ? '✓' : phase.sequence_order}
              </div>

              {/* Info fase */}
              <div className="flex-1 min-w-0">
                <h3 className={`text-xl font-bold ${isDone ? 'text-gray-600 dark:text-gray-300 line-through' : 'text-white'}`}>
                  {phase.phase_name}
                </h3>
                <div className="flex items-center gap-4 mt-1">
                  <span className="text-xs text-gray-600 dark:text-gray-300 flex items-center gap-1">
                    <Clock className="w-3 h-3" />
                    {phase.estimated_minutes ? `~${phase.estimated_minutes} min estimados` : 'Sin estimación'}
                  </span>
                  {phase.actual_minutes && (
                    <span className={`text-xs font-bold ${
                      phase.actual_minutes <= (phase.estimated_minutes || 9999)
                        ? 'text-green-400' : 'text-orange-400'
                    }`}>
                      {phase.actual_minutes} min reales
                    </span>
                  )}
                </div>

                {/* Timer en curso */}
                {isInProgress && phase.started_at && (
                  <div className="mt-3 flex items-center gap-2">
                    <div className="w-2 h-2 bg-green-400 rounded-full animate-pulse" />
                    <span className="text-xs text-green-400 uppercase font-bold tracking-wider">En curso</span>
                    <ElapsedTimer startedAt={phase.started_at} />
                  </div>
                )}

                {/* MTM Comparison — en fases completadas o en curso */}
                {(isDone || isInProgress) && phase.mtm_standard_minutes && (
                  <div className="mt-2">
                    <MTMComparisonBar
                      actualMinutes={phase.actual_minutes ?? null}
                      standardMinutes={phase.mtm_standard_minutes ?? null}
                      tolerancePct={phase.mtm_tolerance_pct || 15}
                      compact
                    />
                  </div>
                )}

                {/* Quality Flags de esta fase */}
                {allFlags.filter(f => f.of_component_phase_id === phase.id && !f.is_acknowledged).length > 0 && (
                  <div className="mt-2">
                    <QualityFlagBadge
                      flags={allFlags.filter(f => f.of_component_phase_id === phase.id) as React.ComponentProps<typeof QualityFlagBadge>['flags']}
                      onAcknowledge={(flagId) => ackFlag.mutate(flagId)}
                      compact
                    />
                  </div>
                )}

                {/* Toggle formación — solo en fases pendientes */}
                {isPending && (
                  <button
                    onClick={() => toggleTraining(phase.id)}
                    className={`mt-3 flex items-center gap-2 px-3 py-1.5 rounded-lg text-xs font-bold transition-all border ${
                      isTraining
                        ? 'bg-purple-700/40 border-purple-500 text-purple-300'
                        : 'bg-gray-700/40 border-gray-600 text-gray-600 dark:text-gray-300 hover:text-gray-400'
                    }`}
                  >
                    <GraduationCap className="w-3.5 h-3.5" />
                    {isTraining ? 'Sesión de FORMACIÓN' : 'En formación'}
                  </button>
                )}
              </div>

              {/* ── Acciónes ── */}
              <div className="flex flex-col gap-2 flex-shrink-0 min-w-[150px]">

                {/* INICIAR */}
                {isPending && (
                  <button
                    onClick={() => handleCheckin(phase.id)}
                    disabled={isBusy}
                    className="flex items-center gap-2 bg-blue-600 hover:bg-blue-500 active:scale-95 disabled:opacity-50 text-white font-black text-sm px-5 py-3 rounded-xl transition-all justify-center"
                  >
                    {isBusy ? <Loader2 className="w-5 h-5 animate-spin" /> : <Play className="w-5 h-5" />}
                    INICIAR
                  </button>
                )}

                {/* COMPLETAR + PAUSAR (estado normal) */}
                {isInProgress && !inPauseMode && !inConfirm && (
                  <div className="flex flex-col gap-2">
                    <button
                      onClick={() => setConfirmComplete(phase.id)}
                      disabled={isBusy}
                      className="flex items-center gap-2 bg-green-600 hover:bg-green-500 active:scale-95 disabled:opacity-50 text-white font-black text-sm px-5 py-3 rounded-xl transition-all justify-center"
                    >
                      {isBusy ? <Loader2 className="w-5 h-5 animate-spin" /> : <CheckCircle2 className="w-5 h-5" />}
                      COMPLETAR
                    </button>
                    <button
                      onClick={() => setPauseSelect(phase.id)}
                      disabled={isBusy}
                      className="flex items-center gap-2 bg-gray-600 hover:bg-gray-500 active:scale-95 disabled:opacity-50 text-white font-bold text-xs px-4 py-2 rounded-xl transition-all justify-center"
                    >
                      <LogOut className="w-4 h-4" />
                      PAUSAR SESIÓN
                    </button>
                  </div>
                )}

                {/* Selector de motivo de pausa */}
                {isInProgress && inPauseMode && (
                  <div className="bg-gray-800 border border-gray-600 rounded-xl p-3 space-y-2">
                    <div className="flex items-center justify-between mb-1">
                      <p className="text-xs text-gray-500 dark:text-gray-400 font-bold uppercase tracking-wider">Motivo de pausa</p>
                      <button
                        onClick={() => setPauseSelect(null)}
                        className="text-gray-600 dark:text-gray-300 hover:text-white transition-colors"
                      >
                        <X className="w-4 h-4" />
                      </button>
                    </div>
                    <div className="grid grid-cols-2 gap-2">
                      {PAUSE_REASONS.map(r => {
                        const Icon = r.icon
                        return (
                          <button
                            key={r.value}
                            onClick={() => handleCheckout(phase.id, false, r.value as PauseReason)}
                            disabled={isBusy}
                            className={`${r.color} text-white font-bold text-xs px-3 py-2.5 rounded-lg transition-all active:scale-95 disabled:opacity-50 flex flex-col items-center gap-1`}
                          >
                            <Icon className="w-4 h-4" />
                            {r.label}
                          </button>
                        )
                      })}
                    </div>
                  </div>
                )}

                {/* Confirmación de completar */}
                {isInProgress && inConfirm && (
                  <div className="flex flex-col gap-2 bg-green-900/40 border border-green-600 rounded-xl p-3">
                    <p className="text-xs text-green-300 font-bold text-center">¿Fase terminada?</p>
                    <button
                      onClick={() => handleCheckout(phase.id, true, 'normal')}
                      disabled={isBusy}
                      className="bg-green-600 hover:bg-green-500 text-white font-black text-sm px-4 py-2 rounded-lg transition-all active:scale-95"
                    >
                      {isBusy ? <Loader2 className="w-4 h-4 animate-spin mx-auto" /> : 'SÍ, COMPLETAR'}
                    </button>
                    <button
                      onClick={() => setConfirmComplete(null)}
                      className="text-gray-500 dark:text-gray-400 hover:text-white text-xs text-center py-1"
                    >
                      Cancelar
                    </button>
                  </div>
                )}
              </div>
            </div>
          </div>
        )
      })}
    </div>
  )
}
