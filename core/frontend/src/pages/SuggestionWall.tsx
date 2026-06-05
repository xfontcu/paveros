/**
 * SuggestionWall.tsx - Muro Publico de Sugerencias
 * PaverBD - Migration 101 (Gemini Gaps)
 *
 * Pantalla publica tipo Kanban con semaforo:
 * 🟢 Resuelta | 🟡 En curso | 🔴 Rechazada | ⚪ Pendiente
 * Muestra texto sanitizado + acción tomada + impacto economico
 */
import { useState, useEffect, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import { clsx } from 'clsx'
import api from '../services/api'
import {
  Lightbulb, TrendingUp, Clock, CheckCircle2, XCircle,
  DollarSign, Award,
} from 'lucide-react'

interface WallEntry {
  id: string
  proposal_code: string
  entry_type: string
  priority: string
  category: string
  display_title: string
  display_description: string
  status: string
  action_taken: string | null
  response_text: string | null
  actual_saving_eur: number | null
  created_at: string
  completion_date: string | null
  responded_at: string | null
  proposer_display: string
  affected_department: string | null
  efficacy_level: string | null
  annual_impact_eur: number | null
  wall_status: string
}

const WALL_STATUS_CONFIG: Record<string, { label: string; color: string; bg: string; icon: typeof CheckCircle2 }> = {
  success: { label: 'Exito Confirmado', color: 'text-green-700', bg: 'bg-green-50 border-green-200', icon: Award },
  resolved: { label: 'Resuelta', color: 'text-green-600', bg: 'bg-green-50 border-green-200', icon: CheckCircle2 },
  in_progress: { label: 'En Curso', color: 'text-amber-700', bg: 'bg-amber-50 border-amber-200', icon: Clock },
  rejected: { label: 'Evaluada - No Viable', color: 'text-red-600', bg: 'bg-red-50 border-red-200', icon: XCircle },
  pending: { label: 'Pendiente', color: 'text-gray-600', bg: 'bg-gray-50 border-gray-200', icon: Clock },
}

export default function SuggestionWall() {
  const { t } = useTranslation()
  const [entries, setEntries] = useState<WallEntry[]>([])
  const [loading, setLoading] = useState(true)
  const [stats, setStats] = useState({ total: 0, resolved: 0, savings: 0, hours: 0 })

  const loadWall = useCallback(async () => {
    setLoading(true)
    try {
      const { data } = await api.get('/api/v1/suggestions/wall')
      const items = Array.isArray(data) ? data : data.entries || []
      setEntries(items)

      // Calculate stats
      const resolved = items.filter((e: WallEntry) => e.wall_status === 'success' || e.wall_status === 'resolved').length
      const savings = items.reduce((sum: number, e: WallEntry) => sum + (e.annual_impact_eur || e.actual_saving_eur || 0), 0)
      setStats({ total: items.length, resolved, savings: Math.round(savings), hours: 0 })
    } catch {
      // handled by empty state
    } finally {
      setLoading(false)
    }
  }, [])

  useEffect(() => { loadWall() }, [loadWall])

  return (
    <div className="max-w-7xl mx-auto">
      {/* Header + Stats Banner */}
      <div className="bg-gradient-to-r from-amber-500 to-orange-500 rounded-2xl p-6 mb-6 text-white shadow-lg">
        <div className="flex items-center gap-3 mb-4">
          <Lightbulb size={28} />
          <div>
            <h1 className="text-2xl font-bold">{t('suggestionWall.title')}</h1>
            <p className="text-amber-100 text-sm">{t('suggestionWall.subtitle')}</p>
          </div>
        </div>
        <div className="grid grid-cols-3 gap-4">
          <div className="bg-white/20 rounded-xl p-3 text-center">
            <div className="text-2xl font-bold">{stats.total}</div>
            <div className="text-xs text-amber-100">Propuestas Recibidas</div>
          </div>
          <div className="bg-white/20 rounded-xl p-3 text-center">
            <div className="text-2xl font-bold">{stats.resolved}</div>
            <div className="text-xs text-amber-100">{t('suggestionWall.implemented')}</div>
          </div>
          <div className="bg-white/20 rounded-xl p-3 text-center flex items-center justify-center gap-1">
            <DollarSign size={18} />
            <div className="text-2xl font-bold">{stats.savings.toLocaleString('es-ES')}</div>
            <div className="text-xs text-amber-100 ml-1">EUR ahorrados</div>
          </div>
        </div>
      </div>

      {/* Entries */}
      {loading ? (
        <div className="flex items-center justify-center py-16">
          <div className="animate-spin h-8 w-8 border-4 border-amber-400 border-t-transparent rounded-full" />
        </div>
      ) : entries.length === 0 ? (
        <div className="text-center py-16 bg-white rounded-xl border border-gray-100">
          <Lightbulb size={40} className="mx-auto text-gray-300 mb-3" />
          <p className="text-gray-600 dark:text-gray-300">{t('suggestionWall.noPublicEntries')}</p>
        </div>
      ) : (
        <div className="grid gap-4">
          {entries.map(entry => {
            const cfg = WALL_STATUS_CONFIG[entry.wall_status] || WALL_STATUS_CONFIG.pending
            const Icon = cfg.icon
            return (
              <div key={entry.id}
                className={clsx('rounded-xl border p-5 transition-all hover:shadow-md', cfg.bg)}>
                <div className="flex items-start justify-between gap-4">
                  <div className="flex-1 min-w-0">
                    {/* Status + Code */}
                    <div className="flex items-center gap-2 mb-2">
                      <Icon size={16} className={cfg.color} />
                      <span className={clsx('text-xs font-semibold uppercase', cfg.color)}>{cfg.label}</span>
                      <span className="text-[10px] text-gray-500 dark:text-gray-400 font-mono">{entry.proposal_code}</span>
                      {entry.affected_department && (
                        <span className="text-[10px] text-gray-500 dark:text-gray-400">| {entry.affected_department}</span>
                      )}
                    </div>
                    {/* Title + Description */}
                    <h3 className="text-base font-semibold text-gray-800 mb-1">{entry.display_title}</h3>
                    <p className="text-sm text-gray-600 mb-3">{entry.display_description}</p>

                    {/* Action Taken */}
                    {(entry.action_taken || entry.response_text) && (
                      <div className="bg-white rounded-lg p-3 border border-gray-100">
                        <h4 className="text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase mb-1">{t('suggestionWall.paverResponse')}</h4>
                        <p className="text-sm text-gray-700">{entry.action_taken || entry.response_text}</p>
                      </div>
                    )}
                  </div>

                  {/* Impact badge */}
                  {(entry.annual_impact_eur || entry.actual_saving_eur) && (
                    <div className="bg-green-100 border border-green-300 rounded-xl p-3 text-center min-w-[100px]">
                      <TrendingUp size={18} className="text-green-600 mx-auto mb-1" />
                      <div className="text-lg font-bold text-green-700">
                        {(entry.annual_impact_eur || entry.actual_saving_eur || 0).toLocaleString('es-ES')} EUR
                      </div>
                      <div className="text-[10px] text-green-600">{t('suggestionWall.annualImpact')}</div>
                    </div>
                  )}
                </div>

                {/* Footer */}
                <div className="flex items-center gap-4 mt-3 pt-3 border-t border-gray-100/50 text-[11px] text-gray-500 dark:text-gray-400">
                  <span>{entry.proposer_display}</span>
                  <span>{new Date(entry.created_at).toLocaleDateString('es-ES')}</span>
                  {entry.completion_date && <span>Completada: {new Date(entry.completion_date).toLocaleDateString('es-ES')}</span>}
                  {entry.efficacy_level && entry.efficacy_level !== 'pendiente' && (
                    <span className="inline-flex items-center gap-1">
                      <Award size={10} /> Eficacia: {entry.efficacy_level}
                    </span>
                  )}
                </div>
              </div>
            )
          })}
        </div>
      )}
    </div>
  )
}
