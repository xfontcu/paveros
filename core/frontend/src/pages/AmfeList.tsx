/**
 * AmfeList - PaverBD
 * Lista de documentos AMFE con matriz de riesgo (RPN).
 * Dark theme, responsive.
 */
import { useState, useMemo } from 'react'
import { useTranslation } from 'react-i18next'
import { normalizeApiList } from '../utils/normalizeApiList'
import { logger } from '../utils/logger'
import { useNavigate } from 'react-router-dom'
import {
  FileWarning, Filter, Search, Plus,
  ChevronLeft, ChevronRight,
} from 'lucide-react'
import { PageHeader } from '../components/ui/PageHeader'
import { useAmfes } from '../hooks/useApi'
import { usePermissions } from '../hooks/usePermissions'
import { useAuth } from '../contexts/AuthContext'
import clsx from 'clsx'

interface Amfe {
  id: string
  amfe_code: string
  title: string
  amfe_type: string
  status: string
  revisión: number
  die_number?: string
  product_code?: string
  responsable?: string
  total_lines: number
  max_rpn: number
  created_at: string
  [key: string]: unknown
}

const statusConfig: Record<string, { label: string; bg: string; text: string }> = {
  borrador:    { label: 'Borrador',    bg: 'bg-gray-700',       text: 'text-gray-300' },
  en_revisión: { label: 'En Revisión', bg: 'bg-yellow-900/60', text: 'text-yellow-300' },
  aprobado:    { label: 'Aprobado',    bg: 'bg-green-900/60',  text: 'text-green-300' },
  obsoleto:    { label: 'Obsoleto',    bg: 'bg-red-900/60',    text: 'text-red-300' },
}

const typeLabels: Record<string, string> = {
  diseno: 'Diseño', proceso: 'Proceso', sistema: 'Sistema',
}

const PAGE_SIZE = 20

export default function AmfeList() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const { canWrite } = usePermissions()
  const { user } = useAuth()

  const [statusFilter, setStatusFilter] = useState('')
  const [typeFilter, setTypeFilter] = useState('')
  const [searchQuery, setSearchQuery] = useState('')
  const [page, setPage] = useState(1)

  const apiFilters: Record<string, unknown> = { page, page_size: PAGE_SIZE }
  if (statusFilter) apiFilters.status = statusFilter
  if (typeFilter) apiFilters.amfe_type = typeFilter

  const { data: rawData, isLoading } = useAmfes(apiFilters)

  const items = useMemo(() => {
    let list = normalizeApiList<Amfe>(rawData)
    // Defense in depth: filter deleted_at + company_id defensively (V4 + V1)
    const originalLength = list.length
    const currentCompanyId = user?.company_id
    list = list.filter(a => !a.deleted_at && (!a.company_id || a.company_id === currentCompanyId))
    if (list.length < originalLength) {
      logger.warn(`[SECURITY] Backend devolvió ${originalLength - list.length} registros deleted o cross-company en AmfeList`)
    }
    if (!searchQuery) return list
    const q = searchQuery.toLowerCase()
    return list.filter(a =>
      a.amfe_code?.toLowerCase().includes(q) ||
      a.title?.toLowerCase().includes(q) ||
      a.die_number?.toLowerCase().includes(q)
    )
  }, [rawData, searchQuery, user?.company_id])

  const hasFilters = statusFilter || typeFilter || searchQuery

  return (
    <div className="space-y-6">
      {/* Header */}
      <PageHeader
        backTo={null}
        title={t('amfeList.title')}
        badges={<span className="px-2.5 py-0.5 rounded-full bg-[#c8a96e]/10 text-[#c8a96e] text-sm font-semibold">{items.length}</span>}
        actions={
          canWrite('quality') ? (
            <button onClick={() => navigate('/quality/amfe/new')}
              className="flex items-center gap-2 px-4 py-2.5 bg-[#c8a96e] text-gray-900 rounded-lg hover:bg-[#c8a96e]/90 transition-colors text-sm font-medium">
              <Plus size={16} /> Nuevo AMFE
            </button>
          ) : undefined
        }
      />

      {/* Filters */}
      <div className="flex flex-col gap-3 bg-gray-800/50 p-4 rounded-xl border border-gray-700/50">
        <div className="flex items-center justify-between">
          <div className="flex items-center gap-2 text-gray-500 dark:text-gray-400">
            <Filter size={16} /><span className="text-sm font-medium">{t('amfeList.filtersLabel')}</span>
          </div>
          {hasFilters && (
            <button onClick={() => { setStatusFilter(''); setTypeFilter(''); setSearchQuery(''); setPage(1) }}
              className="text-xs text-[#c8a96e] hover:underline">{t('amfeList.clearFilters')}</button>
          )}
        </div>
        <div className="flex flex-col sm:flex-row gap-3">
          <select value={statusFilter} onChange={e => { setStatusFilter(e.target.value); setPage(1) }}
            className="px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]">
            <option value="">{t('amfeList.allStatuses')}</option>
            {Object.entries(statusConfig).map(([k, v]) => <option key={k} value={k}>{v.label}</option>)}
          </select>
          <select value={typeFilter} onChange={e => { setTypeFilter(e.target.value); setPage(1) }}
            className="px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]">
            <option value="">{t('amfeList.allTypes')}</option>
            {Object.entries(typeLabels).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
          </select>
          <div className="relative flex-1">
            <Search size={16} className="absolute left-3 top-1/2 -translate-y-1/2 text-gray-600 dark:text-gray-300" />
            {/* EXEMPT Pilar 2 Zero-Typing: search input (buscador codigo/titulo/troquel).
                Sonnet P1-B 2026-06-03: AmfeList es read-only listado. Los campos FMEA
                real (failure_mode/cause/effect/severity/detection_method/responsible)
                pertenecen a AmfeDetail/AmfeCreate (refactor pendiente Sprint P1-C). */}
            <input
              type="search"
              data-zerotyping-exempt="search"
              data-zero-typing-exempt="search"
              data-testid="amfe-list-search"
              value={searchQuery}
              onChange={e => setSearchQuery(e.target.value)}
              placeholder={t('amfeList.buscarAmfeTroquel')}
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
            <FileWarning size={40} className="mb-3 opacity-50" />
            <p className="text-sm">{t('amfeList.empty')}</p>
          </div>
        ) : (
          <>
            <div className="hidden md:block overflow-x-auto">
              <table className="w-full text-sm">
                <thead>
                  <tr className="border-b border-gray-700/50 bg-gray-900/30">
                    <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('amfeList.codeCol')}</th>
                    <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('amfeList.titleCol')}</th>
                    <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('amfeList.typeCol')}</th>
                    <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('amfeList.statusCol')}</th>
                    <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('amfeList.dieCol')}</th>
                    <th className="text-right px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">{t('amfeList.linesCol')}</th>
                    <th className="text-right px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">Max RPN</th>
                  </tr>
                </thead>
                <tbody>
                  {items.map(a => {
                    const stCfg = statusConfig[a.status] || statusConfig.borrador
                    return (
                      <tr key={a.id} className="border-b border-gray-700/30 hover:bg-gray-700/20 transition-colors cursor-pointer"
                        onClick={() => navigate(`/quality/amfe/${a.id}`)}>
                        <td className="px-4 py-3 font-mono font-semibold text-gray-200">{a.amfe_code}</td>
                        <td className="px-4 py-3 text-gray-300 truncate max-w-xs">{a.title}</td>
                        <td className="px-4 py-3 text-gray-500 dark:text-gray-400">{typeLabels[a.amfe_type] || a.amfe_type}</td>
                        <td className="px-4 py-3">
                          <span className={clsx('inline-flex px-2.5 py-1 rounded-full text-xs font-medium', stCfg.bg, stCfg.text)}>{stCfg.label}</span>
                        </td>
                        <td className="px-4 py-3 font-mono text-gray-500 dark:text-gray-400">{a.die_number || '-'}</td>
                        <td className="px-4 py-3 text-right text-gray-500 dark:text-gray-400">{a.total_lines}</td>
                        <td className="px-4 py-3 text-right">
                          <RpnBadge rpn={a.max_rpn} />
                        </td>
                      </tr>
                    )
                  })}
                </tbody>
              </table>
            </div>

            {/* Mobile */}
            <div className="md:hidden divide-y divide-gray-700/30">
              {items.map(a => {
                const stCfg = statusConfig[a.status] || statusConfig.borrador
                return (
                  <div key={a.id} onClick={() => navigate(`/quality/amfe/${a.id}`)} className="p-4 cursor-pointer active:bg-gray-700/20">
                    <div className="flex items-center justify-between mb-1">
                      <span className="font-mono font-semibold text-gray-200">{a.amfe_code}</span>
                      <span className={clsx('inline-flex px-2.5 py-1 rounded-full text-xs font-medium', stCfg.bg, stCfg.text)}>{stCfg.label}</span>
                    </div>
                    <p className="text-xs text-gray-500 dark:text-gray-400 truncate mb-2">{a.title}</p>
                    <div className="flex items-center justify-between text-xs text-gray-600 dark:text-gray-300">
                      <span>{typeLabels[a.amfe_type]}</span>
                      <RpnBadge rpn={a.max_rpn} />
                    </div>
                  </div>
                )
              })}
            </div>
          </>
        )}
      </div>

      {/* Paginación */}
      <div className="flex items-center justify-center gap-3">
        <button onClick={() => setPage(p => Math.max(1, p - 1))} disabled={page <= 1}
          className="flex items-center gap-1 px-3 py-1.5 text-sm text-gray-500 dark:text-gray-400 hover:bg-gray-700/50 rounded-lg transition-colors disabled:opacity-40 disabled:cursor-not-allowed">
          <ChevronLeft size={16} /> Anterior
        </button>
        <span className="px-3 py-1.5 text-sm text-gray-500 dark:text-gray-400 font-medium">Página {page}</span>
        <button onClick={() => setPage(p => p + 1)} disabled={items.length < PAGE_SIZE}
          className="flex items-center gap-1 px-3 py-1.5 text-sm text-gray-500 dark:text-gray-400 hover:bg-gray-700/50 rounded-lg transition-colors disabled:opacity-40 disabled:cursor-not-allowed">
          Siguiente <ChevronRight size={16} />
        </button>
      </div>
    </div>
  )
}

function RpnBadge({ rpn }: { rpn: number }) {
  if (!rpn && rpn !== 0) return <span className="text-xs text-gray-600 dark:text-gray-300">-</span>
  const cls = rpn >= 200 ? 'text-red-400 font-bold' : rpn >= 100 ? 'text-orange-400 font-semibold' : rpn >= 50 ? 'text-yellow-400' : 'text-green-400'
  return <span className={clsx('text-xs', cls)}>{rpn}</span>
}


