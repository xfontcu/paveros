/**
 * ActivityMonitor.tsx — {'Monitor de Actividad'} BD
 * Migración 063 — Vista unificada de toda la actividad del sistema
 * Filtros + IA local para búsqueda inteligente
 */
import { useState, useEffect, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import { Activity, Search, Shield, Users, Database, AlertTriangle, Clock, Send, Brain } from 'lucide-react'
import api from '../services/api'

const CATEGORIES = [
  { key: '', label: 'Todas', color: 'bg-gray-100' },
  { key: 'LOGIN', label: 'Logins', color: 'bg-blue-100 text-blue-700' },
  { key: 'DATA_CHANGE', label: 'Datos', color: 'bg-green-100 text-green-700' },
  { key: 'DDL_CHANGE', label: 'Estructura', color: 'bg-yellow-100 text-yellow-700' },
  { key: 'CUPULA', label: 'Cúpula', color: 'bg-purple-100 text-purple-700' },
  { key: 'SECURITY_ALERT', label: 'Seguridad', color: 'bg-red-100 text-red-700' },
]

const SEVERITY_COLORS: Record<string, string> = {
  info: 'bg-blue-50 border-blue-200 text-blue-800',
  warning: 'bg-amber-50 border-amber-200 text-amber-800',
  critical: 'bg-red-50 border-red-200 text-red-800',
}

const CATEGORY_ICONS: Record<string, typeof Activity> = {
  LOGIN: Users, DATA_CHANGE: Database, DDL_CHANGE: Shield,
  CUPULA: Shield, SECURITY_ALERT: AlertTriangle,
}

export default function ActivityMonitor() {
  const { t } = useTranslation()
  const [events, setEvents] = useState<Record<string, unknown>[]>([])
  const [stats, setStats] = useState<Record<string, unknown> | null>(null)
  const [loading, setLoading] = useState(true)
  const [category, setCategory] = useState('')
  const [severity, setSeverity] = useState('')
  const [userSearch, setUserSearch] = useState('')
  const [aiQuery, setAiQuery] = useState('')
  const [aiResults, setAiResults] = useState<Record<string, unknown> | null>(null)
  const [aiLoading, setAiLoading] = useState(false)

  const loadData = useCallback(async () => {
    setLoading(true)
    try {
      const params: Record<string, string> = {}
      if (category) params.category = category
      if (severity) params.severity = severity
      if (userSearch) params.user_search = userSearch
      const [feed, st] = await Promise.all([
        api.get('/security/activity-feed', { params }).then(r => r.data),
        api.get('/security/activity-feed/stats').then(r => r.data),
      ])
      setEvents(feed.events || [])
      setStats(st)
    } catch { /* handled by empty state */ }
    setLoading(false)
  }, [category, severity, userSearch])

  useEffect(() => { loadData() }, [loadData])

  async function handleAiSearch() {
    if (!aiQuery.trim()) return
    setAiLoading(true)
    try {
      const r = await api.post('/security/activity-feed/ai-search', null, { params: { question: aiQuery } })
      setAiResults(r.data)
    } catch { /* handled by empty state */ }
    setAiLoading(false)
  }

  const sessions = (stats?.active_sessions || []) as Record<string, unknown>[]
  const byCategory = (stats?.by_category || []) as Record<string, unknown>[]

  return (
    <div className="p-6 space-y-6">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-2xl font-bold text-gray-800 flex items-center gap-2">
            <Activity size={24} /> {t('activityMonitor.title')}
          </h1>
          <p className="text-sm text-gray-600 dark:text-gray-300">{t('activityMonitor.subtitle')}</p>
        </div>
        <div className="flex gap-3">
          {stats && (
            <>
              <div className="px-3 py-1 bg-red-100 text-red-700 rounded-full text-xs font-medium">
                {stats.alerts_pending as number} {t('activityMonitor.alertsPending')}
              </div>
              <div className="px-3 py-1 bg-amber-100 text-amber-700 rounded-full text-xs font-medium">
                {stats.failed_logins_24h as number} {t('activityMonitor.failedLogins24h')}
              </div>
            </>
          )}
        </div>
      </div>

      {sessions.length > 0 && (
        <div className="bg-white rounded-lg shadow p-4">
          <h3 className="text-sm font-semibold text-gray-600 mb-3 flex items-center gap-2">
            <Users size={16} className="text-green-500" /> {t('activityMonitor.activeSessions')}
          </h3>
          <div className="flex flex-wrap gap-3">
            {sessions.map((s, i) => (
              <div key={i} className="flex items-center gap-2 px-3 py-1.5 bg-green-50 rounded-lg border border-green-200">
                <div className="w-2 h-2 bg-green-500 rounded-full animate-pulse" />
                <span className="text-sm font-medium">{s.user_name as string}</span>
                <span className="text-xs text-gray-600 dark:text-gray-300">{s.ip_address as string}</span>
                <span className="text-xs text-gray-500 dark:text-gray-400">{t('activityMonitor.minutesAgo', { count: s.minutes_ago as number })}</span>
              </div>
            ))}
          </div>
        </div>
      )}

      {byCategory.length > 0 && (
        <div className="grid grid-cols-2 md:grid-cols-5 gap-3">
          {byCategory.map((c, i) => (
            <div key={i} className="bg-white rounded-lg shadow p-3 text-center cursor-pointer hover:ring-2 ring-blue-300"
                 onClick={() => setCategory(c.event_category as string)}>
              <div className="text-xl font-bold">{c.total as number}</div>
              <div className="text-xs text-gray-600 dark:text-gray-300">{c.event_category as string}</div>
            </div>
          ))}
        </div>
      )}

      <div className="bg-gradient-to-r from-purple-50 to-blue-50 rounded-lg shadow p-4">
        <div className="flex items-center gap-2 mb-2">
          <Brain size={18} className="text-purple-600" />
          <span className="text-sm font-semibold text-purple-700">{t('activityMonitor.aiSearch')}</span>
        </div>
        <div className="flex gap-2">
          <input
            value={aiQuery}
            onChange={e => setAiQuery(e.target.value)}
            onKeyDown={e => e.key === 'Enter' && handleAiSearch()}
            placeholder={t('activityMonitor.aiSearchPlaceholder')}
            className="flex-1 px-3 py-2 border rounded-lg text-sm focus:ring-2 ring-purple-300 outline-none"
          />
          <button onClick={handleAiSearch} disabled={aiLoading}
            className="px-4 py-2 bg-purple-600 text-white rounded-lg text-sm hover:bg-purple-700 disabled:opacity-50 flex items-center gap-1">
            {aiLoading ? <Clock size={14} className="animate-spin" /> : <Send size={14} />}
            {t('common.search')}
          </button>
        </div>
        {aiResults && (
          <div className="mt-3 p-3 bg-white rounded-lg border">
            <div className="text-xs text-gray-600 dark:text-gray-300 mb-2">
              {aiResults.ai_sql ? (
                <span>SQL generado: <code className="bg-gray-100 px-1 rounded text-[10px]">{aiResults.ai_sql as string}</code></span>
              ) : (
                <span>{t('activityMonitor.textSearchNoAi')}</span>
              )}
              <span className="ml-2 font-medium">{aiResults.count as number} resultados</span>
            </div>
            <div className="max-h-48 overflow-auto space-y-1">
              {((aiResults.results || []) as Record<string, unknown>[]).map((r, i) => (
                <div key={i} className="flex items-center gap-2 text-xs py-1 border-b border-gray-50">
                  <span className="text-gray-500 dark:text-gray-400 w-28 flex-shrink-0">{String(r.event_time || '').slice(0, 16)}</span>
                  <span className="font-medium w-24 flex-shrink-0">{r.user_name as string || '-'}</span>
                  <span className="text-gray-600 truncate">{r.description as string}</span>
                </div>
              ))}
            </div>
          </div>
        )}
      </div>

      <div className="flex flex-wrap gap-2 items-center">
        {CATEGORIES.map(c => (
          <button key={c.key} onClick={() => setCategory(c.key)}
            className={`px-3 py-1 rounded-full text-xs font-medium transition ${
              category === c.key ? 'ring-2 ring-blue-400 ' + c.color : c.color + ' opacity-60 hover:opacity-100'
            }`}>{c.label}</button>
        ))}
        <div className="ml-auto flex gap-2">
          <select value={severity} onChange={e => setSeverity(e.target.value)}
            className="px-2 py-1 border rounded text-xs">
            <option value="">{t('activityMonitor.allSeverities')}</option>
            <option value="info">Info</option>
            <option value="warning">Warning</option>
            <option value="critical">Critical</option>
          </select>
          <div className="relative">
            <Search size={14} className="absolute left-2 top-1.5 text-gray-500 dark:text-gray-400" />
            <input value={userSearch} onChange={e => setUserSearch(e.target.value)}
              placeholder={t('activityMonitor.searchUser')}
              className="pl-7 pr-2 py-1 border rounded text-xs w-40 focus:ring-1 ring-blue-300 outline-none" />
          </div>
        </div>
      </div>

      <div className="bg-white rounded-lg shadow overflow-hidden">
        {loading ? (
          <div className="text-center py-12 text-gray-500 dark:text-gray-400">{t('activityMonitor.loading')}</div>
        ) : (
          <div className="divide-y divide-gray-50">
            {events.map((ev, i) => {
              const Icon = CATEGORY_ICONS[ev.event_category as string] || Activity
              const sevClass = SEVERITY_COLORS[ev.severity as string] || SEVERITY_COLORS.info
              return (
                <div key={i} className={`flex items-start gap-3 px-4 py-3 hover:bg-gray-50 border-l-3 ${sevClass}`}>
                  <div className="mt-0.5">
                    <Icon size={16} className="text-gray-600 dark:text-gray-300" />
                  </div>
                  <div className="flex-1 min-w-0">
                    <div className="flex items-center gap-2">
                      <span className="text-xs font-medium text-gray-800">{ev.user_name as string || ev.user_identifier as string || 'Sistema'}</span>
                      <span className={`px-1.5 py-0.5 rounded text-[10px] font-medium ${
                        ev.event_category === 'LOGIN' ? 'bg-blue-100 text-blue-700' :
                        ev.event_category === 'DATA_CHANGE' ? 'bg-green-100 text-green-700' :
                        ev.event_category === 'DDL_CHANGE' ? 'bg-yellow-100 text-yellow-700' :
                        ev.event_category === 'SECURITY_ALERT' ? 'bg-red-100 text-red-700' :
                        'bg-gray-100 text-gray-600'
                      }`}>{ev.event_category as string}</span>
                      {ev.severity === 'critical' && (
                        <span className="px-1.5 py-0.5 rounded text-[10px] bg-red-500 text-white font-bold">{t('activityMonitor.critical')}</span>
                      )}
                    </div>
                    <p className="text-xs text-gray-600 mt-0.5 truncate">{ev.description as string}</p>
                  </div>
                  <div className="text-right flex-shrink-0">
                    <div className="text-[10px] text-gray-500 dark:text-gray-400">{String(ev.event_time || '').slice(0, 16)}</div>
                    {(ev.ip_address as string) && <div className="text-[10px] text-gray-300">{ev.ip_address as string}</div>}
                  </div>
                </div>
              )
            })}
            {events.length === 0 && (
              <div className="text-center py-8 text-gray-500 dark:text-gray-400">{t('activityMonitor.noActivity')}</div>
            )}
          </div>
        )}
      </div>
    </div>
  )
}
