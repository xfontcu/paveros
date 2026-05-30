/**
 * EngineeringClientDocs - PaverBD
 * Hub de Documentació Client: plànols, especificacions, normes, correus,
 * aprovacions i altres documents vinculats a troquels i peces per a clients.
 */
import { useState, useMemo } from 'react'
import { useTranslation } from 'react-i18next'
import { useNavigate } from 'react-router-dom'
import {
  FileText, Search, Plus, Filter, X, Download,
  ChevronLeft, ChevronRight, Users, Tag,
  CheckCircle, Clock, AlertTriangle, Archive,
  FileCode, FileCheck,
} from 'lucide-react'
import { useDocVaultDocuments } from '../hooks/useApi'
import { usePermissions } from '../hooks/usePermissions'
import { normalizeApiList } from '../utils/normalizeApiList'
import EntityLink from '../components/ui/EntityLink'
import clsx from 'clsx'

// ── Types ──────────────────────────────────────────────────────────────────

interface ClientDoc {
  id: string
  document_number: string
  title: string
  description?: string
  document_type: string
  status: string
  current_version: number
  file_name: string
  file_extension?: string
  file_size_bytes?: number
  created_at: string
  modified_at: string
  repo_code: string
  repo_name: string
  subido_por: string
  tags?: string
  // Linked entities (may be null if not linked)
  die_id?: string | null
  die_number?: string | null
  product_id?: string | null
  product_ref?: string | null
  customer_name?: string | null
  [key: string]: unknown
}

// ── Constants ──────────────────────────────────────────────────────────────

/** Document types considered "client documentation" */
const CLIENT_DOC_TYPES = [
  'plano',
  'ficha_tecnica',
  'certificado',
  'contrato',
  'acta',
  'reclamacion',
  'oferta',
  'pedido',
  'procedimiento',
  'instruccion',
  'otro',
]

const DOC_TYPE_LABELS: Record<string, string> = {
  plano:        'Plànol',
  ficha_tecnica:'Ficha Tècnica',
  certificado:  'Certificat',
  contrato:     'Contracte',
  acta:         'Acta / Aprovació',
  reclamacion:  'Reclamació',
  oferta:       'Oferta',
  pedido:       'Comanda',
  procedimiento:'Procediment',
  instruccion:  'Instrucció',
  otro:         'Altre',
}

const DOC_TYPE_LABELS_ES: Record<string, string> = {
  plano:        'Plano',
  ficha_tecnica:'Ficha Técnica',
  certificado:  'Certificado',
  contrato:     'Contrato',
  acta:         'Acta / Aprobación',
  reclamacion:  'Reclamación',
  oferta:       'Oferta',
  pedido:       'Pedido',
  procedimiento:'Procedimiento',
  instruccion:  'Instrucción',
  otro:         'Otro',
}

const STATUS_CONFIG: Record<string, { color: string; icon: typeof CheckCircle; label: string }> = {
  borrador:    { color: 'bg-gray-100 text-gray-700 dark:bg-gray-700 dark:text-gray-300',           icon: Clock,         label: 'Esborrany' },
  en_revisión: { color: 'bg-yellow-100 text-yellow-700 dark:bg-yellow-900/30 dark:text-yellow-400', icon: AlertTriangle,  label: 'En Revisió' },
  aprobado:    { color: 'bg-green-100 text-green-700 dark:bg-green-900/30 dark:text-green-400',     icon: CheckCircle,   label: 'Aprovat' },
  publicado:   { color: 'bg-blue-100 text-blue-700 dark:bg-blue-900/30 dark:text-blue-400',         icon: FileCheck,     label: 'Publicat' },
  obsoleto:    { color: 'bg-red-100 text-red-700 dark:bg-red-900/30 dark:text-red-400',             icon: Archive,       label: 'Obsolet' },
  archivado:   { color: 'bg-purple-100 text-purple-700 dark:bg-purple-900/30 dark:text-purple-400', icon: Archive,       label: 'Arxivat' },
}

const TYPE_ICONS: Record<string, typeof FileText> = {
  plano:        FileCode,
  ficha_tecnica:FileText,
  certificado:  FileCheck,
  acta:         FileCheck,
  reclamacion:  AlertTriangle,
  otro:         FileText,
}

const PAGE_SIZE = 25

// ── Helpers ────────────────────────────────────────────────────────────────

function formatBytes(bytes?: number): string {
  if (!bytes) return '-'
  if (bytes < 1024) return `${bytes} B`
  if (bytes < 1024 * 1024) return `${(bytes / 1024).toFixed(1)} KB`
  return `${(bytes / (1024 * 1024)).toFixed(1)} MB`
}

function formatDate(dateStr: string): string {
  if (!dateStr) return '-'
  return new Date(dateStr).toLocaleDateString('ca-ES', { day: '2-digit', month: 'short', year: 'numeric' })
}

// ── Component ──────────────────────────────────────────────────────────────

export default function EngineeringClientDocs() {
  const { t, i18n } = useTranslation('engineeringClientDocs')
  const navigate = useNavigate()
  const { canWrite } = usePermissions()
  const isCa = i18n.language === 'ca'

  // ── State ────────────────────────────────────────────────────────────────
  const [searchQuery, setSearchQuery] = useState('')
  const [typeFilter, setTypeFilter] = useState('')
  const [statusFilter, setStatusFilter] = useState('')
  const [customerFilter, setCustomerFilter] = useState('')
  const [page, setPage] = useState(1)
  const [showFilters, setShowFilters] = useState(false)

  // ── API ──────────────────────────────────────────────────────────────────
  const queryParams: Record<string, unknown> = {
    page,
    page_size: PAGE_SIZE,
    document_types: CLIENT_DOC_TYPES.join(','),
  }
  if (typeFilter) queryParams.document_type = typeFilter
  if (statusFilter) queryParams.status = statusFilter
  if (searchQuery.trim()) queryParams.q = searchQuery.trim()
  if (customerFilter.trim()) queryParams.customer = customerFilter.trim()

  const { data: docsData, isLoading } = useDocVaultDocuments(queryParams)

  const items = useMemo(() => {
    const d = docsData as { items?: ClientDoc[]; total?: number } | undefined
    return { items: normalizeApiList<ClientDoc>(d?.items), total: d?.total ?? 0 }
  }, [docsData])

  const totalPages = Math.max(1, Math.ceil(items.total / PAGE_SIZE))

  const hasFilters = !!(searchQuery || typeFilter || statusFilter || customerFilter)

  const handleResetFilters = () => {
    setSearchQuery('')
    setTypeFilter('')
    setStatusFilter('')
    setCustomerFilter('')
    setPage(1)
  }

  // ── Unique customer names from current page (for filter suggestions) ─────
  const customerNames = useMemo(() => {
    const names = items.items
      .map(d => d.customer_name)
      .filter((n): n is string => !!n)
    return [...new Set(names)].sort()
  }, [items.items])

  // ── Stats strip ──────────────────────────────────────────────────────────
  const stats = useMemo(() => {
    const all = items.items
    return {
      total: items.total,
      approved: all.filter(d => d.status === 'aprobado' || d.status === 'publicado').length,
      pending: all.filter(d => d.status === 'en_revisión' || d.status === 'borrador').length,
      obsolete: all.filter(d => d.status === 'obsoleto').length,
    }
  }, [items])

  const typeLabel = (type: string) =>
    isCa ? (DOC_TYPE_LABELS[type] || type) : (DOC_TYPE_LABELS_ES[type] || type)

  // ── Render ────────────────────────────────────────────────────────────────
  return (
    <div className="space-y-5">

      {/* ── Header ── */}
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-3">
        <div className="flex items-center gap-3">
          <div className="w-10 h-10 rounded-xl bg-paver-blue/10 flex items-center justify-center">
            <FileText size={22} className="text-paver-blue" />
          </div>
          <div>
            <h1 className="text-xl font-bold text-gray-800 dark:text-gray-100">
              {t('title')}
            </h1>
            <p className="text-xs text-gray-500 dark:text-gray-400">
              {t('subtitle')}
            </p>
          </div>
        </div>
        {canWrite('gmao') && (
          <button
            onClick={() => navigate('/documents/upload')}
            className="flex items-center gap-2 px-4 py-2.5 bg-paver-blue text-white rounded-lg hover:bg-paver-blue/90 transition-colors text-sm font-medium shadow-sm"
          >
            <Plus size={16} />
            {t('newDocument')}
          </button>
        )}
      </div>

      {/* ── Stats strip ── */}
      <div className="grid grid-cols-2 sm:grid-cols-4 gap-3">
        {[
          { label: t('statTotal'),    value: stats.total,    color: 'text-paver-blue',   bg: 'bg-paver-blue/5' },
          { label: t('statApproved'), value: stats.approved, color: 'text-green-600',    bg: 'bg-green-50 dark:bg-green-900/10' },
          { label: t('statPending'),  value: stats.pending,  color: 'text-yellow-600',   bg: 'bg-yellow-50 dark:bg-yellow-900/10' },
          { label: t('statObsolete'), value: stats.obsolete, color: 'text-red-600',      bg: 'bg-red-50 dark:bg-red-900/10' },
        ].map(s => (
          <div key={s.label} className={clsx('rounded-xl px-4 py-3 border border-gray-100 dark:border-gray-700', s.bg)}>
            <p className={clsx('text-2xl font-bold', s.color)}>{s.value}</p>
            <p className="text-xs text-gray-500 dark:text-gray-400 mt-0.5">{s.label}</p>
          </div>
        ))}
      </div>

      {/* ── Search bar ── */}
      <div className="relative">
        <Search size={18} className="absolute left-4 top-1/2 -translate-y-1/2 text-gray-500 dark:text-gray-400" />
        <input
          type="text"
          value={searchQuery}
          onChange={e => { setSearchQuery(e.target.value); setPage(1) }}
          placeholder={t('searchPlaceholder')}
          className="w-full pl-11 pr-4 py-3 border border-gray-200 dark:border-gray-600 rounded-xl text-sm bg-white dark:bg-gray-800 text-gray-800 dark:text-gray-100 focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue shadow-sm"
        />
        <button
          onClick={() => setShowFilters(v => !v)}
          className={clsx(
            'absolute right-3 top-1/2 -translate-y-1/2 flex items-center gap-1.5 px-3 py-1.5 rounded-lg text-xs font-medium transition-colors',
            showFilters
              ? 'bg-paver-blue text-white'
              : 'bg-gray-100 dark:bg-gray-700 text-gray-600 dark:text-gray-300 hover:bg-gray-200 dark:hover:bg-gray-600'
          )}
        >
          <Filter size={13} />
          {t('filters')}
          {hasFilters && (
            <span className="ml-1 w-4 h-4 bg-paver-blue text-white rounded-full text-[10px] flex items-center justify-center leading-none">
              !
            </span>
          )}
        </button>
      </div>

      {/* ── Filter panel ── */}
      {showFilters && (
        <div className="bg-white dark:bg-gray-800 border border-gray-100 dark:border-gray-700 rounded-xl p-4 shadow-sm">
          <div className="flex items-center justify-between mb-3">
            <span className="text-sm font-medium text-gray-700 dark:text-gray-200 flex items-center gap-2">
              <Filter size={14} className="text-gray-500 dark:text-gray-400" />
              {t('advancedFilters')}
            </span>
            {hasFilters && (
              <button onClick={handleResetFilters} className="text-xs text-paver-blue hover:underline flex items-center gap-1">
                <X size={12} />
                {t('clearFilters')}
              </button>
            )}
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
            {/* Tipus */}
            <div>
              <label className="block text-xs text-gray-500 dark:text-gray-400 mb-1.5 font-medium">
                <Tag size={11} className="inline mr-1" />{t('documentType')}
              </label>
              <select
                value={typeFilter}
                onChange={e => { setTypeFilter(e.target.value); setPage(1) }}
                className="w-full px-3 py-2 border border-gray-200 dark:border-gray-600 rounded-lg text-sm bg-white dark:bg-gray-700 text-gray-800 dark:text-gray-200 focus:outline-none focus:ring-2 focus:ring-paver-blue/20"
              >
                <option value="">{t('allTypes')}</option>
                {CLIENT_DOC_TYPES.map(type => (
                  <option key={type} value={type}>{typeLabel(type)}</option>
                ))}
              </select>
            </div>

            {/* Estat */}
            <div>
              <label className="block text-xs text-gray-500 dark:text-gray-400 mb-1.5 font-medium">
                <CheckCircle size={11} className="inline mr-1" />{t('status')}
              </label>
              <select
                value={statusFilter}
                onChange={e => { setStatusFilter(e.target.value); setPage(1) }}
                className="w-full px-3 py-2 border border-gray-200 dark:border-gray-600 rounded-lg text-sm bg-white dark:bg-gray-700 text-gray-800 dark:text-gray-200 focus:outline-none focus:ring-2 focus:ring-paver-blue/20"
              >
                <option value="">{t('allStatuses')}</option>
                {Object.entries(STATUS_CONFIG).map(([k, v]) => (
                  <option key={k} value={k}>{v.label}</option>
                ))}
              </select>
            </div>

            {/* Client */}
            <div>
              <label className="block text-xs text-gray-500 dark:text-gray-400 mb-1.5 font-medium">
                <Users size={11} className="inline mr-1" />{t('customer')}
              </label>
              {customerNames.length > 0 ? (
                <select
                  value={customerFilter}
                  onChange={e => { setCustomerFilter(e.target.value); setPage(1) }}
                  className="w-full px-3 py-2 border border-gray-200 dark:border-gray-600 rounded-lg text-sm bg-white dark:bg-gray-700 text-gray-800 dark:text-gray-200 focus:outline-none focus:ring-2 focus:ring-paver-blue/20"
                >
                  <option value="">{t('allCustomers')}</option>
                  {customerNames.map(name => (
                    <option key={name} value={name}>{name}</option>
                  ))}
                </select>
              ) : (
                <input
                  type="text"
                  value={customerFilter}
                  onChange={e => { setCustomerFilter(e.target.value); setPage(1) }}
                  placeholder={t('customerNamePlaceholder')}
                  className="w-full px-3 py-2 border border-gray-200 dark:border-gray-600 rounded-lg text-sm bg-white dark:bg-gray-700 text-gray-800 dark:text-gray-200 focus:outline-none focus:ring-2 focus:ring-paver-blue/20"
                />
              )}
            </div>
          </div>
        </div>
      )}

      {/* ── Results ── */}
      <div>
        {isLoading ? (
          <div className="flex items-center justify-center py-20">
            <svg className="animate-spin h-7 w-7 text-paver-blue" viewBox="0 0 24 24">
              <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" fill="none" />
              <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8v4a4 4 0 00-4 4H4z" />
            </svg>
          </div>
        ) : items.items.length === 0 ? (
          <div className="flex flex-col items-center justify-center py-20 text-gray-500 dark:text-gray-400">
            <FileText size={44} className="mb-3 opacity-30" />
            <p className="text-sm font-medium">{t('noDocumentsFound')}</p>
            <p className="text-xs mt-1 opacity-70">{t('noDocumentsHint')}</p>
            {hasFilters && (
              <button
                onClick={handleResetFilters}
                className="mt-4 text-xs text-paver-blue hover:underline"
              >
                {t('clearFilters')}
              </button>
            )}
          </div>
        ) : (
          <div className="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-100 dark:border-gray-700 overflow-hidden">
            <table className="w-full text-sm">
              <thead>
                <tr className="border-b border-gray-100 dark:border-gray-700 bg-gray-50 dark:bg-gray-700/50 text-left">
                  <th className="px-4 py-3 font-semibold text-gray-500 dark:text-gray-400 text-xs uppercase tracking-wide">
                    {t('document')}
                  </th>
                  <th className="px-4 py-3 font-semibold text-gray-500 dark:text-gray-400 text-xs uppercase tracking-wide hidden sm:table-cell">
                    {t('type')}
                  </th>
                  <th className="px-4 py-3 font-semibold text-gray-500 dark:text-gray-400 text-xs uppercase tracking-wide hidden md:table-cell">
                    {t('dieProduct')}
                  </th>
                  <th className="px-4 py-3 font-semibold text-gray-500 dark:text-gray-400 text-xs uppercase tracking-wide hidden lg:table-cell">
                    {t('customer')}
                  </th>
                  <th className="px-4 py-3 font-semibold text-gray-500 dark:text-gray-400 text-xs uppercase tracking-wide">
                    {t('status')}
                  </th>
                  <th className="px-4 py-3 font-semibold text-gray-500 dark:text-gray-400 text-xs uppercase tracking-wide hidden xl:table-cell">
                    {t('size')}
                  </th>
                  <th className="px-4 py-3 font-semibold text-gray-500 dark:text-gray-400 text-xs uppercase tracking-wide hidden xl:table-cell">
                    {t('date')}
                  </th>
                  <th className="px-4 py-3 font-semibold text-gray-500 dark:text-gray-400 text-xs uppercase tracking-wide w-10">
                    {/* Actions */}
                  </th>
                </tr>
              </thead>
              <tbody className="divide-y divide-gray-50 dark:divide-gray-700/50">
                {items.items.map((doc: ClientDoc) => {
                  const Icon = TYPE_ICONS[doc.document_type] || FileText
                  const statusCfg = STATUS_CONFIG[doc.status] || STATUS_CONFIG.borrador
                  const StatusIcon = statusCfg.icon

                  return (
                    <tr
                      key={doc.id}
                      onClick={() => navigate(`/documents/${doc.id}`)}
                      className="hover:bg-gray-50 dark:hover:bg-gray-700/40 cursor-pointer transition-colors group"
                    >
                      {/* Document */}
                      <td className="px-4 py-3">
                        <div className="flex items-start gap-3">
                          <div className="mt-0.5 w-8 h-8 rounded-lg bg-paver-blue/8 flex items-center justify-center flex-shrink-0">
                            <Icon size={16} className="text-paver-blue" />
                          </div>
                          <div className="min-w-0">
                            <p className="font-medium text-gray-800 dark:text-gray-100 truncate max-w-[200px] lg:max-w-xs">
                              {doc.title}
                            </p>
                            <p className="text-xs text-gray-500 dark:text-gray-400 truncate">
                              {doc.document_number}
                              {doc.current_version > 1 && (
                                <span className="ml-1.5 text-gray-300">v{doc.current_version}</span>
                              )}
                            </p>
                          </div>
                        </div>
                      </td>

                      {/* Tipus */}
                      <td className="px-4 py-3 hidden sm:table-cell">
                        <span className="text-xs px-2 py-1 rounded-md bg-gray-100 dark:bg-gray-700 text-gray-600 dark:text-gray-300 font-medium">
                          {typeLabel(doc.document_type)}
                        </span>
                      </td>

                      {/* Troquel / Peça */}
                      <td className="px-4 py-3 hidden md:table-cell">
                        <div className="space-y-0.5" onClick={e => e.stopPropagation()}>
                          {doc.die_id && doc.die_number ? (
                            <EntityLink
                              type="die"
                              id={doc.die_id}
                              label={doc.die_number}
                              className="text-xs"
                            />
                          ) : null}
                          {doc.product_id && doc.product_ref ? (
                            <EntityLink
                              type="product"
                              id={doc.product_id}
                              label={doc.product_ref}
                              className="text-xs"
                            />
                          ) : null}
                          {!doc.die_id && !doc.product_id && (
                            <span className="text-xs text-gray-300 dark:text-gray-600">—</span>
                          )}
                        </div>
                      </td>

                      {/* Client */}
                      <td className="px-4 py-3 hidden lg:table-cell">
                        {doc.customer_name ? (
                          <span className="flex items-center gap-1.5 text-xs text-gray-600 dark:text-gray-300">
                            <Users size={12} className="text-gray-500 dark:text-gray-400" />
                            {doc.customer_name}
                          </span>
                        ) : (
                          <span className="text-xs text-gray-300 dark:text-gray-600">—</span>
                        )}
                      </td>

                      {/* Estat */}
                      <td className="px-4 py-3">
                        <span className={clsx(
                          'inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-xs font-medium',
                          statusCfg.color
                        )}>
                          <StatusIcon size={10} />
                          {statusCfg.label}
                        </span>
                      </td>

                      {/* Mida */}
                      <td className="px-4 py-3 hidden xl:table-cell text-xs text-gray-500 dark:text-gray-400">
                        {formatBytes(doc.file_size_bytes)}
                      </td>

                      {/* Data */}
                      <td className="px-4 py-3 hidden xl:table-cell text-xs text-gray-500 dark:text-gray-400">
                        {formatDate(doc.modified_at || doc.created_at)}
                      </td>

                      {/* Download */}
                      <td className="px-4 py-3">
                        <button
                          onClick={e => {
                            e.stopPropagation()
                            navigate(`/documents/${doc.id}`)
                          }}
                          className="opacity-0 group-hover:opacity-100 transition-opacity p-1.5 hover:bg-gray-100 dark:hover:bg-gray-700 rounded-lg"
                          title={t('viewDocument')}
                        >
                          <Download size={14} className="text-gray-500 dark:text-gray-400" />
                        </button>
                      </td>
                    </tr>
                  )
                })}
              </tbody>
            </table>
          </div>
        )}
      </div>

      {/* ── Pagination ── */}
      {!isLoading && items.total > 0 && (
        <div className="flex items-center justify-between py-2">
          <span className="text-sm text-gray-500 dark:text-gray-400">
            {items.total} {t('documentPlural', { count: items.total })}
            {hasFilters && <span className="ml-1 text-paver-blue">({t('filtered')})</span>}
          </span>
          <div className="flex items-center gap-2">
            <button
              onClick={() => setPage(p => Math.max(1, p - 1))}
              disabled={page <= 1}
              className="flex items-center gap-1 px-3 py-1.5 text-sm text-gray-600 dark:text-gray-300 hover:bg-gray-100 dark:hover:bg-gray-700 rounded-lg transition-colors disabled:opacity-40 disabled:cursor-not-allowed"
            >
              <ChevronLeft size={15} />
              {t('common.previous', 'Anterior')}
            </button>
            <span className="px-3 py-1.5 text-sm text-gray-500 dark:text-gray-400">
              {page} / {totalPages}
            </span>
            <button
              onClick={() => setPage(p => Math.min(totalPages, p + 1))}
              disabled={page >= totalPages}
              className="flex items-center gap-1 px-3 py-1.5 text-sm text-gray-600 dark:text-gray-300 hover:bg-gray-100 dark:hover:bg-gray-700 rounded-lg transition-colors disabled:opacity-40 disabled:cursor-not-allowed"
            >
              {t('common.next', 'Següent')}
              <ChevronRight size={15} />
            </button>
          </div>
        </div>
      )}
    </div>
  )
}
