/**
 * TechnicalDataSheets - PaverBD
 * Fitxes Tècniques: Vista unificada de totes les fitxes tècniques del sistema.
 * Basada en engineering.products + product_versions.
 * Dark theme, EntityLink per troquels, badges per estat.
 */
import { useState, useMemo } from 'react'
import { useTranslation } from 'react-i18next'
import { useNavigate } from 'react-router-dom'
import {
  ClipboardList, Search, Filter, ChevronLeft, ChevronRight,
  Eye, FileDown, Pencil, X,
} from 'lucide-react'
import clsx from 'clsx'
import { useProducts } from '../hooks/useApi'
import EntityLink from '../components/ui/EntityLink'
import { normalizeApiList } from '../utils/normalizeApiList'

// ─── Tipus ────────────────────────────────────────────────────────────────────

interface ProductRow {
  id: string
  internal_code: string
  customer_part_number?: string
  drawing_number?: string
  name: string
  product_family?: string
  product_type?: string
  status: string
  customer_name?: string
  company_name?: string
  current_change_level?: string
  die_numbers?: string
  die_ids?: string
  versions_count?: number
  modified_at?: string
  created_at?: string
  [key: string]: unknown
}

// ─── Config d'estat ───────────────────────────────────────────────────────────

const STATUS_CFG: Record<string, { label: string; bg: string; text: string }> = {
  development: { label: 'Desenvolupament', bg: 'bg-blue-900/60',   text: 'text-blue-300' },
  prototype:   { label: 'Prototip',        bg: 'bg-purple-900/60', text: 'text-purple-300' },
  pre_series:  { label: 'Pre-sèrie',       bg: 'bg-yellow-900/60', text: 'text-yellow-300' },
  active:      { label: 'Actiu',           bg: 'bg-green-900/60',  text: 'text-green-300' },
  obsolete:    { label: 'Obsolet',         bg: 'bg-red-900/60',    text: 'text-red-300' },
}

const STATUS_OPTIONS = [
  { value: '', label: 'Tots els estats' },
  { value: 'development', label: 'Desenvolupament' },
  { value: 'prototype',   label: 'Prototip' },
  { value: 'pre_series',  label: 'Pre-sèrie' },
  { value: 'active',      label: 'Actiu' },
  { value: 'obsolete',    label: 'Obsolet' },
]

const PAGE_SIZE = 20

// ─── Component ────────────────────────────────────────────────────────────────

export default function TechnicalDataSheets() {
  const { t } = useTranslation()
  const navigate = useNavigate()

  const [search, setSearch]   = useState('')
  const [status, setStatus]   = useState('')
  const [page, setPage]       = useState(1)

  // Debounce intern: aplica el filtre de cerca al servidor
  const [debouncedSearch, setDebouncedSearch] = useState('')
  const debounceRef = useMemo<{ timer: ReturnType<typeof setTimeout> | null }>(() => ({ timer: null }), [])

  const handleSearchChange = (val: string) => {
    setSearch(val)
    if (debounceRef.timer) clearTimeout(debounceRef.timer)
    debounceRef.timer = setTimeout(() => { setDebouncedSearch(val); setPage(1) }, 320)
  }

  const apiParams: Record<string, unknown> = { page, page_size: PAGE_SIZE }
  if (debouncedSearch) apiParams.search = debouncedSearch
  if (status)          apiParams.status = status

  const { data: rawData, isLoading } = useProducts(apiParams)

  const items: ProductRow[] = useMemo(() => normalizeApiList<ProductRow>(rawData), [rawData])
  const hasFilters = !!(search || status)

  const clearFilters = () => { setSearch(''); setDebouncedSearch(''); setStatus(''); setPage(1) }

  // Acció descarrega PDF: navega a la fitxa de vida del producte
  const handleDownload = (e: React.MouseEvent, id: string) => {
    e.stopPropagation()
    navigate(`/products/${id}`)
  }

  const handleEdit = (e: React.MouseEvent, id: string) => {
    e.stopPropagation()
    navigate(`/products/${id}`)
  }

  return (
    <div className="space-y-6">
      {/* Capçalera */}
      <div className="flex items-center gap-3">
        <ClipboardList className="text-[#c8a96e]" size={28} />
        <div>
          <h1 className="text-2xl font-bold text-gray-100">
            {t('technicalDataSheets.title')}
          </h1>
          <p className="text-sm text-gray-500 dark:text-gray-400 mt-0.5">
            {t('technicalDataSheets.subtitle')}
          </p>
        </div>
        <span className="ml-auto px-2.5 py-0.5 rounded-full bg-[#c8a96e]/10 text-[#c8a96e] text-sm font-semibold">
          {items.length}
        </span>
      </div>

      {/* Filtres */}
      <div className="bg-gray-800/50 border border-gray-700/50 rounded-xl p-4 space-y-3">
        <div className="flex items-center justify-between">
          <div className="flex items-center gap-2 text-gray-500 dark:text-gray-400">
            <Filter size={15} />
            <span className="text-sm font-medium">
              {t('common.filters', 'Filtres')}
            </span>
          </div>
          {hasFilters && (
            <button
              onClick={clearFilters}
              className="flex items-center gap-1 text-xs text-[#c8a96e] hover:underline"
            >
              <X size={12} />
              {t('common.clearFilters')}
            </button>
          )}
        </div>

        <div className="flex flex-col sm:flex-row gap-3">
          {/* Cerca de text */}
          <div className="relative flex-1">
            <Search size={15} className="absolute left-3 top-1/2 -translate-y-1/2 text-gray-600 dark:text-gray-300 pointer-events-none" />
            <input
              type="text"
              value={search}
              onChange={e => handleSearchChange(e.target.value)}
              placeholder={t('technicalDataSheets.searchPlaceholder')}
              className="w-full pl-9 pr-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 placeholder-gray-500 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e] transition-colors"
            />
          </div>

          {/* Estat */}
          <select
            value={status}
            onChange={e => { setStatus(e.target.value); setPage(1) }}
            className="px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e] transition-colors"
          >
            {STATUS_OPTIONS.map(o => (
              <option key={o.value} value={o.value}>{o.label}</option>
            ))}
          </select>
        </div>
      </div>

      {/* Taula */}
      <div className="bg-gray-800/50 border border-gray-700/50 rounded-xl overflow-hidden">
        {isLoading ? (
          <div className="flex items-center justify-center py-16">
            <svg className="animate-spin h-8 w-8 text-[#c8a96e]" viewBox="0 0 24 24">
              <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" fill="none" />
              <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8v4a4 4 0 00-4 4H4z" />
            </svg>
          </div>
        ) : items.length === 0 ? (
          <div className="flex flex-col items-center justify-center py-16 text-gray-600 dark:text-gray-300">
            <ClipboardList size={40} className="mb-3 opacity-40" />
            <p className="text-sm">{t('technicalDataSheets.empty')}</p>
            {hasFilters && (
              <button onClick={clearFilters} className="mt-2 text-xs text-[#c8a96e] hover:underline">
                {t('common.clearFilters')}
              </button>
            )}
          </div>
        ) : (
          <>
            {/* Taula desktop */}
            <div className="hidden md:block overflow-x-auto">
              <table className="w-full text-sm">
                <thead>
                  <tr className="border-b border-gray-700/50 bg-gray-900/30">
                    <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400 whitespace-nowrap">
                      {t('common.reference')}
                    </th>
                    <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">
                      {t('common.name')}
                    </th>
                    <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400 whitespace-nowrap">
                      {t('technicalDataSheets.die')}
                    </th>
                    <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400 whitespace-nowrap">
                      {t('technicalDataSheets.material')}
                    </th>
                    <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400 whitespace-nowrap">
                      {t('technicalDataSheets.customer')}
                    </th>
                    <th className="text-center px-4 py-3 font-semibold text-gray-500 dark:text-gray-400 whitespace-nowrap">
                      {t('technicalDataSheets.revision')}
                    </th>
                    <th className="text-center px-4 py-3 font-semibold text-gray-500 dark:text-gray-400 whitespace-nowrap">
                      {t('common.status')}
                    </th>
                    <th className="text-left px-4 py-3 font-semibold text-gray-500 dark:text-gray-400 whitespace-nowrap">
                      {t('technicalDataSheets.lastUpdate')}
                    </th>
                    <th className="text-center px-4 py-3 font-semibold text-gray-500 dark:text-gray-400">
                      {t('common.actions')}
                    </th>
                  </tr>
                </thead>
                <tbody>
                  {items.map(row => {
                    const stCfg = STATUS_CFG[row.status] ?? STATUS_CFG.active
                    const dieNumbers = String(row.die_numbers || '').split(', ').filter(Boolean)
                    const dieIds     = String(row.die_ids    || '').split(',').filter(Boolean)
                    const updatedAt  = row.modified_at ?? row.created_at

                    return (
                      <tr
                        key={row.id}
                        onClick={() => navigate(`/products/${row.id}`)}
                        className="border-b border-gray-700/30 hover:bg-gray-700/20 transition-colors cursor-pointer"
                      >
                        {/* Referència */}
                        <td className="px-4 py-3">
                          <span className="font-mono font-semibold text-gray-200">{row.internal_code}</span>
                          {row.customer_part_number && (
                            <div className="text-xs text-gray-600 dark:text-gray-300 font-mono mt-0.5">{row.customer_part_number}</div>
                          )}
                        </td>

                        {/* Nom */}
                        <td className="px-4 py-3 text-gray-300 max-w-[220px] truncate" title={row.name}>
                          {row.name}
                          {row.product_family && (
                            <span className="ml-1.5 text-xs text-gray-600 dark:text-gray-300">[{row.product_family}]</span>
                          )}
                        </td>

                        {/* Troquel EntityLink */}
                        <td className="px-4 py-3">
                          {dieNumbers.length > 0 ? (
                            <div className="flex flex-wrap gap-1" onClick={e => e.stopPropagation()}>
                              {dieNumbers.map((num, i) => (
                                <EntityLink key={dieIds[i] ?? i} type="die" id={dieIds[i]} label={num} />
                              ))}
                            </div>
                          ) : (
                            <span className="text-gray-600">—</span>
                          )}
                        </td>

                        {/* Material / Plànol */}
                        <td className="px-4 py-3 font-mono text-xs text-gray-500 dark:text-gray-400">
                          {row.drawing_number || <span className="text-gray-600">—</span>}
                        </td>

                        {/* Client */}
                        <td className="px-4 py-3 text-gray-500 dark:text-gray-400 text-xs whitespace-nowrap">
                          {row.customer_name || '—'}
                        </td>

                        {/* Revisió */}
                        <td className="px-4 py-3 text-center">
                          {row.current_change_level ? (
                            <span className="font-mono text-xs font-semibold text-[#c8a96e]">
                              {row.current_change_level}
                            </span>
                          ) : (
                            <span className="text-gray-600">—</span>
                          )}
                        </td>

                        {/* Estat badge */}
                        <td className="px-4 py-3 text-center">
                          <span className={clsx(
                            'inline-flex px-2 py-0.5 rounded-full text-xs font-medium whitespace-nowrap',
                            stCfg.bg, stCfg.text
                          )}>
                            {stCfg.label}
                          </span>
                        </td>

                        {/* Data */}
                        <td className="px-4 py-3 text-xs text-gray-600 dark:text-gray-300 whitespace-nowrap">
                          {updatedAt
                            ? new Date(String(updatedAt)).toLocaleDateString('ca-ES', { day: '2-digit', month: '2-digit', year: 'numeric' })
                            : '—'}
                        </td>

                        {/* Accions */}
                        <td className="px-4 py-3">
                          <div className="flex items-center justify-center gap-1" onClick={e => e.stopPropagation()}>
                            <button
                              onClick={() => navigate(`/products/${row.id}`)}
                              title={t('common.view')}
                              className="p-1.5 rounded-lg text-gray-500 dark:text-gray-400 hover:text-gray-200 hover:bg-gray-700/50 transition-colors"
                            >
                              <Eye size={14} />
                            </button>
                            <button
                              onClick={e => handleDownload(e, row.id)}
                              title={t('technicalDataSheets.downloadPdf')}
                              className="p-1.5 rounded-lg text-gray-500 dark:text-gray-400 hover:text-[#c8a96e] hover:bg-[#c8a96e]/10 transition-colors"
                            >
                              <FileDown size={14} />
                            </button>
                            <button
                              onClick={e => handleEdit(e, row.id)}
                              title={t('common.edit')}
                              className="p-1.5 rounded-lg text-gray-500 dark:text-gray-400 hover:text-blue-400 hover:bg-blue-900/20 transition-colors"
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

            {/* Targetes mòbil */}
            <div className="md:hidden divide-y divide-gray-700/30">
              {items.map(row => {
                const stCfg     = STATUS_CFG[row.status] ?? STATUS_CFG.active
                const dieNumbers = String(row.die_numbers || '').split(', ').filter(Boolean)
                const dieIds     = String(row.die_ids    || '').split(',').filter(Boolean)

                return (
                  <div
                    key={row.id}
                    onClick={() => navigate(`/products/${row.id}`)}
                    className="p-4 hover:bg-gray-700/20 transition-colors cursor-pointer"
                  >
                    <div className="flex items-start justify-between gap-2 mb-1.5">
                      <div>
                        <span className="font-mono font-semibold text-gray-200">{row.internal_code}</span>
                        {row.customer_part_number && (
                          <span className="ml-2 text-xs text-gray-600 dark:text-gray-300 font-mono">{row.customer_part_number}</span>
                        )}
                      </div>
                      <span className={clsx(
                        'inline-flex px-2 py-0.5 rounded-full text-xs font-medium whitespace-nowrap flex-shrink-0',
                        stCfg.bg, stCfg.text
                      )}>
                        {stCfg.label}
                      </span>
                    </div>

                    <p className="text-sm text-gray-300 truncate mb-2">{row.name}</p>

                    <div className="flex flex-wrap gap-2 text-xs text-gray-600 dark:text-gray-300">
                      {dieNumbers.length > 0 && (
                        <div className="flex flex-wrap gap-1" onClick={e => e.stopPropagation()}>
                          {dieNumbers.map((num, i) => (
                            <EntityLink key={dieIds[i] ?? i} type="die" id={dieIds[i]} label={num} />
                          ))}
                        </div>
                      )}
                      {row.customer_name && <span>{row.customer_name}</span>}
                      {row.current_change_level && (
                        <span className="font-mono text-[#c8a96e]">Rev. {row.current_change_level}</span>
                      )}
                    </div>
                  </div>
                )
              })}
            </div>
          </>
        )}
      </div>

      {/* Paginació */}
      <div className="flex items-center justify-center gap-3">
        <button
          onClick={() => setPage(p => Math.max(1, p - 1))}
          disabled={page <= 1}
          className="flex items-center gap-1 px-3 py-1.5 text-sm text-gray-500 dark:text-gray-400 hover:bg-gray-700/50 rounded-lg transition-colors disabled:opacity-40 disabled:cursor-not-allowed"
        >
          <ChevronLeft size={16} />
          {t('common.previous')}
        </button>
        <span className="px-3 py-1.5 text-sm text-gray-500 dark:text-gray-400 font-medium">
          {t('common.page')} {page}
        </span>
        <button
          onClick={() => setPage(p => p + 1)}
          disabled={items.length < PAGE_SIZE}
          className="flex items-center gap-1 px-3 py-1.5 text-sm text-gray-500 dark:text-gray-400 hover:bg-gray-700/50 rounded-lg transition-colors disabled:opacity-40 disabled:cursor-not-allowed"
        >
          {t('common.next')}
          <ChevronRight size={16} />
        </button>
      </div>
    </div>
  )
}
