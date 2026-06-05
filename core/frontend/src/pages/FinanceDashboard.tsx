/**
 * FinanceDashboard - PaverBD (Sprint 2 - M-15)
 * Panel financiero para dirección.
 * KPI cards: coste total OTs mes, margen medio ofertas, costes produccion.
 * Tablas: OFs con coste est. vs real, ofertas ganadas/perdidas, proyectos externos.
 * Auto-refresh 60s. Dark theme #c8a96e. Responsive. Español.
 */
import { useState, useEffect, useCallback } from 'react'
import {
  DollarSign, TrendingUp, RefreshCw, BarChart3, Briefcase,
} from 'lucide-react'
import api from '../services/api'
import { useTranslation } from 'react-i18next'
import clsx from 'clsx'

/* ── Types ── */
interface FinanceKpi {
  total_cost_wos: number
  avg_margin_quotations: number
  production_costs: number
}

interface OfCostRow {
  id: number
  of_number?: string
  title?: string
  estimated_cost_eur: number
  actual_cost_eur: number
  status: string
}

interface QuotationRow {
  id: number
  quotation_number?: string
  title: string
  status: string
  total_amount?: number
  margin_pct?: number
  customer_name?: string
}

interface ProjectRow {
  id: number
  project_name: string
  client_name?: string
  budget_eur: number
  actual_cost_eur?: number
  status: string
}

/* ── Formato moneda ── */
function fmtEur(v: number | undefined | null): string {
  if (v == null) return '-'
  return new Intl.NumberFormat('es-ES', { style: 'currency', currency: 'EUR', maximumFractionDigits: 0 }).format(v)
}

function costVarianceColor(est: number, actual: number): string {
  if (est <= 0) return 'text-gray-500 dark:text-gray-400'
  const ratio = actual / est
  if (ratio <= 1.0) return 'text-green-400'
  if (ratio <= 1.15) return 'text-yellow-400'
  return 'text-red-400'
}

function costVarianceBg(est: number, actual: number): string {
  if (est <= 0) return ''
  const ratio = actual / est
  if (ratio <= 1.0) return 'bg-green-900/20'
  if (ratio <= 1.15) return 'bg-yellow-900/20'
  return 'bg-red-900/20'
}

function statusBadge(s: string): string {
  switch (s?.toLowerCase()) {
    case 'ganada': case 'won': return 'bg-green-600 text-white'
    case 'perdida': case 'lost': return 'bg-red-600 text-white'
    case 'enviada': case 'sent': return 'bg-blue-600 text-white'
    case 'borrador': case 'draft': return 'bg-gray-600 text-white'
    case 'activo': case 'active': case 'en_curso': return 'bg-blue-600 text-white'
    case 'completado': case 'completed': return 'bg-green-600 text-white'
    default: return 'bg-gray-600 text-white'
  }
}

export default function FinanceDashboard() {
  const { t } = useTranslation()
  const [kpi, setKpi] = useState<FinanceKpi>({ total_cost_wos: 0, avg_margin_quotations: 0, production_costs: 0 })
  const [ofCosts, setOfCosts] = useState<OfCostRow[]>([])
  const [quotations, setQuotations] = useState<QuotationRow[]>([])
  const [projects, setProjects] = useState<ProjectRow[]>([])
  const [lastRefresh, setLastRefresh] = useState(new Date())
  const [loading, setLoading] = useState(true)

  const fetchAll = useCallback(async () => {
    try {
      setLoading(true)
      const [dashRes, mfgRes, quotRes, projRes] = await Promise.allSettled([
        api.get('/production/dashboard'),
        api.get('/manufacturing-orders/', { params: { page_size: 30 } }),
        api.get('/commercial/quotations', { params: { page_size: 30 } }),
        api.get('/external-projects/', { params: { page_size: 20 } }),
      ])

      // KPIs
      if (dashRes.status === 'fulfilled') {
        const d = dashRes.value.data
        setKpi({
          total_cost_wos: d.total_cost_wos ?? d.production_costs ?? 0,
          avg_margin_quotations: d.avg_margin ?? 0,
          production_costs: d.production_costs ?? 0,
        })
      }

      // OFs con coste est. vs real
      if (mfgRes.status === 'fulfilled') {
        const raw = mfgRes.value.data
        const items: OfCostRow[] = (Array.isArray(raw) ? raw : (raw.items ?? []))
          .map((o: Record<string, unknown>) => ({
            id: o.id as number,
            of_number: (o.of_number ?? o.po_number) as string | undefined,
            title: (o.title ?? o.description) as string | undefined,
            estimated_cost_eur: (o.estimated_cost_eur ?? 0) as number,
            actual_cost_eur: (o.actual_cost_eur ?? o.real_cost_eur ?? 0) as number,
            status: (o.status ?? '') as string,
          }))
          .filter((o: OfCostRow) => o.estimated_cost_eur > 0 || o.actual_cost_eur > 0)
          .slice(0, 15)
        setOfCosts(items)
      }

      // Quotations ganadas/perdidas del mes
      if (quotRes.status === 'fulfilled') {
        const raw = quotRes.value.data
        const items: QuotationRow[] = (Array.isArray(raw) ? raw : (raw.items ?? []))
          .map((q: Record<string, unknown>) => ({
            id: q.id as number,
            quotation_number: (q.quotation_number ?? q.reference) as string | undefined,
            title: (q.title ?? '') as string,
            status: (q.status ?? '') as string,
            total_amount: (q.total_amount ?? q.amount) as number | undefined,
            margin_pct: (q.margin_pct ?? q.margin) as number | undefined,
            customer_name: (q.customer_name ?? q.client_name) as string | undefined,
          }))
          .slice(0, 15)
        setQuotations(items)
      }

      // Proyectos externos
      if (projRes.status === 'fulfilled') {
        const raw = projRes.value.data
        const items: ProjectRow[] = (Array.isArray(raw) ? raw : (raw.items ?? []))
          .map((p: Record<string, unknown>) => ({
            id: p.id as number,
            project_name: (p.project_name ?? p.title ?? '') as string,
            client_name: (p.client_name ?? p.customer_name) as string | undefined,
            budget_eur: (p.budget_eur ?? 0) as number,
            actual_cost_eur: (p.actual_cost_eur ?? p.total_cost_eur) as number | undefined,
            status: (p.status ?? '') as string,
          }))
          .slice(0, 10)
        setProjects(items)
      }

      setLastRefresh(new Date())
    } catch {
      // Silent
    } finally {
      setLoading(false)
    }
  }, [])

  useEffect(() => {
    fetchAll()
    const iv = setInterval(fetchAll, 60_000)
    return () => clearInterval(iv)
  }, [fetchAll])

  // Calcular margen medio de ofertas ganadas
  const wonQuots = quotations.filter(q => q.status === 'ganada' || q.status === 'won')
  const avgMargin = wonQuots.length > 0
    ? wonQuots.reduce((acc, q) => acc + (q.margin_pct ?? 0), 0) / wonQuots.length
    : kpi.avg_margin_quotations

  const kpiCards = [
    { label: t('financeDashboard.costeTotalOtsMes'), value: fmtEur(kpi.total_cost_wos), icon: DollarSign, color: 'text-blue-400', bg: 'bg-blue-900/30', border: 'border-blue-700/50' },
    { label: t('financeDashboard.margenMedioOfertas'), value: `${avgMargin.toFixed(1)}%`, icon: TrendingUp, color: 'text-green-400', bg: 'bg-green-900/30', border: 'border-green-700/50' },
    { label: t('financeDashboard.costesProduccion'), value: fmtEur(kpi.production_costs), icon: BarChart3, color: 'text-[#c8a96e]', bg: 'bg-[#c8a96e]/10', border: 'border-[#c8a96e]/30' },
  ]

  return (
    <div className="space-y-6">
      {/* ── Header ── */}
      <div className="flex items-center justify-between">
        <div className="flex items-center gap-3">
          <Briefcase className="text-[#c8a96e]" size={28} />
          <h1 className="text-2xl font-bold text-gray-100">{t('financeDashboard.title')}</h1>
        </div>
        <div className="flex items-center gap-3">
          <span className="text-xs text-gray-600 dark:text-gray-300">
            {t('financeDashboard.updated')}: {lastRefresh.toLocaleTimeString('es-ES', { hour: '2-digit', minute: '2-digit', second: '2-digit' })}
          </span>
          <button
            onClick={fetchAll}
            disabled={loading}
            className="p-2 rounded-lg bg-gray-800 hover:bg-gray-700 text-gray-500 dark:text-gray-400 hover:text-gray-200 transition-colors"
            aria-label={t('financeDashboard.refreshButton')}
          >
            <RefreshCw size={18} className={loading ? 'animate-spin' : ''} />
          </button>
        </div>
      </div>

      {/* ── KPI Cards ── */}
      <div className="grid grid-cols-1 sm:grid-cols-3 gap-4">
        {kpiCards.map(kc => {
          const Icon = kc.icon
          return (
            <div key={kc.label} className={clsx('rounded-2xl border p-5', kc.bg, kc.border)}>
              <div className="flex items-center justify-between mb-3">
                <span className="text-sm font-semibold text-gray-500 dark:text-gray-400">{kc.label}</span>
                <Icon size={22} className={kc.color} />
              </div>
              <p className={clsx('text-3xl font-bold', kc.color)}>{kc.value}</p>
            </div>
          )
        })}
      </div>

      {/* ── OFs: Coste estimado vs real ── */}
      <div className="bg-gray-800/50 rounded-2xl border border-gray-700/50 p-5">
        <h2 className="text-base font-semibold text-gray-300 mb-4">{t('financeDashboard.ofCostTitle')}</h2>
        {ofCosts.length === 0 ? (
          <p className="text-sm text-gray-600 dark:text-gray-300 text-center py-6">{t('financeDashboard.noCostData')}</p>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="text-gray-600 dark:text-gray-300 text-xs uppercase border-b border-gray-700">
                  <th className="py-2 text-left">{t('financeDashboard.wo')}</th>
                  <th className="py-2 text-left">{t('financeDashboard.description')}</th>
                  <th className="py-2 text-right">{t('financeDashboard.estimated')}</th>
                  <th className="py-2 text-right">{t('financeDashboard.actual')}</th>
                  <th className="py-2 text-right">{t('financeDashboard.difference')}</th>
                  <th className="py-2 text-center">{t('financeDashboard.status')}</th>
                </tr>
              </thead>
              <tbody>
                {ofCosts.map(of => {
                  const diff = of.actual_cost_eur - of.estimated_cost_eur
                  const diffPct = of.estimated_cost_eur > 0 ? (diff / of.estimated_cost_eur * 100) : 0
                  return (
                    <tr key={of.id} className={clsx('border-b border-gray-800/50', costVarianceBg(of.estimated_cost_eur, of.actual_cost_eur))}>
                      <td className="py-2 text-[#c8a96e] font-medium">{of.of_number ?? of.id}</td>
                      <td className="py-2 text-gray-300 truncate max-w-[200px]">{of.title ?? '-'}</td>
                      <td className="py-2 text-right text-gray-500 dark:text-gray-400">{fmtEur(of.estimated_cost_eur)}</td>
                      <td className={clsx('py-2 text-right font-medium', costVarianceColor(of.estimated_cost_eur, of.actual_cost_eur))}>
                        {fmtEur(of.actual_cost_eur)}
                      </td>
                      <td className="py-2 text-right">
                        <span className={clsx('text-xs font-medium', diff <= 0 ? 'text-green-400' : 'text-red-400')}>
                          {diff <= 0 ? '' : '+'}{fmtEur(diff)} ({diffPct >= 0 ? '+' : ''}{diffPct.toFixed(1)}%)
                        </span>
                      </td>
                      <td className="py-2 text-center">
                        <span className={clsx('px-2 py-0.5 rounded-full text-xs font-bold', statusBadge(of.status))}>
                          {of.status}
                        </span>
                      </td>
                    </tr>
                  )
                })}
              </tbody>
            </table>
          </div>
        )}
      </div>

      <div className="grid grid-cols-1 xl:grid-cols-2 gap-6">
        {/* ── Ofertas ganadas/perdidas del mes ── */}
        <div className="bg-gray-800/50 rounded-2xl border border-gray-700/50 p-5">
          <h2 className="text-base font-semibold text-gray-300 mb-4">{t('financeDashboard.quotationsTitle')}</h2>
          {quotations.length === 0 ? (
            <p className="text-sm text-gray-600 dark:text-gray-300 text-center py-6">{t('financeDashboard.noQuotations')}</p>
          ) : (
            <div className="overflow-x-auto">
              <table className="w-full text-sm">
                <thead>
                  <tr className="text-gray-600 dark:text-gray-300 text-xs uppercase border-b border-gray-700">
                    <th className="py-2 text-left">{t('financeDashboard.quotation')}</th>
                    <th className="py-2 text-left">{t('financeDashboard.customer')}</th>
                    <th className="py-2 text-right">{t('financeDashboard.amount')}</th>
                    <th className="py-2 text-right">{t('financeDashboard.margin')}</th>
                    <th className="py-2 text-center">{t('financeDashboard.status')}</th>
                  </tr>
                </thead>
                <tbody>
                  {quotations.map(q => (
                    <tr key={q.id} className="border-b border-gray-800/50 hover:bg-gray-800/30">
                      <td className="py-2 text-[#c8a96e] font-medium">{q.quotation_number ?? q.id}</td>
                      <td className="py-2 text-gray-300 truncate max-w-[150px]">{q.customer_name ?? q.title}</td>
                      <td className="py-2 text-right text-gray-500 dark:text-gray-400">{fmtEur(q.total_amount)}</td>
                      <td className="py-2 text-right">
                        {q.margin_pct != null ? (
                          <span className={clsx('font-medium', (q.margin_pct ?? 0) >= 20 ? 'text-green-400' : (q.margin_pct ?? 0) >= 10 ? 'text-yellow-400' : 'text-red-400')}>
                            {q.margin_pct?.toFixed(1)}%
                          </span>
                        ) : '-'}
                      </td>
                      <td className="py-2 text-center">
                        <span className={clsx('px-2 py-0.5 rounded-full text-xs font-bold', statusBadge(q.status))}>
                          {q.status}
                        </span>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </div>

        {/* ── Proyectos externos: presupuesto vs real ── */}
        <div className="bg-gray-800/50 rounded-2xl border border-gray-700/50 p-5">
          <h2 className="text-base font-semibold text-gray-300 mb-4">{t('financeDashboard.projectsTitle')}</h2>
          {projects.length === 0 ? (
            <p className="text-sm text-gray-600 dark:text-gray-300 text-center py-6">{t('financeDashboard.noProjects')}</p>
          ) : (
            <div className="overflow-x-auto">
              <table className="w-full text-sm">
                <thead>
                  <tr className="text-gray-600 dark:text-gray-300 text-xs uppercase border-b border-gray-700">
                    <th className="py-2 text-left">{t('financeDashboard.project')}</th>
                    <th className="py-2 text-left">{t('financeDashboard.customer')}</th>
                    <th className="py-2 text-right">{t('financeDashboard.budget')}</th>
                    <th className="py-2 text-right">{t('financeDashboard.actual')}</th>
                    <th className="py-2 text-center">{t('financeDashboard.status')}</th>
                  </tr>
                </thead>
                <tbody>
                  {projects.map(p => {
                    const over = (p.actual_cost_eur ?? 0) > p.budget_eur && p.budget_eur > 0
                    return (
                      <tr key={p.id} className={clsx('border-b border-gray-800/50', over ? 'bg-red-900/10' : 'hover:bg-gray-800/30')}>
                        <td className="py-2 text-[#c8a96e] font-medium truncate max-w-[150px]">{p.project_name}</td>
                        <td className="py-2 text-gray-300 truncate max-w-[120px]">{p.client_name ?? '-'}</td>
                        <td className="py-2 text-right text-gray-500 dark:text-gray-400">{fmtEur(p.budget_eur)}</td>
                        <td className={clsx('py-2 text-right font-medium', over ? 'text-red-400' : 'text-green-400')}>
                          {fmtEur(p.actual_cost_eur)}
                        </td>
                        <td className="py-2 text-center">
                          <span className={clsx('px-2 py-0.5 rounded-full text-xs font-bold', statusBadge(p.status))}>
                            {p.status}
                          </span>
                        </td>
                      </tr>
                    )
                  })}
                </tbody>
              </table>
            </div>
          )}
        </div>
      </div>
    </div>
  )
}
