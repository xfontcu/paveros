/**
 * StripStudyPanel - Visualizes strip study results and machining time estimates for a die.
 * Used in DieDetail as a dedicated tab.
 *
 * Data comes from:
 *   GET /engineering/strip-studies/{die_id}
 *   GET /engineering/machining-estimates/{die_id}
 *   POST /engineering/estimate-machining/{die_id}
 */
import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query'
import { engineeringApi } from '../services/api'
import { Badge, Button, Card } from './ui'
import SectionErrorBoundary from './ui/SectionErrorBoundary'
import {
  Layers, Zap, Weight, Target, Gauge, BarChart3, Clock, DollarSign,
  Calculator, RefreshCw, ChevronDown, ChevronRight, AlertTriangle, CheckCircle,
} from 'lucide-react'

type Row = Record<string, unknown>

interface StripStudyPanelProps {
  dieId: string
  dieNumber?: string
}

// ── Helpers ──────────────────────────────────────────────────────────────

function fmt(val: unknown, decimals = 1, suffix = ''): string {
  if (val === null || val === undefined || val === '') return '-'
  const n = Number(val)
  if (isNaN(n)) return String(val)
  return n.toFixed(decimals) + suffix
}

function confidenceBadge(level: string, t: any) {
  const map: Record<string, { color: string; label: string }> = {
    high: { color: 'bg-green-100 text-green-700', label: t('stripStudy.confidenceHigh') },
    medium: { color: 'bg-yellow-100 text-yellow-700', label: t('stripStudy.confidenceMedium') },
    low: { color: 'bg-red-100 text-red-700', label: t('stripStudy.confidenceLow') },
  }
  const c = map[level] || map.low
  return <span className={`inline-flex px-2 py-0.5 rounded-full text-xs font-medium ${c.color}`}>{c.label}</span>
}

// ── Main Component ───────────────────────────────────────────────────────

export default function StripStudyPanel({ dieId }: StripStudyPanelProps) {
  const { t } = useTranslation()
  const queryClient = useQueryClient()
  const [expandedComp, setExpandedComp] = useState<string | null>(null)

  // Fetch strip studies
  const { data: studyData, isLoading: loadingStudies } = useQuery({
    queryKey: ['strip-studies', dieId],
    queryFn: () => engineeringApi.stripStudiesByDie(dieId),
    enabled: !!dieId,
  })

  // Fetch machining estimates
  const { data: estimateData, isLoading: loadingEstimates } = useQuery({
    queryKey: ['machining-estimates', dieId],
    queryFn: () => engineeringApi.machiningEstimatesByDie(dieId),
    enabled: !!dieId,
  })

  // Mutation: run estimation
  const runEstimation = useMutation({
    mutationFn: () => engineeringApi.runMachiningEstimation(dieId, { save: 'true' }),
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['machining-estimates', dieId] })
    },
  })

  const studies = (studyData as Row)?.studies as Row[] || []
  const components = (estimateData as Row)?.components as Row[] || []
  const grandTotalMin = Number((estimateData as Row)?.grand_total_min || 0)
  const grandTotalEur = Number((estimateData as Row)?.grand_total_cost_eur || 0)

  const isLoading = loadingStudies || loadingEstimates

  if (isLoading) {
    return (
      <div className="animate-pulse space-y-4">
        <div className="h-32 bg-gray-100 rounded-lg" />
        <div className="h-48 bg-gray-100 rounded-lg" />
      </div>
    )
  }

  return (
    <div className="space-y-6">
      {/* ── Strip Study Results ──────────────────────────────────────────── */}
      <SectionErrorBoundary fallbackTitle={t('stripStudy.errorLoadingStudies')}>
        <Card>
          <div className="flex items-center justify-between mb-4">
            <h3 className="text-base font-semibold text-gray-800 flex items-center gap-2">
              <Layers size={18} className="text-blue-600" />
              {t('stripStudy.title')}
            </h3>
            <span className="text-xs text-gray-500 dark:text-gray-400">{studies.length} {t('stripStudy.studies')}</span>
          </div>

          {studies.length === 0 ? (
            <div className="text-center py-8 text-gray-500 dark:text-gray-400">
              <Target size={32} className="mx-auto mb-2 opacity-40" />
              <p>{t('stripStudy.noStudies')}</p>
              <p className="text-xs mt-1">{t('stripStudy.importHint')}</p>
            </div>
          ) : (
            <div className="space-y-4">
              {studies.map((s, idx) => (
                <div key={idx} className="border border-gray-100 rounded-lg p-4 bg-gray-50/50">
                  {/* Status + method */}
                  <div className="flex items-center gap-2 mb-3">
                    {s.analysis_status === 'completed' ? (
                      <CheckCircle size={16} className="text-green-500" />
                    ) : (
                      <AlertTriangle size={16} className="text-yellow-500" />
                    )}
                    <Badge value={String(s.analysis_status || 'pending')} />
                    <span className="text-xs text-gray-500 dark:text-gray-400 ml-auto">
                      {String(s.extraction_method || 'manual')} | {s.created_at ? new Date(String(s.created_at)).toLocaleDateString('es-ES') : '-'}
                    </span>
                  </div>

                  {/* Grid of key metrics */}
                  <div className="grid grid-cols-2 sm:grid-cols-3 md:grid-cols-4 gap-3">
                    <MetricCard icon={<Layers size={14} />} label={t('stripStudy.stations')} value={fmt(s.num_stations, 0)} />
                    <MetricCard icon={<Target size={14} />} label={t('stripStudy.progression')} value={fmt(s.progression_mm, 1, ' mm')} />
                    <MetricCard icon={<Gauge size={14} />} label={t('stripStudy.coilWidth')} value={fmt(s.coil_width_mm, 1, ' mm')} />
                    <MetricCard icon={<Weight size={14} />} label={t('stripStudy.piecesWeight')} value={fmt(s.weight_per_piece_g, 1, ' g')} />
                    <MetricCard icon={<BarChart3 size={14} />} label={t('stripStudy.utilization')} value={fmt(s.material_utilization_pct, 1, '%')} highlight />
                    <MetricCard icon={<AlertTriangle size={14} />} label={t('stripStudy.scrap')} value={fmt(s.scrap_pct, 1, '%')} warn={Number(s.scrap_pct) > 30} />
                    <MetricCard icon={<Zap size={14} />} label={t('stripStudy.totalForce')} value={fmt(s.total_force_kn, 0, ' kN')} />
                    <MetricCard icon={<Zap size={14} />} label={t('stripStudy.recommendedPress')} value={fmt(s.recommended_press_tn, 0, ' Tn')} highlight />
                  </div>

                  {/* Additional fields */}
                  <div className="mt-3 flex flex-wrap gap-4 text-xs text-gray-600 dark:text-gray-300">
                    {s.material_code ? <span>{t('stripStudy.material')}: <strong className="text-gray-700">{String(s.material_code)}</strong></span> : null}
                    {s.thickness_mm ? <span>{t('stripStudy.thickness')}: <strong className="text-gray-700">{String(fmt(s.thickness_mm as number, 2, ' mm'))}</strong></span> : null}
                    {s.cutting_force_kn ? <span>{t('stripStudy.cuttingForce')}: <strong className="text-gray-700">{String(fmt(s.cutting_force_kn as number, 0, ' kN'))}</strong></span> : null}
                    {s.required_tonnage ? <span>{t('stripStudy.tonnage')}: <strong className="text-gray-700">{String(fmt(s.required_tonnage as number, 0, ' Tn'))}</strong></span> : null}
                  </div>
                </div>
              ))}
            </div>
          )}
        </Card>
      </SectionErrorBoundary>

      {/* ── Machining Estimates ──────────────────────────────────────────── */}
      <SectionErrorBoundary fallbackTitle={t('stripStudy.errorLoadingEstimates')}>
        <Card>
          <div className="flex items-center justify-between mb-4">
            <h3 className="text-base font-semibold text-gray-800 flex items-center gap-2">
              <Calculator size={18} className="text-purple-600" />
              {t('stripStudy.machiningEstimates')}
            </h3>
            <div className="flex items-center gap-2">
              {grandTotalMin > 0 && (
                <div className="flex items-center gap-3 mr-4 text-sm">
                  <span className="flex items-center gap-1 text-gray-600 dark:text-gray-300">
                    <Clock size={14} /> <strong className="text-gray-800">{fmt(grandTotalMin, 0)} min</strong>
                    <span className="text-xs text-gray-500 dark:text-gray-400">({fmt(grandTotalMin / 60, 1)} h)</span>
                  </span>
                  {grandTotalEur > 0 && (
                    <span className="flex items-center gap-1 text-gray-600 dark:text-gray-300">
                      <DollarSign size={14} /> <strong className="text-gray-800">{fmt(grandTotalEur, 2, ' EUR')}</strong>
                    </span>
                  )}
                </div>
              )}
              <Button
                size="sm"
                variant="secondary"
                icon={<RefreshCw size={14} className={runEstimation.isPending ? 'animate-spin' : ''} />}
                disabled={runEstimation.isPending}
                onClick={() => runEstimation.mutate()}
              >
                {runEstimation.isPending ? t('stripStudy.calculating') : t('stripStudy.recalculate')}
              </Button>
            </div>
          </div>

          {components.length === 0 ? (
            <div className="text-center py-8 text-gray-500 dark:text-gray-400">
              <Clock size={32} className="mx-auto mb-2 opacity-40" />
              <p>{t('stripStudy.noEstimates')}</p>
              <p className="text-xs mt-1">{t('stripStudy.recalculateHint')}</p>
            </div>
          ) : (
            <div className="space-y-2">
              {components.map((comp, idx) => {
                const compId = String(comp.component_def_id || `comp-${idx}`)
                const isExpanded = expandedComp === compId
                const phases = (comp.phases as Row[]) || []
                const compTotal = Number(comp.total_min || 0)
                const compCost = Number(comp.total_cost_eur || 0)

                return (
                  <div key={compId} className="border border-gray-100 rounded-lg overflow-hidden">
                    {/* Component header */}
                    <button
                      className={`w-full flex items-center justify-between px-4 py-3 text-sm transition-colors hover:bg-blue-50/50 ${
                        isExpanded ? 'bg-blue-50 border-b border-blue-100' : ''
                      }`}
                      onClick={() => setExpandedComp(isExpanded ? null : compId)}
                    >
                      <div className="flex items-center gap-3">
                        {isExpanded ? <ChevronDown size={16} className="text-paver-blue" /> : <ChevronRight size={16} className="text-gray-500 dark:text-gray-400" />}
                        <span className="font-mono font-semibold text-gray-800">{String(comp.position_code || '-')}</span>
                        <Badge value={String(comp.component_category || 'other')} />
                      </div>
                      <div className="flex items-center gap-4 text-xs text-gray-600 dark:text-gray-300">
                        <span>{phases.length} fases</span>
                        <span className="font-medium text-gray-700">{fmt(compTotal, 0)} min</span>
                        {compCost > 0 && <span className="font-medium text-gray-700">{fmt(compCost, 2)} EUR</span>}
                      </div>
                    </button>

                    {/* Phase details (expanded) */}
                    {isExpanded && (
                      <div className="bg-white">
                        <table className="w-full text-xs">
                          <thead>
                            <tr className="border-b border-gray-100 bg-gray-50/50 text-gray-600 dark:text-gray-300 uppercase tracking-wider">
                              <th className="text-left px-4 py-2">#</th>
                              <th className="text-left px-4 py-2">{t('stripStudy.phase')}</th>
                              <th className="text-left px-4 py-2">{t('stripStudy.machine')}</th>
                              <th className="text-right px-4 py-2">{t('stripStudy.setup')}</th>
                              <th className="text-right px-4 py-2">{t('stripStudy.machining')}</th>
                              <th className="text-right px-4 py-2">{t('stripStudy.total')}</th>
                              <th className="text-right px-4 py-2">{t('stripStudy.cost')}</th>
                              <th className="text-center px-4 py-2">{t('stripStudy.confidence')}</th>
                              <th className="text-left px-4 py-2">{t('stripStudy.method')}</th>
                            </tr>
                          </thead>
                          <tbody>
                            {phases.map((p, pi) => (
                              <tr key={pi} className="border-b border-gray-50 hover:bg-blue-50/30">
                                <td className="px-4 py-2 text-gray-500 dark:text-gray-400">{String(p.phase_sequence || pi + 1)}</td>
                                <td className="px-4 py-2 font-medium text-gray-700">
                                  <span className="font-mono text-gray-500 dark:text-gray-400 mr-1">{String(p.phase_type_code || '')}</span>
                                  {String(p.phase_name || '')}
                                </td>
                                <td className="px-4 py-2 text-gray-600 dark:text-gray-300">{String(p.machine_category || '-')}</td>
                                <td className="px-4 py-2 text-right text-gray-600 dark:text-gray-300">{fmt(p.est_setup_min, 0)} min</td>
                                <td className="px-4 py-2 text-right text-gray-700 font-medium">{fmt(p.est_machining_min, 0)} min</td>
                                <td className="px-4 py-2 text-right font-semibold text-gray-800">{fmt(p.est_total_min, 0)} min</td>
                                <td className="px-4 py-2 text-right text-gray-600">
                                  {Number(p.est_cost_eur) > 0 ? `${fmt(p.est_cost_eur, 2)} EUR` : '-'}
                                </td>
                                <td className="px-4 py-2 text-center">{confidenceBadge(String(p.confidence_level || 'low'), t)}</td>
                                <td className="px-4 py-2 text-gray-500 dark:text-gray-400">{String(p.estimation_method || '-')}</td>
                              </tr>
                            ))}
                          </tbody>
                          <tfoot>
                            <tr className="border-t border-gray-200 bg-gray-50 font-semibold text-sm">
                              <td colSpan={5} className="px-4 py-2 text-right text-gray-600">{t('stripStudy.componentTotal')}</td>
                              <td className="px-4 py-2 text-right text-gray-800">{fmt(compTotal, 0)} min</td>
                              <td className="px-4 py-2 text-right text-gray-800">{compCost > 0 ? `${fmt(compCost, 2)} EUR` : '-'}</td>
                              <td colSpan={2} />
                            </tr>
                          </tfoot>
                        </table>
                      </div>
                    )}
                  </div>
                )
              })}

              {/* Grand total */}
              {components.length > 1 && (
                <div className="flex items-center justify-end gap-6 px-4 py-3 bg-blue-50 rounded-lg border border-blue-100 text-sm font-semibold">
                  <span className="text-gray-600">{t('stripStudy.dieTotal')}</span>
                  <span className="flex items-center gap-1 text-blue-800">
                    <Clock size={14} /> {fmt(grandTotalMin, 0)} min ({fmt(grandTotalMin / 60, 1)} h)
                  </span>
                  {grandTotalEur > 0 && (
                    <span className="flex items-center gap-1 text-blue-800">
                      <DollarSign size={14} /> {fmt(grandTotalEur, 2)} EUR
                    </span>
                  )}
                </div>
              )}
            </div>
          )}

          {runEstimation.isError && (
            <div className="mt-3 p-3 bg-red-50 border border-red-200 rounded-lg text-sm text-red-700">
              {t('stripStudy.errorRecalculating')}: {String((runEstimation.error as Error)?.message || t('common.unknownError'))}
            </div>
          )}
          {runEstimation.isSuccess && (
            <div className="mt-3 p-3 bg-green-50 border border-green-200 rounded-lg text-sm text-green-700">
              {t('stripStudy.estimatesRecalculated')}
            </div>
          )}
        </Card>
      </SectionErrorBoundary>
    </div>
  )
}

// ── Small metric card ────────────────────────────────────────────────────

function MetricCard({ icon, label, value, highlight, warn }: {
  icon: React.ReactNode
  label: string
  value: string
  highlight?: boolean
  warn?: boolean
}) {
  return (
    <div className={`flex items-center gap-2 px-3 py-2 rounded-lg border ${
      warn ? 'border-red-200 bg-red-50/50' :
      highlight ? 'border-blue-200 bg-blue-50/50' :
      'border-gray-100 bg-white'
    }`}>
      <span className={warn ? 'text-red-400' : highlight ? 'text-blue-500' : 'text-gray-500 dark:text-gray-400'}>{icon}</span>
      <div>
        <div className="text-[10px] text-gray-500 dark:text-gray-400 uppercase tracking-wider leading-none">{label}</div>
        <div className={`text-sm font-semibold ${warn ? 'text-red-700' : 'text-gray-800'}`}>{value}</div>
      </div>
    </div>
  )
}
