/**
 * SparePartsInventory — Inventario de Recambios con Lotes (lot_id)
 *
 * Funcionalidades:
 * - Tabla con columna lot_id (200px)
 * - Filtro dropdown por lote (GET /lots)
 * - Edición inline/modal de lot_id (PATCH /spare-parts/{id})
 * - IATF 3.2: Trazabilidad por lote obligatoria
 * - RLS: Filtrado por company_id
 * - i18n: ES/EN/CA/PT
 */

import { useState, useEffect, useMemo, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import { useNavigate } from 'react-router-dom'
import {
  Package, Search, RefreshCw, Filter, Edit2, Save, X,
  AlertTriangle, ChevronRight, ArrowLeft
} from 'lucide-react'
import api, { getErrorMessage, spareParts } from '../services/api'
import { useAuth } from '../contexts/AuthContext'
import { logger } from '../utils/logger'

interface SparePartInventoryItem {
  id: string
  company_id?: number
  spare_code?: string
  v64_code?: string
  component_name?: string
  component_category?: string
  lot_id?: string | null
  status: string
  location_id?: string
  quantity?: number
  min_stock?: number
  cost_total_live_eur?: number | null
  die_number?: string
  position_code?: string
  wear_class?: string
  created_at?: string
}

interface LotOption {
  id: string
  lot_code?: string
  lot_number?: string
  name?: string
  created_at?: string
  item_count?: number
}

const STATUS_COLORS: Record<string, string> = {
  disponible: 'bg-green-500/20 text-green-300',
  pendiente_calidad: 'bg-amber-500/20 text-amber-300',
  en_afilado: 'bg-yellow-500/20 text-yellow-300',
  en_reparacion: 'bg-orange-500/20 text-orange-300',
  en_subcontratacion: 'bg-purple-500/20 text-purple-300',
  en_metrologia: 'bg-cyan-500/20 text-cyan-300',
  cuarentena: 'bg-red-500/20 text-red-300',
  chatarra: 'bg-gray-500/20 text-gray-400',
}

const STATUS_LABELS: Record<string, string> = {
  disponible: 'Disponible',
  pendiente_calidad: 'Pend. Calidad',
  en_afilado: 'En afilado',
  en_reparacion: 'En reparacion',
  en_subcontratacion: 'Subcontrata',
  en_metrologia: 'Metrologia',
  cuarentena: 'Cuarentena',
  chatarra: 'Chatarra',
}

function formatEur(value: number | null | undefined): string {
  if (value == null || value === 0) return '-'
  return Number(value).toLocaleString('es-ES', { minimumFractionDigits: 2, maximumFractionDigits: 2 })
}

interface EditingCell {
  itemId: string
  value: string
}

export default function SparePartsInventory() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const { user } = useAuth()

  const [items, setItems] = useState<SparePartInventoryItem[]>([])
  const [lots, setLots] = useState<LotOption[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [searchTerm, setSearchTerm] = useState('')
  const [selectedLotId, setSelectedLotId] = useState<string | null>(null)
  const [editingCell, setEditingCell] = useState<EditingCell | null>(null)
  const [savingIds, setSavingIds] = useState<Set<string>>(new Set())

  // Cargar inventario
  useEffect(() => {
    loadInventory()
  }, [])

  // Cargar lotes
  useEffect(() => {
    loadLots()
  }, [])

  const loadInventory = async () => {
    try {
      setLoading(true)
      setError(null)
      const response = await api.get('/spare-parts/', { params: { page_size: 500 } })
      const data = Array.isArray(response.data) ? response.data : response.data?.items || []

      // RLS: Filtrar por company_id del usuario
      const filtered = data.filter((item: SparePartInventoryItem) =>
        !item.company_id || item.company_id === user?.company_id
      )

      setItems(filtered)
    } catch (e) {
      const msg = getErrorMessage(e)
      setError(msg)
      logger.error('[SparePartsInventory] Error cargando inventario:', msg)
    } finally {
      setLoading(false)
    }
  }

  const loadLots = async () => {
    try {
      const response = await api.get('/raw-materials/lots', { params: { page_size: 500 } })
      const data = Array.isArray(response.data) ? response.data : response.data?.items || []
      setLots(data)
    } catch (e) {
      logger.warn('[SparePartsInventory] No se pudieron cargar lotes:', getErrorMessage(e))
      setLots([])
    }
  }

  // Filtrar por búsqueda + lote
  const filteredItems = useMemo(() => {
    let result = [...items]

    if (searchTerm.trim()) {
      const term = searchTerm.toLowerCase()
      result = result.filter(item =>
        (item.v64_code?.toLowerCase().includes(term)) ||
        (item.spare_code?.toLowerCase().includes(term)) ||
        (item.component_name?.toLowerCase().includes(term)) ||
        (item.position_code?.toLowerCase().includes(term))
      )
    }

    if (selectedLotId) {
      result = result.filter(item => item.lot_id === selectedLotId)
    }

    return result
  }, [items, searchTerm, selectedLotId])

  const handleEditLot = useCallback((itemId: string, currentLot: string | null | undefined) => {
    setEditingCell({ itemId, value: currentLot || '' })
  }, [])

  const handleSaveLot = useCallback(async (itemId: string) => {
    if (!editingCell || editingCell.itemId !== itemId) return

    const newLotId = editingCell.value.trim() || null
    const item = items.find(i => i.id === itemId)
    if (!item || item.lot_id === newLotId) {
      setEditingCell(null)
      return
    }

    setSavingIds(prev => new Set(prev).add(itemId))
    try {
      await spareParts.patch(itemId, { lot_id: newLotId })

      // Actualizar localmente
      setItems(prev => prev.map(i =>
        i.id === itemId ? { ...i, lot_id: newLotId } : i
      ))

      setEditingCell(null)
      logger.dev.log(`[SparePartsInventory] Lote actualizado: ${itemId}`)
    } catch (e) {
      const msg = getErrorMessage(e)
      alert(t('spareParts.lotUpdateFailed') || 'Error al actualizar lote')
      logger.error('[SparePartsInventory] Error guardando lote:', msg)
    } finally {
      setSavingIds(prev => {
        const next = new Set(prev)
        next.delete(itemId)
        return next
      })
    }
  }, [editingCell, items, t])

  const handleCancelEdit = useCallback(() => {
    setEditingCell(null)
  }, [])

  const handleRefresh = useCallback(() => {
    loadInventory()
    loadLots()
  }, [])

  const lotLabelMap = useMemo(() => {
    const map: Record<string, string> = {}
    lots.forEach(lot => {
      map[lot.id] = lot.lot_code || lot.lot_number || lot.name || lot.id
    })
    return map
  }, [lots])

  if (loading) {
    return (
      <div className="container mx-auto p-6 max-w-7xl">
        <div className="flex items-center gap-2 py-8 text-gray-600">
          <div className="w-4 h-4 border-2 border-gray-300 border-t-paver-gold rounded-full animate-spin" />
          Cargando inventario...
        </div>
      </div>
    )
  }

  return (
    <div className="container mx-auto p-6 max-w-7xl space-y-4">
      {/* Header */}
      <div className="flex items-center justify-between gap-4 mb-6">
        <div className="flex items-center gap-3">
          <button
            onClick={() => navigate('/spare-parts')}
            className="text-gray-600 hover:text-gray-700"
          >
            <ArrowLeft className="w-5 h-5" />
          </button>
          <h1 className="text-3xl font-bold text-gray-900 dark:text-white flex items-center gap-2">
            <Package className="w-8 h-8 text-paver-gold" />
            {t('spareParts.title', 'Inventario de Recambios')}
          </h1>
        </div>
        <button
          onClick={handleRefresh}
          className="inline-flex items-center gap-2 px-3 py-2 bg-paver-gold/10 hover:bg-paver-gold/20 text-paver-gold rounded-md transition-colors"
        >
          <RefreshCw className="w-4 h-4" />
          {t('common.refresh', 'Actualizar')}
        </button>
      </div>

      {error && (
        <div className="bg-red-50 dark:bg-red-900/20 border-l-4 border-red-500 p-4 text-red-700 dark:text-red-400">
          <div className="flex items-center gap-2">
            <AlertTriangle className="w-4 h-4" />
            {error}
          </div>
        </div>
      )}

      {/* Filtros */}
      <div className="bg-white dark:bg-gray-900 border border-gray-200 dark:border-gray-800 rounded-lg p-4 space-y-4">
        <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
          {/* Búsqueda */}
          <div>
            <label className="text-xs font-semibold text-gray-600 dark:text-gray-400 uppercase mb-2 block">
              {t('common.search', 'Búsqueda')}
            </label>
            <div className="relative">
              <Search className="absolute left-3 top-2.5 w-4 h-4 text-gray-400" />
              <input
                type="text"
                placeholder={t('spareParts.searchPlaceholder', 'Buscar por código o componente...')}
                value={searchTerm}
                onChange={e => setSearchTerm(e.target.value)}
                className="w-full pl-9 pr-3 py-2 border border-gray-300 dark:border-gray-700 rounded-md bg-white dark:bg-gray-800 text-gray-900 dark:text-white focus:outline-none focus:ring-2 focus:ring-paver-gold"
              />
            </div>
          </div>

          {/* Filtro por lote */}
          <div>
            <label className="text-xs font-semibold text-gray-600 dark:text-gray-400 uppercase mb-2 block">
              <Filter className="w-3 h-3 inline mr-1" />
              {t('spareParts.filterByLot', 'Filtrar por lote')}
            </label>
            <select
              value={selectedLotId || ''}
              onChange={e => setSelectedLotId(e.target.value || null)}
              className="w-full px-3 py-2 border border-gray-300 dark:border-gray-700 rounded-md bg-white dark:bg-gray-800 text-gray-900 dark:text-white focus:outline-none focus:ring-2 focus:ring-paver-gold"
            >
              <option value="">{t('spareParts.selectLot', 'Todos los lotes')}</option>
              {lots.length === 0 && (
                <option disabled>{t('spareParts.noLotsFound', 'No hay lotes')}</option>
              )}
              {lots.map(lot => (
                <option key={lot.id} value={lot.id}>
                  {lot.lot_code || lot.lot_number || lot.name || lot.id}
                  {lot.item_count ? ` (${lot.item_count})` : ''}
                </option>
              ))}
            </select>
          </div>
        </div>
      </div>

      {/* Tabla de inventario */}
      <div className="bg-white dark:bg-gray-900 border border-gray-200 dark:border-gray-800 rounded-lg overflow-x-auto">
        <table className="w-full text-sm">
          <thead>
            <tr className="border-b border-gray-200 dark:border-gray-800 bg-gray-50 dark:bg-gray-800">
              <th className="text-left px-4 py-3 font-semibold text-gray-700 dark:text-gray-300">V6.4</th>
              <th className="text-left px-4 py-3 font-semibold text-gray-700 dark:text-gray-300">Componente</th>
              <th className="text-left px-4 py-3 font-semibold text-gray-700 dark:text-gray-300">Categoría</th>
              <th className="text-left px-4 py-3 font-semibold text-gray-700 dark:text-gray-300 w-48">
                {t('spareParts.lot', 'Lote')}
              </th>
              <th className="text-left px-4 py-3 font-semibold text-gray-700 dark:text-gray-300">Estado</th>
              <th className="text-left px-4 py-3 font-semibold text-gray-700 dark:text-gray-300">Cantidad</th>
              <th className="text-right px-4 py-3 font-semibold text-gray-700 dark:text-gray-300">Coste</th>
              <th className="text-center px-4 py-3 font-semibold text-gray-700 dark:text-gray-300">Acciones</th>
            </tr>
          </thead>
          <tbody>
            {filteredItems.length === 0 ? (
              <tr>
                <td colSpan={8} className="text-center py-12 text-gray-600 dark:text-gray-400">
                  {t('spareParts.noItems', 'No hay recambios')}
                </td>
              </tr>
            ) : (
              filteredItems.map(item => {
                const isEditing = editingCell?.itemId === item.id
                const isSaving = savingIds.has(item.id)

                return (
                  <tr key={item.id} className="border-b border-gray-200 dark:border-gray-800 hover:bg-gray-50 dark:hover:bg-gray-800/50 transition-colors">
                    {/* V6.4 Code */}
                    <td className="px-4 py-3 font-mono text-xs text-blue-600 dark:text-blue-400">
                      {item.v64_code || item.spare_code || '-'}
                    </td>

                    {/* Componente */}
                    <td className="px-4 py-3 text-gray-900 dark:text-white">
                      <button
                        onClick={() => navigate(`/spare-parts/${item.id}`)}
                        className="text-paver-gold hover:underline flex items-center gap-1"
                      >
                        {item.component_name || item.position_code || '—'}
                        <ChevronRight className="w-3 h-3" />
                      </button>
                    </td>

                    {/* Categoría */}
                    <td className="px-4 py-3 text-xs text-gray-600 dark:text-gray-400">
                      <span className="px-2 py-1 bg-gray-100 dark:bg-gray-800 rounded">
                        {item.component_category || '—'}
                      </span>
                    </td>

                    {/* Lote (editable) */}
                    <td className="px-4 py-3 w-48">
                      {isEditing ? (
                        <div className="flex items-center gap-2">
                          <input
                            type="text"
                            value={editingCell!.value}
                            onChange={e => setEditingCell({ ...editingCell!, value: e.target.value })}
                            placeholder={t('spareParts.lotNumber', 'ID lote')}
                            className="flex-1 px-2 py-1 text-xs border border-gray-300 dark:border-gray-600 rounded bg-white dark:bg-gray-700 text-gray-900 dark:text-white focus:outline-none focus:ring-1 focus:ring-paver-gold"
                            disabled={isSaving}
                            autoFocus
                          />
                          <button
                            onClick={() => handleSaveLot(item.id)}
                            disabled={isSaving}
                            className="text-green-600 hover:text-green-700 disabled:opacity-50"
                            title="Guardar"
                          >
                            <Save className="w-4 h-4" />
                          </button>
                          <button
                            onClick={handleCancelEdit}
                            disabled={isSaving}
                            className="text-gray-500 hover:text-gray-700 disabled:opacity-50"
                            title="Cancelar"
                          >
                            <X className="w-4 h-4" />
                          </button>
                        </div>
                      ) : (
                        <div className="flex items-center justify-between">
                          <span className="text-gray-900 dark:text-white font-mono text-xs">
                            {item.lot_id ? lotLabelMap[item.lot_id] || item.lot_id : '—'}
                          </span>
                          <button
                            onClick={() => handleEditLot(item.id, item.lot_id)}
                            className="text-gray-500 hover:text-paver-gold ml-2"
                            title={t('spareParts.editLot', 'Editar lote')}
                          >
                            <Edit2 className="w-3 h-3" />
                          </button>
                        </div>
                      )}
                    </td>

                    {/* Estado */}
                    <td className="px-4 py-3">
                      <span className={`px-2 py-1 rounded-full text-xs font-medium ${STATUS_COLORS[item.status] || 'bg-gray-100'}`}>
                        {STATUS_LABELS[item.status] || item.status}
                      </span>
                    </td>

                    {/* Cantidad */}
                    <td className="px-4 py-3 text-right text-gray-900 dark:text-white font-mono">
                      {item.quantity ?? '-'}
                    </td>

                    {/* Coste */}
                    <td className="px-4 py-3 text-right text-gray-900 dark:text-white font-mono text-xs">
                      {formatEur(item.cost_total_live_eur)} EUR
                    </td>

                    {/* Acciones */}
                    <td className="px-4 py-3 text-center">
                      <button
                        onClick={() => navigate(`/spare-parts/${item.id}`)}
                        className="text-paver-gold hover:text-paver-gold/80"
                        title="Ver detalles"
                      >
                        <ChevronRight className="w-4 h-4 mx-auto" />
                      </button>
                    </td>
                  </tr>
                )
              })
            )}
          </tbody>
        </table>
      </div>

      {/* Resumen */}
      <div className="bg-gray-50 dark:bg-gray-800 border border-gray-200 dark:border-gray-800 rounded-lg p-4">
        <div className="grid grid-cols-1 md:grid-cols-4 gap-4">
          <div>
            <p className="text-xs text-gray-600 dark:text-gray-400 uppercase font-semibold">{t('common.total', 'Total')}</p>
            <p className="text-2xl font-bold text-gray-900 dark:text-white">{filteredItems.length}</p>
          </div>
          <div>
            <p className="text-xs text-gray-600 dark:text-gray-400 uppercase font-semibold">
              {t('spareParts.available', 'Disponibles')}
            </p>
            <p className="text-2xl font-bold text-green-600 dark:text-green-400">
              {filteredItems.filter(i => i.status === 'disponible').length}
            </p>
          </div>
          <div>
            <p className="text-xs text-gray-600 dark:text-gray-400 uppercase font-semibold">
              {t('spareParts.noItems', 'Sin lote')}
            </p>
            <p className="text-2xl font-bold text-orange-600 dark:text-orange-400">
              {filteredItems.filter(i => !i.lot_id).length}
            </p>
          </div>
          <div>
            <p className="text-xs text-gray-600 dark:text-gray-400 uppercase font-semibold">
              {t('spareParts.totalValue', 'Valor total')}
            </p>
            <p className="text-2xl font-bold text-blue-600 dark:text-blue-400">
              {formatEur(filteredItems.reduce((s, i) => s + (i.cost_total_live_eur || 0), 0))} EUR
            </p>
          </div>
        </div>
      </div>
    </div>
  )
}
