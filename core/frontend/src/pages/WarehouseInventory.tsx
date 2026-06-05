/**
 * WarehouseInventory — Inventario completo de Almacén
 * Vista de TODAS las instancias fisicas de componentes con filtros avanzados.
 * Incluye resumen de Fabricación (OF, tiempos, subcontratacion).
 */
import { useState, useEffect, useCallback } from 'react'
import { useNavigate } from 'react-router-dom'
import { useTranslation } from 'react-i18next'
import {
  Warehouse, Search, RefreshCw, ChevronRight, Filter, Package,
  Clock, Wrench, ArrowUpDown, ChevronDown, Factory, Truck,
  AlertTriangle, Gauge, Ruler, BarChart3,
} from 'lucide-react'
import api, { getErrorMessage } from '../services/api'
import EntityLink from '../components/ui/EntityLink'

 
type R = Record<string, any>

const STATUS_OPTIONS = [
  { value: '', labelKey: 'warehouseInventory.allStatus' },
  { value: 'in_stock', labelKey: 'warehouseInventory.inStock' },
  { value: 'installed', labelKey: 'warehouseInventory.installed' },
  { value: 'in_maintenance', labelKey: 'warehouseInventory.inMaintenance' },
  { value: 'in_rework', labelKey: 'warehouseInventory.inRework' },
  { value: 'quality_hold', labelKey: 'warehouseInventory.qualityHold' },
  { value: 'discarded', labelKey: 'warehouseInventory.discarded' },
]

const CATEGORY_OPTIONS = [
  { value: '', labelKey: 'warehouseInventory.allCategories' },
  { value: 'punch', labelKey: 'warehouseInventory.punch' },
  { value: 'die', labelKey: 'warehouseInventory.die' },
  { value: 'spring', labelKey: 'warehouseInventory.spring' },
  { value: 'guide', labelKey: 'warehouseInventory.guide' },
  { value: 'cutting_edge', labelKey: 'warehouseInventory.cuttingEdge' },
  { value: 'ejector', labelKey: 'warehouseInventory.ejector' },
  { value: 'stripper', labelKey: 'warehouseInventory.stripper' },
  { value: 'holder', labelKey: 'warehouseInventory.holder' },
  { value: 'lift_pin', labelKey: 'warehouseInventory.liftPin' },
  { value: 'other', labelKey: 'warehouseInventory.other' },
]

const STATUS_COLORS: Record<string, string> = {
  in_stock: 'bg-green-500/20 text-green-300 border-green-500/30',
  installed: 'bg-blue-500/20 text-blue-300 border-blue-500/30',
  in_maintenance: 'bg-yellow-500/20 text-yellow-300 border-yellow-500/30',
  in_rework: 'bg-orange-500/20 text-orange-300 border-orange-500/30',
  quality_hold: 'bg-red-500/20 text-red-300 border-red-500/30',
  discarded: 'bg-gray-500/20 text-gray-400 border-gray-500/30',
}

const STATUS_LABELS: Record<string, string> = {
  in_stock: 'warehouseInventory.inStock',
  installed: 'warehouseInventory.installed',
  in_maintenance: 'warehouseInventory.inMaintenance',
  in_rework: 'warehouseInventory.inRework',
  quality_hold: 'warehouseInventory.qualityHoldShort',
  discarded: 'warehouseInventory.discarded',
}

const CATEGORY_LABELS: Record<string, string> = {
  punch: 'warehouseInventory.punch',
  die: 'warehouseInventory.die',
  spring: 'warehouseInventory.spring',
  guide: 'warehouseInventory.guide',
  cutting_edge: 'warehouseInventory.cuttingEdgeShort',
  ejector: 'warehouseInventory.ejector',
  stripper: 'warehouseInventory.stripper',
  holder: 'warehouseInventory.holder',
  lift_pin: 'warehouseInventory.liftPin',
  other: 'warehouseInventory.other',
}

const CATEGORY_ICONS: Record<string, string> = {
  punch: '🔩', die: '🧱', spring: '🔗', guide: '📐',
  cutting_edge: '🗡', ejector: '📌', stripper: '🛡', holder: '📦',
  lift_pin: '📍', other: '🔧',
}

function Badge({ text, className, t }: { text: string; className: string; t?: (key: string) => string }) {
  const label = t && text.startsWith('warehouseInventory.') ? t(text) : text
  return <span className={`px-2 py-0.5 rounded-full text-xs font-medium border ${className}`}>{label}</span>
}

function formatMinutes(min: number | null): string {
  if (!min) return '-'
  const h = Math.floor(min / 60)
  const m = Math.round(min % 60)
  return h > 0 ? `${h}h ${m}m` : `${m}m`
}

export default function WarehouseInventory() {
  const { t } = useTranslation()
  const navigate = useNavigate()

  const [items, setItems] = useState<R[]>([])
  const [total, setTotal] = useState(0)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')
  const [page, setPage] = useState(1)
  const pageSize = 50

  // Filters
  const [status, setStatus] = useState('')
  const [category, setCategory] = useState('')
  const [dieFilter, setDieFilter] = useState('')
  const [search, setSearch] = useState('')
  const [sortBy, setSortBy] = useState('barcode_id')
  const [sortDir, setSortDir] = useState<'asc' | 'desc'>('asc')
  const [showFilters, setShowFilters] = useState(false)

  // Expanded row for fabrication details
  const [expandedId, setExpandedId] = useState<string | null>(null)
  const [fabData, setFabData] = useState<R | null>(null)
  const [fabLoading, setFabLoading] = useState(false)

  const loadData = useCallback(async () => {
    setLoading(true)
    setError('')
    try {
      const params: R = { page, page_size: pageSize, sort_by: sortBy, sort_dir: sortDir }
      if (status) params.status = status
      if (category) params.category = category
      if (dieFilter) params.die_id = dieFilter
      if (search) params.search = search
      const res = await api.get('/components/instances/warehouse', { params })
      setItems(res.data.items || [])
      setTotal(res.data.total || 0)
    } catch (err) {
      setError(getErrorMessage(err))
    } finally {
      setLoading(false)
    }
  }, [page, pageSize, status, category, dieFilter, search, sortBy, sortDir])

  useEffect(() => { loadData() }, [loadData])

  const loadFabrication = useCallback(async (instanceId: string) => {
    if (expandedId === instanceId) {
      setExpandedId(null)
      return
    }
    setExpandedId(instanceId)
    setFabLoading(true)
    setFabData(null)
    try {
      const res = await api.get(`/components/instances/${instanceId}/fabrication-history`)
      setFabData(res.data)
    } catch {
      setFabData(null)
    } finally {
      setFabLoading(false)
    }
  }, [expandedId])

  const toggleSort = (col: string) => {
    if (sortBy === col) {
      setSortDir(d => d === 'asc' ? 'desc' : 'asc')
    } else {
      setSortBy(col)
      setSortDir('asc')
    }
  }

  const totalPages = Math.ceil(total / pageSize)

  // Summary counters
  const inStock = items.filter(i => i.status === 'in_stock').length
  const installed = items.filter(i => i.status === 'installed').length
  const withSubcontract = items.filter(i => (i.subcontracted_phases_count || 0) > 0).length

  return (
    <div className="space-y-4">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div className="flex items-center gap-3">
          <Warehouse size={24} className="text-cyan-400" />
          <div>
            <h1 className="text-2xl font-bold text-white">
              {t('warehouse.title', 'Inventario de Almacén')}
            </h1>
            <p className="text-sm text-gray-500 dark:text-gray-400">
              {t('warehouse.instancesRegistered', '{total} instancias fisicas registradas').replace('{total}', String(total))}
            </p>
          </div>
        </div>
        <div className="flex gap-2">
          <button
            onClick={() => setShowFilters(!showFilters)}
            className={`px-3 py-2 rounded-lg text-sm flex items-center gap-2 border transition-colors ${
              showFilters ? 'bg-cyan-500/20 border-cyan-500/40 text-cyan-300' : 'bg-gray-800 border-gray-700 text-gray-500 dark:text-gray-400 hover:text-white'
            }`}
          >
            <Filter size={14} /> {t('warehouse.filters', 'Filtros')}
          </button>
          <button
            onClick={() => { setPage(1); loadData() }}
            className="px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-sm text-gray-500 dark:text-gray-400 hover:text-white flex items-center gap-2"
          >
            <RefreshCw size={14} /> {t('warehouse.refresh', 'Actualizar')}
          </button>
        </div>
      </div>

      {/* Summary Cards */}
      <div className="grid grid-cols-2 sm:grid-cols-4 gap-3">
        <div className="bg-gray-900/50 border border-gray-800 rounded-xl p-3">
          <div className="flex items-center gap-2 text-gray-500 dark:text-gray-400 text-xs mb-1"><Package size={14} /> {t('warehouse.total', 'Total')}</div>
          <div className="text-xl font-bold text-white">{total}</div>
        </div>
        <div className="bg-gray-900/50 border border-green-500/20 rounded-xl p-3">
          <div className="flex items-center gap-2 text-green-400 text-xs mb-1"><Package size={14} /> {t('warehouse.inStock', 'En stock')}</div>
          <div className="text-xl font-bold text-green-300">{inStock}</div>
        </div>
        <div className="bg-gray-900/50 border border-blue-500/20 rounded-xl p-3">
          <div className="flex items-center gap-2 text-blue-400 text-xs mb-1"><Wrench size={14} /> {t('warehouse.installed', 'Montados')}</div>
          <div className="text-xl font-bold text-blue-300">{installed}</div>
        </div>
        <div className="bg-gray-900/50 border border-purple-500/20 rounded-xl p-3">
          <div className="flex items-center gap-2 text-purple-400 text-xs mb-1"><Truck size={14} /> {t('warehouse.withSubcontract', 'Con subcontrata')}</div>
          <div className="text-xl font-bold text-purple-300">{withSubcontract}</div>
        </div>
      </div>

      {/* Filters */}
      {showFilters && (
        <div className="bg-gray-900/50 border border-gray-800 rounded-xl p-4 grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-3">
          <div>
            <label className="text-xs text-gray-500 dark:text-gray-400 mb-1 block">{t('warehouseInventory.estado')}</label>
            <select value={status} onChange={e => { setStatus(e.target.value); setPage(1) }}
              className="w-full px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-sm text-white">
              {STATUS_OPTIONS.map(o => <option key={o.value} value={o.value}>{t(o.labelKey)}</option>)}
            </select>
          </div>
          <div>
            <label className="text-xs text-gray-500 dark:text-gray-400 mb-1 block">{t('warehouseInventory.category')}</label>
            <select value={category} onChange={e => { setCategory(e.target.value); setPage(1) }}
              className="w-full px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-sm text-white">
              {CATEGORY_OPTIONS.map(o => <option key={o.value} value={o.value}>{t(o.labelKey)}</option>)}
            </select>
          </div>
          <div>
            <label className="text-xs text-gray-500 dark:text-gray-400 mb-1 block">{t('warehouseInventory.searchLabel')}</label>
            <div className="relative">
              <Search size={14} className="absolute left-3 top-1/2 -translate-y-1/2 text-gray-600 dark:text-gray-300" />
              <input
                type="text" value={search}
                onChange={e => { setSearch(e.target.value); setPage(1) }}
                placeholder={t('warehouseInventory.searchPlaceholder')}
                className="w-full pl-9 pr-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-sm text-white placeholder-gray-600"
              />
            </div>
          </div>
          <div className="flex items-end">
            <button
              onClick={() => { setStatus(''); setCategory(''); setDieFilter(''); setSearch(''); setPage(1) }}
              className="w-full px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-sm text-gray-500 dark:text-gray-400 hover:text-white"
            >
              {t('warehouseInventory.clearFilters')}
            </button>
          </div>
        </div>
      )}

      {error && (
        <div className="bg-red-500/10 border border-red-500/30 rounded-xl p-3 text-sm text-red-400 flex items-center gap-2">
          <AlertTriangle size={16} /> {error}
        </div>
      )}

      {/* Table */}
      <div className="bg-gray-900/50 border border-gray-800 rounded-xl overflow-hidden">
        {loading ? (
          <div className="flex justify-center py-16">
            <RefreshCw size={24} className="animate-spin text-cyan-400" />
          </div>
        ) : items.length === 0 ? (
          <div className="text-center py-16 text-gray-600 dark:text-gray-300">
            <Package size={32} className="mx-auto mb-3 opacity-30" />
            <p>{t('warehouse.noComponents', 'No se encontraron componentes con los filtros actuales')}</p>
          </div>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="border-b border-gray-800 text-gray-500 dark:text-gray-400">
                  <th className="text-left px-3 py-3 font-medium w-6"></th>
                  <SortHeader label={t('warehouseInventory.codigo')} field="barcode_id" current={sortBy} dir={sortDir} onSort={toggleSort} />
                  <th className="text-left px-3 py-3 font-medium">{t('warehouseInventory.category')}</th>
                  <th className="text-left px-3 py-3 font-medium">{t('warehouseInventory.die')}</th>
                  <th className="text-left px-3 py-3 font-medium">{t('warehouseInventory.position')}</th>
                  <SortHeader label={t('warehouseInventory.estado')} field="status" current={sortBy} dir={sortDir} onSort={toggleSort} />
                  <th className="text-left px-3 py-3 font-medium">{t('warehouseInventory.batch')}</th>
                  <SortHeader label={t('warehouseInventory.length')} field="current_length_mm" current={sortBy} dir={sortDir} onSort={toggleSort} />
                  <SortHeader label={t('warehouseInventory.regrindCount')} field="regrind_count" current={sortBy} dir={sortDir} onSort={toggleSort} />
                  <SortHeader label={t('warehouseInventory.strokes')} field="total_strokes" current={sortBy} dir={sortDir} onSort={toggleSort} />
                  <th className="text-left px-3 py-3 font-medium">{t('warehouseInventory.manufacturing')}</th>
                  <th className="text-left px-3 py-3 font-medium">{t('warehouseInventory.location')}</th>
                  <th className="w-8"></th>
                </tr>
              </thead>
              <tbody>
                {items.map((item: R) => {
                  const isExpanded = expandedId === item.id
                  const nearRegrindLimit = item.max_regrind_cycles && item.regrind_count >= item.max_regrind_cycles * 0.8
                  const nearLengthLimit = item.minimum_safe_length_mm && item.current_length_mm &&
                    item.current_length_mm <= item.minimum_safe_length_mm * 1.1

                  return (
                    <>
                      <tr
                        key={item.id}
                        className={`border-b border-gray-800/50 hover:bg-gray-800/30 cursor-pointer transition-colors ${
                          isExpanded ? 'bg-gray-800/40' : ''
                        } ${nearRegrindLimit || nearLengthLimit ? 'border-l-2 border-l-amber-500' : ''}`}
                        onClick={() => loadFabrication(item.id)}
                      >
                        <td className="px-3 py-2.5 text-gray-600 dark:text-gray-300">
                          <ChevronDown size={14} className={`transition-transform ${isExpanded ? 'rotate-0' : '-rotate-90'}`} />
                        </td>
                        <td className="px-3 py-2.5">
                          <div className="font-mono text-xs text-cyan-300">{item.barcode_id}</div>
                          {item.smart_code_instance && (
                            <div className="font-mono text-[10px] text-gray-600 dark:text-gray-300">{item.smart_code_instance}</div>
                          )}
                        </td>
                        <td className="px-3 py-2.5">
                          <span className="text-xs" title={CATEGORY_LABELS[item.component_category] || item.component_category}>
                            {CATEGORY_ICONS[item.component_category] || '?'} {CATEGORY_LABELS[item.component_category] || item.component_category}
                          </span>
                        </td>
                        <td className="px-3 py-2.5">
                          <EntityLink type="die" id={item.die_id} label={item.die_number} />
                        </td>
                        <td className="px-3 py-2.5 font-mono text-xs">{item.position_code}-{item.revisión_code}</td>
                        <td className="px-3 py-2.5">
                          <Badge
                            text={STATUS_LABELS[item.status] || item.status}
                            className={STATUS_COLORS[item.status] || 'bg-gray-500/20 text-gray-500 dark:text-gray-400'}
                            t={t}
                          />
                        </td>
                        <td className="px-3 py-2.5 text-xs text-gray-300">{item.manufacturing_batch || '-'}</td>
                        <td className="px-3 py-2.5">
                          {item.current_length_mm != null ? (
                            <div className="flex items-center gap-1">
                              <Ruler size={12} className={nearLengthLimit ? 'text-amber-400' : 'text-gray-600 dark:text-gray-300'} />
                              <span className={nearLengthLimit ? 'text-amber-300 font-medium' : 'text-gray-300'}>
                                {Number(item.current_length_mm).toFixed(2)}
                              </span>
                              {item.nominal_length_mm != null && (
                                <span className="text-gray-600 text-[10px]">/ {Number(item.nominal_length_mm).toFixed(1)}</span>
                              )}
                            </div>
                          ) : '-'}
                        </td>
                        <td className="px-3 py-2.5">
                          {item.regrind_count != null ? (
                            <span className={nearRegrindLimit ? 'text-amber-300 font-bold' : 'text-gray-300'}>
                              {item.regrind_count}{item.max_regrind_cycles ? `/${item.max_regrind_cycles}` : ''}
                            </span>
                          ) : '-'}
                        </td>
                        <td className="px-3 py-2.5 text-gray-300">
                          {item.total_strokes != null ? Number(item.total_strokes).toLocaleString() : '-'}
                        </td>
                        <td className="px-3 py-2.5">
                          <div className="flex items-center gap-2">
                            {item.fabrication_of_number ? (
                              <span className="text-xs text-green-400 flex items-center gap-1">
                                <Factory size={12} /> {item.fabrication_of_number}
                              </span>
                            ) : (
                              <span className="text-xs text-gray-600">{t('warehouse.noMfgOrder')}</span>
                            )}
                            {(item.subcontracted_phases_count || 0) > 0 && (
                              <span className="text-xs text-purple-400 flex items-center gap-1" title="Fases subcontratadas">
                                <Truck size={11} /> {item.subcontracted_phases_count}
                              </span>
                            )}
                            {(item.total_machining_minutes || 0) > 0 && (
                              <span className="text-xs text-gray-600 dark:text-gray-300 flex items-center gap-1" title={t('warehouseInventory.tiempoTotalMecanizado')}>
                                <Clock size={11} /> {formatMinutes(item.total_machining_minutes)}
                              </span>
                            )}
                          </div>
                        </td>
                        <td className="px-3 py-2.5 text-xs text-gray-500 dark:text-gray-400">{item.location_name || '-'}</td>
                        <td className="px-3 py-2.5">
                          <ChevronRight size={14} className="text-gray-600" onClick={e => {
                            e.stopPropagation()
                            navigate(`/spare-parts/${item.id}`)
                          }} />
                        </td>
                      </tr>
                      {isExpanded && (
                        <tr key={`${item.id}-fab`}>
                          <td colSpan={13} className="bg-gray-950/50 border-b border-gray-800">
                            <FabricationPanel data={fabData} loading={fabLoading} instanceId={item.id} t={t} />
                          </td>
                        </tr>
                      )}
                    </>
                  )
                })}
              </tbody>
            </table>
          </div>
        )}
      </div>

      {/* Págination */}
      {totalPages > 1 && (
        <div className="flex items-center justify-between">
          <span className="text-sm text-gray-500 dark:text-gray-400">
            {t('warehouseInventory.page')} {page} {t('warehouseInventory.of')} {totalPages} ({total} {t('warehouseInventory.results')})
          </span>
          <div className="flex gap-1">
            <button
              onClick={() => setPage(p => Math.max(1, p - 1))}
              disabled={page === 1}
              className="px-3 py-1.5 bg-gray-800 border border-gray-700 rounded text-sm text-gray-500 dark:text-gray-400 hover:text-white disabled:opacity-30"
            >
              {t('warehouseInventory.previous')}
            </button>
            <button
              onClick={() => setPage(p => Math.min(totalPages, p + 1))}
              disabled={page === totalPages}
              className="px-3 py-1.5 bg-gray-800 border border-gray-700 rounded text-sm text-gray-500 dark:text-gray-400 hover:text-white disabled:opacity-30"
            >
              {t('warehouseInventory.next')}
            </button>
          </div>
        </div>
      )}
    </div>
  )
}


// --- Sortable Header ---
function SortHeader({ label, field, current, dir, onSort }: {
  label: string; field: string; current: string; dir: string; onSort: (f: string) => void
}) {
  const active = current === field
  return (
    <th
      className="text-left px-3 py-3 font-medium cursor-pointer hover:text-cyan-300 transition-colors select-none"
      onClick={() => onSort(field)}
    >
      <div className="flex items-center gap-1">
        {label}
        <ArrowUpDown size={12} className={active ? 'text-cyan-400' : 'text-gray-600'} />
        {active && <span className="text-[10px] text-cyan-400">{dir === 'asc' ? '↑' : '↓'}</span>}
      </div>
    </th>
  )
}


// --- Fabrication Detail Panel (expanded row) ---
 
function FabricationPanel({ data, loading, instanceId, t }: { data: R | null; loading: boolean; instanceId: string; t: any }) {
  const navigate = useNavigate()

  if (loading) {
    return (
      <div className="flex items-center justify-center py-8 text-gray-600 dark:text-gray-300">
        <RefreshCw size={16} className="animate-spin mr-2" /> {t('warehouse.loadingFabrication', 'Cargando historial de Fabricación...')}
      </div>
    )
  }

  if (!data) {
    return (
      <div className="text-center py-6 text-gray-600 dark:text-gray-300">
        {t('warehouse.noFabricationData', 'No hay datos de Fabricación disponibles para esta instancia')}
      </div>
    )
  }

  const ofs = data.manufacturing_orders || []
  const subcontracts = data.subcontracts || []
  const traceability = data.material_traceability || []
  const certificates = data.certificates || []

  return (
    <div className="p-4 space-y-4">
      {/* Instance info */}
      <div className="flex items-center gap-4 text-sm">
        <span className="text-gray-500 dark:text-gray-400">{t('warehouse.instance')}:</span>
        <span className="font-mono text-cyan-300">{data.instance?.barcode_id}</span>
        {data.instance?.manufacturing_batch && (
          <span className="text-gray-500 dark:text-gray-400">{t('warehouse.batch')}: <span className="text-white">{data.instance.manufacturing_batch}</span></span>
        )}
        <span className="text-gray-500 dark:text-gray-400">{t('warehouse.created')}: <span className="text-gray-300">
          {data.instance?.instance_created_at ? new Date(data.instance.instance_created_at).toLocaleDateString('es-ES') : '-'}
        </span></span>
      </div>

      {/* Manufacturing Orders */}
      {ofs.length > 0 ? (
        <div>
          <h4 className="text-sm font-semibold text-gray-300 flex items-center gap-2 mb-2">
            <Factory size={14} className="text-green-400" /> {t('warehouse.manufacturingOrders')} ({ofs.length})
          </h4>
          {ofs.map((of: R, idx: number) => (
            <div key={idx} className="bg-gray-900/80 border border-gray-800 rounded-lg p-3 mb-2">
              <div className="flex items-center justify-between mb-2">
                <div className="flex items-center gap-3">
                  <EntityLink type="manufacturing-order" id={of.of_id} label={of.of_number} />
                  <Badge
                    text={of.of_status}
                    className={of.of_status === 'completed' ? 'bg-green-500/20 text-green-300' : 'bg-blue-500/20 text-blue-300'}
                  />
                  <span className="text-xs text-gray-500 dark:text-gray-400">
                    {t('warehouse.method')}: <span className={of.manufacturing_method === 'subcontract' ? 'text-purple-300' : 'text-green-300'}>
                      {of.manufacturing_method === 'subcontract' ? t('warehouse.subcontracted') : t('warehouse.internal')}
                    </span>
                  </span>
                </div>
                <div className="flex items-center gap-4 text-xs text-gray-500 dark:text-gray-400">
                  <span><Clock size={12} className="inline mr-1" />{formatMinutes(of.total_actual_minutes)} real / {formatMinutes(of.total_estimated_minutes)} est.</span>
                  {of.total_cost > 0 && <span className="text-cyan-300">{Number(of.total_cost).toFixed(2)} EUR</span>}
                  {of.subcontracted_count > 0 && (
                    <span className="text-purple-300"><Truck size={12} className="inline mr-1" />{of.subcontracted_count} fases sub.</span>
                  )}
                </div>
              </div>

              {/* Phases */}
              {(of.phases || []).length > 0 && (
                <div className="mt-2">
                  <table className="w-full text-xs">
                    <thead>
                      <tr className="text-gray-600 dark:text-gray-300 border-b border-gray-800">
                        <th className="text-left py-1 px-2">#</th>
                        <th className="text-left py-1 px-2">{t('warehouse.phase')}</th>
                        <th className="text-left py-1 px-2">{t('warehouse.status')}</th>
                        <th className="text-left py-1 px-2">{t('warehouse.estimatedTime')}</th>
                        <th className="text-left py-1 px-2">{t('warehouse.actualTime')}</th>
                        <th className="text-left py-1 px-2">{t('warehouse.operator')}</th>
                        <th className="text-left py-1 px-2">{t('warehouse.subcontracted')}</th>
                        <th className="text-left py-1 px-2">{t('warehouse.cost')}</th>
                      </tr>
                    </thead>
                    <tbody>
                      {(of.phases as R[]).map((ph: R, pi: number) => (
                        <tr key={pi} className={`border-b border-gray-800/30 ${
                          ph.is_subcontracted ? 'bg-purple-500/5' : ''
                        }`}>
                          <td className="py-1.5 px-2 text-gray-600 dark:text-gray-300">{ph.sequence_order}</td>
                          <td className="py-1.5 px-2 text-gray-200">{ph.phase_name || ph.phase_code}</td>
                          <td className="py-1.5 px-2">
                            <span className={`${
                              ph.phase_status === 'completed' ? 'text-green-400' :
                              ph.phase_status === 'in_progress' ? 'text-blue-400' :
                              ph.phase_status === 'skipped' ? 'text-gray-600 dark:text-gray-300' : 'text-gray-500 dark:text-gray-400'
                            }`}>
                              {ph.phase_status}
                            </span>
                          </td>
                          <td className="py-1.5 px-2 text-gray-500 dark:text-gray-400">{formatMinutes(ph.estimated_minutes)}</td>
                          <td className="py-1.5 px-2 text-white font-medium">{formatMinutes(ph.actual_minutes)}</td>
                          <td className="py-1.5 px-2 text-gray-300">{ph.operator_name || '-'}</td>
                          <td className="py-1.5 px-2">
                            {ph.is_subcontracted ? (
                              <div>
                                <span className="text-purple-300">{ph.supplier_name || t('warehouse.yes')}</span>
                                {ph.subcontract_po_number && (
                                  <span className="text-gray-600 dark:text-gray-300 ml-1">({ph.subcontract_po_number})</span>
                                )}
                                {ph.subcontract_cost != null && (
                                  <span className="text-purple-400 ml-1">{Number(ph.subcontract_cost).toFixed(2)}EUR</span>
                                )}
                              </div>
                            ) : (
                              <span className="text-gray-600">-</span>
                            )}
                          </td>
                          <td className="py-1.5 px-2 text-cyan-300">
                            {ph.total_cost_eur != null ? `${Number(ph.total_cost_eur).toFixed(2)} EUR` : '-'}
                          </td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </div>
              )}
            </div>
          ))}
        </div>
      ) : (
        <div className="text-sm text-gray-600 dark:text-gray-300 flex items-center gap-2">
          <Factory size={14} className="text-gray-600" />
          {t('warehouse.noMfgOrders')}
        </div>
      )}

      {/* Subcontracting Orders */}
      {subcontracts.length > 0 && (
        <div>
          <h4 className="text-sm font-semibold text-gray-300 flex items-center gap-2 mb-2">
            <Truck size={14} className="text-purple-400" /> {t('warehouse.subcontracts')} ({subcontracts.length})
          </h4>
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-2">
            {subcontracts.map((sc: R, i: number) => (
              <div key={i} className="bg-purple-500/5 border border-purple-500/20 rounded-lg p-3 text-xs">
                <div className="flex justify-between items-start mb-1">
                  <span className="font-mono text-purple-300">{sc.order_code}</span>
                  <Badge text={sc.subcontract_status} className="bg-purple-500/20 text-purple-300" />
                </div>
                <div className="text-gray-300">{sc.supplier_name}</div>
                <div className="text-gray-500 dark:text-gray-400 mt-1">
                  {sc.service_type} | {sc.specification || '-'}
                </div>
                <div className="text-gray-500 dark:text-gray-400 mt-1">
                  {sc.quantity} uds x {Number(sc.unit_price_eur || 0).toFixed(2)} = <span className="text-purple-300">{Number(sc.total_eur || 0).toFixed(2)} EUR</span>
                </div>
                {sc.source_wo_number && (
                  <div className="text-gray-600 dark:text-gray-300 mt-1">{t('warehouse.workOrder')}: {sc.source_wo_number}</div>
                )}
              </div>
            ))}
          </div>
        </div>
      )}

      {/* Material Traceability */}
      {traceability.length > 0 && (
        <div>
          <h4 className="text-sm font-semibold text-gray-300 flex items-center gap-2 mb-2">
            <Gauge size={14} className="text-orange-400" /> {t('warehouse.materialTraceability')}
          </h4>
          <div className="grid grid-cols-1 sm:grid-cols-3 gap-2">
            {traceability.map((mt: R, i: number) => (
              <div key={i} className="bg-gray-900/80 border border-gray-800 rounded-lg p-3 text-xs space-y-1">
                {mt.material_code && <div><span className="text-gray-600 dark:text-gray-300">{t('warehouse.material')}:</span> <span className="text-white">{mt.material_code}</span></div>}
                {mt.heat_lot && <div><span className="text-gray-600 dark:text-gray-300">{t('warehouse.heatLot')}:</span> <span className="text-white">{mt.heat_lot}</span></div>}
                {mt.hardness_hrc != null && <div><span className="text-gray-600 dark:text-gray-300">{t('warehouse.hardness')}:</span> <span className="text-orange-300">{mt.hardness_hrc} HRC</span></div>}
                {mt.thermal_treatment_type && mt.thermal_treatment_type !== 'none' && (
                  <div><span className="text-gray-600 dark:text-gray-300">{t('warehouse.thermalTreatment')}:</span> <span className="text-red-300">{mt.thermal_treatment_type}</span>
                    {mt.thermal_validated && <span className="text-green-400 ml-1">✓</span>}
                  </div>
                )}
                {mt.spectrometry_verified && <div className="text-green-400">{t('warehouse.spectrometryVerified')}</div>}
              </div>
            ))}
          </div>
        </div>
      )}

      {/* Certificates */}
      {certificates.length > 0 && (
        <div>
          <h4 className="text-sm font-semibold text-gray-300 flex items-center gap-2 mb-2">
            <BarChart3 size={14} className="text-cyan-400" /> {t('warehouse.certificates')} ({certificates.length})
          </h4>
          <div className="flex flex-wrap gap-2">
            {certificates.map((cert: R, i: number) => (
              <div key={i} className="bg-gray-900/80 border border-gray-800 rounded-lg px-3 py-2 text-xs flex items-center gap-2">
                <span className={cert.result_ok ? 'text-green-400' : 'text-red-400'}>{cert.result_ok ? '✓' : '✗'}</span>
                <span className="text-gray-300">{cert.certificate_type}</span>
                <span className="text-gray-600 dark:text-gray-300">|</span>
                <span className="text-gray-500 dark:text-gray-400">{cert.supplier_name}</span>
                {cert.certificate_code && <span className="text-cyan-400 font-mono">{cert.certificate_code}</span>}
              </div>
            ))}
          </div>
        </div>
      )}

      {/* Link to full detail */}
      <div className="text-right">
        <button
          onClick={() => navigate(`/spare-parts/${instanceId}`)}
          className="text-xs text-cyan-400 hover:text-cyan-300 underline decoration-dotted"
        >
          {t('warehouse.viewFullDetail')} →
        </button>
      </div>
    </div>
  )
}
