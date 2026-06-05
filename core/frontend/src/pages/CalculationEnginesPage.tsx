/**
 * CalculationEnginesPage.tsx - PaverBD
 * Dashboard de los 10 Motores de Cálculo (Migración 152)
 * Registry DAG, ejecución, métricas, pipelines, desgaste Weibull.
 */
import { useState } from 'react'
import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query'
import {
  Cpu, Play, GitBranch, AlertTriangle,
  CheckCircle, XCircle, Clock, Zap, BarChart3, Shield,
  Minus, Loader2, ChevronRight,
  Gauge, Wrench, DollarSign, Package, Factory, Layers,
} from 'lucide-react'
import api from '../services/api'
import { useTranslation } from 'react-i18next'

/* ---------- types ---------- */
interface Engine {
  id: number
  engine_code: string
  engine_name: string
  description: string
  domain: string
  engine_type: string
  primary_object: string
  refresh_mode: string
  is_active: boolean
  version: string
  iatf_clause: string | null
  execution_count: number
  last_execution: string | null
  avg_exec_ms: number | null
  last_error: string | null
  upstream_count: number
  downstream_count: number
  last_exec_ms: number | null
  last_output: string | null
  error_count: number
  health_status: string
}

interface Pipeline {
  id: number
  pipeline_code: string
  pipeline_name: string
  description: string
  engine_chain: string
  trigger_event: string | null
  execution_count: number
  last_execution: string | null
  is_active: boolean
}

interface DagEdge {
  upstream_code: string
  downstream_code: string
  dependency_type: string
  is_critical: boolean
}

/* ---------- constants ---------- */
const DOMAIN_COLORS: Record<string, string> = {
  costing: 'bg-emerald-100 text-emerald-700',
  quality: 'bg-blue-100 text-blue-700',
  telemetry: 'bg-violet-100 text-violet-700',
  maintenance: 'bg-orange-100 text-orange-700',
  engineering: 'bg-indigo-100 text-indigo-700',
  governance: 'bg-gray-100 text-gray-700',
  production: 'bg-amber-100 text-amber-700',
  financial: 'bg-rose-100 text-rose-700',
}

const DOMAIN_ICONS: Record<string, typeof Cpu> = {
  costing: DollarSign,
  quality: Shield,
  telemetry: Gauge,
  maintenance: Wrench,
  engineering: Factory,
  governance: Layers,
  production: Package,
  financial: BarChart3,
}

const HEALTH_BADGES: Record<string, { color: string; icon: typeof CheckCircle }> = {
  healthy: { color: 'text-green-600', icon: CheckCircle },
  never_run: { color: 'text-gray-400', icon: Clock },
  stale: { color: 'text-yellow-600', icon: AlertTriangle },
  error: { color: 'text-red-600', icon: XCircle },
  disabled: { color: 'text-gray-300', icon: Minus },
}

type Tab = 'engines' | 'pipelines' | 'dag'

export default function CalculationEnginesPage() {
  const { t } = useTranslation()
  const qc = useQueryClient()
  const [tab, setTab] = useState<Tab>('engines')
  const [selectedEngine, setSelectedEngine] = useState<string | null>(null)

  /* -- queries -- */
  const { data: engData, isLoading: engLoading } = useQuery({
    queryKey: ['calc-engines'],
    queryFn: () => api.get('/engines').then(r => r.data),
  })

  const { data: pipeData } = useQuery({
    queryKey: ['calc-pipelines'],
    queryFn: () => api.get('/engines/pipelines?active_only=false').then(r => r.data),
    enabled: tab === 'pipelines',
  })

  const { data: dagData } = useQuery({
    queryKey: ['calc-dag'],
    queryFn: () => api.get('/engines/dependencies/dag').then(r => r.data),
    enabled: tab === 'dag',
  })

  /* -- mutations -- */
  const execEngine = useMutation({
    mutationFn: (code: string) => api.post(`/engines/${code}/execute`),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['calc-engines'] }),
  })

  const execPipeline = useMutation({
    mutationFn: (code: string) => api.post(`/engines/pipelines/${code}/execute`),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['calc-pipelines'] }),
  })

  const engines: Engine[] = engData?.items || []
  const pipelines: Pipeline[] = pipeData?.items || []
  const dagEdges: DagEdge[] = dagData?.edges || []

  /* -- stats -- */
  const totalExecs = engines.reduce((s, e) => s + (e.execution_count || 0), 0)
  const healthyCount = engines.filter(e => e.health_status === 'healthy').length
  const errorCount = engines.filter(e => e.health_status === 'error').length

  if (engLoading) {
    return (
      <div className="flex items-center justify-center h-[50vh]">
        <Loader2 className="w-8 h-8 text-[#c8a96e] animate-spin" />
      </div>
    )
  }

  return (
    <div className="max-w-7xl mx-auto" data-tour="engines-dashboard">
      {/* Header */}
      <div className="mb-6" data-tour="engines-header">
        <div className="flex items-center gap-3 mb-2">
          <div className="w-12 h-12 bg-[#c8a96e]/10 rounded-xl flex items-center justify-center">
            <Cpu size={24} className="text-[#c8a96e]" />
          </div>
          <div>
            <h1 className="text-2xl font-bold text-gray-900">{t('calculationEngines.title')}</h1>
            <p className="text-sm text-gray-600 dark:text-gray-300">{t('calculationEngines.subtitle')}</p>
          </div>
        </div>

        {/* KPI cards */}
        <div className="grid grid-cols-4 gap-3 mt-4">
          <div className="bg-white rounded-xl border border-gray-100 p-3">
            <div className="text-[10px] text-gray-500 dark:text-gray-400 uppercase tracking-wider">{t('calculationEngines.engines')}</div>
            <div className="text-2xl font-bold text-gray-900">{engines.length}</div>
            <div className="text-xs text-green-600">{healthyCount} {t('calculationEngines.healthy')}</div>
          </div>
          <div className="bg-white rounded-xl border border-gray-100 p-3">
            <div className="text-[10px] text-gray-500 dark:text-gray-400 uppercase tracking-wider">{t('calculationEngines.executions')}</div>
            <div className="text-2xl font-bold text-gray-900">{totalExecs.toLocaleString()}</div>
            <div className="text-xs text-gray-500 dark:text-gray-400">{t('calculationEngines.totalAccumulated')}</div>
          </div>
          <div className="bg-white rounded-xl border border-gray-100 p-3">
            <div className="text-[10px] text-gray-500 dark:text-gray-400 uppercase tracking-wider">{t('calculationEngines.pipelines')}</div>
            <div className="text-2xl font-bold text-gray-900">{pipelines.length || '4'}</div>
            <div className="text-xs text-indigo-600">{t('calculationEngines.decisionChains')}</div>
          </div>
          <div className="bg-white rounded-xl border border-gray-100 p-3">
            <div className="text-[10px] text-gray-500 dark:text-gray-400 uppercase tracking-wider">{t('system.errors')}</div>
            <div className={`text-2xl font-bold ${errorCount > 0 ? 'text-red-600' : 'text-green-600'}`}>
              {errorCount}
            </div>
            <div className="text-xs text-gray-500 dark:text-gray-400">{t('calculationEngines.enginesWithError')}</div>
          </div>
        </div>
      </div>

      {/* Tabs */}
      <div className="flex gap-1 mb-4 bg-gray-100 rounded-lg p-1" data-tour="engines-tabs">
        {(['engines', 'pipelines', 'dag'] as Tab[]).map(tabKey => (
          <button
            key={tabKey}
            onClick={() => setTab(tabKey)}
            className={`flex-1 px-3 py-1.5 text-sm font-medium rounded-md transition-colors ${
              tab === tabKey ? 'bg-white text-gray-900 shadow-sm' : 'text-gray-600 dark:text-gray-300 hover:text-gray-700'
            }`}
          >
            {tabKey === 'engines' ? t('calculationEngines.engines') : tabKey === 'pipelines' ? t('calculationEngines.pipelines') : 'DAG'}
          </button>
        ))}
      </div>

      {/* Tab content */}
      {tab === 'engines' && (
        <div className="space-y-2">
          {engines.map(eng => {
            const DomainIcon = DOMAIN_ICONS[eng.domain] || Cpu
            const health = HEALTH_BADGES[eng.health_status] || HEALTH_BADGES.disabled
            const HealthIcon = health.icon
            const isSelected = selectedEngine === eng.engine_code

            return (
              <div key={eng.id} className="bg-white rounded-xl border border-gray-100 overflow-hidden">
                {/* Row header */}
                <button
                  onClick={() => setSelectedEngine(isSelected ? null : eng.engine_code)}
                  className="w-full px-4 py-3 flex items-center gap-3 text-left hover:bg-gray-50 transition-colors"
                >
                  <DomainIcon size={18} className="text-gray-500 dark:text-gray-400 flex-shrink-0" />
                  <div className="flex-1 min-w-0">
                    <div className="flex items-center gap-2">
                      <span className="font-semibold text-sm text-gray-900 truncate">{eng.engine_name}</span>
                      <span className={`text-[10px] px-1.5 py-0.5 rounded-full ${DOMAIN_COLORS[eng.domain] || 'bg-gray-100 text-gray-600 dark:text-gray-300'}`}>
                        {eng.domain}
                      </span>
                      {eng.iatf_clause && (
                        <span className="text-[10px] text-gray-500 dark:text-gray-400">IATF {eng.iatf_clause}</span>
                      )}
                    </div>
                    <p className="text-xs text-gray-500 dark:text-gray-400 truncate">{eng.description}</p>
                  </div>
                  <div className="flex items-center gap-3 flex-shrink-0">
                    <HealthIcon size={14} className={health.color} />
                    <span className="text-xs text-gray-500 dark:text-gray-400 w-12 text-right">{eng.execution_count}x</span>
                    {eng.avg_exec_ms != null && (
                      <span className="text-[10px] text-gray-300">{eng.avg_exec_ms}ms</span>
                    )}
                    <ChevronRight size={14} className={`text-gray-300 transition-transform ${isSelected ? 'rotate-90' : ''}`} />
                  </div>
                </button>

                {/* Expanded detail */}
                {isSelected && (
                  <div className="px-4 pb-4 border-t border-gray-50 pt-3">
                    <div className="grid grid-cols-3 gap-4 mb-3">
                      <div>
                        <div className="text-[10px] text-gray-500 dark:text-gray-400 mb-1">{t('calculationEngines.type')}</div>
                        <div className="text-xs font-medium">{eng.engine_type}</div>
                      </div>
                      <div>
                        <div className="text-[10px] text-gray-500 dark:text-gray-400 mb-1">{t('calculationEngines.sqlObject')}</div>
                        <div className="text-xs font-mono text-indigo-600">{eng.primary_object}</div>
                      </div>
                      <div>
                        <div className="text-[10px] text-gray-500 dark:text-gray-400 mb-1">{t('calculationEngines.refresh')}</div>
                        <div className="text-xs font-medium">{eng.refresh_mode}</div>
                      </div>
                    </div>
                    <div className="grid grid-cols-3 gap-4 mb-3">
                      <div>
                        <div className="text-[10px] text-gray-500 dark:text-gray-400 mb-1">{t('calculationEngines.dependencies')}</div>
                        <div className="text-xs">
                          <span className="text-orange-600">{eng.upstream_count} {t('calculationEngines.upstream')}</span>
                          {' / '}
                          <span className="text-blue-600">{eng.downstream_count} {t('calculationEngines.downstream')}</span>
                        </div>
                      </div>
                      <div>
                        <div className="text-[10px] text-gray-500 dark:text-gray-400 mb-1">{t('calculationEngines.lastExecution')}</div>
                        <div className="text-xs">{eng.last_execution ? new Date(eng.last_execution).toLocaleString() : t('calculationEngines.never')}</div>
                      </div>
                      <div>
                        <div className="text-[10px] text-gray-500 dark:text-gray-400 mb-1">{t('system.errors')}</div>
                        <div className={`text-xs font-medium ${eng.error_count > 0 ? 'text-red-600' : 'text-green-600'}`}>
                          {eng.error_count}
                        </div>
                      </div>
                    </div>
                    {eng.last_output && (
                      <div className="mb-3">
                        <div className="text-[10px] text-gray-500 dark:text-gray-400 mb-1">{t('calculationEngines.lastResult')}</div>
                        <div className="text-xs text-gray-600 bg-gray-50 rounded p-2 font-mono">{eng.last_output}</div>
                      </div>
                    )}
                    {eng.last_error && (
                      <div className="mb-3">
                        <div className="text-[10px] text-red-400 mb-1">{t('system.error')}</div>
                        <div className="text-xs text-red-600 bg-red-50 rounded p-2">{eng.last_error}</div>
                      </div>
                    )}
                    <button
                      onClick={(e) => { e.stopPropagation(); execEngine.mutate(eng.engine_code); }}
                      disabled={!eng.is_active || execEngine.isPending}
                      className="flex items-center gap-1.5 px-3 py-1.5 text-xs font-medium bg-[#c8a96e] text-white rounded-lg hover:bg-[#b89a5e] disabled:opacity-50 transition-colors"
                    >
                      {execEngine.isPending ? <Loader2 size={12} className="animate-spin" /> : <Play size={12} />}
                      {t('system.execute')}
                    </button>
                  </div>
                )}
              </div>
            )
          })}
        </div>
      )}

      {tab === 'pipelines' && (
        <div className="space-y-3">
          {pipelines.map(pipe => {
            let chain: string[] = []
            try { chain = JSON.parse(pipe.engine_chain) } catch { /* ignore */ }

            return (
              <div key={pipe.id} className="bg-white rounded-xl border border-gray-100 p-4">
                <div className="flex items-center justify-between mb-2">
                  <div className="flex items-center gap-2">
                    <GitBranch size={16} className="text-indigo-500" />
                    <h3 className="font-semibold text-sm text-gray-900">{pipe.pipeline_name}</h3>
                    {!pipe.is_active && (
                      <span className="text-[10px] bg-gray-100 text-gray-500 dark:text-gray-400 px-1.5 py-0.5 rounded-full">{t('system.inactive')}</span>
                    )}
                  </div>
                  <div className="flex items-center gap-3">
                    <span className="text-xs text-gray-500 dark:text-gray-400">{pipe.execution_count}x</span>
                    <button
                      onClick={() => execPipeline.mutate(pipe.pipeline_code)}
                      disabled={!pipe.is_active || execPipeline.isPending}
                      className="flex items-center gap-1 px-2 py-1 text-xs font-medium bg-indigo-500 text-white rounded-lg hover:bg-indigo-600 disabled:opacity-50"
                    >
                      {execPipeline.isPending ? <Loader2 size={11} className="animate-spin" /> : <Zap size={11} />}
                      {t('system.execute')}
                    </button>
                  </div>
                </div>
                <p className="text-xs text-gray-500 dark:text-gray-400 mb-3">{pipe.description}</p>

                {/* Chain visualization */}
                <div className="flex items-center gap-1 flex-wrap">
                  {chain.map((code, i) => (
                    <div key={code} className="flex items-center gap-1">
                      <span className="text-[10px] font-mono bg-gray-100 text-gray-700 px-2 py-0.5 rounded">
                        {code}
                      </span>
                      {i < chain.length - 1 && <ChevronRight size={10} className="text-gray-300" />}
                    </div>
                  ))}
                </div>

                {pipe.trigger_event && (
                  <div className="mt-2 text-[10px] text-gray-500 dark:text-gray-400">
                    {t('calculationEngines.trigger')}: <span className="text-indigo-500 font-mono">{pipe.trigger_event}</span>
                  </div>
                )}
              </div>
            )
          })}
        </div>
      )}

      {tab === 'dag' && (
        <div className="bg-white rounded-xl border border-gray-100 p-6">
          <h3 className="font-semibold text-sm text-gray-900 mb-4 flex items-center gap-2">
            <GitBranch size={16} className="text-[#c8a96e]" />
            {t('calculationEngines.dependencyGraph')}
          </h3>
          {dagEdges.length === 0 ? (
            <p className="text-sm text-gray-500 dark:text-gray-400">{t('calculationEngines.loadingDependencies')}</p>
          ) : (
            <div className="space-y-1.5">
              {dagEdges.map((edge, i) => (
                <div key={i} className="flex items-center gap-2 text-xs">
                  <span className="font-mono bg-emerald-50 text-emerald-700 px-2 py-0.5 rounded min-w-[140px] text-center">
                    {edge.upstream_code}
                  </span>
                  <div className="flex items-center gap-0.5">
                    <div className={`h-px w-8 ${edge.is_critical ? 'bg-red-400' : 'bg-gray-300'}`} />
                    <ChevronRight size={10} className={edge.is_critical ? 'text-red-400' : 'text-gray-300'} />
                  </div>
                  <span className="font-mono bg-blue-50 text-blue-700 px-2 py-0.5 rounded min-w-[140px] text-center">
                    {edge.downstream_code}
                  </span>
                  <span className={`text-[10px] px-1.5 py-0.5 rounded-full ${
                    edge.dependency_type === 'data' ? 'bg-gray-100 text-gray-600 dark:text-gray-300' :
                    edge.dependency_type === 'trigger' ? 'bg-amber-100 text-amber-600' :
                    edge.dependency_type === 'enrichment' ? 'bg-purple-100 text-purple-600' :
                    'bg-gray-100 text-gray-600 dark:text-gray-300'
                  }`}>
                    {edge.dependency_type}
                  </span>
                  {edge.is_critical && (
                    <span className="text-[10px] text-red-500 font-medium">{t('calculationEngines.critical')}</span>
                  )}
                </div>
              ))}
            </div>
          )}
          <div className="mt-4 text-[10px] text-gray-500 dark:text-gray-400">
            {dagEdges.length} {t('calculationEngines.dependencies')} | {t('calculationEngines.redCritical')}, {t('calculationEngines.grayEnrichment')}
          </div>
        </div>
      )}
    </div>
  )
}
