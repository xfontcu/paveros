/**
 * QualityGatesPanel - PaverBD
 * Shows the 6 quality gates for an entity (typically an OF) as a horizontal pipeline.
 * Each gate shows: name, status, evidence link, evaluation date.
 * Actions: evaluate, pass, override (level 4+).
 */
import { useState } from 'react'
import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query'
import {
  Shield, CheckCircle2, XCircle, Clock, AlertTriangle,
  Loader2, ChevronRight, Lock,
} from 'lucide-react'
import { cascadeApi } from '../services/api'
import { getErrorMessage } from '../services/api'
import { useAuth } from '../contexts/AuthContext'

type GateItem = {
  id: string
  gate_name: string
  gate_number: number
  status: string
  evaluated_at?: string
  evaluated_by_name?: string
  evidence_url?: string
  override_reason?: string
  override_by_name?: string
}

type GatesResponse = {
  entity_type: string
  entity_id: string
  gates: GateItem[]
  overall_status: string
}

const GATE_STATUS_CONFIG: Record<string, { bg: string; border: string; icon: typeof Shield; iconColor: string }> = {
  passed:  { bg: 'bg-green-900/30', border: 'border-green-700/50', icon: CheckCircle2, iconColor: 'text-green-400' },
  blocked: { bg: 'bg-red-900/30',   border: 'border-red-700/50',   icon: XCircle,      iconColor: 'text-red-400' },
  pending: { bg: 'bg-yellow-900/20', border: 'border-yellow-700/50', icon: Clock,       iconColor: 'text-yellow-400' },
  overridden: { bg: 'bg-orange-900/30', border: 'border-orange-700/50', icon: Lock, iconColor: 'text-orange-400' },
}

export default function QualityGatesPanel({ entityType, entityId }: { entityType: string; entityId: string }) {
  const { user } = useAuth()
  const queryClient = useQueryClient()
  const [overrideGateId, setOverrideGateId] = useState<string | null>(null)
  const [overrideReason, setOverrideReason] = useState('')
  const [actionError, setActionError] = useState<string | null>(null)

  const { data, isLoading, error } = useQuery<GatesResponse>({
    queryKey: ['cascade-gates', entityType, entityId],
    queryFn: () => cascadeApi.getGates(entityType, entityId),
    enabled: !!entityId,
  })

  const evaluateMut = useMutation({
    mutationFn: () => cascadeApi.evaluateGates(entityType, entityId),
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['cascade-gates', entityType, entityId] })
      setActionError(null)
    },
    onError: (err: unknown) => setActionError(getErrorMessage(err)),
  })

  const passMut = useMutation({
    mutationFn: (gateId: string) => cascadeApi.passGate(gateId),
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['cascade-gates', entityType, entityId] })
      setActionError(null)
    },
    onError: (err: unknown) => setActionError(getErrorMessage(err)),
  })

  const overrideMut = useMutation({
    mutationFn: ({ gateId, reason }: { gateId: string; reason: string }) =>
      cascadeApi.overrideGate(gateId, { reason }),
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['cascade-gates', entityType, entityId] })
      setOverrideGateId(null)
      setOverrideReason('')
      setActionError(null)
    },
    onError: (err: unknown) => setActionError(getErrorMessage(err)),
  })

  if (isLoading) {
    return (
      <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-8 flex items-center justify-center">
        <Loader2 className="animate-spin text-[#c8a96e]" size={24} />
        <span className="ml-2 text-sm text-gray-500 dark:text-gray-400">Cargando gates de calidad...</span>
      </div>
    )
  }

  if (error || !data) {
    return (
      <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-8 text-center">
        <Shield size={40} className="mx-auto mb-3 text-gray-600" />
        <p className="text-gray-600 dark:text-gray-300 text-sm">Sin gates de calidad configurados</p>
      </div>
    )
  }

  const gates = data.gates || []
  const overall = data.overall_status
  const canOverride = (user?.security_level ?? 0) >= 4

  return (
    <div className="space-y-4">
      {/* Overall status bar */}
      <div className={`rounded-xl border p-4 flex items-center justify-between ${
        overall === 'GO'
          ? 'bg-green-900/20 border-green-700/50'
          : overall === 'NO-GO'
          ? 'bg-red-900/20 border-red-700/50'
          : 'bg-yellow-900/20 border-yellow-700/50'
      }`}>
        <div className="flex items-center gap-3">
          <Shield size={20} className={overall === 'GO' ? 'text-green-400' : overall === 'NO-GO' ? 'text-red-400' : 'text-yellow-400'} />
          <div>
            <h3 className="text-sm font-semibold text-gray-200">Quality Gates</h3>
            <p className="text-xs text-gray-500 dark:text-gray-400">{entityType.toUpperCase()} {entityId}</p>
          </div>
        </div>
        <div className="flex items-center gap-3">
          <span className={`text-lg font-bold ${
            overall === 'GO' ? 'text-green-400' : overall === 'NO-GO' ? 'text-red-400' : 'text-yellow-400'
          }`}>
            {overall || 'PENDIENTE'}
          </span>
          <button
            onClick={() => evaluateMut.mutate()}
            disabled={evaluateMut.isPending}
            className="px-3 py-1.5 text-xs font-medium rounded-lg bg-[#c8a96e] text-gray-900 hover:bg-[#d4b87a] disabled:opacity-50 transition-colors"
          >
            {evaluateMut.isPending ? 'Evaluando...' : 'Evaluar Gates'}
          </button>
        </div>
      </div>

      {/* Error message */}
      {actionError && (
        <div className="bg-red-900/30 border border-red-700/50 rounded-lg p-3 text-sm text-red-300 flex items-center gap-2">
          <AlertTriangle size={14} />
          {actionError}
        </div>
      )}

      {/* Gate pipeline */}
      <div className="flex gap-2 overflow-x-auto pb-2">
        {gates.map((gate, idx) => {
          const cfg = GATE_STATUS_CONFIG[gate.status] || GATE_STATUS_CONFIG.pending
          const Icon = cfg.icon
          return (
            <div key={gate.id} className="flex items-center">
              <div className={`rounded-xl border ${cfg.border} ${cfg.bg} p-4 min-w-[180px] flex-shrink-0`}>
                {/* Gate header */}
                <div className="flex items-center gap-2 mb-3">
                  <Icon size={16} className={cfg.iconColor} />
                  <span className="text-xs font-bold text-gray-300">G{gate.gate_number}</span>
                </div>

                {/* Gate name */}
                <h4 className="text-sm font-semibold text-gray-200 mb-2 leading-tight">{gate.gate_name}</h4>

                {/* Status */}
                <div className="space-y-1 text-xs">
                  <div className="flex justify-between">
                    <span className="text-gray-600 dark:text-gray-300">Estado</span>
                    <span className={cfg.iconColor + ' font-medium'}>{gate.status}</span>
                  </div>
                  {gate.evaluated_at && (
                    <div className="flex justify-between">
                      <span className="text-gray-600 dark:text-gray-300">Evaluado</span>
                      <span className="text-gray-500 dark:text-gray-400">{new Date(gate.evaluated_at).toLocaleDateString('es-ES')}</span>
                    </div>
                  )}
                  {gate.evaluated_by_name && (
                    <div className="flex justify-between">
                      <span className="text-gray-600 dark:text-gray-300">Por</span>
                      <span className="text-gray-500 dark:text-gray-400 truncate ml-1">{gate.evaluated_by_name}</span>
                    </div>
                  )}
                  {gate.override_reason && (
                    <div className="mt-1 p-1.5 bg-orange-900/20 rounded text-orange-300">
                      Anulado: {gate.override_reason}
                    </div>
                  )}
                </div>

                {/* Actions */}
                <div className="mt-3 space-y-1">
                  {gate.status === 'pending' && (
                    <button
                      onClick={() => passMut.mutate(gate.id)}
                      disabled={passMut.isPending}
                      className="w-full px-2 py-1 text-xs font-medium rounded bg-green-800/50 text-green-300 hover:bg-green-800/70 transition-colors disabled:opacity-50"
                    >
                      {passMut.isPending ? '...' : 'Aprobar Gate'}
                    </button>
                  )}
                  {gate.status === 'blocked' && canOverride && (
                    <button
                      onClick={() => { setOverrideGateId(gate.id); setOverrideReason('') }}
                      className="w-full px-2 py-1 text-xs font-medium rounded bg-orange-800/50 text-orange-300 hover:bg-orange-800/70 transition-colors"
                    >
                      Anular Gate
                    </button>
                  )}
                  {gate.evidence_url && (
                    <a
                      href={gate.evidence_url}
                      target="_blank"
                      rel="noopener noreferrer"
                      className="block text-center text-xs text-blue-400 hover:text-blue-300 underline"
                    >
                      Ver evidencia
                    </a>
                  )}
                </div>
              </div>

              {/* Connector arrow */}
              {idx < gates.length - 1 && (
                <ChevronRight size={16} className="text-gray-600 mx-1 flex-shrink-0" />
              )}
            </div>
          )
        })}
      </div>

      {/* Override modal */}
      {overrideGateId && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/60">
          <div className="bg-gray-800 border border-gray-700 rounded-xl p-6 max-w-md w-full mx-4 space-y-4">
            <h3 className="text-lg font-semibold text-gray-200">Anular Quality Gate</h3>
            <p className="text-sm text-gray-500 dark:text-gray-400">
              Esta acción requiere nivel de seguridad 4 o superior. Proporciona un motivo:
            </p>
            <textarea
              value={overrideReason}
              onChange={(e) => setOverrideReason(e.target.value)}
              placeholder="Motivo de la anulación..."
              className="w-full p-3 bg-gray-900/60 border border-gray-700 rounded-lg text-sm text-gray-200 placeholder-gray-500 resize-none"
              rows={3}
            />
            <div className="flex justify-end gap-2">
              <button
                onClick={() => { setOverrideGateId(null); setOverrideReason('') }}
                className="px-4 py-2 text-sm text-gray-500 dark:text-gray-400 hover:text-gray-200 transition-colors"
              >
                Cancelar
              </button>
              <button
                onClick={() => overrideMut.mutate({ gateId: overrideGateId, reason: overrideReason })}
                disabled={!overrideReason.trim() || overrideMut.isPending}
                className="px-4 py-2 text-sm font-medium rounded-lg bg-orange-700 text-white hover:bg-orange-600 disabled:opacity-50 transition-colors"
              >
                {overrideMut.isPending ? 'Anulando...' : 'Confirmar Anulación'}
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  )
}
