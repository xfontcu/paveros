/**
 * ProductionOrderList - PaverBD
 * Lista órdenes de produccion con estado, % completado, OEE.
 * Dark theme, responsive.
 */
import { useState, useMemo } from 'react'
import { useTranslation } from 'react-i18next'
import { useNavigate } from 'react-router-dom'
import { normalizeApiList } from '../utils/normalizeApiList'
import { logger } from '../utils/logger'
import {
  Factory, Filter, Search, Plus,
  ChevronLeft, ChevronRight,
} from 'lucide-react'
import { useProductionOrders } from '../hooks/useApi'
import { usePermissions } from '../hooks/usePermissions'
import { useAuth } from '../contexts/AuthContext'
import clsx from 'clsx'

interface ProdOrder {
  id: string
  po_number: string
  status: string
  quantity_ordered: number
  quantity_produced: number
  quantity_good: number
  oee_overall_pct?: number
  cost_per_piece_eur?: number
  die_number?: string
  product_code?: string
  customer_name?: string
  workcenter_name?: string
  shift_name?: string
  completion_pct?: number
  planned_start?: string
  actual_start?: string
  empresa?: string
  [key: string]: unknown
}

const statusConfig: Record<string, { label: string; bg: string; text: string }> = {
  planificada:    { label: 'Planificada',    bg: 'bg-gray-700',       text: 'text-gray-300' },
  preparando:     { label: 'Preparando',     bg: 'bg-blue-900/60',    text: 'text-blue-300' },
  en_Producción:  { label: 'En Producción',  bg: 'bg-green-900/60',   text: 'text-green-300' },
  pausada:        { label: 'Pausada',        bg: 'bg-yellow-900/60',  text: 'text-yellow-300' },
  completada:     { label: 'Completada',     bg: 'bg-emerald-900/60', text: 'text-emerald-300' },
  cancelada:      { label: 'Cancelada',      bg: 'bg-red-900/60',     text: 'text-red-300' },
}

const PAGE_SIZE = 20

export default function ProductionOrderList() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const { canWrite } = usePermissions()
  const { user } = useAuth()

  const [statusFilter, setStatusFilter] = useState('')
  const [searchQuery, setSearchQuery] = useState('')
  const [page, setPage] = useState(1)

  const apiFilters: Record<string, unknown> = { page, page_size: PAGE_SIZE }
  if (statusFilter) apiFilters.status = statusFilter

  const { data: rawData, isLoading } = useProductionOrders(apiFilters)

  const items = useMemo(() => {
    let list = normalizeApiList<ProdOrder>(rawData)
    // Defense in depth: filter deleted_at + company_id defensively (V4 + V1)
    const originalLength = list.length
    const currentCompanyId = user?.company_id
    list = list.filter(o => !o.deleted_at && (!o.company_id || o.company_id === currentCompanyId))
    if (list.length < originalLength) {
      logger.warn(`[SECURITY] Backend devolvió ${originalLength - list.length} registros deleted o cross-company en ProductionOrderList`)
    }
    if (!searchQuery) return list
    const q = searchQuery.toLowerCase()
    return list.filter(o =>
      o.po_number?.toLowerCase().includes(q) ||
      o.die_number?.toLowerCase().includes(q) ||
      o.customer_name?.toLowerCase().includes(q) ||
      o.workcenter_name?.toLowerCase().includes(q)
    )
  }, [rawData, searchQuery, user?.company_id])

  const hasFilters = statusFilter || searchQuery

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-3">
        <div className="flex items-center gap-3">
          <Factory className="text-[#c8a96e]" size={28} />
          <h1 className="text-2xl font-bold text-gray-100">{t('productionOrderList.title')}</h1>
          <span className="px-2.5 py-0.5 rounded-full bg-[#c8a96e]/10 text-[#c8a96e] text-sm font-semibold">{items.length}</span>
        </div>
        {canWrite('production') && (
          <button onClick={() => navigate('/production/orders/new')}
            className="flex items-center gap-2 px-4 py-2.5 bg-[#c8a96e] text-gray-900 rounded-lg hover:bg-[#c8a96e]/90 transition-colors text-sm font-medium">
            <Plus size={16} /> {t('productionOrderList.newOrder')}
          </button>
        )}
      </div>

      {/* Filters */}
      <div className="flex flex-col gap-3 bg-gray-800/50 p-4 rounded-xl border border-gray-700/50">
        <div className="flex items-center justify-between">
          <div className="flex items-center gap-2 text-gray-500 dark:text-gray-400">
            <Filter size={16} /><span className="text-sm font-medium">{t('productionOrderList.filtersLabel')}</span>
          </div>
          {hasFilters && (
            <button onClick={() => { setStatusFilter(''); setSearchQuery(''); setPage(1) }}
              className="text-xs text-[#c8a96e] hover:underline">{t('productionOrderList.clearFilters')}</button>
          )}
        </div>
        <div className="flex flex-col sm:flex-row gap-3">
          <select value={statusFilter} onChange={e => { setStatusFilter(e.target.value); setPage(1) }}
            className="px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]">
            <option value="">{t('productionOrderList.allStatuses')}</option>
            {Object.entries(statusConfig).map(([k, v]) => <option key={k} value={k}>{v.label}</option>)}
          </select>
          <div className="relative flex-1">
            <Search size={16} className="absolute left-3 top-1/2 -translate-y-1/2 text-gray-600 dark:text-gray-300" />
            <input type="text" value={searchQuery} onChange={e => setSearchQuery(e.target.value)}
              placeholder={t('productionOrderList.buscarOpTroquelClienteWorkcenter')}
              className="w-full pl-9 pr-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]" />
          </div>
        </div>
      </div>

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
            <Factory size={40} className="mb-3 opacity-50" />
            <p className="text-sm">{t('productionOrderList.empty')}</p>
          </div>
        ) : (
          <>
            <div className="hidden md:block overflow-x-auto">
              <table className="w-full text-sm">
                <thead>
                  <tr className="border-b border-gray-700/50 bg-gray-900/30">
                    <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">OP</th>
                    <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('productionOrderList.statusCol')}</th>
                    <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('productionOrderList.dieCol')}</th>
                    <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('productionOrderList.workcenterCol')}</th>
                    <th className="text-right px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('productionOrderList.orderedCol')}</th>
                    <th className="text-right px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('productionOrderList.goodCol')}</th>
                    <th className="text-right px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">%</th>
                    <th className="text-right px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">OEE</th>
                  </tr>
                </thead>
                <tbody>
                  {items.map(o => {
                    const stCfg = statusConfig[o.status] || statusConfig.planificada
                    return (
                      <tr key={o.id} onClick={() => navigate(`/production/orders/${o.id}`)}
                        className="border-b border-gray-700/30 hover:bg-gray-700/20 transition-colors cursor-pointer">
                        <td className="px-4 py-3 font-mono font-semibold text-gray-200">{o.po_number}</td>
                        <td className="px-4 py-3">
                          <span className={clsx('inline-flex px-2.5 py-1 rounded-full text-xs font-medium', stCfg.bg, stCfg.text)}>{stCfg.label}</span>
                        </td>
                        <td className="px-4 py-3 font-mono text-gray-500 dark:text-gray-400">{o.die_number || '-'}</td>
                        <td className="px-4 py-3 text-gray-300">{o.workcenter_name || '-'}</td>
                        <td className="px-4 py-3 text-right text-gray-500 dark:text-gray-400">{o.quantity_ordered?.toLocaleString()}</td>
                        <td className="px-4 py-3 text-right text-gray-300">{o.quantity_good?.toLocaleString()}</td>
                        <td className="px-4 py-3 text-right">
                          {o.completion_pct != null ? (
                            <span className={clsx('font-semibold text-xs',
                              o.completion_pct >= 100 ? 'text-green-400' : o.completion_pct >= 50 ? 'text-yellow-400' : 'text-gray-500 dark:text-gray-400'
                            )}>{o.completion_pct}%</span>
                          ) : '-'}
                        </td>
                        <td className="px-4 py-3 text-right">
                          {o.oee_overall_pct != null ? (
                            <span className={clsx('font-semibold text-xs',
                              o.oee_overall_pct >= 85 ? 'text-green-400' : o.oee_overall_pct >= 60 ? 'text-yellow-400' : 'text-red-400'
                            )}>{o.oee_overall_pct}%</span>
                          ) : '-'}
                        </td>
                      </tr>
                    )
                  })}
                </tbody>
              </table>
            </div>

            {/* Mobile */}
            <div className="md:hidden divide-y divide-gray-700/30">
              {items.map(o => {
                const stCfg = statusConfig[o.status] || statusConfig.planificada
                return (
                  <div key={o.id} onClick={() => navigate(`/production/orders/${o.id}`)} className="p-4 cursor-pointer active:bg-gray-700/20">
                    <div className="flex items-center justify-between mb-1">
                      <span className="font-mono font-semibold text-gray-200">{o.po_number}</span>
                      <span className={clsx('inline-flex px-2.5 py-1 rounded-full text-xs font-medium', stCfg.bg, stCfg.text)}>{stCfg.label}</span>
                    </div>
                    <div className="flex items-center justify-between text-xs text-gray-600 dark:text-gray-300 mt-1">
                      <span>{o.die_number || '-'} / {o.workcenter_name || '-'}</span>
                      <span>{o.completion_pct != null ? `${o.completion_pct}%` : '-'}</span>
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
        <button onClick={() => setPage(p => Math.max(1, p - 1))} disabled={page <= 1}
          className="flex items-center gap-1 px-3 py-1.5 text-sm text-gray-500 dark:text-gray-400 hover:bg-gray-700/50 rounded-lg transition-colors disabled:opacity-40 disabled:cursor-not-allowed">
          <ChevronLeft size={16} /> Anterior
        </button>
        <span className="px-3 py-1.5 text-sm text-gray-500 dark:text-gray-400 font-medium">Página {page}</span>
        <button onClick={() => setPage(p => p + 1)} disabled={items.length < PAGE_SIZE}
          className="flex items-center gap-1 px-3 py-1.5 text-sm text-gray-500 dark:text-gray-400 hover:bg-gray-700/50 rounded-lg transition-colors disabled:opacity-40 disabled:cursor-not-allowed">
          Siguiente <ChevronRight size={16} />
        </button>
      </div>
    </div>
  )
}



