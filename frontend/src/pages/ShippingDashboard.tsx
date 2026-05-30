/**
 * ShippingDashboard — Migration 128
 * Shipping Expeditions: Shipment list, create, detail with lines, delivery confirmation.
 */
import { useState, useEffect, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import {
  Truck, Search, RefreshCw, Plus, X, CheckCircle,
  Clock, AlertTriangle, MapPin,
} from 'lucide-react'
import api, { getErrorMessage } from '../services/api'

 
type R = Record<string, any>

const STATUS_COLORS: Record<string, string> = {
  preparando: 'bg-yellow-500/20 text-yellow-300 border-yellow-500/30',
  cargado: 'bg-blue-500/20 text-blue-300 border-blue-500/30',
  en_transito: 'bg-purple-500/20 text-purple-300 border-purple-500/30',
  entregado: 'bg-green-500/20 text-green-300 border-green-500/30',
  incidencia: 'bg-red-500/20 text-red-300 border-red-500/30',
}

// STATUS_LABELS will be built dynamically with i18n in the component



function StatCard({ icon: Icon, label, value, suffix, color }: {
  icon: typeof Truck; label: string; value: string | number; suffix?: string; color: string
}) {
  const colors: Record<string, string> = {
    blue: 'from-blue-500/20 to-blue-600/5 border-blue-500/30',
    green: 'from-green-500/20 to-green-600/5 border-green-500/30',
    yellow: 'from-yellow-500/20 to-yellow-600/5 border-yellow-500/30',
    red: 'from-red-500/20 to-red-600/5 border-red-500/30',
    purple: 'from-purple-500/20 to-purple-600/5 border-purple-500/30',
  }
  const iconColors: Record<string, string> = {
    blue: 'text-blue-400', green: 'text-green-400', yellow: 'text-yellow-400',
    red: 'text-red-400', purple: 'text-purple-400',
  }
  return (
    <div className={`rounded-xl border bg-gradient-to-br p-4 ${colors[color] || colors.blue}`}>
      <div className="flex items-center gap-3">
        <Icon size={20} className={iconColors[color] || 'text-gray-500 dark:text-gray-400'} />
        <span className="text-sm text-gray-500 dark:text-gray-400">{label}</span>
      </div>
      <p className="text-2xl font-bold text-white mt-2">
        {value}{suffix && <span className="text-sm text-gray-500 dark:text-gray-400 ml-1">{suffix}</span>}
      </p>
    </div>
  )
}

export default function ShippingDashboard() {
  const { t } = useTranslation()
  const [items, setItems] = useState<R[]>([])
  const [kpis, setKpis] = useState<R>({})
  const [onTime, setOnTime] = useState<R>({})
  const [loading, setLoading] = useState(false)
  const [error, setError] = useState('')
  const [search, setSearch] = useState('')
  const [filterStatus, setFilterStatus] = useState('')
  const [showCreate, setShowCreate] = useState(false)
  const [detail, setDetail] = useState<R | null>(null)
  const [lines, setLines] = useState<R[]>([])

  const statusLabels: Record<string, string> = {
    preparando: t('shippingDashboard.statusPreparando'),
    cargado: t('shippingDashboard.statusCargado'),
    en_transito: t('shippingDashboard.statusEnTransito'),
    entregado: t('shippingDashboard.statusEntregado'),
    incidencia: t('shippingDashboard.statusIncidencia'),
  }

  const [form, setForm] = useState({
    carrier_name: '', tracking_number: '', vehicle_plate: '',
    total_pallets: 0, total_boxes: 0, total_weight_kg: 0,
    estimated_delivery: '', notes: '',
  })

  const load = useCallback(async () => {
    setLoading(true)
    setError('')
    try {
      const params = new URLSearchParams()
      if (search) params.set('search', search)
      if (filterStatus) params.set('status', filterStatus)
      const [dashRes, listRes] = await Promise.all([
        api.get('/logistics/shipping/dashboard'),
        api.get(`/logistics/shipping/?${params.toString()}`),
      ])
      setKpis(dashRes.data.kpis || {})
      setOnTime(dashRes.data.on_time || {})
      setItems(listRes.data.items || [])
    } catch (e) { setError(getErrorMessage(e)) }
    finally { setLoading(false) }
  }, [search, filterStatus])

  useEffect(() => { load() }, [load])

  const openDetail = async (item: R) => {
    try {
      const res = await api.get(`/logistics/shipping/${item.id}`)
      setDetail(res.data.shipment)
      setLines(res.data.lines || [])
    } catch (e) { setError(getErrorMessage(e)) }
  }

  const createShipment = async () => {
    try {
      await api.post('/logistics/shipping/', {
        ...form,
        estimated_delivery: form.estimated_delivery || null,
        total_pallets: form.total_pallets || 0,
        total_boxes: form.total_boxes || 0,
        total_weight_kg: form.total_weight_kg || 0,
      })
      setShowCreate(false)
      setForm({ carrier_name: '', tracking_number: '', vehicle_plate: '', total_pallets: 0, total_boxes: 0, total_weight_kg: 0, estimated_delivery: '', notes: '' })
      load()
    } catch (e) { setError(getErrorMessage(e)) }
  }

  const updateStatus = async (status: string) => {
    if (!detail) return
    try {
      await api.put(`/logistics/shipping/${detail.id}`, { status })
      openDetail({ id: detail.id })
      load()
    } catch (e) { setError(getErrorMessage(e)) }
  }

  return (
    <div className="min-h-screen bg-[#0a0a0f] text-white p-6 space-y-6">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-2xl font-bold flex items-center gap-3">
            <Truck className="text-orange-400" size={28} />
            {t('shippingDashboard.title')}
          </h1>
          <p className="text-gray-600 dark:text-gray-300 text-sm mt-1">{t('shippingDashboard.subtitle')}</p>
        </div>
        <div className="flex gap-2">
          <button onClick={load} className="p-2 rounded-lg bg-gray-800 hover:bg-gray-700 transition-colors" aria-label={t('shippingDashboard.refresh')}>
            <RefreshCw size={16} className={loading ? 'animate-spin' : ''} />
          </button>
          <button onClick={() => setShowCreate(true)} className="flex items-center gap-2 px-4 py-2 bg-orange-600 hover:bg-orange-500 rounded-lg text-sm font-medium transition-colors">
            <Plus size={16} /> {t('shippingDashboard.newExpedition')}
          </button>
        </div>
      </div>

      {error && <div className="bg-red-500/20 border border-red-500/30 text-red-300 rounded-lg p-3 text-sm">{error}</div>}

      {/* KPIs */}
      <div className="grid grid-cols-2 md:grid-cols-5 gap-4">
        <StatCard icon={Clock} label={t('shippingDashboard.preparing')} value={kpis.preparing ?? 0} color="yellow" />
        <StatCard icon={Truck} label={t('shippingDashboard.inTransit')} value={kpis.in_transit ?? 0} color="purple" />
        <StatCard icon={CheckCircle} label={t('shippingDashboard.delivered')} value={kpis.delivered ?? 0} color="green" />
        <StatCard icon={AlertTriangle} label={t('shippingDashboard.incidents')} value={kpis.incidents ?? 0} color="red" />
        <StatCard icon={MapPin} label={t('shippingDashboard.onTime')} value={onTime.on_time_pct ? Number(onTime.on_time_pct).toFixed(0) : '—'} suffix="%" color="blue" />
      </div>

      {/* Detail */}
      {detail ? (
        <div className="space-y-4">
          <button onClick={() => setDetail(null)} className="text-sm text-blue-400 hover:text-blue-300">
            &larr; {t('shippingDashboard.backToList')}
          </button>
          <div className="bg-gray-900/50 rounded-xl border border-gray-800 p-6">
            <div className="flex justify-between items-start mb-4">
              <div>
                <span className="text-gray-600 dark:text-gray-300 text-xs">{detail.shipment_code}</span>
                <h2 className="text-xl font-bold">{detail.carrier_name || 'Expedición'}</h2>
              </div>
              <span className={`px-3 py-1 rounded-full text-xs border ${STATUS_COLORS[detail.status] || ''}`}>
                {statusLabels[detail.status] || detail.status}
              </span>
            </div>
            <div className="grid grid-cols-2 md:grid-cols-4 gap-4 text-sm mb-4">
              <div><span className="text-gray-600 dark:text-gray-300">{t('shippingDashboard.customer')}:</span> {detail.customer_name || '—'}</div>
              <div><span className="text-gray-600 dark:text-gray-300">{t('shippingDashboard.tracking')}:</span> {detail.tracking_number || '—'}</div>
              <div><span className="text-gray-600 dark:text-gray-300">{t('shippingDashboard.licensePlate')}:</span> {detail.vehicle_plate || '—'}</div>
              <div><span className="text-gray-600 dark:text-gray-300">{t('shippingDashboard.pallets')}:</span> {detail.total_pallets}</div>
              <div><span className="text-gray-600 dark:text-gray-300">{t('shippingDashboard.boxes')}:</span> {detail.total_boxes}</div>
              <div><span className="text-gray-600 dark:text-gray-300">{t('shippingDashboard.weight')}:</span> {detail.total_weight_kg} {t('shippingDashboard.kg')}</div>
              <div><span className="text-gray-600 dark:text-gray-300">{t('shippingDashboard.pickupDate')}:</span> {detail.pickup_date ? new Date(detail.pickup_date).toLocaleDateString() : '—'}</div>
              <div><span className="text-gray-600 dark:text-gray-300">{t('shippingDashboard.estimatedDelivery')}:</span> {detail.estimated_delivery || '—'}</div>
              <div><span className="text-gray-600 dark:text-gray-300">{t('shippingDashboard.actualDelivery')}:</span> {detail.actual_delivery || '—'}</div>
              <div><span className="text-gray-600 dark:text-gray-300">{t('shippingDashboard.onTime')}:</span> {detail.on_time ? <CheckCircle size={14} className="inline text-green-400" /> : <AlertTriangle size={14} className="inline text-yellow-400" />}</div>
              {detail.delay_days > 0 && <div><span className="text-red-400">{t('shippingDashboard.delayDays', { days: detail.delay_days })}</span></div>}
              {detail.delivery_signed_by && <div><span className="text-gray-600 dark:text-gray-300">{t('shippingDashboard.signedBy')}:</span> {detail.delivery_signed_by}</div>}
            </div>
            {detail.notes && <div className="bg-gray-800/50 rounded-lg p-3 text-sm text-gray-300 mb-4">{detail.notes}</div>}

            {/* Status actions */}
            <div className="flex gap-2 mb-4">
              {detail.status === 'preparando' && (
                <button onClick={() => updateStatus('cargado')} className="px-3 py-1.5 bg-blue-600 hover:bg-blue-500 rounded-lg text-xs">{t('shippingDashboard.markLoaded')}</button>
              )}
              {detail.status === 'cargado' && (
                <button onClick={() => updateStatus('en_transito')} className="px-3 py-1.5 bg-purple-600 hover:bg-purple-500 rounded-lg text-xs">{t('shippingDashboard.startTransit')}</button>
              )}
              {detail.status === 'en_transito' && (
                <button onClick={() => updateStatus('entregado')} className="px-3 py-1.5 bg-green-600 hover:bg-green-500 rounded-lg text-xs">{t('shippingDashboard.confirmDelivery')}</button>
              )}
              {!['entregado', 'incidencia'].includes(detail.status) && (
                <button onClick={() => updateStatus('incidencia')} className="px-3 py-1.5 bg-red-600 hover:bg-red-500 rounded-lg text-xs">{t('shippingDashboard.reportIncident')}</button>
              )}
            </div>

            {/* Lines */}
            {lines.length > 0 && (
              <>
                <h3 className="text-sm font-semibold mb-2">{t('shippingDashboard.lines')} ({lines.length})</h3>
                <table className="w-full text-sm">
                  <thead><tr className="border-b border-gray-800 text-gray-600 dark:text-gray-300 text-xs">
                    <th className="text-left p-2">{t('shippingDashboard.description')}</th><th className="p-2">{t('shippingDashboard.quantity')}</th><th className="p-2">{t('shippingDashboard.weightKg')}</th><th className="p-2">{t('shippingDashboard.pallet')}</th>
                  </tr></thead>
                  <tbody>
                    {lines.map((l: R, i: number) => (
                      <tr key={i} className="border-b border-gray-800/30">
                        <td className="p-2">{l.description}</td>
                        <td className="p-2 text-center">{l.quantity}</td>
                        <td className="p-2 text-center">{l.weight_kg ? `${l.weight_kg} ${t('shippingDashboard.kg')}` : '—'}</td>
                        <td className="p-2 text-center">{l.pallet_number ?? '—'}</td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </>
            )}
          </div>
        </div>
      ) : (
        <>
          {/* Filters */}
          <div className="flex flex-wrap gap-3">
            <div className="relative flex-1 min-w-[200px]">
              <Search size={16} className="absolute left-3 top-2.5 text-gray-600 dark:text-gray-300" />
              <input value={search} onChange={(e) => setSearch(e.target.value)} placeholder={t('shippingDashboard.searchPlaceholder')} className="w-full bg-gray-900/50 border border-gray-800 rounded-lg pl-9 pr-3 py-2 text-sm focus:outline-none focus:border-blue-500" />
            </div>
            <select value={filterStatus} onChange={(e) => setFilterStatus(e.target.value)} className="bg-gray-900/50 border border-gray-800 rounded-lg px-3 py-2 text-sm">
              <option value="">{t('shippingDashboard.allStatuses')}</option>
              {Object.entries(statusLabels).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
            </select>
          </div>

          {/* Table */}
          <div className="bg-gray-900/50 rounded-xl border border-gray-800 overflow-hidden">
            <table className="w-full text-sm">
              <thead>
                <tr className="border-b border-gray-800 text-gray-600 dark:text-gray-300 text-xs uppercase">
                  <th className="text-left p-3">{t('shippingDashboard.code')}</th>
                  <th className="text-left p-3">{t('shippingDashboard.carrier')}</th>
                  <th className="text-left p-3">{t('shippingDashboard.customer')}</th>
                  <th className="text-left p-3">{t('shippingDashboard.tracking')}</th>
                  <th className="text-center p-3">{t('shippingDashboard.pallets')}</th>
                  <th className="text-center p-3">{t('shippingDashboard.weight')}</th>
                  <th className="text-left p-3">{t('shippingDashboard.status')}</th>
                  <th className="text-left p-3">{t('shippingDashboard.estimatedDelivery')}</th>
                </tr>
              </thead>
              <tbody>
                {items.map((item: R) => (
                  <tr key={item.id} onClick={() => openDetail(item)} className="border-b border-gray-800/50 hover:bg-gray-800/30 cursor-pointer transition-colors">
                    <td className="p-3 font-mono text-orange-400 text-xs">{item.shipment_code}</td>
                    <td className="p-3">{item.carrier_name || '—'}</td>
                    <td className="p-3 text-gray-500 dark:text-gray-400">{item.customer_name || '—'}</td>
                    <td className="p-3 text-gray-500 dark:text-gray-400 text-xs">{item.tracking_number || '—'}</td>
                    <td className="p-3 text-center">{item.total_pallets}</td>
                    <td className="p-3 text-center">{item.total_weight_kg} {t('shippingDashboard.kg')}</td>
                    <td className="p-3"><span className={`px-2 py-0.5 rounded-full text-xs border ${STATUS_COLORS[item.status] || ''}`}>{statusLabels[item.status] || item.status}</span></td>
                    <td className="p-3 text-gray-600 dark:text-gray-300 text-xs">{item.estimated_delivery || '—'}</td>
                  </tr>
                ))}
                {!items.length && !loading && (
                  <tr><td colSpan={8} className="p-8 text-center text-gray-600 dark:text-gray-300">{t('shippingDashboard.noExpeditions')}</td></tr>
                )}
              </tbody>
            </table>
          </div>
        </>
      )}

      {/* Create Modal */}
      {showCreate && (
        <div className="fixed inset-0 bg-black/60 flex items-center justify-center z-50 p-4">
          <div className="bg-gray-900 rounded-2xl border border-gray-700 w-full max-w-lg p-6 space-y-4">
            <div className="flex justify-between items-center">
              <h3 className="text-lg font-bold">{t('shippingDashboard.newExpedition')}</h3>
              <button onClick={() => setShowCreate(false)}><X size={18} /></button>
            </div>
            <div className="grid grid-cols-2 gap-3">
              <input value={form.carrier_name} onChange={(e) => setForm({ ...form, carrier_name: e.target.value })} placeholder={t('shippingDashboard.carrierPlaceholder')} className="bg-gray-800 border border-gray-700 rounded-lg px-3 py-2 text-sm" />
              <input value={form.tracking_number} onChange={(e) => setForm({ ...form, tracking_number: e.target.value })} placeholder={t('shippingDashboard.trackingPlaceholder')} className="bg-gray-800 border border-gray-700 rounded-lg px-3 py-2 text-sm" />
              <input value={form.vehicle_plate} onChange={(e) => setForm({ ...form, vehicle_plate: e.target.value })} placeholder={t('shippingDashboard.matricula')} className="bg-gray-800 border border-gray-700 rounded-lg px-3 py-2 text-sm" />
              <input type="date" value={form.estimated_delivery} onChange={(e) => setForm({ ...form, estimated_delivery: e.target.value })} className="bg-gray-800 border border-gray-700 rounded-lg px-3 py-2 text-sm" />
              <input type="number" value={form.total_pallets || ''} onChange={(e) => setForm({ ...form, total_pallets: Number(e.target.value) })} placeholder={t('shippingDashboard.palletsPlaceholder')} className="bg-gray-800 border border-gray-700 rounded-lg px-3 py-2 text-sm" />
              <input type="number" value={form.total_boxes || ''} onChange={(e) => setForm({ ...form, total_boxes: Number(e.target.value) })} placeholder={t('shippingDashboard.boxesPlaceholder')} className="bg-gray-800 border border-gray-700 rounded-lg px-3 py-2 text-sm" />
              <input type="number" value={form.total_weight_kg || ''} onChange={(e) => setForm({ ...form, total_weight_kg: Number(e.target.value) })} placeholder={t('shippingDashboard.pesoKg')} className="bg-gray-800 border border-gray-700 rounded-lg px-3 py-2 text-sm" />
            </div>
            <textarea value={form.notes} onChange={(e) => setForm({ ...form, notes: e.target.value })} placeholder={t('shippingDashboard.notas')} rows={2} className="w-full bg-gray-800 border border-gray-700 rounded-lg px-3 py-2 text-sm" />
            <button onClick={createShipment} className="w-full py-2 bg-orange-600 hover:bg-orange-500 rounded-lg text-sm font-medium transition-colors">
              {t('shippingDashboard.createExpedition')}
            </button>
          </div>
        </div>
      )}
    </div>
  )
}
