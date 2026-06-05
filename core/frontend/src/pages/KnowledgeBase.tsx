/**
 * KnowledgeBase - PaverBD
 * Base de conocimiento (Know-How) con buscador, filtros por dominio/categoria/severidad,
 * resultados en cards con puntuacion y extracto.
 */
import { useState, useMemo } from 'react'
import { useNavigate } from 'react-router-dom'
import {
  Search, Plus, Filter, BookOpen, Star, CheckCircle,
  ChevronLeft, ChevronRight,
} from 'lucide-react'
import { useKnowledgeList } from '../hooks/useApi'
import { usePermissions } from '../hooks/usePermissions'
import { extractItems } from '../services/api'
import { useTranslation } from 'react-i18next'
import clsx from 'clsx'

// ---- Types ----
interface KnowledgeItem {
  id: string
  title: string
  content?: string
  domain: string
  category?: string
  severity?: string
  is_verified?: boolean
  avg_score?: number
  rating_count?: number
  author_name?: string
  tags?: string
  created_at: string
  [key: string]: unknown
}

// ---- Config ----
const domainConfig: Record<string, { labelKey: string; bg: string; text: string }> = {
  diseno:        { labelKey: 'knowledge.domainDiseno',        bg: 'bg-purple-100', text: 'text-purple-700' },
  Fabricación:   { labelKey: 'knowledge.domainFabricacion',   bg: 'bg-blue-100',   text: 'text-blue-700' },
  mecanizado:    { labelKey: 'knowledge.domainMecanizado',    bg: 'bg-cyan-100',   text: 'text-cyan-700' },
  mantenimiento: { labelKey: 'knowledge.domainMantenimiento', bg: 'bg-orange-100', text: 'text-orange-700' },
  comercial:     { labelKey: 'knowledge.domainComercial',     bg: 'bg-green-100',  text: 'text-green-700' },
  calidad:       { labelKey: 'knowledge.domainCalidad',       bg: 'bg-red-100',    text: 'text-red-700' },
  Producción:    { labelKey: 'knowledge.domainProduccion',    bg: 'bg-amber-100',  text: 'text-amber-700' },
  general:       { labelKey: 'knowledge.domainGeneral',       bg: 'bg-gray-100',   text: 'text-gray-700' },
}

const severityConfig: Record<string, { labelKey: string; color: string }> = {
  informativa: { labelKey: 'knowledge.severityInformativa', color: 'bg-blue-100 text-blue-700' },
  importante:  { labelKey: 'knowledge.severityImportante',  color: 'bg-yellow-100 text-yellow-700' },
  critica:     { labelKey: 'knowledge.severityCritica',     color: 'bg-red-100 text-red-700' },
}

const allDomains = Object.keys(domainConfig)
const PAGE_SIZE = 20

export default function KnowledgeBase() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const { canWrite } = usePermissions()

  // ---- Filters ----
  const [searchQuery, setSearchQuery] = useState('')
  const [domainFilter, setDomainFilter] = useState('')
  const [categoryFilter, setCategoryFilter] = useState('')
  const [severityFilter, setSeverityFilter] = useState('')
  const [verifiedFilter, setVerifiedFilter] = useState('')
  const [page, setPage] = useState(1)

  // ---- API ----
  const filters: Record<string, unknown> = { page, page_size: PAGE_SIZE }
  if (searchQuery.trim()) filters.q = searchQuery.trim()
  if (domainFilter) filters.domain = domainFilter
  if (categoryFilter) filters.category = categoryFilter
  if (severityFilter) filters.severity = severityFilter
  if (verifiedFilter) filters.is_verified = verifiedFilter === 'true'

  const { data: rawData, isLoading } = useKnowledgeList(filters)

  const items = useMemo(() => {
    const list = extractItems<KnowledgeItem>(rawData)
    return list
  }, [rawData])

  const handleResetFilters = () => {
    setSearchQuery('')
    setDomainFilter('')
    setCategoryFilter('')
    setSeverityFilter('')
    setVerifiedFilter('')
    setPage(1)
  }

  const hasFilters = searchQuery || domainFilter || categoryFilter || severityFilter || verifiedFilter

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-3">
        <div className="flex items-center gap-3">
          <BookOpen className="text-paver-blue" size={28} />
          <h1 className="text-2xl font-bold text-gray-800">{t('knowledge.title')}</h1>
        </div>
        {canWrite('gmao') && (
          <button
            onClick={() => navigate('/knowledge/new')}
            className="flex items-center gap-2 px-4 py-2.5 bg-paver-blue text-white rounded-lg hover:bg-paver-blue/90 transition-colors text-sm font-medium"
          >
            <Plus size={16} />
            {t('newKnowHow')}
          </button>
        )}
      </div>

      {/* Search bar (prominent) */}
      <div className="relative">
        <Search size={20} className="absolute left-4 top-1/2 -translate-y-1/2 text-gray-500 dark:text-gray-400" />
        <input
          type="text"
          value={searchQuery}
          onChange={e => { setSearchQuery(e.target.value); setPage(1) }}
          placeholder={t('searchPlaceholder')}
          className="w-full pl-12 pr-4 py-3.5 border border-gray-200 rounded-xl text-base focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue shadow-sm"
        />
      </div>

      {/* Filter bar */}
      <div className="flex flex-col gap-3 bg-white p-4 rounded-xl shadow-sm border border-gray-100">
        <div className="flex items-center justify-between">
          <div className="flex items-center gap-2 text-gray-600 dark:text-gray-300">
            <Filter size={16} />
            <span className="text-sm font-medium">{t('filters')}</span>
          </div>
          {hasFilters && (
            <button onClick={handleResetFilters} className="text-xs text-paver-blue hover:underline">
              {t('clearFilters')}
            </button>
          )}
        </div>
        <div className="flex flex-col sm:flex-row gap-3">
          <select
            value={domainFilter}
            onChange={e => { setDomainFilter(e.target.value); setPage(1) }}
            className="px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
          >
            <option value="">{t('allDomains')}</option>
            {allDomains.map(d => (
              <option key={d} value={d}>{t(domainConfig[d].labelKey)}</option>
            ))}
          </select>
          <input
            type="text"
            value={categoryFilter}
            onChange={e => { setCategoryFilter(e.target.value); setPage(1) }}
            placeholder={t('category')}
            className="px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
          />
          <select
            value={severityFilter}
            onChange={e => { setSeverityFilter(e.target.value); setPage(1) }}
            className="px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
          >
            <option value="">{t('allSeverities')}</option>
            <option value="informativa">{t('knowledge.severityInformativa')}</option>
            <option value="importante">{t('knowledge.severityImportante')}</option>
            <option value="critica">{t('knowledge.severityCritica')}</option>
          </select>
          <select
            value={verifiedFilter}
            onChange={e => { setVerifiedFilter(e.target.value); setPage(1) }}
            className="px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
          >
            <option value="">{t('verification')}</option>
            <option value="true">{t('verifiedOnly')}</option>
            <option value="false">{t('unverifiedOnly')}</option>
          </select>
        </div>
      </div>

      {/* Results */}
      {isLoading ? (
        <div className="flex items-center justify-center py-16">
          <svg className="animate-spin h-8 w-8 text-paver-blue" viewBox="0 0 24 24">
            <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" fill="none" />
            <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8v4a4 4 0 00-4 4H4z" />
          </svg>
        </div>
      ) : items.length === 0 ? (
        <div className="flex flex-col items-center justify-center py-16 text-gray-500 dark:text-gray-400">
          <BookOpen size={40} className="mb-3 opacity-50" />
          <p className="text-sm">{t('noResults')}</p>
        </div>
      ) : (
        <div className="grid grid-cols-1 md:grid-cols-2 xl:grid-cols-3 gap-4">
          {items.map(item => (
            <KnowledgeCard key={item.id} item={item} onClick={() => navigate(`/knowledge/${item.id}`)} />
          ))}
        </div>
      )}

      {/* Pagination */}
      <div className="flex items-center justify-center gap-3">
        <button
          onClick={() => setPage(p => Math.max(1, p - 1))}
          disabled={page <= 1}
          className="flex items-center gap-1 px-3 py-1.5 text-sm text-gray-600 hover:bg-gray-100 rounded-lg transition-colors disabled:opacity-40 disabled:cursor-not-allowed"
        >
          <ChevronLeft size={16} />
          {t('previous')}
        </button>
        <span className="px-3 py-1.5 text-sm text-gray-600 font-medium">
          {t('pageNumber', { page })}
        </span>
        <button
          onClick={() => setPage(p => p + 1)}
          disabled={items.length < PAGE_SIZE}
          className="flex items-center gap-1 px-3 py-1.5 text-sm text-gray-600 hover:bg-gray-100 rounded-lg transition-colors disabled:opacity-40 disabled:cursor-not-allowed"
        >
          {t('next')}
          <ChevronRight size={16} />
        </button>
      </div>
    </div>
  )
}

// ---- Sub-components ----
function KnowledgeCard({ item, onClick }: { item: KnowledgeItem; onClick: () => void }) {
  const { t } = useTranslation()
  const dCfg = domainConfig[item.domain] || domainConfig.general
  const sCfg = item.severity ? severityConfig[item.severity] : null
  const excerpt = item.content ? item.content.slice(0, 150) + (item.content.length > 150 ? '...' : '') : ''
  const score = item.avg_score ?? 0

  return (
    <div
      onClick={onClick}
      className="bg-white rounded-xl shadow-sm border border-gray-100 p-5 cursor-pointer hover:shadow-md hover:border-paver-gold/30 transition-all"
    >
      <div className="flex items-start justify-between gap-2 mb-2">
        <h3 className="font-semibold text-gray-800 text-sm line-clamp-2 flex-1">{item.title}</h3>
        {item.is_verified && (
          <CheckCircle size={16} className="text-green-500 flex-shrink-0 mt-0.5" />
        )}
      </div>

      <div className="flex flex-wrap items-center gap-1.5 mb-3">
        <span className={clsx('inline-flex px-2 py-0.5 rounded-full text-xs font-medium', dCfg.bg, dCfg.text)}>
          {t(dCfg.labelKey)}
        </span>
        {item.category && (
          <span className="inline-flex px-2 py-0.5 rounded-full text-xs font-medium bg-gray-100 text-gray-600">
            {item.category}
          </span>
        )}
        {sCfg && (
          <span className={clsx('inline-flex px-2 py-0.5 rounded-full text-xs font-medium', sCfg.color)}>
            {t(sCfg.labelKey)}
          </span>
        )}
      </div>

      {excerpt && (
        <p className="text-xs text-gray-600 dark:text-gray-300 mb-3 line-clamp-3">{excerpt}</p>
      )}

      <div className="flex items-center justify-between">
        <div className="flex items-center gap-0.5">
          {[1, 2, 3, 4, 5].map(s => (
            <Star
              key={s}
              size={14}
              className={s <= Math.round(score) ? 'text-amber-400 fill-amber-400' : 'text-gray-200'}
            />
          ))}
          {item.rating_count != null && item.rating_count > 0 && (
            <span className="text-xs text-gray-500 dark:text-gray-400 ml-1">({item.rating_count})</span>
          )}
        </div>
        <span className="text-xs text-gray-500 dark:text-gray-400">
          {new Date(item.created_at).toLocaleDateString('es-ES')}
        </span>
      </div>
    </div>
  )
}
