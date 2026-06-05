/**
 * ShipmentList - PaverBD (Migracion 015)
 * Lista de envios con estado, filtros y acciónes rapidas.
 * Dark theme #c8a96e. Responsive. Espanol.
 */
import { useState, useEffect, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import { logger } from '../utils/logger'
import {
  Truck, RefreshCw, Package, CheckCircle, Clock, AlertTriangle, Filter,
} from 'lucide-react'
import api from '../services/api'
import clsx from 'clsx'

interface Shipment {
  shipment_number: string
  status: string
  transport_type: string
  carrier_name: string | null
  tracking_number: string | null
  num_packages: number
  total_weight_kg: number | null
  planned_dispatch_date: string | null
  actual_dispatch_date: string | null
  estimated_delivery_date: string | null
  actual_delivery_date: string | null
  customer_name: string
  customer_code: string
  order_number: string | null
  empresa: string
  dias_transito: number | null
  num_lineas: number
  deleted_at?: string | null
}

const STATUS_CONFIG: Record<string, { label: string; color: string; icon: typeof Truck }> = {
  preparando:   { label: 'Preparando',   color: 'bg-gray-600 text-white',   icon: Clock },
  preparado:    { label: 'Preparado',    color: 'bg-blue-600 text-white',   icon: Package },
  expedido:     { label: 'Expedido',     color: 'bg-indigo-600 text-white', icon: Truck },
  en_transito:  { label: 'En Transito',  color: 'bg-yellow-600 text-white', icon: Truck },
  entregado:    { label: 'Entregado',    color: 'bg-green-600 text-white',  icon: CheckCircle },
  incidencia:   { label: 'Incidencia',   color: 'bg-red-600 text-white',    icon: AlertTriangle },
  devuelto:     { label: 'Devuelto',     color: 'bg-red-800 text-white',    icon: AlertTriangle },
}

function fmtDate(d: string | null): string {
  if (!d) return '-'
  return new Date(d).toLocaleDateString('es-ES', { day: '2-digit', month: 'short', year: 'numeric' })
}

export default function ShipmentList() {
  const { t } = useTranslation()
  const [shipments, setShipments] = useState<Shipment[]>([])
  const [loading, setLoading] = useState(true)
  const [statusFilter, setStatusFilter] = useState('')
  const [page, setPage] = useState(1)

  const fetch = useCallback(async () => {
    try {
      setLoading(true)
      const params: Record<string, unknown> = { page, page_size: 30 }
      if (statusFilter) params.status = statusFilter
      const res = await api.get('/logistics/shipments', { params })
      // Defense in depth: filter deleted_at defensively
      let items = res.data.items ?? []
      const originalLength = items.length
      items = items.filter((s: Shipment) => !s.deleted_at)
      if (items.length < originalLength) {
        logger.warn(`[SECURITY] Backend devolvió ${originalLength - items.length} registros deleted en ShipmentList`)
      }
      setShipments(items)
    } catch {
      // silent
    } finally {
      setLoading(false)
    }
  }, [statusFilter, page])

  useEffect(() => { fetch() }, [fetch])

  const allStatuses = Object.keys(STATUS_CONFIG)

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex items-center justify-between flex-wrap gap-3">
        <div className="flex items-center gap-3">
          <Truck className="text-[#c8a96e]" size={28} />
          <h1 className="text-2xl font-bold text-gray-100">{t('shipmentList.title')}</h1>
        </div>
        <button onClick={fetch} disabled={loading}
          className="p-2 rounded-lg bg-gray-800 hover:bg-gray-700 text-gray-500 dark:text-gray-400 hover:text-gray-200 transition-colors" aria-label={t('common.refresh')}>
          <RefreshCw size={18} className={loading ? 'animate-spin' : ''} />
        </button>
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
          {t('shipmentList.all')}
        </button>
        {allStatuses.map(s => (
          <button
            key={s}
            onClick={() => { setStatusFilter(s); setPage(1) }}
            className={clsx('px-3 py-1.5 rounded-lg text-xs font-medium transition-colors',
              statusFilter === s ? 'bg-[#c8a96e] text-gray-900' : 'bg-gray-800 text-gray-500 dark:text-gray-400 hover:bg-gray-700'
            )}
          >
            {STATUS_CONFIG[s]?.label ?? s}
          </button>
        ))}
      </div>

      {/* Tabla */}
      <div className="bg-gray-800/50 rounded-2xl border border-gray-700/50 overflow-hidden">
        {shipments.length === 0 ? (
          <p className="text-sm text-gray-600 dark:text-gray-300 text-center py-12">{t('shipmentList.noShipments')}</p>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="text-gray-600 dark:text-gray-300 text-xs uppercase border-b border-gray-700 bg-gray-800/50">
                  <th className="py-3 px-4 text-left">{t('shipmentList.shipment')}</th>
                  <th className="py-3 px-4 text-left">{t('shipmentList.customer')}</th>
                  <th className="py-3 px-4 text-center">{t('shipmentList.status')}</th>
                  <th className="py-3 px-4 text-left">{t('shipmentList.transport')}</th>
                  <th className="py-3 px-4 text-center">{t('shipmentList.packages')}</th>
                  <th className="py-3 px-4 text-left">{t('shipmentList.order')}</th>
                  <th className="py-3 px-4 text-left">{t('shipmentList.dispatchDate')}</th>
                  <th className="py-3 px-4 text-left">{t('shipmentList.deliveryDate')}</th>
                  <th className="py-3 px-4 text-center">{t('shipmentList.days')}</th>
                </tr>
              </thead>
              <tbody>
                {shipments.map(sh => {
                  const cfg = STATUS_CONFIG[sh.status] ?? { label: sh.status, color: 'bg-gray-600 text-white' }
                  return (
                    <tr key={sh.shipment_number} className="border-b border-gray-800/50 hover:bg-gray-800/30">
                      <td className="py-3 px-4 text-[#c8a96e] font-medium">{sh.shipment_number}</td>
                      <td className="py-3 px-4 text-gray-300 truncate max-w-[150px]">{sh.customer_name}</td>
                      <td className="py-3 px-4 text-center">
                        <span className={clsx('px-2 py-0.5 rounded-full text-xs font-bold', cfg.color)}>
                          {cfg.label}
                        </span>
                      </td>
                      <td className="py-3 px-4 text-gray-500 dark:text-gray-400 capitalize">{sh.transport_type}</td>
                      <td className="py-3 px-4 text-center text-gray-500 dark:text-gray-400">{sh.num_packages}</td>
                      <td className="py-3 px-4 text-gray-500 dark:text-gray-400">{sh.order_number ?? '-'}</td>
                      <td className="py-3 px-4 text-gray-500 dark:text-gray-400">{fmtDate(sh.actual_dispatch_date ?? sh.planned_dispatch_date)}</td>
                      <td className="py-3 px-4 text-gray-500 dark:text-gray-400">{fmtDate(sh.actual_delivery_date ?? sh.estimated_delivery_date)}</td>
                      <td className="py-3 px-4 text-center text-gray-600 dark:text-gray-300">{sh.dias_transito ?? '-'}</td>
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
          {t('shipmentList.previous')}
        </button>
        <span className="px-4 py-2 text-sm text-gray-600 dark:text-gray-300">{t('shipmentList.page')} {page}</span>
        <button disabled={shipments.length < 30} onClick={() => setPage(p => p + 1)}
          className="px-4 py-2 rounded-lg bg-gray-800 text-gray-500 dark:text-gray-400 hover:bg-gray-700 disabled:opacity-50 text-sm">
          {t('shipmentList.next')}
        </button>
      </div>
    </div>
  )
}

