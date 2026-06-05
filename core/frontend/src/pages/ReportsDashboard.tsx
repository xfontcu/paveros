/**
 * ReportsDashboard -- PaverBD
 * Reports module: templates list, daily/weekly/monthly summaries, generate/download.
 * Endpoints: /reports/templates, /reports/daily-summary, /reports/weekly-summary,
 *            /reports/monthly-summary, /reports/generate/{template}/{entity_id}
 */
import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useQuery } from '@tanstack/react-query'
import { reportsApi } from '../services/api'
import {
  FileText, Calendar, CalendarDays, CalendarRange,
  Download, Loader2, TrendingUp, AlertTriangle,
  Wrench, ShoppingCart, Package, Clock
} from 'lucide-react'

type Tab = 'templates' | 'daily' | 'weekly' | 'monthly'

export default function ReportsDashboard() {
  const { t } = useTranslation()
  const [tab, setTab] = useState<Tab>('templates')
  const [generating, setGenerating] = useState<string | null>(null)

  const tabs: { key: Tab; label: string; icon: React.ReactNode }[] = [
    { key: 'templates', label: t('reportsDashboard.templates'), icon: <FileText size={16} /> },
    { key: 'daily', label: t('reportsDashboard.dailySummary'), icon: <Calendar size={16} /> },
    { key: 'weekly', label: t('reportsDashboard.weeklySummary'), icon: <CalendarDays size={16} /> },
    { key: 'monthly', label: t('reportsDashboard.monthlySummary'), icon: <CalendarRange size={16} /> },
  ]

  const templates = useQuery({
    queryKey: ['report-templates'],
    queryFn: () => reportsApi.templates(),
    enabled: tab === 'templates',
  })

  const daily = useQuery({
    queryKey: ['report-daily'],
    queryFn: () => reportsApi.dailySummary(),
    enabled: tab === 'daily',
  })

  const weekly = useQuery({
    queryKey: ['report-weekly'],
    queryFn: () => reportsApi.weeklySummary(),
    enabled: tab === 'weekly',
  })

  const monthly = useQuery({
    queryKey: ['report-monthly'],
    queryFn: () => reportsApi.monthlySummary(),
    enabled: tab === 'monthly',
  })

  const handleGenerate = async (templateId: string) => {
    const entityId = prompt(t('reportsDashboard.promptEntity', `Introduce el UUID de la entidad para generar "${templateId}"`))
    if (!entityId) return
    setGenerating(templateId)
    try {
      const blob = await reportsApi.generate(templateId, entityId)
      const url = window.URL.createObjectURL(blob)
      const a = document.createElement('a')
      a.href = url
      a.download = `${templateId}_${entityId.slice(0, 8)}.docx`
      a.click()
      window.URL.revokeObjectURL(url)
    } catch {
      alert(t('reportsDashboard.errorGenerating'))
    } finally {
      setGenerating(null)
    }
  }

  const formatNum = (v: unknown) => {
    const n = Number(v)
    if (isNaN(n)) return '0'
    return n.toLocaleString('es-ES')
  }

  const formatEur = (v: unknown) => {
    const n = Number(v)
    if (isNaN(n)) return '0.00'
    return n.toLocaleString('es-ES', { minimumFractionDigits: 2, maximumFractionDigits: 2 })
  }

  interface SummaryData {
    period?: string
    generated_at?: string
    production?: Record<string, unknown>
    quality?: Record<string, unknown>
    maintenance?: Record<string, unknown>
    commercial?: Record<string, unknown>
    stock?: Record<string, unknown>
  }
  const SummaryCards = ({ data }: { data: SummaryData | null }) => {
    if (!data) return null
    const { production, quality, maintenance, commercial, stock } = data
    return (
      <div className="space-y-4">
        <div className="flex items-center gap-2 text-xs text-gray-500 dark:text-gray-400">
          <Clock size={14} />
          <span>{data.period} | {t('reportsDashboard.generated')}: {String(data.generated_at ?? '').slice(0, 19)}</span>
        </div>

        {/* Production */}
        <div>
          <h3 className="text-sm font-semibold text-gray-300 mb-2 flex items-center gap-2"><TrendingUp size={14} /> {t('reportsDashboard.production')}</h3>
          <div className="grid grid-cols-2 md:grid-cols-4 gap-3">
            <KpiCard label={t('reportsDashboard.strokes')} value={formatNum(production?.total_strokes)} />
            <KpiCard label={t('reportsDashboard.goodPieces')} value={formatNum(production?.good_pieces)} color="text-green-400" />
            <KpiCard label={t('reportsDashboard.badPieces')} value={formatNum(production?.bad_pieces)} color="text-red-400" />
            <KpiCard label={t('reportsDashboard.avgOee')} value={`${Number(production?.oee_avg ?? 0).toFixed(1)}%`} color="text-[#c8a96e]" />
          </div>
        </div>

        {/* Quality */}
        <div>
          <h3 className="text-sm font-semibold text-gray-300 mb-2 flex items-center gap-2"><AlertTriangle size={14} /> {t('reportsDashboard.quality')}</h3>
          <div className="grid grid-cols-2 md:grid-cols-3 gap-3">
            <KpiCard label={t('reportsDashboard.ncOpen')} value={formatNum(quality?.nc_opened)} color="text-red-400" />
            <KpiCard label={t('reportsDashboard.ncClosed')} value={formatNum(quality?.nc_closed)} color="text-green-400" />
            <KpiCard label={t('reportsDashboard.qualityCost')} value={`${formatEur(quality?.cost_quality_eur)} EUR`} />
          </div>
        </div>

        {/* Maintenance */}
        <div>
          <h3 className="text-sm font-semibold text-gray-300 mb-2 flex items-center gap-2"><Wrench size={14} /> {t('reportsDashboard.maintenance')}</h3>
          <div className="grid grid-cols-2 md:grid-cols-3 gap-3">
            <KpiCard label={t('reportsDashboard.woOpen')} value={formatNum(maintenance?.wo_opened)} />
            <KpiCard label={t('reportsDashboard.woCompleted')} value={formatNum(maintenance?.wo_completed)} color="text-green-400" />
            <KpiCard label={t('reportsDashboard.avgTime')} value={String(maintenance?.avg_completion_hours ?? 0)} />
          </div>
        </div>

        {/* Commercial */}
        <div>
          <h3 className="text-sm font-semibold text-gray-300 mb-2 flex items-center gap-2"><ShoppingCart size={14} /> {t('reportsDashboard.commercial')}</h3>
          <div className="grid grid-cols-2 md:grid-cols-3 gap-3">
            <KpiCard label={t('reportsDashboard.ordersReceived')} value={formatNum(commercial?.orders_received)} />
            <KpiCard label={t('reportsDashboard.invoiced')} value={`${formatEur(commercial?.invoiced_eur)} EUR`} color="text-[#c8a96e]" />
            <KpiCard label={t('reportsDashboard.avgMargin')} value={`${Number(commercial?.margin_pct ?? 0).toFixed(1)}%`} />
          </div>
        </div>

        {/* Stock */}
        <div>
          <h3 className="text-sm font-semibold text-gray-300 mb-2 flex items-center gap-2"><Package size={14} /> {t('reportsDashboard.stock')}</h3>
          <div className="grid grid-cols-2 gap-3">
            <KpiCard label={t('reportsDashboard.belowMinimum')} value={formatNum(stock?.spare_parts_below_minimum)} color="text-yellow-400" />
            <KpiCard label={t('reportsDashboard.movements')} value={formatNum(stock?.movements_count)} />
          </div>
        </div>
      </div>
    )
  }

  return (
    <div className="space-y-4">
      {/* Header */}
      <div className="flex items-center gap-3">
        <FileText className="text-[#c8a96e]" size={28} />
        <div>
          <h1 className="text-2xl font-bold text-gray-100">{t('reportsDashboard.title')}</h1>
          <p className="text-sm text-gray-500 dark:text-gray-400">{t('reportsDashboard.subtitle')}</p>
        </div>
      </div>

      {/* Tabs */}
      <div className="flex flex-wrap gap-1 border-b border-gray-700/50">
        {tabs.map(tb => (
          <button key={tb.key} onClick={() => setTab(tb.key)}
            className={`flex items-center gap-1.5 px-4 py-2 text-sm font-medium rounded-t-lg transition-colors ${
              tab === tb.key
                ? 'bg-gray-800/50 text-[#c8a96e] border-b-2 border-[#c8a96e]'
                : 'text-gray-500 dark:text-gray-400 hover:text-gray-200'
            }`}>
            {tb.icon} {tb.label}
          </button>
        ))}
      </div>

      {/* ── Templates ── */}
      {tab === 'templates' && (
        <div className="space-y-3">
          {templates.isLoading && <div className="flex justify-center py-8"><Loader2 className="animate-spin text-gray-500 dark:text-gray-400" size={32} /></div>}
          {templates.data && !templates.data.docx_available && (
            <div className="bg-yellow-900/30 border border-yellow-700/50 text-yellow-300 rounded-lg p-3 text-sm">
              {t('reportsDashboard.pythonDocxNotInstalled')}
            </div>
          )}
          <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-3">
            {(templates.data?.templates ?? []).map((tmpl: Record<string, unknown>) => (
              <div key={String(tmpl.id)} className="bg-gray-800/50 border border-gray-700/50 rounded-lg p-4 flex flex-col gap-2">
                <div className="flex items-center gap-2">
                  <FileText size={18} className="text-[#c8a96e]" />
                  <h3 className="text-sm font-semibold text-gray-200">{String(tmpl.name ?? '')}</h3>
                </div>
                <p className="text-xs text-gray-500 dark:text-gray-400 flex-1">{String(tmpl.description ?? '')}</p>
                <div className="flex items-center justify-between mt-1">
                  <span className="text-[10px] uppercase bg-gray-700 text-gray-300 px-2 py-0.5 rounded">{String(tmpl.format ?? 'docx')}</span>
                  <button
                    onClick={() => handleGenerate(String(tmpl.id))}
                    disabled={generating === String(tmpl.id) || !templates.data?.docx_available}
                    className="flex items-center gap-1 text-xs text-[#c8a96e] hover:text-[#d4b87e] disabled:opacity-40"
                  >
                    {generating === String(tmpl.id) ? <Loader2 size={14} className="animate-spin" /> : <Download size={14} />}
                    {t('reportsDashboard.generate')}
                  </button>
                </div>
              </div>
            ))}
          </div>
        </div>
      )}

      {/* ── Daily ── */}
      {tab === 'daily' && (
        <>
          {daily.isLoading && <div className="flex justify-center py-8"><Loader2 className="animate-spin text-gray-500 dark:text-gray-400" size={32} /></div>}
          {daily.data && <SummaryCards data={daily.data} />}
        </>
      )}

      {/* ── Weekly ── */}
      {tab === 'weekly' && (
        <>
          {weekly.isLoading && <div className="flex justify-center py-8"><Loader2 className="animate-spin text-gray-500 dark:text-gray-400" size={32} /></div>}
          {weekly.data && <SummaryCards data={weekly.data} />}
        </>
      )}

      {/* ── Monthly ── */}
      {tab === 'monthly' && (
        <>
          {monthly.isLoading && <div className="flex justify-center py-8"><Loader2 className="animate-spin text-gray-500 dark:text-gray-400" size={32} /></div>}
          {monthly.data && <SummaryCards data={monthly.data} />}
        </>
      )}
    </div>
  )
}

function KpiCard({ label, value, color = 'text-gray-100' }: { label: string; value: string; color?: string }) {
  return (
    <div className="bg-gray-800/50 border border-gray-700/50 rounded-lg p-3">
      <p className="text-[10px] text-gray-500 dark:text-gray-400 uppercase tracking-wider">{label}</p>
      <p className={`text-lg font-bold ${color}`}>{value}</p>
    </div>
  )
}
