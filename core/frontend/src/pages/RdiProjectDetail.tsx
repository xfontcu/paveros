/**
 * RdiProjectDetail.tsx - Detalle de Proyecto I+D
 * Migración 054
 *
 * Tabs: Resumen | Equipo | Presupuesto | Experimentos | IP | Lecciones
 */
import { useState, useEffect, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import { useParams, useNavigate } from 'react-router-dom'
import { rdiApi } from '../services/api'

type TabKey = 'summary' | 'team' | 'budget' | 'experiments' | 'ip' | 'lessons'

const TRL_LABELS: Record<number, string> = {
  1: 'Principios básicos observados',
  2: 'Concepto tecnológico formulado',
  3: 'Prueba de concepto experimental',
  4: 'Validación en laboratorio',
  5: 'Validación en entorno relevante',
  6: 'Demostración en entorno relevante',
  7: 'Demostración en entorno operativo',
  8: 'Sistema completo y cualificado',
  9: 'Sistema probado — Producción',
}

export default function RdiProjectDetail() {
  const { t } = useTranslation()
  const { id } = useParams<{ id: string }>()
  const navigate = useNavigate()
  const [tab, setTab] = useState<TabKey>('summary')
  const [data, setData] = useState<Record<string, unknown> | null>(null)
  const [loading, setLoading] = useState(true)

  const loadProject = useCallback(async () => {
    setLoading(true)
    try {
      const r = await rdiApi.projectDetail(id!)
      setData(r)
    } catch { /* handled by empty state */ }
    setLoading(false)
  }, [id])

  useEffect(() => {
    if (id) loadProject()
  }, [id, loadProject])

  if (loading) return <div className="p-6 text-center text-gray-500 dark:text-gray-400">{t('rdiProject.loading')}</div>
  if (!data) return <div className="p-6 text-center text-red-500">{t('rdiProject.notFound')}</div>

  const project = data.project as Record<string, unknown>
  const team = (data.team || []) as Record<string, unknown>[]
  const budget = (data.budget || []) as Record<string, unknown>[]
  const experiments = (data.experiments || []) as Record<string, unknown>[]
  const ipAssets = (data.ip_assets || []) as Record<string, unknown>[]
  const lessons = (data.lessons || []) as Record<string, unknown>[]

  const trl = project.trl_current as number

  const tabs: { key: TabKey; label: string; count?: number }[] = [
    { key: 'summary', label: t('rdiProjectDetail.resumen') },
    { key: 'team', label: t('rdiProjectDetail.team'), count: team.length },
    { key: 'budget', label: t('rdiProjectDetail.budget'), count: budget.length },
    { key: 'experiments', label: t('rdiProjectDetail.experiments'), count: experiments.length },
    { key: 'ip', label: t('rdiProjectDetail.ip'), count: ipAssets.length },
    { key: 'lessons', label: t('rdiProjectDetail.lessons'), count: lessons.length },
  ]

  return (
    <div className="p-6 space-y-6">
      {/* Header */}
      <div className="flex items-center gap-4">
        <button onClick={() => navigate('/rdi')} className="text-blue-600 hover:text-blue-800">
          &larr; {t('rdiProject.back')}
        </button>
        <div className="flex-1">
          <div className="flex items-center gap-3">
            <span className="font-mono text-sm text-gray-600 dark:text-gray-300">{project.project_code as string}</span>
            <span className={`px-2 py-0.5 rounded text-xs font-bold ${
              trl >= 7 ? 'bg-green-200 text-green-800' :
              trl >= 4 ? 'bg-yellow-200 text-yellow-800' :
              'bg-gray-200 text-gray-700'
            }`}>TRL{trl}</span>
            <span className={`px-2 py-0.5 rounded text-xs ${
              project.rdi_type === 'research' ? 'bg-purple-100 text-purple-800' :
              project.rdi_type === 'development' ? 'bg-blue-100 text-blue-800' :
              'bg-cyan-100 text-cyan-800'
            }`}>{project.rdi_type as string}</span>
            {project.confidentiality === 'secret' && (
              <span className="px-2 py-0.5 rounded text-xs bg-red-100 text-red-700 font-bold">{t('rdiProject.secret')}</span>
            )}
          </div>
          <h1 className="text-xl font-bold text-gray-800 mt-1">{project.title as string}</h1>
        </div>
      </div>

      {/* TRL Progress Bar */}
      <div className="bg-white rounded-lg shadow p-4">
        <div className="flex items-center gap-1">
          {Array.from({ length: 9 }, (_, i) => i + 1).map(t => (
            <div key={t} className="flex-1 flex flex-col items-center gap-1">
              <div className={`w-full h-3 rounded-full ${
                t <= trl ? (t <= 3 ? 'bg-blue-400' : t <= 6 ? 'bg-yellow-400' : 'bg-green-400') : 'bg-gray-200'
              }`} />
              <span className={`text-[10px] ${t === trl ? 'font-bold text-gray-800' : 'text-gray-500 dark:text-gray-400'}`}>
                {t}
              </span>
            </div>
          ))}
        </div>
        <p className="text-xs text-gray-600 dark:text-gray-300 mt-2 text-center">{TRL_LABELS[trl]}</p>
      </div>

      {/* Tabs */}
      <div className="border-b border-gray-200">
        <nav className="flex gap-4">
          {tabs.map(t => (
            <button
              key={t.key}
              onClick={() => setTab(t.key)}
              className={`pb-2 px-1 text-sm font-medium border-b-2 transition ${
                tab === t.key
                  ? 'border-blue-600 text-blue-600'
                  : 'border-transparent text-gray-600 dark:text-gray-300 hover:text-gray-700'
              }`}
            >
              {t.label}
              {t.count !== undefined && (
                <span className="ml-1 px-1.5 py-0.5 rounded-full bg-gray-100 text-gray-600 text-xs">{t.count}</span>
              )}
            </button>
          ))}
        </nav>
      </div>

      {/* Tab Content */}
      {tab === 'summary' && (
        <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
          <div className="bg-white rounded-lg shadow p-6 space-y-4">
            <h3 className="font-semibold text-gray-700">{t('rdiProject.generalData')}</h3>
            <InfoRow label={t('rdiProject.status')} value={project.status as string} />
            <InfoRow label={t('rdiProject.uncertainty')} value={project.uncertainty_level as string} />
            <InfoRow label={t('rdiProjectDetail.apqpPhase')} value={(project.apqp_phase as string) || 'N/A'} />
            <InfoRow label={t('rdiProject.customerInvolvement')} value={project.customer_involvement as string} />

            <InfoRow label={t('rdiProjectDetail.ods')} value={(project.sdg_tags as string) || 'N/A'} />
            <InfoRow label={t('rdiProject.vdaAudit')} value={project.vda_audit_required ? t('rdiProject.required') : t('rdiProject.no')} />
          </div>
          <div className="bg-white rounded-lg shadow p-6 space-y-4">
            <h3 className="font-semibold text-gray-700">{t('rdiProject.datesAndBudget')}</h3>
            <InfoRow label={t('rdiProject.proposed')} value={(project.proposed_date as string) || '-'} />
            <InfoRow label={t('rdiProject.start')} value={(project.start_date as string) || t('rdiProject.pending')} />
            <InfoRow label={t('rdiProject.targetEndDate')} value={(project.target_end_date as string) || '-'} />
            <InfoRow label={t('rdiProject.budget')} value={project.budget_total_eur ? `${(project.budget_total_eur as number).toLocaleString()} EUR` : '-'} />
            <InfoRow label={t('rdiProject.spent')} value={`${(project.actual_cost_eur as number || 0).toLocaleString()} EUR`} />
            <InfoRow label={t('rdiProject.consumed')} value={`${project.budget_consumed_pct as number}%`} />
          </div>
          {(project.description as string) && (
            <div className="bg-white rounded-lg shadow p-6 md:col-span-2">
              <h3 className="font-semibold text-gray-700 mb-2">{t('rdiProject.description')}</h3>
              <p className="text-sm text-gray-600 whitespace-pre-wrap">{project.description as string}</p>
            </div>
          )}
          <div className="bg-white rounded-lg shadow p-6 md:col-span-2">
            <h3 className="font-semibold text-gray-700 mb-2">{t('rdiProject.sustainabilityImpact')}</h3>
            <div className="grid grid-cols-3 gap-4">
              <div className="text-center">
                <div className="text-2xl font-bold text-green-600">
                  {project.expected_co2_reduction_pct ? `${project.expected_co2_reduction_pct}%` : '-'}
                </div>
                <div className="text-xs text-gray-600 dark:text-gray-300">{t('rdiProject.co2Reduction')}</div>
              </div>
              <div className="text-center">
                <div className="text-2xl font-bold text-blue-600">
                  {project.expected_scrap_reduction_pct ? `${project.expected_scrap_reduction_pct}%` : '-'}
                </div>
                <div className="text-xs text-gray-600 dark:text-gray-300">{t('rdiProject.scrapReduction')}</div>
              </div>
              <div className="text-center">
                <div className="text-2xl font-bold text-yellow-600">
                  {project.expected_energy_saving_pct ? `${project.expected_energy_saving_pct}%` : '-'}
                </div>
                <div className="text-xs text-gray-600 dark:text-gray-300">{t('rdiProject.energySaving')}</div>
              </div>
            </div>
          </div>
        </div>
      )}

      {tab === 'team' && (
        <div className="bg-white rounded-lg shadow overflow-hidden">
          <table className="w-full text-sm">
            <thead className="bg-gray-50 text-gray-600">
              <tr>
                <th className="px-4 py-3 text-left">{t('rdiProject.employee')}</th>
                <th className="px-4 py-3 text-center">{t('rdiProject.role')}</th>
                <th className="px-4 py-3 text-center">{t('rdiProject.dedication')}</th>
                <th className="px-4 py-3 text-right">{t('rdiProject.plannedHours')}</th>
                <th className="px-4 py-3 text-right">{t('rdiProject.actualHours')}</th>
                <th className="px-4 py-3 text-right">{t('rdiProject.costPerHour')}</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-gray-100">
              {team.map((m, i) => (
                <tr key={i} className="hover:bg-blue-50">
                  <td className="px-4 py-3">
                    <span className="font-medium">{m.first_name as string} {m.last_name as string}</span>
                    <span className="text-xs text-gray-500 dark:text-gray-400 ml-2">{m.employee_code as string}</span>
                  </td>
                  <td className="px-4 py-3 text-center">
                    <span className={`px-2 py-0.5 rounded text-xs ${
                      m.team_role === 'principal_investigator' ? 'bg-purple-100 text-purple-700' :
                      m.team_role === 'co_investigator' ? 'bg-blue-100 text-blue-700' :
                      'bg-gray-100 text-gray-600'
                    }`}>{(m.team_role as string).replace('_', ' ')}</span>
                  </td>
                  <td className="px-4 py-3 text-center">{m.dedication_pct as number}%</td>
                  <td className="px-4 py-3 text-right">{(m.hours_planned as number) || '-'}</td>
                  <td className="px-4 py-3 text-right font-medium">{(m.hours_actual as number) || '0'}</td>
                  <td className="px-4 py-3 text-right">{m.hourly_cost_eur ? `${m.hourly_cost_eur as number} EUR` : '-'}</td>
                </tr>
              ))}
            </tbody>
          </table>
          {team.length === 0 && (
            <div className="text-center py-8 text-gray-500 dark:text-gray-400">{t('rdiProject.noTeamMembers')}</div>
          )}
        </div>
      )}

      {tab === 'budget' && (
        <div className="bg-white rounded-lg shadow overflow-hidden">
          <table className="w-full text-sm">
            <thead className="bg-gray-50 text-gray-600">
              <tr>
                <th className="px-4 py-3 text-left">{t('rdiProject.category')}</th>
                <th className="px-4 py-3 text-center">{t('rdiProject.rdiType')}</th>
                <th className="px-4 py-3 text-center">{t('rdiProject.fiscalYear')}</th>
                <th className="px-4 py-3 text-right">{t('rdiProject.budget')}</th>
                <th className="px-4 py-3 text-right">{t('rdiProject.actual')}</th>
                <th className="px-4 py-3 text-right">{t('rdiProject.variance')}</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-gray-100">
              {budget.map((b, i) => (
                <tr key={i} className="hover:bg-blue-50">
                  <td className="px-4 py-3 font-medium">{(b.budget_category as string).replace(/_/g, ' ')}</td>
                  <td className="px-4 py-3 text-center">
                    <span className={`px-2 py-0.5 rounded text-xs ${
                      b.rdi_type === 'research' ? 'bg-purple-100 text-purple-800' :
                      b.rdi_type === 'development' ? 'bg-blue-100 text-blue-800' :
                      'bg-cyan-100 text-cyan-800'
                    }`}>{b.rdi_type as string}</span>
                  </td>
                  <td className="px-4 py-3 text-center text-xs">{b.fiscal_year as number}</td>
                  <td className="px-4 py-3 text-right font-mono text-xs">
                    {(b.budget_eur as number).toLocaleString()} EUR
                  </td>
                  <td className="px-4 py-3 text-right font-mono text-xs">
                    {(b.actual_eur as number).toLocaleString()} EUR
                  </td>
                  <td className="px-4 py-3 text-right">
                    <span className={`text-xs font-medium ${
                      (b.deviation_eur as number) > 0 ? 'text-red-600' : 'text-green-600'
                    }`}>
                      {(b.deviation_eur as number) > 0 ? '+' : ''}{(b.deviation_eur as number).toLocaleString()} EUR
                    </span>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
          {budget.length === 0 && (
            <div className="text-center py-8 text-gray-500 dark:text-gray-400">{t('rdiProject.noBudgetLines')}</div>
          )}
        </div>
      )}

      {tab === 'experiments' && (
        <div className="bg-white rounded-lg shadow overflow-hidden">
          <table className="w-full text-sm">
            <thead className="bg-gray-50 text-gray-600">
              <tr>
                <th className="px-4 py-3 text-left">{t('rdiProject.code')}</th>
                <th className="px-4 py-3 text-left">{t('rdiProject.title')}</th>
                <th className="px-4 py-3 text-center">{t('rdiProject.status')}</th>
                <th className="px-4 py-3 text-center">{t('rdiProject.hypothesis')}</th>
                <th className="px-4 py-3 text-center">{t('rdiProject.repeatability')}</th>
                <th className="px-4 py-3 text-right">{t('rdiProject.duration')}</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-gray-100">
              {experiments.map((e, i) => (
                <tr key={i} className="hover:bg-blue-50">
                  <td className="px-4 py-3 font-mono text-xs">{e.experiment_code as string}</td>
                  <td className="px-4 py-3 font-medium">{e.title as string}</td>
                  <td className="px-4 py-3 text-center">
                    <span className={`px-2 py-0.5 rounded text-xs ${
                      e.status === 'completed' ? 'bg-green-100 text-green-700' :
                      e.status === 'in_progress' ? 'bg-blue-100 text-blue-700' :
                      e.status === 'failed' ? 'bg-red-100 text-red-700' :
                      'bg-gray-100 text-gray-600'
                    }`}>{e.status as string}</span>
                  </td>
                  <td className="px-4 py-3 text-center">
                    {e.hypothesis_confirmed === null ? (
                      <span className="text-gray-500 dark:text-gray-400">-</span>
                    ) : e.hypothesis_confirmed ? (
                      <span className="text-green-600 font-bold">{t('rdiProject.confirmed')}</span>
                    ) : (
                      <span className="text-red-600 font-bold">{t('rdiProject.refuted')}</span>
                    )}
                  </td>
                  <td className="px-4 py-3 text-center">
                    {e.repeatability_score ? (
                      <span className={`font-medium ${
                        (e.repeatability_score as number) >= 80 ? 'text-green-600' :
                        (e.repeatability_score as number) >= 50 ? 'text-yellow-600' :
                        'text-red-600'
                      }`}>{e.repeatability_score as number}%</span>
                    ) : '-'}
                  </td>
                  <td className="px-4 py-3 text-right text-xs">
                    {e.duration_hours ? `${e.duration_hours}h` : '-'}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
          {experiments.length === 0 && (
            <div className="text-center py-8 text-gray-500 dark:text-gray-400">{t('rdiProject.noExperiments')}</div>
          )}
        </div>
      )}

      {tab === 'ip' && (
        <div className="bg-white rounded-lg shadow overflow-hidden">
          <table className="w-full text-sm">
            <thead className="bg-gray-50 text-gray-600">
              <tr>
                <th className="px-4 py-3 text-left">{t('rdiProject.code')}</th>
                <th className="px-4 py-3 text-left">{t('rdiProject.title')}</th>
                <th className="px-4 py-3 text-center">{t('rdiProject.type')}</th>
                <th className="px-4 py-3 text-center">{t('rdiProject.status')}</th>
                <th className="px-4 py-3 text-center">{t('rdiProject.countries')}</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-gray-100">
              {ipAssets.map((ip, i) => (
                <tr key={i} className="hover:bg-blue-50">
                  <td className="px-4 py-3 font-mono text-xs">{ip.ip_code as string}</td>
                  <td className="px-4 py-3 font-medium">{ip.title as string}</td>
                  <td className="px-4 py-3 text-center text-xs">{ip.ip_type as string}</td>
                  <td className="px-4 py-3 text-center text-xs">{ip.status as string}</td>
                  <td className="px-4 py-3 text-center text-xs">{(ip.countries as string) || '-'}</td>
                </tr>
              ))}
            </tbody>
          </table>
          {ipAssets.length === 0 && (
            <div className="text-center py-8 text-gray-500 dark:text-gray-400">{t('rdiProject.noIp')}</div>
          )}
        </div>
      )}

      {tab === 'lessons' && (
        <div className="space-y-4">
          {lessons.map((l, i) => (
            <div key={i} className="bg-white rounded-lg shadow p-6">
              <div className="flex items-center gap-2 mb-3">
                <span className="font-mono text-xs text-gray-600 dark:text-gray-300">{l.lesson_code as string}</span>
                <span className={`px-2 py-0.5 rounded text-xs ${
                  l.impact_level === 'critical' ? 'bg-red-100 text-red-700' :
                  l.impact_level === 'high' ? 'bg-orange-100 text-orange-700' :
                  'bg-gray-100 text-gray-600'
                }`}>{l.impact_level as string}</span>
                <span className="px-2 py-0.5 rounded text-xs bg-blue-100 text-blue-700">{l.lesson_type as string}</span>
              </div>
              <h4 className="font-semibold text-gray-800">{l.title as string}</h4>
              <p className="text-sm text-gray-600 mt-2">{l.what_happened as string}</p>
              {(l.recommendation as string) && (
                <div className="mt-3 p-3 bg-green-50 rounded">
                  <span className="text-xs font-medium text-green-700">{t('rdiProject.recommendation')}:</span>
                  <p className="text-sm text-green-800 mt-1">{l.recommendation as string}</p>
                </div>
              )}
            </div>
          ))}
          {lessons.length === 0 && (
            <div className="text-center py-8 text-gray-500 dark:text-gray-400">{t('rdiProject.noLessons')}</div>
          )}
        </div>
      )}
    </div>
  )
}

function InfoRow({ label, value }: { label: string; value: string }) {
  return (
    <div className="flex justify-between">
      <span className="text-xs text-gray-600 dark:text-gray-300">{label}</span>
      <span className="text-sm font-medium text-gray-700">{value}</span>
    </div>
  )
}
