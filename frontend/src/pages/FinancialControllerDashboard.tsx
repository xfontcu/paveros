/**
 * FinancialControllerDashboard - PaverBD (Migracion 053)
 * Cuadro de mando del Controller Financiero con 6 tabs:
 *   1. Cuadro de Mando (resumen integral)
 *   2. Personal + Indemnizacion
 *   3. Rentabilidad Troquel
 *   4. Tasa Hora
 *   5. Budget vs Real
 *   6. Simulador What-If
 * Dark theme #c8a96e. Responsive. Espanol.
 */
import { useState, useEffect, useCallback } from 'react'
import {
  DollarSign, Users, Wrench, Clock, Calculator, FlaskConical,
  RefreshCw, TrendingUp, TrendingDown, Shield,
} from 'lucide-react'
import api from '../services/api'
import { useApp } from '../contexts/AppContext'
import { useTranslation } from 'react-i18next'
import clsx from 'clsx'
import EntityLink from '../components/ui/EntityLink'

/* ── Types ── */
interface ControllerSummary {
  company_id: number
  fiscal_year: number
  total_employees: number
  direct_employees: number
  indirect_employees: number
  total_salaries: number
  total_ss: number
  total_labor_cost: number
  total_severance_provision: number
  total_cost_with_severance: number
  avg_salary: number
  avg_severance: number
  total_assets: number
  total_depreciation: number
  direct_expenses: number
  indirect_expenses: number
  total_expenses: number
  grand_total_cost: number
  total_invoices: number
  total_invoiced: number
  total_collected: number
  total_pending: number
  estimated_ebitda: number
  hourly_rate: number
}

interface StaffCost {
  id: string
  employee_name: string
  company_id: number
  is_direct: boolean
  annual_gross_salary_eur: number
  social_security_pct: number
  social_security_eur: number
  cost_salary_plus_ss: number
  severance_days_per_year: number
  seniority_years: number
  severance_provision_eur: number
  monthly_salary: number
  monthly_ss: number
  monthly_severance: number
  monthly_total: number
  annual_total_real_cost: number
  severance_pct_of_cost: number
}

interface DieProfitability {
  die_id: string
  die_number: string
  status: string
  company_id: number
  current_strokes: number
  labor_cost_eur: number
  material_cost_eur: number
  internal_cost_eur: number
  total_hours: number
  commercial_total_cost_eur: number
  selling_price_eur: number
  margin_eur: number
  margin_pct: number
}

interface WhatIfResult {
  scenario: string
  current_value: number
  projected_value: number
  impact_eur: number
  impact_pct: number
}

interface BudgetRow {
  cost_center_id: string
  center_code: string
  center_name: string
  center_type: string
  company_id: number
  fiscal_year: number
  actual_spent_eur: number
}

/* ── Format helpers ── */
function fmtEur(v: number | null | undefined): string {
  if (v == null || v === 0) return '-'
  return new Intl.NumberFormat('es-ES', { style: 'currency', currency: 'EUR', maximumFractionDigits: 0 }).format(v)
}

function fmtPct(v: number | null | undefined): string {
  if (v == null) return '-'
  return `${v.toFixed(1)}%`
}

function fmtNum(v: number | null | undefined): string {
  if (v == null || v === 0) return '-'
  return new Intl.NumberFormat('es-ES').format(v)
}

const companyNames: Record<string, string> = {
  '10': 'Grupo', '20': 'Paver', '30': 'Relem', '40': 'Fontime',
  GP: 'Grupo', PV: 'Paver', RL: 'Relem', FT: 'Fontime',
  GRUPO: 'Grupo', PAVER: 'Paver', RELEM: 'Relem', FONTIME: 'Fontime',
}
const companyColors: Record<number, string> = { 10: 'bg-slate-600', 20: 'bg-blue-600', 30: 'bg-emerald-600', 40: 'bg-orange-500' }

const tabs = [
  { key: 'summary', icon: DollarSign },
  { key: 'staff', icon: Users },
  { key: 'dies', icon: Wrench },
  { key: 'hourly', icon: Clock },
  { key: 'budget', icon: Calculator },
  { key: 'whatif', icon: FlaskConical },
] as const

type TabKey = typeof tabs[number]['key']

/* ── KPI Card ── */
function KpiCard({ title, value, subtitle, icon: Icon, trend, color = 'text-[#c8a96e]' }: {
  title: string; value: string; subtitle?: string; icon: React.ComponentType<Record<string, unknown>>; trend?: 'up' | 'down' | 'neutral'; color?: string
}) {
  return (
    <div className="bg-slate-800 rounded-lg p-4 border border-slate-700">
      <div className="flex items-center justify-between mb-2">
        <span className="text-xs text-slate-400 uppercase tracking-wider">{title}</span>
        <Icon className={clsx('w-4 h-4', color)} />
      </div>
      <div className={clsx('text-xl font-bold', color)}>{value}</div>
      {subtitle && (
        <div className="flex items-center gap-1 mt-1">
          {trend === 'up' && <TrendingUp className="w-3 h-3 text-green-400" />}
          {trend === 'down' && <TrendingDown className="w-3 h-3 text-red-400" />}
          <span className="text-xs text-slate-400">{subtitle}</span>
        </div>
      )}
    </div>
  )
}

/* ── Main Component ── */
export default function FinancialControllerDashboard() {
  const { t } = useTranslation()
  const { activeCompany } = useApp()
  const [tab, setTab] = useState<TabKey>('summary')
  const [loading, setLoading] = useState(true)
  const [fiscalYear] = useState(2026)

  // Data states
  const [summaries, setSummaries] = useState<ControllerSummary[]>([])
  const [groupSummary, setGroupSummary] = useState<ControllerSummary | null>(null)
  const [staff, setStaff] = useState<StaffCost[]>([])
  const [dies, setDies] = useState<DieProfitability[]>([])
   
  const [hourlyData, setHourlyData] = useState<Record<string, any>[]>([])
  const [budget, setBudget] = useState<BudgetRow[]>([])
  const [whatIfResults, setWhatIfResults] = useState<WhatIfResult[]>([])

  // What-If form
  const [steelPct, setSteelPct] = useState(0)
  const [pricePct, setPricePct] = useState(0)
  const [scrapPct, setScrapPct] = useState(0)
  const [salaryPct, setSalaryPct] = useState(0)
  const [energyPct, setEnergyPct] = useState(0)

  const companyId = String(activeCompany?.id ?? '10')
  const isGroup = companyId === '10' || companyId === 'GRUPO' || activeCompany?.code === 'GP'
  const companyFilter = isGroup ? '' : `&company_id=${companyId}`

  const loadSummary = useCallback(async () => {
    try {
      const [sRes, gRes] = await Promise.all([
        api.get(`/api/v1/controller/summary?fiscal_year=${fiscalYear}${companyFilter}`),
        api.get(`/api/v1/controller/summary/group?fiscal_year=${fiscalYear}`)
      ])
      setSummaries(sRes.data)
      setGroupSummary(gRes.data)
    } catch { /* fallback empty */ }
  }, [fiscalYear, companyFilter])

  const loadStaff = useCallback(async () => {
    try {
      const res = await api.get(`/api/v1/controller/staff?fiscal_year=${fiscalYear}${companyFilter}`)
      setStaff(res.data)
    } catch { /* */ }
  }, [fiscalYear, companyFilter])

  const loadDies = useCallback(async () => {
    try {
      const res = await api.get(`/api/v1/controller/dies?${companyFilter.replace('&', '')}`)
      setDies(res.data)
    } catch { /* */ }
  }, [companyFilter])

  const loadHourly = useCallback(async () => {
    try {
      const res = await api.get(`/api/v1/controller/hourly-rate-evolution?${companyFilter.replace('&', '')}`)
      setHourlyData(res.data)
    } catch { /* */ }
  }, [companyFilter])

  const loadBudget = useCallback(async () => {
    try {
      const res = await api.get(`/api/v1/controller/budget?fiscal_year=${fiscalYear}${companyFilter}`)
      setBudget(res.data)
    } catch { /* */ }
  }, [fiscalYear, companyFilter])

  const runWhatIf = useCallback(async () => {
    try {
      const cid = isGroup ? '20' : companyId
      const res = await api.post(`/api/v1/controller/what-if?company_id=${cid}&fiscal_year=${fiscalYear}`, {
        steel_price_change_pct: steelPct,
        price_change_pct: pricePct,
        scrap_change_pct: scrapPct,
        salary_change_pct: salaryPct,
        energy_change_pct: energyPct,
      })
      setWhatIfResults(res.data)
    } catch { /* */ }
  }, [isGroup, companyId, fiscalYear, steelPct, pricePct, scrapPct, salaryPct, energyPct])

  useEffect(() => {
    setLoading(true)
    Promise.all([loadSummary(), loadStaff(), loadDies(), loadHourly(), loadBudget()])
      .finally(() => setLoading(false))
  }, [loadSummary, loadStaff, loadDies, loadHourly, loadBudget])

  const gs = groupSummary

  return (
    <div className="space-y-4">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-2xl font-bold text-white flex items-center gap-2">
            <Shield className="w-6 h-6 text-[#c8a96e]" />
            {t('financialControllerDashboard.title')}
          </h1>
          <p className="text-sm text-slate-400">
            {t('financialControllerDashboard.subtitle')}
            {!isGroup && ` — ${companyNames[companyId] || companyId}`}
          </p>
        </div>
        <button
          onClick={() => {
            setLoading(true)
            Promise.all([loadSummary(), loadStaff(), loadDies(), loadHourly(), loadBudget()])
              .finally(() => setLoading(false))
          }}
          className="p-2 rounded bg-slate-700 hover:bg-slate-600 text-slate-300"
        >
          <RefreshCw className={clsx('w-4 h-4', loading && 'animate-spin')} />
        </button>
      </div>

      {/* Tabs */}
      <div className="flex gap-1 overflow-x-auto border-b border-slate-700 pb-1">
        {tabs.map(tabItem => (
          <button
            key={tabItem.key}
            onClick={() => setTab(tabItem.key)}
            className={clsx(
              'flex items-center gap-1 px-3 py-2 rounded-t text-sm whitespace-nowrap transition-colors',
              tab === tabItem.key
                ? 'bg-slate-700 text-[#c8a96e] border-b-2 border-[#c8a96e]'
                : 'text-slate-400 hover:text-slate-200 hover:bg-slate-800'
            )}
          >
            <tabItem.icon className="w-4 h-4" />
            {t(`financialControllerDashboard.tab_${tabItem.key}`)}
          </button>
        ))}
      </div>

      {/* ═══════════ TAB 1: CUADRO DE MANDO ═══════════ */}
      {tab === 'summary' && gs && (
        <div className="space-y-4">
          {/* KPI row */}
          <div className="grid grid-cols-2 md:grid-cols-4 lg:grid-cols-6 gap-3">
            <KpiCard title={t('financialControllerDashboard.employees')} value={`${gs.total_employees}`} subtitle={`${gs.direct_employees} ${t('financialControllerDashboard.direct')}`} icon={Users} />
            <KpiCard title={t('financialControllerDashboard.costeLaboral')} value={fmtEur(gs.total_labor_cost)} subtitle={t('financialControllerDashboard.salariesPlusSS')} icon={DollarSign} />
            <KpiCard title={t('financialControllerDashboard.severance')} value={fmtEur(gs.total_severance_provision)} subtitle={`${fmtEur(gs.avg_severance)}/${t('financialControllerDashboard.perPerson')}`} icon={Shield} color="text-amber-400" />
            <KpiCard title={t('financialControllerDashboard.costeTotal')} value={fmtEur(gs.grand_total_cost)} subtitle={t('financialControllerDashboard.laborPlusDep')} icon={Calculator} />
            <KpiCard title={t('financialControllerDashboard.invoiced')} value={fmtEur(gs.total_invoiced)} subtitle={`${gs.total_invoices} ${t('financialControllerDashboard.invoices')}`} icon={TrendingUp} color="text-green-400" />
            <KpiCard title={t('financialControllerDashboard.ebitdaEst')} value={fmtEur(gs.estimated_ebitda)} subtitle={gs.estimated_ebitda >= 0 ? t('financialControllerDashboard.positive') : t('financialControllerDashboard.negative')} icon={TrendingUp} trend={gs.estimated_ebitda >= 0 ? 'up' : 'down'} color={gs.estimated_ebitda >= 0 ? 'text-green-400' : 'text-red-400'} />
          </div>

          {/* Per-company table */}
          <div className="bg-slate-800 rounded-lg border border-slate-700 overflow-hidden">
            <div className="px-4 py-3 border-b border-slate-700">
              <h3 className="text-sm font-semibold text-[#c8a96e] uppercase">{t('financialControllerDashboard.breakdownByCompany')}</h3>
            </div>
            <div className="overflow-x-auto">
              <table className="w-full text-sm">
                <thead>
                  <tr className="border-b border-slate-700 text-slate-400">
                    <th className="text-left p-3">{t('financialControllerDashboard.company')}</th>
                    <th className="text-right p-3">{t('financialControllerDashboard.employees')}</th>
                    <th className="text-right p-3">{t('financialControllerDashboard.salaries')}</th>
                    <th className="text-right p-3">{t('financialControllerDashboard.socialSecurity')}</th>
                    <th className="text-right p-3">{t('financialControllerDashboard.severanceShort')}</th>
                    <th className="text-right p-3">{t('financialControllerDashboard.depreciation')}</th>
                    <th className="text-right p-3">{t('financialControllerDashboard.expenses')}</th>
                    <th className="text-right p-3 font-bold">{t('financialControllerDashboard.totalCost')}</th>
                    <th className="text-right p-3">{t('financialControllerDashboard.hourlyRate')}</th>
                  </tr>
                </thead>
                <tbody>
                  {summaries.map(s => (
                    <tr key={s.company_id} className="border-b border-slate-700/50 hover:bg-slate-700/30">
                      <td className="p-3">
                        <span className={clsx('inline-block w-2 h-2 rounded-full mr-2', companyColors[s.company_id])} />
                        <span className="text-white font-medium">{companyNames[s.company_id] || `ID ${s.company_id}`}</span>
                      </td>
                      <td className="text-right p-3 text-slate-300">{s.total_employees}</td>
                      <td className="text-right p-3 text-slate-300">{fmtEur(s.total_salaries)}</td>
                      <td className="text-right p-3 text-slate-300">{fmtEur(s.total_ss)}</td>
                      <td className="text-right p-3 text-amber-400">{fmtEur(s.total_severance_provision)}</td>
                      <td className="text-right p-3 text-slate-300">{fmtEur(s.total_depreciation)}</td>
                      <td className="text-right p-3 text-slate-300">{fmtEur(s.total_expenses)}</td>
                      <td className="text-right p-3 text-[#c8a96e] font-bold">{fmtEur(s.grand_total_cost)}</td>
                      <td className="text-right p-3 text-blue-400">{fmtEur(s.hourly_rate)}/h</td>
                    </tr>
                  ))}
                  {/* Group total row */}
                  <tr className="bg-slate-700/50 font-bold">
                    <td className="p-3 text-white">{t('financialControllerDashboard.groupTotal')}</td>
                    <td className="text-right p-3 text-white">{gs.total_employees}</td>
                    <td className="text-right p-3 text-white">{fmtEur(gs.total_salaries)}</td>
                    <td className="text-right p-3 text-white">{fmtEur(gs.total_ss)}</td>
                    <td className="text-right p-3 text-amber-400">{fmtEur(gs.total_severance_provision)}</td>
                    <td className="text-right p-3 text-white">{fmtEur(gs.total_depreciation)}</td>
                    <td className="text-right p-3 text-white">{fmtEur(gs.total_expenses)}</td>
                    <td className="text-right p-3 text-[#c8a96e]">{fmtEur(gs.grand_total_cost)}</td>
                    <td className="text-right p-3 text-blue-400">{fmtEur(gs.hourly_rate)}/h</td>
                  </tr>
                </tbody>
              </table>
            </div>
          </div>

          {/* Pie chart-style breakdown */}
          <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
            <div className="bg-slate-800 rounded-lg p-4 border border-slate-700">
              <h4 className="text-xs text-slate-400 uppercase mb-3">{t('financialControllerDashboard.costComposition')}</h4>
              {gs.grand_total_cost > 0 && (
                <div className="space-y-2">
                  {[
                    { label: t('financialControllerDashboard.salaries'), value: gs.total_salaries, color: 'bg-blue-500' },
                    { label: t('financialControllerDashboard.socialSecurityShort'), value: gs.total_ss, color: 'bg-indigo-500' },
                    { label: t('financialControllerDashboard.severanceShort'), value: gs.total_severance_provision, color: 'bg-amber-500' },
                    { label: t('financialControllerDashboard.deprecationShort'), value: gs.total_depreciation, color: 'bg-purple-500' },
                    { label: t('financialControllerDashboard.directExpenses'), value: gs.direct_expenses, color: 'bg-green-500' },
                    { label: t('financialControllerDashboard.indirectExpenses'), value: gs.indirect_expenses, color: 'bg-slate-500' },
                  ].map(item => {
                    const pct = (item.value / gs.grand_total_cost) * 100
                    return (
                      <div key={item.label}>
                        <div className="flex justify-between text-xs mb-1">
                          <span className="text-slate-300">{item.label}</span>
                          <span className="text-slate-400">{fmtEur(item.value)} ({pct.toFixed(1)}%)</span>
                        </div>
                        <div className="h-2 bg-slate-700 rounded-full overflow-hidden">
                          <div className={clsx('h-full rounded-full', item.color)} style={{ width: `${Math.min(pct, 100)}%` }} />
                        </div>
                      </div>
                    )
                  })}
                </div>
              )}
            </div>

            <div className="bg-slate-800 rounded-lg p-4 border border-slate-700">
              <h4 className="text-xs text-slate-400 uppercase mb-3">{t('financialControllerDashboard.severanceProvision')}</h4>
              <div className="text-3xl font-bold text-amber-400 mb-2">{fmtEur(gs.total_severance_provision)}</div>
              <p className="text-xs text-slate-400 mb-4">
                {t('financialControllerDashboard.severanceDescription')}
              </p>
              <div className="space-y-1 text-xs">
                <div className="flex justify-between text-slate-300">
                  <span>{t('financialControllerDashboard.avgPerEmployee')}</span>
                  <span className="text-amber-400">{fmtEur(gs.avg_severance)}</span>
                </div>
                <div className="flex justify-between text-slate-300">
                  <span>{t('financialControllerDashboard.percentOfLaborCost')}</span>
                  <span className="text-amber-400">{gs.total_labor_cost > 0 ? fmtPct(gs.total_severance_provision / gs.total_labor_cost * 100) : '-'}</span>
                </div>
                <div className="flex justify-between text-slate-300">
                  <span>{t('financialControllerDashboard.percentOfTotalCost')}</span>
                  <span className="text-amber-400">{gs.grand_total_cost > 0 ? fmtPct(gs.total_severance_provision / gs.grand_total_cost * 100) : '-'}</span>
                </div>
              </div>
            </div>

            <div className="bg-slate-800 rounded-lg p-4 border border-slate-700">
              <h4 className="text-xs text-slate-400 uppercase mb-3">{t('financialControllerDashboard.keyIndicators')}</h4>
              <div className="space-y-3">
                <div>
                  <div className="text-xs text-slate-400">{t('financialControllerDashboard.avgCostPerEmployee')}</div>
                  <div className="text-lg font-bold text-white">{fmtEur(gs.grand_total_cost / Math.max(gs.total_employees, 1))}</div>
                </div>
                <div>
                  <div className="text-xs text-slate-400">{t('financialControllerDashboard.directIndirectRatio')}</div>
                  <div className="text-lg font-bold text-white">{gs.direct_employees}/{gs.indirect_employees}</div>
                </div>
                <div>
                  <div className="text-xs text-slate-400">{t('financialControllerDashboard.avgHourlyRateGroup')}</div>
                  <div className="text-lg font-bold text-blue-400">{fmtEur(gs.hourly_rate)}/h</div>
                </div>
              </div>
            </div>
          </div>
        </div>
      )}

      {/* ═══════════ TAB 2: PERSONAL + INDEMNIZACION ═══════════ */}
      {tab === 'staff' && (
        <div className="space-y-4">
          {/* Summary cards */}
          <div className="grid grid-cols-2 md:grid-cols-4 gap-3">
            <KpiCard title={t('financialControllerDashboard.totalEmpleados')} value={`${staff.length}`} icon={Users} />
            <KpiCard title={t('financialControllerDashboard.costeLaboralTotal')} value={fmtEur(staff.reduce((s, r) => s + r.cost_salary_plus_ss, 0))} icon={DollarSign} />
            <KpiCard title={t('financialControllerDashboard.indemnizTotal')} value={fmtEur(staff.reduce((s, r) => s + r.severance_provision_eur, 0))} icon={Shield} color="text-amber-400" />
            <KpiCard title={t('financialControllerDashboard.costeRealTotal')} value={fmtEur(staff.reduce((s, r) => s + r.annual_total_real_cost, 0))} icon={Calculator} />
          </div>

          {/* Staff table */}
          <div className="bg-slate-800 rounded-lg border border-slate-700 overflow-hidden">
            <div className="px-4 py-3 border-b border-slate-700">
              <h3 className="text-sm font-semibold text-[#c8a96e] uppercase">{t('financialControllerDashboard.staffDetailWithSeverance')}</h3>
              <p className="text-xs text-slate-400 mt-1">{t('financialControllerDashboard.staffNote')}</p>
            </div>
            <div className="overflow-x-auto">
              <table className="w-full text-sm">
                <thead>
                  <tr className="border-b border-slate-700 text-slate-400 text-xs">
                    <th className="text-left p-3">{t('financialControllerDashboard.employee')}</th>
                    <th className="text-center p-3">{t('financialControllerDashboard.type')}</th>
                    <th className="text-right p-3">{t('financialControllerDashboard.grossSalary')}</th>
                    <th className="text-right p-3">SS ({t('financialControllerDashboard.socialSecurityPercent')})</th>
                    <th className="text-right p-3">{t('financialControllerDashboard.salaryPlusSS')}</th>
                    <th className="text-right p-3 text-amber-400">{t('financialControllerDashboard.daysPerYear')}</th>
                    <th className="text-right p-3 text-amber-400">{t('financialControllerDashboard.seniority')}</th>
                    <th className="text-right p-3 text-amber-400">{t('financialControllerDashboard.severanceShort')}</th>
                    <th className="text-right p-3 font-bold">{t('financialControllerDashboard.realCost')}</th>
                    <th className="text-right p-3">{t('financialControllerDashboard.monthly')}</th>
                    <th className="text-right p-3">% {t('financialControllerDashboard.sev')}</th>
                  </tr>
                </thead>
                <tbody>
                  {staff.map(s => (
                    <tr key={s.id} className="border-b border-slate-700/50 hover:bg-slate-700/30">
                      <td className="p-3">
                        <span className={clsx('inline-block w-2 h-2 rounded-full mr-2', companyColors[s.company_id])} />
                        <span className="text-white">{s.employee_name}</span>
                      </td>
                      <td className="text-center p-3">
                        <span className={clsx('px-2 py-0.5 rounded text-xs', s.is_direct ? 'bg-blue-900 text-blue-300' : 'bg-slate-700 text-slate-300')}>
                          {s.is_direct ? t('financialControllerDashboard.MOD') : t('financialControllerDashboard.MOI')}
                        </span>
                      </td>
                      <td className="text-right p-3 text-slate-300">{fmtEur(s.annual_gross_salary_eur)}</td>
                      <td className="text-right p-3 text-slate-300">{fmtEur(s.social_security_eur)}</td>
                      <td className="text-right p-3 text-slate-300">{fmtEur(s.cost_salary_plus_ss)}</td>
                      <td className="text-right p-3 text-amber-400 font-medium">{s.severance_days_per_year}d</td>
                      <td className="text-right p-3 text-amber-400">{s.seniority_years}a</td>
                      <td className="text-right p-3 text-amber-400 font-bold">{fmtEur(s.severance_provision_eur)}</td>
                      <td className="text-right p-3 text-[#c8a96e] font-bold">{fmtEur(s.annual_total_real_cost)}</td>
                      <td className="text-right p-3 text-slate-400">{fmtEur(s.monthly_total)}</td>
                      <td className="text-right p-3">
                        <span className={clsx('text-xs', s.severance_pct_of_cost > 5 ? 'text-red-400' : 'text-slate-400')}>
                          {fmtPct(s.severance_pct_of_cost)}
                        </span>
                      </td>
                    </tr>
                  ))}
                </tbody>
                <tfoot>
                  <tr className="bg-slate-700/50 font-bold text-white">
                    <td className="p-3" colSpan={2}>{t('financialControllerDashboard.total')} ({staff.length} {t('financialControllerDashboard.employees')})</td>
                    <td className="text-right p-3">{fmtEur(staff.reduce((s, r) => s + r.annual_gross_salary_eur, 0))}</td>
                    <td className="text-right p-3">{fmtEur(staff.reduce((s, r) => s + r.social_security_eur, 0))}</td>
                    <td className="text-right p-3">{fmtEur(staff.reduce((s, r) => s + r.cost_salary_plus_ss, 0))}</td>
                    <td className="text-right p-3" colSpan={2}></td>
                    <td className="text-right p-3 text-amber-400">{fmtEur(staff.reduce((s, r) => s + r.severance_provision_eur, 0))}</td>
                    <td className="text-right p-3 text-[#c8a96e]">{fmtEur(staff.reduce((s, r) => s + r.annual_total_real_cost, 0))}</td>
                    <td className="text-right p-3">{fmtEur(staff.reduce((s, r) => s + r.monthly_total, 0))}</td>
                    <td className="text-right p-3"></td>
                  </tr>
                </tfoot>
              </table>
            </div>
          </div>
        </div>
      )}

      {/* ═══════════ TAB 3: RENTABILIDAD TROQUEL ═══════════ */}
      {tab === 'dies' && (
        <div className="space-y-4">
          <div className="grid grid-cols-2 md:grid-cols-4 gap-3">
            <KpiCard title={t('financialControllerDashboard.dies')} value={`${dies.length}`} icon={Wrench} />
            <KpiCard title={t('financialControllerDashboard.costeIntTotal')} value={fmtEur(dies.reduce((s, r) => s + r.internal_cost_eur, 0))} icon={DollarSign} />
            <KpiCard title={t('financialControllerDashboard.totalHours')} value={fmtNum(dies.reduce((s, r) => s + r.total_hours, 0))} subtitle={t('financialControllerDashboard.accumulatedHours')} icon={Clock} />
            <KpiCard title={t('financialControllerDashboard.avgMargin')} value={fmtPct(dies.length > 0 ? dies.reduce((s, r) => s + r.margin_pct, 0) / dies.length : 0)} icon={TrendingUp} color="text-green-400" />
          </div>

          <div className="bg-slate-800 rounded-lg border border-slate-700 overflow-hidden">
            <div className="px-4 py-3 border-b border-slate-700">
              <h3 className="text-sm font-semibold text-[#c8a96e] uppercase">{t('financialControllerDashboard.profitabilityPerDie')}</h3>
            </div>
            <div className="overflow-x-auto">
              <table className="w-full text-sm">
                <thead>
                  <tr className="border-b border-slate-700 text-slate-400 text-xs">
                    <th className="text-left p-3">{t('financialControllerDashboard.die')}</th>
                    <th className="text-center p-3">{t('financialControllerDashboard.status')}</th>
                    <th className="text-right p-3">{t('financialControllerDashboard.strokes')}</th>
                    <th className="text-right p-3">{t('financialControllerDashboard.hours')}</th>
                    <th className="text-right p-3">{t('financialControllerDashboard.labor')}</th>
                    <th className="text-right p-3">{t('financialControllerDashboard.material')}</th>
                    <th className="text-right p-3">{t('financialControllerDashboard.costInt')}</th>
                    <th className="text-right p-3">{t('financialControllerDashboard.salesPrice')}</th>
                    <th className="text-right p-3">{t('financialControllerDashboard.margin')}</th>
                    <th className="text-right p-3">%</th>
                  </tr>
                </thead>
                <tbody>
                  {dies.map(d => (
                    <tr key={d.die_id} className="border-b border-slate-700/50 hover:bg-slate-700/30">
                      <td className="p-3 font-mono"><EntityLink type="die" id={d.die_id} label={d.die_number} /></td>
                      <td className="text-center p-3">
                        <span className={clsx('px-2 py-0.5 rounded text-xs',
                          d.status === 'active' ? 'bg-green-900 text-green-300' :
                          d.status === 'maintenance' ? 'bg-amber-900 text-amber-300' :
                          'bg-slate-700 text-slate-300'
                        )}>{t(`financialControllerDashboard.status_${d.status}`)}</span>
                      </td>
                      <td className="text-right p-3 text-slate-300">{fmtNum(d.current_strokes)}</td>
                      <td className="text-right p-3 text-slate-300">{d.total_hours > 0 ? d.total_hours.toFixed(1) : '-'}</td>
                      <td className="text-right p-3 text-slate-300">{fmtEur(d.labor_cost_eur)}</td>
                      <td className="text-right p-3 text-slate-300">{fmtEur(d.material_cost_eur)}</td>
                      <td className="text-right p-3 text-slate-300">{fmtEur(d.internal_cost_eur)}</td>
                      <td className="text-right p-3 text-green-400">{fmtEur(d.selling_price_eur)}</td>
                      <td className="text-right p-3 font-bold">
                        <span className={d.margin_eur >= 0 ? 'text-green-400' : 'text-red-400'}>{fmtEur(d.margin_eur)}</span>
                      </td>
                      <td className="text-right p-3">
                        <span className={d.margin_pct >= 15 ? 'text-green-400' : d.margin_pct >= 0 ? 'text-amber-400' : 'text-red-400'}>
                          {fmtPct(d.margin_pct)}
                        </span>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </div>
        </div>
      )}

      {/* ═══════════ TAB 4: TASA HORA ═══════════ */}
      {tab === 'hourly' && (
        <div className="space-y-4">
          <div className="grid grid-cols-1 md:grid-cols-3 gap-3">
            {hourlyData.map((h) => (
              <div key={`${h.company_id}-${h.fiscal_year}`} className="bg-slate-800 rounded-lg p-4 border border-slate-700">
                <div className="flex items-center gap-2 mb-3">
                  <span className={clsx('w-3 h-3 rounded-full', companyColors[h.company_id])} />
                  <span className="text-white font-medium">{companyNames[h.company_id] || `ID ${h.company_id}`}</span>
                  <span className="text-slate-400 text-xs">({h.fiscal_year})</span>
                </div>
                <div className="text-3xl font-bold text-blue-400 mb-3">{fmtEur(h.calculated_hourly_rate)}/h</div>
                <div className="space-y-2 text-xs">
                  <div className="flex justify-between text-slate-300">
                    <span>{t('financialControllerDashboard.workingDays')}</span>
                    <span>{h.working_days}</span>
                  </div>
                  <div className="flex justify-between text-slate-300">
                    <span>{t('financialControllerDashboard.hoursPerDay')}</span>
                    <span>{h.hours_per_day}h</span>
                  </div>
                  <div className="flex justify-between text-slate-300">
                    <span>{t('financialControllerDashboard.efficiencyFactor')}</span>
                    <span>{(h.efficiency_factor * 100).toFixed(0)}%</span>
                  </div>
                  <div className="flex justify-between text-slate-300">
                    <span>{t('financialControllerDashboard.directStaff')}</span>
                    <span>{h.total_direct_staff}</span>
                  </div>
                  <div className="flex justify-between text-slate-300">
                    <span>{t('financialControllerDashboard.indirectStaff')}</span>
                    <span>{h.total_indirect_staff}</span>
                  </div>
                  <div className="flex justify-between text-slate-300">
                    <span>{t('financialControllerDashboard.profitTarget')}</span>
                    <span className="text-green-400">{fmtEur(h.target_profit_eur)}</span>
                  </div>
                  <div className="border-t border-slate-700 pt-2 flex justify-between font-bold text-white">
                    <span>{t('financialControllerDashboard.billableHours')}</span>
                    <span>{(h.working_days * h.hours_per_day * h.efficiency_factor * h.total_direct_staff).toFixed(0)}h</span>
                  </div>
                </div>
              </div>
            ))}
          </div>
        </div>
      )}

      {/* ═══════════ TAB 5: BUDGET VS REAL ═══════════ */}
      {tab === 'budget' && (
        <div className="space-y-4">
          <div className="bg-slate-800 rounded-lg border border-slate-700 overflow-hidden">
            <div className="px-4 py-3 border-b border-slate-700">
              <h3 className="text-sm font-semibold text-[#c8a96e] uppercase">{t('financialControllerDashboard.costCentersExpenseHeader', { year: fiscalYear })}</h3>
            </div>
            <div className="overflow-x-auto">
              <table className="w-full text-sm">
                <thead>
                  <tr className="border-b border-slate-700 text-slate-400 text-xs">
                    <th className="text-left p-3">{t('financialControllerDashboard.code')}</th>
                    <th className="text-left p-3">{t('financialControllerDashboard.costCenter')}</th>
                    <th className="text-center p-3">{t('financialControllerDashboard.type')}</th>
                    <th className="text-right p-3">{t('financialControllerDashboard.actualExpense')}</th>
                  </tr>
                </thead>
                <tbody>
                  {budget.map(b => (
                    <tr key={b.cost_center_id} className="border-b border-slate-700/50 hover:bg-slate-700/30">
                      <td className="p-3 text-white font-mono">{b.center_code}</td>
                      <td className="p-3 text-slate-300">{b.center_name}</td>
                      <td className="text-center p-3">
                        <span className={clsx('px-2 py-0.5 rounded text-xs',
                          b.center_type === 'productive' ? 'bg-green-900 text-green-300' : 'bg-slate-700 text-slate-300'
                        )}>{t(`financialControllerDashboard.centerType_${b.center_type}`)}</span>
                      </td>
                      <td className="text-right p-3 text-slate-300">{fmtEur(b.actual_spent_eur)}</td>
                    </tr>
                  ))}
                  {budget.length === 0 && (
                    <tr><td colSpan={4} className="p-8 text-center text-slate-500">{t('financialControllerDashboard.noBudgetData')}</td></tr>
                  )}
                </tbody>
              </table>
            </div>
          </div>
        </div>
      )}

      {/* ═══════════ TAB 6: SIMULADOR WHAT-IF ═══════════ */}
      {tab === 'whatif' && (
        <div className="space-y-4">
          <div className="bg-slate-800 rounded-lg p-6 border border-slate-700">
            <h3 className="text-sm font-semibold text-[#c8a96e] uppercase mb-4">{t('financialControllerDashboard.whatIfScenario')}</h3>
            <p className="text-xs text-slate-400 mb-4">{t('financialControllerDashboard.whatIfDescription', { company: companyNames[isGroup ? '20' : companyId] || 'Paver' })}</p>

            <div className="grid grid-cols-1 md:grid-cols-5 gap-4 mb-6">
              {[
                { label: t('financialControllerDashboard.precioAcero'), value: steelPct, set: setSteelPct, emoji: '' },
                { label: t('financialControllerDashboard.precioVenta'), value: pricePct, set: setPricePct, emoji: '' },
                { label: t('financialControllerDashboard.scrap'), value: scrapPct, set: setScrapPct, emoji: '' },
                { label: t('financialControllerDashboard.salary'), value: salaryPct, set: setSalaryPct, emoji: '' },
                { label: t('financialControllerDashboard.energy'), value: energyPct, set: setEnergyPct, emoji: '' },
              ].map(item => (
                <div key={item.label}>
                  <label className="block text-xs text-slate-400 mb-1">{item.label} (%)</label>
                  <input
                    type="number"
                    value={item.value}
                    onChange={e => item.set(Number(e.target.value))}
                    className="w-full bg-slate-700 border border-slate-600 rounded px-3 py-2 text-white text-sm"
                    step={1}
                    min={-100}
                    max={100}
                  />
                </div>
              ))}
            </div>

            <button
              onClick={runWhatIf}
              className="px-6 py-2 bg-[#c8a96e] hover:bg-[#b89a5e] text-slate-900 rounded font-medium text-sm"
            >
              {t('financialControllerDashboard.simulateImpact')}
            </button>
          </div>

          {whatIfResults.length > 0 && (
            <div className="bg-slate-800 rounded-lg border border-slate-700 overflow-hidden">
              <div className="px-4 py-3 border-b border-slate-700">
                <h3 className="text-sm font-semibold text-[#c8a96e] uppercase">{t('financialControllerDashboard.simulationResults')}</h3>
              </div>
              <div className="overflow-x-auto">
                <table className="w-full text-sm">
                  <thead>
                    <tr className="border-b border-slate-700 text-slate-400 text-xs">
                      <th className="text-left p-3">{t('financialControllerDashboard.scenario')}</th>
                      <th className="text-right p-3">{t('financialControllerDashboard.currentValue')}</th>
                      <th className="text-right p-3">{t('financialControllerDashboard.projectedValue')}</th>
                      <th className="text-right p-3">{t('financialControllerDashboard.impactEUR')}</th>
                      <th className="text-right p-3">% {t('financialControllerDashboard.ofTotalCost')}</th>
                    </tr>
                  </thead>
                  <tbody>
                    {whatIfResults.map((r, i) => (
                      <tr key={i} className="border-b border-slate-700/50">
                        <td className="p-3 text-white font-medium">{r.scenario}</td>
                        <td className="text-right p-3 text-slate-300">{fmtEur(r.current_value)}</td>
                        <td className="text-right p-3 text-slate-300">{fmtEur(r.projected_value)}</td>
                        <td className="text-right p-3 font-bold">
                          <span className={r.impact_eur >= 0 ? 'text-red-400' : 'text-green-400'}>
                            {r.impact_eur >= 0 ? '+' : ''}{fmtEur(r.impact_eur)}
                          </span>
                        </td>
                        <td className="text-right p-3">
                          <span className={r.impact_pct >= 0 ? 'text-red-400' : 'text-green-400'}>
                            {r.impact_pct >= 0 ? '+' : ''}{fmtPct(r.impact_pct)}
                          </span>
                        </td>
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
