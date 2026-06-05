/**
 * GctDashboard - PaverBD (Migracion 022)
 * Motor GCT: Gestión de Costes de Taller
 * Precio hora por departamento, empresa y grupo.
 * Dark theme. Responsive. Espanol.
 */
import { useState, useEffect, useCallback } from 'react'
import { useNavigate } from 'react-router-dom'
import {
  DollarSign, Building2, Users, Wrench, TrendingUp,
  RefreshCw, Settings, BarChart3, Factory, Layers,
} from 'lucide-react'
import api from '../services/api'
import { useTranslation } from 'react-i18next'
import SectionErrorBoundary from '../components/ui/SectionErrorBoundary'
import clsx from 'clsx'

/* ── Types ── */
interface DeptRate {
  config_id: string
  department_id: string
  department_code: string
  department_name: string
  company_id: number
  company_name: string
  fiscal_year: number
  working_days: number
  hours_per_day: number
  efficiency_factor: number
  direct_staff_count: number
  indirect_staff_count: number
  profit_target_eur: number
  direct_staff_cost_eur: number
  direct_salaries_eur: number
  direct_ss_eur: number
  indirect_staff_cost_eur: number
  depreciation_eur: number
  asset_count: number
  direct_expenses_eur: number
  prorated_indirect_expenses_eur: number
  billable_hours: number
  total_cost_eur: number
  hourly_rate_eur: number
}

interface CompanyRate {
  company_id: number
  company_name: string
  fiscal_year: number
  department_count: number
  total_direct_staff_cost_eur: number
  total_indirect_staff_cost_eur: number
  total_depreciation_eur: number
  total_direct_expenses_eur: number
  total_indirect_expenses_eur: number
  total_profit_target_eur: number
  total_billable_hours: number
  total_cost_eur: number
  hourly_rate_eur: number
}

interface GroupRate {
  fiscal_year: number
  company_count: number
  total_department_count: number
  group_direct_staff_cost_eur: number
  group_indirect_staff_cost_eur: number
  group_depreciation_eur: number
  group_direct_expenses_eur: number
  group_indirect_expenses_eur: number
  group_profit_target_eur: number
  group_billable_hours: number
  group_total_cost_eur: number
  hourly_rate_eur: number
}

interface GctSummary {
  fiscal_year: number
  departments: DeptRate[]
  companies: CompanyRate[]
  group: GroupRate | null
}

/* ── Helpers ── */
function fmtEur(v: number | undefined | null): string {
  if (v == null) return '-'
  return new Intl.NumberFormat('es-ES', { style: 'currency', currency: 'EUR', maximumFractionDigits: 2 }).format(v)
}

function fmtNum(v: number | undefined | null, decimals = 1): string {
  if (v == null) return '-'
  return v.toLocaleString('es-ES', { maximumFractionDigits: decimals })
}

const COST_COLORS = {
  salarios: '#38bdf8',
  amortizacion: '#a78bfa',
  directos: '#4ade80',
  indirectos: '#fbbf24',
  beneficio: '#f97316',
}

/* ── Component ── */
export default function GctDashboard() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const [summary, setSummary] = useState<GctSummary | null>(null)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')
  const [year, setYear] = useState(2026)
  const [selectedDeptId, setSelectedDeptId] = useState<string | null>(null)

  const load = useCallback(async () => {
    setLoading(true)
    setError('')
    try {
      const { data } = await api.get('/gct/summary', { params: { fiscal_year: year } })
      setSummary(data)
      if (data.departments?.length > 0 && !selectedDeptId) {
        setSelectedDeptId(data.departments[0].department_id)
      }
    } catch {
      setError(t('gctDashboard.loadError'))
    } finally {
      setLoading(false)
    }
  }, [year, selectedDeptId, t])

  useEffect(() => { load() }, [load])

  const selectedDept = summary?.departments?.find(d => d.department_id === selectedDeptId) ?? null

  // Desglose para barra visual
  const breakdown = selectedDept ? [
    { label: t('gctDashboard.directSalaries'), value: selectedDept.direct_staff_cost_eur, color: COST_COLORS.salarios },
    { label: t('gctDashboard.depreciation'), value: selectedDept.depreciation_eur, color: COST_COLORS.amortizacion },
    { label: t('gctDashboard.directExpenses'), value: selectedDept.direct_expenses_eur, color: COST_COLORS.directos },
    { label: t('gctDashboard.indirectExpenses'), value: selectedDept.prorated_indirect_expenses_eur + selectedDept.indirect_staff_cost_eur, color: COST_COLORS.indirectos },
    { label: t('gctDashboard.profitTarget'), value: selectedDept.profit_target_eur, color: COST_COLORS.beneficio },
  ] : []

  const breakdownTotal = breakdown.reduce((s, b) => s + b.value, 0)

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4">
        <div>
          <h1 className="text-2xl font-bold text-white flex items-center gap-2">
            <DollarSign className="w-7 h-7 text-orange-400" />
            {t('gctDashboard.title')}
          </h1>
          <p className="text-sm text-gray-500 dark:text-gray-400 mt-1">
            {t('gctDashboard.subtitle')}
          </p>
        </div>
        <div className="flex items-center gap-3">
          <select
            value={year}
            onChange={e => setYear(Number(e.target.value))}
            className="bg-gray-800 border border-gray-600 text-white rounded-lg px-3 py-2 text-sm"
          >
            {[2024, 2025, 2026, 2027].map(y => (
              <option key={y} value={y}>{y}</option>
            ))}
          </select>
          <button onClick={load} className="p-2 rounded-lg bg-gray-800 hover:bg-gray-700 text-gray-300 transition-colors" aria-label={t('gctDashboard.refresh')}>
            <RefreshCw className={clsx('w-4 h-4', loading && 'animate-spin')} />
          </button>
          <button
            onClick={() => navigate('/gct/config')}
            className="flex items-center gap-2 px-4 py-2 bg-orange-600 hover:bg-orange-500 text-white rounded-lg text-sm font-medium transition-colors"
          >
            <Settings className="w-4 h-4" /> {t('gctDashboard.configure')}
          </button>
        </div>
      </div>

      {error && (
        <div className="bg-red-900/30 border border-red-700 text-red-300 px-4 py-3 rounded-lg text-sm">{error}</div>
      )}

      {!loading && summary && (
        <>
          {/* Selector departamento */}
          <div className="flex flex-wrap gap-2">
            {summary.departments.map(d => (
              <button
                key={d.department_id}
                onClick={() => setSelectedDeptId(d.department_id)}
                className={clsx(
                  'px-4 py-2 rounded-lg text-sm font-medium transition-all border',
                  selectedDeptId === d.department_id
                    ? 'bg-orange-600 border-orange-500 text-white'
                    : 'bg-gray-800 border-gray-700 text-gray-300 hover:bg-gray-700'
                )}
              >
                {d.company_name} — {d.department_name}
              </button>
            ))}
          </div>

          {/* KPI central + 4 cards */}
          {selectedDept && (
            <SectionErrorBoundary fallbackTitle="Error cargando KPIs del departamento">
            <div className="grid grid-cols-1 lg:grid-cols-5 gap-4">
              {/* KPI grande */}
              <div className="lg:col-span-1 bg-gradient-to-br from-gray-800 to-gray-900 border-2 border-orange-500 rounded-xl p-6 text-center flex flex-col justify-center">
                <p className="text-xs uppercase tracking-widest text-gray-500 dark:text-gray-400 mb-2">{t('gctDashboard.hourlyPrice')}</p>
                <p className="text-5xl font-black text-orange-400 leading-none">
                  {selectedDept.hourly_rate_eur?.toFixed(2) ?? '-'}
                </p>
                <p className="text-lg text-orange-300 mt-1">EUR/h</p>
                <p className="text-xs text-gray-600 dark:text-gray-300 mt-3">
                  {selectedDept.department_name} — {selectedDept.company_name}
                </p>
              </div>

              {/* 4 cards resumen */}
              <KpiCard
                icon={Users}
                title={t('gctDashboard.salariesAndSS')}
                value={fmtEur(selectedDept.direct_staff_cost_eur)}
                subtitle={`${selectedDept.direct_staff_count} ${t('gctDashboard.direct')}, ${selectedDept.indirect_staff_count} ${t('gctDashboard.indirect')}`}
                color="text-sky-400"
              />
              <KpiCard
                icon={Wrench}
                title={t('gctDashboard.machineryDepreciation')}
                value={fmtEur(selectedDept.depreciation_eur)}
                subtitle={`${selectedDept.asset_count} ${t('gctDashboard.assets')}`}
                color="text-purple-400"
              />
              <KpiCard
                icon={BarChart3}
                title={t('gctDashboard.directExpenses')}
                value={fmtEur(selectedDept.direct_expenses_eur)}
                subtitle={t('gctDashboard.directExpensesExample')}
                color="text-green-400"
              />
              <KpiCard
                icon={Layers}
                title={t('gctDashboard.indirectExpensesProrated')}
                value={fmtEur(selectedDept.prorated_indirect_expenses_eur + selectedDept.indirect_staff_cost_eur)}
                subtitle={t('gctDashboard.indirectExpensesExample')}
                color="text-yellow-400"
              />
            </div>
            </SectionErrorBoundary>
          )}

          {/* Barra de desglose visual */}
          {selectedDept && breakdownTotal > 0 && (
            <SectionErrorBoundary fallbackTitle="Error cargando desglose de costes">
            <div className="bg-gray-800/50 border border-gray-700 rounded-xl p-5">
              <h3 className="text-sm font-semibold text-gray-300 mb-3 uppercase tracking-wider">
                {t('gctDashboard.costBreakdown')} — {fmtEur(breakdownTotal)}
              </h3>
              <div className="flex rounded-lg overflow-hidden h-8 mb-3">
                {breakdown.map((b, i) => {
                  const pct = (b.value / breakdownTotal) * 100
                  if (pct < 0.5) return null
                  return (
                    <div
                      key={i}
                      style={{ width: `${pct}%`, backgroundColor: b.color }}
                      className="flex items-center justify-center text-xs font-bold text-black transition-all"
                      title={`${b.label}: ${fmtEur(b.value)} (${pct.toFixed(1)}%)`}
                    >
                      {pct > 8 ? `${pct.toFixed(0)}%` : ''}
                    </div>
                  )
                })}
              </div>
              <div className="flex flex-wrap gap-4 text-xs">
                {breakdown.map((b, i) => (
                  <div key={i} className="flex items-center gap-1.5">
                    <div className="w-3 h-3 rounded-sm" style={{ backgroundColor: b.color }} />
                    <span className="text-gray-500 dark:text-gray-400">{b.label}:</span>
                    <span className="text-white font-medium">{fmtEur(b.value)}</span>
                  </div>
                ))}
              </div>
            </div>
            </SectionErrorBoundary>
          )}

          {/* Parametros del departamento selecciónado */}
          {selectedDept && (
            <div className="bg-gray-800/50 border border-gray-700 rounded-xl p-5">
              <h3 className="text-sm font-semibold text-gray-300 mb-3 uppercase tracking-wider">
                {t('gctDashboard.calculationParameters')}
              </h3>
              <div className="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-6 gap-4 text-sm">
                <ParamCard label={t('gctDashboard.daysPerYear')} value={fmtNum(selectedDept.working_days)} />
                <ParamCard label={t('gctDashboard.hoursPerDay')} value={fmtNum(selectedDept.hours_per_day)} />
                <ParamCard label={t('gctDashboard.efficiency')} value={`${((selectedDept.efficiency_factor ?? 0) * 100).toFixed(0)}%`} />
                <ParamCard label={t('gctDashboard.directStaff')} value={String(selectedDept.direct_staff_count)} />
                <ParamCard label={t('gctDashboard.billableHours')} value={fmtNum(selectedDept.billable_hours)} />
                <ParamCard label={t('gctDashboard.profitTarget')} value={fmtEur(selectedDept.profit_target_eur)} />
              </div>
            </div>
          )}

          {/* Tabla comparativa */}
          <SectionErrorBoundary fallbackTitle="Error cargando tabla comparativa">
          <div className="bg-gray-800/50 border border-gray-700 rounded-xl overflow-hidden">
            <div className="px-5 py-3 border-b border-gray-700">
              <h3 className="text-sm font-semibold text-gray-300 uppercase tracking-wider flex items-center gap-2">
                <Factory className="w-4 h-4 text-orange-400" />
                {t('gctDashboard.comparativeTable')} — {t('gctDashboard.hourlyPrice')} {year}
              </h3>
            </div>
            <div className="overflow-x-auto">
              <table className="w-full text-sm">
                <thead>
                  <tr className="text-xs text-gray-500 dark:text-gray-400 uppercase border-b border-gray-700">
                    <th className="text-left px-4 py-3">{t('gctDashboard.departmentCompany')}</th>
                    <th className="text-right px-4 py-3">{t('gctDashboard.salaries')}</th>
                    <th className="text-right px-4 py-3">{t('gctDashboard.depreciation')}</th>
                    <th className="text-right px-4 py-3">{t('gctDashboard.directExp')}</th>
                    <th className="text-right px-4 py-3">{t('gctDashboard.indirectExp')}</th>
                    <th className="text-right px-4 py-3">{t('gctDashboard.profit')}</th>
                    <th className="text-right px-4 py-3">{t('gctDashboard.hours')}</th>
                    <th className="text-right px-4 py-3">{t('gctDashboard.total')}</th>
                    <th className="text-right px-4 py-3 text-orange-400 font-bold">EUR/h</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-gray-700/50">
                  {summary.departments.map(d => (
                    <tr
                      key={d.department_id}
                      className={clsx(
                        'hover:bg-gray-700/30 cursor-pointer transition-colors',
                        selectedDeptId === d.department_id && 'bg-orange-900/20'
                      )}
                      onClick={() => setSelectedDeptId(d.department_id)}
                    >
                      <td className="px-4 py-3">
                        <span className="text-gray-500 dark:text-gray-400 text-xs">{d.company_name}</span>
                        <span className="text-white ml-2 font-medium">{d.department_name}</span>
                      </td>
                      <td className="text-right px-4 py-3 text-sky-300 font-mono text-xs">{fmtEur(d.direct_staff_cost_eur)}</td>
                      <td className="text-right px-4 py-3 text-purple-300 font-mono text-xs">{fmtEur(d.depreciation_eur)}</td>
                      <td className="text-right px-4 py-3 text-green-300 font-mono text-xs">{fmtEur(d.direct_expenses_eur)}</td>
                      <td className="text-right px-4 py-3 text-yellow-300 font-mono text-xs">{fmtEur(d.prorated_indirect_expenses_eur)}</td>
                      <td className="text-right px-4 py-3 text-orange-300 font-mono text-xs">{fmtEur(d.profit_target_eur)}</td>
                      <td className="text-right px-4 py-3 text-gray-300 font-mono text-xs">{fmtNum(d.billable_hours)}</td>
                      <td className="text-right px-4 py-3 text-white font-mono text-xs font-medium">{fmtEur(d.total_cost_eur)}</td>
                      <td className="text-right px-4 py-3 text-orange-400 font-mono font-bold">{d.hourly_rate_eur?.toFixed(2)}</td>
                    </tr>
                  ))}

                  {/* Filas EMPRESA */}
                  {summary.companies.map(c => (
                    <tr key={`co-${c.company_id}`} className="bg-gray-700/20 border-t-2 border-gray-600">
                      <td className="px-4 py-3 font-bold text-white">
                        <Building2 className="w-4 h-4 inline mr-2 text-blue-400" />
                        {c.company_name} ({t('gctDashboard.company')})
                      </td>
                      <td className="text-right px-4 py-3 text-sky-200 font-mono text-xs font-bold">{fmtEur(c.total_direct_staff_cost_eur)}</td>
                      <td className="text-right px-4 py-3 text-purple-200 font-mono text-xs font-bold">{fmtEur(c.total_depreciation_eur)}</td>
                      <td className="text-right px-4 py-3 text-green-200 font-mono text-xs font-bold">{fmtEur(c.total_direct_expenses_eur)}</td>
                      <td className="text-right px-4 py-3 text-yellow-200 font-mono text-xs font-bold">{fmtEur(c.total_indirect_expenses_eur)}</td>
                      <td className="text-right px-4 py-3 text-orange-200 font-mono text-xs font-bold">{fmtEur(c.total_profit_target_eur)}</td>
                      <td className="text-right px-4 py-3 text-gray-200 font-mono text-xs font-bold">{fmtNum(c.total_billable_hours)}</td>
                      <td className="text-right px-4 py-3 text-white font-mono text-xs font-bold">{fmtEur(c.total_cost_eur)}</td>
                      <td className="text-right px-4 py-3 text-blue-400 font-mono font-bold text-base">{c.hourly_rate_eur?.toFixed(2)}</td>
                    </tr>
                  ))}

                  {/* Fila GRUPO */}
                  {summary.group && (
                    <tr className="bg-orange-900/20 border-t-2 border-orange-600">
                      <td className="px-4 py-3 font-bold text-orange-300 text-base">
                        <TrendingUp className="w-5 h-5 inline mr-2" />
                        {t('gctDashboard.paverGroup')} ({t('gctDashboard.consolidated')})
                      </td>
                      <td className="text-right px-4 py-3 text-sky-100 font-mono text-xs font-bold">{fmtEur(summary.group.group_direct_staff_cost_eur)}</td>
                      <td className="text-right px-4 py-3 text-purple-100 font-mono text-xs font-bold">{fmtEur(summary.group.group_depreciation_eur)}</td>
                      <td className="text-right px-4 py-3 text-green-100 font-mono text-xs font-bold">{fmtEur(summary.group.group_direct_expenses_eur)}</td>
                      <td className="text-right px-4 py-3 text-yellow-100 font-mono text-xs font-bold">{fmtEur(summary.group.group_indirect_expenses_eur)}</td>
                      <td className="text-right px-4 py-3 text-orange-100 font-mono text-xs font-bold">{fmtEur(summary.group.group_profit_target_eur)}</td>
                      <td className="text-right px-4 py-3 text-gray-100 font-mono text-xs font-bold">{fmtNum(summary.group.group_billable_hours)}</td>
                      <td className="text-right px-4 py-3 text-white font-mono text-xs font-bold">{fmtEur(summary.group.group_total_cost_eur)}</td>
                      <td className="text-right px-4 py-3 text-orange-400 font-mono font-black text-lg">{summary.group.hourly_rate_eur?.toFixed(2)}</td>
                    </tr>
                  )}
                </tbody>
              </table>
            </div>
          </div>
          </SectionErrorBoundary>
        </>
      )}

      {loading && (
        <div className="flex items-center justify-center py-20">
          <RefreshCw className="w-8 h-8 text-orange-400 animate-spin" />
        </div>
      )}
    </div>
  )
}

/* ── Sub-components ── */
function KpiCard({ icon: Icon, title, value, subtitle, color }: {
  icon: typeof DollarSign
  title: string
  value: string
  subtitle: string
  color: string
}) {
  return (
    <div className="bg-gray-800/50 border border-gray-700 rounded-xl p-4 hover:border-gray-600 transition-colors">
      <div className="flex items-center gap-2 mb-2">
        <Icon className={clsx('w-4 h-4', color)} />
        <span className="text-xs text-gray-500 dark:text-gray-400 uppercase tracking-wider">{title}</span>
      </div>
      <p className="text-xl font-bold text-white">{value}</p>
      <p className="text-xs text-gray-600 dark:text-gray-300 mt-1">{subtitle}</p>
    </div>
  )
}

function ParamCard({ label, value }: { label: string; value: string }) {
  return (
    <div className="bg-gray-900/50 rounded-lg p-3 text-center">
      <p className="text-xs text-gray-600 dark:text-gray-300 mb-1">{label}</p>
      <p className="text-base font-bold text-white">{value}</p>
    </div>
  )
}
