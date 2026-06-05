/**
 * InvoiceList - PaverBD (Migracion 016)
 * Lista de facturas con estado de cobro, filtros y páginacion.
 * Dark theme #c8a96e. Responsive. Espanol.
 */
import { useState, useEffect, useCallback } from 'react'
import {
  FileText, RefreshCw, Filter, DollarSign, AlertTriangle, Clock,
} from 'lucide-react'
import api from '../services/api'
import { logger } from '../utils/logger'
import { useTranslation } from 'react-i18next'
import clsx from 'clsx'

interface Invoice {
  invoice_number: string
  status: string
  estado_real: string
  invoice_date: string
  due_date: string | null
  subtotal_eur: number
  total_eur: number
  amount_paid_eur: number
  amount_pending_eur: number
  is_fully_paid: boolean
  customer_name: string
  customer_code: string
  order_number: string | null
  delivery_note_number: string | null
  empresa: string
  dias_hasta_vencimiento: number | null
  num_lineas: number
  deleted_at?: string | null
}

const STATUS_CONFIG: Record<string, { labelKey: string; color: string }> = {
  borrador:        { labelKey: 'invoiceList.status.borrador',        color: 'bg-gray-600 text-white' },
  emitida:         { labelKey: 'invoiceList.status.emitida',         color: 'bg-blue-600 text-white' },
  enviada:         { labelKey: 'invoiceList.status.enviada',         color: 'bg-indigo-600 text-white' },
  cobrada_parcial: { labelKey: 'invoiceList.status.cobrada_parcial', color: 'bg-yellow-600 text-white' },
  cobrada:         { labelKey: 'invoiceList.status.cobrada',         color: 'bg-green-600 text-white' },
  vencida:         { labelKey: 'invoiceList.status.vencida',         color: 'bg-red-600 text-white' },
  anulada:         { labelKey: 'invoiceList.status.anulada',         color: 'bg-gray-800 text-gray-500 dark:text-gray-400' },
}

function fmtEur(v: number | undefined | null): string {
  if (v == null) return '-'
  return new Intl.NumberFormat('es-ES', { style: 'currency', currency: 'EUR', maximumFractionDigits: 2 }).format(v)
}

function fmtDate(d: string | null): string {
  if (!d) return '-'
  return new Date(d).toLocaleDateString('es-ES', { day: '2-digit', month: 'short', year: 'numeric' })
}

export default function InvoiceList() {
  const { t } = useTranslation()
  const [invoices, setInvoices] = useState<Invoice[]>([])
  const [loading, setLoading] = useState(true)
  const [statusFilter, setStatusFilter] = useState('')
  const [page, setPage] = useState(1)

  const fetch = useCallback(async () => {
    try {
      setLoading(true)
      const params: Record<string, unknown> = { page, page_size: 30 }
      if (statusFilter) params.status = statusFilter
      const res = await api.get('/financial/invoices', { params })
      // Defense in depth: filter deleted_at defensively
      let items = res.data.items ?? []
      const originalLength = items.length
      items = items.filter((i: Invoice) => !i.deleted_at)
      if (items.length < originalLength) {
        logger.warn(`[SECURITY] Backend devolvió ${originalLength - items.length} registros deleted en InvoiceList`)
      }
      setInvoices(items)
    } catch {
      // silent
    } finally {
      setLoading(false)
    }
  }, [statusFilter, page])

  useEffect(() => { fetch() }, [fetch])

  // KPIs rapidos
  const totalFacturado = invoices.reduce((s, i) => s + (i.total_eur ?? 0), 0)
  const totalPendiente = invoices.reduce((s, i) => s + (i.amount_pending_eur ?? 0), 0)
  const totalVencido = invoices.filter(i => i.estado_real === 'vencida').reduce((s, i) => s + (i.amount_pending_eur ?? 0), 0)

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex items-center justify-between flex-wrap gap-3">
        <div className="flex items-center gap-3">
          <FileText className="text-[#c8a96e]" size={28} />
          <h1 className="text-2xl font-bold text-gray-100">{t('invoices.title')}</h1>
        </div>
        <button onClick={fetch} disabled={loading}
          className="p-2 rounded-lg bg-gray-800 hover:bg-gray-700 text-gray-500 dark:text-gray-400 hover:text-gray-200 transition-colors" aria-label={t('invoiceList.refreshLabel')}>
          <RefreshCw size={18} className={loading ? 'animate-spin' : ''} />
        </button>
      </div>

      {/* KPI Cards */}
      <div className="grid grid-cols-1 sm:grid-cols-3 gap-4">
        <div className="rounded-2xl border p-4 bg-blue-900/30 border-blue-700/50">
          <div className="flex items-center gap-2 mb-1">
            <DollarSign size={18} className="text-blue-400" />
            <span className="text-xs text-gray-500 dark:text-gray-400">Facturado (página)</span>
          </div>
          <p className="text-xl font-bold text-blue-400">{fmtEur(totalFacturado)}</p>
        </div>
        <div className="rounded-2xl border p-4 bg-yellow-900/30 border-yellow-700/50">
          <div className="flex items-center gap-2 mb-1">
            <Clock size={18} className="text-yellow-400" />
            <span className="text-xs text-gray-500 dark:text-gray-400">Pendiente Cobro</span>
          </div>
          <p className="text-xl font-bold text-yellow-400">{fmtEur(totalPendiente)}</p>
        </div>
        <div className="rounded-2xl border p-4 bg-red-900/30 border-red-700/50">
          <div className="flex items-center gap-2 mb-1">
            <AlertTriangle size={18} className="text-red-400" />
            <span className="text-xs text-gray-500 dark:text-gray-400">{t('invoiceList.overdueLabel')}</span>
          </div>
          <p className="text-xl font-bold text-red-400">{fmtEur(totalVencido)}</p>
        </div>
      </div>

      {/* Filtros */}
      <div className="flex items-center gap-3 flex-wrap">
        <Filter size={16} className="text-gray-600 dark:text-gray-300" />
        <button
          onClick={() => { setStatusFilter(''); setPage(1) }}
          className={clsx('px-3 py-1.5 rounded-lg text-xs font-medium transition-colors',
            !statusFilter ? 'bg-[#c8a96e] text-gray-900' : 'bg-gray-800 text-gray-500 dark:text-gray-400 hover:bg-gray-700'
          )}
        >
          Todos
        </button>
        {Object.entries(STATUS_CONFIG).map(([key, cfg]) => (
          <button
            key={key}
            onClick={() => { setStatusFilter(key); setPage(1) }}
            className={clsx('px-3 py-1.5 rounded-lg text-xs font-medium transition-colors',
              statusFilter === key ? 'bg-[#c8a96e] text-gray-900' : 'bg-gray-800 text-gray-500 dark:text-gray-400 hover:bg-gray-700'
            )}
          >
            {t(cfg.labelKey)}
          </button>
        ))}
      </div>

      {/* Tabla */}
      <div className="bg-gray-800/50 rounded-2xl border border-gray-700/50 overflow-hidden">
        {invoices.length === 0 ? (
          <p className="text-sm text-gray-600 dark:text-gray-300 text-center py-12">{t('invoiceList.noInvoices')}</p>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="text-gray-600 dark:text-gray-300 text-xs uppercase border-b border-gray-700 bg-gray-800/50">
                  <th className="py-3 px-4 text-left">{t('invoiceList.invoiceCol')}</th>
                  <th className="py-3 px-4 text-left">{t('invoiceList.clientCol')}</th>
                  <th className="py-3 px-4 text-center">{t('invoiceList.statusCol')}</th>
                  <th className="py-3 px-4 text-left">{t('invoiceList.dateCol')}</th>
                  <th className="py-3 px-4 text-left">{t('invoiceList.dueDateCol')}</th>
                  <th className="py-3 px-4 text-right">{t('invoiceList.totalCol')}</th>
                  <th className="py-3 px-4 text-right">{t('invoiceList.collectedCol')}</th>
                  <th className="py-3 px-4 text-right">{t('invoiceList.pendingCol')}</th>
                  <th className="py-3 px-4 text-left">{t('invoiceList.deliveryNoteCol')}</th>
                </tr>
              </thead>
              <tbody>
                {invoices.map(inv => {
                  const cfg = STATUS_CONFIG[inv.estado_real] ?? STATUS_CONFIG[inv.status] ?? { label: inv.status, color: 'bg-gray-600 text-white' }
                  const vencida = inv.estado_real === 'vencida'
                  return (
                    <tr key={inv.invoice_number} className={clsx('border-b border-gray-800/50 hover:bg-gray-800/30', vencida && 'bg-red-900/10')}>
                      <td className="py-3 px-4 text-[#c8a96e] font-medium">{inv.invoice_number}</td>
                      <td className="py-3 px-4 text-gray-300 truncate max-w-[150px]">{inv.customer_name}</td>
                      <td className="py-3 px-4 text-center">
                        <span className={clsx('px-2 py-0.5 rounded-full text-xs font-bold', cfg.color)}>
                          {t(cfg.labelKey)}
                        </span>
                      </td>
                      <td className="py-3 px-4 text-gray-500 dark:text-gray-400">{fmtDate(inv.invoice_date)}</td>
                      <td className="py-3 px-4">
                        <span className={clsx('text-sm', vencida ? 'text-red-400 font-medium' : 'text-gray-500 dark:text-gray-400')}>
                          {fmtDate(inv.due_date)}
                        </span>
                        {inv.dias_hasta_vencimiento != null && !inv.is_fully_paid && (
                          <span className={clsx('ml-1 text-xs',
                            inv.dias_hasta_vencimiento < 0 ? 'text-red-400' : inv.dias_hasta_vencimiento < 15 ? 'text-yellow-400' : 'text-gray-600 dark:text-gray-300'
                          )}>
                            ({inv.dias_hasta_vencimiento}d)
                          </span>
                        )}
                      </td>
                      <td className="py-3 px-4 text-right text-gray-300 font-medium">{fmtEur(inv.total_eur)}</td>
                      <td className="py-3 px-4 text-right text-green-400">{fmtEur(inv.amount_paid_eur)}</td>
                      <td className="py-3 px-4 text-right">
                        <span className={clsx('font-medium', inv.amount_pending_eur > 0 ? 'text-yellow-400' : 'text-green-400')}>
                          {fmtEur(inv.amount_pending_eur)}
                        </span>
                      </td>
                      <td className="py-3 px-4 text-gray-500 dark:text-gray-400 text-xs">{inv.delivery_note_number ?? '-'}</td>
                    </tr>
                  )
                })}
              </tbody>
            </table>
          </div>
        )}
      </div>

      {/* Páginacion */}
      <div className="flex justify-center gap-2">
        <button disabled={page <= 1} onClick={() => setPage(p => p - 1)}
          className="px-4 py-2 rounded-lg bg-gray-800 text-gray-500 dark:text-gray-400 hover:bg-gray-700 disabled:opacity-50 text-sm">
          Anterior
        </button>
        <span className="px-4 py-2 text-sm text-gray-600 dark:text-gray-300">Página {page}</span>
        <button disabled={invoices.length < 30} onClick={() => setPage(p => p + 1)}
          className="px-4 py-2 rounded-lg bg-gray-800 text-gray-500 dark:text-gray-400 hover:bg-gray-700 disabled:opacity-50 text-sm">
          Siguiente
        </button>
      </div>
    </div>
  )
}

