/**
 * DocumentManager - PaverBD
 * Panel principal del Gestor Documental (DocVault).
 * Sidebar con repositorios, buscador, grid de documentos.
 */
import { useState, useMemo } from 'react'
import { useTranslation } from 'react-i18next'
import { normalizeApiList } from '../utils/normalizeApiList'
import { useNavigate } from 'react-router-dom'
import {
  Search, Plus, Filter, Archive, FileText, Image, FileCode,
  ChevronLeft, ChevronRight, FolderOpen, X,
} from 'lucide-react'
import { useDocVaultRepositories, useDocVaultDocuments } from '../hooks/useApi'
import { usePermissions } from '../hooks/usePermissions'
import clsx from 'clsx'

// ---- Types ----
interface Repository {
  id: string
  repo_code: string
  repo_name: string
  description?: string
  document_count: number
  [key: string]: unknown
}

interface DocumentItem {
  id: string
  document_number: string
  title: string
  description?: string
  document_type: string
  status: string
  confidentiality: string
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
  [key: string]: unknown
}

// ---- Config ----
const statusColors: Record<string, string> = {
  borrador:     'bg-gray-100 text-gray-700 dark:bg-gray-700 dark:text-gray-300',
  en_revisión:  'bg-yellow-100 text-yellow-700 dark:bg-yellow-900/30 dark:text-yellow-400',
  aprobado:     'bg-green-100 text-green-700 dark:bg-green-900/30 dark:text-green-400',
  publicado:    'bg-blue-100 text-blue-700 dark:bg-blue-900/30 dark:text-blue-400',
  obsoleto:     'bg-red-100 text-red-700 dark:bg-red-900/30 dark:text-red-400',
  archivado:    'bg-purple-100 text-purple-700 dark:bg-purple-900/30 dark:text-purple-400',
}
const statusKeys: Record<string, string> = {
  borrador: 'documentDetail.statusDraft', en_revisión: 'documentDetail.statusInReview',
  aprobado: 'documentDetail.statusApproved', publicado: 'documentDetail.statusPublished',
  obsoleto: 'documentDetail.statusObsolete', archivado: 'documentDetail.statusArchived',
}

const typeIcons: Record<string, typeof FileText> = {
  plano: FileCode,
  foto: Image,
  archivo_cad: FileCode,
  programa_cnc: FileCode,
}

const docTypeLabels: Record<string, string> = {
  plano: 'Plano', informe: 'Informe', certificado: 'Certificado', contrato: 'Contrato',
  manual: 'Manual', procedimiento: 'Procedimiento', instruccion: 'Instruccion',
  ficha_tecnica: 'Ficha Tecnica', foto: 'Foto', video: 'Video',
  programa_cnc: 'CNC', archivo_cad: 'CAD', hoja_Cálculo: 'Hoja Cálculo',
  presentacion: 'Presentacion', acta: 'Acta', oferta: 'Oferta',
  albaran: 'Albaran', factura: 'Factura', pedido: 'Pedido',
  reclamacion: 'Reclamacion', otro: 'Otro',
}

const PAGE_SIZE = 20

function formatBytes(bytes?: number): string {
  if (!bytes) return '-'
  if (bytes < 1024) return `${bytes} B`
  if (bytes < 1024 * 1024) return `${(bytes / 1024).toFixed(1)} KB`
  return `${(bytes / (1024 * 1024)).toFixed(1)} MB`
}

export default function DocumentManager() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const { canWrite } = usePermissions()

  // ---- State ----
  const [selectedRepo, setSelectedRepo] = useState<string>('')
  const [searchQuery, setSearchQuery] = useState('')
  const [typeFilter, setTypeFilter] = useState('')
  const [statusFilter, setStatusFilter] = useState('')
  const [page, setPage] = useState(1)
  const [sidebarOpen, setSidebarOpen] = useState(true)

  // ---- API ----
  const { data: reposRaw } = useDocVaultRepositories()
  const repos = useMemo(() => normalizeApiList<Repository>(reposRaw), [reposRaw])

  const filters: Record<string, unknown> = { page, page_size: PAGE_SIZE }
  if (selectedRepo) filters.repository_id = selectedRepo
  if (typeFilter) filters.document_type = typeFilter
  if (statusFilter) filters.status = statusFilter
  if (searchQuery.trim()) filters.q = searchQuery.trim()

  const { data: docsData, isLoading } = useDocVaultDocuments(filters)
  const items = useMemo(() => {
    const d = docsData as { items?: DocumentItem[]; total?: number } | undefined
    return { items: d?.items ?? [], total: d?.total ?? 0 }
  }, [docsData])

  const totalPages = Math.ceil(items.total / PAGE_SIZE)

  const handleResetFilters = () => {
    setSearchQuery('')
    setTypeFilter('')
    setStatusFilter('')
    setSelectedRepo('')
    setPage(1)
  }

  const hasFilters = searchQuery || typeFilter || statusFilter || selectedRepo

  return (
    <div className="flex gap-4 h-[calc(100vh-8rem)]">
      {/* Sidebar repositorios */}
      <aside className={clsx(
        'flex-shrink-0 bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-100 dark:border-gray-700 overflow-hidden transition-all',
        sidebarOpen ? 'w-64' : 'w-0 border-0'
      )}>
        {sidebarOpen && (
          <div className="flex flex-col h-full">
            <div className="flex items-center justify-between px-4 py-3 border-b border-gray-100 dark:border-gray-700">
              <div className="flex items-center gap-2">
                <Archive size={18} className="text-paver-blue" />
                <span className="font-semibold text-sm text-gray-700 dark:text-gray-200">{t('documentManager.repositories')}</span>
              </div>
              <button onClick={() => setSidebarOpen(false)} className="p-1 hover:bg-gray-100 dark:hover:bg-gray-700 rounded">
                <X size={14} className="text-gray-400" />
              </button>
            </div>
            <div className="flex-1 overflow-y-auto py-2 px-2">
              <button
                onClick={() => { setSelectedRepo(''); setPage(1) }}
                className={clsx(
                  'w-full flex items-center gap-3 px-3 py-2.5 rounded-lg text-sm transition-colors',
                  !selectedRepo
                    ? 'bg-paver-blue/10 text-paver-blue font-semibold'
                    : 'text-gray-600 dark:text-gray-400 hover:bg-gray-50 dark:hover:bg-gray-700'
                )}
              >
                <FolderOpen size={16} />
                <span className="truncate">{t('documentManager.allDocuments')}</span>
                <span className="ml-auto text-xs text-gray-400">{items.total}</span>
              </button>
              {repos.map(repo => (
                <button
                  key={repo.id}
                  onClick={() => { setSelectedRepo(repo.id); setPage(1) }}
                  className={clsx(
                    'w-full flex items-center gap-3 px-3 py-2.5 rounded-lg text-sm transition-colors',
                    selectedRepo === repo.id
                      ? 'bg-paver-blue/10 text-paver-blue font-semibold'
                      : 'text-gray-600 dark:text-gray-400 hover:bg-gray-50 dark:hover:bg-gray-700'
                  )}
                >
                  <FolderOpen size={16} />
                  <span className="truncate">{repo.repo_name}</span>
                  <span className="ml-auto text-xs text-gray-400">{repo.document_count}</span>
                </button>
              ))}
            </div>
          </div>
        )}
      </aside>

      {/* Main content */}
      <div className="flex-1 flex flex-col min-w-0 space-y-4">
        {/* Header */}
        <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-3">
          <div className="flex items-center gap-3">
            {!sidebarOpen && (
              <button onClick={() => setSidebarOpen(true)} className="p-2 hover:bg-gray-100 dark:hover:bg-gray-700 rounded-lg">
                <FolderOpen size={20} className="text-gray-500" />
              </button>
            )}
            <Archive className="text-paver-blue" size={28} />
            <h1 className="text-2xl font-bold text-gray-800 dark:text-gray-100">{t('documentManager.title')}</h1>
          </div>
          {canWrite('gmao') && (
            <button
              onClick={() => navigate('/documents/upload')}
              className="flex items-center gap-2 px-4 py-2.5 bg-paver-blue text-white rounded-lg hover:bg-paver-blue/90 transition-colors text-sm font-medium"
            >
              <Plus size={16} />
              {t('documentManager.uploadDocument')}
            </button>
          )}
        </div>

        {/* Search */}
        <div className="relative">
          <Search size={20} className="absolute left-4 top-1/2 -translate-y-1/2 text-gray-400" />
          <input
            type="text"
            value={searchQuery}
            onChange={e => { setSearchQuery(e.target.value); setPage(1) }}
            placeholder={t('documentManager.searchPlaceholder')}
            className="w-full pl-12 pr-4 py-3.5 border border-gray-200 dark:border-gray-600 rounded-xl text-base bg-white dark:bg-gray-800 text-gray-800 dark:text-gray-100 focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue shadow-sm"
          />
        </div>

        {/* Filters */}
        <div className="flex flex-col gap-3 bg-white dark:bg-gray-800 p-4 rounded-xl shadow-sm border border-gray-100 dark:border-gray-700">
          <div className="flex items-center justify-between">
            <div className="flex items-center gap-2 text-gray-500">
              <Filter size={16} />
              <span className="text-sm font-medium">{t('documentManager.filters')}</span>
            </div>
            {hasFilters && (
              <button onClick={handleResetFilters} className="text-xs text-paver-blue hover:underline">
                {t('documentManager.clearFilters')}
              </button>
            )}
          </div>
          <div className="flex flex-col sm:flex-row gap-3">
            <select
              value={typeFilter}
              onChange={e => { setTypeFilter(e.target.value); setPage(1) }}
              className="px-3 py-2 border border-gray-200 dark:border-gray-600 rounded-lg text-sm bg-white dark:bg-gray-700 text-gray-800 dark:text-gray-200 focus:outline-none focus:ring-2 focus:ring-paver-blue/20"
            >
              <option value="">{t('documentManager.allTypes')}</option>
              {Object.entries(docTypeLabels).map(([k, v]) => (
                <option key={k} value={k}>{v}</option>
              ))}
            </select>
            <select
              value={statusFilter}
              onChange={e => { setStatusFilter(e.target.value); setPage(1) }}
              className="px-3 py-2 border border-gray-200 dark:border-gray-600 rounded-lg text-sm bg-white dark:bg-gray-700 text-gray-800 dark:text-gray-200 focus:outline-none focus:ring-2 focus:ring-paver-blue/20"
            >
              <option value="">{t('documentManager.allStatuses')}</option>
              {Object.entries(statusKeys).map(([k, labelKey]) => (
                <option key={k} value={k}>{t(labelKey)}</option>
              ))}
            </select>
          </div>
        </div>

        {/* Results */}
        <div className="flex-1 overflow-y-auto">
          {isLoading ? (
            <div className="flex items-center justify-center py-16">
              <svg className="animate-spin h-8 w-8 text-paver-blue" viewBox="0 0 24 24">
                <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" fill="none" />
                <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8v4a4 4 0 00-4 4H4z" />
              </svg>
            </div>
          ) : items.items.length === 0 ? (
            <div className="flex flex-col items-center justify-center py-16 text-gray-400">
              <Archive size={40} className="mb-3 opacity-50" />
              <p className="text-sm">{t('documentManager.noDocumentsFound')}</p>
            </div>
          ) : (
            <div className="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-100 dark:border-gray-700 overflow-hidden">
              <table className="w-full text-sm">
                <thead>
                  <tr className="border-b border-gray-100 dark:border-gray-700 text-left">
                    <th className="px-4 py-3 font-medium text-gray-500 dark:text-gray-400">{t('documentManager.document')}</th>
                    <th className="px-4 py-3 font-medium text-gray-500 dark:text-gray-400 hidden md:table-cell">{t('common.type')}</th>
                    <th className="px-4 py-3 font-medium text-gray-500 dark:text-gray-400 hidden lg:table-cell">{t('documentManager.repository')}</th>
                    <th className="px-4 py-3 font-medium text-gray-500 dark:text-gray-400">{t('common.status')}</th>
                    <th className="px-4 py-3 font-medium text-gray-500 dark:text-gray-400 hidden sm:table-cell">{t('documentManager.version')}</th>
                    <th className="px-4 py-3 font-medium text-gray-500 dark:text-gray-400 hidden xl:table-cell">{t('documentDetail.size')}</th>
                    <th className="px-4 py-3 font-medium text-gray-500 dark:text-gray-400 hidden xl:table-cell">{t('common.date')}</th>
                  </tr>
                </thead>
                <tbody>
                  {items.items.map((doc: DocumentItem) => {
                    const Icon = typeIcons[doc.document_type] || FileText
                    const sCfgColor = statusColors[doc.status] || statusColors.borrador
                    const sCfgLabel = t(statusKeys[doc.status] || statusKeys.borrador)
                    return (
                      <tr
                        key={doc.id}
                        onClick={() => navigate(`/documents/${doc.id}`)}
                        className="border-b border-gray-50 dark:border-gray-700/50 hover:bg-gray-50 dark:hover:bg-gray-700/50 cursor-pointer transition-colors"
                      >
                        <td className="px-4 py-3">
                          <div className="flex items-center gap-3">
                            <Icon size={18} className="text-paver-blue flex-shrink-0" />
                            <div className="min-w-0">
                              <p className="font-medium text-gray-800 dark:text-gray-100 truncate">{doc.title}</p>
                              <p className="text-xs text-gray-400 truncate">{doc.document_number} - {doc.subido_por}</p>
                            </div>
                          </div>
                        </td>
                        <td className="px-4 py-3 hidden md:table-cell">
                          <span className="text-gray-600 dark:text-gray-300">{docTypeLabels[doc.document_type] || doc.document_type}</span>
                        </td>
                        <td className="px-4 py-3 hidden lg:table-cell">
                          <span className="text-gray-500 dark:text-gray-400 text-xs">{doc.repo_name}</span>
                        </td>
                        <td className="px-4 py-3">
                          <span className={clsx('inline-flex px-2 py-0.5 rounded-full text-xs font-medium', sCfgColor)}>
                            {sCfgLabel}
                          </span>
                        </td>
                        <td className="px-4 py-3 hidden sm:table-cell">
                          <span className="text-gray-600 dark:text-gray-300">v{doc.current_version}</span>
                        </td>
                        <td className="px-4 py-3 hidden xl:table-cell text-gray-500 dark:text-gray-400">
                          {formatBytes(doc.file_size_bytes)}
                        </td>
                        <td className="px-4 py-3 hidden xl:table-cell text-gray-400 text-xs">
                          {new Date(doc.modified_at).toLocaleDateString('es-ES')}
                        </td>
                      </tr>
                    )
                  })}
                </tbody>
              </table>
            </div>
          )}
        </div>

        {/* Págination */}
        <div className="flex items-center justify-between py-2">
          <span className="text-sm text-gray-500 dark:text-gray-400">
            {items.total} documento{items.total !== 1 ? 's' : ''}
          </span>
          <div className="flex items-center gap-3">
            <button
              onClick={() => setPage(p => Math.max(1, p - 1))}
              disabled={page <= 1}
              className="flex items-center gap-1 px-3 py-1.5 text-sm text-gray-600 dark:text-gray-300 hover:bg-gray-100 dark:hover:bg-gray-700 rounded-lg transition-colors disabled:opacity-40 disabled:cursor-not-allowed"
            >
              <ChevronLeft size={16} />
              {t('common.previous')}
            </button>
            <span className="px-3 py-1.5 text-sm text-gray-600 dark:text-gray-300 font-medium">
              {t('documentManager.pageOf', { page, total: totalPages || 1 })}
            </span>
            <button
              onClick={() => setPage(p => p + 1)}
              disabled={page >= totalPages}
              className="flex items-center gap-1 px-3 py-1.5 text-sm text-gray-600 dark:text-gray-300 hover:bg-gray-100 dark:hover:bg-gray-700 rounded-lg transition-colors disabled:opacity-40 disabled:cursor-not-allowed"
            >
              {t('common.next')}
              <ChevronRight size={16} />
            </button>
          </div>
        </div>
      </div>
    </div>
  )
}
