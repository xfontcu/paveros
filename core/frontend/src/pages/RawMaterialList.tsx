/**
 * RawMaterialList - PaverBD
 * Lista de lotes de materia prima con filtros por material, proveedor,
 * estado e Inspección. Badges de estado, páginacion, responsive.
 */
import { useState, useMemo } from 'react'
import { useTranslation } from 'react-i18next'
import { useNavigate } from 'react-router-dom'
import { logger } from '../utils/logger'
import {
  Plus, Filter, Search, ChevronLeft, ChevronRight,
  Package, ShieldCheck, AlertTriangle, Clock,
} from 'lucide-react'
import { useRawMaterials } from '../hooks/useApi'
import { usePermissions } from '../hooks/usePermissions'
import { useAuth } from '../contexts/AuthContext'
import { extractItems } from '../services/api'
import clsx from 'clsx'

// ---- Types ----
interface RawMaterialLot {
  id: string
  lot_code: string
  material_name?: string
  material_format?: string
  supplier_name?: string
  weight_kg?: number
  status: string
  inspection_status: string
  reception_date?: string
  created_at: string
  [key: string]: unknown
}

// ---- Config ----
const statusConfig: Record<string, { label: string; bg: string; text: string }> = {
  recibido:       { label: 'Recibido',       bg: 'bg-blue-900/60',   text: 'text-blue-300' },
  en_Almacén:     { label: 'En Almacén',     bg: 'bg-green-900/60',  text: 'text-green-300' },
  en_uso:         { label: 'En Uso',         bg: 'bg-orange-900/60', text: 'text-orange-300' },
  agotado:        { label: 'Agotado',        bg: 'bg-gray-700',      text: 'text-gray-400' },
  rechazado:      { label: 'Rechazado',      bg: 'bg-red-900/60',    text: 'text-red-300' },
  devuelto:       { label: 'Devuelto',       bg: 'bg-purple-900/60', text: 'text-purple-300' },
}

const inspectionConfig: Record<string, { label: string; bg: string; text: string }> = {
  aprobada:       { label: 'Aprobada',       bg: 'bg-green-900/60',  text: 'text-green-300' },
  rechazada:      { label: 'Rechazada',      bg: 'bg-red-900/60',    text: 'text-red-300' },
  pendiente:      { label: 'Pendiente',      bg: 'bg-gray-700',      text: 'text-gray-400' },
  condiciónal:    { label: 'Condiciónal',    bg: 'bg-orange-900/60', text: 'text-orange-300' },
}

const allStatuses = Object.keys(statusConfig)
const allInspections = Object.keys(inspectionConfig)
const PAGE_SIZE = 20

export default function RawMaterialList() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const { canWrite } = usePermissions()
  const { user } = useAuth()

  // ---- Filters ----
  const [materialFilter, setMaterialFilter] = useState('')
  const [supplierFilter, setSupplierFilter] = useState('')
  const [statusFilter, setStatusFilter] = useState('')
  const [inspectionFilter, setInspectionFilter] = useState('')
  const [searchQuery, setSearchQuery] = useState('')
  const [page, setPage] = useState(1)

  // ---- API ----
  const filters: Record<string, unknown> = { page, page_size: PAGE_SIZE }
  if (materialFilter) filters.material = materialFilter
  if (supplierFilter) filters.supplier = supplierFilter
  if (statusFilter) filters.status = statusFilter
  if (inspectionFilter) filters.inspection_status = inspectionFilter

  const { data: rawData, isLoading } = useRawMaterials(filters)

  const items = useMemo(() => {
    let list = extractItems<RawMaterialLot>(rawData)
    const currentCompanyId = user?.company_id
    // Defense in depth: filter deleted_at defensively
    const originalLength = list.length
    list = list.filter(m => !m.deleted_at && (!m.company_id || m.company_id === currentCompanyId))
    if (list.length < originalLength) {
      logger.warn(`[SECURITY] Backend devolvió ${originalLength - list.length} registros deleted en RawMaterialList`)
    }
    if (!searchQuery) return list
    const q = searchQuery.toLowerCase()
    return list.filter(m =>
      m.lot_code?.toLowerCase().includes(q) ||
      m.material_name?.toLowerCase().includes(q) ||
      m.supplier_name?.toLowerCase().includes(q)
    )
  }, [rawData, searchQuery])

  const stats = useMemo(() => {
    const all = extractItems<RawMaterialLot>(rawData)
    return {
      total: all.length,
      aprobada: all.filter(m => m.inspection_status === 'aprobada').length,
      pendiente: all.filter(m => m.inspection_status === 'pendiente').length,
      rechazada: all.filter(m => m.inspection_status === 'rechazada').length,
    }
  }, [rawData])

  const handleResetFilters = () => {
    setMaterialFilter('')
    setSupplierFilter('')
    setStatusFilter('')
    setInspectionFilter('')
    setSearchQuery('')
    setPage(1)
  }

  const hasFilters = materialFilter || supplierFilter || statusFilter || inspectionFilter || searchQuery

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-3">
        <div className="flex items-center gap-3">
          <Package className="text-[#c8a96e]" size={28} />
          <h1 className="text-2xl font-bold text-gray-100">{t('rawMaterialList.title')}</h1>
          <span className="px-2.5 py-0.5 rounded-full bg-[#c8a96e]/10 text-[#c8a96e] text-sm font-semibold">
            {stats.total}
          </span>
        </div>
        {canWrite('gmao') && (
          <button
            onClick={() => navigate('/raw-materials/new')}
            className="flex items-center gap-2 px-4 py-2.5 bg-[#c8a96e] text-gray-900 rounded-lg hover:bg-[#c8a96e]/90 transition-colors text-sm font-medium"
          >
            <Plus size={16} />
            {t('rawMaterialList.registerLot')}
          </button>
        )}
      </div>

      {/* Stats cards */}
      <div className="grid grid-cols-2 lg:grid-cols-4 gap-4">
        <StatCard icon={Package} label={t('rawMaterialList.totalLotes')} value={stats.total} color="gold" />
        <StatCard icon={ShieldCheck} label={t('rawMaterialList.approved')} value={stats.aprobada} color="green" />
        <StatCard icon={Clock} label={t('rawMaterialList.pending')} value={stats.pendiente} color="gray" />
        <StatCard icon={AlertTriangle} label={t('rawMaterialList.rejected')} value={stats.rechazada} color="red" />
      </div>

      {/* Filter bar */}
      <div className="flex flex-col gap-3 bg-gray-800/50 p-4 rounded-xl border border-gray-700/50">
        <div className="flex items-center justify-between">
          <div className="flex items-center gap-2 text-gray-500 dark:text-gray-400">
            <Filter size={16} />
            <span className="text-sm font-medium">{t('rawMaterialList.filters')}</span>
          </div>
          {hasFilters && (
            <button onClick={handleResetFilters} className="text-xs text-[#c8a96e] hover:underline">
              {t('rawMaterialList.clearFilters')}
            </button>
          )}
        </div>
        <div className="flex flex-col sm:flex-row gap-3">
          <input
            type="text"
            value={materialFilter}
            onChange={e => { setMaterialFilter(e.target.value); setPage(1) }}
            placeholder={t('rawMaterialList.material')}
            className="px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]"
          />

          <input
            type="text"
            value={supplierFilter}
            onChange={e => { setSupplierFilter(e.target.value); setPage(1) }}
            placeholder={t('rawMaterialList.proveedor')}
            className="px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]"
          />

          <select
            value={statusFilter}
            onChange={e => { setStatusFilter(e.target.value); setPage(1) }}
            className="px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]"
          >
            <option value="">{t('rawMaterialList.allStatus')}</option>
            {allStatuses.map(s => (
              <option key={s} value={s}>{statusConfig[s].label}</option>
            ))}
          </select>

          <select
            value={inspectionFilter}
            onChange={e => { setInspectionFilter(e.target.value); setPage(1) }}
            className="px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]"
          >
            <option value="">{t('rawMaterialList.allInspections')}</option>
            {allInspections.map(i => (
              <option key={i} value={i}>{inspectionConfig[i].label}</option>
            ))}
          </select>

          <div className="relative flex-1">
            <Search size={16} className="absolute left-3 top-1/2 -translate-y-1/2 text-gray-600 dark:text-gray-300" />
            <input
              type="text"
              value={searchQuery}
              onChange={e => setSearchQuery(e.target.value)}
              placeholder={t('rawMaterialList.buscarPorLoteMaterialProveedor')}
              className="w-full pl-9 pr-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]"
            />
          </div>
        </div>
      </div>

      {/* Table */}
      <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 overflow-hidden">
        {isLoading ? (
          <div className="flex items-center justify-center py-16">
            <svg className="animate-spin h-8 w-8 text-[#c8a96e]" viewBox="0 0 24 24">
              <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" fill="none" />
              <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8v4a4 4 0 00-4 4H4z" />
            </svg>
          </div>
        ) : items.length === 0 ? (
          <div className="flex flex-col items-center justify-center py-16 text-gray-600 dark:text-gray-300">
            <Package size={40} className="mb-3 opacity-50" />
            <p className="text-sm">{t('rawMaterialList.noLots')}</p>
          </div>
        ) : (
          <>
            {/* Desktop table */}
            <div className="hidden md:block overflow-x-auto">
              <table className="w-full text-sm">
                <thead>
                  <tr className="border-b border-gray-700/50 bg-gray-900/30">
                    <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('rawMaterialList.lot')}</th>
                    <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('rawMaterialList.material')}</th>
                    <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('rawMaterialList.format')}</th>
                    <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('rawMaterialList.supplier')}</th>
                    <th className="text-right px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('rawMaterialList.weightKg')}</th>
                    <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('rawMaterialList.status')}</th>
                    <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('rawMaterialList.inspection')}</th>
                    <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('rawMaterialList.reception')}</th>
                  </tr>
                </thead>
                <tbody>
                  {items.map(m => {
                    const stCfg = statusConfig[m.status] || statusConfig.recibido
                    const insCfg = inspectionConfig[m.inspection_status] || inspectionConfig.pendiente
                    return (
                      <tr
                        key={m.id}
                        onClick={() => navigate(`/raw-materials/${m.id}`)}
                        className="border-b border-gray-700/30 hover:bg-gray-700/20 transition-colors cursor-pointer"
                      >
                        <td className="px-4 py-3 font-mono font-semibold text-gray-200">{m.lot_code}</td>
                        <td className="px-4 py-3 text-gray-300">{m.material_name || '-'}</td>
                        <td className="px-4 py-3 text-gray-500 dark:text-gray-400">{m.material_format || '-'}</td>
                        <td className="px-4 py-3 text-gray-300">{m.supplier_name || '-'}</td>
                        <td className="px-4 py-3 text-right text-gray-500 dark:text-gray-400 font-mono">
                          {m.weight_kg != null ? Number(m.weight_kg).toLocaleString('es-ES') : '-'}
                        </td>
                        <td className="px-4 py-3">
                          <span className={clsx('inline-flex px-2.5 py-1 rounded-full text-xs font-medium', stCfg.bg, stCfg.text)}>
                            {stCfg.label}
                          </span>
                        </td>
                        <td className="px-4 py-3">
                          <span className={clsx('inline-flex px-2.5 py-1 rounded-full text-xs font-medium', insCfg.bg, insCfg.text)}>
                            {insCfg.label}
                          </span>
                        </td>
                        <td className="px-4 py-3 text-gray-500 dark:text-gray-400">
                          {m.reception_date ? new Date(m.reception_date).toLocaleDateString('es-ES') : '-'}
                        </td>
                      </tr>
                    )
                  })}
                </tbody>
              </table>
            </div>

            {/* Mobile cards */}
            <div className="md:hidden divide-y divide-gray-700/30">
              {items.map(m => {
                const stCfg = statusConfig[m.status] || statusConfig.recibido
                const insCfg = inspectionConfig[m.inspection_status] || inspectionConfig.pendiente
                return (
                  <div
                    key={m.id}
                    onClick={() => navigate(`/raw-materials/${m.id}`)}
                    className="p-4 cursor-pointer active:bg-gray-700/20"
                  >
                    <div className="flex items-center justify-between mb-2">
                      <span className="font-mono font-semibold text-gray-200">{m.lot_code}</span>
                      <span className={clsx('inline-flex px-2.5 py-1 rounded-full text-xs font-medium', insCfg.bg, insCfg.text)}>
                        {insCfg.label}
                      </span>
                    </div>
                    <div className="flex items-center gap-2 mb-2">
                      <span className={clsx('inline-flex px-2 py-0.5 rounded-full text-xs font-medium', stCfg.bg, stCfg.text)}>
                        {stCfg.label}
                      </span>
                    </div>
                    <div className="grid grid-cols-2 gap-1 text-xs text-gray-600 dark:text-gray-300">
                      <span>{t('rawMaterialList.material')}: <span className="text-gray-500 dark:text-gray-400">{m.material_name || '-'}</span></span>
                      <span>{t('rawMaterialList.supplier')}: <span className="text-gray-500 dark:text-gray-400">{m.supplier_name || '-'}</span></span>
                      <span>{t('rawMaterialList.weight')}: <span className="text-gray-500 dark:text-gray-400">{m.weight_kg != null ? `${m.weight_kg} kg` : '-'}</span></span>
                      <span>{t('rawMaterialList.reception')}: <span className="text-gray-500 dark:text-gray-400">{m.reception_date ? new Date(m.reception_date).toLocaleDateString('es-ES') : '-'}</span></span>
                    </div>
                  </div>
                )
              })}
            </div>
          </>
        )}
      </div>

      {/* Págination */}
      <div className="flex items-center justify-center gap-3">
        <button
          onClick={() => setPage(p => Math.max(1, p - 1))}
          disabled={page <= 1}
          className="flex items-center gap-1 px-3 py-1.5 text-sm text-gray-500 dark:text-gray-400 hover:bg-gray-700/50 rounded-lg transition-colors disabled:opacity-40 disabled:cursor-not-allowed"
        >
          <ChevronLeft size={16} />
          {t('rawMaterialList.previous')}
        </button>
        <span className="px-3 py-1.5 text-sm text-gray-500 dark:text-gray-400 font-medium">
          {t('rawMaterialList.page')} {page}
        </span>
        <button
          onClick={() => setPage(p => p + 1)}
          disabled={items.length < PAGE_SIZE}
          className="flex items-center gap-1 px-3 py-1.5 text-sm text-gray-500 dark:text-gray-400 hover:bg-gray-700/50 rounded-lg transition-colors disabled:opacity-40 disabled:cursor-not-allowed"
        >
          {t('rawMaterialList.next')}
          <ChevronRight size={16} />
        </button>
      </div>
    </div>
  )
}

// ---- Sub-components ----
function StatCard({ icon: Icon, label, value, color }: { icon: typeof Package; label: string; value: number; color: string }) {
  const colorMap: Record<string, string> = {
    gold: 'bg-[#c8a96e]/10 text-[#c8a96e]',
    green: 'bg-green-900/30 text-green-400',
    gray: 'bg-gray-700/50 text-gray-400',
    red: 'bg-red-900/30 text-red-400',
  }
  return (
    <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-4 flex items-center gap-4">
      <div className={clsx('p-2.5 rounded-lg', colorMap[color])}>
        <Icon size={20} />
      </div>
      <div>
        <p className="text-2xl font-bold text-gray-100">{value}</p>
        <p className="text-xs text-gray-600 dark:text-gray-300">{label}</p>
      </div>
    </div>
  )
}

