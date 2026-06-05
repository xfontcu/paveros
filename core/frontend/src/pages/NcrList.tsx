/**
 * NcrList - PaverBD
 * Lista de No Conformidades con filtros por estado/severidad/tipo.
 * Badge rojo para críticas. Dark theme, responsive.
 */
import { useState, useMemo } from 'react'
import { normalizeApiList } from '../utils/normalizeApiList'
import { logger } from '../utils/logger'
import { useNavigate } from 'react-router-dom'
import {
  AlertTriangle, Filter, Search, Plus,
  ChevronLeft, ChevronRight,
} from 'lucide-react'
import { PageHeader } from '../components/ui/PageHeader'
import { useNcrs } from '../hooks/useApi'
import { usePermissions } from '../hooks/usePermissions'
import { useAuth } from '../contexts/AuthContext'
import { useTranslation } from 'react-i18next'
import clsx from 'clsx'

interface Ncr {
  id: string
  ncr_number: string
  ncr_type: string
  ncr_source: string
  severity_level: string
  status: string
  description: string
  detected_date: string
  dias_abierta: number
  die_number?: string
  product_code?: string
  responsable?: string
  total_cost_eur?: number
  empresa?: string
  [key: string]: unknown
}

const statusConfig: Record<string, { label: string; bg: string; text: string }> = {
  abierta:      { label: 'Abierta',      bg: 'bg-red-900/60',     text: 'text-red-300' },
  contencion:   { label: 'Contención',   bg: 'bg-orange-900/60',  text: 'text-orange-300' },
  analisis:     { label: 'Análisis',     bg: 'bg-yellow-900/60',  text: 'text-yellow-300' },
  correccion:   { label: 'Corrección',   bg: 'bg-blue-900/60',    text: 'text-blue-300' },
  verificación: { label: 'Verificación', bg: 'bg-indigo-900/60',  text: 'text-indigo-300' },
  cerrada:      { label: 'Cerrada',      bg: 'bg-green-900/60',   text: 'text-green-300' },
  cancelada:    { label: 'Cancelada',    bg: 'bg-gray-700',       text: 'text-gray-300' },
}

const severityConfig: Record<string, { label: string; bg: string; text: string }> = {
  critica: { label: 'Crítica', bg: 'bg-red-900/60',    text: 'text-red-300' },
  mayor:   { label: 'Mayor',   bg: 'bg-orange-900/60', text: 'text-orange-300' },
  menor:   { label: 'Menor',   bg: 'bg-yellow-900/60', text: 'text-yellow-300' },
}

const typeLabels: Record<string, string> = {
  interna: 'Interna', proveedor: 'Proveedor', cliente: 'Cliente', proceso: 'Proceso',
}

const PAGE_SIZE = 20

export default function NcrList() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const { canWrite } = usePermissions()
  const { user } = useAuth()

  const [statusFilter, setStatusFilter] = useState('')
  const [severityFilter, setSeverityFilter] = useState('')
  const [typeFilter, setTypeFilter] = useState('')
  const [searchQuery, setSearchQuery] = useState('')
  const [page, setPage] = useState(1)

  const apiFilters: Record<string, unknown> = { page, page_size: PAGE_SIZE }
  if (statusFilter) apiFilters.status = statusFilter
  if (severityFilter) apiFilters.severity = severityFilter
  if (typeFilter) apiFilters.ncr_type = typeFilter

  const { data: rawData, isLoading } = useNcrs(apiFilters)

  const items = useMemo(() => {
    let list = normalizeApiList<Ncr>(rawData)
    // Defense in depth: filter deleted_at + company_id defensively (V4 + V1)
    const originalLength = list.length
    const currentCompanyId = user?.company_id
    list = list.filter(n => !n.deleted_at && (!n.company_id || n.company_id === currentCompanyId))
    if (list.length < originalLength) {
      logger.warn(`[SECURITY] Backend devolvió ${originalLength - list.length} registros deleted o cross-company en NcrList`)
    }
    if (!searchQuery) return list
    const q = searchQuery.toLowerCase()
    return list.filter(n =>
      n.ncr_number?.toLowerCase().includes(q) ||
      n.description?.toLowerCase().includes(q) ||
      n.die_number?.toLowerCase().includes(q) ||
      n.responsable?.toLowerCase().includes(q)
    )
  }, [rawData, searchQuery, user?.company_id])

  const hasFilters = statusFilter || severityFilter || typeFilter || searchQuery

  return (
    <div className="space-y-6">
      {/* Header */}
      <PageHeader
        backTo={null}
        title={t('ncrList.title')}
        badges={<span className="px-2.5 py-0.5 rounded-full bg-[#c8a96e]/10 text-[#c8a96e] text-sm font-semibold">{items.length}</span>}
        actions={
          canWrite('quality') ? (
            <button
              onClick={() => navigate('/quality/ncr/new')}
              className="flex items-center gap-2 px-4 py-2.5 bg-[#c8a96e] text-gray-900 rounded-lg hover:bg-[#c8a96e]/90 transition-colors text-sm font-medium"
            >
              <Plus size={16} />
              {t('ncrList.newNcr')}
            </button>
          ) : undefined
        }
      />

      {/* Filters */}
      <div className="flex flex-col gap-3 bg-gray-800/50 p-4 rounded-xl border border-gray-700/50">
        <div className="flex items-center justify-between">
          <div className="flex items-center gap-2 text-gray-500 dark:text-gray-400">
            <Filter size={16} />
            <span className="text-sm font-medium">{t('common.filters')}</span>
          </div>
          {hasFilters && (
            <button onClick={() => { setStatusFilter(''); setSeverityFilter(''); setTypeFilter(''); setSearchQuery(''); setPage(1) }}
              className="text-xs text-[#c8a96e] hover:underline">{t('common.clearFilters')}</button>
          )}
        </div>
        <div className="flex flex-col sm:flex-row gap-3">
          <select value={statusFilter} onChange={e => { setStatusFilter(e.target.value); setPage(1) }}
            className="px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]">
            <option value="">{t('ncrList.allStatuses')}</option>
            {Object.entries(statusConfig).map(([k, v]) => <option key={k} value={k}>{v.label}</option>)}
          </select>
          <select value={severityFilter} onChange={e => { setSeverityFilter(e.target.value); setPage(1) }}
            className="px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]">
            <option value="">{t('ncrList.allSeverities')}</option>
            {Object.entries(severityConfig).map(([k, v]) => <option key={k} value={k}>{v.label}</option>)}
          </select>
          <select value={typeFilter} onChange={e => { setTypeFilter(e.target.value); setPage(1) }}
            className="px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]">
            <option value="">{t('ncrList.allTypes')}</option>
            {Object.entries(typeLabels).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
          </select>
          <div className="relative flex-1">
            <Search size={16} className="absolute left-3 top-1/2 -translate-y-1/2 text-gray-600 dark:text-gray-300" />
            <input type="text" value={searchQuery} onChange={e => setSearchQuery(e.target.value)}
              placeholder={t('ncrList.searchPlaceholder')}
              className="w-full pl-9 pr-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]" />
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
            <AlertTriangle size={40} className="mb-3 opacity-50" />
            <p className="text-sm">{t('ncrList.empty')}</p>
          </div>
        ) : (
          <>
            <div className="hidden md:block overflow-x-auto">
              <table className="w-full text-sm">
                <thead>
                  <tr className="border-b border-gray-700/50 bg-gray-900/30">
                    <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('ncrList.number')}</th>
                    <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('ncrList.severity')}</th>
                    <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('ncrList.type')}</th>
                    <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('ncrList.status')}</th>
                    <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('ncrList.die')}</th>
                    <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('ncrList.responsible')}</th>
                    <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('ncrList.days')}</th>
                  </tr>
                </thead>
                <tbody>
                  {items.map(n => {
                    const stCfg = statusConfig[n.status] || statusConfig.abierta
                    const svCfg = severityConfig[n.severity_level] || severityConfig.menor
                    return (
                      <tr key={n.id} onClick={() => navigate(`/quality/ncr/${n.id}`)}
                        className="border-b border-gray-700/30 hover:bg-gray-700/20 transition-colors cursor-pointer">
                        <td className="px-4 py-3 font-mono font-semibold text-gray-200">{n.ncr_number}</td>
                        <td className="px-4 py-3">
                          <span className={clsx('inline-flex px-2 py-0.5 rounded-full text-xs font-medium', svCfg.bg, svCfg.text)}>{svCfg.label}</span>
                        </td>
                        <td className="px-4 py-3 text-gray-300">{typeLabels[n.ncr_type] || n.ncr_type}</td>
                        <td className="px-4 py-3">
                          <span className={clsx('inline-flex px-2.5 py-1 rounded-full text-xs font-medium', stCfg.bg, stCfg.text)}>{stCfg.label}</span>
                        </td>
                        <td className="px-4 py-3 font-mono text-gray-500 dark:text-gray-400">{n.die_number || '-'}</td>
                        <td className="px-4 py-3 text-gray-300">{n.responsable || '-'}</td>
                        <td className="px-4 py-3 text-gray-500 dark:text-gray-400">{n.dias_abierta}d</td>
                      </tr>
                    )
                  })}
                </tbody>
              </table>
            </div>

            {/* Mobile cards */}
            <div className="md:hidden divide-y divide-gray-700/30">
              {items.map(n => {
                const stCfg = statusConfig[n.status] || statusConfig.abierta
                const svCfg = severityConfig[n.severity_level] || severityConfig.menor
                return (
                  <div key={n.id} onClick={() => navigate(`/quality/ncr/${n.id}`)} className="p-4 cursor-pointer active:bg-gray-700/20">
                    <div className="flex items-center justify-between mb-2">
                      <span className="font-mono font-semibold text-gray-200">{n.ncr_number}</span>
                      <span className={clsx('inline-flex px-2.5 py-1 rounded-full text-xs font-medium', stCfg.bg, stCfg.text)}>{stCfg.label}</span>
                    </div>
                    <div className="flex items-center gap-2 mb-2">
                      <span className={clsx('inline-flex px-2 py-0.5 rounded-full text-xs font-medium', svCfg.bg, svCfg.text)}>{svCfg.label}</span>
                      <span className="text-xs text-gray-600 dark:text-gray-300">{n.dias_abierta}d abierta</span>
                    </div>
                    <p className="text-xs text-gray-600 dark:text-gray-300 truncate">{n.description}</p>
                  </div>
                )
              })}
            </div>
          </>
        )}
      </div>

      {/* Págination */}
      <div className="flex items-center justify-center gap-3">
        <button onClick={() => setPage(p => Math.max(1, p - 1))} disabled={page <= 1}
          className="flex items-center gap-1 px-3 py-1.5 text-sm text-gray-500 dark:text-gray-400 hover:bg-gray-700/50 rounded-lg transition-colors disabled:opacity-40 disabled:cursor-not-allowed">
          <ChevronLeft size={16} /> {t('common.previous')}
        </button>
        <span className="px-3 py-1.5 text-sm text-gray-500 dark:text-gray-400 font-medium">{t('common.page')} {page}</span>
        <button onClick={() => setPage(p => p + 1)} disabled={items.length < PAGE_SIZE}
          className="flex items-center gap-1 px-3 py-1.5 text-sm text-gray-500 dark:text-gray-400 hover:bg-gray-700/50 rounded-lg transition-colors disabled:opacity-40 disabled:cursor-not-allowed">
          {t('common.next')} <ChevronRight size={16} />
        </button>
      </div>
    </div>
  )
}



