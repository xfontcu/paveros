/**
 * AutomationDashboard.tsx - PaverBD
 * Motor de Automatización 5S + Reglas + Registro de Tablas
 * Rol 46: Experto en 5S y Gestión Visual
 */
import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query'
import {
  Bot, Shield, Table2, Activity, Play, Power, PowerOff,
  RefreshCw, Loader2, CheckCircle, XCircle, AlertTriangle,
  Clock, Zap, Database, BarChart3, Sparkles,
  type LucideIcon,
} from 'lucide-react'
import api from '../services/api'

/* ─── Types ─── */
interface Health5S {
  seiri_placeholders: number
  seiri_deprecated: number
  seiton_no_created_at: number
  seiton_unregistered: number
  seiso_disabled_checks: number
  seiso_disabled_fks: number
  seiketsu_active_rules: number
  seiketsu_triggers_24h: number
  shitsuke_last_audit: string
  health_score_5s: number
}

interface AutomationRule {
  rule_code: string
  rule_name: string
  domain: string
  trigger_type: string
  is_active: boolean | number
  priority: number
  cooldown_minutes: number
  action_type: string
  total_executions?: number
  last_execution?: string
  last_result?: string
}

interface RuleLogEntry {
  id: number
  rule_code: string
  rule_name: string
  triggered_at: string
  condition_result: boolean | number
  action_executed: boolean | number
  error_message: string | null
  execution_ms: number
}

interface TableEntry {
  id: number
  schema_name: string
  table_name: string
  purpose: string
  lifecycle_status: string
  has_data: boolean | number
  row_count_approx: number
  last_5s_audit: string
}

/* ─── Sub-components ─── */
function ScoreGauge({ score }: { score: number }) {
  const color = score >= 90 ? 'text-green-500' : score >= 75 ? 'text-amber-500' : 'text-red-500'
  const strokeColor = score >= 90 ? '#22c55e' : score >= 75 ? '#f59e0b' : '#ef4444'
  const circumference = 2 * Math.PI * 58
  const dashOffset = circumference * (1 - score / 100)

  return (
    <div className="relative w-40 h-40 mx-auto" data-tour="5s-gauge">
      <svg viewBox="0 0 128 128" className="w-full h-full -rotate-90">
        <circle cx="64" cy="64" r="58" stroke="#e5e7eb" strokeWidth="8" fill="none" />
        <circle
          cx="64" cy="64" r="58"
          stroke={strokeColor}
          strokeWidth="8" fill="none"
          strokeLinecap="round"
          strokeDasharray={circumference}
          strokeDashoffset={dashOffset}
          className="transition-all duration-1000 ease-out"
        />
      </svg>
      <div className="absolute inset-0 flex flex-col items-center justify-center">
        <span className={`text-3xl font-black ${color}`}>{score}</span>
        <span className="text-[10px] text-gray-500 dark:text-gray-400 font-medium">/ 100</span>
      </div>
    </div>
  )
}

function PillarCard({ label, value, icon: Icon, good }: { label: string; value: number; icon: LucideIcon; good: boolean }) {
  return (
    <div className={`flex items-center gap-3 px-4 py-3 rounded-xl border ${good ? 'bg-green-50 border-green-200' : 'bg-amber-50 border-amber-200'}`}>
      <div className={`w-9 h-9 rounded-lg flex items-center justify-center ${good ? 'bg-green-100' : 'bg-amber-100'}`}>
        <Icon size={18} className={good ? 'text-green-600' : 'text-amber-600'} />
      </div>
      <div className="flex-1 min-w-0">
        <p className="text-xs text-gray-600 dark:text-gray-300 truncate">{label}</p>
        <p className={`text-sm font-bold ${good ? 'text-green-700' : 'text-amber-700'}`}>{value}</p>
      </div>
      {good ? <CheckCircle size={16} className="text-green-400" /> : <AlertTriangle size={16} className="text-amber-400" />}
    </div>
  )
}

function StatusBadge({ active, t }: { active: boolean; t: (key: string) => string }) {
  return active ? (
    <span className="inline-flex items-center gap-1 px-2 py-0.5 text-[10px] font-semibold rounded-full bg-green-100 text-green-700">
      <Power size={10} /> {t('system.active')}
    </span>
  ) : (
    <span className="inline-flex items-center gap-1 px-2 py-0.5 text-[10px] font-semibold rounded-full bg-gray-100 text-gray-600 dark:text-gray-300">
      <PowerOff size={10} /> {t('system.inactive')}
    </span>
  )
}

function LifecycleBadge({ status }: { status: string }) {
  const colors: Record<string, string> = {
    active: 'bg-green-100 text-green-700',
    placeholder: 'bg-amber-100 text-amber-700',
    deprecated: 'bg-red-100 text-red-700',
    history: 'bg-blue-100 text-blue-700',
  }
  return (
    <span className={`px-2 py-0.5 text-[10px] font-semibold rounded-full ${colors[status] || 'bg-gray-100 text-gray-600 dark:text-gray-300'}`}>
      {status}
    </span>
  )
}

/* ─── Main Component ─── */
export default function AutomationDashboard() {
  const { t } = useTranslation()
  const [activeTab, setActiveTab] = useState<'overview' | 'rules' | 'registry' | 'log'>('overview')
  const [registryFilter, setRegistryFilter] = useState('')
  const [registryStatus, setRegistryStatus] = useState('')
  const queryClient = useQueryClient()

  // ── Queries ──
  const { data: healthData, isLoading: loadingHealth } = useQuery({
    queryKey: ['automation', '5s-health'],
    queryFn: async () => (await api.get('/automation/5s-health')).data as Health5S,
  })

  const { data: rulesData, isLoading: loadingRules } = useQuery({
    queryKey: ['automation', 'rules'],
    queryFn: async () => (await api.get('/automation/rules?active_only=false')).data,
  })

  const { data: registryData, isLoading: loadingRegistry } = useQuery({
    queryKey: ['automation', 'registry', registryStatus],
    queryFn: async () => {
      const params = new URLSearchParams({ limit: '500' })
      if (registryStatus) params.set('status', registryStatus)
      return (await api.get(`/automation/table-registry?${params}`)).data
    },
  })

  const { data: logData } = useQuery({
    queryKey: ['automation', 'log'],
    queryFn: async () => (await api.get('/automation/rule-log?limit=100')).data,
  })

  // ── Mutations ──
  const toggleRule = useMutation({
    mutationFn: (ruleId: number) => api.post(`/automation/rules/${ruleId}/toggle`),
    onSuccess: () => queryClient.invalidateQueries({ queryKey: ['automation'] }),
  })

  const runEvaluate = useMutation({
    mutationFn: () => api.post('/automation/evaluate'),
    onSuccess: () => queryClient.invalidateQueries({ queryKey: ['automation'] }),
  })

  const run5sAudit = useMutation({
    mutationFn: () => api.post('/automation/5s-audit'),
    onSuccess: () => queryClient.invalidateQueries({ queryKey: ['automation'] }),
  })

  const health = healthData || {} as Health5S
  const rules: AutomationRule[] = rulesData?.items || []
  const registry: TableEntry[] = registryData?.items || []
  const logs: RuleLogEntry[] = logData?.items || []

  const filteredRegistry = registry.filter(t =>
    !registryFilter || `${t.schema_name}.${t.table_name}`.toLowerCase().includes(registryFilter.toLowerCase())
  )

  const tabs = [
    { key: 'overview' as const, label: t('automationDashboard.visiunGeneral'), icon: Sparkles },
    { key: 'rules' as const, label: t('automationDashboard.reglas'), icon: Zap },
    { key: 'registry' as const, label: t('automationDashboard.registroTablas'), icon: Table2 },
    { key: 'log' as const, label: t('automationDashboard.logEjecuciones'), icon: Clock },
  ]

  return (
    <div className="max-w-7xl mx-auto" data-tour="automation-dashboard">
      {/* Header */}
      <div className="mb-6" data-tour="automation-header">
        <div className="flex items-center justify-between">
          <div className="flex items-center gap-3">
            <div className="w-12 h-12 bg-gradient-to-br from-[#c8a96e] to-amber-600 rounded-xl flex items-center justify-center shadow-lg">
              <Bot size={24} className="text-white" />
            </div>
            <div>
              <h1 className="text-2xl font-black text-gray-900">{t('automationDashboard.title')}</h1>
              <p className="text-sm text-gray-600 dark:text-gray-300">Rol 46 — Experto 5S y Gestión Visual</p>
            </div>
          </div>
          <div className="flex gap-2" data-tour="automation-actions">
            <button
              onClick={() => run5sAudit.mutate()}
              disabled={run5sAudit.isPending}
              className="flex items-center gap-1.5 px-3 py-2 text-xs font-medium bg-white border border-gray-200 text-gray-700 rounded-lg hover:bg-gray-50 transition-colors disabled:opacity-50"
            >
              {run5sAudit.isPending ? <Loader2 size={14} className="animate-spin" /> : <RefreshCw size={14} />}
              {t('automationDashboard.audit5s')}
            </button>
            <button
              onClick={() => runEvaluate.mutate()}
              disabled={runEvaluate.isPending}
              className="flex items-center gap-1.5 px-3 py-2 text-xs font-medium bg-[#c8a96e] text-white rounded-lg hover:bg-[#b89a5e] transition-colors disabled:opacity-50"
            >
              {runEvaluate.isPending ? <Loader2 size={14} className="animate-spin" /> : <Play size={14} />}
              {t('automationDashboard.evaluarReglas')}
            </button>
          </div>
        </div>
      </div>

      {/* Tabs */}
      <div className="flex gap-1 mb-6 bg-gray-100 p-1 rounded-xl" data-tour="automation-tabs">
        {tabs.map(tab => (
          <button
            key={tab.key}
            onClick={() => setActiveTab(tab.key)}
            className={`flex-1 flex items-center justify-center gap-2 px-4 py-2.5 text-sm font-medium rounded-lg transition-all ${
              activeTab === tab.key
                ? 'bg-white text-gray-900 shadow-sm'
                : 'text-gray-600 dark:text-gray-300 hover:text-gray-700'
            }`}
          >
            <tab.icon size={16} />
            {tab.label}
          </button>
        ))}
      </div>

      {/* Tab Content */}
      {activeTab === 'overview' && (
        <div className="space-y-6" data-tour="automation-overview">
          {/* 5S Health Score */}
          <div className="bg-white rounded-2xl border border-gray-100 shadow-sm p-6" data-tour="5s-health-card">
            <div className="flex items-center gap-2 mb-4">
              <Shield size={18} className="text-[#c8a96e]" />
              <h2 className="text-lg font-bold text-gray-900">{t('automationDashboard.health5s')}</h2>
            </div>

            {loadingHealth ? (
              <div className="flex justify-center py-10">
                <Loader2 className="w-8 h-8 text-[#c8a96e] animate-spin" />
              </div>
            ) : (
              <div className="grid grid-cols-1 lg:grid-cols-3 gap-6">
                <div className="flex flex-col items-center justify-center">
                  <ScoreGauge score={health.health_score_5s || 0} />
                  <p className="text-sm font-semibold text-gray-700 mt-2">{t('automationDashboard.healthScore5s')}</p>
                  {health.shitsuke_last_audit && (
                    <p className="text-[10px] text-gray-500 dark:text-gray-400 mt-1">
                      {t('automationDashboard.lastAudit')}: {new Date(health.shitsuke_last_audit).toLocaleString('es-ES')}
                    </p>
                  )}
                </div>

                <div className="lg:col-span-2 grid grid-cols-2 gap-3" data-tour="5s-pillars">
                  <PillarCard label={t('automationDashboard.seiriPlaceholders')} value={health.seiri_placeholders || 0} icon={Table2} good={(health.seiri_placeholders || 0) < 50} />
                  <PillarCard label={t('automationDashboard.seiriDeprecated')} value={health.seiri_deprecated || 0} icon={XCircle} good={(health.seiri_deprecated || 0) === 0} />
                  <PillarCard label={t('automationDashboard.seitonSinCreatedat')} value={health.seiton_no_created_at || 0} icon={Clock} good={(health.seiton_no_created_at || 0) < 15} />
                  <PillarCard label={t('automationDashboard.seitonSinRegistrar')} value={health.seiton_unregistered || 0} icon={Database} good={(health.seiton_unregistered || 0) === 0} />
                  <PillarCard label={t('automationDashboard.seisoChecksDeshabilitados')} value={health.seiso_disabled_checks || 0} icon={Shield} good={(health.seiso_disabled_checks || 0) === 0} />
                  <PillarCard label={t('automationDashboard.seisoFksDeshabilitadas')} value={health.seiso_disabled_fks || 0} icon={Activity} good={(health.seiso_disabled_fks || 0) === 0} />
                  <PillarCard label={t('automationDashboard.seiketsuReglasActivas')} value={health.seiketsu_active_rules || 0} icon={Zap} good={(health.seiketsu_active_rules || 0) >= 4} />
                  <PillarCard label={t('automationDashboard.seiketsuTriggers24h')} value={health.seiketsu_triggers_24h || 0} icon={BarChart3} good={true} />
                </div>
              </div>
            )}
          </div>

          {/* Quick Stats */}
          <div className="grid grid-cols-2 lg:grid-cols-4 gap-4" data-tour="automation-stats">
            <div className="bg-white rounded-xl border p-4 text-center">
              <p className="text-2xl font-black text-gray-900">{rules.length}</p>
              <p className="text-xs text-gray-600 dark:text-gray-300">{t('automationDashboard.reglasTotal')}</p>
            </div>
            <div className="bg-white rounded-xl border p-4 text-center">
              <p className="text-2xl font-black text-green-600">{rules.filter(r => r.is_active).length}</p>
              <p className="text-xs text-gray-600 dark:text-gray-300">{t('automationDashboard.reglasActivas')}</p>
            </div>
            <div className="bg-white rounded-xl border p-4 text-center">
              <p className="text-2xl font-black text-gray-900">{registryData?.total || 0}</p>
              <p className="text-xs text-gray-600 dark:text-gray-300">{t('automationDashboard.tablasRegistradas')}</p>
            </div>
            <div className="bg-white rounded-xl border p-4 text-center">
              <p className="text-2xl font-black text-blue-600">{logs.length}</p>
              <p className="text-xs text-gray-600 dark:text-gray-300">{t('automationDashboard.ejecucionesLog')}</p>
            </div>
          </div>
        </div>
      )}

      {activeTab === 'rules' && (
        <div className="space-y-3" data-tour="automation-rules-tab">
          {loadingRules ? (
            <div className="flex justify-center py-10"><Loader2 className="w-8 h-8 text-[#c8a96e] animate-spin" /></div>
          ) : rules.length === 0 ? (
            <p className="text-center py-10 text-gray-500 dark:text-gray-400">{t('automationDashboard.sinReglas')}</p>
          ) : (
            rules.map((rule, idx) => (
              <div key={idx} className="bg-white rounded-xl border border-gray-100 overflow-hidden" data-tour={idx === 0 ? 'automation-rule-first' : undefined}>
                <div className="flex items-center gap-4 px-5 py-4">
                  <div className={`w-10 h-10 rounded-lg flex items-center justify-center ${
                    rule.is_active ? 'bg-green-100' : 'bg-gray-100'
                  }`}>
                    <Zap size={18} className={rule.is_active ? 'text-green-600' : 'text-gray-500 dark:text-gray-400'} />
                  </div>
                  <div className="flex-1 min-w-0">
                    <div className="flex items-center gap-2 mb-0.5">
                      <h3 className="font-bold text-sm text-gray-900">{rule.rule_name || rule.rule_code}</h3>
                      <StatusBadge active={!!rule.is_active} t={t} />
                    </div>
                    <p className="text-[11px] text-gray-500 dark:text-gray-400">
                      <span className="px-1.5 py-0.5 bg-gray-100 rounded text-gray-600 dark:text-gray-300 font-mono">{rule.rule_code}</span>
                      {' · '}{t('automationDashboard.dominio')}: <span className="font-medium">{rule.domain}</span>
                      {' · '}{t('automationDashboard.tipo')}: {rule.trigger_type}
                      {' · '}{t('automationDashboard.accion')}: <span className="font-medium text-[#c8a96e]">{rule.action_type}</span>
                      {' · '}{t('automationDashboard.cooldown')}: {rule.cooldown_minutes}min
                    </p>
                    {rule.total_executions != null && (
                      <p className="text-[10px] text-gray-500 dark:text-gray-400 mt-1">
                        {rule.total_executions} {t('automationDashboard.ejecuciones')}
                        {rule.last_execution && ` · ${t('automationDashboard.ultima')}: ${new Date(rule.last_execution).toLocaleString('es-ES')}`}
                      </p>
                    )}
                  </div>
                  <button
                    onClick={() => toggleRule.mutate(idx + 1)} // rule IDs start at 1
                    disabled={toggleRule.isPending}
                    className={`px-3 py-1.5 text-xs font-medium rounded-lg transition-colors ${
                      rule.is_active
                        ? 'bg-red-50 text-red-600 hover:bg-red-100'
                        : 'bg-green-50 text-green-600 hover:bg-green-100'
                    }`}
                    data-tour={idx === 0 ? 'automation-toggle-btn' : undefined}
                  >
                    {rule.is_active ? t('system.deactivate') : t('system.activate')}
                  </button>
                </div>
              </div>
            ))
          )}
        </div>
      )}

      {activeTab === 'registry' && (
        <div data-tour="automation-registry-tab">
          <div className="flex gap-3 mb-4" data-tour="registry-filters">
            <input
              type="text"
              placeholder={t('automationDashboard.buscarTabla')}
              value={registryFilter}
              onChange={e => setRegistryFilter(e.target.value)}
              className="flex-1 px-4 py-2 text-sm border border-gray-200 rounded-lg focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e] outline-none"
            />
            <select
              value={registryStatus}
              onChange={e => setRegistryStatus(e.target.value)}
              className="px-3 py-2 text-sm border border-gray-200 rounded-lg bg-white"
            >
              <option value="">{t('automationDashboard.todosLosEstados')}</option>
              <option value="active">{t('system.active')}</option>
              <option value="placeholder">{t('automationDashboard.placeholder')}</option>
              <option value="deprecated">{t('automationDashboard.deprecated')}</option>
              <option value="history">{t('automationDashboard.history')}</option>
            </select>
          </div>

          {loadingRegistry ? (
            <div className="flex justify-center py-10"><Loader2 className="w-8 h-8 text-[#c8a96e] animate-spin" /></div>
          ) : (
            <div className="bg-white rounded-xl border overflow-hidden">
              <div className="overflow-x-auto max-h-[60vh] overflow-y-auto">
                <table className="w-full text-sm">
                  <thead className="bg-gray-50 text-gray-600 dark:text-gray-300 text-[11px] uppercase tracking-wider sticky top-0">
                    <tr>
                      <th className="text-left px-4 py-3">{t('automationDashboard.schemaTabla')}</th>
                      <th className="text-left px-3 py-3">{t('automationDashboard.estado')}</th>
                      <th className="text-right px-3 py-3">{t('automationDashboard.filas')}</th>
                      <th className="text-center px-3 py-3">{t('automationDashboard.datos')}</th>
                      <th className="text-left px-3 py-3">{t('automationDashboard.proposito')}</th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-gray-50">
                    {filteredRegistry.map(t => (
                      <tr key={t.id} className="hover:bg-gray-50/50" data-tour={t.id === (filteredRegistry[0]?.id) ? 'registry-row-first' : undefined}>
                        <td className="px-4 py-2.5 font-mono text-xs">
                          <span className="text-[#c8a96e]">{t.schema_name}</span>
                          <span className="text-gray-500 dark:text-gray-400">.</span>
                          <span className="text-gray-700">{t.table_name}</span>
                        </td>
                        <td className="px-3 py-2.5"><LifecycleBadge status={t.lifecycle_status} /></td>
                        <td className="px-3 py-2.5 text-right font-mono text-xs text-gray-600">
                          {(t.row_count_approx || 0).toLocaleString()}
                        </td>
                        <td className="px-3 py-2.5 text-center">
                          {t.has_data ? (
                            <CheckCircle size={14} className="text-green-400 mx-auto" />
                          ) : (
                            <XCircle size={14} className="text-gray-300 mx-auto" />
                          )}
                        </td>
                        <td className="px-3 py-2.5 text-xs text-gray-600 dark:text-gray-300 max-w-[200px] truncate">{t.purpose}</td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
              <div className="px-4 py-2 bg-gray-50 border-t text-[10px] text-gray-500 dark:text-gray-400">
                {filteredRegistry.length} {t('automationDashboard.tablasMostradas')} {registryData?.total || 0} {t('automationDashboard.tablasRegistradas')}
              </div>
            </div>
          )}
        </div>
      )}

      {activeTab === 'log' && (
        <div data-tour="automation-log-tab">
          {logs.length === 0 ? (
            <p className="text-center py-10 text-gray-500 dark:text-gray-400">{t('automationDashboard.sinEjecuciones')}</p>
          ) : (
            <div className="bg-white rounded-xl border overflow-hidden">
              <div className="overflow-x-auto max-h-[60vh] overflow-y-auto">
                <table className="w-full text-sm">
                  <thead className="bg-gray-50 text-gray-600 dark:text-gray-300 text-[11px] uppercase tracking-wider sticky top-0">
                    <tr>
                      <th className="text-left px-4 py-3">{t('automationDashboard.regla')}</th>
                      <th className="text-left px-3 py-3">{t('automationDashboard.fecha')}</th>
                      <th className="text-center px-3 py-3">{t('automationDashboard.condicion')}</th>
                      <th className="text-center px-3 py-3">{t('automationDashboard.ejecutada')}</th>
                      <th className="text-right px-3 py-3">ms</th>
                      <th className="text-left px-3 py-3">{t('system.error')}</th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-gray-50">
                    {logs.map(l => (
                      <tr key={l.id} className="hover:bg-gray-50/50">
                        <td className="px-4 py-2.5 font-mono text-xs font-medium">{l.rule_code}</td>
                        <td className="px-3 py-2.5 text-xs text-gray-600 dark:text-gray-300">
                          {new Date(l.triggered_at).toLocaleString('es-ES')}
                        </td>
                        <td className="px-3 py-2.5 text-center">
                          {l.condition_result ? (
                            <CheckCircle size={14} className="text-green-500 mx-auto" />
                          ) : (
                            <XCircle size={14} className="text-gray-300 mx-auto" />
                          )}
                        </td>
                        <td className="px-3 py-2.5 text-center">
                          {l.action_executed ? (
                            <CheckCircle size={14} className="text-blue-500 mx-auto" />
                          ) : (
                            <span className="text-[10px] text-gray-500 dark:text-gray-400">—</span>
                          )}
                        </td>
                        <td className="px-3 py-2.5 text-right font-mono text-xs text-gray-600 dark:text-gray-300">{l.execution_ms}</td>
                        <td className="px-3 py-2.5 text-xs text-red-500 max-w-[150px] truncate">{l.error_message || '—'}</td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            </div>
          )}
        </div>
      )}
    </div>
  )
}
