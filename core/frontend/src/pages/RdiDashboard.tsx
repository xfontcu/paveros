/**
 * RdiDashboard.tsx - Dashboard I+D+i
 * Migración 054 — Investigación, Desarrollo e Innovación
 *
 * Tabs: Pipeline TRL | Proyectos | Innovación | Vigilancia Tecnológica | IP | KPIs
 */
import { useState, useEffect, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import { useNavigate } from 'react-router-dom'
import { rdiApi } from '../services/api'
import type {
  ResearchProject, InnovationInitiative, IntellectualProperty,
  TechnologyWatchItem, RdiPipeline, RdiKpis
} from '../services/types'

const TRL_COLORS: Record<number, string> = {
  1: 'bg-gray-200', 2: 'bg-gray-300', 3: 'bg-blue-200',
  4: 'bg-blue-300', 5: 'bg-yellow-200', 6: 'bg-yellow-300',
  7: 'bg-orange-200', 8: 'bg-green-200', 9: 'bg-green-400',
}

const STATUS_BADGE: Record<string, string> = {
  proposed: 'bg-gray-100 text-gray-700',
  approved: 'bg-blue-100 text-blue-700',
  active: 'bg-green-100 text-green-700',
  on_hold: 'bg-yellow-100 text-yellow-700',
  completed_success: 'bg-emerald-100 text-emerald-700',
  completed_partial: 'bg-amber-100 text-amber-700',
  cancelled: 'bg-red-100 text-red-700',
  idea: 'bg-purple-100 text-purple-700',
  evaluation: 'bg-blue-100 text-blue-700',
  pilot: 'bg-yellow-100 text-yellow-700',
  implementation: 'bg-orange-100 text-orange-700',
  deployed: 'bg-green-100 text-green-700',
}

const RDI_TYPE_LABEL: Record<string, { label: string; color: string; deduction: string }> = {
  research: { label: 'Investigación', color: 'bg-purple-100 text-purple-800', deduction: '25%' },
  development: { label: 'Desarrollo', color: 'bg-blue-100 text-blue-800', deduction: '12%' },
  innovation: { label: 'Innovación', color: 'bg-cyan-100 text-cyan-800', deduction: '12%' },
}

type TabKey = 'pipeline' | 'projects' | 'innovation' | 'techwatch' | 'ip' | 'kpis'

export default function RdiDashboard() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const [tab, setTab] = useState<TabKey>('pipeline')
  const [projects, setProjects] = useState<ResearchProject[]>([])
  const [pipeline, setPipeline] = useState<RdiPipeline[]>([])
  const [kpis, setKpis] = useState<RdiKpis | null>(null)
  const [innovations, setInnovations] = useState<InnovationInitiative[]>([])
  const [ipAssets, setIpAssets] = useState<IntellectualProperty[]>([])
  const [techWatch, setTechWatch] = useState<TechnologyWatchItem[]>([])
  const [loading, setLoading] = useState(true)

  const loadData = useCallback(async () => {
    setLoading(true)
    try {
      if (tab === 'pipeline') {
        const [p, k] = await Promise.all([rdiApi.pipeline(), rdiApi.kpis()])
        setPipeline(p.pipeline || [])
        setKpis(k.kpis || null)
      } else if (tab === 'projects') {
        const r = await rdiApi.projects()
        setProjects(r.projects || [])
      } else if (tab === 'innovation') {
        const r = await rdiApi.innovations()
        setInnovations(r.initiatives || [])
      } else if (tab === 'techwatch') {
        const r = await rdiApi.techWatch()
        setTechWatch(r.watch_items || [])
      } else if (tab === 'ip') {
        const r = await rdiApi.ipAssets()
        setIpAssets(r.ip_assets || [])
      } else if (tab === 'kpis') {
        const k = await rdiApi.kpis()
        setKpis(k.kpis || null)
      }
    } catch { /* handled by empty state */ }
    setLoading(false)
  }, [tab])

  useEffect(() => { loadData() }, [loadData])

  const tabs: { key: TabKey; label: string }[] = [
    { key: 'pipeline', label: t('rdiDashboard.pipelineTrl') },
    { key: 'projects', label: t('rdiDashboard.projectsRdi') },
    { key: 'innovation', label: t('rdiDashboard.innovacion') },
    { key: 'techwatch', label: t('rdiDashboard.techWatchLabel') },
    { key: 'ip', label: t('rdiDashboard.intellectualPropertyLabel') },
    { key: 'kpis', label: t('rdiDashboard.kpisLabel') },
  ]

  return (
    <div className="p-6 space-y-6">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-2xl font-bold text-gray-800">{t('rdiDashboard.title')}</h1>
          <p className="text-sm text-gray-600 dark:text-gray-300">{t('rdiDashboard.subtitle')}</p>
        </div>
        <div className="flex gap-2">
          <span className="px-3 py-1 text-xs bg-purple-100 text-purple-700 rounded-full font-medium">
            Art. 35 LIS
          </span>
          <span className="px-3 py-1 text-xs bg-blue-100 text-blue-700 rounded-full font-medium">
            ISO 30401
          </span>
          <span className="px-3 py-1 text-xs bg-green-100 text-green-700 rounded-full font-medium">
            Nexus: Ingeniería
          </span>
        </div>
      </div>

      {/* Tabs */}
      <div className="border-b border-gray-200">
        <nav className="flex gap-4">
          {tabs.map(tb => (
            <button
              key={tb.key}
              onClick={() => setTab(tb.key)}
              className={`pb-2 px-1 text-sm font-medium border-b-2 transition ${
                tab === tb.key
                  ? 'border-blue-600 text-blue-600'
                  : 'border-transparent text-gray-600 dark:text-gray-300 hover:text-gray-700'
              }`}
            >
              {tb.label}
            </button>
          ))}
        </nav>
      </div>

      {loading ? (
        <div className="text-center py-12 text-gray-500 dark:text-gray-400">{t('rdiDashboard.loading')}</div>
      ) : (
        <>
          {/* PIPELINE TRL */}
          {tab === 'pipeline' && (
            <div className="space-y-6">
              {/* Funnel */}
              <div className="bg-white rounded-lg shadow p-6">
                <h2 className="text-lg font-semibold mb-4">{t('rdiDashboard.trlFunnel')}</h2>
                <div className="flex items-end gap-2 h-48">
                  {Array.from({ length: 9 }, (_, i) => i + 1).map(trl => {
                    const item = pipeline.find(p => p.trl_current === trl)
                    const count = item?.projects_count || 0
                    const maxCount = Math.max(...pipeline.map(p => p.projects_count), 1)
                    const height = count > 0 ? Math.max((count / maxCount) * 100, 15) : 5
                    return (
                      <div key={trl} className="flex-1 flex flex-col items-center gap-1">
                        <span className="text-xs font-bold">{count}</span>
                        <div
                          className={`w-full rounded-t ${TRL_COLORS[trl]} transition-all`}
                          style={{ height: `${height}%` }}
                        />
                        <span className="text-xs text-gray-600">TRL{trl}</span>
                      </div>
                    )
                  })}
                </div>
              </div>

              {/* KPI Cards */}
              {kpis && (
                <div className="grid grid-cols-2 md:grid-cols-4 lg:grid-cols-6 gap-4">
                  <KpiCard label={t('rdiDashboard.activeProjects')} value={kpis.active_projects} />
                  <KpiCard label={t('rdiDashboard.successRate')} value={kpis.success_rate_pct ? `${kpis.success_rate_pct}%` : 'N/A'} />
                  <KpiCard label={t('rdiDashboard.grantedPatents')} value={kpis.granted_patents} />
                  <KpiCard label={t('rdiDashboard.collaborations')} value={kpis.active_collaborations} />
                  <KpiCard label={t('rdiDashboard.totalBudget')} value={`${((kpis.total_budget_eur || 0) / 1000).toFixed(0)}k`} suffix="EUR" />
                  <KpiCard label={t('rdiDashboard.spent')} value={`${((kpis.total_spent_eur || 0) / 1000).toFixed(0)}k`} suffix="EUR" />
                </div>
              )}
            </div>
          )}

          {/* PROJECTS */}
          {tab === 'projects' && (
            <div className="bg-white rounded-lg shadow overflow-hidden">
              <table className="w-full text-sm">
                <thead className="bg-gray-50 text-gray-600">
                  <tr>
                    <th className="px-4 py-3 text-left">{t('rdiDashboard.code')}</th>
                    <th className="px-4 py-3 text-left">{t('rdiDashboard.title')}</th>
                    <th className="px-4 py-3 text-center">{t('rdiDashboard.type')}</th>
                    <th className="px-4 py-3 text-center">{t('rdiDashboard.trl')}</th>
                    <th className="px-4 py-3 text-center">{t('rdiDashboard.status')}</th>
                    <th className="px-4 py-3 text-center">{t('rdiDashboard.confidentiality')}</th>
                    <th className="px-4 py-3 text-right">{t('rdiDashboard.budget')}</th>
                    <th className="px-4 py-3 text-right">{t('rdiDashboard.consumed')}</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-gray-100">
                  {projects.map(p => {
                    const typeInfo = RDI_TYPE_LABEL[p.rdi_type] || RDI_TYPE_LABEL.development
                    return (
                      <tr
                        key={p.id}
                        className="hover:bg-blue-50 cursor-pointer"
                        onClick={() => navigate(`/rdi/project/${p.id}`)}
                      >
                        <td className="px-4 py-3 font-mono text-xs">{p.project_code}</td>
                        <td className="px-4 py-3 font-medium">{p.title}</td>
                        <td className="px-4 py-3 text-center">
                          <span className={`px-2 py-0.5 rounded text-xs font-medium ${typeInfo.color}`}>
                            {typeInfo.label} ({typeInfo.deduction})
                          </span>
                        </td>
                        <td className="px-4 py-3 text-center">
                          <span className={`px-2 py-0.5 rounded text-xs font-bold ${TRL_COLORS[p.trl_current]}`}>
                            TRL{p.trl_current}
                          </span>
                        </td>
                        <td className="px-4 py-3 text-center">
                          <span className={`px-2 py-0.5 rounded text-xs ${STATUS_BADGE[p.status] || 'bg-gray-100'}`}>
                            {p.status}
                          </span>
                        </td>
                        <td className="px-4 py-3 text-center">
                          <span className={`text-xs ${p.confidentiality === 'secret' ? 'text-red-600 font-bold' : 'text-gray-600 dark:text-gray-300'}`}>
                            {p.confidentiality === 'secret' ? t('rdiDashboard.secret') : p.confidentiality}
                          </span>
                        </td>
                        <td className="px-4 py-3 text-right font-mono text-xs">
                          {p.budget_total_eur ? `${p.budget_total_eur.toLocaleString()} EUR` : '-'}
                        </td>
                        <td className="px-4 py-3 text-right">
                          {p.budget_total_eur ? (
                            <div className="flex items-center gap-2 justify-end">
                              <div className="w-16 bg-gray-200 rounded-full h-2">
                                <div
                                  className={`h-2 rounded-full ${p.budget_consumed_pct > 90 ? 'bg-red-500' : p.budget_consumed_pct > 70 ? 'bg-yellow-500' : 'bg-green-500'}`}
                                  style={{ width: `${Math.min(p.budget_consumed_pct, 100)}%` }}
                                />
                              </div>
                              <span className="text-xs text-gray-600">{p.budget_consumed_pct}%</span>
                            </div>
                          ) : '-'}
                        </td>
                      </tr>
                    )
                  })}
                </tbody>
              </table>
              {projects.length === 0 && (
                <div className="text-center py-8 text-gray-500 dark:text-gray-400">{t('rdiDashboard.noProjects')}</div>
              )}
            </div>
          )}

          {/* INNOVATION */}
          {tab === 'innovation' && (
            <div className="bg-white rounded-lg shadow overflow-hidden">
              <table className="w-full text-sm">
                <thead className="bg-gray-50 text-gray-600">
                  <tr>
                    <th className="px-4 py-3 text-left">{t('rdiDashboard.code')}</th>
                    <th className="px-4 py-3 text-left">{t('rdiDashboard.title')}</th>
                    <th className="px-4 py-3 text-center">{t('rdiDashboard.type')}</th>
                    <th className="px-4 py-3 text-center">{t('rdiDashboard.status')}</th>
                    <th className="px-4 py-3 text-center">{t('rdiDashboard.impact')}</th>
                    <th className="px-4 py-3 text-right">{t('rdiDashboard.expectedRoi')}</th>
                    <th className="px-4 py-3 text-right">{t('rdiDashboard.payback')}</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-gray-100">
                  {innovations.map(i => (
                    <tr key={i.id} className="hover:bg-blue-50">
                      <td className="px-4 py-3 font-mono text-xs">{i.initiative_code}</td>
                      <td className="px-4 py-3 font-medium">{i.title}</td>
                      <td className="px-4 py-3 text-center">
                        <span className="px-2 py-0.5 rounded text-xs bg-cyan-100 text-cyan-700">
                          {i.innovation_type}
                        </span>
                      </td>
                      <td className="px-4 py-3 text-center">
                        <span className={`px-2 py-0.5 rounded text-xs ${STATUS_BADGE[i.status] || 'bg-gray-100'}`}>
                          {i.status}
                        </span>
                      </td>
                      <td className="px-4 py-3 text-center text-xs">{i.impact_area}</td>
                      <td className="px-4 py-3 text-right text-xs">
                        {i.expected_roi_pct ? `${i.expected_roi_pct}%` : '-'}
                      </td>
                      <td className="px-4 py-3 text-right text-xs">
                        {i.expected_payback_months ? `${i.expected_payback_months} ${t('rdiDashboard.months')}` : '-'}
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
              {innovations.length === 0 && (
                <div className="text-center py-8 text-gray-500 dark:text-gray-400">{t('rdiDashboard.noInnovations')}</div>
              )}
            </div>
          )}

          {/* TECHNOLOGY WATCH */}
          {tab === 'techwatch' && (
            <div className="bg-white rounded-lg shadow overflow-hidden">
              <table className="w-full text-sm">
                <thead className="bg-gray-50 text-gray-600">
                  <tr>
                    <th className="px-4 py-3 text-left">{t('rdiDashboard.code')}</th>
                    <th className="px-4 py-3 text-left">{t('rdiDashboard.title')}</th>
                    <th className="px-4 py-3 text-center">{t('rdiDashboard.domain')}</th>
                    <th className="px-4 py-3 text-center">{t('rdiDashboard.relevance')}</th>
                    <th className="px-4 py-3 text-center">{t('rdiDashboard.maturity')}</th>
                    <th className="px-4 py-3 text-center">{t('rdiDashboard.action')}</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-gray-100">
                  {techWatch.map(tw => (
                    <tr key={tw.id} className="hover:bg-blue-50">
                      <td className="px-4 py-3 font-mono text-xs">{tw.watch_code}</td>
                      <td className="px-4 py-3">
                        <div className="font-medium">{tw.title}</div>
                        {tw.summary && <div className="text-xs text-gray-500 dark:text-gray-400 mt-1 truncate max-w-md">{tw.summary}</div>}
                      </td>
                      <td className="px-4 py-3 text-center">
                        <span className="px-2 py-0.5 rounded text-xs bg-blue-100 text-blue-700">{tw.domain}</span>
                      </td>
                      <td className="px-4 py-3 text-center">
                        <span className={`px-2 py-0.5 rounded text-xs font-medium ${
                          tw.relevance === 'critical' ? 'bg-red-100 text-red-700' :
                          tw.relevance === 'high' ? 'bg-orange-100 text-orange-700' :
                          tw.relevance === 'medium' ? 'bg-yellow-100 text-yellow-700' :
                          'bg-gray-100 text-gray-600'
                        }`}>{tw.relevance}</span>
                      </td>
                      <td className="px-4 py-3 text-center text-xs">{tw.maturity}</td>
                      <td className="px-4 py-3 text-center">
                        <span className={`px-2 py-0.5 rounded text-xs ${
                          tw.action_required === 'adopt' ? 'bg-green-100 text-green-700' :
                          tw.action_required === 'pilot' ? 'bg-yellow-100 text-yellow-700' :
                          tw.action_required === 'evaluate' ? 'bg-blue-100 text-blue-700' :
                          tw.action_required === 'discard' ? 'bg-red-100 text-red-700' :
                          'bg-gray-100 text-gray-600'
                        }`}>{tw.action_required}</span>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
              {techWatch.length === 0 && (
                <div className="text-center py-8 text-gray-500 dark:text-gray-400">{t('rdiDashboard.noTechWatch')}</div>
              )}
            </div>
          )}

          {/* INTELLECTUAL PROPERTY */}
          {tab === 'ip' && (
            <div className="bg-white rounded-lg shadow overflow-hidden">
              <table className="w-full text-sm">
                <thead className="bg-gray-50 text-gray-600">
                  <tr>
                    <th className="px-4 py-3 text-left">{t('rdiDashboard.code')}</th>
                    <th className="px-4 py-3 text-left">{t('rdiDashboard.title')}</th>
                    <th className="px-4 py-3 text-center">{t('rdiDashboard.type')}</th>
                    <th className="px-4 py-3 text-center">{t('rdiDashboard.status')}</th>
                    <th className="px-4 py-3 text-center">{t('rdiDashboard.countries')}</th>
                    <th className="px-4 py-3 text-center">{t('rdiDashboard.confidentiality')}</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-gray-100">
                  {ipAssets.map(ip => (
                    <tr key={ip.id} className="hover:bg-blue-50">
                      <td className="px-4 py-3 font-mono text-xs">{ip.ip_code}</td>
                      <td className="px-4 py-3 font-medium">{ip.title}</td>
                      <td className="px-4 py-3 text-center">
                        <span className="px-2 py-0.5 rounded text-xs bg-purple-100 text-purple-700">
                          {ip.ip_type.replace('_', ' ')}
                        </span>
                      </td>
                      <td className="px-4 py-3 text-center">
                        <span className={`px-2 py-0.5 rounded text-xs ${
                          ip.status === 'granted' ? 'bg-green-100 text-green-700' :
                          ip.status === 'filed' ? 'bg-blue-100 text-blue-700' :
                          ip.status === 'denied' ? 'bg-red-100 text-red-700' :
                          'bg-gray-100 text-gray-600'
                        }`}>{ip.status}</span>
                      </td>
                      <td className="px-4 py-3 text-center text-xs">{ip.countries || '-'}</td>
                      <td className="px-4 py-3 text-center">
                        <span className={`text-xs font-medium ${
                          ip.confidentiality === 'secret' ? 'text-red-600' :
                          ip.confidentiality === 'confidential' ? 'text-orange-600' :
                          'text-gray-600 dark:text-gray-300'
                        }`}>{ip.confidentiality}</span>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
              {ipAssets.length === 0 && (
                <div className="text-center py-8 text-gray-500 dark:text-gray-400">{t('rdiDashboard.noIp')}</div>
              )}
            </div>
          )}

          {/* KPIs */}
          {tab === 'kpis' && kpis && (
            <div className="space-y-6">
              <div className="grid grid-cols-2 md:grid-cols-3 lg:grid-cols-4 gap-4">
                <KpiCard label={t('rdiDashboard.totalProjects')} value={kpis.total_projects} />
                <KpiCard label={t('rdiDashboard.activeProjects')} value={kpis.active_projects} />
                <KpiCard label={t('rdiDashboard.completed')} value={kpis.completed_projects} />
                <KpiCard label={t('rdiDashboard.successRate')} value={kpis.success_rate_pct ? `${kpis.success_rate_pct}%` : 'N/A'} />
                <KpiCard label={t('rdiDashboard.timeToMarket')} value={kpis.avg_time_to_market_days ? `${kpis.avg_time_to_market_days}d` : 'N/A'} />
                <KpiCard label={t('rdiDashboard.grantedPatents')} value={kpis.granted_patents} />
                <KpiCard label={t('rdiDashboard.totalIp')} value={kpis.total_ip_assets} />
                <KpiCard label={t('rdiDashboard.collaborations')} value={kpis.active_collaborations} />
              </div>
              <div className="bg-white rounded-lg shadow p-6">
                <h3 className="font-semibold mb-4">{t('rdiDashboard.breakdown')}</h3>
                <div className="grid grid-cols-3 gap-4">
                  <BudgetCard label={t('rdiDashboard.research')} value={kpis.research_spent_eur} color="bg-purple-500" />
                  <BudgetCard label={t('rdiDashboard.development')} value={kpis.development_spent_eur} color="bg-blue-500" />
                  <BudgetCard label={t('rdiDashboard.innovation')} value={kpis.innovation_spent_eur} color="bg-cyan-500" />
                </div>
              </div>
            </div>
          )}
        </>
      )}
    </div>
  )
}

function KpiCard({ label, value, suffix }: { label: string; value: string | number; suffix?: string }) {
  return (
    <div className="bg-white rounded-lg shadow p-4">
      <div className="text-xs text-gray-600 dark:text-gray-300 mb-1">{label}</div>
      <div className="text-xl font-bold text-gray-800">
        {value} {suffix && <span className="text-xs font-normal text-gray-500 dark:text-gray-400">{suffix}</span>}
      </div>
    </div>
  )
}

function BudgetCard({ label, value, color }: { label: string; value: number; color: string }) {
  return (
    <div className="bg-gray-50 rounded-lg p-4">
      <div className="text-xs text-gray-600 dark:text-gray-300 mb-2">{label}</div>
      <div className="text-lg font-bold">{(value || 0).toLocaleString()} EUR</div>
      <div className={`h-1 rounded-full mt-2 ${color}`} style={{ width: '100%' }} />
    </div>
  )
}
