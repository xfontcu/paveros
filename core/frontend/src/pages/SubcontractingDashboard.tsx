/**
 * SubcontractingDashboard — Migration 108
 * Subcontracting order management: orders, shipments, certificates.
 */
import { useState, useEffect, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import { useQuery } from '@tanstack/react-query'
import {
  Truck, Package, FileCheck, AlertTriangle, Clock, CheckCircle, XCircle,
  Plus, ArrowLeft, ChevronRight, Send, ClipboardList,
} from 'lucide-react'
import api, { getErrorMessage } from '../services/api'
import { PageHeader } from '../components/ui/PageHeader'

 
type R = Record<string, any>

const STATUS_COLORS: Record<string, string> = {
  borrador: 'bg-gray-500/20 text-gray-300',
  enviado: 'bg-blue-500/20 text-blue-300',
  confirmado: 'bg-cyan-500/20 text-cyan-300',
  en_proceso: 'bg-yellow-500/20 text-yellow-300',
  recibido: 'bg-green-500/20 text-green-300',
  verificado: 'bg-emerald-500/20 text-emerald-300',
  rechazado: 'bg-red-500/20 text-red-300',
}

const SERVICE_LABELS: Record<string, string> = {
  tratamiento_termico: 'Trat. Termico',
  recubrimiento: 'Recubrimiento',
  rectificado: 'Rectificado',
  mecanizado: 'Mecanizado',
  otro: 'Otro',
}

function Badge({ text, className }: { text: string; className: string }) {
  return (
    <span className={`px-2 py-0.5 rounded-full text-xs font-medium ${className}`}>
      {text}
    </span>
  )
}

function StatCard({ icon: Icon, label, value, color }: {
  icon: typeof Truck; label: string; value: string | number; color: string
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
      <p className="text-2xl font-bold text-gray-100 mt-2">{value}</p>
    </div>
  )
}

// ── Order Detail ─────────────────────────────────────────────────────────

function OrderDetail({ orderId, onBack }: { orderId: string; onBack: () => void }) {
  const { t } = useTranslation()
  const [order, setOrder] = useState<R | null>(null)
  const [shipments, setShipments] = useState<R[]>([])
  const [certificates, setCertificates] = useState<R[]>([])
  const [loading, setLoading] = useState(true)

  const load = useCallback(async () => {
    try {
      const { data } = await api.get(`/subcontracting/orders/${orderId}`)
      setOrder(data.order)
      setShipments(data.shipments || [])
      setCertificates(data.certificates || [])
    } catch {
      // handled by empty state
    } finally {
      setLoading(false)
    }
  }, [orderId])

  useEffect(() => { load() }, [load])

  const handleAction = async (action: string) => {
    try {
      await api.post(`/subcontracting/orders/${orderId}/${action}`)
      await load()
    } catch (e) {
      alert(getErrorMessage(e))
    }
  }

  const handleCreateShipment = async (type: 'salida' | 'entrada') => {
    try {
      await api.post('/subcontracting/shipments/', {
        order_id: orderId,
        shipment_type: type,
        quantity: order?.quantity || 1,
      })
      await load()
    } catch (e) {
      alert(getErrorMessage(e))
    }
  }

  if (loading) return <div className="flex justify-center py-12"><div className="animate-spin h-8 w-8 border-4 border-blue-500 border-t-transparent rounded-full" /></div>
  if (!order) return <div className="text-gray-500 dark:text-gray-400 text-center py-12">{t('subcontractingDashboard.orderNotFound')}</div>

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex items-center gap-4">
        <button onClick={onBack} className="p-2 rounded-lg hover:bg-gray-700/50 text-gray-500 dark:text-gray-400"><ArrowLeft size={20} /></button>
        <div className="flex-1">
          <h2 className="text-xl font-bold text-gray-100">{order.order_code}</h2>
          <p className="text-sm text-gray-500 dark:text-gray-400">{order.supplier_name} &mdash; {SERVICE_LABELS[order.service_type] || order.service_type}</p>
        </div>
        <Badge text={order.status} className={STATUS_COLORS[order.status] || STATUS_COLORS.borrador} />
        {order.days_overdue > 0 && (
          <Badge text={`${order.days_overdue}${t('subcontractingDashboard.daysOverdue')}`} className="bg-red-500/20 text-red-300" />
        )}
      </div>

      {/* Info + Actions */}
      <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-4">
        <div className="grid grid-cols-2 md:grid-cols-4 gap-4 mb-4">
          <div><p className="text-xs text-gray-600 dark:text-gray-300">{t('subcontractingDashboard.specification')}</p><p className="text-sm text-gray-200">{order.specification || '-'}</p></div>
          <div><p className="text-xs text-gray-600 dark:text-gray-300">{t('subcontractingDashboard.quantity')}</p><p className="text-sm text-gray-200">{order.quantity}</p></div>
          <div><p className="text-xs text-gray-600 dark:text-gray-300">{t('subcontractingDashboard.totalEur')}</p><p className="text-sm text-gray-200">{order.total_eur ? `${Number(order.total_eur).toFixed(2)} EUR` : '-'}</p></div>
          <div><p className="text-xs text-gray-600 dark:text-gray-300">{t('subcontractingDashboard.deliveryDateRequested')}</p><p className="text-sm text-gray-200">{order.delivery_date_requested || '-'}</p></div>
        </div>
        <div className="flex gap-2">
          {order.status === 'borrador' && (
            <button onClick={() => handleAction('send')} className="flex items-center gap-1.5 px-3 py-1.5 bg-blue-600 hover:bg-blue-500 rounded-lg text-sm text-white">
              <Send size={14} /> {t('subcontractingDashboard.send')}
            </button>
          )}
          {order.status === 'enviado' && (
            <button onClick={() => handleAction('confirm')} className="flex items-center gap-1.5 px-3 py-1.5 bg-cyan-600 hover:bg-cyan-500 rounded-lg text-sm text-white">
              <CheckCircle size={14} /> {t('subcontractingDashboard.confirm')}
            </button>
          )}
          {['confirmado', 'en_proceso'].includes(order.status) && (
            <button onClick={() => handleAction('receive')} className="flex items-center gap-1.5 px-3 py-1.5 bg-green-600 hover:bg-green-500 rounded-lg text-sm text-white">
              <Package size={14} /> {t('subcontractingDashboard.receive')}
            </button>
          )}
        </div>
      </div>

      {/* Shipments */}
      <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-4">
        <div className="flex items-center justify-between mb-3">
          <h3 className="text-lg font-semibold text-gray-200">{t('subcontractingDashboard.shipments')}</h3>
          <div className="flex gap-2">
            <button onClick={() => handleCreateShipment('salida')}
              className="text-xs px-3 py-1 bg-orange-600/30 hover:bg-orange-600/50 text-orange-300 rounded-lg">
              + {t('subcontractingDashboard.departure')}
            </button>
            <button onClick={() => handleCreateShipment('entrada')}
              className="text-xs px-3 py-1 bg-green-600/30 hover:bg-green-600/50 text-green-300 rounded-lg">
              + {t('subcontractingDashboard.arrival')}
            </button>
          </div>
        </div>
        {shipments.length === 0 ? (
          <p className="text-sm text-gray-600 dark:text-gray-300">{t('subcontractingDashboard.noShipments')}</p>
        ) : (
          <div className="space-y-2">
            {shipments.map(s => (
              <div key={s.id} className="flex items-center gap-3 p-2 rounded-lg bg-gray-900/50">
                {s.shipment_type === 'salida' ? (
                  <Truck size={16} className="text-orange-400" />
                ) : (
                  <Package size={16} className="text-green-400" />
                )}
                <span className="text-sm text-gray-300 font-medium">{s.shipment_code}</span>
                <Badge text={s.shipment_type} className={s.shipment_type === 'salida' ? 'bg-orange-500/20 text-orange-300' : 'bg-green-500/20 text-green-300'} />
                <span className="text-xs text-gray-600 dark:text-gray-300">{s.quantity} {t('subcontractingDashboard.units')}</span>
                {s.weight_kg && <span className="text-xs text-gray-600 dark:text-gray-300">{s.weight_kg} {t('subcontractingDashboard.kg')}</span>}
                <span className="text-xs text-gray-600 ml-auto">{s.shipped_at ? new Date(s.shipped_at).toLocaleDateString() : ''}</span>
                {s.condition_notes && <span className="text-xs text-yellow-400 truncate max-w-[150px]">{s.condition_notes}</span>}
              </div>
            ))}
          </div>
        )}
      </div>

      {/* Certificates */}
      <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-4">
        <h3 className="text-lg font-semibold text-gray-200 mb-3">{t('subcontractingDashboard.certificates')}</h3>
        {certificates.length === 0 ? (
          <p className="text-sm text-gray-600 dark:text-gray-300">{t('subcontractingDashboard.noCertificates')}</p>
        ) : (
          <div className="space-y-2">
            {certificates.map(c => (
              <div key={c.id} className="flex items-center gap-3 p-2 rounded-lg bg-gray-900/50">
                <FileCheck size={16} className={c.result_ok ? 'text-green-400' : c.result_ok === false ? 'text-red-400' : 'text-gray-500 dark:text-gray-400'} />
                <span className="text-sm text-gray-300 font-medium">{c.certificate_code}</span>
                <Badge text={c.certificate_type} className="bg-gray-600/20 text-gray-500 dark:text-gray-400" />
                <span className="text-sm text-gray-200">{c.result_value || '-'}</span>
                {c.result_ok !== null && (
                  c.result_ok ? <CheckCircle size={14} className="text-green-400" /> : <XCircle size={14} className="text-red-400" />
                )}
                {c.verified_at && <span className="text-xs text-gray-600 ml-auto">{t('subcontractingDashboard.verified')}</span>}
              </div>
            ))}
          </div>
        )}
      </div>
    </div>
  )
}

// ── Main Dashboard ───────────────────────────────────────────────────────

export default function SubcontractingDashboard() {
  const { t } = useTranslation()
  const [view, setView] = useState<'list' | 'detail'>('list')
  const [selectedId, setSelectedId] = useState<string>('')
  const [orders, setOrders] = useState<R[]>([])
  const [stats, setStats] = useState<R>({})
  const [loading, setLoading] = useState(true)
  const [showCreate, setShowCreate] = useState(false)
  const [form, setForm] = useState({
    supplier_name: '', service_type: 'tratamiento_termico',
    specification: '', quantity: 1, unit_price_eur: 0,
    delivery_date_requested: '',
  })

  const load = useCallback(async () => {
    try {
      const [ordersRes, dashRes] = await Promise.all([
        api.get('/subcontracting/orders/'),
        api.get('/subcontracting/dashboard'),
      ])
      setOrders(ordersRes.data.items || [])
      setStats(dashRes.data.stats || {})
    } catch {
      // handled by empty state
    } finally {
      setLoading(false)
    }
  }, [])

  useEffect(() => { load() }, [load])

  // NM4-1 Concilio Recambios+IATF §8.4: lista proveedores homologados.
  // Director NO puede emitir OT subcontratación a supplier no-homologado.
  interface SupplierOpt {
    id: string
    name: string
    code: string
    is_homologated?: boolean
    cert_iatf_16949?: boolean
    cert_iso_9001?: boolean
  }
  const { data: suppliersData } = useQuery<{ items?: SupplierOpt[] } | SupplierOpt[]>({
    queryKey: ['master-suppliers-homologated'],
    queryFn: () => api.get('/masters/suppliers').then(r => r.data),
    staleTime: 5 * 60 * 1000,
  })
  const suppliers: SupplierOpt[] = Array.isArray(suppliersData) ? suppliersData : (suppliersData?.items ?? [])
  const homologatedSuppliers = suppliers.filter(s => s.is_homologated !== false)

  const handleCreate = async () => {
    if (!form.supplier_name) return
    // Validar IATF §8.4: si el campo es texto libre, el patrón antiguo permite cualquier nombre.
    // Hasta migrar a supplier_id FK, al menos comprobar coincidencia con lista homologada.
    const matched = homologatedSuppliers.find(s =>
      s.name.toLowerCase() === form.supplier_name.trim().toLowerCase() ||
      s.code.toLowerCase() === form.supplier_name.trim().toLowerCase()
    )
    if (!matched) {
      alert(`⚠ IATF §8.4: Proveedor "${form.supplier_name}" no encontrado en lista de homologados. ` +
            `Subcontratación BLOQUEADA. Selecciona uno de la lista o homologa al proveedor antes.`)
      return
    }
    try {
      const { data } = await api.post('/subcontracting/orders/', form)
      setSelectedId(data.id)
      setView('detail')
      setShowCreate(false)
    } catch (e) {
      alert(getErrorMessage(e))
    }
  }

  const openDetail = (id: string) => {
    setSelectedId(id)
    setView('detail')
  }

  if (view === 'detail' && selectedId) {
    return (
      <div className="min-h-screen bg-gray-900 text-gray-100 p-6">
        <OrderDetail orderId={selectedId} onBack={() => { setView('list'); load() }} />
      </div>
    )
  }

  return (
    <div className="min-h-screen bg-gray-900 text-gray-100 p-6 space-y-6">
      {/* Header */}
      <PageHeader
        backTo={null}
        title={t('subcontracting.title')}
        subtitle={<>{t('subcontracting.subtitle')}</>}
        actions={<button onClick={() => setShowCreate(!showCreate)}
          className="flex items-center gap-1.5 px-4 py-2 bg-blue-600 hover:bg-blue-500 rounded-lg text-sm text-white font-medium">
          <Plus size={16} /> {t('subcontractingDashboard.newOrder')}
        </button>}
      />

      {/* KPI Cards */}
      <div className="grid grid-cols-2 md:grid-cols-5 gap-3">
        <StatCard icon={ClipboardList} label={t('subcontractingDashboard.totalPedidos')} value={stats.total_orders ?? 0} color="blue" />
        <StatCard icon={Clock} label={t('subcontractingDashboard.inProgress')} value={stats.in_progress ?? 0} color="yellow" />
        <StatCard icon={CheckCircle} label={t('subcontractingDashboard.received')} value={stats.received ?? 0} color="green" />
        <StatCard icon={AlertTriangle} label={t('subcontractingDashboard.overdue')} value={stats.overdue ?? 0} color="red" />
        <StatCard icon={Package} label={t('subcontractingDashboard.costeTotal')} value={`${Number(stats.total_cost_eur ?? 0).toFixed(0)} EUR`} color="purple" />
      </div>

      {/* Create Form */}
      {showCreate && (
        <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-4 space-y-3">
          <div className="grid grid-cols-2 md:grid-cols-3 gap-3">
            <div className="flex flex-col">
              <input list="homologated-suppliers" placeholder={t('subcontractingDashboard.proveedor')} value={form.supplier_name}
                onChange={e => setForm(f => ({ ...f, supplier_name: e.target.value }))}
                className="bg-gray-900 border border-gray-700 rounded-lg px-3 py-2 text-sm text-gray-200" />
              <datalist id="homologated-suppliers">
                {homologatedSuppliers.map(s => <option key={s.id} value={s.name}>{s.code}</option>)}
              </datalist>
              <span className="text-xs text-gray-600 dark:text-gray-300 mt-1">IATF §8.4 — solo {homologatedSuppliers.length} homologados</span>
            </div>
            <select value={form.service_type}
              onChange={e => setForm(f => ({ ...f, service_type: e.target.value }))}
              className="bg-gray-900 border border-gray-700 rounded-lg px-3 py-2 text-sm text-gray-200">
              {Object.entries(SERVICE_LABELS).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
            </select>
            <input placeholder={t('subcontractingDashboard.especificacionEjTemplar60Hrc')} value={form.specification}
              onChange={e => setForm(f => ({ ...f, specification: e.target.value }))}
              className="bg-gray-900 border border-gray-700 rounded-lg px-3 py-2 text-sm text-gray-200" />
            <input type="number" placeholder={t('subcontractingDashboard.cantidad')} value={form.quantity}
              onChange={e => setForm(f => ({ ...f, quantity: Number(e.target.value) }))}
              className="bg-gray-900 border border-gray-700 rounded-lg px-3 py-2 text-sm text-gray-200" />
            <input type="number" placeholder={t('subcontractingDashboard.precioUnitarioEur')} value={form.unit_price_eur || ''}
              onChange={e => setForm(f => ({ ...f, unit_price_eur: Number(e.target.value) }))}
              className="bg-gray-900 border border-gray-700 rounded-lg px-3 py-2 text-sm text-gray-200" />
            <input type="date" value={form.delivery_date_requested}
              onChange={e => setForm(f => ({ ...f, delivery_date_requested: e.target.value }))}
              className="bg-gray-900 border border-gray-700 rounded-lg px-3 py-2 text-sm text-gray-200" />
          </div>
          <div className="flex gap-2">
            <button onClick={handleCreate} className="px-4 py-1.5 bg-green-600 hover:bg-green-500 rounded-lg text-sm text-white">{t('subcontractingDashboard.create')}</button>
            <button onClick={() => setShowCreate(false)} className="px-4 py-1.5 bg-gray-700 hover:bg-gray-600 rounded-lg text-sm text-gray-300">{t('subcontractingDashboard.cancel')}</button>
          </div>
        </div>
      )}

      {/* Orders List */}
      {loading ? (
        <div className="flex justify-center py-12"><div className="animate-spin h-8 w-8 border-4 border-blue-500 border-t-transparent rounded-full" /></div>
      ) : orders.length === 0 ? (
        <div className="text-center py-12 text-gray-600 dark:text-gray-300">{t('subcontractingDashboard.noOrders')}</div>
      ) : (
        <div className="space-y-2">
          {orders.map(o => (
            <div key={o.order_id} onClick={() => openDetail(o.order_id)}
              className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-4 hover:border-blue-500/30 cursor-pointer transition-colors">
              <div className="flex items-center gap-4">
                <Truck size={20} className="text-blue-400 flex-shrink-0" />
                <div className="flex-1 min-w-0">
                  <div className="flex items-center gap-2">
                    <span className="font-medium text-gray-200">{o.order_code}</span>
                    <Badge text={o.status} className={STATUS_COLORS[o.status] || STATUS_COLORS.borrador} />
                    <Badge text={SERVICE_LABELS[o.service_type] || o.service_type} className="bg-gray-600/20 text-gray-500 dark:text-gray-400" />
                    {o.days_overdue > 0 && <Badge text={`${o.days_overdue}${t('subcontractingDashboard.daysAbbr')}`} className="bg-red-500/20 text-red-300" />}
                  </div>
                  <p className="text-sm text-gray-500 dark:text-gray-400 truncate">{o.supplier_name}{o.specification ? ` — ${o.specification}` : ''}</p>
                </div>
                <div className="text-right w-20">
                  <p className="text-sm font-medium text-gray-200">{o.total_eur ? `${Number(o.total_eur).toFixed(0)} EUR` : '-'}</p>
                  <p className="text-xs text-gray-600 dark:text-gray-300">{o.quantity} {t('subcontractingDashboard.units')}</p>
                </div>
                <div className="text-center w-16">
                  <p className="text-xs text-gray-600 dark:text-gray-300">{t('subcontractingDashboard.shipments2')}</p>
                  <p className="text-sm text-gray-300">{o.shipments_out || 0}/{o.shipments_in || 0}</p>
                </div>
                <div className="text-center w-16">
                  <p className="text-xs text-gray-600 dark:text-gray-300">{t('subcontractingDashboard.certs')}</p>
                  <p className="text-sm text-gray-300">{o.certificates_ok || 0}/{o.total_certificates || 0}</p>
                </div>
                <ChevronRight size={16} className="text-gray-600" />
              </div>
            </div>
          ))}
        </div>
      )}
    </div>
  )
}
