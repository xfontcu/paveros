/**
 * CostingDashboard - PaverBD (Migracion 014)
 * Motor Hermes: Cálculo transparente del precio hora taller.
 * Tasa hora central, desglose salarios+gastos, centros de coste, buscador troquel.
 * Dark theme #c8a96e. Responsive. Espanol.
 */
import { useState, useEffect, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import { useNavigate } from 'react-router-dom'
import {
  Calculator, DollarSign, RefreshCw, Search, Building2, Clock,
  TrendingUp, Users, Banknote, type LucideIcon,
} from 'lucide-react'
import api from '../services/api'
import clsx from 'clsx'

/* ── Types ── */
interface HourlyRate {
  company_id: number
  empresa: string
  fiscal_year: number
  total_salarios: number
  total_gastos: number
  coste_total: number
  horas_reales: number
  tasa_hora_eur: number
  tasa_hora_con_beneficio_eur: number
}

interface CostCenter {
  id: string
  code: string
  name: string
  cost_type: string
  department: string | null
  budget_annual_eur: number | null
  gasto_real: number
  is_productive: boolean
}

interface ProjectRow {
  order_number: string
  customer_name: string
  die_number: string | null
  precio_venta: number
  coste_total: number
  margen_eur: number
  margen_pct: number
  status: string
}

/* ── Helpers ── */
function fmtEur(v: number | undefined | null): string {
  if (v == null) return '-'
  return new Intl.NumberFormat('es-ES', { style: 'currency', currency: 'EUR', maximumFractionDigits: 2 }).format(v)
}

function fmtHours(h: number | null | undefined): string {
  if (h == null) return '-'
  return `${h.toFixed(1)}h`
}

function KpiCard({ label, value, icon: Icon, color, bg, border }: {
  label: string; value: string; icon: LucideIcon; color: string; bg: string; border: string
}) {
  return (
    <div className={clsx('rounded-2xl border p-5', bg, border)}>
      <div className="flex items-center justify-between mb-3">
        <span className="text-sm font-semibold text-gray-500 dark:text-gray-400">{label}</span>
        <Icon size={22} className={color} />
      </div>
      <p className={clsx('text-3xl font-bold', color)}>{value}</p>
    </div>
  )
}

export default function CostingDashboard() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const [hourly, setHourly] = useState<HourlyRate[]>([])
  const [centers, setCenters] = useState<CostCenter[]>([])
  const [topProjects, setTopProjects] = useState<ProjectRow[]>([])
  const [loading, setLoading] = useState(true)
  const [lastRefresh, setLastRefresh] = useState(new Date())
  const [dieSearch, setDieSearch] = useState('')

  const fetchAll = useCallback(async () => {
    try {
      setLoading(true)
      const res = await api.get('/costing/dashboard')
      const d = res.data
      setHourly(d.hourly_rates ?? [])
      setCenters(d.cost_centers ?? [])
      setTopProjects(d.top_projects ?? [])
      setLastRefresh(new Date())
    } catch {
      // silent
    } finally {
      setLoading(false)
    }
  }, [])

  useEffect(() => {
    fetchAll()
    const iv = setInterval(fetchAll, 60_000)
    return () => clearInterval(iv)
  }, [fetchAll])

  const rate = hourly[0]

  const handleDieSearch = () => {
    if (dieSearch.trim()) {
      navigate(`/costing/die/${dieSearch.trim()}`)
    }
  }

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex items-center justify-between flex-wrap gap-3">
        <div className="flex items-center gap-3">
          <Calculator className="text-[#c8a96e]" size={28} />
          <div>
            <h1 className="text-2xl font-bold text-gray-100">{t('costingDashboard.title')}</h1>
            <p className="text-xs text-gray-600 dark:text-gray-300">{t('costingDashboard.subtitle')}</p>
          </div>
        </div>
        <div className="flex items-center gap-3">
          <span className="text-xs text-gray-600 dark:text-gray-300">
            {lastRefresh.toLocaleTimeString('es-ES', { hour: '2-digit', minute: '2-digit' })}
          </span>
          <button onClick={fetchAll} disabled={loading}
            className="p-2 rounded-lg bg-gray-800 hover:bg-gray-700 text-gray-500 dark:text-gray-400 hover:text-gray-200 transition-colors" aria-label={t('costingDashboard.refreshLabel')}>
            <RefreshCw size={18} className={loading ? 'animate-spin' : ''} />
          </button>
        </div>
      </div>

      {/* Tasa hora central */}
      {rate && (
        <div className="bg-gradient-to-br from-[#c8a96e]/20 to-[#c8a96e]/5 rounded-2xl border border-[#c8a96e]/30 p-8 text-center">
          <p className="text-sm text-gray-500 dark:text-gray-400 mb-2">{t('costingDashboard.hourlyRateLabel')} {rate.fiscal_year}</p>
          <p className="text-6xl font-black text-[#c8a96e]">{fmtEur(rate.tasa_hora_eur)}</p>
          <p className="text-sm text-gray-600 dark:text-gray-300 mt-2">
            {t('costingDashboard.withProfitMargin')}: <span className="text-[#c8a96e] font-semibold">{fmtEur(rate.tasa_hora_con_beneficio_eur)}</span>
          </p>
          <p className="text-xs text-gray-600 mt-1">{rate.empresa}</p>
        </div>
      )}

      {/* Desglose KPIs */}
      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        <KpiCard label={t('costingDashboard.totalSalarios')} value={fmtEur(rate?.total_salarios)} icon={Users}
          color="text-blue-400" bg="bg-blue-900/30" border="border-blue-700/50" />
        <KpiCard label={t('costingDashboard.totalGastos')} value={fmtEur(rate?.total_gastos)} icon={Banknote}
          color="text-red-400" bg="bg-red-900/30" border="border-red-700/50" />
        <KpiCard label={t('costingDashboard.costeTotal')} value={fmtEur(rate?.coste_total)} icon={DollarSign}
          color="text-yellow-400" bg="bg-yellow-900/30" border="border-yellow-700/50" />
        <KpiCard label={t('costingDashboard.realHours')} value={fmtHours(rate?.horas_reales)} icon={Clock}
          color="text-green-400" bg="bg-green-900/30" border="border-green-700/50" />
      </div>

      {/* Buscador troquel */}
      <div className="bg-gray-800/50 rounded-2xl border border-gray-700/50 p-5">
        <h2 className="text-base font-semibold text-gray-300 mb-3">{t('costingDashboard.searchDieLabel')}</h2>
        <div className="flex gap-3">
          <div className="relative flex-1">
            <Search size={18} className="absolute left-3 top-1/2 -translate-y-1/2 text-gray-600 dark:text-gray-300" />
            <input
              type="text"
              value={dieSearch}
              onChange={e => setDieSearch(e.target.value)}
              onKeyDown={e => e.key === 'Enter' && handleDieSearch()}
              placeholder={t('costingDashboard.diePlaceholder')}
              className="w-full pl-10 pr-4 py-2.5 bg-gray-900 border border-gray-700 rounded-lg text-gray-200 placeholder-gray-600 focus:border-[#c8a96e] focus:outline-none"
            />
          </div>
          <button onClick={handleDieSearch}
            className="px-5 py-2.5 bg-[#c8a96e] hover:bg-[#b89a5e] text-gray-900 font-semibold rounded-lg transition-colors">
            {t('costingDashboard.viewCostButton')}
          </button>
        </div>
      </div>

      <div className="grid grid-cols-1 xl:grid-cols-2 gap-6">
        {/* Centros de coste */}
        <div className="bg-gray-800/50 rounded-2xl border border-gray-700/50 p-5">
          <div className="flex items-center gap-2 mb-4">
            <Building2 size={18} className="text-[#c8a96e]" />
            <h2 className="text-base font-semibold text-gray-300">{t('costingDashboard.costCenters')}</h2>
          </div>
          {centers.length === 0 ? (
            <p className="text-sm text-gray-600 dark:text-gray-300 text-center py-6">{t('costingDashboard.noCostCenters')}</p>
          ) : (
            <div className="overflow-x-auto">
              <table className="w-full text-sm">
                <thead>
                  <tr className="text-gray-600 dark:text-gray-300 text-xs uppercase border-b border-gray-700">
                    <th className="py-2 text-left">{t('costingDashboard.costCenterCode')}</th>
                    <th className="py-2 text-left">{t('costingDashboard.costCenterName')}</th>
                    <th className="py-2 text-right">{t('costingDashboard.costCenterBudget')}</th>
                    <th className="py-2 text-right">{t('costingDashboard.costCenterActual')}</th>
                    <th className="py-2 text-right">%</th>
                  </tr>
                </thead>
                <tbody>
                  {centers.map(cc => {
                    const pct = cc.budget_annual_eur && cc.budget_annual_eur > 0
                      ? (cc.gasto_real / cc.budget_annual_eur) * 100
                      : null
                    return (
                      <tr key={cc.code} className="border-b border-gray-800/50 hover:bg-gray-800/30">
                        <td className="py-2 text-[#c8a96e] font-mono text-xs">{cc.code}</td>
                        <td className="py-2 text-gray-300">{cc.name}</td>
                        <td className="py-2 text-right text-gray-500 dark:text-gray-400">{fmtEur(cc.budget_annual_eur)}</td>
                        <td className="py-2 text-right text-gray-300 font-medium">{fmtEur(cc.gasto_real)}</td>
                        <td className="py-2 text-right">
                          {pct != null ? (
                            <span className={clsx('text-xs font-medium',
                              pct <= 80 ? 'text-green-400' : pct <= 100 ? 'text-yellow-400' : 'text-red-400'
                            )}>
                              {pct.toFixed(0)}%
                            </span>
                          ) : '-'}
                        </td>
                      </tr>
                    )
                  })}
                </tbody>
              </table>
            </div>
          )}
        </div>

        {/* Top proyectos */}
        <div className="bg-gray-800/50 rounded-2xl border border-gray-700/50 p-5">
          <div className="flex items-center gap-2 mb-4">
            <TrendingUp size={18} className="text-green-400" />
            <h2 className="text-base font-semibold text-gray-300">{t('costingDashboard.topProjects')}</h2>
          </div>
          {topProjects.length === 0 ? (
            <p className="text-sm text-gray-600 dark:text-gray-300 text-center py-6">{t('costingDashboard.noProjectData')}</p>
          ) : (
            <div className="overflow-x-auto">
              <table className="w-full text-sm">
                <thead>
                  <tr className="text-gray-600 dark:text-gray-300 text-xs uppercase border-b border-gray-700">
                    <th className="py-2 text-left">{t('costingDashboard.projectOrder')}</th>
                    <th className="py-2 text-left">{t('costingDashboard.projectCustomer')}</th>
                    <th className="py-2 text-right">{t('costingDashboard.projectSales')}</th>
                    <th className="py-2 text-right">{t('costingDashboard.projectCost')}</th>
                    <th className="py-2 text-right">{t('costingDashboard.projectMargin')}</th>
                  </tr>
                </thead>
                <tbody>
                  {topProjects.map(p => (
                    <tr key={p.order_number} className="border-b border-gray-800/50 hover:bg-gray-800/30">
                      <td className="py-2 text-[#c8a96e] font-medium">{p.order_number}</td>
                      <td className="py-2 text-gray-300 truncate max-w-[120px]">{p.customer_name}</td>
                      <td className="py-2 text-right text-gray-500 dark:text-gray-400">{fmtEur(p.precio_venta)}</td>
                      <td className="py-2 text-right text-gray-500 dark:text-gray-400">{fmtEur(p.coste_total)}</td>
                      <td className="py-2 text-right">
                        <span className={clsx('font-semibold',
                          p.margen_pct >= 20 ? 'text-green-400' : p.margen_pct >= 10 ? 'text-yellow-400' : 'text-red-400'
                        )}>
                          {p.margen_pct?.toFixed(1)}%
                        </span>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </div>
      </div>
    </div>
  )
}
