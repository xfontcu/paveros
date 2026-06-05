/**
 * FinishedGoodsWarehouse — Migration 121
 * Finished Goods Warehouse: Stock grid, Picking orders, Expedition tracking.
 */
import { useState, useEffect, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import {
  Warehouse, Package, Truck, Search, RefreshCw, Plus, X,
  CheckCircle, Clock, AlertTriangle, BarChart3,
} from 'lucide-react'
import api, { getErrorMessage } from '../services/api'

 
type R = Record<string, any>

const STATUS_COLORS: Record<string, string> = {
  disponible: 'bg-green-500/20 text-green-300',
  reservado: 'bg-yellow-500/20 text-yellow-300',
  expedido: 'bg-blue-500/20 text-blue-300',
  devuelto: 'bg-orange-500/20 text-orange-300',
  bloqueado: 'bg-red-500/20 text-red-300',
}

const PICKING_STATUS_COLORS: Record<string, string> = {
  pendiente: 'bg-gray-500/20 text-gray-300',
  en_preparacion: 'bg-blue-500/20 text-blue-300',
  preparado: 'bg-green-500/20 text-green-300',
  expedido: 'bg-emerald-500/20 text-emerald-300',
}

function Badge({ text, colorClass }: { text: string; colorClass: string }) {
  return (
    <span className={`px-2 py-0.5 rounded-full text-xs font-medium ${colorClass}`}>
      {text}
    </span>
  )
}

function StatCard({ icon: Icon, label, value, color }: {
  icon: typeof Warehouse; label: string; value: string | number; color: string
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
      <p className="text-2xl font-bold text-white mt-2">{value}</p>
    </div>
  )
}

export default function FinishedGoodsWarehouse() {
  const { t } = useTranslation()
  const [tab, setTab] = useState<'inventory' | 'picking'>('inventory')
  const [inventory, setInventory] = useState<R[]>([])
  const [pickings, setPickings] = useState<R[]>([])
  const [stats, setStats] = useState<R>({})
  const [loading, setLoading] = useState(true)
  const [search, setSearch] = useState('')
  const [statusFilter, setStatusFilter] = useState('')
  const [showCreateModal, setShowCreateModal] = useState(false)
  const [selectedPicking, setSelectedPicking] = useState<R | null>(null)

  const fetchData = useCallback(async () => {
    setLoading(true)
    try {
      const params: R = {}
      if (search) params.search = search
      if (statusFilter) params.status = statusFilter
      const [invRes, pickRes, statsRes] = await Promise.all([
        api.get('/finished-goods/inventory', { params }),
        api.get('/finished-goods/picking'),
        api.get('/finished-goods/dashboard/stats'),
      ])
      setInventory(invRes.data?.items || [])
      setPickings(pickRes.data?.items || [])
      setStats(statsRes.data || {})
    } catch {
      // handled by empty state
    } finally {
      setLoading(false)
    }
  }, [search, statusFilter])

  useEffect(() => { fetchData() }, [fetchData])

  const fetchPickingDetail = async (id: string) => {
    try {
      const res = await api.get(`/finished-goods/picking/${id}`)
      setSelectedPicking(res.data)
    } catch {
      // handled by empty state
    }
  }

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-2xl font-bold text-white flex items-center gap-3">
            <Warehouse className="text-green-400" size={28} />
            {t('finishedGoods.title')}
          </h1>
          <p className="text-sm text-gray-500 dark:text-gray-400 mt-1">
            {t('finishedGoods.subtitle')}
          </p>
        </div>
        <div className="flex gap-3">
          <button onClick={fetchData} className="p-2 rounded-lg bg-gray-700 text-gray-500 dark:text-gray-400 hover:bg-gray-600" aria-label={t('finishedGoods.refresh')}>
            <RefreshCw size={18} className={loading ? 'animate-spin' : ''} />
          </button>
          <button
            onClick={() => setShowCreateModal(true)}
            className="flex items-center gap-2 px-4 py-2 bg-green-600 text-white rounded-lg hover:bg-green-500 text-sm font-medium"
          >
            <Plus size={16} /> {tab === 'inventory' ? t('finishedGoods.newEntry') : t('finishedGoods.newPicking')}
          </button>
        </div>
      </div>

      {/* Stats */}
      <div className="grid grid-cols-2 md:grid-cols-5 gap-4">
        <StatCard icon={Package} label={t('finishedGoods.itemsAvailable')} value={stats.items_available ?? 0} color="green" />
        <StatCard icon={BarChart3} label={t('finishedGoods.qtyAvailable')} value={stats.qty_available ?? 0} color="blue" />
        <StatCard icon={Clock} label={t('finishedGoods.reserved')} value={stats.items_reserved ?? 0} color="yellow" />
        <StatCard icon={Truck} label={t('finishedGoods.pickingsPending')} value={stats.picking_pending ?? 0} color="red" />
        <StatCard icon={Warehouse} label={t('finishedGoods.totalWeight')} value={Math.round(stats.total_weight_kg ?? 0)} color="purple" />
      </div>

      {/* Tabs */}
      <div className="flex gap-1 bg-gray-800 rounded-lg p-1 w-fit">
        {(['inventory', 'picking'] as const).map(tabKey => (
          <button key={tabKey} onClick={() => setTab(tabKey)}
            className={`px-4 py-2 rounded-md text-sm font-medium transition-colors ${
              tab === tabKey ? 'bg-gray-700 text-white' : 'text-gray-500 dark:text-gray-400 hover:text-white'
            }`}>
            {tabKey === 'inventory' ? t('finishedGoods.inventory') : t('finishedGoods.pickingOrders')}
          </button>
        ))}
      </div>

      {/* Search + Filter */}
      <div className="flex gap-3">
        <div className="relative flex-1 max-w-md">
          <Search size={16} className="absolute left-3 top-1/2 -translate-y-1/2 text-gray-600 dark:text-gray-300" />
          <input value={search} onChange={e => setSearch(e.target.value)}
            placeholder={t('finishedGoods.searchPlaceholder')}
            className="w-full pl-10 pr-4 py-2 bg-gray-800 border border-gray-700 rounded-lg text-sm text-gray-200 placeholder-gray-500 focus:border-green-500 focus:outline-none" />
        </div>
        {tab === 'inventory' && (
          <select value={statusFilter} onChange={e => setStatusFilter(e.target.value)}
            className="px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-sm text-gray-200 focus:border-green-500 focus:outline-none">
            <option value="">{t('finishedGoods.allStatuses')}</option>
            <option value="disponible">{t('finishedGoods.available')}</option>
            <option value="reservado">{t('finishedGoods.reserved')}</option>
            <option value="bloqueado">{t('finishedGoods.blocked')}</option>
            <option value="expedido">{t('finishedGoods.shipped')}</option>
          </select>
        )}
      </div>

      {/* Inventory Table */}
      {tab === 'inventory' && (
        <div className="bg-gray-800/50 border border-gray-700/50 rounded-xl overflow-hidden">
          <table className="w-full text-sm">
            <thead className="bg-gray-800/80 text-gray-500 dark:text-gray-400 text-xs uppercase">
              <tr>
                <th className="px-4 py-3 text-left">{t('finishedGoods.lot')}</th>
                <th className="px-4 py-3 text-left">{t('finishedGoods.product')}</th>
                <th className="px-4 py-3 text-right">{t('finishedGoods.quantity')}</th>
                <th className="px-4 py-3 text-left">{t('finishedGoods.location')}</th>
                <th className="px-4 py-3 text-left">{t('finishedGoods.pallet')}</th>
                <th className="px-4 py-3 text-center">{t('finishedGoods.status')}</th>
                <th className="px-4 py-3 text-center">{t('finishedGoods.quality')}</th>
                <th className="px-4 py-3 text-right">{t('finishedGoods.weight')}</th>
                <th className="px-4 py-3 text-left">{t('finishedGoods.entry')}</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-gray-700/50">
              {inventory.map(item => (
                <tr key={item.id} className="hover:bg-gray-700/30 transition-colors">
                  <td className="px-4 py-3 text-white font-mono text-xs">{item.lot_code}</td>
                  <td className="px-4 py-3 text-gray-300">{item.product_name || '-'}</td>
                  <td className="px-4 py-3 text-right text-white font-medium">{item.quantity}</td>
                  <td className="px-4 py-3 text-gray-500 dark:text-gray-400 text-xs">{item.location_code || '-'}</td>
                  <td className="px-4 py-3 text-gray-500 dark:text-gray-400 text-xs">{item.pallet_id || '-'}</td>
                  <td className="px-4 py-3 text-center">
                    <Badge text={item.status} colorClass={STATUS_COLORS[item.status] || 'bg-gray-600 text-gray-300'} />
                  </td>
                  <td className="px-4 py-3 text-center">
                    {item.quality_approved ? (
                      <CheckCircle size={16} className="text-green-400 mx-auto" />
                    ) : (
                      <AlertTriangle size={16} className="text-yellow-400 mx-auto" />
                    )}
                  </td>
                  <td className="px-4 py-3 text-right text-gray-500 dark:text-gray-400">{item.weight_kg ?? '-'}</td>
                  <td className="px-4 py-3 text-gray-600 dark:text-gray-300 text-xs">
                    {item.received_at ? new Date(item.received_at).toLocaleDateString('es-ES') : '-'}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
          {inventory.length === 0 && (
            <p className="text-center text-gray-600 dark:text-gray-300 py-8">{t('finishedGoods.noItems')}</p>
          )}
        </div>
      )}

      {/* Picking Table */}
      {tab === 'picking' && (
        <div className="bg-gray-800/50 border border-gray-700/50 rounded-xl overflow-hidden">
          <table className="w-full text-sm">
            <thead className="bg-gray-800/80 text-gray-500 dark:text-gray-400 text-xs uppercase">
              <tr>
                <th className="px-4 py-3 text-left">{t('finishedGoods.code')}</th>
                <th className="px-4 py-3 text-center">{t('finishedGoods.status')}</th>
                <th className="px-4 py-3 text-right">{t('finishedGoods.items')}</th>
                <th className="px-4 py-3 text-right">{t('finishedGoods.boxes')}</th>
                <th className="px-4 py-3 text-right">{t('finishedGoods.weight')}</th>
                <th className="px-4 py-3 text-left">{t('finishedGoods.assignedTo')}</th>
                <th className="px-4 py-3 text-left">{t('finishedGoods.carrier')}</th>
                <th className="px-4 py-3 text-left">{t('finishedGoods.tracking')}</th>
                <th className="px-4 py-3 text-left">{t('finishedGoods.created')}</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-gray-700/50">
              {pickings.map(pk => (
                <tr key={pk.id}
                  onClick={() => fetchPickingDetail(pk.id)}
                  className="hover:bg-gray-700/30 cursor-pointer transition-colors">
                  <td className="px-4 py-3 text-white font-mono text-xs">{pk.picking_code}</td>
                  <td className="px-4 py-3 text-center">
                    <Badge text={pk.status?.replace('_', ' ')} colorClass={PICKING_STATUS_COLORS[pk.status] || ''} />
                  </td>
                  <td className="px-4 py-3 text-right text-gray-300">{pk.items_count}</td>
                  <td className="px-4 py-3 text-right text-gray-300">{pk.total_boxes}</td>
                  <td className="px-4 py-3 text-right text-gray-500 dark:text-gray-400">{pk.total_weight_kg}</td>
                  <td className="px-4 py-3 text-gray-500 dark:text-gray-400 text-xs">{pk.assigned_name || '-'}</td>
                  <td className="px-4 py-3 text-gray-500 dark:text-gray-400 text-xs">{pk.carrier || '-'}</td>
                  <td className="px-4 py-3 text-gray-500 dark:text-gray-400 text-xs">{pk.tracking_number || '-'}</td>
                  <td className="px-4 py-3 text-gray-600 dark:text-gray-300 text-xs">
                    {pk.created_at ? new Date(pk.created_at).toLocaleDateString('es-ES') : '-'}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
          {pickings.length === 0 && (
            <p className="text-center text-gray-600 dark:text-gray-300 py-8">{t('finishedGoods.noPickingOrders')}</p>
          )}
        </div>
      )}

      {/* Picking Detail Sidebar */}
      {selectedPicking && (
        <div className="fixed inset-y-0 right-0 w-[450px] bg-gray-900 border-l border-gray-700 shadow-2xl z-50 overflow-y-auto">
          <div className="p-6">
            <div className="flex items-center justify-between mb-4">
              <h2 className="text-lg font-bold text-white">{selectedPicking.picking_code}</h2>
              <button onClick={() => setSelectedPicking(null)} className="text-gray-500 dark:text-gray-400 hover:text-white">
                <X size={20} />
              </button>
            </div>
            <Badge text={selectedPicking.status?.replace('_', ' ')}
              colorClass={PICKING_STATUS_COLORS[selectedPicking.status] || ''} />
            <div className="grid grid-cols-2 gap-3 mt-4 text-sm">
              <div className="bg-gray-800 rounded-lg p-3">
                <span className="text-gray-600 dark:text-gray-300 text-xs">{t('finishedGoods.carrierLabel')}</span>
                <p className="text-white">{selectedPicking.carrier || '-'}</p>
              </div>
              <div className="bg-gray-800 rounded-lg p-3">
                <span className="text-gray-600 dark:text-gray-300 text-xs">{t('finishedGoods.trackingLabel')}</span>
                <p className="text-white">{selectedPicking.tracking_number || '-'}</p>
              </div>
            </div>
            <h4 className="text-sm font-semibold text-gray-300 mt-6 mb-3">
              Líneas ({selectedPicking.lines?.length || 0})
            </h4>
            <div className="space-y-2">
              {(selectedPicking.lines || []).map((line: R) => (
                <div key={line.id} className="bg-gray-800 border border-gray-700/50 rounded-lg p-3">
                  <div className="flex justify-between">
                    <span className="text-sm text-white">{line.product_name || line.lot_code}</span>
                    <span className="text-xs text-gray-500 dark:text-gray-400">
                      {line.picked_qty ?? 0}/{line.requested_qty}
                    </span>
                  </div>
                  <div className="text-xs text-gray-600 dark:text-gray-300 mt-1">
                    {t('finishedGoods.location')}: {line.location_code || '-'}
                    {line.picked_at && ` | ${t('finishedGoods.picked')}: ${new Date(line.picked_at).toLocaleString('es-ES')}`}
                  </div>
                </div>
              ))}
            </div>
          </div>
        </div>
      )}

      {/* Create Modal */}
      {showCreateModal && (
        <CreateInventoryModal
          onClose={() => setShowCreateModal(false)}
          onCreated={() => { setShowCreateModal(false); fetchData() }}
        />
      )}
    </div>
  )
}

function CreateInventoryModal({ onClose, onCreated }: { onClose: () => void; onCreated: () => void }) {
  const { t } = useTranslation()
  const [form, setForm] = useState({
    lot_code: '', quantity: '', location_code: '', pallet_id: '',
    weight_kg: '', boxes_count: '',
  })
  const [saving, setSaving] = useState(false)
  const [error, setError] = useState('')

  const handleSubmit = async () => {
    if (!form.lot_code.trim() || !form.quantity) { setError(t('finishedGoods.lotQuantityRequired')); return }
    setSaving(true)
    setError('')
    try {
      await api.post('/finished-goods/inventory', {
        lot_code: form.lot_code,
        quantity: parseInt(form.quantity),
        location_code: form.location_code || undefined,
        pallet_id: form.pallet_id || undefined,
        weight_kg: form.weight_kg ? parseFloat(form.weight_kg) : undefined,
        boxes_count: form.boxes_count ? parseInt(form.boxes_count) : undefined,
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
          <h2 className="text-lg font-bold text-white">{t('finishedGoods.stockEntry')}</h2>
          <button onClick={onClose} className="text-gray-500 dark:text-gray-400 hover:text-white" aria-label={t('finishedGoods.close')}><X size={20} /></button>
        </div>
        {error && <p className="text-red-400 text-sm mb-3">{error}</p>}
        <div className="space-y-4">
          <div>
            <label className="text-sm text-gray-500 dark:text-gray-400">{t('finishedGoods.lotCode')} *</label>
            <input value={form.lot_code} onChange={e => setForm(f => ({ ...f, lot_code: e.target.value }))}
              className="w-full mt-1 px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm focus:border-green-500 focus:outline-none" />
          </div>
          <div className="grid grid-cols-2 gap-4">
            <div>
              <label className="text-sm text-gray-500 dark:text-gray-400">{t('finishedGoods.quantity')} *</label>
              <input type="number" value={form.quantity} onChange={e => setForm(f => ({ ...f, quantity: e.target.value }))}
                className="w-full mt-1 px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm focus:border-green-500 focus:outline-none" />
            </div>
            <div>
              <label className="text-sm text-gray-500 dark:text-gray-400">{t('finishedGoods.location')}</label>
              <input value={form.location_code} onChange={e => setForm(f => ({ ...f, location_code: e.target.value }))}
                className="w-full mt-1 px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm focus:border-green-500 focus:outline-none" />
            </div>
          </div>
          <div className="grid grid-cols-3 gap-4">
            <div>
              <label className="text-sm text-gray-500 dark:text-gray-400">{t('finishedGoods.pallet')}</label>
              <input value={form.pallet_id} onChange={e => setForm(f => ({ ...f, pallet_id: e.target.value }))}
                className="w-full mt-1 px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm focus:border-green-500 focus:outline-none" />
            </div>
            <div>
              <label className="text-sm text-gray-500 dark:text-gray-400">{t('finishedGoods.weight')}</label>
              <input type="number" value={form.weight_kg} onChange={e => setForm(f => ({ ...f, weight_kg: e.target.value }))}
                className="w-full mt-1 px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm focus:border-green-500 focus:outline-none" />
            </div>
            <div>
              <label className="text-sm text-gray-500 dark:text-gray-400">{t('finishedGoods.boxes')}</label>
              <input type="number" value={form.boxes_count} onChange={e => setForm(f => ({ ...f, boxes_count: e.target.value }))}
                className="w-full mt-1 px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm focus:border-green-500 focus:outline-none" />
            </div>
          </div>
        </div>
        <div className="flex justify-end gap-3 mt-6">
          <button onClick={onClose} className="px-4 py-2 text-gray-500 dark:text-gray-400 hover:text-white text-sm">{t('finishedGoods.cancel')}</button>
          <button onClick={handleSubmit} disabled={saving}
            className="px-4 py-2 bg-green-600 text-white rounded-lg hover:bg-green-500 text-sm font-medium disabled:opacity-50">
            {saving ? t('finishedGoods.saving') : t('finishedGoods.registerEntry')}
          </button>
        </div>
      </div>
    </div>
  )
}
