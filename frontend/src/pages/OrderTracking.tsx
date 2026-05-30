/**
 * OrderTracking - PaverBD Migration 106
 * Kanban-like view of client order lifecycle:
 * Confirmado -> En Producción -> Entregado -> Facturado
 */
import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useNavigate } from 'react-router-dom'
import { normalizeApiList } from '../utils/normalizeApiList'
import {
  ShoppingCart, Factory, Truck, Receipt, XCircle, Search, Plus,
} from 'lucide-react'
import { Card } from '../components/ui'
import { PageHeader } from '../components/ui/PageHeader'
import { useOrderTracking } from '../hooks/useApi'
import { commercialV2 } from '../services/api'

interface OrderCard {
  order_id: string
  order_code: string
  customer_name: string
  customer_code: string
  quantity: number
  unit_price_eur: number
  total_eur: number
  delivery_date: string | null
  order_status: string
  production_status: string | null
  total_delivered: number | null
  last_delivery_status: string | null
  last_invoice_status: string | null
  total_paid_eur: number | null
  of_number: string | null
  created_at: string
  [key: string]: unknown
}

const columns = [
  { key: 'confirmado', label: 'Confirmado', icon: ShoppingCart, color: 'border-blue-400 bg-blue-50' },
  { key: 'en_Producción', label: 'En Producción', icon: Factory, color: 'border-indigo-400 bg-indigo-50' },
  { key: 'parcial', label: 'Parcial / Entregado', icon: Truck, color: 'border-yellow-400 bg-yellow-50' },
  { key: 'facturado', label: 'Facturado', icon: Receipt, color: 'border-green-400 bg-green-50' },
]

const statusBadge: Record<string, { label: string; css: string }> = {
  confirmado: { label: 'Confirmado', css: 'bg-blue-100 text-blue-800' },
  en_Producción: { label: 'En Producción', css: 'bg-indigo-100 text-indigo-800' },
  parcial: { label: 'Parcial', css: 'bg-yellow-100 text-yellow-800' },
  entregado: { label: 'Entregado', css: 'bg-green-100 text-green-800' },
  facturado: { label: 'Facturado', css: 'bg-green-100 text-green-800' },
  cancelado: { label: 'Cancelado', css: 'bg-red-100 text-red-800' },
}

function fmtEur(n: unknown): string {
  if (n == null) return '-'
  const v = Number(n)
  return isNaN(v) ? '-' : v.toLocaleString('es-ES', { style: 'currency', currency: 'EUR', maximumFractionDigits: 0 })
}

function fmtDate(d: string | null): string {
  if (!d) return '-'
  try { return new Date(d).toLocaleDateString('es-ES') } catch { return d }
}

export default function OrderTracking() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const { data: rawOrders, isLoading, refetch } = useOrderTracking()
  const [search, setSearch] = useState('')
  const [showCancelled, setShowCancelled] = useState(false)
  const [creatingOf, setCreatingOf] = useState<string | null>(null)

  const handleCreateOf = async (e: React.MouseEvent, orderId: string) => {
    e.stopPropagation()
    if (!confirm('Crear OF de fabricación para este pedido?')) return
    setCreatingOf(orderId)
    try {
      const result = await commercialV2.createOfFromOrder(orderId)
      alert(`OF creada: ${result.of_number}`)
      refetch()
    } catch (err) {
      const msg = (err as { response?: { data?: { detail?: string } } })?.response?.data?.detail || 'Error al crear OF'
      alert(msg)
    } finally {
      setCreatingOf(null)
    }
  }

  const orders: OrderCard[] = normalizeApiList<OrderCard>(rawOrders)

  const filtered = orders.filter((o) => {
    if (!showCancelled && o.order_status === 'cancelado') return false
    if (search) {
      const s = search.toLowerCase()
      return (
        o.order_code?.toLowerCase().includes(s) ||
        o.customer_name?.toLowerCase().includes(s) ||
        o.customer_code?.toLowerCase().includes(s)
      )
    }
    return true
  })

  const getColumnOrders = (colKey: string) => {
    if (colKey === 'parcial') {
      return filtered.filter(o => o.order_status === 'parcial' || o.order_status === 'entregado')
    }
    return filtered.filter(o => o.order_status === colKey)
  }

  return (
    <div className="space-y-6">
      {/* Header */}
      <PageHeader
        backTo={null}
        title={t('orderTracking.title')}
        actions={<div className="flex items-center gap-2">
          <div className="relative">
            <Search className="w-4 h-4 absolute left-3 top-2.5 text-gray-500 dark:text-gray-400" />
            <input
              type="text"
              placeholder={t('orderTracking.searchPlaceholder')}
              className="pl-9 pr-3 py-2 border border-gray-300 rounded-lg text-sm w-64"
              value={search}
              onChange={e => setSearch(e.target.value)}
            />
          </div>
          <label className="flex items-center gap-1.5 text-sm text-gray-600 cursor-pointer">
            <input
              type="checkbox"
              checked={showCancelled}
              onChange={e => setShowCancelled(e.target.checked)}
              className="rounded"
            />
            {t('orderTracking.cancelled')}
          </label>
        </div>}
      />

      {/* Kanban Board */}
      {isLoading ? (
        <div className="text-gray-500 dark:text-gray-400 text-sm text-center py-12">{t('orderTracking.loading')}</div>
      ) : (
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-4">
          {columns.map(col => {
            const colOrders = getColumnOrders(col.key)
            return (
              <div key={col.key} className={`rounded-lg border-t-4 ${col.color} p-3 min-h-[200px]`}>
                <div className="flex items-center gap-2 mb-3">
                  <col.icon className="w-5 h-5 text-gray-600" />
                  <span className="font-semibold text-sm text-gray-700">{col.label}</span>
                  <span className="ml-auto text-xs bg-white px-2 py-0.5 rounded-full font-bold text-gray-600 border">
                    {colOrders.length}
                  </span>
                </div>
                <div className="space-y-2 max-h-[600px] overflow-y-auto">
                  {colOrders.map(order => (
                    <div
                      key={order.order_id}
                      className="bg-white rounded-lg shadow-sm border border-gray-200 p-3 cursor-pointer hover:shadow-md transition-shadow"
                      onClick={() => navigate(`/commercial/client-orders/${order.order_id}`)}
                    >
                      <div className="flex items-center justify-between mb-1">
                        <span className="font-mono text-xs font-bold text-gray-800">{order.order_code}</span>
                        <span className={`inline-flex items-center px-2 py-0.5 rounded-full text-xs font-medium ${statusBadge[order.order_status]?.css || 'bg-gray-100 text-gray-800'}`}>
                          {statusBadge[order.order_status]?.label || order.order_status}
                        </span>
                      </div>
                      <div className="text-sm font-medium text-gray-700 truncate">{order.customer_name}</div>
                      <div className="mt-2 grid grid-cols-2 gap-1 text-xs text-gray-600 dark:text-gray-300">
                        <div>{t('orderTracking.quantity')}: <span className="font-medium text-gray-700">{order.quantity?.toLocaleString()}</span></div>
                        <div>{t('orderTracking.total')}: <span className="font-medium text-gray-700">{fmtEur(order.total_eur)}</span></div>
                        <div>{t('orderTracking.delivery')}: <span className="font-medium text-gray-700">{fmtDate(order.delivery_date)}</span></div>
                        {order.of_number && (
                          <div>{t('orderTracking.of')}: <span className="font-medium text-indigo-600">{order.of_number}</span></div>
                        )}
                      </div>
                      {order.total_delivered != null && order.total_delivered > 0 && (
                        <div className="mt-2">
                          <div className="text-xs text-gray-600 dark:text-gray-300 mb-0.5">
                            {t('orderTracking.delivered')}: {order.total_delivered?.toLocaleString()} / {order.quantity?.toLocaleString()}
                          </div>
                          <div className="w-full bg-gray-200 rounded-full h-1.5">
                            <div
                              className="bg-green-500 h-1.5 rounded-full"
                              style={{ width: `${Math.min((Number(order.total_delivered) / Number(order.quantity)) * 100, 100)}%` }}
                            />
                          </div>
                        </div>
                      )}
                      {order.total_paid_eur != null && Number(order.total_paid_eur) > 0 && (
                        <div className="mt-1 text-xs text-green-600">
                          {t('orderTracking.collected')}: {fmtEur(order.total_paid_eur)}
                        </div>
                      )}
                      {order.order_status === 'confirmado' && !order.of_number && (
                        <button
                          onClick={(e) => handleCreateOf(e, order.order_id)}
                          disabled={creatingOf === order.order_id}
                          className="mt-2 w-full flex items-center justify-center gap-1 px-2 py-1.5 bg-indigo-600 hover:bg-indigo-500 disabled:bg-gray-400 text-white rounded text-xs font-medium transition-colors"
                        >
                          <Plus className="w-3 h-3" />
                          {creatingOf === order.order_id ? t('common.creating') : t('orderTracking.createOf')}
                        </button>
                      )}
                    </div>
                  ))}
                  {colOrders.length === 0 && (
                    <div className="text-center text-xs text-gray-500 dark:text-gray-400 py-6">{t('orderTracking.noOrders')}</div>
                  )}
                </div>
              </div>
            )
          })}
        </div>
      )}

      {/* Cancelled orders section */}
      {showCancelled && filtered.filter(o => o.order_status === 'cancelado').length > 0 && (
        <Card>
          <div className="p-4">
            <h3 className="text-sm font-semibold text-gray-600 flex items-center gap-2 mb-3">
              <XCircle className="w-4 h-4 text-red-500" /> {t('orderTracking.cancelledOrders')}
            </h3>
            <div className="space-y-2">
              {filtered.filter(o => o.order_status === 'cancelado').map(order => (
                <div key={order.order_id} className="flex items-center justify-between p-2 bg-red-50 rounded border border-red-100">
                  <div>
                    <span className="font-mono text-xs font-bold">{order.order_code}</span>
                    <span className="text-sm text-gray-600 ml-2">{order.customer_name}</span>
                  </div>
                  <div className="text-sm text-gray-600 dark:text-gray-300">{fmtEur(order.total_eur)}</div>
                </div>
              ))}
            </div>
          </div>
        </Card>
      )}
    </div>
  )
}
