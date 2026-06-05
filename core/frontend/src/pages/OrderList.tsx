/**
 * OrderList - PaverBD
 * Lista de pedidos confirmados con filtros, badges de estado y páginacion.
 */
import { useState, useMemo } from 'react'
import { useTranslation } from 'react-i18next'
import { useNavigate } from 'react-router-dom'
import { logger } from '../utils/logger'
import {
  Plus, Filter, Search, ChevronLeft, ChevronRight,
  ShoppingCart, Package,
} from 'lucide-react'
import { PageHeader } from '../components/ui/PageHeader'
import { useOrders } from '../hooks/useApi'
import { usePermissions } from '../hooks/usePermissions'
import { useAuth } from '../contexts/AuthContext'
import { extractItems } from '../services/api'
import clsx from 'clsx'

interface Order {
  id: string
  order_number: string
  status: string
  order_date: string
  order_value_eur: number
  customer_po_number?: string
  customer_name?: string
  customer_code?: string
  quotation_number?: string
  comercial?: string
  project_manager?: string
  requested_delivery?: string
  confirmed_delivery?: string
  actual_delivery?: string
  dias_transcurridos?: number
  empresa?: string
  created_at: string
  [key: string]: unknown
}

const statusConfig: Record<string, { label: string; bg: string; text: string }> = {
  confirmado:      { label: 'Confirmado',      bg: 'bg-blue-900/60',    text: 'text-blue-300' },
  en_diseno:       { label: 'En Diseño',       bg: 'bg-purple-900/60',  text: 'text-purple-300' },
  en_Fabricación:  { label: 'En Fabricación',  bg: 'bg-yellow-900/60',  text: 'text-yellow-300' },
  en_pruebas:      { label: 'En Pruebas',      bg: 'bg-orange-900/60',  text: 'text-orange-300' },
  entregado:       { label: 'Entregado',       bg: 'bg-green-900/60',   text: 'text-green-300' },
  facturado:       { label: 'Facturado',       bg: 'bg-emerald-900/60', text: 'text-emerald-300' },
  cerrado:         { label: 'Cerrado',         bg: 'bg-gray-700',       text: 'text-gray-300' },
  cancelado:       { label: 'Cancelado',       bg: 'bg-red-900/60',     text: 'text-red-300' },
}

const allStatuses = Object.keys(statusConfig)
const PAGE_SIZE = 20

export default function OrderList() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const { canWrite } = usePermissions()
  const { user } = useAuth()

  const [statusFilter, setStatusFilter] = useState('')
  const [searchQuery, setSearchQuery] = useState('')
  const [page, setPage] = useState(1)

  const filters: Record<string, unknown> = { page, page_size: PAGE_SIZE }
  if (statusFilter) filters.status = statusFilter
  if (searchQuery) filters.q = searchQuery

  const { data: rawData, isLoading } = useOrders(filters)

  const items = useMemo(() => {
    let list = extractItems<Order>(rawData)
    const currentCompanyId = user?.company_id
    // Defense in depth: filter deleted_at defensively
    const originalLength = list.length
    list = list.filter(o => !o.deleted_at && (!o.company_id || o.company_id === currentCompanyId))
    if (list.length < originalLength) {
      logger.warn(`[SECURITY] Backend devolvió ${originalLength - list.length} registros deleted en OrderList`)
    }
    return list
  }, [rawData])

  const stats = useMemo(() => {
    return {
      total: items.length,
      en_curso: items.filter(o => ['confirmado', 'en_diseno', 'en_Fabricación', 'en_pruebas'].includes(o.status)).length,
      entregado: items.filter(o => o.status === 'entregado' || o.status === 'facturado').length,
      valor_total: items.reduce((s, o) => s + Number(o.order_value_eur || 0), 0),
    }
  }, [items])

  return (
    <div className="space-y-6">
      {/* Header */}
      <PageHeader
        backTo={null}
        title={t('orderList.title')}
        badges={<span className="px-2.5 py-0.5 rounded-full bg-[#c8a96e]/10 text-[#c8a96e] text-sm font-semibold">{stats.total}</span>}
        actions={canWrite('gmao') ? (
          <button
            onClick={() => navigate('/orders/new')}
            className="flex items-center gap-2 px-4 py-2.5 bg-[#c8a96e] text-gray-900 rounded-lg hover:bg-[#c8a96e]/90 transition-colors text-sm font-medium"
          >
            <Plus size={16} />
            {t('orderList.newOrder')}
          </button>
        ) : undefined}
      />

      {/* Stats */}
      <div className="grid grid-cols-2 lg:grid-cols-4 gap-4">
        <StatCard icon={ShoppingCart} label={t('orderList.totalOrders')} value={String(stats.total)} color="gold" />
        <StatCard icon={Package} label={t('orderList.inProgress')} value={String(stats.en_curso)} color="blue" />
        <StatCard icon={Package} label={t('orderList.delivered')} value={String(stats.entregado)} color="green" />
        <StatCard icon={Package} label={t('orderList.totalValue')} value={`${stats.valor_total.toLocaleString('es-ES', { minimumFractionDigits: 0 })} EUR`} color="gold" />
      </div>

      {/* Filters */}
      <div className="flex flex-col sm:flex-row gap-3 bg-gray-800/50 p-4 rounded-xl border border-gray-700/50">
        <div className="flex items-center gap-2 text-gray-500 dark:text-gray-400">
          <Filter size={16} />
          <span className="text-sm font-medium">{t('common.filters')}</span>
        </div>
        <select
          value={statusFilter}
          onChange={e => { setStatusFilter(e.target.value); setPage(1) }}
          className="px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]"
        >
          <option value="">{t('orderList.allStatuses')}</option>
          {allStatuses.map(s => (
            <option key={s} value={s}>{statusConfig[s].label}</option>
          ))}
        </select>

        <div className="relative flex-1">
          <Search size={16} className="absolute left-3 top-1/2 -translate-y-1/2 text-gray-600 dark:text-gray-300" />
          <input
            type="text"
            value={searchQuery}
            onChange={e => { setSearchQuery(e.target.value); setPage(1) }}
            placeholder={t('orderList.searchPlaceholder')}
            className="w-full pl-9 pr-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]"
          />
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
            <ShoppingCart size={40} className="mb-3 opacity-50" />
            <p className="text-sm">{t('orderList.noOrders')}</p>
          </div>
        ) : (
          <>
            {/* Desktop */}
            <div className="hidden md:block overflow-x-auto">
              <table className="w-full text-sm">
                <thead>
                  <tr className="border-b border-gray-700/50 bg-gray-900/30">
                    <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('orderList.orderNo')}</th>
                    <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('orderList.customer')}</th>
                    <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('orderList.quotation')}</th>
                    <th className="text-right px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('orderList.value')}</th>
                    <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('orderList.status')}</th>
                    <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('orderList.delivery')}</th>
                    <th className="text-right px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('orderList.days')}</th>
                  </tr>
                </thead>
                <tbody>
                  {items.map(o => {
                    const stCfg = statusConfig[o.status] || statusConfig.confirmado
                    return (
                      <tr
                        key={o.id}
                        onClick={() => navigate(`/orders/${o.id}`)}
                        className="border-b border-gray-700/30 hover:bg-gray-700/20 transition-colors cursor-pointer"
                      >
                        <td className="px-4 py-3 font-mono font-semibold text-gray-200">{o.order_number}</td>
                        <td className="px-4 py-3 text-gray-300">{o.customer_name || '-'}</td>
                        <td className="px-4 py-3 text-gray-500 dark:text-gray-400 font-mono text-xs">{o.quotation_number || '-'}</td>
                        <td className="px-4 py-3 text-right font-mono text-[#c8a96e]">
                          {Number(o.order_value_eur).toLocaleString('es-ES', { minimumFractionDigits: 0 })}
                        </td>
                        <td className="px-4 py-3">
                          <span className={clsx('inline-flex px-2.5 py-1 rounded-full text-xs font-medium', stCfg.bg, stCfg.text)}>
                            {stCfg.label}
                          </span>
                        </td>
                        <td className="px-4 py-3 text-gray-500 dark:text-gray-400 text-xs">
                          {o.confirmed_delivery ? new Date(o.confirmed_delivery).toLocaleDateString('es-ES') : o.requested_delivery ? new Date(o.requested_delivery).toLocaleDateString('es-ES') : '-'}
                        </td>
                        <td className="px-4 py-3 text-right text-gray-600 dark:text-gray-300 text-xs">{o.dias_transcurridos ?? '-'}</td>
                      </tr>
                    )
                  })}
                </tbody>
              </table>
            </div>

            {/* Mobile */}
            <div className="md:hidden divide-y divide-gray-700/30">
              {items.map(o => {
                const stCfg = statusConfig[o.status] || statusConfig.confirmado
                return (
                  <div key={o.id} onClick={() => navigate(`/orders/${o.id}`)} className="p-4 cursor-pointer active:bg-gray-700/20">
                    <div className="flex items-center justify-between mb-2">
                      <span className="font-mono font-semibold text-gray-200">{o.order_number}</span>
                      <span className={clsx('inline-flex px-2.5 py-1 rounded-full text-xs font-medium', stCfg.bg, stCfg.text)}>
                        {stCfg.label}
                      </span>
                    </div>
                    <p className="text-sm text-gray-300">{o.customer_name || '-'}</p>
                    <div className="flex items-center justify-between mt-1 text-xs text-gray-600 dark:text-gray-300">
                      <span className="font-mono text-[#c8a96e]">{Number(o.order_value_eur).toLocaleString('es-ES')} EUR</span>
                      <span>{o.quotation_number || '-'}</span>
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
          <ChevronLeft size={16} /> {t('common.previous')}
        </button>
        <span className="px-3 py-1.5 text-sm text-gray-500 dark:text-gray-400 font-medium">Página {page}</span>
        <button
          onClick={() => setPage(p => p + 1)}
          disabled={items.length < PAGE_SIZE}
          className="flex items-center gap-1 px-3 py-1.5 text-sm text-gray-500 dark:text-gray-400 hover:bg-gray-700/50 rounded-lg transition-colors disabled:opacity-40 disabled:cursor-not-allowed"
        >
          {t('common.next')} <ChevronRight size={16} />
        </button>
      </div>
    </div>
  )
}

function StatCard({ icon: Icon, label, value, color }: { icon: typeof ShoppingCart; label: string; value: string; color: string }) {
  const colorMap: Record<string, string> = {
    gold: 'bg-[#c8a96e]/10 text-[#c8a96e]',
    blue: 'bg-blue-900/30 text-blue-400',
    green: 'bg-green-900/30 text-green-400',
  }
  return (
    <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-4 flex items-center gap-4">
      <div className={clsx('p-2.5 rounded-lg', colorMap[color])}>
        <Icon size={20} />
      </div>
      <div>
        <p className="text-xl font-bold text-gray-100">{value}</p>
        <p className="text-xs text-gray-600 dark:text-gray-300">{label}</p>
      </div>
    </div>
  )
}

