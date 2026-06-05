/**
 * EpiManagement — Migration 123
 * EPI Safety Equipment: Catalog grid with stock status, deliveries, staff history.
 */
import { useState, useEffect, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import {
  Shield, Package, Search, RefreshCw, Plus, X, User,
  AlertTriangle, CheckCircle, HardHat, Glasses,
  Ear, Wind, Hand, Footprints, Shirt, ArrowDown,
} from 'lucide-react'
import api, { getErrorMessage } from '../services/api'
import { PageHeader } from '../components/ui/PageHeader'
import { EmptyDropdownNotice } from '../components/ui/EmptyDropdownNotice'

 
type R = Record<string, any>

// Category labels will be localized in component via t()
const CATEGORY_LABELS: Record<string, string> = {
  cabeza: 'epiManagement.categoryHead',
  ojos: 'epiManagement.categoryEyes',
  oidos: 'epiManagement.categoryEars',
  respiratorio: 'epiManagement.categoryRespiratory',
  manos: 'epiManagement.categoryHands',
  pies: 'epiManagement.categoryFeet',
  cuerpo: 'epiManagement.categoryBody',
  caidas: 'epiManagement.categoryFallProtection',
}

const CATEGORY_ICONS: Record<string, typeof Shield> = {
  cabeza: HardHat,
  ojos: Glasses,
  oidos: Ear,
  respiratorio: Wind,
  manos: Hand,
  pies: Footprints,
  cuerpo: Shirt,
  caidas: ArrowDown,
}

const STOCK_STATUS_COLORS: Record<string, string> = {
  ok: 'bg-green-500/20 text-green-300 border-green-500/30',
  bajo_minimo: 'bg-yellow-500/20 text-yellow-300 border-yellow-500/30',
  sin_stock: 'bg-red-500/20 text-red-300 border-red-500/30',
}

// Stock status labels will be localized in component via t()
const STOCK_STATUS_LABELS: Record<string, string> = {
  ok: 'epiManagement.stockOk',
  bajo_minimo: 'epiManagement.stockBelowMinimum',
  sin_stock: 'epiManagement.stockEmpty',
}

function StatCard({ icon: Icon, label, value, suffix, color }: {
  icon: typeof Shield; label: string; value: string | number; suffix?: string; color: string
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

export default function EpiManagement() {
  const { t } = useTranslation()
  const [tab, setTab] = useState<'catalog' | 'deliveries' | 'alerts'>('catalog')
  const [epis, setEpis] = useState<R[]>([])
  const [deliveries, setDeliveries] = useState<R[]>([])
  const [alerts, setAlerts] = useState<R[]>([])
  const [dashStats, setDashStats] = useState<R>({})
  const [loading, setLoading] = useState(true)
  const [search, setSearch] = useState('')
  const [categoryFilter, setCategoryFilter] = useState('')
  const [showDeliverModal, setShowDeliverModal] = useState(false)
  const [showCreateModal, setShowCreateModal] = useState(false)
  const [selectedEpi, setSelectedEpi] = useState<R | null>(null)

  const fetchData = useCallback(async () => {
    setLoading(true)
    try {
      const params: R = {}
      if (search) params.search = search
      if (categoryFilter) params.category = categoryFilter
      const [catRes, delRes, alertRes, statsRes] = await Promise.all([
        api.get('/epis/catalog', { params }),
        api.get('/epis/deliveries'),
        api.get('/epis/alerts'),
        api.get('/epis/dashboard'),
      ])
      setEpis(catRes.data?.items || [])
      setDeliveries(delRes.data?.items || [])
      setAlerts(alertRes.data?.items || [])
      setDashStats(statsRes.data || {})
    } catch {
      // handled by empty state
    } finally {
      setLoading(false)
    }
  }, [search, categoryFilter])

  useEffect(() => { fetchData() }, [fetchData])

  const fetchEpiDetail = async (id: string) => {
    try {
      const res = await api.get(`/epis/catalog/${id}`)
      setSelectedEpi(res.data)
    } catch {
      // handled by empty state
    }
  }

  const fmtEur = (v: number | null | undefined) =>
    v != null ? new Intl.NumberFormat('es-ES', { style: 'currency', currency: 'EUR' }).format(v) : '-'

  return (
    <div className="space-y-6">
      {/* Header */}
      <PageHeader
        backTo={null}
        title={t('epiManagement.title', 'Gestión de EPIs')}
        subtitle={<>{t('epiManagement.subtitle', 'Equipos de Protección Individual - Catálogo, entregas y stock')}</>}
        actions={<div className="flex gap-3">
          <button onClick={fetchData} className="p-2 rounded-lg bg-gray-700 text-gray-500 dark:text-gray-400 hover:bg-gray-600" aria-label={t('epiManagement.refresh')}>
            <RefreshCw size={18} className={loading ? 'animate-spin' : ''} />
          </button>
          <button
            onClick={() => setShowDeliverModal(true)}
            className="flex items-center gap-2 px-4 py-2 bg-orange-600 text-white rounded-lg hover:bg-orange-500 text-sm font-medium"
          >
            <User size={16} /> {t('epiManagement.entregarEpi')}
          </button>
          <button
            onClick={() => setShowCreateModal(true)}
            className="flex items-center gap-2 px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-500 text-sm font-medium"
          >
            <Plus size={16} /> {t('epiManagement.nuevoEpi')}
          </button>
        </div>}
      />

      {/* Stats */}
      <div className="grid grid-cols-2 md:grid-cols-6 gap-4">
        <StatCard icon={Package} label={t('epiManagement.totalEpis')} value={dashStats.total_epis ?? 0} color="blue" />
        <StatCard icon={AlertTriangle} label={t('epiManagement.sinStock')} value={dashStats.out_of_stock ?? 0} color="red" />
        <StatCard icon={AlertTriangle} label={t('epiManagement.bajoMinimo')} value={dashStats.below_minimum ?? 0} color="yellow" />
        <StatCard icon={User} label={t('epiManagement.entregasPorMes')} value={dashStats.deliveries_last_month ?? 0} color="green" />
        <StatCard icon={User} label={t('epiManagement.personasPorMes')} value={dashStats.staff_served_last_month ?? 0} color="purple" />
        <StatCard icon={Package} label={t('epiManagement.valorStock')} value={fmtEur(dashStats.stock_value_eur)} color="blue" />
      </div>

      {/* Tabs */}
      <div className="flex gap-1 bg-gray-800 rounded-lg p-1 w-fit">
        {([
          { key: 'catalog', label: t('epiManagement.catalogo') },
          { key: 'deliveries', label: t('epiManagement.entregas') },
          { key: 'alerts', label: `${t('epiManagement.alertas')} (${alerts.length})` },
        ] as const).map(item => (
          <button key={item.key} onClick={() => setTab(item.key)}
            className={`px-4 py-2 rounded-md text-sm font-medium transition-colors ${
              tab === item.key ? 'bg-gray-700 text-white' : 'text-gray-500 dark:text-gray-400 hover:text-white'
            }`}>
            {item.label}
          </button>
        ))}
      </div>

      {/* Search + Filter */}
      <div className="flex gap-3">
        <div className="relative flex-1 max-w-md">
          <Search size={16} className="absolute left-3 top-1/2 -translate-y-1/2 text-gray-600 dark:text-gray-300" />
          <input value={search} onChange={e => setSearch(e.target.value)}
            placeholder={t('epiManagement.buscarPorCodigoNombreOMarca')}
            className="w-full pl-10 pr-4 py-2 bg-gray-800 border border-gray-700 rounded-lg text-sm text-gray-200 placeholder-gray-500 focus:border-orange-500 focus:outline-none" />
        </div>
        <select value={categoryFilter} onChange={e => setCategoryFilter(e.target.value)}
          className="px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-sm text-gray-200 focus:border-orange-500 focus:outline-none">
          <option value="">{t('epiManagement.todasLasCategorias')}</option>
          {Object.entries(CATEGORY_LABELS).map(([k, v]) => (
            <option key={k} value={k}>{t(v)}</option>
          ))}
        </select>
      </div>

      {/* Catalog Grid */}
      {tab === 'catalog' && (
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
          {epis.map(epi => {
            const CatIcon = CATEGORY_ICONS[epi.category] || Shield
            return (
              <div
                key={epi.id}
                onClick={() => fetchEpiDetail(epi.id)}
                className={`rounded-xl border p-4 cursor-pointer hover:border-orange-500/50 transition-colors ${
                  STOCK_STATUS_COLORS[epi.stock_status] || 'bg-gray-800 border-gray-700'
                }`}
              >
                <div className="flex items-start justify-between">
                  <div className="flex items-center gap-3">
                    <CatIcon size={24} className="text-gray-300" />
                    <div>
                      <span className="text-xs text-gray-600 dark:text-gray-300 font-mono">{epi.epi_code}</span>
                      <h4 className="text-sm font-medium text-white">{epi.name}</h4>
                    </div>
                  </div>
                  <span className={`text-xs px-2 py-0.5 rounded-full font-medium ${
                    epi.stock_status === 'ok' ? 'bg-green-500/20 text-green-300' :
                    epi.stock_status === 'bajo_minimo' ? 'bg-yellow-500/20 text-yellow-300' :
                    'bg-red-500/20 text-red-300'
                  }`}>
                    {t(STOCK_STATUS_LABELS[epi.stock_status] || epi.stock_status)}
                  </span>
                </div>
                <div className="mt-3 flex items-center justify-between text-xs text-gray-500 dark:text-gray-400">
                  <span>{t(CATEGORY_LABELS[epi.category] || epi.category)}</span>
                  <span>{epi.certification || '-'}</span>
                </div>
                <div className="mt-2 flex items-center justify-between">
                  <div className="text-sm">
                    <span className="text-white font-bold">{epi.stock_current}</span>
                    <span className="text-gray-600 dark:text-gray-300"> / min {epi.stock_minimum}</span>
                  </div>
                  {epi.unit_cost_eur && (
                    <span className="text-xs text-gray-600 dark:text-gray-300">{fmtEur(epi.unit_cost_eur)}/ud</span>
                  )}
                </div>
                {/* Stock bar */}
                <div className="mt-2 h-1.5 bg-gray-700 rounded-full overflow-hidden">
                  <div
                    className={`h-full rounded-full ${
                      epi.stock_status === 'ok' ? 'bg-green-500' :
                      epi.stock_status === 'bajo_minimo' ? 'bg-yellow-500' : 'bg-red-500'
                    }`}
                    style={{ width: `${Math.min((epi.stock_current / Math.max(epi.stock_minimum * 2, 1)) * 100, 100)}%` }}
                  />
                </div>
              </div>
            )
          })}
          {epis.length === 0 && (
            <p className="col-span-full text-center text-gray-600 dark:text-gray-300 py-8">{t('epiManagement.noEpisEncontrados')}</p>
          )}
        </div>
      )}

      {/* Deliveries Table */}
      {tab === 'deliveries' && (
        <div className="bg-gray-800/50 border border-gray-700/50 rounded-xl overflow-hidden">
          {deliveries.length === 0 ? (
            <p className="text-center text-gray-600 dark:text-gray-300 py-8">{t('epiManagement.noHayEntregasRegistradas')}</p>
          ) : (
            <table className="w-full text-sm">
              <thead className="bg-gray-800/80 text-gray-500 dark:text-gray-400 text-xs uppercase">
                <tr>
                  <th className="px-4 py-3 text-left">{t('epiManagement.epi')}</th>
                  <th className="px-4 py-3 text-left">{t('epiManagement.categoria')}</th>
                  <th className="px-4 py-3 text-left">{t('epiManagement.trabajador')}</th>
                  <th className="px-4 py-3 text-center">Qty</th>
                  <th className="px-4 py-3 text-left">{t('epiManagement.talla')}</th>
                  <th className="px-4 py-3 text-center">{t('epiManagement.firma')}</th>
                  <th className="px-4 py-3 text-left">{t('epiManagement.caducidad')}</th>
                  <th className="px-4 py-3 text-left">{t('epiManagement.fechaEntrega')}</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-gray-700/50">
                {deliveries.map(d => (
                  <tr key={d.id} className="hover:bg-gray-700/30 transition-colors">
                    <td className="px-4 py-3">
                      <span className="text-xs text-gray-600 dark:text-gray-300 font-mono">{d.epi_code}</span>
                      <p className="text-white text-xs">{d.epi_name}</p>
                    </td>
                    <td className="px-4 py-3 text-gray-500 dark:text-gray-400 text-xs">{t(CATEGORY_LABELS[d.category] || d.category)}</td>
                    <td className="px-4 py-3 text-gray-300 text-xs">{d.staff_name || '-'}</td>
                    <td className="px-4 py-3 text-center text-white">{d.quantity}</td>
                    <td className="px-4 py-3 text-gray-500 dark:text-gray-400 text-xs">{d.size || '-'}</td>
                    <td className="px-4 py-3 text-center">
                      {d.signature_obtained ? (
                        <CheckCircle size={14} className="text-green-400 mx-auto" />
                      ) : (
                        <X size={14} className="text-gray-600 mx-auto" />
                      )}
                    </td>
                    <td className="px-4 py-3 text-gray-500 dark:text-gray-400 text-xs">
                      {d.expiry_date ? new Date(d.expiry_date).toLocaleDateString('es-ES') : '-'}
                    </td>
                    <td className="px-4 py-3 text-gray-600 dark:text-gray-300 text-xs">
                      {d.delivered_at ? new Date(d.delivered_at).toLocaleString('es-ES') : '-'}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          )}
        </div>
      )}

      {/* Alerts */}
      {tab === 'alerts' && (
        <div className="space-y-3">
          {alerts.map(a => {
            const CatIcon = CATEGORY_ICONS[a.category] || Shield
            return (
              <div key={a.id}
                className={`rounded-xl border p-4 flex items-center gap-4 ${
                  a.stock_status === 'sin_stock'
                    ? 'border-red-500/30 bg-red-500/5'
                    : 'border-yellow-500/30 bg-yellow-500/5'
                }`}>
                <CatIcon size={24} className={a.stock_status === 'sin_stock' ? 'text-red-400' : 'text-yellow-400'} />
                <div className="flex-1">
                  <div className="flex items-center gap-2">
                    <span className="text-xs text-gray-600 dark:text-gray-300 font-mono">{a.epi_code}</span>
                    <h4 className="text-sm font-medium text-white">{a.name}</h4>
                  </div>
                  <p className="text-xs text-gray-500 dark:text-gray-400 mt-0.5">
                    {t(CATEGORY_LABELS[a.category])} | {a.certification || '-'}
                  </p>
                </div>
                <div className="text-right">
                  <p className="text-lg font-bold text-white">{a.stock_current}</p>
                  <p className="text-xs text-gray-600 dark:text-gray-300">min: {a.stock_minimum}</p>
                </div>
                <span className={`px-3 py-1 rounded-full text-xs font-medium ${
                  a.stock_status === 'sin_stock' ? 'bg-red-500/20 text-red-300' : 'bg-yellow-500/20 text-yellow-300'
                }`}>
                  {t(STOCK_STATUS_LABELS[a.stock_status])}
                </span>
              </div>
            )
          })}
          {alerts.length === 0 && (
            <div className="text-center py-12">
              <CheckCircle size={48} className="text-green-500 mx-auto mb-3" />
              <p className="text-gray-500 dark:text-gray-400">{t('epiManagement.todosStockOk')}</p>
            </div>
          )}
        </div>
      )}

      {/* EPI Detail Sidebar */}
      {selectedEpi && (
        <div className="fixed inset-y-0 right-0 w-[450px] bg-gray-900 border-l border-gray-700 shadow-2xl z-50 overflow-y-auto">
          <div className="p-6">
            <div className="flex items-center justify-between mb-4">
              <h2 className="text-lg font-bold text-white">{selectedEpi.epi_code}</h2>
              <button onClick={() => setSelectedEpi(null)} className="text-gray-500 dark:text-gray-400 hover:text-white">
                <X size={20} />
              </button>
            </div>
            <h3 className="text-white font-medium mb-2">{selectedEpi.name}</h3>
            <div className="flex gap-2 mb-4">
              <span className="text-xs px-2 py-0.5 rounded bg-gray-700 text-gray-300">
                {t(CATEGORY_LABELS[selectedEpi.category] || selectedEpi.category)}
              </span>
              <span className={`text-xs px-2 py-0.5 rounded ${
                selectedEpi.stock_status === 'ok' ? 'bg-green-500/20 text-green-300' :
                selectedEpi.stock_status === 'bajo_minimo' ? 'bg-yellow-500/20 text-yellow-300' :
                'bg-red-500/20 text-red-300'
              }`}>
                {t(STOCK_STATUS_LABELS[selectedEpi.stock_status])}
              </span>
            </div>
            <DetailSection selectedEpi={selectedEpi} fmtEur={fmtEur} />

            <RecentDeliveries selectedEpi={selectedEpi} />
          </div>
        </div>
      )}

      {/* Deliver EPI Modal */}
      {showDeliverModal && (
        <DeliverEpiModal
          epis={epis}
          onClose={() => setShowDeliverModal(false)}
          onCreated={() => { setShowDeliverModal(false); fetchData() }}
        />
      )}

      {/* Create EPI Modal */}
      {showCreateModal && (
        <CreateEpiModal
          onClose={() => setShowCreateModal(false)}
          onCreated={() => { setShowCreateModal(false); fetchData() }}
        />
      )}
    </div>
  )
}

function DetailSection({ selectedEpi, fmtEur }: { selectedEpi: R; fmtEur: (v: number | null | undefined) => string }) {
  const { t } = useTranslation()
  return (
    <div className="grid grid-cols-2 gap-3 text-sm mb-6">
      <div className="bg-gray-800 rounded-lg p-3">
        <span className="text-gray-600 dark:text-gray-300 text-xs">{t('epiManagement.stockActual')}</span>
        <p className="text-white text-lg font-bold">{selectedEpi.stock_current}</p>
      </div>
      <div className="bg-gray-800 rounded-lg p-3">
        <span className="text-gray-600 dark:text-gray-300 text-xs">{t('epiManagement.stockMinimo')}</span>
        <p className="text-white text-lg font-bold">{selectedEpi.stock_minimum}</p>
      </div>
      <div className="bg-gray-800 rounded-lg p-3">
        <span className="text-gray-600 dark:text-gray-300 text-xs">{t('epiManagement.certificacion')}</span>
        <p className="text-white">{selectedEpi.certification || '-'}</p>
      </div>
      <div className="bg-gray-800 rounded-lg p-3">
        <span className="text-gray-600 dark:text-gray-300 text-xs">{t('epiManagement.costeUnitario')}</span>
        <p className="text-white">{fmtEur(selectedEpi.unit_cost_eur)}</p>
      </div>
      {selectedEpi.brand && (
        <div className="bg-gray-800 rounded-lg p-3">
          <span className="text-gray-600 dark:text-gray-300 text-xs">{t('epiManagement.marca')}</span>
          <p className="text-white">{selectedEpi.brand}</p>
        </div>
      )}
      {selectedEpi.model && (
        <div className="bg-gray-800 rounded-lg p-3">
          <span className="text-gray-600 dark:text-gray-300 text-xs">{t('epiManagement.modelo')}</span>
          <p className="text-white">{selectedEpi.model}</p>
        </div>
      )}
    </div>
  )
}

function RecentDeliveries({ selectedEpi }: { selectedEpi: R }) {
  const { t } = useTranslation()
  return (
    <>
      <h4 className="text-sm font-semibold text-gray-300 mb-3">
        {t('epiManagement.entregasRecientes')} ({selectedEpi.deliveries?.length || 0})
      </h4>
      <div className="space-y-2">
        {(selectedEpi.deliveries || []).slice(0, 10).map((d: R) => (
          <div key={d.id} className="bg-gray-800 border border-gray-700/50 rounded-lg p-3 text-xs">
            <div className="flex justify-between">
              <span className="text-white">{d.staff_name || '-'}</span>
              <span className="text-gray-600 dark:text-gray-300">
                {d.delivered_at ? new Date(d.delivered_at).toLocaleDateString('es-ES') : '-'}
              </span>
            </div>
            <div className="flex gap-3 mt-1 text-gray-500 dark:text-gray-400">
              <span>x{d.quantity}</span>
              {d.size && <span>{t('epiManagement.talla')}: {d.size}</span>}
              {d.signature_obtained && <span className="text-green-400">{t('epiManagement.firmado')}</span>}
            </div>
          </div>
        ))}
        {(!selectedEpi.deliveries || selectedEpi.deliveries.length === 0) && (
          <p className="text-xs text-gray-600 text-center py-4">{t('epiManagement.sinEntregas')}</p>
        )}
      </div>
    </>
  )
}

function DeliverEpiModal({ epis, onClose, onCreated }: { epis: R[]; onClose: () => void; onCreated: () => void }) {
  const { t } = useTranslation()
  const [form, setForm] = useState({
    epi_id: '', staff_id: '', quantity: '1', size: '', signature_obtained: false, notes: '',
  })
  const [staff, setStaff] = useState<R[]>([])
  const [saving, setSaving] = useState(false)
  const [error, setError] = useState('')

  useEffect(() => {
    api.get('/rrhh/staff').then(r => setStaff(r.data?.items || r.data || []))
      .catch(() => setStaff([]))
  }, [])

  const handleSubmit = async () => {
    if (!form.epi_id || !form.staff_id) { setError(t('epiManagement.errorSeleccionarEpiTrabajador')); return }
    setSaving(true)
    setError('')
    try {
      await api.post('/epis/deliveries', {
        epi_id: form.epi_id,
        staff_id: form.staff_id,
        quantity: parseInt(form.quantity) || 1,
        size: form.size || undefined,
        signature_obtained: form.signature_obtained,
        notes: form.notes || undefined,
      })
      onCreated()
    } catch (e) {
      setError(getErrorMessage(e))
    } finally {
      setSaving(false)
    }
  }

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/60">
      <div className="bg-gray-900 border border-gray-700 rounded-xl p-6 w-full max-w-md shadow-2xl">
        <div className="flex items-center justify-between mb-4">
          <h2 className="text-lg font-bold text-white">{t('epiManagement.entregarEpi')}</h2>
          <button onClick={onClose} className="text-gray-500 dark:text-gray-400 hover:text-white" aria-label={t('epiManagement.cerrar')}><X size={20} /></button>
        </div>
        {error && <p className="text-red-400 text-sm mb-3">{error}</p>}
        <div className="space-y-4">
          <div>
            <label className="text-sm text-gray-500 dark:text-gray-400">{t('epiManagement.epi')} *</label>
            {epis.filter(e => Number(e.stock_current) > 0).length === 0 ? (
              <EmptyDropdownNotice
                entity="EPIs con stock disponible"
                masterPath="/epi-management"
                hint="Registra EPIs con stock antes de registrar una entrega"
              />
            ) : (
              <select value={form.epi_id} onChange={e => setForm(f => ({ ...f, epi_id: e.target.value }))}
                className="w-full mt-1 px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm focus:border-orange-500 focus:outline-none">
                <option value="">{t('epiManagement.seleccionarEpi')}</option>
                {epis.filter(e => Number(e.stock_current) > 0).map(e => (
                  <option key={String(e.id)} value={String(e.id)}>{e.epi_code} - {e.name} (stock: {e.stock_current})</option>
                ))}
              </select>
            )}
          </div>
          <div>
            <label className="text-sm text-gray-500 dark:text-gray-400">{t('epiManagement.trabajador')} *</label>
            {staff.length === 0 ? (
              <EmptyDropdownNotice
                entity="trabajadores activos"
                masterPath="/staff"
                hint="Da de alta trabajadores antes de registrar entregas de EPI"
              />
            ) : (
              <select value={form.staff_id} onChange={e => setForm(f => ({ ...f, staff_id: e.target.value }))}
                className="w-full mt-1 px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm focus:border-orange-500 focus:outline-none">
                <option value="">{t('epiManagement.seleccionarTrabajador')}</option>
                {staff.map((s: R) => (
                  <option key={s.id} value={s.id}>{s.first_name} {s.last_name}</option>
                ))}
              </select>
            )}
          </div>
          <div className="grid grid-cols-2 gap-4">
            <div>
              <label className="text-sm text-gray-500 dark:text-gray-400">{t('epiManagement.cantidad')}</label>
              <input type="number" min="1" value={form.quantity}
                onChange={e => setForm(f => ({ ...f, quantity: e.target.value }))}
                className="w-full mt-1 px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm focus:border-orange-500 focus:outline-none" />
            </div>
            <div>
              <label className="text-sm text-gray-500 dark:text-gray-400">{t('epiManagement.talla')}</label>
              <input value={form.size} onChange={e => setForm(f => ({ ...f, size: e.target.value }))}
                placeholder={t('epiManagement.tallaPlaceholder')}
                className="w-full mt-1 px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm focus:border-orange-500 focus:outline-none" />
            </div>
          </div>
          <label className="flex items-center gap-2 text-sm text-gray-500 dark:text-gray-400 cursor-pointer">
            <input type="checkbox" checked={form.signature_obtained}
              onChange={e => setForm(f => ({ ...f, signature_obtained: e.target.checked }))}
              className="rounded border-gray-600" />
            {t('epiManagement.firmaObtenida')}
          </label>
        </div>
        <div className="flex justify-end gap-3 mt-6">
          <button onClick={onClose} className="px-4 py-2 text-gray-500 dark:text-gray-400 hover:text-white text-sm">{t('epiManagement.cancelar')}</button>
          <button onClick={handleSubmit} disabled={saving}
            className="px-4 py-2 bg-orange-600 text-white rounded-lg hover:bg-orange-500 text-sm font-medium disabled:opacity-50">
            {saving ? t('epiManagement.guardando') : t('epiManagement.registrarEntrega')}
          </button>
        </div>
      </div>
    </div>
  )
}

function CreateEpiModal({ onClose, onCreated }: { onClose: () => void; onCreated: () => void }) {
  const { t } = useTranslation()
  const [form, setForm] = useState({
    epi_code: '', name: '', category: 'manos', certification: '',
    stock_minimum: '5', stock_current: '0', unit_cost_eur: '', brand: '', model: '',
  })
  const [saving, setSaving] = useState(false)
  const [error, setError] = useState('')

  const handleSubmit = async () => {
    if (!form.epi_code.trim() || !form.name.trim()) { setError(t('epiManagement.errorCodigoNombreObligatorios')); return }
    setSaving(true)
    setError('')
    try {
      await api.post('/epis/catalog', {
        epi_code: form.epi_code,
        name: form.name,
        category: form.category,
        certification: form.certification || undefined,
        stock_minimum: parseInt(form.stock_minimum) || 5,
        stock_current: parseInt(form.stock_current) || 0,
        unit_cost_eur: form.unit_cost_eur ? parseFloat(form.unit_cost_eur) : undefined,
        brand: form.brand || undefined,
        model: form.model || undefined,
      })
      onCreated()
    } catch (e) {
      setError(getErrorMessage(e))
    } finally {
      setSaving(false)
    }
  }

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/60">
      <div className="bg-gray-900 border border-gray-700 rounded-xl p-6 w-full max-w-lg shadow-2xl">
        <div className="flex items-center justify-between mb-4">
          <h2 className="text-lg font-bold text-white">{t('epiManagement.nuevoEpi')}</h2>
          <button onClick={onClose} className="text-gray-500 dark:text-gray-400 hover:text-white" aria-label={t('epiManagement.cerrar')}><X size={20} /></button>
        </div>
        {error && <p className="text-red-400 text-sm mb-3">{error}</p>}
        <div className="space-y-4">
          <div className="grid grid-cols-2 gap-4">
            <div>
              <label className="text-sm text-gray-500 dark:text-gray-400">{t('epiManagement.codigo')} *</label>
              <input value={form.epi_code} onChange={e => setForm(f => ({ ...f, epi_code: e.target.value }))}
                placeholder="EPI-XXX"
                className="w-full mt-1 px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm focus:border-blue-500 focus:outline-none" />
            </div>
            <div>
              <label className="text-sm text-gray-500 dark:text-gray-400">{t('epiManagement.categoria')}</label>
              <select value={form.category} onChange={e => setForm(f => ({ ...f, category: e.target.value }))}
                className="w-full mt-1 px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm focus:border-blue-500 focus:outline-none">
                {Object.entries(CATEGORY_LABELS).map(([k, v]) => (
                  <option key={k} value={k}>{t(v)}</option>
                ))}
              </select>
            </div>
          </div>
          <div>
            <label className="text-sm text-gray-500 dark:text-gray-400">{t('epiManagement.nombre')} *</label>
            <input value={form.name} onChange={e => setForm(f => ({ ...f, name: e.target.value }))}
              className="w-full mt-1 px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm focus:border-blue-500 focus:outline-none" />
          </div>
          <div className="grid grid-cols-2 gap-4">
            <div>
              <label className="text-sm text-gray-500 dark:text-gray-400">{t('epiManagement.marca')}</label>
              <input value={form.brand} onChange={e => setForm(f => ({ ...f, brand: e.target.value }))}
                className="w-full mt-1 px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm focus:border-blue-500 focus:outline-none" />
            </div>
            <div>
              <label className="text-sm text-gray-500 dark:text-gray-400">{t('epiManagement.certificacion')}</label>
              <input value={form.certification} onChange={e => setForm(f => ({ ...f, certification: e.target.value }))}
                placeholder="EN 388, EN 166..."
                className="w-full mt-1 px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm focus:border-blue-500 focus:outline-none" />
            </div>
          </div>
          <div className="grid grid-cols-3 gap-4">
            <div>
              <label className="text-sm text-gray-500 dark:text-gray-400">{t('epiManagement.stockMinimo')}</label>
              <input type="number" value={form.stock_minimum}
                onChange={e => setForm(f => ({ ...f, stock_minimum: e.target.value }))}
                className="w-full mt-1 px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm focus:border-blue-500 focus:outline-none" />
            </div>
            <div>
              <label className="text-sm text-gray-500 dark:text-gray-400">{t('epiManagement.stockActual')}</label>
              <input type="number" value={form.stock_current}
                onChange={e => setForm(f => ({ ...f, stock_current: e.target.value }))}
                className="w-full mt-1 px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm focus:border-blue-500 focus:outline-none" />
            </div>
            <div>
              <label className="text-sm text-gray-500 dark:text-gray-400">{t('epiManagement.costeEur')}</label>
              <input type="number" step="0.01" value={form.unit_cost_eur}
                onChange={e => setForm(f => ({ ...f, unit_cost_eur: e.target.value }))}
                className="w-full mt-1 px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm focus:border-blue-500 focus:outline-none" />
            </div>
          </div>
        </div>
        <div className="flex justify-end gap-3 mt-6">
          <button onClick={onClose} className="px-4 py-2 text-gray-500 dark:text-gray-400 hover:text-white text-sm">{t('epiManagement.cancelar')}</button>
          <button onClick={handleSubmit} disabled={saving}
            className="px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-500 text-sm font-medium disabled:opacity-50">
            {saving ? t('epiManagement.creando') : t('epiManagement.crearEpi')}
          </button>
        </div>
      </div>
    </div>
  )
}
