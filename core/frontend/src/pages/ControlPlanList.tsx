/**
 * ControlPlanList - PaverBD
 * Pautes de Control: llista completa amb filtres, EntityLinks, i creació.
 * Dark theme, responsive, lazy-loaded.
 */
import { useState, useMemo } from 'react'
import { useTranslation } from 'react-i18next'
import { useNavigate } from 'react-router-dom'
import { normalizeApiList } from '../utils/normalizeApiList'
import { logger } from '../utils/logger'
import {
  ClipboardList, Filter, Search, ChevronLeft, ChevronRight, Plus, Eye, Pencil,
} from 'lucide-react'
import { useControlPlans } from '../hooks/useApi'
import { useAuth } from '../contexts/AuthContext'
import EntityLink from '../components/ui/EntityLink'
import clsx from 'clsx'

interface ControlPlan {
  id: string
  plan_code: string
  title: string
  plan_type: string
  status: string
  revision: number
  customer_approved: boolean
  product_code?: string
  product_id?: string
  die_number?: string
  die_id?: string
  amfe_id?: string
  aprobado_por?: string
  total_characteristics: number
  created_at: string
  [key: string]: unknown
}

const statusConfig: Record<string, { label: string; bg: string; text: string }> = {
  borrador:    { label: 'Borrador',    bg: 'bg-gray-700',      text: 'text-gray-300' },
  en_revision: { label: 'En Revisió',  bg: 'bg-yellow-900/60', text: 'text-yellow-300' },
  en_revisión: { label: 'En Revisió',  bg: 'bg-yellow-900/60', text: 'text-yellow-300' },
  aprobado:    { label: 'Aprovat',     bg: 'bg-green-900/60',  text: 'text-green-300' },
  obsoleto:    { label: 'Obsolet',     bg: 'bg-red-900/60',    text: 'text-red-300' },
}

const typeConfig: Record<string, { label: string; bg: string; text: string }> = {
  prototipo: { label: 'Prototip',  bg: 'bg-purple-900/40', text: 'text-purple-300' },
  pre_serie: { label: 'Pre-sèrie', bg: 'bg-blue-900/40',   text: 'text-blue-300' },
  produccion: { label: 'Producció', bg: 'bg-green-900/40', text: 'text-green-300' },
}

const PAGE_SIZE = 20

export default function ControlPlanList() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const { user } = useAuth()

  const [statusFilter, setStatusFilter] = useState('')
  const [typeFilter, setTypeFilter] = useState('')
  const [searchQuery, setSearchQuery] = useState('')
  const [page, setPage] = useState(1)

  const apiFilters: Record<string, unknown> = { page, page_size: PAGE_SIZE }
  if (statusFilter) apiFilters.status = statusFilter

  const { data: rawData, isLoading } = useControlPlans(apiFilters)

  const items = useMemo(() => {
    let list = normalizeApiList<ControlPlan>(rawData)
    // Defense in depth: filter deleted_at + company_id defensively (V4 + V1)
    const originalLength = list.length
    const currentCompanyId = user?.company_id
    list = list.filter(cp => !cp.deleted_at && (!cp.company_id || cp.company_id === currentCompanyId))
    if (list.length < originalLength) {
      logger.warn(`[SECURITY] Backend devolvió ${originalLength - list.length} registros deleted en ControlPlanList`)
    }
    let filtered = list
    if (typeFilter) {
      filtered = filtered.filter(cp => cp.plan_type === typeFilter)
    }
    if (searchQuery) {
      const q = searchQuery.toLowerCase()
      filtered = filtered.filter(cp =>
        cp.plan_code?.toLowerCase().includes(q) ||
        cp.title?.toLowerCase().includes(q) ||
        cp.die_number?.toLowerCase().includes(q) ||
        cp.product_code?.toLowerCase().includes(q)
      )
    }
    return filtered
  }, [rawData, searchQuery, typeFilter, user?.company_id])

  const hasFilters = statusFilter || searchQuery || typeFilter

  function handleRowClick(id: string) {
    navigate(`/quality/control-plans/${id}`)
  }

  function handleEdit(e: React.MouseEvent, id: string) {
    e.stopPropagation()
    navigate(`/quality/control-plans/${id}/edit`)
  }

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex items-center justify-between gap-3">
        <div className="flex items-center gap-3">
          <ClipboardList className="text-[#c8a96e]" size={28} />
          <h1 className="text-2xl font-bold text-gray-100">
            {t('controlPlanList.title', 'Pautes de Control')}
          </h1>
          <span className="px-2.5 py-0.5 rounded-full bg-[#c8a96e]/10 text-[#c8a96e] text-sm font-semibold">
            {items.length}
          </span>
        </div>
        <button
          onClick={() => navigate('/quality/control-plans/new')}
          className="flex items-center gap-2 px-4 py-2 bg-[#c8a96e] hover:bg-[#b8995e] text-gray-900 rounded-lg text-sm font-semibold transition-colors"
        >
          <Plus size={16} />
          {t('controlPlanList.nova', 'Nova Pauta')}
        </button>
      </div>

      {/* Filters */}
      <div className="flex flex-col gap-3 bg-gray-800/50 p-4 rounded-xl border border-gray-700/50">
        <div className="flex items-center justify-between">
          <div className="flex items-center gap-2 text-gray-500 dark:text-gray-400">
            <Filter size={16} />
            <span className="text-sm font-medium">{t('common.filters', 'Filtres')}</span>
          </div>
          {hasFilters && (
            <button
              onClick={() => { setStatusFilter(''); setTypeFilter(''); setSearchQuery(''); setPage(1) }}
              className="text-xs text-[#c8a96e] hover:underline"
            >
              {t('common.clearFilters', 'Netejar filtres')}
            </button>
          )}
        </div>
        <div className="flex flex-col sm:flex-row gap-3">
          <select
            value={statusFilter}
            onChange={e => { setStatusFilter(e.target.value); setPage(1) }}
            className="px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]"
          >
            <option value="">{t('controlPlanList.allStatuses', 'Tots els estats')}</option>
            {Object.entries(statusConfig).filter(([k]) => !k.includes('ó')).map(([k, v]) => (
              <option key={k} value={k}>{v.label}</option>
            ))}
          </select>
          <select
            value={typeFilter}
            onChange={e => { setTypeFilter(e.target.value); setPage(1) }}
            className="px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]"
          >
            <option value="">{t('controlPlanList.allTypes', 'Tots els tipus')}</option>
            {Object.entries(typeConfig).map(([k, v]) => (
              <option key={k} value={k}>{v.label}</option>
            ))}
          </select>
          <div className="relative flex-1">
            <Search size={16} className="absolute left-3 top-1/2 -translate-y-1/2 text-gray-600 dark:text-gray-300" />
            <input
              type="text"
              value={searchQuery}
              onChange={e => setSearchQuery(e.target.value)}
              placeholder={t('controlPlanList.buscarPlanTroquelProducto', 'Cercar pla, troquel, producte...')}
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
            <ClipboardList size={40} className="mb-3 opacity-50" />
            <p className="text-sm">{t('controlPlanList.empty', 'Sense pautes de control')}</p>
          </div>
        ) : (
          <>
            {/* Desktop table */}
            <div className="hidden md:block overflow-x-auto">
              <table className="w-full text-sm">
                <thead>
                  <tr className="border-b border-gray-700/50 bg-gray-900/30">
                    <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('controlPlanList.code')}</th>
                    <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('controlPlanList.title')}</th>
                    <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('controlPlanList.type')}</th>
                    <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('controlPlanList.status')}</th>
                    <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('controlPlanList.product')}</th>
                    <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('controlPlanList.die')}</th>
                    <th className="text-right px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('controlPlanList.characteristics')}</th>
                    <th className="text-center px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('controlPlanList.customerApproved')}</th>
                    <th className="text-center px-4 py-3 font-semibold text-gray-500 dark:text-gray-400 w-20">{t('controlPlanList.actions')}</th>
                  </tr>
                </thead>
                <tbody>
                  {items.map(cp => {
                    const stCfg = statusConfig[cp.status] ?? statusConfig.borrador
                    const tyCfg = typeConfig[cp.plan_type]
                    return (
                      <tr
                        key={cp.id}
                        onClick={() => handleRowClick(cp.id)}
                        className="border-b border-gray-700/30 hover:bg-gray-700/20 transition-colors cursor-pointer"
                      >
                        <td className="px-4 py-3 font-mono font-semibold text-gray-200">{cp.plan_code}</td>
                        <td className="px-4 py-3 text-gray-300 truncate max-w-[200px]">{cp.title}</td>
                        <td className="px-4 py-3">
                          {tyCfg ? (
                            <span className={clsx('inline-flex px-2 py-0.5 rounded text-xs font-medium', tyCfg.bg, tyCfg.text)}>
                              {tyCfg.label}
                            </span>
                          ) : (
                            <span className="text-gray-600 dark:text-gray-300 text-xs">{cp.plan_type}</span>
                          )}
                        </td>
                        <td className="px-4 py-3">
                          <span className={clsx('inline-flex px-2.5 py-1 rounded-full text-xs font-medium', stCfg.bg, stCfg.text)}>
                            {stCfg.label}
                          </span>
                        </td>
                        <td className="px-4 py-3" onClick={e => e.stopPropagation()}>
                          {cp.product_id && cp.product_code ? (
                            <EntityLink type="product" id={cp.product_id} label={cp.product_code} showIcon={false} />
                          ) : (
                            <span className="text-gray-600 text-xs">-</span>
                          )}
                        </td>
                        <td className="px-4 py-3" onClick={e => e.stopPropagation()}>
                          {cp.die_id && cp.die_number ? (
                            <EntityLink type="die" id={cp.die_id} label={cp.die_number} showIcon={false} />
                          ) : (
                            <span className="text-gray-600 font-mono text-xs">{cp.die_number || '-'}</span>
                          )}
                        </td>
                        <td className="px-4 py-3 text-right text-gray-500 dark:text-gray-400">{cp.total_characteristics}</td>
                        <td className="px-4 py-3 text-center">
                          {cp.customer_approved
                            ? <span className="text-green-400 text-xs font-medium">{t('controlPlanList.yes')}</span>
                            : <span className="text-gray-600 text-xs">{t('controlPlanList.no')}</span>}
                        </td>
                        <td className="px-4 py-3 text-center">
                          <div className="flex items-center justify-center gap-1">
                            <button
                              onClick={e => { e.stopPropagation(); handleRowClick(cp.id) }}
                              className="p-1.5 hover:bg-gray-600/50 rounded text-gray-500 dark:text-gray-400 hover:text-gray-200"
                              title={t('controlPlanList.viewDetail')}
                            >
                              <Eye size={14} />
                            </button>
                            <button
                              onClick={e => handleEdit(e, cp.id)}
                              className="p-1.5 hover:bg-gray-600/50 rounded text-gray-500 dark:text-gray-400 hover:text-[#c8a96e]"
                              title={t('controlPlanList.edit')}
                            >
                              <Pencil size={14} />
                            </button>
                          </div>
                        </td>
                      </tr>
                    )
                  })}
                </tbody>
              </table>
            </div>

            {/* Mobile cards */}
            <div className="md:hidden divide-y divide-gray-700/30">
              {items.map(cp => {
                const stCfg = statusConfig[cp.status] ?? statusConfig.borrador
                const tyCfg = typeConfig[cp.plan_type]
                return (
                  <div
                    key={cp.id}
                    onClick={() => handleRowClick(cp.id)}
                    className="p-4 cursor-pointer active:bg-gray-700/20"
                  >
                    <div className="flex items-center justify-between mb-1">
                      <span className="font-mono font-semibold text-gray-200">{cp.plan_code}</span>
                      <span className={clsx('inline-flex px-2.5 py-1 rounded-full text-xs font-medium', stCfg.bg, stCfg.text)}>
                        {stCfg.label}
                      </span>
                    </div>
                    <p className="text-xs text-gray-500 dark:text-gray-400 truncate mb-2">{cp.title}</p>
                    <div className="flex items-center justify-between text-xs text-gray-600 dark:text-gray-300">
                      <span>
                        {tyCfg && (
                          <span className={clsx('px-1.5 py-0.5 rounded text-xs mr-2', tyCfg.bg, tyCfg.text)}>
                            {tyCfg.label}
                          </span>
                        )}
                        {cp.total_characteristics} {t('controlPlanList.chars')}
                      </span>
                      <span className="font-mono">{cp.die_number || '-'}</span>
                    </div>
                  </div>
                )
              })}
            </div>
          </>
        )}
      </div>

      {/* Pagination */}
      <div className="flex items-center justify-center gap-3">
        <button
          onClick={() => setPage(p => Math.max(1, p - 1))}
          disabled={page <= 1}
          className="flex items-center gap-1 px-3 py-1.5 text-sm text-gray-500 dark:text-gray-400 hover:bg-gray-700/50 rounded-lg transition-colors disabled:opacity-40 disabled:cursor-not-allowed"
        >
          <ChevronLeft size={16} /> {t('controlPlanList.previous')}
        </button>
        <span className="px-3 py-1.5 text-sm text-gray-500 dark:text-gray-400 font-medium">{t('controlPlanList.page')} {page}</span>
        <button
          onClick={() => setPage(p => p + 1)}
          disabled={items.length < PAGE_SIZE}
          className="flex items-center gap-1 px-3 py-1.5 text-sm text-gray-500 dark:text-gray-400 hover:bg-gray-700/50 rounded-lg transition-colors disabled:opacity-40 disabled:cursor-not-allowed"
        >
          {t('controlPlanList.next')} <ChevronRight size={16} />
        </button>
      </div>
    </div>
  )
}



