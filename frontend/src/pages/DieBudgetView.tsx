/**
 * DieBudgetView - PaverBD Migration 106
 * 5-section die budget viewer with auto-calculate, approve, and comparison.
 */
import { useState, useEffect, useCallback } from 'react'
import { useParams, useNavigate } from 'react-router-dom'
import { useTranslation } from 'react-i18next'
import {
  Calculator, CheckCircle, ArrowLeft, RefreshCw,
  AlertTriangle, ChevronRight, BarChart3,
  Hammer, Cog, Package, Users, Beaker,
} from 'lucide-react'
import { engineeringWorkflowApi } from '../services/api'
import EntityLink from '../components/ui/EntityLink'

interface Budget {
  id: string
  budget_code: string
  die_id: string
  die_number: string
  revisión: number
  material_cost_eur: number
  machining_hours: number
  machining_rate_eur_hour: number
  machining_cost_eur: number
  heat_treatment_cost_eur: number
  coating_cost_eur: number
  other_subcontract_eur: number
  subcontract_total_eur: number
  purchased_cost_eur: number
  assembly_hours: number
  assembly_cost_eur: number
  testing_hours: number
  testing_cost_eur: number
  subtotal_eur: number
  margin_pct: number
  margin_eur: number
  total_eur: number
  status: string
}

interface Comparison {
  budget_subtotal: number
  budget_total: number
  actual_total_cost: number
  cost_deviation_pct: number
  wos_completed: number
  wos_total: number
}

export default function DieBudgetView() {
  const { id } = useParams<{ id: string }>()
  const { t } = useTranslation()
  const navigate = useNavigate()
  const isListMode = !id

  // List state
  const [budgets, setBudgets] = useState<Budget[]>([])
  const [listLoading, setListLoading] = useState(false)

  // Detail state
  const [budget, setBudget] = useState<Budget | null>(null)
  const [comparison, setComparison] = useState<Comparison | null>(null)
  const [loading, setLoading] = useState(false)
  const [calculating, setCalculating] = useState(false)
  const [error, setError] = useState('')
  const [success, setSuccess] = useState('')

  // BOM WO generation
  const [generatingWos, setGeneratingWos] = useState(false)

  const loadList = useCallback(async () => {
    setListLoading(true)
    try {
      const res = await engineeringWorkflowApi.budgetsList()
      setBudgets(res.items || [])
    } catch { /* empty */ } finally { setListLoading(false) }
  }, [])

  const loadBudget = useCallback(async (budgetId: string) => {
    setLoading(true)
    try {
      const res = await engineeringWorkflowApi.budgetGet(budgetId)
      setBudget(res)
      // Also load comparison
      if (res.die_id) {
        try {
          const comp = await engineeringWorkflowApi.budgetComparison(res.die_id)
          setComparison(comp && comp.budget_id ? comp : null)
        } catch { /* no comparison available */ }
      }
    } catch { setError(t('engWorkflow.budgetNotFound')) } finally { setLoading(false) }
  }, [t])

  useEffect(() => {
    if (isListMode) loadList()
    else if (id) loadBudget(id)
  }, [isListMode, id, loadList, loadBudget])

  const handleCalculate = async () => {
    if (!budget?.die_id) return
    setCalculating(true)
    setError('')
    try {
      const res = await engineeringWorkflowApi.budgetCalculate(budget.die_id)
      setSuccess('Budget recalculated')
      if (res.budget?.id) loadBudget(res.budget.id)
      else if (id) loadBudget(id)
    } catch (e: unknown) {
      setError(e instanceof Error ? e.message : 'Calculation failed')
    } finally { setCalculating(false) }
  }

  const handleApprove = async () => {
    if (!id) return
    try {
      await engineeringWorkflowApi.budgetApprove(id)
      setSuccess('Budget approved')
      loadBudget(id)
    } catch (e: unknown) {
      setError(e instanceof Error ? e.message : 'Approve failed')
    }
  }

  const handleGenerateWos = async () => {
    const targetDieId = budget?.die_id
    if (!targetDieId) return
    setGeneratingWos(true)
    try {
      const res = await engineeringWorkflowApi.bomGenerateWos({ die_id: targetDieId })
      setSuccess(`Generated ${res.result?.wos_created ?? 0} WOs (${(res.result?.total_estimated_hours ?? 0).toFixed(1)}h)`)
    } catch (e: unknown) {
      setError(e instanceof Error ? e.message : 'WO generation failed')
    } finally { setGeneratingWos(false) }
  }

  const eur = (v: number | null | undefined) => (v ?? 0).toLocaleString('es-ES', { minimumFractionDigits: 2, maximumFractionDigits: 2 })

  const CostSection = ({ icon: Icon, title, items, total, color }: {
    icon: typeof Hammer; title: string; items: { label: string; value: number | null | undefined }[]; total: number; color: string
  }) => (
    <div className="bg-white rounded-xl shadow-sm border p-4">
      <div className="flex items-center gap-2 mb-3">
        <div className={`w-8 h-8 rounded-lg flex items-center justify-center ${color}`}>
          <Icon className="w-4 h-4 text-white" />
        </div>
        <h3 className="text-sm font-semibold text-gray-800">{title}</h3>
      </div>
      <div className="space-y-1">
        {items.map((item, i) => (
          <div key={i} className="flex justify-between text-sm">
            <span className="text-gray-600 dark:text-gray-300">{item.label}</span>
            <span className="font-mono text-gray-700">{eur(item.value)} EUR</span>
          </div>
        ))}
      </div>
      <div className="mt-2 pt-2 border-t flex justify-between text-sm font-bold">
        <span>{t('common.total', 'Total')}</span>
        <span className="font-mono">{eur(total)} EUR</span>
      </div>
    </div>
  )

  // ── List Mode ──
  if (isListMode) {
    return (
      <div className="space-y-4">
        <div className="flex items-center justify-between">
          <h1 className="text-2xl font-bold text-gray-900">
            {t('engWorkflow.dieBudgets', 'Die Budgets')}
          </h1>
        </div>
        {listLoading ? (
          <div className="flex justify-center py-12"><RefreshCw className="w-6 h-6 animate-spin text-paver-blue" /></div>
        ) : budgets.length === 0 ? (
          <div className="bg-white rounded-xl border p-8 text-center text-gray-500 dark:text-gray-400">
            <Calculator className="w-10 h-10 mx-auto mb-2 opacity-40" />
            <p>{t('engWorkflow.noBudgets', 'No budgets yet. Calculate one from a die BOM.')}</p>
          </div>
        ) : (
          <div className="bg-white rounded-xl shadow-sm border overflow-hidden">
            <table className="w-full text-sm">
              <thead className="bg-gray-50 border-b">
                <tr>
                  <th className="text-left px-4 py-3 font-medium text-gray-600 dark:text-gray-300">Code</th>
                  <th className="text-left px-4 py-3 font-medium text-gray-600 dark:text-gray-300">Die</th>
                  <th className="text-right px-4 py-3 font-medium text-gray-600 dark:text-gray-300">Subtotal</th>
                  <th className="text-right px-4 py-3 font-medium text-gray-600 dark:text-gray-300">Margin %</th>
                  <th className="text-right px-4 py-3 font-medium text-gray-600 dark:text-gray-300">Total</th>
                  <th className="text-left px-4 py-3 font-medium text-gray-600 dark:text-gray-300">Status</th>
                  <th className="w-10"></th>
                </tr>
              </thead>
              <tbody className="divide-y">
                {budgets.map(b => (
                  <tr key={b.id} onClick={() => navigate(`/engineering/budget/${b.id}`)} className="hover:bg-gray-50 cursor-pointer">
                    <td className="px-4 py-3 font-mono text-xs">{b.budget_code}</td>
                    <td className="px-4 py-3"><EntityLink type="die" id={b.die_id} label={b.die_number} /></td>
                    <td className="px-4 py-3 text-right font-mono">{eur(b.subtotal_eur)}</td>
                    <td className="px-4 py-3 text-right">{b.margin_pct}%</td>
                    <td className="px-4 py-3 text-right font-mono font-bold">{eur(b.total_eur)}</td>
                    <td className="px-4 py-3">
                      <span className={`px-2 py-0.5 rounded text-xs font-medium ${
                        b.status === 'aprobado' ? 'bg-green-100 text-green-700' : b.status === 'enviado' ? 'bg-blue-100 text-blue-700' : 'bg-gray-100 text-gray-600'
                      }`}>{b.status}</span>
                    </td>
                    <td className="px-4 py-3"><ChevronRight className="w-4 h-4 text-gray-300" /></td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </div>
    )
  }

  // ── Detail Mode ──
  if (loading) return <div className="flex items-center justify-center h-64"><RefreshCw className="w-6 h-6 animate-spin text-paver-blue" /></div>
  if (!budget) return <div className="text-center py-12 text-gray-500 dark:text-gray-400">{t('engWorkflow.budgetNotFound')}</div>

  return (
    <div className="space-y-5 max-w-5xl">
      {/* Header */}
      <div className="flex items-center gap-3">
        <button onClick={() => navigate('/engineering/budgets')} className="p-2 hover:bg-gray-100 rounded-lg">
          <ArrowLeft className="w-5 h-5" />
        </button>
        <div className="flex-1">
          <h1 className="text-xl font-bold text-gray-900">{budget.budget_code}</h1>
          <p className="text-xs text-gray-500 dark:text-gray-400">Die: <EntityLink type="die" id={budget.die_id} label={budget.die_number} /> | Rev {budget.revisión} | {budget.status}</p>
        </div>
        <div className="flex gap-2">
          <button
            onClick={handleCalculate}
            disabled={calculating}
            className="px-3 py-2 bg-orange-500 text-white rounded-lg text-sm flex items-center gap-1 hover:bg-orange-600 disabled:opacity-50"
          >
            <Calculator className="w-4 h-4" /> {calculating ? t('engWorkflow.calculating') : t('engWorkflow.autoCalculate')}
          </button>
          {budget.status === 'borrador' && (
            <button onClick={handleApprove} className="px-3 py-2 bg-green-600 text-white rounded-lg text-sm flex items-center gap-1 hover:bg-green-700">
              <CheckCircle className="w-4 h-4" /> {t('engWorkflow.approve')}
            </button>
          )}
          <button
            onClick={handleGenerateWos}
            disabled={generatingWos}
            className="px-3 py-2 bg-paver-blue text-white rounded-lg text-sm flex items-center gap-1 hover:bg-paver-blue/90 disabled:opacity-50"
          >
            <Package className="w-4 h-4" /> {generatingWos ? t('engWorkflow.generating') : t('engWorkflow.bomToWos')}
          </button>
        </div>
      </div>

      {error && <div className="bg-red-50 border border-red-200 rounded-lg p-3 text-sm text-red-700 flex items-center gap-2"><AlertTriangle className="w-4 h-4" />{error}</div>}
      {success && <div className="bg-green-50 border border-green-200 rounded-lg p-3 text-sm text-green-700 flex items-center gap-2"><CheckCircle className="w-4 h-4" />{success}</div>}

      {/* 5 Cost Sections */}
      <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
        <CostSection
          icon={Hammer}
          title={t('dieBudgetView.1Material')}
          color="bg-amber-500"
          items={[{ label: t('dieBudgetView.bomComponentCosts'), value: budget.material_cost_eur }]}
          total={budget.material_cost_eur}
        />
        <CostSection
          icon={Cog}
          title={t('dieBudgetView.2Machining')}
          color="bg-blue-500"
          items={[
            { label: `${budget.machining_hours?.toFixed(1)}h x ${eur(budget.machining_rate_eur_hour)} EUR/h`, value: budget.machining_cost_eur },
          ]}
          total={budget.machining_cost_eur}
        />
        <CostSection
          icon={Beaker}
          title={t('dieBudgetView.3Subcontracting')}
          color="bg-purple-500"
          items={[
            { label: t('dieBudgetView.heatTreatment'), value: budget.heat_treatment_cost_eur },
            { label: t('dieBudgetView.coating'), value: budget.coating_cost_eur },
            { label: t('common.other'), value: budget.other_subcontract_eur },
          ]}
          total={budget.subcontract_total_eur}
        />
        <CostSection
          icon={Package}
          title={t('dieBudgetView.4Purchased')}
          color="bg-cyan-500"
          items={[{ label: t('dieBudgetView.purchasedItems'), value: budget.purchased_cost_eur }]}
          total={budget.purchased_cost_eur}
        />
        <CostSection
          icon={Users}
          title={t('dieBudgetView.5AssemblyTesting')}
          color="bg-emerald-500"
          items={[
            { label: `${t('dieBudgetView.assembly')} (${budget.assembly_hours?.toFixed(1)}h)`, value: budget.assembly_cost_eur },
            { label: `${t('dieBudgetView.testing')} (${budget.testing_hours?.toFixed(1)}h)`, value: budget.testing_cost_eur },
          ]}
          total={(budget.assembly_cost_eur ?? 0) + (budget.testing_cost_eur ?? 0)}
        />
      </div>

      {/* Totals */}
      <div className="bg-white rounded-xl shadow-sm border p-5">
        <div className="space-y-2 max-w-sm ml-auto">
          <div className="flex justify-between text-sm">
            <span className="text-gray-600 dark:text-gray-300">{t('common.subtotal')}</span>
            <span className="font-mono">{eur(budget.subtotal_eur)} EUR</span>
          </div>
          <div className="flex justify-between text-sm">
            <span className="text-gray-600 dark:text-gray-300">{t('common.margin')} ({budget.margin_pct}%)</span>
            <span className="font-mono">{eur(budget.margin_eur)} EUR</span>
          </div>
          <div className="flex justify-between text-lg font-bold border-t pt-2">
            <span>{t('common.total')}</span>
            <span className="font-mono text-paver-blue">{eur(budget.total_eur)} EUR</span>
          </div>
        </div>
      </div>

      {/* Budget vs Actual comparison */}
      {comparison && comparison.wos_total > 0 && (
        <div className="bg-white rounded-xl shadow-sm border p-5">
          <h3 className="text-base font-semibold text-gray-900 mb-4 flex items-center gap-2">
            <BarChart3 className="w-5 h-5 text-paver-blue" />
            {t('engWorkflow.budgetVsActual', 'Budget vs Actual')}
          </h3>
          <div className="grid grid-cols-2 sm:grid-cols-4 gap-4">
            <div>
              <p className="text-xs text-gray-500 dark:text-gray-400">{t('engWorkflow.budgetSubtotal')}</p>
              <p className="text-lg font-mono font-bold">{eur(comparison.budget_subtotal)}</p>
            </div>
            <div>
              <p className="text-xs text-gray-500 dark:text-gray-400">{t('engWorkflow.actualCost')}</p>
              <p className="text-lg font-mono font-bold">{eur(comparison.actual_total_cost)}</p>
            </div>
            <div>
              <p className="text-xs text-gray-500 dark:text-gray-400">{t('common.deviation')}</p>
              <p className={`text-lg font-mono font-bold ${
                (comparison.cost_deviation_pct ?? 0) > 10 ? 'text-red-600' : (comparison.cost_deviation_pct ?? 0) < -5 ? 'text-green-600' : 'text-gray-800'
              }`}>
                {(comparison.cost_deviation_pct ?? 0) > 0 ? '+' : ''}{(comparison.cost_deviation_pct ?? 0).toFixed(1)}%
              </p>
            </div>
            <div>
              <p className="text-xs text-gray-500 dark:text-gray-400">{t('engWorkflow.wosCompleted')}</p>
              <p className="text-lg font-bold">{comparison.wos_completed} / {comparison.wos_total}</p>
            </div>
          </div>
          {/* Simple bar comparison */}
          <div className="mt-4 space-y-2">
            <div className="flex items-center gap-2 text-xs">
              <span className="w-20 text-gray-600 dark:text-gray-300">{t('engWorkflow.budget')}</span>
              <div className="flex-1 h-4 bg-gray-100 rounded-full overflow-hidden">
                <div className="h-full bg-paver-blue rounded-full" style={{ width: '100%' }} />
              </div>
              <span className="w-20 text-right font-mono">{eur(comparison.budget_subtotal)}</span>
            </div>
            <div className="flex items-center gap-2 text-xs">
              <span className="w-20 text-gray-600 dark:text-gray-300">{t('engWorkflow.actual')}</span>
              <div className="flex-1 h-4 bg-gray-100 rounded-full overflow-hidden">
                <div
                  className={`h-full rounded-full ${(comparison.cost_deviation_pct ?? 0) > 10 ? 'bg-red-500' : 'bg-emerald-500'}`}
                  style={{ width: `${Math.min(((comparison.actual_total_cost || 0) / (comparison.budget_subtotal || 1)) * 100, 150)}%` }}
                />
              </div>
              <span className="w-20 text-right font-mono">{eur(comparison.actual_total_cost)}</span>
            </div>
          </div>
        </div>
      )}
    </div>
  )
}
