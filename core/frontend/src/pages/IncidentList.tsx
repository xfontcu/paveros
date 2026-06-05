/**
 * IncidentList - PaverBD
 * Gestión de Incidencias ACR (Análisis de Causa Raíz) por Concilio.
 * Incluye sección RCA estructurada (5-Whys, Ishikawa 6M, Pareto, 8D).
 */
import { useState, useMemo } from 'react'
import { logger } from '../utils/logger'
import {
  useIncidents, useIncidentStats,
  useResolveIncident, useCloseIncident,
} from '../hooks/useApi'
import {
  AlertOctagon, Plus, Filter, Search, Eye, CheckCircle, XCircle, X,
  AlertTriangle, Clock,
} from 'lucide-react'
import AiContextButton from '../components/AiContextButton'
import { extractItems } from '../services/api'
import { useTranslation } from 'react-i18next'
import { useAuth } from '../contexts/AuthContext'
import { useEnumValues } from '../hooks/useEnumValues'
import clsx from 'clsx'

import {
  type Incident, type IncidentStatsData,
  incidentTypeLabels, rootCauseCategoryLabels,
} from '../components/IncidentList/types'
import { SeverityBadge, StatusBadge, RootCauseCell, StatCard } from '../components/IncidentList/Badges'
import RCAPanel from '../components/IncidentList/RCAPanel'
import CreateIncidentModal from '../components/IncidentList/CreateIncidentModal'

export default function IncidentList() {
  const { t } = useTranslation()
  // useEnumValues — single source of truth BD (V579 audit #44 enum migration)
  const { values: statusEnumValues } = useEnumValues('production.incidents', 'status')
  const { values: severityEnumValues } = useEnumValues('production.incidents', 'severity')
  const { user } = useAuth()
  // ---- Filters ----
  const [statusFilter, setStatusFilter] = useState('')
  const [severityFilter, setSeverityFilter] = useState('')
  const [searchQuery, setSearchQuery] = useState('')
  const [showCreateModal, setShowCreateModal] = useState(false)
  const [showResolveModal, setShowResolveModal] = useState<string | null>(null)
  const [resolveNotes, setResolveNotes] = useState('')
  const [resolveRootCause, setResolveRootCause] = useState('')
  const [selectedIncidentId, setSelectedIncidentId] = useState<string | null>(null)

  // ---- API hooks ----
  const filters: Record<string, unknown> = {}
  if (statusFilter) filters.status = statusFilter
  if (severityFilter) filters.severity = severityFilter

  const { data: rawData, isLoading } = useIncidents(filters)
  const { data: statsRaw } = useIncidentStats()
  const resolveIncident = useResolveIncident()
  const closeIncident = useCloseIncident()

  const stats = (statsRaw || { open_count: 0, critical_count: 0, avg_resolution_hours: 0 }) as IncidentStatsData

  const items = useMemo(() => {
    let list = extractItems<Incident>(rawData) as (Incident & Record<string, unknown>)[]
    const currentCompanyId = user?.company_id
    // Defense in depth: filter deleted_at defensively
    const originalLength = list.length
    list = list.filter(i => !i.deleted_at && (!i.company_id || i.company_id === currentCompanyId))
    if (list.length < originalLength) {
      logger.warn(`[SECURITY] Backend devolvió ${originalLength - list.length} registros deleted en IncidentList`)
    }
    if (!searchQuery) return list as Incident[]
    const q = searchQuery.toLowerCase()
    return list.filter(i =>
      (i as Incident).incident_number?.toLowerCase().includes(q) ||
      (i as Incident).of_number?.toLowerCase().includes(q) ||
      (i as Incident).description?.toLowerCase().includes(q)
    ) as Incident[]
  }, [rawData, searchQuery])

  const totalCount = useMemo(() => {
    const list = extractItems<Incident>(rawData)
    return list.length
  }, [rawData])

  const selectedIncident = useMemo(() => {
    if (!selectedIncidentId) return null
    return items.find(i => i.id === selectedIncidentId) || null
  }, [items, selectedIncidentId])

  // ---- Handlers ----
  const handleResolve = (id: string) => {
    const data: Record<string, unknown> = {}
    if (resolveNotes.trim()) data.resolution_notes = resolveNotes.trim()
    if (resolveRootCause) data.root_cause_category = resolveRootCause
    resolveIncident.mutate({ id, data }, {
      onSuccess: () => {
        setShowResolveModal(null)
        setResolveNotes('')
        setResolveRootCause('')
      }
    })
  }

  const handleClose = (id: string) => {
    closeIncident.mutate(id)
  }

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-3">
        <div className="flex items-center gap-3">
          <AlertOctagon className="text-paver-blue" size={28} />
          <h1 className="text-2xl font-bold text-gray-800">{t('incidents.title')}</h1>
          <span className="px-2.5 py-0.5 rounded-full bg-paver-blue/10 text-paver-blue text-sm font-semibold">
            {totalCount}
          </span>
          <AiContextButton module="incidents" action="analyze" />
        </div>
        <button
          onClick={() => setShowCreateModal(true)}
          className="flex items-center gap-2 px-4 py-2.5 bg-paver-blue text-white rounded-lg hover:bg-paver-blue/90 transition-colors text-sm font-medium"
        >
          <Plus size={16} />
          {t('incidentList.newIncident')}
        </button>
      </div>

      {/* Stats cards */}
      <div className="grid grid-cols-2 lg:grid-cols-3 gap-4">
        <StatCard icon={AlertOctagon} label={t('incidentList.open')} value={stats.open_count} color="red" />
        <StatCard icon={AlertTriangle} label={t('incidentList.criticas')} value={stats.critical_count} color="orange" />
        <StatCard icon={Clock} label={t('incidentList.resolucionMedia')} value={`${stats.avg_resolution_hours.toFixed(1)}h`} color="blue" />
      </div>

      {/* Filter bar */}
      <div className="flex flex-col sm:flex-row gap-3 bg-white p-4 rounded-xl shadow-sm border border-gray-100">
        <div className="flex items-center gap-2 text-gray-600 dark:text-gray-300">
          <Filter size={16} />
          <span className="text-sm font-medium">{t('incidentList.filters')}</span>
        </div>

        <select
          value={statusFilter}
          onChange={e => setStatusFilter(e.target.value)}
          className="px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
        >
          <option value="">{t('incidentList.allStatuses')}</option>
          {statusEnumValues.map(s => (
            <option key={s} value={s}>{t(`incidentList.${s}`, s)}</option>
          ))}
        </select>

        <select
          value={severityFilter}
          onChange={e => setSeverityFilter(e.target.value)}
          className="px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
        >
          <option value="">{t('incidentList.allSeverities')}</option>
          {severityEnumValues.map(s => (
            <option key={s} value={s}>{t(`incidentList.${s}`, s)}</option>
          ))}
        </select>

        <div className="relative flex-1">
          <Search size={16} className="absolute left-3 top-1/2 -translate-y-1/2 text-gray-500 dark:text-gray-400" />
          <input
            type="text"
            value={searchQuery}
            onChange={e => setSearchQuery(e.target.value)}
            placeholder={t('incidentList.buscarPorNumeroOfODescripcion')}
            className="w-full pl-9 pr-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
          />
        </div>
      </div>

      {/* Main content: Table + Detail panel */}
      <div className={clsx('grid gap-6', selectedIncident ? 'lg:grid-cols-[1fr,420px]' : 'grid-cols-1')}>
        {/* Table */}
        <div className="bg-white rounded-xl shadow-sm border border-gray-100 overflow-x-auto">
          {isLoading ? (
            <div className="flex items-center justify-center py-16">
              <svg className="animate-spin h-8 w-8 text-paver-blue" viewBox="0 0 24 24">
                <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" fill="none" />
                <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8v4a4 4 0 00-4 4H4z" />
              </svg>
            </div>
          ) : items.length === 0 ? (
            <div className="flex flex-col items-center justify-center py-16 text-gray-500 dark:text-gray-400">
              <AlertOctagon size={40} className="mb-3 opacity-50" />
              <p className="text-sm">{t('incidentList.noIncidents')}</p>
            </div>
          ) : (
            <table className="w-full text-sm">
              <thead>
                <tr className="border-b border-gray-100 bg-gray-50/50">
                  <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('incidentList.columnNumber')}</th>
                  <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('incidentList.columnOf')}</th>
                  <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('incidentList.columnType')}</th>
                  <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('incidentList.columnSeverity')}</th>
                  <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('incidentList.columnStatus')}</th>
                  <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('incidentList.columnDetected')}</th>
                  <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('incidentList.columnRootCause')}</th>
                  <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('incidentList.columnDowntime')}</th>
                  <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('incidentList.columnActions')}</th>
                </tr>
              </thead>
              <tbody>
                {items.map(inc => (
                  <tr
                    key={inc.id}
                    onClick={() => setSelectedIncidentId(inc.id === selectedIncidentId ? null : inc.id)}
                    className={clsx(
                      'border-b border-gray-50 hover:bg-gray-50/50 transition-colors cursor-pointer',
                      inc.id === selectedIncidentId && 'bg-paver-blue/5 ring-1 ring-inset ring-paver-blue/20'
                    )}
                  >
                    <td className="px-4 py-3 font-mono font-semibold text-gray-800">{inc.incident_number}</td>
                    <td className="px-4 py-3 font-mono text-gray-600">{inc.of_number || '-'}</td>
                    <td className="px-4 py-3 text-gray-600">{incidentTypeLabels[inc.incident_type] || inc.incident_type}</td>
                    <td className="px-4 py-3">
                      <SeverityBadge severity={inc.severity} />
                    </td>
                    <td className="px-4 py-3">
                      <StatusBadge status={inc.status} />
                    </td>
                    <td className="px-4 py-3 text-gray-600">
                      {inc.detected_at ? new Date(inc.detected_at).toLocaleDateString('es-ES') : '-'}
                    </td>
                    <td className="px-4 py-3">
                      <RootCauseCell incident={inc} />
                    </td>
                    <td className="px-4 py-3 text-gray-600">
                      {inc.downtime_minutes != null ? `${inc.downtime_minutes} min` : '-'}
                    </td>
                    <td className="px-4 py-3">
                      <div className="flex items-center gap-1" onClick={e => e.stopPropagation()}>
                        <button
                          title={t('incidentList.viewRcaDetail')}
                          onClick={() => setSelectedIncidentId(inc.id === selectedIncidentId ? null : inc.id)}
                          className={clsx(
                            'p-1.5 rounded-lg transition-colors',
                            inc.id === selectedIncidentId
                              ? 'bg-paver-blue/10 text-paver-blue'
                              : 'hover:bg-gray-100 text-gray-600 dark:text-gray-300 hover:text-paver-blue'
                          )}
                        >
                          <Eye size={16} />
                        </button>
                        {(inc.status === 'open' || inc.status === 'investigating') && (
                          <button
                            title={t('incidentList.resolve')}
                            onClick={() => { setShowResolveModal(inc.id); setResolveNotes(''); setResolveRootCause('') }}
                            disabled={resolveIncident.isPending}
                            className="p-1.5 hover:bg-green-50 rounded-lg transition-colors text-gray-600 dark:text-gray-300 hover:text-green-600"
                          >
                            <CheckCircle size={16} />
                          </button>
                        )}
                        {inc.status === 'resolved' && (
                          <button
                            title={t('incidentList.close')}
                            onClick={() => handleClose(inc.id)}
                            disabled={closeIncident.isPending}
                            className="p-1.5 hover:bg-blue-50 rounded-lg transition-colors text-gray-600 dark:text-gray-300 hover:text-blue-600"
                          >
                            <XCircle size={16} />
                          </button>
                        )}
                      </div>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          )}
        </div>

        {/* RCA Detail Panel */}
        {selectedIncident && (
          <RCAPanel
            incident={selectedIncident}
            onClose={() => setSelectedIncidentId(null)}
          />
        )}
      </div>

      {/* Resolve Modal */}
      {showResolveModal && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/50" onClick={() => setShowResolveModal(null)}>
          <div className="bg-white rounded-2xl shadow-xl w-full max-w-md mx-4" role="dialog" aria-modal="true" onClick={e => e.stopPropagation()}>
            <div className="flex items-center justify-between px-6 py-4 border-b border-gray-100">
              <div className="flex items-center gap-2">
                <CheckCircle size={20} className="text-green-600" />
                <h2 className="text-lg font-bold text-gray-800">{t('incidentList.resolveModal')}</h2>
              </div>
              <button onClick={() => setShowResolveModal(null)} className="p-1.5 hover:bg-gray-100 rounded-lg transition-colors">
                <X size={18} className="text-gray-600 dark:text-gray-300" />
              </button>
            </div>
            <div className="p-6 space-y-4">
              <div>
                <label className="block text-sm font-medium text-gray-700 mb-1">{t('incidentList.rootCauseCategory')}</label>
                <select
                  value={resolveRootCause}
                  onChange={e => setResolveRootCause(e.target.value)}
                  className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
                >
                  <option value="">{t('incidentList.selectRootCause')}</option>
                  {Object.entries(rootCauseCategoryLabels).map(([value, label]) => (
                    <option key={value} value={value}>{label}</option>
                  ))}
                </select>
              </div>
              <div>
                <label className="block text-sm font-medium text-gray-700 mb-1">{t('incidentList.resolutionNotes')}</label>
                <textarea
                  value={resolveNotes}
                  onChange={e => setResolveNotes(e.target.value)}
                  rows={4}
                  placeholder={t('incidentList.describirLaResolucionAplicada')}
                  className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue resize-none"
                />
              </div>
              <div className="flex justify-end gap-3 pt-2">
                <button
                  type="button"
                  onClick={() => setShowResolveModal(null)}
                  className="px-4 py-2 text-sm text-gray-600 hover:bg-gray-100 rounded-lg transition-colors"
                >
                  {t('incidentList.cancel')}
                </button>
                <button
                  onClick={() => handleResolve(showResolveModal)}
                  disabled={resolveIncident.isPending || !resolveNotes.trim()}
                  className="flex items-center gap-2 px-4 py-2 bg-green-600 text-white rounded-lg hover:bg-green-700 transition-colors text-sm font-medium disabled:opacity-50 disabled:cursor-not-allowed"
                >
                  {resolveIncident.isPending ? (
                    <svg className="animate-spin h-4 w-4" viewBox="0 0 24 24">
                      <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" fill="none" />
                      <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8v4a4 4 0 00-4 4H4z" />
                    </svg>
                  ) : (
                    <CheckCircle size={16} />
                  )}
                  {t('incidentList.resolveButton')}
                </button>
              </div>
            </div>
          </div>
        </div>
      )}

      {/* Create Modal */}
      {showCreateModal && <CreateIncidentModal onClose={() => setShowCreateModal(false)} />}
    </div>
  )
}

