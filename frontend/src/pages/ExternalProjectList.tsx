/**
 * ExternalProjectList - PaverBD
 * Lista de proyectos externos (proveedores/subcontratistas) con filtros,
 * badges de estado, tipo relacion y páginacion. Responsive.
 */
import { useState, useMemo } from 'react'
import { useNavigate } from 'react-router-dom'
import { logger } from '../utils/logger'
import {
  Plus, Filter, Search, ChevronLeft, ChevronRight,
  Globe, Briefcase, Truck, Users,
} from 'lucide-react'
import { PageHeader } from '../components/ui/PageHeader'
import { useExternalProjects } from '../hooks/useApi'
import { usePermissions } from '../hooks/usePermissions'
import { useAuth } from '../contexts/AuthContext'
import { extractItems } from '../services/api'
import { useTranslation } from 'react-i18next'
import clsx from 'clsx'

// ---- Types ----
interface ExternalProject {
  id: string
  project_code: string
  project_name: string
  die_number?: string
  supplier_name?: string
  country_code?: string
  country_name?: string
  status: string
  relationship_type: string
  delivery_date?: string
  budget_eur?: number
  actual_cost_eur?: number
  cost_pct?: number
  created_at: string
  [key: string]: unknown
}

// ---- Config ----
const statusConfig: Record<string, { labelKey: string; bg: string; text: string }> = {
  borrador:      { labelKey: 'externalProjectList.statusDraft',      bg: 'bg-gray-700',    text: 'text-gray-300' },
  en_curso:      { labelKey: 'externalProjectList.statusInProgress',      bg: 'bg-blue-900/60', text: 'text-blue-300' },
  en_revisión:   { labelKey: 'externalProjectList.statusInReview',   bg: 'bg-yellow-900/60', text: 'text-yellow-300' },
  completado:    { labelKey: 'externalProjectList.statusCompleted',    bg: 'bg-green-900/60', text: 'text-green-300' },
  cancelado:     { labelKey: 'externalProjectList.statusCancelled',     bg: 'bg-red-900/60',  text: 'text-red-300' },
  retrasado:     { labelKey: 'externalProjectList.statusDelayed',     bg: 'bg-orange-900/60', text: 'text-orange-300' },
}

const relationConfig: Record<string, { labelKey: string; bg: string; text: string; icon: typeof Truck }> = {
  proveedor:      { labelKey: 'externalProjectList.supplierLabel',      bg: 'bg-indigo-900/50', text: 'text-indigo-300', icon: Truck },
  subcontratista: { labelKey: 'externalProjectList.subcontractorLabel', bg: 'bg-violet-900/50', text: 'text-violet-300', icon: Users },
}

const countryFlags: Record<string, string> = {
  ES: '\u{1F1EA}\u{1F1F8}', PT: '\u{1F1F5}\u{1F1F9}', FR: '\u{1F1EB}\u{1F1F7}', DE: '\u{1F1E9}\u{1F1EA}',
  IT: '\u{1F1EE}\u{1F1F9}', GB: '\u{1F1EC}\u{1F1E7}', CN: '\u{1F1E8}\u{1F1F3}', US: '\u{1F1FA}\u{1F1F8}',
  JP: '\u{1F1EF}\u{1F1F5}', KR: '\u{1F1F0}\u{1F1F7}', IN: '\u{1F1EE}\u{1F1F3}', TR: '\u{1F1F9}\u{1F1F7}',
  PL: '\u{1F1F5}\u{1F1F1}', CZ: '\u{1F1E8}\u{1F1FF}', AT: '\u{1F1E6}\u{1F1F9}', BE: '\u{1F1E7}\u{1F1EA}',
  NL: '\u{1F1F3}\u{1F1F1}', CH: '\u{1F1E8}\u{1F1ED}', MX: '\u{1F1F2}\u{1F1FD}', BR: '\u{1F1E7}\u{1F1F7}',
}

const allStatuses = Object.keys(statusConfig)
const allRelations = Object.keys(relationConfig)
const PAGE_SIZE = 20

export default function ExternalProjectList() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const { canWrite } = usePermissions()
  const { user } = useAuth()

  // ---- Filters ----
  const [statusFilter, setStatusFilter] = useState('')
  const [relationFilter, setRelationFilter] = useState('')
  const [countryFilter, setCountryFilter] = useState('')
  const [supplierFilter, setSupplierFilter] = useState('')
  const [searchQuery, setSearchQuery] = useState('')
  const [page, setPage] = useState(1)

  // ---- API ----
  const filters: Record<string, unknown> = { page, page_size: PAGE_SIZE }
  if (statusFilter) filters.status = statusFilter
  if (relationFilter) filters.relationship_type = relationFilter
  if (countryFilter) filters.country_code = countryFilter
  if (supplierFilter) filters.supplier = supplierFilter

  const { data: rawData, isLoading } = useExternalProjects(filters)

  const items = useMemo(() => {
    let list = extractItems<ExternalProject>(rawData)
    const currentCompanyId = user?.company_id
    // Defense in depth: filter deleted_at defensively
    const originalLength = list.length
    list = list.filter(p => !p.deleted_at && (!p.company_id || p.company_id === currentCompanyId))
    if (list.length < originalLength) {
      logger.warn(`[SECURITY] Backend devolvió ${originalLength - list.length} registros deleted en ExternalProjectList`)
    }
    if (!searchQuery) return list
    const q = searchQuery.toLowerCase()
    return list.filter(p =>
      p.project_code?.toLowerCase().includes(q) ||
      p.project_name?.toLowerCase().includes(q) ||
      p.die_number?.toLowerCase().includes(q) ||
      p.supplier_name?.toLowerCase().includes(q)
    )
  }, [rawData, searchQuery])

  const stats = useMemo(() => {
    const all = extractItems<ExternalProject>(rawData)
    return {
      total: all.length,
      en_curso: all.filter(p => p.status === 'en_curso').length,
      retrasado: all.filter(p => p.status === 'retrasado').length,
      completado: all.filter(p => p.status === 'completado').length,
    }
  }, [rawData])

  const handleResetFilters = () => {
    setStatusFilter('')
    setRelationFilter('')
    setCountryFilter('')
    setSupplierFilter('')
    setSearchQuery('')
    setPage(1)
  }

  const hasFilters = statusFilter || relationFilter || countryFilter || supplierFilter || searchQuery

  return (
    <div className="space-y-6">
      {/* Header */}
      <PageHeader
        backTo={null}
        title={t('externalProjects.title')}
        badges={<span className="px-2.5 py-0.5 rounded-full bg-[#c8a96e]/10 text-[#c8a96e] text-sm font-semibold">{stats.total}</span>}
        actions={canWrite('gmao') ? (
          <button
            onClick={() => navigate('/external-projects/new')}
            className="flex items-center gap-2 px-4 py-2.5 bg-[#c8a96e] text-gray-900 rounded-lg hover:bg-[#c8a96e]/90 transition-colors text-sm font-medium"
          >
            <Plus size={16} />
            {t('externalProjects.newProject')}
          </button>
        ) : undefined}
      />

      {/* Stats cards */}
      <div className="grid grid-cols-2 lg:grid-cols-4 gap-4">
        <StatCard icon={Globe} label={t('externalProjectList.totalProyectos')} value={stats.total} color="gold" />
        <StatCard icon={Briefcase} label={t('externalProjectList.statusInProgress')} value={stats.en_curso} color="blue" />
        <StatCard icon={Briefcase} label={t('externalProjectList.delayed')} value={stats.retrasado} color="orange" />
        <StatCard icon={Briefcase} label={t('externalProjectList.completed')} value={stats.completado} color="green" />
      </div>

      {/* Filter bar */}
      <div className="flex flex-col gap-3 bg-gray-800/50 p-4 rounded-xl border border-gray-700/50">
        <div className="flex items-center justify-between">
          <div className="flex items-center gap-2 text-gray-500 dark:text-gray-400">
            <Filter size={16} />
            <span className="text-sm font-medium">{t('externalProjects.filters')}</span>
          </div>
          {hasFilters && (
            <button onClick={handleResetFilters} className="text-xs text-[#c8a96e] hover:underline">
              {t('externalProjects.clearFilters')}
            </button>
          )}
        </div>
        <div className="flex flex-col sm:flex-row gap-3">
          <select
            value={statusFilter}
            onChange={e => { setStatusFilter(e.target.value); setPage(1) }}
            className="px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]"
          >
            <option value="">{t('externalProjects.allStatuses')}</option>
            {allStatuses.map(s => (
              <option key={s} value={s}>{t(statusConfig[s].labelKey)}</option>
            ))}
          </select>

          <select
            value={relationFilter}
            onChange={e => { setRelationFilter(e.target.value); setPage(1) }}
            className="px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]"
          >
            <option value="">{t('externalProjects.allRelations')}</option>
            {allRelations.map(r => (
              <option key={r} value={r}>{t(relationConfig[r].labelKey)}</option>
            ))}
          </select>

          <input
            type="text"
            value={countryFilter}
            onChange={e => { setCountryFilter(e.target.value.toUpperCase()); setPage(1) }}
            placeholder={t('externalProjectList.countryPlaceholder')}
            maxLength={2}
            className="w-28 px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]"
          />

          <input
            type="text"
            value={supplierFilter}
            onChange={e => { setSupplierFilter(e.target.value); setPage(1) }}
            placeholder={t('externalProjectList.proveedor')}
            className="px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]"
          />

          <div className="relative flex-1">
            <Search size={16} className="absolute left-3 top-1/2 -translate-y-1/2 text-gray-600 dark:text-gray-300" />
            <input
              type="text"
              value={searchQuery}
              onChange={e => setSearchQuery(e.target.value)}
              placeholder={t('externalProjectList.buscarPorCodigoTroquelProveedor')}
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
            <Globe size={40} className="mb-3 opacity-50" />
            <p className="text-sm">{t('externalProjects.empty')}</p>
          </div>
        ) : (
          <>
            {/* Desktop table */}
            <div className="hidden md:block overflow-x-auto">
              <table className="w-full text-sm">
                <thead>
                  <tr className="border-b border-gray-700/50 bg-gray-900/30">
                    <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('common.code')}</th>
                    <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('externalProjectList.die')}</th>
                    <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('externalProjectList.supplier')}</th>
                    <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('externalProjectList.country')}</th>
                    <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('externalProjectList.relationship')}</th>
                    <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('externalProjectList.status')}</th>
                    <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('externalProjectList.deliveryDate')}</th>
                    <th className="text-right px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('externalProjectList.costPercent')}</th>
                  </tr>
                </thead>
                <tbody>
                  {items.map(p => {
                    const stCfg = statusConfig[p.status] || statusConfig.borrador
                    const relCfg = relationConfig[p.relationship_type]
                    const flag = countryFlags[p.country_code || ''] || ''
                    const costPct = p.cost_pct ?? (p.budget_eur && p.actual_cost_eur
                      ? Math.round((p.actual_cost_eur / p.budget_eur) * 100)
                      : 0)
                    return (
                      <tr
                        key={p.id}
                        onClick={() => navigate(`/external-projects/${p.id}`)}
                        className="border-b border-gray-700/30 hover:bg-gray-700/20 transition-colors cursor-pointer"
                      >
                        <td className="px-4 py-3 font-mono font-semibold text-gray-200">{p.project_code}</td>
                        <td className="px-4 py-3 font-mono text-gray-500 dark:text-gray-400">{p.die_number || '-'}</td>
                        <td className="px-4 py-3 text-gray-300">{p.supplier_name || '-'}</td>
                        <td className="px-4 py-3 text-gray-300">
                          {flag && <span className="mr-1">{flag}</span>}
                          {p.country_code || '-'}
                        </td>
                        <td className="px-4 py-3">
                          {relCfg ? (
                            <span className={clsx('inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-xs font-medium', relCfg.bg, relCfg.text)}>
                              <relCfg.icon size={10} />
                              {t(relCfg.labelKey)}
                            </span>
                          ) : (
                            <span className="text-xs text-gray-600 dark:text-gray-300">{p.relationship_type || '-'}</span>
                          )}
                        </td>
                        <td className="px-4 py-3">
                          <span className={clsx('inline-flex px-2.5 py-1 rounded-full text-xs font-medium', stCfg.bg, stCfg.text)}>
                            {t(stCfg.labelKey)}
                          </span>
                        </td>
                        <td className="px-4 py-3 text-gray-500 dark:text-gray-400">
                          {p.delivery_date ? new Date(p.delivery_date).toLocaleDateString('es-ES') : '-'}
                        </td>
                        <td className="px-4 py-3 text-right">
                          <CostBadge pct={costPct} />
                        </td>
                      </tr>
                    )
                  })}
                </tbody>
              </table>
            </div>

            {/* Mobile cards */}
            <div className="md:hidden divide-y divide-gray-700/30">
              {items.map(p => {
                const stCfg = statusConfig[p.status] || statusConfig.borrador
                const relCfg = relationConfig[p.relationship_type]
                const flag = countryFlags[p.country_code || ''] || ''
                const costPct = p.cost_pct ?? (p.budget_eur && p.actual_cost_eur
                  ? Math.round((p.actual_cost_eur / p.budget_eur) * 100) : 0)
                return (
                  <div
                    key={p.id}
                    onClick={() => navigate(`/external-projects/${p.id}`)}
                    className="p-4 cursor-pointer active:bg-gray-700/20"
                  >
                    <div className="flex items-center justify-between mb-2">
                      <span className="font-mono font-semibold text-gray-200">{p.project_code}</span>
                      <span className={clsx('inline-flex px-2.5 py-1 rounded-full text-xs font-medium', stCfg.bg, stCfg.text)}>
                        {t(stCfg.labelKey)}
                      </span>
                    </div>
                    <div className="flex items-center gap-2 mb-2">
                      {relCfg && (
                        <span className={clsx('inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-xs font-medium', relCfg.bg, relCfg.text)}>
                          <relCfg.icon size={10} />
                          {t(relCfg.labelKey)}
                        </span>
                      )}
                      <CostBadge pct={costPct} />
                    </div>
                    <div className="grid grid-cols-2 gap-1 text-xs text-gray-600 dark:text-gray-300">
                      <span>{t('externalProjectList.die')}: <span className="font-mono text-gray-500 dark:text-gray-400">{p.die_number || '-'}</span></span>
                      <span>{t('externalProjectList.supplier')}: <span className="text-gray-500 dark:text-gray-400">{p.supplier_name || '-'}</span></span>
                      <span>{t('externalProjectList.country')}: <span className="text-gray-500 dark:text-gray-400">{flag} {p.country_code || '-'}</span></span>
                      <span>{t('externalProjectList.deliveryDate')}: <span className="text-gray-500 dark:text-gray-400">{p.delivery_date ? new Date(p.delivery_date).toLocaleDateString('es-ES') : '-'}</span></span>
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
          {t('externalProjects.previous')}
        </button>
        <span className="px-3 py-1.5 text-sm text-gray-500 dark:text-gray-400 font-medium">
          {t('externalProjects.page')} {page}
        </span>
        <button
          onClick={() => setPage(p => p + 1)}
          disabled={items.length < PAGE_SIZE}
          className="flex items-center gap-1 px-3 py-1.5 text-sm text-gray-500 dark:text-gray-400 hover:bg-gray-700/50 rounded-lg transition-colors disabled:opacity-40 disabled:cursor-not-allowed"
        >
          {t('externalProjects.next')}
          <ChevronRight size={16} />
        </button>
      </div>
    </div>
  )
}

// ---- Sub-components ----
function StatCard({ icon: Icon, label, value, color }: { icon: typeof Globe; label: string; value: number; color: string }) {
  const colorMap: Record<string, string> = {
    gold: 'bg-[#c8a96e]/10 text-[#c8a96e]',
    blue: 'bg-blue-900/30 text-blue-400',
    green: 'bg-green-900/30 text-green-400',
    orange: 'bg-orange-900/30 text-orange-400',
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

function CostBadge({ pct }: { pct: number }) {
  const cls = pct >= 100 ? 'text-red-400' : pct >= 80 ? 'text-orange-400' : pct >= 50 ? 'text-yellow-400' : 'text-green-400'
  return <span className={clsx('text-xs font-semibold', cls)}>{pct}%</span>
}

