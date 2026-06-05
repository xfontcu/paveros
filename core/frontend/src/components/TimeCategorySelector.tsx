/**
 * TimeCategorySelector.tsx — Sprint 4 (V247)
 * Selector de categoría de tiempo para el operario en kiosk.
 * 5 categorías: PRODUCTIVE, PLANNED_STOP, UNPLANNED_STOP, QUALITY_CONTROL, SETUP.
 */
import { useState } from 'react'
import { useMutation, useQueryClient } from '@tanstack/react-query'
import { Clock, CheckCircle, Loader2, AlertTriangle } from 'lucide-react'
import { sessionsApi, getErrorMessage } from '../services/api'

export type TimeCategory =
  | 'PRODUCTIVE'
  | 'PLANNED_STOP'
  | 'UNPLANNED_STOP'
  | 'QUALITY_CONTROL'
  | 'SETUP'

const CATEGORY_CONFIG: Record<TimeCategory, {
  label: string
  desc: string
  color: string
  bg: string
  border: string
}> = {
  PRODUCTIVE: {
    label: 'Productivo',
    desc: 'Fabricación en curso',
    color: 'text-green-700',
    bg: 'bg-green-50',
    border: 'border-green-300',
  },
  PLANNED_STOP: {
    label: 'Parada Planificada',
    desc: 'Mantenimiento, cambio herramienta',
    color: 'text-blue-700',
    bg: 'bg-blue-50',
    border: 'border-blue-300',
  },
  UNPLANNED_STOP: {
    label: 'Parada No Planificada',
    desc: 'Avería, incidencia imprevista',
    color: 'text-red-700',
    bg: 'bg-red-50',
    border: 'border-red-300',
  },
  QUALITY_CONTROL: {
    label: 'Control de Calidad',
    desc: 'Inspección, medición dimensional',
    color: 'text-amber-700',
    bg: 'bg-amber-50',
    border: 'border-amber-300',
  },
  SETUP: {
    label: 'Preparación (Setup)',
    desc: 'Ajuste y preparación de máquina',
    color: 'text-purple-700',
    bg: 'bg-purple-50',
    border: 'border-purple-300',
  },
}

interface Props {
  sessionId: string
  operatorId: string
  currentCategory?: TimeCategory
  onCategoryChanged?: (category: TimeCategory) => void
  compact?: boolean
}

export default function TimeCategorySelector({
  sessionId,
  operatorId,
  currentCategory,
  onCategoryChanged,
  compact = false,
}: Props) {
  const queryClient = useQueryClient()
  const [error, setError] = useState<string | null>(null)
  const [success, setSuccess] = useState<string | null>(null)

  const mutation = useMutation({
    mutationFn: (category: TimeCategory) =>
      sessionsApi.changeTimeCategory(sessionId, {
        operator_id: operatorId,
        new_category: category,
      }),
    onSuccess: (_, category) => {
      queryClient.invalidateQueries({ queryKey: ['session-time-segments', sessionId] })
      setError(null)
      setSuccess(`Categoría cambiada a "${CATEGORY_CONFIG[category].label}"`)
      setTimeout(() => setSuccess(null), 3000)
      onCategoryChanged?.(category)
    },
    onError: (err) => {
      setError(getErrorMessage(err))
      setTimeout(() => setError(null), 4000)
    },
  })

  return (
    <div className="space-y-2">
      {/* Cabecera */}
      {!compact && (
        <div className="flex items-center gap-2 mb-3">
          <Clock size={16} className="text-gray-500 dark:text-gray-400" />
          <span className="text-sm font-medium text-gray-700">Categoría de tiempo</span>
        </div>
      )}

      {/* Feedback */}
      {error && (
        <div className="flex items-center gap-1.5 text-xs text-red-600 bg-red-50 px-3 py-1.5 rounded-lg border border-red-200">
          <AlertTriangle size={13} />
          {error}
        </div>
      )}
      {success && (
        <div className="flex items-center gap-1.5 text-xs text-green-600 bg-green-50 px-3 py-1.5 rounded-lg border border-green-200">
          <CheckCircle size={13} />
          {success}
        </div>
      )}

      {/* Botones de categoría */}
      <div className={`grid gap-2 ${compact ? 'grid-cols-5' : 'grid-cols-1 sm:grid-cols-2 lg:grid-cols-3'}`}>
        {(Object.entries(CATEGORY_CONFIG) as [TimeCategory, typeof CATEGORY_CONFIG[TimeCategory]][]).map(([cat, cfg]) => {
          const isActive = currentCategory === cat
          const isPending = mutation.isPending && mutation.variables === cat

          return (
            <button
              key={cat}
              onClick={() => mutation.mutate(cat)}
              disabled={mutation.isPending || isActive}
              className={`
                flex items-center gap-2.5 px-3 py-2.5 rounded-xl border-2 text-left transition-all
                ${isActive
                  ? `${cfg.bg} ${cfg.border} ring-2 ring-offset-1 ring-current ${cfg.color}`
                  : `bg-white border-gray-200 hover:${cfg.bg} hover:${cfg.border} text-gray-600`
                }
                ${mutation.isPending && !isPending ? 'opacity-50 cursor-not-allowed' : ''}
                ${compact ? 'flex-col items-center text-center gap-1' : ''}
              `}
            >
              {isPending ? (
                <Loader2 size={compact ? 16 : 14} className="animate-spin flex-shrink-0" />
              ) : isActive ? (
                <CheckCircle size={compact ? 16 : 14} className={`flex-shrink-0 ${cfg.color}`} />
              ) : (
                <div className={`w-2.5 h-2.5 rounded-full flex-shrink-0 ${
                  cat === 'PRODUCTIVE' ? 'bg-green-400' :
                  cat === 'PLANNED_STOP' ? 'bg-blue-400' :
                  cat === 'UNPLANNED_STOP' ? 'bg-red-400' :
                  cat === 'QUALITY_CONTROL' ? 'bg-amber-400' :
                  'bg-purple-400'
                }`} />
              )}
              {compact ? (
                <span className="text-[10px] font-medium leading-tight">{cfg.label.split(' ')[0]}</span>
              ) : (
                <div>
                  <div className={`text-xs font-semibold ${isActive ? cfg.color : 'text-gray-700'}`}>
                    {cfg.label}
                  </div>
                  <div className="text-[10px] text-gray-500 dark:text-gray-400">{cfg.desc}</div>
                </div>
              )}
            </button>
          )
        })}
      </div>
    </div>
  )
}
