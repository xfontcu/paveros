/**
 * LogisticsDashboard - PaverBD
 * Dashboard logistico con KPIs: entregas pendientes, urgentes, expediciones,
 * entregadas 7d, stock warnings. Dark theme.
 */
import { useState, useEffect, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import {
  Truck, Package, AlertTriangle, CheckCircle, Warehouse,
  RefreshCw, Clock, ArrowRight,
} from 'lucide-react'
import api, { getErrorMessage } from '../services/api'

interface PendingShipment {
  id: string
  shipment_number: string
  status: string
  carrier: string | null
  estimated_delivery: string | null
  created_at: string
  customer_name: string
  customer_code: string
}

interface DashboardData {
  pending_count: number
  urgent_count: number
  in_transit_count: number
  delivered_7d: number
  stock_warnings: number
  pending_shipments: PendingShipment[]
}

function fmtDate(d: string | null): string {
  if (!d) return '-'
  return new Date(d).toLocaleDateString('es-ES', { day: '2-digit', month: 'short', year: 'numeric' })
}

const STATUS_COLORS: Record<string, string> = {
  preparando: 'bg-gray-600',
  preparado: 'bg-blue-600',
  expedido: 'bg-indigo-600',
  en_transito: 'bg-yellow-600',
  entregado: 'bg-green-600',
  incidencia: 'bg-red-600',
  devuelto: 'bg-red-800',
}

export default function LogisticsDashboard() {
  const { t } = useTranslation()
  const [data, setData] = useState<DashboardData | null>(null)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)

  const fetchDashboard = useCallback(async () => {
    setLoading(true)
    setError(null)
    try {
      const res = await api.get('/api/logistics/dashboard')
      setData(res.data)
    } catch (err) {
      setError(getErrorMessage(err))
    } finally {
      setLoading(false)
    }
  }, [])

  useEffect(() => {
    fetchDashboard()
  }, [fetchDashboard])

  if (loading) {
    return (
      <div className="flex items-center justify-center h-64">
        <RefreshCw className="w-8 h-8 animate-spin text-[#c8a96e]" />
      </div>
    )
  }

  if (error) {
    return (
      <div className="p-6">
        <div className="bg-red-900/30 border border-red-700 text-red-300 p-4 rounded-lg">
          {error}
          <button onClick={fetchDashboard} className="ml-4 underline hover:text-red-100">
            {t('common.retry', 'Reintentar')}
          </button>
        </div>
      </div>
    )
  }

  if (!data) return null

  const kpis = [
    {
      label: t('logisticsDashboard.pending', 'Entregas Pendientes'),
      value: data.pending_count,
      icon: Package,
      color: 'text-blue-400',
      bg: 'bg-blue-500/10 border-blue-500/30',
    },
    {
      label: t('logisticsDashboard.urgent', 'Urgentes (<2 dias)'),
      value: data.urgent_count,
      icon: AlertTriangle,
      color: 'text-red-400',
      bg: data.urgent_count > 0 ? 'bg-red-500/20 border-red-500/50' : 'bg-red-500/10 border-red-500/30',
    },
    {
      label: t('logisticsDashboard.inTransit', 'Expediciones en Curso'),
      value: data.in_transit_count,
      icon: Truck,
      color: 'text-indigo-400',
      bg: 'bg-indigo-500/10 border-indigo-500/30',
    },
    {
      label: t('logisticsDashboard.delivered7d', 'Entregadas 7 dias'),
      value: data.delivered_7d,
      icon: CheckCircle,
      color: 'text-green-400',
      bg: 'bg-green-500/10 border-green-500/30',
    },
    {
      label: t('logisticsDashboard.stockWarnings', 'Stock Warnings'),
      value: data.stock_warnings,
      icon: Warehouse,
      color: 'text-yellow-400',
      bg: data.stock_warnings > 0 ? 'bg-yellow-500/20 border-yellow-500/50' : 'bg-yellow-500/10 border-yellow-500/30',
    },
  ]

  return (
    <div className="p-6 space-y-6 bg-[#1a1a2e] min-h-screen text-white">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div className="flex items-center gap-3">
          <Truck className="w-7 h-7 text-[#c8a96e]" />
          <h1 className="text-2xl font-bold text-[#c8a96e]">
            {t('logisticsDashboard.title', 'Dashboard Logistico')}
          </h1>
        </div>
        <button
          onClick={fetchDashboard}
          className="flex items-center gap-2 px-4 py-2 bg-[#c8a96e]/20 text-[#c8a96e] rounded-lg hover:bg-[#c8a96e]/30 transition-colors text-sm font-medium"
        >
          <RefreshCw className="w-4 h-4" />
          {t('common.refresh', 'Actualizar')}
        </button>
      </div>

      {/* KPI Cards */}
      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-5 gap-4">
        {kpis.map((kpi) => (
          <div
            key={kpi.label}
            className={`border rounded-xl p-5 flex flex-col items-center gap-2 ${kpi.bg}`}
          >
            <kpi.icon className={`w-8 h-8 ${kpi.color}`} />
            <span className="text-3xl font-bold">{kpi.value}</span>
            <span className="text-sm text-gray-300 text-center">{kpi.label}</span>
          </div>
        ))}
      </div>

      {/* Pending Shipments Table */}
      <div className="bg-[#16213e] border border-gray-700 rounded-xl overflow-hidden">
        <div className="px-5 py-4 border-b border-gray-700 flex items-center gap-2">
          <Clock className="w-5 h-5 text-[#c8a96e]" />
          <h2 className="text-lg font-semibold text-[#c8a96e]">
            {t('logisticsDashboard.pendingDetail', 'Entregas Pendientes (Top 10 mas urgentes)')}
          </h2>
        </div>
        {data.pending_shipments.length === 0 ? (
          <div className="p-8 text-center text-gray-500 dark:text-gray-400">
            {t('logisticsDashboard.noPending', 'Sin entregas pendientes')}
          </div>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead className="bg-[#1a1a2e] text-gray-500 dark:text-gray-400">
                <tr>
                  <th className="text-left px-4 py-3">{t('logisticsDashboard.shipmentNumber', 'N. Envio')}</th>
                  <th className="text-left px-4 py-3">{t('logisticsDashboard.customer', 'Cliente')}</th>
                  <th className="text-left px-4 py-3">{t('logisticsDashboard.status', 'Estado')}</th>
                  <th className="text-left px-4 py-3">{t('logisticsDashboard.carrier', 'Transportista')}</th>
                  <th className="text-left px-4 py-3">{t('logisticsDashboard.estimatedDelivery', 'Entrega Est.')}</th>
                  <th className="text-left px-4 py-3">{t('logisticsDashboard.createdAt', 'Creado')}</th>
                  <th className="px-4 py-3"></th>
                </tr>
              </thead>
              <tbody className="divide-y divide-gray-700/50">
                {data.pending_shipments.map((s) => {
                  const isUrgent = s.estimated_delivery &&
                    new Date(s.estimated_delivery) <= new Date(Date.now() + 2 * 86400000)
                  return (
                    <tr key={s.id} className={`hover:bg-white/5 ${isUrgent ? 'bg-red-900/10' : ''}`}>
                      <td className="px-4 py-3 font-mono text-[#c8a96e]">{s.shipment_number}</td>
                      <td className="px-4 py-3">
                        <span className="font-medium">{s.customer_name}</span>
                        <span className="ml-2 text-gray-600 dark:text-gray-300 text-xs">{s.customer_code}</span>
                      </td>
                      <td className="px-4 py-3">
                        <span className={`px-2 py-1 rounded text-xs font-medium text-white ${STATUS_COLORS[s.status] || 'bg-gray-600'}`}>
                          {s.status}
                        </span>
                      </td>
                      <td className="px-4 py-3 text-gray-300">{s.carrier || '-'}</td>
                      <td className="px-4 py-3">
                        <span className={isUrgent ? 'text-red-400 font-semibold' : 'text-gray-300'}>
                          {fmtDate(s.estimated_delivery)}
                        </span>
                        {isUrgent && <AlertTriangle className="inline w-4 h-4 ml-1 text-red-400" />}
                      </td>
                      <td className="px-4 py-3 text-gray-500 dark:text-gray-400">{fmtDate(s.created_at)}</td>
                      <td className="px-4 py-3">
                        <a href={`/logistics/shipments`} className="text-[#c8a96e] hover:text-[#c8a96e]/80">
                          <ArrowRight className="w-4 h-4" />
                        </a>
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
  )
}
