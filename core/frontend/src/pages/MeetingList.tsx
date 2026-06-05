/**
 * MeetingList - PaverBD
 * Lista de Reuniónes con filtros por tipo, estado del acta y rango de fechas.
 */
import { useState, useMemo } from 'react'
import { useNavigate } from 'react-router-dom'
import { logger } from '../utils/logger'
import {
  Plus, Filter, Search, ChevronLeft, ChevronRight,
  Users, Calendar, FileText,
} from 'lucide-react'
import { useMeetingList } from '../hooks/useApi'
import { usePermissions } from '../hooks/usePermissions'
import { useAuth } from '../contexts/AuthContext'
import { extractItems } from '../services/api'
import { useTranslation } from 'react-i18next'
import clsx from 'clsx'

// ---- Types ----
interface MeetingItem {
  id: string
  title: string
  meeting_type?: string
  meeting_date?: string
  convener_name?: string
  minutes_status?: string
  pending_actions_count?: number
  created_at: string
  [key: string]: unknown
}

// ---- Config ----
// NOTE: Config labels are moved to i18n. Meeting type values stay as-is for API compatibility.
const meetingTypes = [
  { value: 'Producción', i18nKey: 'meetingList.produccion' },
  { value: 'calidad', i18nKey: 'meetingList.calidad' },
  { value: 'mantenimiento', i18nKey: 'meetingList.mantenimiento' },
  { value: 'direccion', i18nKey: 'meetingList.direccion' },
  { value: 'diseno', i18nKey: 'meetingList.diseno' },
  { value: 'seguridad', i18nKey: 'meetingList.seguridad' },
  { value: 'mejora_continua', i18nKey: 'meetingList.mejoraContinua' },
  { value: 'otro', i18nKey: 'meetingList.otro' },
]

const minutesStatusConfig: Record<string, { label: string; bg: string; text: string }> = {
  sin_acta:  { label: 'Sin acta',  bg: 'bg-gray-100',   text: 'text-gray-600' },
  borrador:  { label: 'Borrador',  bg: 'bg-yellow-100', text: 'text-yellow-700' },
  aprobada:  { label: 'Aprobada',  bg: 'bg-green-100',  text: 'text-green-700' },
}

const PAGE_SIZE = 20

export default function MeetingList() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const { canWrite } = usePermissions()
  const { user } = useAuth()

  // ---- Filters ----
  const [typeFilter, setTypeFilter] = useState('')
  const [minutesFilter, setMinutesFilter] = useState('')
  const [dateFrom, setDateFrom] = useState('')
  const [dateTo, setDateTo] = useState('')
  const [searchQuery, setSearchQuery] = useState('')
  const [page, setPage] = useState(1)

  // ---- API ----
  const filters: Record<string, unknown> = { page, page_size: PAGE_SIZE }
  if (typeFilter) filters.meeting_type = typeFilter
  if (minutesFilter) filters.minutes_status = minutesFilter
  if (dateFrom) filters.date_from = dateFrom
  if (dateTo) filters.date_to = dateTo

  const { data: rawData, isLoading } = useMeetingList(filters)

  const items = useMemo(() => {
    let list = extractItems<MeetingItem>(rawData)
    const currentCompanyId = user?.company_id
    // Defense in depth: filter deleted_at defensively
    const originalLength = list.length
    list = list.filter(m => !m.deleted_at && (!m.company_id || m.company_id === currentCompanyId))
    if (list.length < originalLength) {
      logger.warn(`[SECURITY] Backend devolvió ${originalLength - list.length} registros deleted en MeetingList`)
    }
    if (!searchQuery) return list
    const q = searchQuery.toLowerCase()
    return list.filter(m =>
      m.title?.toLowerCase().includes(q) ||
      m.convener_name?.toLowerCase().includes(q)
    )
  }, [rawData, searchQuery])

  const handleResetFilters = () => {
    setTypeFilter('')
    setMinutesFilter('')
    setDateFrom('')
    setDateTo('')
    setSearchQuery('')
    setPage(1)
  }

  const hasFilters = typeFilter || minutesFilter || dateFrom || dateTo || searchQuery

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-3">
        <div className="flex items-center gap-3">
          <Users className="text-paver-blue" size={28} />
          <h1 className="text-2xl font-bold text-gray-800">{t('meetings.title')}</h1>
        </div>
        {canWrite('gmao') && (
          <button
            onClick={() => navigate('/meetings/new')}
            className="flex items-center gap-2 px-4 py-2.5 bg-paver-blue text-white rounded-lg hover:bg-paver-blue/90 transition-colors text-sm font-medium"
          >
            <Plus size={16} />
            {t('meetingList.newMeeting')}
          </button>
        )}
      </div>

      {/* Filter bar */}
      <div className="flex flex-col gap-3 bg-white p-4 rounded-xl shadow-sm border border-gray-100">
        <div className="flex items-center justify-between">
          <div className="flex items-center gap-2 text-gray-600 dark:text-gray-300">
            <Filter size={16} />
            <span className="text-sm font-medium">{t('meetingList.filters')}</span>
          </div>
          {hasFilters && (
            <button onClick={handleResetFilters} className="text-xs text-paver-blue hover:underline">
              {t('meetingList.clearFilters')}
            </button>
          )}
        </div>

        <div className="flex flex-col sm:flex-row gap-3">
          <select
            value={typeFilter}
            onChange={e => { setTypeFilter(e.target.value); setPage(1) }}
            className="px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
          >
            <option value="">{t('meetingList.todosLosTipos')}</option>
            {meetingTypes.map(type => (
              <option key={type.value} value={type.value}>{t(type.i18nKey)}</option>
            ))}
          </select>

          <select
            value={minutesFilter}
            onChange={e => { setMinutesFilter(e.target.value); setPage(1) }}
            className="px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
          >
            <option value="">{t('meetingList.estadoDelActa')}</option>
            <option value="sin_acta">{t('meetingList.sinActa')}</option>
            <option value="borrador">{t('meetingList.borrador')}</option>
            <option value="aprobada">{t('meetingList.aprobada')}</option>
          </select>

          <input
            type="date"
            value={dateFrom}
            onChange={e => { setDateFrom(e.target.value); setPage(1) }}
            className="px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
            placeholder={t('meetingList.desde')}
            title={t('meetingList.desde')}
          />
          <input
            type="date"
            value={dateTo}
            onChange={e => { setDateTo(e.target.value); setPage(1) }}
            className="px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
            placeholder={t('meetingList.hasta')}
            title={t('meetingList.hasta')}
          />

          <div className="relative flex-1">
            <Search size={16} className="absolute left-3 top-1/2 -translate-y-1/2 text-gray-500 dark:text-gray-400" />
            <input
              type="text"
              value={searchQuery}
              onChange={e => setSearchQuery(e.target.value)}
              placeholder={t('meetingList.buscarPorTituloOConvocante')}
              className="w-full pl-9 pr-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
            />
          </div>
        </div>
      </div>

      {/* Table */}
      <div className="bg-white rounded-xl shadow-sm border border-gray-100 overflow-hidden">
        {isLoading ? (
          <div className="flex items-center justify-center py-16">
            <svg className="animate-spin h-8 w-8 text-paver-blue" viewBox="0 0 24 24">
              <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" fill="none" />
              <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8v4a4 4 0 00-4 4H4z" />
            </svg>
          </div>
        ) : items.length === 0 ? (
          <div className="flex flex-col items-center justify-center py-16 text-gray-500 dark:text-gray-400">
            <Users size={40} className="mb-3 opacity-50" />
            <p className="text-sm">{t('meetingList.noMeetings')}</p>
          </div>
        ) : (
          <>
            {/* Desktop table */}
            <div className="hidden md:block overflow-x-auto">
              <table className="w-full text-sm">
                <thead>
                  <tr className="border-b border-gray-100 bg-gray-50/50">
                    <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('meetingList.titulo')}</th>
                    <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('meetingList.tipo')}</th>
                    <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('meetingList.date')}</th>
                    <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('meetingList.convocante')}</th>
                    <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('meetingList.acta')}</th>
                    <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('meetingList.actionsPending')}</th>
                  </tr>
                </thead>
                <tbody>
                  {items.map(m => {
                    const msCfg = minutesStatusConfig[m.minutes_status || 'sin_acta'] || minutesStatusConfig.sin_acta
                    const typeInfo = meetingTypes.find(mt => mt.value === m.meeting_type)
                    const typeLabel = typeInfo ? t(typeInfo.i18nKey) : m.meeting_type || '-'
                    return (
                      <tr
                        key={m.id}
                        onClick={() => navigate(`/meetings/${m.id}`)}
                        className="border-b border-gray-50 hover:bg-blue-50/30 transition-colors cursor-pointer"
                      >
                        <td className="px-4 py-3 font-medium text-gray-800 max-w-xs truncate">{m.title}</td>
                        <td className="px-4 py-3 text-gray-600">{typeLabel}</td>
                        <td className="px-4 py-3 text-gray-600">
                          {m.meeting_date ? new Date(m.meeting_date).toLocaleDateString('es-ES') : '-'}
                        </td>
                        <td className="px-4 py-3 text-gray-600">{m.convener_name || '-'}</td>
                        <td className="px-4 py-3">
                          <span className={clsx('inline-flex px-2.5 py-1 rounded-full text-xs font-medium', msCfg.bg, msCfg.text)}>
                            {msCfg.label}
                          </span>
                        </td>
                        <td className="px-4 py-3">
                          {(m.pending_actions_count ?? 0) > 0 ? (
                            <span className="inline-flex items-center px-2 py-0.5 rounded-full text-xs font-medium bg-orange-100 text-orange-700">
                              {m.pending_actions_count}
                            </span>
                          ) : (
                            <span className="text-gray-500 dark:text-gray-400 text-xs">0</span>
                          )}
                        </td>
                      </tr>
                    )
                  })}
                </tbody>
              </table>
            </div>

            {/* Mobile cards */}
            <div className="md:hidden divide-y divide-gray-100">
              {items.map(m => {
                const msCfg = minutesStatusConfig[m.minutes_status || 'sin_acta'] || minutesStatusConfig.sin_acta
                const typeInfo = meetingTypes.find(mt => mt.value === m.meeting_type)
                const typeLabel = typeInfo ? t(typeInfo.i18nKey) : m.meeting_type || '-'
                return (
                  <div
                    key={m.id}
                    onClick={() => navigate(`/meetings/${m.id}`)}
                    className="p-4 cursor-pointer active:bg-gray-50"
                  >
                    <div className="flex items-center justify-between mb-2">
                      <span className="font-medium text-gray-800 truncate flex-1">{m.title}</span>
                      <span className={clsx('inline-flex px-2 py-0.5 rounded-full text-xs font-medium ml-2', msCfg.bg, msCfg.text)}>
                        {msCfg.label}
                      </span>
                    </div>
                    <div className="grid grid-cols-2 gap-1 text-xs text-gray-600 dark:text-gray-300">
                      <span className="flex items-center gap-1"><Calendar size={10} /> {m.meeting_date ? new Date(m.meeting_date).toLocaleDateString('es-ES') : '-'}</span>
                      <span>{t('meetingList.tipo')}: {typeLabel}</span>
                      <span>{t('meetingList.convocante')}: {m.convener_name || '-'}</span>
                      <span className="flex items-center gap-1"><FileText size={10} /> {m.pending_actions_count ?? 0} {t('meetingList.actions')}</span>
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
          className="flex items-center gap-1 px-3 py-1.5 text-sm text-gray-600 hover:bg-gray-100 rounded-lg transition-colors disabled:opacity-40 disabled:cursor-not-allowed"
        >
          <ChevronLeft size={16} />
          {t('meetingList.anterior')}
        </button>
        <span className="px-3 py-1.5 text-sm text-gray-600 font-medium">
          {t('meetingList.page')} {page}
        </span>
        <button
          onClick={() => setPage(p => p + 1)}
          disabled={items.length < PAGE_SIZE}
          className="flex items-center gap-1 px-3 py-1.5 text-sm text-gray-600 hover:bg-gray-100 rounded-lg transition-colors disabled:opacity-40 disabled:cursor-not-allowed"
        >
          {t('meetingList.siguiente')}
          <ChevronRight size={16} />
        </button>
      </div>
    </div>
  )
}

