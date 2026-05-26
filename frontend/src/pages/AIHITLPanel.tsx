/**
 * AIHITLPanel.tsx — Sprint 4 (V247)
 * Panel de revisión humana de sugerencias IA (Human-in-the-Loop).
 * Lista, detalle, aprobación/rechazo/edición/escalado.
 */
import { useState } from 'react'
import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query'
import {
  Brain, CheckCircle, XCircle, Edit3, ArrowUpCircle,
  ChevronDown, ChevronUp, Loader2, AlertTriangle, Gauge,
} from 'lucide-react'
import { aiHitlApi, getErrorMessage } from '../services/api'

type ReviewAction = 'approved' | 'rejected' | 'edited' | 'escalated'

interface Suggestion {
  id: number
  suggestion_type: string
  target_entity_type: string
  target_entity_id: string | null
  ai_model: string
  confidence: number
  payload: Record<string, unknown>
  rationale: string | null
  created_at: string | null
  expires_at: string | null
}

interface Props {
  companyId?: string
  reviewerId: string
}

export default function AIHITLPanel({ companyId, reviewerId }: Props) {
  const queryClient = useQueryClient()
  const [selectedId, setSelectedId] = useState<number | null>(null)
  const [editPayload, setEditPayload] = useState('')
  const [editReason, setEditReason] = useState('')
  const [toast, setToast] = useState<{ msg: string; type: 'ok' | 'err' } | null>(null)
  const [filterType, setFilterType] = useState<string>('')

  const showToast = (msg: string, type: 'ok' | 'err' = 'ok') => {
    setToast({ msg, type })
    setTimeout(() => setToast(null), 4000)
  }

  const { data, isLoading } = useQuery({
    queryKey: ['ai-suggestions-pending', companyId, filterType],
    queryFn: () => aiHitlApi.suggestionsPending({ company_id: companyId, suggestion_type: filterType || undefined }),
    refetchInterval: 30_000,
  })

  const suggestions: Suggestion[] = data?.suggestions ?? []
  const selected = suggestions.find(s => s.id === selectedId) ?? null

  const reviewMutation = useMutation({
    mutationFn: ({ id, action, reason, edited_payload }: {
      id: number; action: ReviewAction; reason?: string; edited_payload?: Record<string, unknown>
    }) => aiHitlApi.reviewSuggestion(id, { reviewer_id: reviewerId, action, reason, edited_payload }),
    onSuccess: (_, { action }) => {
      queryClient.invalidateQueries({ queryKey: ['ai-suggestions-pending'] })
      setSelectedId(null)
      setEditPayload('')
      setEditReason('')
      showToast(`Sugerencia ${ACTION_LABELS[action]} correctamente`)
    },
    onError: (err) => showToast(getErrorMessage(err), 'err'),
  })

  const handleReview = (action: ReviewAction) => {
    if (!selectedId) return
    let parsed: Record<string, unknown> | undefined
    if (action === 'edited') {
      try {
        parsed = JSON.parse(editPayload)
      } catch {
        showToast('El payload editado no es JSON válido', 'err')
        return
      }
    }
    reviewMutation.mutate({
      id: selectedId,
      action,
      reason: editReason || undefined,
      edited_payload: parsed,
    })
  }

  return (
    <div className="space-y-4">
      {/* Toast */}
      {toast && (
        <div className={`fixed top-4 right-4 z-50 flex items-center gap-2 px-4 py-3 rounded-xl shadow-lg text-sm font-medium ${
          toast.type === 'ok' ? 'bg-green-600 text-white' : 'bg-red-600 text-white'
        }`}>
          {toast.type === 'ok' ? <CheckCircle size={16} /> : <AlertTriangle size={16} />}
          {toast.msg}
        </div>
      )}

      {/* Cabecera */}
      <div className="flex items-center justify-between">
        <div className="flex items-center gap-3">
          <div className="p-2 bg-purple-100 rounded-xl">
            <Brain size={22} className="text-purple-600" />
          </div>
          <div>
            <h2 className="text-lg font-bold text-gray-900">Revisión IA — HITL</h2>
            <p className="text-xs text-gray-500">Human-in-the-Loop: {suggestions.length} sugerencias pendientes</p>
          </div>
        </div>
        <select
          value={filterType}
          onChange={e => setFilterType(e.target.value)}
          className="text-xs border border-gray-200 rounded-lg px-2 py-1.5 text-gray-600"
        >
          <option value="">Todos los tipos</option>
          <option value="MAINTENANCE_SCHEDULE">Mantenimiento</option>
          <option value="STOCK_REORDER">Reposición stock</option>
          <option value="QUALITY_ALERT">Alerta calidad</option>
          <option value="PRODUCTION_OPTIMIZATION">Optimización</option>
          <option value="STAFF_ASSIGNMENT">Asignación personal</option>
          <option value="ANOMALY_DETECTION">Anomalía</option>
          <option value="COST_REDUCTION">Reducción costes</option>
        </select>
      </div>

      {isLoading && (
        <div className="flex justify-center py-12">
          <Loader2 size={32} className="animate-spin text-purple-400" />
        </div>
      )}

      {!isLoading && suggestions.length === 0 && (
        <div className="text-center py-12">
          <Brain size={40} className="mx-auto text-gray-200 mb-3" />
          <p className="text-sm text-gray-400">No hay sugerencias pendientes de revisión</p>
        </div>
      )}

      {/* Lista + detalle */}
      <div className="grid grid-cols-1 lg:grid-cols-2 gap-4">
        {/* Lista */}
        <div className="space-y-2">
          {suggestions.map(s => (
            <button
              key={s.id}
              onClick={() => setSelectedId(selectedId === s.id ? null : s.id)}
              className={`w-full text-left rounded-xl border p-4 transition-all ${
                selectedId === s.id
                  ? 'bg-purple-50 border-purple-300 ring-1 ring-purple-200'
                  : 'bg-white border-gray-200 hover:border-purple-200 hover:bg-purple-50/30'
              }`}
            >
              <div className="flex items-center gap-3">
                <ConfidenceBadge value={s.confidence} />
                <div className="flex-1 min-w-0">
                  <div className="flex items-center gap-2">
                    <span className="text-xs font-mono bg-purple-100 text-purple-700 px-1.5 py-0.5 rounded">
                      {s.suggestion_type.replace('_', ' ')}
                    </span>
                    <span className="text-xs text-gray-400">{s.ai_model}</span>
                  </div>
                  <p className="text-sm font-medium text-gray-800 mt-0.5 truncate">
                    {s.target_entity_type}{s.target_entity_id ? ` #${s.target_entity_id}` : ''}
                  </p>
                  {s.rationale && (
                    <p className="text-xs text-gray-500 truncate mt-0.5">{s.rationale}</p>
                  )}
                </div>
                {selectedId === s.id ? <ChevronUp size={16} className="text-purple-400" /> : <ChevronDown size={16} className="text-gray-300" />}
              </div>
            </button>
          ))}
        </div>

        {/* Panel de detalle */}
        {selected && (
          <div className="bg-white rounded-xl border border-gray-200 p-5 space-y-4">
            <div>
              <h3 className="font-bold text-gray-900 mb-1">
                {selected.suggestion_type.replace(/_/g, ' ')}
              </h3>
              <p className="text-xs text-gray-400">
                Modelo: <span className="font-medium text-gray-600">{selected.ai_model}</span>
                {' · '}Confianza: <span className="font-medium text-gray-600">{Math.round(selected.confidence * 100)}%</span>
              </p>
            </div>

            {/* Payload */}
            <div>
              <p className="text-xs font-semibold text-gray-500 uppercase tracking-wider mb-1">Payload IA</p>
              <pre className="text-xs bg-gray-50 rounded-lg p-3 overflow-auto max-h-40 text-gray-700 font-mono">
                {JSON.stringify(selected.payload, null, 2)}
              </pre>
            </div>

            {/* Rationale */}
            {selected.rationale && (
              <div>
                <p className="text-xs font-semibold text-gray-500 uppercase tracking-wider mb-1">Justificación</p>
                <p className="text-sm text-gray-700 bg-amber-50 rounded-lg p-3 border border-amber-100">
                  {selected.rationale}
                </p>
              </div>
            )}

            {/* Motivo (todos los casos) */}
            <div>
              <label className="block text-xs font-medium text-gray-500 mb-1">
                Motivo / Comentario <span className="text-gray-400">(opcional)</span>
              </label>
              <textarea
                value={editReason}
                onChange={e => setEditReason(e.target.value)}
                rows={2}
                placeholder="Añade un comentario para el registro de auditoría..."
                className="w-full text-xs border border-gray-200 rounded-lg px-3 py-2 focus:outline-none focus:border-purple-400 resize-none"
              />
            </div>

            {/* Payload editado (solo para acción "edited") */}
            <div>
              <label className="block text-xs font-medium text-gray-500 mb-1">
                Payload editado <span className="text-gray-400">(JSON — solo si "Editar y aprobar")</span>
              </label>
              <textarea
                value={editPayload}
                onChange={e => setEditPayload(e.target.value)}
                rows={4}
                placeholder={JSON.stringify(selected.payload, null, 2)}
                className="w-full text-xs border border-gray-200 rounded-lg px-3 py-2 font-mono focus:outline-none focus:border-purple-400 resize-none"
              />
            </div>

            {/* Botones de acción */}
            <div className="grid grid-cols-2 gap-2">
              <button
                onClick={() => handleReview('approved')}
                disabled={reviewMutation.isPending}
                className="flex items-center justify-center gap-1.5 px-3 py-2.5 text-xs font-semibold bg-green-600 text-white rounded-lg hover:bg-green-700 disabled:opacity-50"
              >
                <CheckCircle size={14} /> Aprobar
              </button>
              <button
                onClick={() => handleReview('rejected')}
                disabled={reviewMutation.isPending}
                className="flex items-center justify-center gap-1.5 px-3 py-2.5 text-xs font-semibold bg-red-100 text-red-700 rounded-lg hover:bg-red-200 disabled:opacity-50"
              >
                <XCircle size={14} /> Rechazar
              </button>
              <button
                onClick={() => handleReview('edited')}
                disabled={reviewMutation.isPending || !editPayload}
                className="flex items-center justify-center gap-1.5 px-3 py-2.5 text-xs font-semibold bg-amber-100 text-amber-700 rounded-lg hover:bg-amber-200 disabled:opacity-50"
              >
                <Edit3 size={14} /> Editar y aprobar
              </button>
              <button
                onClick={() => handleReview('escalated')}
                disabled={reviewMutation.isPending}
                className="flex items-center justify-center gap-1.5 px-3 py-2.5 text-xs font-semibold bg-purple-100 text-purple-700 rounded-lg hover:bg-purple-200 disabled:opacity-50"
              >
                <ArrowUpCircle size={14} /> Escalar
              </button>
            </div>

            {reviewMutation.isPending && (
              <div className="flex justify-center">
                <Loader2 size={20} className="animate-spin text-purple-500" />
              </div>
            )}
          </div>
        )}
      </div>
    </div>
  )
}

function ConfidenceBadge({ value }: { value: number }) {
  const pct = Math.round(value * 100)
  const color = pct >= 80 ? 'text-green-600 bg-green-100' : pct >= 60 ? 'text-amber-600 bg-amber-100' : 'text-red-600 bg-red-100'
  return (
    <div className={`flex-shrink-0 flex flex-col items-center w-10 h-10 rounded-lg justify-center ${color}`}>
      <Gauge size={12} />
      <span className="text-[10px] font-bold">{pct}%</span>
    </div>
  )
}

const ACTION_LABELS: Record<ReviewAction, string> = {
  approved: 'aprobada',
  rejected: 'rechazada',
  edited: 'editada y aprobada',
  escalated: 'escalada',
}
