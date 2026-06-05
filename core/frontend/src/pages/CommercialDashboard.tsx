/**
 * CommercialDashboard - PaverBD Migration 106
 * Sales overview: pipeline funnel, revenue, open orders,
 * pending deliveries, unpaid invoices, top customers, profitability.
 */
import { useTranslation } from 'react-i18next'
import { useNavigate } from 'react-router-dom'
import { normalizeApiList } from '../utils/normalizeApiList'
import {
  TrendingUp, ShoppingCart, Truck, Receipt,
  AlertTriangle, Users, BarChart3, Target, DollarSign,
} from 'lucide-react'
import { StatsCard, Card } from '../components/ui'
import { PageHeader } from '../components/ui/PageHeader'
import SectionErrorBoundary from '../components/ui/SectionErrorBoundary'
import {
  useSalesPipeline, useClientOrders, useDeliveryNotesV2,
  useInvoicesV2, useClaims, useProfitabilityDashboard,
} from '../hooks/useApi'

function fmtEur(n: unknown): string {
  if (n == null) return '-'
  const v = Number(n)
  return isNaN(v) ? '-' : v.toLocaleString('es-ES', { style: 'currency', currency: 'EUR', maximumFractionDigits: 0 })
}

const pipelineColors: Record<string, string> = {
  nueva: 'bg-blue-500',
  en_estudio: 'bg-indigo-500',
  ofertada: 'bg-yellow-500',
  negociacion: 'bg-orange-500',
  adjudicada: 'bg-green-500',
  perdida: 'bg-red-400',
}

// pipelineLabels moved inside component to use t()

const severityColors: Record<string, string> = {
  info: 'bg-blue-100 text-blue-800',
  success: 'bg-green-100 text-green-800',
  danger: 'bg-red-100 text-red-800',
  warning: 'bg-yellow-100 text-yellow-800',
}

function InlineBadge({ label, variant }: { label: string; variant: string }) {
  return (
    <span className={`inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium ${severityColors[variant] || severityColors.info}`}>
      {label}
    </span>
  )
}

export default function CommercialDashboard() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const { data: pipeline, isLoading: loadingPipeline } = useSalesPipeline()
  const { data: orders } = useClientOrders()
  const { data: deliveries } = useDeliveryNotesV2()
  const { data: invoices } = useInvoicesV2()
  const { data: claims } = useClaims()
  const { data: profitability } = useProfitabilityDashboard()

  const pipelineLabels: Record<string, string> = {
    nueva: t('commercialDashboard.nueva'),
    en_estudio: t('commercialDashboard.enEstudio'),
    ofertada: t('commercialDashboard.ofertada'),
    negociacion: t('commercialDashboard.negociacion'),
    adjudicada: t('commercialDashboard.adjudicada'),
    perdida: t('commercialDashboard.perdida'),
  }

  const ordersArr = normalizeApiList(orders)
  const deliveriesArr = normalizeApiList(deliveries)
  const invoicesArr = normalizeApiList(invoices)
  const claimsArr = normalizeApiList(claims)
  const funnel = pipeline?.funnel || []
  const recent = pipeline?.recent || []
  const profSummary = profitability?.summary || {}
  const topCustomers = profitability?.top_customers || []

  const openOrders = ordersArr.filter((o: Record<string, unknown>) =>
    !['facturado', 'cancelado'].includes(o.status as string)
  ).length
  const pendingDeliveries = deliveriesArr.filter((d: Record<string, unknown>) =>
    d.status === 'preparado' || d.status === 'enviado'
  ).length
  const unpaidInvoices = invoicesArr.filter((i: Record<string, unknown>) =>
    i.status === 'enviada'
  ).length
  const openClaims = claimsArr.filter((c: Record<string, unknown>) =>
    c.status !== 'cerrada'
  ).length

  const totalPipelineCount = funnel.reduce((s: number, f: Record<string, unknown>) => s + Number(f.count_opp || 0), 0)

  return (
    <div className="space-y-6">
      <PageHeader
        backTo={null}
        title={t('commercial.title')}
      />

      {/* KPI Cards */}
      <SectionErrorBoundary fallbackTitle={t('commercialDashboard.errorLoadingKpis')}>
      <div className="grid grid-cols-2 md:grid-cols-3 lg:grid-cols-6 gap-4">
        <StatsCard label={t('commercial.opportunities')} value={totalPipelineCount}
          icon={<Target className="w-5 h-5" />} color="blue" />
        <StatsCard label={t('commercial.openOrders')} value={openOrders}
          icon={<ShoppingCart className="w-5 h-5" />} color="blue" />
        <StatsCard label={t('commercial.pendingDeliveries')} value={pendingDeliveries}
          icon={<Truck className="w-5 h-5" />} color="orange" />
        <StatsCard label={t('commercial.unpaidInvoices')} value={unpaidInvoices}
          icon={<Receipt className="w-5 h-5" />} color="red" />
        <StatsCard label={t('commercial.claims')} value={openClaims}
          icon={<AlertTriangle className="w-5 h-5" />} color="orange" />
        <StatsCard label={t('commercial.avgMargin')} value={`${Number(profSummary.avg_margin_pct || 0).toFixed(1)}%`}
          icon={<TrendingUp className="w-5 h-5" />} color="green" />
      </div>
      </SectionErrorBoundary>

      {/* Pipeline Funnel */}
      <SectionErrorBoundary fallbackTitle={t('commercialDashboard.errorLoadingSalesPipeline')}>
      <Card>
        <div className="p-4">
          <h2 className="text-lg font-semibold mb-4 flex items-center gap-2">
            <BarChart3 className="w-5 h-5 text-indigo-600" />
            {t('commercial.salesPipeline')}
          </h2>
          {loadingPipeline ? (
            <div className="text-gray-500 dark:text-gray-400 text-sm">{t('common.loading')}</div>
          ) : (
            <div className="space-y-3">
              {funnel.map((stage: Record<string, unknown>, i: number) => {
                const statusKey = stage.status as string
                const count = Number(stage.count_opp || 0)
                const value = Number(stage.total_value_eur || 0)
                const maxCount = Math.max(...funnel.map((f: Record<string, unknown>) => Number(f.count_opp || 0)), 1)
                const pct = (count / maxCount) * 100
                return (
                  <div key={i} className="flex items-center gap-4">
                    <div className="w-28 text-sm font-medium text-gray-700">
                      {pipelineLabels[statusKey] || statusKey}
                    </div>
                    <div className="flex-1 bg-gray-100 rounded-full h-8 relative overflow-hidden">
                      <div
                        className={`h-full rounded-full ${pipelineColors[statusKey] || 'bg-gray-400'} transition-all duration-500`}
                        style={{ width: `${Math.max(pct, 2)}%` }}
                      />
                      <span className="absolute inset-0 flex items-center justify-center text-xs font-bold text-gray-800">
                        {count} opp. - {fmtEur(value)}
                      </span>
                    </div>
                  </div>
                )
              })}
              {funnel.length === 0 && (
                <div className="text-gray-500 dark:text-gray-400 text-sm text-center py-4">{t('commercial.noOpportunities')}</div>
              )}
            </div>
          )}
        </div>
      </Card>
      </SectionErrorBoundary>

      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
        {/* Recent Opportunities */}
        <SectionErrorBoundary fallbackTitle={t('commercialDashboard.errorLoadingRecentOpp')}>
        <Card>
          <div className="p-4">
            <h2 className="text-lg font-semibold mb-3 flex items-center gap-2">
              <Target className="w-5 h-5 text-blue-600" />
              {t('commercial.recentOpportunities')}
            </h2>
            <div className="space-y-2 max-h-80 overflow-y-auto">
              {recent.map((opp: Record<string, unknown>, i: number) => (
                <div key={i}
                  className="flex items-center justify-between p-2 rounded hover:bg-gray-50 cursor-pointer border border-gray-100"
                  onClick={() => navigate(`/commercial/opportunities`)}
                >
                  <div>
                    <div className="font-medium text-sm">{String(opp.title || '')}</div>
                    <div className="text-xs text-gray-600 dark:text-gray-300">{String(opp.customer_name || '')}</div>
                  </div>
                  <div className="text-right">
                    <InlineBadge
                      label={pipelineLabels[opp.status as string] || String(opp.status || '')}
                      variant={opp.status === 'adjudicada' ? 'success' : opp.status === 'perdida' ? 'danger' : 'info'}
                    />
                    <div className="text-xs text-gray-600 dark:text-gray-300 mt-1">{fmtEur(opp.estimated_value_eur)}</div>
                  </div>
                </div>
              ))}
              {recent.length === 0 && (
                <div className="text-gray-500 dark:text-gray-400 text-sm text-center py-4">{t('commercial.noRecentOpportunities')}</div>
              )}
            </div>
          </div>
        </Card>
        </SectionErrorBoundary>

        {/* Top Customers by Revenue */}
        <SectionErrorBoundary fallbackTitle={t('commercialDashboard.errorLoadingTopCustomers')}>
        <Card>
          <div className="p-4">
            <h2 className="text-lg font-semibold mb-3 flex items-center gap-2">
              <Users className="w-5 h-5 text-green-600" />
              {t('commercial.topCustomers')}
            </h2>
            <div className="space-y-2 max-h-80 overflow-y-auto">
              {topCustomers.map((cust: Record<string, unknown>, i: number) => (
                <div key={i} className="flex items-center justify-between p-2 rounded border border-gray-100">
                  <div>
                    <div className="font-medium text-sm">{String(cust.customer_name || '')}</div>
                    <div className="text-xs text-gray-600 dark:text-gray-300">{String(cust.customer_code || '')} - {String(cust.order_count || 0)} {t('commercialDashboard.orders')}</div>
                  </div>
                  <div className="text-right">
                    <div className="text-sm font-semibold">{fmtEur(cust.total_revenue_eur)}</div>
                    <div className="text-xs text-gray-600 dark:text-gray-300">
                      {t('commercialDashboard.margin')}: {Number(cust.avg_margin_pct || 0).toFixed(1)}%
                      {Number(cust.claim_count || 0) > 0 && (
                        <span className="text-red-500 ml-1">({String(cust.claim_count)} {t('commercialDashboard.claims')})</span>
                      )}
                    </div>
                  </div>
                </div>
              ))}
              {topCustomers.length === 0 && (
                <div className="text-gray-500 dark:text-gray-400 text-sm text-center py-4">{t('commercial.noProfitabilityData')}</div>
              )}
            </div>
          </div>
        </Card>
        </SectionErrorBoundary>
      </div>

      {/* Profitability Summary */}
      <SectionErrorBoundary fallbackTitle={t('commercialDashboard.errorLoadingProfitability')}>
      <Card>
        <div className="p-4">
          <h2 className="text-lg font-semibold mb-3 flex items-center gap-2">
            <DollarSign className="w-5 h-5 text-green-600" />
            {t('commercial.profitabilitySummary')}
          </h2>
          <div className="grid grid-cols-2 md:grid-cols-5 gap-4">
            <div className="text-center p-3 bg-blue-50 rounded-lg">
              <div className="text-xs text-gray-600 dark:text-gray-300">{t('commercialDashboard.totalRevenue')}</div>
              <div className="text-lg font-bold text-blue-700">{fmtEur(profSummary.total_revenue)}</div>
            </div>
            <div className="text-center p-3 bg-red-50 rounded-lg">
              <div className="text-xs text-gray-600 dark:text-gray-300">{t('commercialDashboard.totalCosts')}</div>
              <div className="text-lg font-bold text-red-700">{fmtEur(profSummary.total_cost)}</div>
            </div>
            <div className="text-center p-3 bg-green-50 rounded-lg">
              <div className="text-xs text-gray-600 dark:text-gray-300">{t('commercialDashboard.totalMargin')}</div>
              <div className="text-lg font-bold text-green-700">{fmtEur(profSummary.total_margin)}</div>
            </div>
            <div className="text-center p-3 bg-indigo-50 rounded-lg">
              <div className="text-xs text-gray-600 dark:text-gray-300">{t('commercialDashboard.avgMargin')}</div>
              <div className="text-lg font-bold text-indigo-700">{Number(profSummary.avg_margin_pct || 0).toFixed(1)}%</div>
            </div>
            <div className="text-center p-3 bg-gray-50 rounded-lg">
              <div className="text-xs text-gray-600 dark:text-gray-300">{t('commercialDashboard.analysis')}</div>
              <div className="text-lg font-bold text-gray-700">{profSummary.total_analyses || 0}</div>
            </div>
          </div>
        </div>
      </Card>
      </SectionErrorBoundary>
    </div>
  )
}
