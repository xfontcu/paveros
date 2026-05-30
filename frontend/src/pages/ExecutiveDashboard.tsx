/**
 * ExecutiveDashboard.tsx - PaverBD
 * Dashboard Ejecutivo Consolidado: OEE + Financiero + Calidad + Produccion + Personal + Alertas
 */
import { useState, useEffect } from 'react'
import { useTranslation } from 'react-i18next'
import {
  Activity, Factory, AlertTriangle, Users, Receipt, ShieldAlert,
  RefreshCw,
} from 'lucide-react'
import {
  BarChart, Bar, XAxis, YAxis, CartesianGrid, Tooltip, Legend,
  ResponsiveContainer,
} from 'recharts'
import { dashboard } from '../services/api'

type OeeSummary = {
  avg_oee: number
  avg_availability: number
  avg_performance: number
  avg_quality: number
  total_shifts: number
}

type OeeTrendPoint = {
  month: string
  avg_oee: number
  avg_availability: number
  avg_performance: number
  avg_quality: number
  shifts: number
}

type ProductionSummary = {
  active: number
  pending: number
  completed_7d: number
}

type QualitySummary = {
  open_ncs: number
  closed_30d: number
  new_30d: number
}

type FinanceSummary = {
  collected_30d: number
  pending_amount: number
  overdue_amount: number
  pending_invoices: number
}

type AlertItem = {
  id: string
  alert_type: string
  severity: string
  title: string
  description: string
  created_at: string
  status: string
}

type ExecutiveData = {
  oee: OeeSummary
  oee_trend: OeeTrendPoint[]
  production: ProductionSummary
  quality: QualitySummary
  finance: FinanceSummary
  active_staff: number
  alerts: {
    total: number
    items: AlertItem[]
  }
}

function formatEur(value: number): string {
  return new Intl.NumberFormat('es-ES', {
    style: 'currency',
    currency: 'EUR',
    minimumFractionDigits: 0,
    maximumFractionDigits: 0,
  }).format(value)
}

function formatMonthLabel(yyyyMM: string): string {
  const [year, month] = yyyyMM.split('-')
  const months = ['Ene', 'Feb', 'Mar', 'Abr', 'May', 'Jun', 'Jul', 'Ago', 'Sep', 'Oct', 'Nov', 'Dic']
  return `${months[parseInt(month, 10) - 1]} ${year.slice(2)}`
}

function getOeeColor(value: number): string {
  if (value >= 85) return '#22c55e'
  if (value >= 65) return '#c8a96e'
  return '#ef4444'
}

function SeverityBadge({ severity }: { severity: string }) {
  const colors: Record<string, string> = {
    critical: 'bg-red-600 text-white',
    high: 'bg-orange-500 text-white',
    medium: 'bg-yellow-500 text-black',
    low: 'bg-blue-500 text-white',
  }
  return (
    <span className={`px-2 py-0.5 rounded text-xs font-semibold ${colors[severity] || 'bg-gray-500 text-white'}`}>
      {severity}
    </span>
  )
}

export default function ExecutiveDashboard() {
  const { t } = useTranslation()
  const [data, setData] = useState<ExecutiveData | null>(null)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)

  const fetchData = async () => {
    setLoading(true)
    setError(null)
    try {
      const result = await dashboard.getExecutiveSummary()
      setData(result as ExecutiveData)
    } catch (err: unknown) {
      const message = err instanceof Error ? err.message : String(err)
      setError(message)
    } finally {
      setLoading(false)
    }
  }

  useEffect(() => {
    fetchData()
  }, [])

  if (loading) {
    return (
      <div className="flex items-center justify-center h-96">
        <div className="animate-spin h-10 w-10 border-4 border-[#c8a96e] border-t-transparent rounded-full" />
      </div>
    )
  }

  if (error || !data) {
    return (
      <div className="p-6 text-center">
        <p className="text-red-400">{error || t('executiveDashboard.errorLoading')}</p>
        <button onClick={fetchData} className="mt-4 px-4 py-2 bg-[#c8a96e] text-black rounded hover:bg-[#b8994e]">
          {t('executiveDashboard.retry')}
        </button>
      </div>
    )
  }

  const oeeValue = Number(data.oee.avg_oee) || 0

  const kpiCards = [
    {
      label: t('executiveDashboard.oeeAvg'),
      value: `${oeeValue.toFixed(1)}%`,
      icon: Activity,
      color: getOeeColor(oeeValue),
      sub: `${data.oee.total_shifts} ${t('executiveDashboard.shifts')}`,
    },
    {
      label: t('executiveDashboard.activeOrders'),
      value: data.production.active,
      icon: Factory,
      color: '#3b82f6',
      sub: `${data.production.pending} ${t('executiveDashboard.pending')}`,
    },
    {
      label: t('executiveDashboard.openNCs'),
      value: data.quality.open_ncs ?? 0,
      icon: ShieldAlert,
      color: (data.quality.open_ncs ?? 0) > 5 ? '#ef4444' : '#c8a96e',
      sub: `${data.quality.new_30d ?? 0} ${t('executiveDashboard.new30d')}`,
    },
    {
      label: t('executiveDashboard.collected30d'),
      value: formatEur(Number(data.finance.collected_30d) || 0),
      icon: Receipt,
      color: '#22c55e',
      sub: `${data.finance.pending_invoices ?? 0} ${t('executiveDashboard.pendingInvoices')}`,
    },
    {
      label: t('executiveDashboard.pendingCollection'),
      value: formatEur(Number(data.finance.pending_amount) || 0),
      icon: Receipt,
      color: Number(data.finance.overdue_amount) > 0 ? '#ef4444' : '#c8a96e',
      sub: Number(data.finance.overdue_amount) > 0
        ? `${formatEur(Number(data.finance.overdue_amount))} ${t('executiveDashboard.overdue')}`
        : t('executiveDashboard.noOverdue'),
    },
    {
      label: t('executiveDashboard.activeStaff'),
      value: data.active_staff,
      icon: Users,
      color: '#8b5cf6',
      sub: t('executiveDashboard.activeWorkers'),
    },
  ]

  const trendData = (data.oee_trend || []).map((p) => ({
    ...p,
    label: formatMonthLabel(p.month),
  }))

  return (
    <div className="min-h-screen bg-[#1a1a2e] p-6 space-y-6">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-2xl font-bold text-[#c8a96e]">
            {t('executiveDashboard.title')}
          </h1>
          <p className="text-gray-500 dark:text-gray-400 text-sm mt-1">
            {t('executiveDashboard.subtitle')}
          </p>
        </div>
        <button
          onClick={fetchData}
          className="flex items-center gap-2 px-4 py-2 bg-[#16213e] border border-[#c8a96e]/30 text-[#c8a96e] rounded-lg hover:bg-[#1a2744] transition-colors"
        >
          <RefreshCw className="w-4 h-4" />
          {t('executiveDashboard.refresh')}
        </button>
      </div>

      {/* KPI Cards */}
      <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 xl:grid-cols-6 gap-4">
        {kpiCards.map((kpi, idx) => (
          <div key={idx} className="bg-[#16213e] rounded-xl p-5 border border-gray-700/50 hover:border-[#c8a96e]/30 transition-colors">
            <div className="flex items-center justify-between mb-3">
              <kpi.icon className="w-6 h-6" style={{ color: kpi.color }} />
            </div>
            <div className="text-2xl font-bold text-white mb-1">{kpi.value}</div>
            <div className="text-xs text-gray-500 dark:text-gray-400 mb-2">{kpi.label}</div>
            <div className="text-xs text-gray-600 dark:text-gray-300">{kpi.sub}</div>
          </div>
        ))}
      </div>

      {/* OEE Trend Chart */}
      {trendData.length > 0 && (
        <div className="bg-[#16213e] rounded-xl p-6 border border-gray-700/50">
          <h2 className="text-lg font-semibold text-[#c8a96e] mb-4">
            {t('executiveDashboard.oeeTrend')}
          </h2>
          <ResponsiveContainer width="100%" height={300}>
            <BarChart data={trendData} margin={{ top: 5, right: 20, left: 0, bottom: 5 }}>
              <CartesianGrid strokeDasharray="3 3" stroke="#334155" />
              <XAxis dataKey="label" tick={{ fill: '#94a3b8', fontSize: 12 }} />
              <YAxis domain={[0, 100]} tick={{ fill: '#94a3b8', fontSize: 12 }} />
              <Tooltip
                contentStyle={{ backgroundColor: '#16213e', border: '1px solid #c8a96e', borderRadius: 8 }}
                labelStyle={{ color: '#c8a96e' }}
                itemStyle={{ color: '#e2e8f0' }}
              />
              <Legend wrapperStyle={{ color: '#94a3b8' }} />
              <Bar dataKey="avg_oee" name="OEE %" fill="#c8a96e" radius={[4, 4, 0, 0]} />
              <Bar dataKey="avg_availability" name={t('executiveDashboard.availability')} fill="#3b82f6" radius={[4, 4, 0, 0]} />
              <Bar dataKey="avg_performance" name={t('executiveDashboard.performance')} fill="#22c55e" radius={[4, 4, 0, 0]} />
              <Bar dataKey="avg_quality" name={t('executiveDashboard.qualityLabel')} fill="#8b5cf6" radius={[4, 4, 0, 0]} />
            </BarChart>
          </ResponsiveContainer>
        </div>
      )}

      {/* Sections Grid */}
      <div className="grid grid-cols-1 lg:grid-cols-2 xl:grid-cols-3 gap-6">
        {/* Produccion */}
        <div className="bg-[#16213e] rounded-xl p-6 border border-gray-700/50">
          <h3 className="text-lg font-semibold text-[#c8a96e] mb-4 flex items-center gap-2">
            <Factory className="w-5 h-5" />
            {t('executiveDashboard.productionSection')}
          </h3>
          <div className="space-y-3">
            <div className="flex justify-between items-center">
              <span className="text-gray-500 dark:text-gray-400">{t('executiveDashboard.activeOrders')}</span>
              <span className="text-white font-bold text-lg">{data.production.active}</span>
            </div>
            <div className="flex justify-between items-center">
              <span className="text-gray-500 dark:text-gray-400">{t('executiveDashboard.pendingOrders')}</span>
              <span className="text-yellow-400 font-bold text-lg">{data.production.pending}</span>
            </div>
            <div className="flex justify-between items-center">
              <span className="text-gray-500 dark:text-gray-400">{t('executiveDashboard.completed7d')}</span>
              <span className="text-green-400 font-bold text-lg">{data.production.completed_7d}</span>
            </div>
          </div>
        </div>

        {/* Calidad */}
        <div className="bg-[#16213e] rounded-xl p-6 border border-gray-700/50">
          <h3 className="text-lg font-semibold text-[#c8a96e] mb-4 flex items-center gap-2">
            <ShieldAlert className="w-5 h-5" />
            {t('executiveDashboard.qualitySection')}
          </h3>
          <div className="space-y-3">
            <div className="flex justify-between items-center">
              <span className="text-gray-500 dark:text-gray-400">{t('executiveDashboard.openNCs')}</span>
              <span className={`font-bold text-lg ${(data.quality.open_ncs ?? 0) > 5 ? 'text-red-400' : 'text-white'}`}>
                {data.quality.open_ncs ?? 0}
              </span>
            </div>
            <div className="flex justify-between items-center">
              <span className="text-gray-500 dark:text-gray-400">{t('executiveDashboard.closedNCs30d')}</span>
              <span className="text-green-400 font-bold text-lg">{data.quality.closed_30d ?? 0}</span>
            </div>
            <div className="flex justify-between items-center">
              <span className="text-gray-500 dark:text-gray-400">{t('executiveDashboard.newNCs30d')}</span>
              <span className="text-yellow-400 font-bold text-lg">{data.quality.new_30d ?? 0}</span>
            </div>
          </div>
        </div>

        {/* Financiero */}
        <div className="bg-[#16213e] rounded-xl p-6 border border-gray-700/50">
          <h3 className="text-lg font-semibold text-[#c8a96e] mb-4 flex items-center gap-2">
            <Receipt className="w-5 h-5" />
            {t('executiveDashboard.financeSection')}
          </h3>
          <div className="space-y-3">
            <div className="flex justify-between items-center">
              <span className="text-gray-500 dark:text-gray-400">{t('executiveDashboard.collected30d')}</span>
              <span className="text-green-400 font-bold">{formatEur(Number(data.finance.collected_30d) || 0)}</span>
            </div>
            <div className="flex justify-between items-center">
              <span className="text-gray-500 dark:text-gray-400">{t('executiveDashboard.pendingAmount')}</span>
              <span className="text-yellow-400 font-bold">{formatEur(Number(data.finance.pending_amount) || 0)}</span>
            </div>
            <div className="flex justify-between items-center">
              <span className="text-gray-500 dark:text-gray-400">{t('executiveDashboard.overdueAmount')}</span>
              <span className={`font-bold ${Number(data.finance.overdue_amount) > 0 ? 'text-red-400' : 'text-green-400'}`}>
                {formatEur(Number(data.finance.overdue_amount) || 0)}
              </span>
            </div>
            <div className="flex justify-between items-center">
              <span className="text-gray-500 dark:text-gray-400">{t('executiveDashboard.pendingInvoices')}</span>
              <span className="text-white font-bold">{data.finance.pending_invoices ?? 0}</span>
            </div>
          </div>
        </div>
      </div>

      {/* Alertas */}
      {data.alerts.total > 0 && (
        <div className="bg-[#16213e] rounded-xl p-6 border border-gray-700/50">
          <h3 className="text-lg font-semibold text-[#c8a96e] mb-4 flex items-center gap-2">
            <AlertTriangle className="w-5 h-5" />
            {t('executiveDashboard.alertsSection')} ({data.alerts.total})
          </h3>
          <div className="space-y-2">
            {data.alerts.items.map((alert) => (
              <div key={alert.id} className="flex items-center gap-3 bg-[#1a1a2e] rounded-lg px-4 py-3 border border-gray-700/30">
                <SeverityBadge severity={alert.severity} />
                <div className="flex-1 min-w-0">
                  <div className="text-sm text-white font-medium truncate">{alert.title}</div>
                  {alert.description && (
                    <div className="text-xs text-gray-500 dark:text-gray-400 truncate">{alert.description}</div>
                  )}
                </div>
                <div className="text-xs text-gray-600 dark:text-gray-300 shrink-0">
                  {new Date(alert.created_at).toLocaleDateString('es-ES')}
                </div>
              </div>
            ))}
          </div>
        </div>
      )}
    </div>
  )
}
