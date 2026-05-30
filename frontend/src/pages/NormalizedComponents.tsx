/**
 * NormalizedComponents — Migration 132
 * Standard catalog components: springs, screws, dowels, bushings, etc.
 * Purchased from Fibro, Danly, Misumi, DIN Standard catalogs.
 */
import { useState, useEffect, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import {
  Package, Search, RefreshCw, AlertTriangle, Plus, ShoppingCart,
  TrendingDown, ChevronRight, BarChart3, Filter,
} from 'lucide-react'
import api, { getErrorMessage } from '../services/api'

 
type R = Record<string, any>

const CATEGORY_LABELS: Record<string, string> = {
  spring: 'Muelle', screw: 'Tornillo', dowel: 'Pasador',
  bushing: 'Casquillo', guide_pillar: 'Columna guia', guide_bush: 'Casquillo guia',
  ball_bearing: 'Jaula bolas', muelle: 'Muelle', tornillo: 'Tornillo',
  pasador: 'Pasador', casquillo: 'Casquillo', cilindro_gas: 'Cilindro gas',
  guia: 'Guia', sensor: 'Sensor', otro: 'Otro',
  troquel: 'Troquel', punzon: 'Punzon', inserto: 'Inserto',
  extractor: 'Extractor', placa: 'Placa',
}

const STOCK_STATUS_STYLES: Record<string, string> = {
  ok: 'bg-green-500/20 text-green-300',
  low: 'bg-yellow-500/20 text-yellow-300',
  warning: 'bg-orange-500/20 text-orange-300',
  critical: 'bg-red-500/20 text-red-300',
}

const STOCK_STATUS_LABELS: Record<string, string> = {
  ok: 'OK', low: 'Bajo', warning: 'Minimo', critical: 'Sin stock',
}

const COLOR_DOT: Record<string, string> = {
  green: 'bg-green-400', blue: 'bg-blue-400', red: 'bg-red-400', yellow: 'bg-yellow-400',
}

function formatEur(n: number): string {
  return n.toLocaleString('es-ES', { minimumFractionDigits: 2, maximumFractionDigits: 2 })
}

interface CreateModalProps {
  open: boolean
  onClose: () => void
  onCreated: () => void
  categories: string[]
  manufacturers: string[]
}

function CreateModal({ open, onClose, onCreated, categories, manufacturers }: CreateModalProps) {
  const { t } = useTranslation()
  const [form, setForm] = useState<R>({
    internal_code: '', name: '', description: '', component_category: 'spring',
    manufacturer: '', catalog_reference: '', dimensions: '', material: '',
    load_capacity: '', color_code: '', unit_price_eur: '',
    min_order_qty: 1, current_stock: 0, min_stock_global: 0, reorder_point: 5,
    is_consumable: false, is_standard_market: true,
  })
  const [saving, setSaving] = useState(false)
  const [error, setError] = useState('')

  if (!open) return null

  const handleSave = async () => {
    if (!form.internal_code || !form.name) {
      setError(t('normalizedComponents.codigoYNombreObligatorios'))
      return
    }
    setSaving(true)
    setError('')
    try {
      await api.post('/normalized-components/', {
        ...form,
        unit_price_eur: form.unit_price_eur ? parseFloat(form.unit_price_eur) : null,
        current_stock: parseInt(form.current_stock) || 0,
        min_stock_global: parseInt(form.min_stock_global) || 0,
        reorder_point: parseInt(form.reorder_point) || 5,
        min_order_qty: parseInt(form.min_order_qty) || 1,
      })
      onCreated()
      onClose()
    } catch (err) {
      setError(getErrorMessage(err))
    } finally {
      setSaving(false)
    }
  }

  const set = (k: string, v: string | boolean | number) => setForm(prev => ({ ...prev, [k]: v }))

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/60 backdrop-blur-sm">
      <div className="bg-gray-900 border border-gray-700 rounded-2xl shadow-2xl w-full max-w-2xl mx-4 max-h-[90vh] overflow-y-auto">
        <div className="flex items-center justify-between px-6 py-4 border-b border-gray-800">
          <h2 className="text-lg font-bold text-white flex items-center gap-2">
            <Plus size={20} className="text-blue-400" /> {t('normalizedComponents.nuevoComponente')}
          </h2>
          <button onClick={onClose} className="p-1 hover:bg-gray-800 rounded-lg text-gray-500 dark:text-gray-400">&times;</button>
        </div>
        <div className="p-6 space-y-4">
          {error && <div className="bg-red-500/10 border border-red-500/30 rounded-lg p-3 text-red-300 text-sm">{error}</div>}

          <div className="grid grid-cols-2 gap-4">
            <div>
              <label className="block text-sm font-medium text-gray-300 mb-1">{t('normalizedComponents.codigoInterno')} *</label>
              <input type="text" value={form.internal_code} onChange={e => set('internal_code', e.target.value)}
                placeholder="FIBRO-2067.13.025" className="w-full px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm" />
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-300 mb-1">{t('normalizedComponents.nombre')} *</label>
              <input type="text" value={form.name} onChange={e => set('name', e.target.value)}
                className="w-full px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm" />
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-300 mb-1">{t('normalizedComponents.categoria')}</label>
              <select value={form.component_category} onChange={e => set('component_category', e.target.value)}
                className="w-full px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm">
                {categories.map(c => <option key={c} value={c}>{CATEGORY_LABELS[c] || c}</option>)}
              </select>
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-300 mb-1">{t('normalizedComponents.fabricante')}</label>
              <input type="text" value={form.manufacturer} onChange={e => set('manufacturer', e.target.value)}
                placeholder={t('normalizedComponents.mfrPlaceholder')} list="mfr-list"
                className="w-full px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm" />
              <datalist id="mfr-list">
                {manufacturers.map(m => <option key={m} value={m} />)}
              </datalist>
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-300 mb-1">{t('normalizedComponents.refCatalogo')}</label>
              <input type="text" value={form.catalog_reference} onChange={e => set('catalog_reference', e.target.value)}
                className="w-full px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm" />
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-300 mb-1">{t('normalizedComponents.dimensiones')}</label>
              <input type="text" value={form.dimensions} onChange={e => set('dimensions', e.target.value)}
                placeholder="D25 x L64mm" className="w-full px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm" />
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-300 mb-1">{t('normalizedComponents.material')}</label>
              <input type="text" value={form.material} onChange={e => set('material', e.target.value)}
                className="w-full px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm" />
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-300 mb-1">{t('normalizedComponents.precioUnitario')}</label>
              <input type="number" step="0.01" value={form.unit_price_eur} onChange={e => set('unit_price_eur', e.target.value)}
                className="w-full px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm" />
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-300 mb-1">{t('normalizedComponents.stockActual')}</label>
              <input type="number" value={form.current_stock} onChange={e => set('current_stock', e.target.value)}
                className="w-full px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm" />
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-300 mb-1">{t('normalizedComponents.stockMinimo')}</label>
              <input type="number" value={form.min_stock_global} onChange={e => set('min_stock_global', e.target.value)}
                className="w-full px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm" />
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-300 mb-1">{t('normalizedComponents.puntoReposicion')}</label>
              <input type="number" value={form.reorder_point} onChange={e => set('reorder_point', e.target.value)}
                className="w-full px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm" />
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-300 mb-1">{t('normalizedComponents.cantidadMinimaPedido')}</label>
              <input type="number" value={form.min_order_qty} onChange={e => set('min_order_qty', e.target.value)}
                className="w-full px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm" />
            </div>
          </div>

          <div>
            <label className="block text-sm font-medium text-gray-300 mb-1">{t('normalizedComponents.descripcion')}</label>
            <textarea value={form.description} onChange={e => set('description', e.target.value)} rows={2}
              className="w-full px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm resize-none" />
          </div>

          <div className="flex justify-end gap-3 pt-2">
            <button onClick={onClose} className="px-4 py-2 text-sm text-gray-500 dark:text-gray-400 hover:bg-gray-800 rounded-lg">{t('normalizedComponents.cancelar')}</button>
            <button onClick={handleSave} disabled={saving}
              className="flex items-center gap-2 px-5 py-2 bg-blue-600 text-white rounded-lg text-sm font-medium hover:bg-blue-700 disabled:opacity-50">
              {saving ? <RefreshCw size={14} className="animate-spin" /> : <Plus size={14} />}
              {saving ? t('normalizedComponents.guardando') : t('normalizedComponents.crear')}
            </button>
          </div>
        </div>
      </div>
    </div>
  )
}

export default function NormalizedComponents() {
  const { t } = useTranslation()
  const [items, setItems] = useState<R[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')
  const [search, setSearch] = useState('')
  const [filterCategory, setFilterCategory] = useState('')
  const [filterManufacturer, setFilterManufacturer] = useState('')
  const [lowStockOnly, setLowStockOnly] = useState(false)
  const [categories, setCategories] = useState<string[]>([])
  const [manufacturers, setManufacturers] = useState<string[]>([])
  const [showCreate, setShowCreate] = useState(false)
  const [lowStockCount, setLowStockCount] = useState(0)

  const loadData = useCallback(async () => {
    setLoading(true)
    setError('')
    try {
      const params: R = {}
      if (search) params.search = search
      if (filterCategory) params.category = filterCategory
      if (filterManufacturer) params.manufacturer = filterManufacturer
      if (lowStockOnly) params.low_stock_only = true

      const [itemsRes, catsRes] = await Promise.all([
        api.get('/normalized-components/', { params }),
        api.get('/normalized-components/categories'),
      ])
      setItems(itemsRes.data || [])
      setCategories(catsRes.data?.categories || [])
      setManufacturers(catsRes.data?.manufacturers || [])
      setLowStockCount((itemsRes.data || []).filter((i: R) => i.stock_status !== 'ok').length)
    } catch (err) {
      setError(getErrorMessage(err))
    } finally {
      setLoading(false)
    }
  }, [search, filterCategory, filterManufacturer, lowStockOnly])

  useEffect(() => { loadData() }, [loadData])

  const totalValue = items.reduce((sum, i) => sum + (i.unit_price_eur || 0) * (i.current_stock || 0), 0)

  return (
    <div className="min-h-screen bg-gray-950 text-white p-6 space-y-6">
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-2xl font-bold flex items-center gap-2">
            <Package className="text-blue-400" />
            {t('normalizedComponents.title', 'Componentes Normalizados')}
          </h1>
          <p className="text-sm text-gray-500 dark:text-gray-400 mt-1">{t('normalizedComponents.subtitle')}</p>
        </div>
        <div className="flex items-center gap-2">
          <button onClick={() => setShowCreate(true)}
            className="px-3 py-2 text-sm rounded-lg bg-blue-500/20 text-blue-300 hover:bg-blue-500/30 flex items-center gap-1">
            <Plus size={14} /> {t('normalizedComponents.nuevo')}
          </button>
          <button onClick={loadData} className="p-2 rounded-lg bg-gray-800 hover:bg-gray-700" aria-label={t('normalizedComponents.actualizar')}>
            <RefreshCw size={16} className={loading ? 'animate-spin' : ''} />
          </button>
        </div>
      </div>

      {error && <div className="bg-red-500/10 border border-red-500/30 rounded-lg p-3 text-red-300 text-sm">{error}</div>}

      {/* KPI cards */}
      <div className="grid grid-cols-2 md:grid-cols-4 gap-4">
        <div className="rounded-xl border bg-gradient-to-br from-blue-500/20 to-blue-600/5 border-blue-500/30 p-4">
          <div className="flex items-center gap-3">
            <Package size={20} className="text-blue-400" />
            <span className="text-sm text-gray-500 dark:text-gray-400">{t('normalizedComponents.totalReferencias')}</span>
          </div>
          <div className="mt-2 text-2xl font-bold text-white">{items.length}</div>
        </div>
        <div className="rounded-xl border bg-gradient-to-br from-red-500/20 to-red-600/5 border-red-500/30 p-4">
          <div className="flex items-center gap-3">
            <TrendingDown size={20} className="text-red-400" />
            <span className="text-sm text-gray-500 dark:text-gray-400">{t('normalizedComponents.bajoStock')}</span>
          </div>
          <div className="mt-2 text-2xl font-bold text-white">{lowStockCount}</div>
        </div>
        <div className="rounded-xl border bg-gradient-to-br from-purple-500/20 to-purple-600/5 border-purple-500/30 p-4">
          <div className="flex items-center gap-3">
            <BarChart3 size={20} className="text-purple-400" />
            <span className="text-sm text-gray-500 dark:text-gray-400">{t('normalizedComponents.valorStock')}</span>
          </div>
          <div className="mt-2 text-2xl font-bold text-white">{formatEur(totalValue)} EUR</div>
        </div>
        <div className="rounded-xl border bg-gradient-to-br from-green-500/20 to-green-600/5 border-green-500/30 p-4">
          <div className="flex items-center gap-3">
            <ShoppingCart size={20} className="text-green-400" />
            <span className="text-sm text-gray-500 dark:text-gray-400">{t('normalizedComponents.fabricantes')}</span>
          </div>
          <div className="mt-2 text-2xl font-bold text-white">{manufacturers.length}</div>
        </div>
      </div>

      {/* Filters */}
      <div className="flex flex-wrap gap-3 items-center">
        <div className="relative flex-1 min-w-[200px]">
          <Search size={14} className="absolute left-3 top-1/2 -translate-y-1/2 text-gray-600 dark:text-gray-300" />
          <input type="text" placeholder={t('normalizedComponents.buscarPorCodigoNombreCatalogo')}
            value={search} onChange={e => setSearch(e.target.value)}
            className="w-full pl-9 pr-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-white placeholder-gray-500 focus:border-blue-500 focus:outline-none" />
        </div>
        <select value={filterCategory} onChange={e => setFilterCategory(e.target.value)}
          className="px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-white">
          <option value="">{t('normalizedComponents.todasCategorias')}</option>
          {categories.map(c => <option key={c} value={c}>{CATEGORY_LABELS[c] || c}</option>)}
        </select>
        <select value={filterManufacturer} onChange={e => setFilterManufacturer(e.target.value)}
          className="px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-white">
          <option value="">{t('normalizedComponents.todosFabricantes')}</option>
          {manufacturers.map(m => <option key={m} value={m}>{m}</option>)}
        </select>
        <label className="flex items-center gap-2 text-sm text-gray-500 dark:text-gray-400 cursor-pointer select-none">
          <input type="checkbox" checked={lowStockOnly} onChange={e => setLowStockOnly(e.target.checked)}
            className="rounded border-gray-600 bg-gray-800" />
          <Filter size={14} /> {t('normalizedComponents.soloBajoStock')}
        </label>
      </div>

      {/* Low stock alert */}
      {lowStockCount > 0 && !lowStockOnly && (
        <div className="bg-orange-900/30 border border-orange-500/40 rounded-xl p-4 flex items-center gap-3">
          <AlertTriangle className="text-orange-400 flex-shrink-0" size={24} />
          <div>
            <p className="font-semibold text-orange-300">{lowStockCount} {t('normalizedComponents.referenciasDebajoPunto')}</p>
            <p className="text-sm text-orange-400 mt-0.5">{t('normalizedComponents.revisarPedidos')}</p>
          </div>
          <button onClick={() => setLowStockOnly(true)}
            className="ml-auto px-3 py-1.5 text-sm bg-orange-500/20 rounded-lg hover:bg-orange-500/30 text-orange-300 flex items-center gap-1">
            {t('normalizedComponents.verTodas')} <ChevronRight size={14} />
          </button>
        </div>
      )}

      {/* Table */}
      <div className="bg-gray-900/50 border border-gray-800 rounded-xl overflow-hidden">
        <table className="w-full text-sm">
          <thead>
            <tr className="border-b border-gray-800 text-gray-500 dark:text-gray-400">
              <th className="text-left px-4 py-3 font-medium">{t('normalizedComponents.codigo')}</th>
              <th className="text-left px-4 py-3 font-medium">{t('normalizedComponents.nombre')}</th>
              <th className="text-left px-4 py-3 font-medium">{t('normalizedComponents.categoria')}</th>
              <th className="text-left px-4 py-3 font-medium">{t('normalizedComponents.fabricante')}</th>
              <th className="text-left px-4 py-3 font-medium">{t('normalizedComponents.dimensiones')}</th>
              <th className="text-center px-3 py-3 font-medium">{t('normalizedComponents.color')}</th>
              <th className="text-right px-4 py-3 font-medium">{t('normalizedComponents.precio')}</th>
              <th className="text-center px-4 py-3 font-medium">{t('normalizedComponents.stock')}</th>
              <th className="text-center px-4 py-3 font-medium">{t('normalizedComponents.min')}</th>
              <th className="text-center px-4 py-3 font-medium">{t('normalizedComponents.estado')}</th>
            </tr>
          </thead>
          <tbody>
            {items.map((item: R) => (
              <tr key={item.id} className="border-b border-gray-800/50 hover:bg-gray-800/30 transition-colors">
                <td className="px-4 py-3 font-mono text-xs text-blue-300 font-semibold">{item.internal_code}</td>
                <td className="px-4 py-3 text-white">{item.name}</td>
                <td className="px-4 py-3 text-gray-500 dark:text-gray-400">{CATEGORY_LABELS[item.component_category] || item.component_category}</td>
                <td className="px-4 py-3 text-gray-300">{item.manufacturer || '-'}</td>
                <td className="px-4 py-3 text-gray-500 dark:text-gray-400 text-xs">{item.dimensions || '-'}</td>
                <td className="px-3 py-3 text-center">
                  {item.color_code ? (
                    <span className={`inline-block w-4 h-4 rounded-full ${COLOR_DOT[item.color_code] || 'bg-gray-500'}`}
                      title={item.color_code} />
                  ) : '-'}
                </td>
                <td className="px-4 py-3 text-right text-gray-300">
                  {item.unit_price_eur != null ? formatEur(item.unit_price_eur) + ' EUR' : '-'}
                </td>
                <td className="px-4 py-3 text-center font-semibold text-white">{item.current_stock ?? 0}</td>
                <td className="px-4 py-3 text-center text-gray-600 dark:text-gray-300">{item.min_stock_global ?? 0}</td>
                <td className="px-4 py-3 text-center">
                  <span className={`px-2 py-0.5 rounded-full text-xs font-medium ${STOCK_STATUS_STYLES[item.stock_status] || STOCK_STATUS_STYLES.ok}`}>
                    {STOCK_STATUS_LABELS[item.stock_status] || 'OK'}
                  </span>
                </td>
              </tr>
            ))}
            {items.length === 0 && !loading && (
              <tr>
                <td colSpan={10} className="text-center py-12 text-gray-600 dark:text-gray-300">
                  {t('normalizedComponents.noEncontrados')}
                </td>
              </tr>
            )}
          </tbody>
        </table>
      </div>

      {loading && (
        <div className="text-center py-8 text-gray-600 dark:text-gray-300">{t('normalizedComponents.cargando')}</div>
      )}

      <CreateModal
        open={showCreate}
        onClose={() => setShowCreate(false)}
        onCreated={loadData}
        categories={categories.length > 0 ? categories : ['spring', 'screw', 'dowel', 'bushing', 'guide_pillar', 'guide_bush', 'ball_bearing']}
        manufacturers={manufacturers}
      />
    </div>
  )
}
