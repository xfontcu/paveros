/**
 * QuotationList - PaverBD
 * Lista de ofertas comerciales con pipeline visual, filtros,
 * badges de estado, DNA score y páginación. Responsive.
 */
import { useState, useMemo } from 'react'
import { useTranslation } from 'react-i18next'
import { useNavigate } from 'react-router-dom'
import { normalizeApiList } from '../utils/normalizeApiList'
import { logger } from '../utils/logger'
import {
  Plus, Filter, Search, ChevronLeft, ChevronRight,
  FileText, TrendingUp, TrendingDown, Minus,
} from 'lucide-react'
import { PageHeader } from '../components/ui/PageHeader'
import { useQuotations, usePipeline } from '../hooks/useApi'
import { usePermissions } from '../hooks/usePermissions'
import { useAuth } from '../contexts/AuthContext'
import { extractItems } from '../services/api'
import clsx from 'clsx'

// ---- Types ----
interface Quotation {
  id: string
  quotation_number: string
  revisión: number
  status: string
  quotation_type: string
  part_description: string
  material_spec?: string
  annual_volume?: number
  estimated_cost_eur?: number
  selling_price_eur?: number
  margin_pct?: number
  quotation_date: string
  valid_until?: string
  dna_match_score?: number
  customer_name?: string
  customer_code?: string
  comercial?: string
  empresa?: string
  num_lineas?: number
  created_at: string
  [key: string]: unknown
}

// ---- Config (labels will be localized in component) ----
const statusConfigBase: Record<string, { bg: string; text: string }> = {
  borrador:        { bg: 'bg-gray-700',       text: 'text-gray-300' },
  enviada:         { bg: 'bg-blue-900/60',    text: 'text-blue-300' },
  en_negociacion:  { bg: 'bg-yellow-900/60',  text: 'text-yellow-300' },
  ganada:          { bg: 'bg-green-900/60',   text: 'text-green-300' },
  perdida:         { bg: 'bg-red-900/60',     text: 'text-red-300' },
  cancelada:       { bg: 'bg-gray-800',       text: 'text-gray-500' },
  expirada:        { bg: 'bg-orange-900/60',  text: 'text-orange-300' },
}

const allStatuses = Object.keys(statusConfigBase)
const allTypes: string[] = ['troquel_nuevo', 'modificación', 'reparacion', 'recambios', 'Producción_piezas', 'otro']
const PAGE_SIZE = 20

export default function QuotationList() {
  const { t } = useTranslation('quotationList')
  const navigate = useNavigate()
  const { canWrite } = usePermissions()
  const { user } = useAuth()

  // Localize status and type labels
  const statusConfig: Record<string, { label: string; bg: string; text: string }> = {
    borrador:        { label: t('borrador'),        bg: statusConfigBase.borrador.bg,       text: statusConfigBase.borrador.text },
    enviada:         { label: t('enviadaStatus'),         bg: statusConfigBase.enviada.bg,    text: statusConfigBase.enviada.text },
    en_negociacion:  { label: t('negociacion'),     bg: statusConfigBase.en_negociacion.bg,  text: statusConfigBase.en_negociacion.text },
    ganada:          { label: t('ganada'),          bg: statusConfigBase.ganada.bg,   text: statusConfigBase.ganada.text },
    perdida:         { label: t('perdida'),         bg: statusConfigBase.perdida.bg,     text: statusConfigBase.perdida.text },
    cancelada:       { label: t('cancelada'),       bg: statusConfigBase.cancelada.bg,       text: statusConfigBase.cancelada.text },
    expirada:        { label: t('expirada'),        bg: statusConfigBase.expirada.bg,  text: statusConfigBase.expirada.text },
  }

  const typeLabels: Record<string, string> = {
    troquel_nuevo: t('typeLabels.newDie'),
    modificación: t('typeLabels.modification'),
    reparacion: t('typeLabels.repair'),
    recambios: t('typeLabels.spareParts'),
    Producción_piezas: t('typeLabels.pieceProduction'),
    otro: t('typeLabels.other'),
  }

  // ---- Filters ----
  const [statusFilter, setStatusFilter] = useState('')
  const [typeFilter, setTypeFilter] = useState('')
  const [customerFilter, setCustomerFilter] = useState('')
  const [searchQuery, setSearchQuery] = useState('')
  const [page, setPage] = useState(1)
  const [viewMode, setViewMode] = useState<'pipeline' | 'table'>('table')

  // ---- API ----
  const filters: Record<string, unknown> = { page, page_size: PAGE_SIZE }
  if (statusFilter) filters.status = statusFilter
  if (typeFilter) filters.quotation_type = typeFilter
  if (searchQuery) filters.q = searchQuery

  const { data: rawData, isLoading } = useQuotations(filters)
  const { data: pipelineData } = usePipeline()

  const items = useMemo(() => {
    let list = extractItems<Quotation>(rawData)
    const currentCompanyId = user?.company_id
    // Defense in depth: filter deleted_at defensively
    const originalLength = list.length
    list = list.filter(p => !p.deleted_at && (!p.company_id || p.company_id === currentCompanyId))
    if (list.length < originalLength) {
      logger.warn(`[SECURITY] Backend devolvió ${originalLength - list.length} registros deleted en QuotationList`)
    }
    if (!customerFilter) return list
    const q = customerFilter.toLowerCase()
    return list.filter(p =>
      p.customer_name?.toLowerCase().includes(q) ||
      p.customer_code?.toLowerCase().includes(q)
    )
  }, [rawData, customerFilter])

  // Pipeline stats
  const pipelineStats = useMemo(() => {
    const all = normalizeApiList<Quotation>(pipelineData)
    return {
      total: all.length,
      borrador: all.filter(p => p.status === 'borrador').length,
      enviada: all.filter(p => p.status === 'enviada').length,
      en_negociacion: all.filter(p => p.status === 'en_negociacion').length,
      ganada: all.filter(p => p.status === 'ganada').length,
      perdida: all.filter(p => p.status === 'perdida').length,
      valor_pipeline: all
        .filter(p => !['ganada', 'perdida', 'cancelada', 'expirada'].includes(p.status))
        .reduce((sum, p) => sum + (Number(p.selling_price_eur) || 0), 0),
    }
  }, [pipelineData])

  const handleResetFilters = () => {
    setStatusFilter('')
    setTypeFilter('')
    setCustomerFilter('')
    setSearchQuery('')
    setPage(1)
  }

  const hasFilters = statusFilter || typeFilter || customerFilter || searchQuery

  return (
    <div className="space-y-6">
      {/* Header */}
      <PageHeader
        backTo={null}
        title={t('title')}
        badges={<span className="px-2.5 py-0.5 rounded-full bg-[#c8a96e]/10 text-[#c8a96e] text-sm font-semibold">{pipelineStats.total}</span>}
        actions={<div className="flex items-center gap-2">
          <div className="flex bg-gray-800 rounded-lg p-0.5">
            <button
              onClick={() => setViewMode('table')}
              className={clsx('px-3 py-1.5 rounded-md text-xs font-medium transition-colors',
                viewMode === 'table' ? 'bg-gray-700 text-[#c8a96e]' : 'text-gray-600 dark:text-gray-300 hover:text-gray-300')}
            >
              {t('tabla')}
            </button>
            <button
              onClick={() => setViewMode('pipeline')}
              className={clsx('px-3 py-1.5 rounded-md text-xs font-medium transition-colors',
                viewMode === 'pipeline' ? 'bg-gray-700 text-[#c8a96e]' : 'text-gray-600 dark:text-gray-300 hover:text-gray-300')}
            >
              {t('pipeline')}
            </button>
          </div>
          {canWrite('gmao') && (
            <button
              onClick={() => navigate('/quotations/new')}
              className="flex items-center gap-2 px-4 py-2.5 bg-[#c8a96e] text-gray-900 rounded-lg hover:bg-[#c8a96e]/90 transition-colors text-sm font-medium"
            >
              <Plus size={16} />
              {t('newQuotation')}
            </button>
          )}
        </div>}
      />

      {/* Pipeline cards */}
      <div className="grid grid-cols-2 lg:grid-cols-6 gap-3">
        <PipelineCard label={t('borrador')} count={pipelineStats.borrador} color="gray" />
        <PipelineCard label={t('enviadaStatus')} count={pipelineStats.enviada} color="blue" />
        <PipelineCard label={t('negociacion')} count={pipelineStats.en_negociacion} color="yellow" />
        <PipelineCard label={t('ganada')} count={pipelineStats.ganada} color="green" />
        <PipelineCard label={t('perdida')} count={pipelineStats.perdida} color="red" />
        <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-4">
          <p className="text-xs text-gray-600 dark:text-gray-300">{t('valorPipeline')}</p>
          <p className="text-lg font-bold text-[#c8a96e]">
            {pipelineStats.valor_pipeline.toLocaleString('es-ES', { minimumFractionDigits: 0 })} EUR
          </p>
        </div>
      </div>

      {/* Filter bar */}
      <div className="flex flex-col gap-3 bg-gray-800/50 p-4 rounded-xl border border-gray-700/50">
        <div className="flex items-center justify-between">
          <div className="flex items-center gap-2 text-gray-500 dark:text-gray-400">
            <Filter size={16} />
            <span className="text-sm font-medium">{t('filters')}</span>
          </div>
          {hasFilters && (
            <button onClick={handleResetFilters} className="text-xs text-[#c8a96e] hover:underline">
              {t('clearFilters')}
            </button>
          )}
        </div>
        <div className="flex flex-col sm:flex-row gap-3">
          <select
            value={statusFilter}
            onChange={e => { setStatusFilter(e.target.value); setPage(1) }}
            className="px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]"
          >
            <option value="">{t('todosLosEstados')}</option>
            {allStatuses.map(s => (
              <option key={s} value={s}>{statusConfig[s].label}</option>
            ))}
          </select>

          <select
            value={typeFilter}
            onChange={e => { setTypeFilter(e.target.value); setPage(1) }}
            className="px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]"
          >
            <option value="">{t('todosLosTipos')}</option>
            {allTypes.map(tp => (
              <option key={tp} value={tp}>{typeLabels[tp]}</option>
            ))}
          </select>

          <input
            type="text"
            value={customerFilter}
            onChange={e => { setCustomerFilter(e.target.value); setPage(1) }}
            placeholder={t('cliente')}
            className="px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]"
          />

          <div className="relative flex-1">
            <Search size={16} className="absolute left-3 top-1/2 -translate-y-1/2 text-gray-600 dark:text-gray-300" />
            <input
              type="text"
              value={searchQuery}
              onChange={e => { setSearchQuery(e.target.value); setPage(1) }}
              placeholder={t('buscarPorNumeroDescripcion')}
              className="w-full pl-9 pr-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]"
            />
          </div>
        </div>
      </div>

      {/* Content */}
      {viewMode === 'pipeline' ? (
        <PipelineView data={pipelineData} navigate={navigate} />
      ) : (
        <>
          {/* Table */}
          <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 overflow-hidden">
            {isLoading ? (
              <div className="flex items-center justify-center py-16">
                <svg className="animate-spin h-8 w-8 text-[#c8a96e]" viewBox="0 0 24 24">
                  <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" fill="none" />
                  <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8v4a4 4 0 00-4 4H4z" />
                </svg>
              </div>
            ) : items.length === 0 ? (
              <div className="flex flex-col items-center justify-center py-16 text-gray-600 dark:text-gray-300">
                <FileText size={40} className="mb-3 opacity-50" />
                <p className="text-sm">{t('noOffers')}</p>
              </div>
            ) : (
              <>
                {/* Desktop table */}
                <div className="hidden md:block overflow-x-auto">
                  <table className="w-full text-sm">
                    <thead>
                      <tr className="border-b border-gray-700/50 bg-gray-900/30">
                        <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('nOferta')}</th>
                        <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('cliente')}</th>
                        <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('tipoColumnTitle')}</th>
                        <th className="text-right px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('precioColumnTitle')}</th>
                        <th className="text-right px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('margen')}</th>
                        <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('estadoColumnTitle')}</th>
                        <th className="text-right px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('dna')}</th>
                        <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('fechaColumnTitle')}</th>
                      </tr>
                    </thead>
                    <tbody>
                      {items.map(q => {
                        const stCfg = statusConfig[q.status] || statusConfig.borrador
                        return (
                          <tr
                            key={q.id}
                            onClick={() => navigate(`/quotations/${q.id}`)}
                            className="border-b border-gray-700/30 hover:bg-gray-700/20 transition-colors cursor-pointer"
                          >
                            <td className="px-4 py-3 font-mono font-semibold text-gray-200">{q.quotation_number}</td>
                            <td className="px-4 py-3 text-gray-300">{q.customer_name || '-'}</td>
                            <td className="px-4 py-3 text-gray-500 dark:text-gray-400 text-xs">{typeLabels[q.quotation_type] || q.quotation_type}</td>
                            <td className="px-4 py-3 text-right font-mono text-gray-200">
                              {q.selling_price_eur ? `${Number(q.selling_price_eur).toLocaleString('es-ES', { minimumFractionDigits: 0 })}` : '-'}
                            </td>
                            <td className="px-4 py-3 text-right">
                              <MarginBadge pct={q.margin_pct} />
                            </td>
                            <td className="px-4 py-3">
                              <span className={clsx('inline-flex px-2.5 py-1 rounded-full text-xs font-medium', stCfg.bg, stCfg.text)}>
                                {stCfg.label}
                              </span>
                            </td>
                            <td className="px-4 py-3 text-right">
                              <DnaScoreBadge score={q.dna_match_score} />
                            </td>
                            <td className="px-4 py-3 text-gray-500 dark:text-gray-400 text-xs">
                              {q.quotation_date ? new Date(q.quotation_date).toLocaleDateString('es-ES') : '-'}
                            </td>
                          </tr>
                        )
                      })}
                    </tbody>
                  </table>
                </div>

                {/* Mobile cards */}
                <div className="md:hidden divide-y divide-gray-700/30">
                  {items.map(q => {
                    const stCfg = statusConfig[q.status] || statusConfig.borrador
                    return (
                      <div
                        key={q.id}
                        onClick={() => navigate(`/quotations/${q.id}`)}
                        className="p-4 cursor-pointer active:bg-gray-700/20"
                      >
                        <div className="flex items-center justify-between mb-2">
                          <span className="font-mono font-semibold text-gray-200">{q.quotation_number}</span>
                          <span className={clsx('inline-flex px-2.5 py-1 rounded-full text-xs font-medium', stCfg.bg, stCfg.text)}>
                            {stCfg.label}
                          </span>
                        </div>
                        <p className="text-sm text-gray-300 mb-1">{q.customer_name || '-'}</p>
                        <div className="grid grid-cols-3 gap-1 text-xs text-gray-600 dark:text-gray-300">
                          <span>{t('precioColumnTitle')}: <span className="font-mono text-gray-500 dark:text-gray-400">{q.selling_price_eur ? Number(q.selling_price_eur).toLocaleString('es-ES') : '-'}</span></span>
                          <span>{t('margen')}: <MarginBadge pct={q.margin_pct} /></span>
                          <span>{t('dna')}: <DnaScoreBadge score={q.dna_match_score} /></span>
                        </div>
                      </div>
                    )
                  })}
                </div>
              </>
            )}
          </div>

          {/* Págination */}
          <div className="flex items-center justify-center gap-3">
            <button
              onClick={() => setPage(p => Math.max(1, p - 1))}
              disabled={page <= 1}
              className="flex items-center gap-1 px-3 py-1.5 text-sm text-gray-500 dark:text-gray-400 hover:bg-gray-700/50 rounded-lg transition-colors disabled:opacity-40 disabled:cursor-not-allowed"
            >
              <ChevronLeft size={16} />
              {t('anterior')}
            </button>
            <span className="px-3 py-1.5 text-sm text-gray-500 dark:text-gray-400 font-medium">{t('pageLabel')} {page}</span>
            <button
              onClick={() => setPage(p => p + 1)}
              disabled={items.length < PAGE_SIZE}
              className="flex items-center gap-1 px-3 py-1.5 text-sm text-gray-500 dark:text-gray-400 hover:bg-gray-700/50 rounded-lg transition-colors disabled:opacity-40 disabled:cursor-not-allowed"
            >
              {t('siguiente')}
              <ChevronRight size={16} />
            </button>
          </div>
        </>
      )}
    </div>
  )
}

// ---- Sub-components ----
function PipelineCard({ label, count, color }: { label: string; count: number; color: string }) {
  const colorMap: Record<string, string> = {
    gray: 'bg-gray-700/30 text-gray-400',
    blue: 'bg-blue-900/30 text-blue-400',
    yellow: 'bg-yellow-900/30 text-yellow-400',
    green: 'bg-green-900/30 text-green-400',
    red: 'bg-red-900/30 text-red-400',
  }
  return (
    <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-4">
      <p className="text-xs text-gray-600 dark:text-gray-300">{label}</p>
      <p className={clsx('text-2xl font-bold', colorMap[color]?.split(' ')[1] || 'text-gray-200')}>
        {count}
      </p>
    </div>
  )
}

function MarginBadge({ pct }: { pct?: number | null }) {
  if (pct == null) return <span className="text-xs text-gray-600">-</span>
  const num = Number(pct)
  const Icon = num > 0 ? TrendingUp : num < 0 ? TrendingDown : Minus
  const cls = num >= 25 ? 'text-green-400' : num >= 10 ? 'text-yellow-400' : num >= 0 ? 'text-orange-400' : 'text-red-400'
  return (
    <span className={clsx('inline-flex items-center gap-0.5 text-xs font-semibold', cls)}>
      <Icon size={10} />
      {num.toFixed(1)}%
    </span>
  )
}

function DnaScoreBadge({ score }: { score?: number | null }) {
  if (score == null) return <span className="text-xs text-gray-600">-</span>
  const num = Number(score)
  const cls = num >= 70 ? 'text-green-400' : num >= 40 ? 'text-yellow-400' : 'text-orange-400'
  return <span className={clsx('text-xs font-semibold font-mono', cls)}>{num.toFixed(0)}%</span>
}

function PipelineView({ data, navigate }: { data: unknown; navigate: (path: string) => void }) {
  const { t } = useTranslation('quotationList')
  const all = normalizeApiList<Quotation>(data)

  const columns: { key: string; label: string; color: string }[] = [
    { key: 'borrador', label: t('borrador'), color: 'border-gray-600' },
    { key: 'enviada', label: t('enviadaStatus'), color: 'border-blue-500' },
    { key: 'en_negociacion', label: t('negociacion'), color: 'border-yellow-500' },
    { key: 'ganada', label: t('ganada'), color: 'border-green-500' },
    { key: 'perdida', label: t('perdida'), color: 'border-red-500' },
  ]

  return (
    <div className="grid grid-cols-1 md:grid-cols-5 gap-4">
      {columns.map(col => {
        const colItems = all.filter(q => q.status === col.key)
        return (
          <div key={col.key} className="space-y-2">
            <div className={clsx('border-t-2 px-3 py-2 rounded-t-lg bg-gray-800/50', col.color)}>
              <div className="flex items-center justify-between">
                <span className="text-sm font-semibold text-gray-300">{col.label}</span>
                <span className="text-xs text-gray-600 dark:text-gray-300">{colItems.length}</span>
              </div>
            </div>
            <div className="space-y-2 min-h-[100px]">
              {colItems.map(q => (
                <div
                  key={q.quotation_number}
                  onClick={() => {
                    const item = all.find(x => x.quotation_number === q.quotation_number)
                    if (item?.id) navigate(`/quotations/${item.id}`)
                  }}
                  className="bg-gray-800/70 border border-gray-700/50 rounded-lg p-3 cursor-pointer hover:bg-gray-700/30 transition-colors"
                >
                  <p className="font-mono text-xs text-[#c8a96e] font-semibold">{q.quotation_number}</p>
                  <p className="text-sm text-gray-300 mt-1 truncate">{q.customer_name}</p>
                  <div className="flex items-center justify-between mt-2">
                    <span className="text-xs text-gray-600 dark:text-gray-300">
                      {q.selling_price_eur ? `${Number(q.selling_price_eur).toLocaleString('es-ES')} EUR` : '-'}
                    </span>
                    {q.dna_match_score != null && (
                      <DnaScoreBadge score={q.dna_match_score} />
                    )}
                  </div>
                </div>
              ))}
              {colItems.length === 0 && (
                <div className="text-center py-6 text-gray-600 text-xs">{t('noOffers')}</div>
              )}
            </div>
          </div>
        )
      })}
    </div>
  )
}

