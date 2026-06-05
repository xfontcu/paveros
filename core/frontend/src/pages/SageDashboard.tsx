/**
 * SageDashboard -- PaverBD
 * Sage ERP Integration: sync status, pending exports, entity map, trigger sync.
 * Endpoints: /sage/sync-status, /sage/pending-exports, /sage/entity-map,
 *            POST /sage/sync-invoices, POST /sage/sync-suppliers
 */
import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query'
import { sageApi, getErrorMessage } from '../services/api'
import {
  RefreshCw, ArrowUpDown, Send, AlertTriangle, CheckCircle2,
  Loader2, Database, FileText
} from 'lucide-react'

type Tab = 'status' | 'pending' | 'entityMap'

export default function SageDashboard() {
  const { t } = useTranslation()
  const [tab, setTab] = useState<Tab>('status')
  const [statusFilter, setStatusFilter] = useState('')
  const qc = useQueryClient()

  const tabs: { key: Tab; label: string; icon: React.ReactNode }[] = [
    { key: 'status', label: t('sageDashboard.syncStatus'), icon: <RefreshCw size={16} /> },
    { key: 'pending', label: t('sageDashboard.pendingExports'), icon: <Send size={16} /> },
    { key: 'entityMap', label: t('sageDashboard.entityMap'), icon: <Database size={16} /> },
  ]

  const syncStatus = useQuery({
    queryKey: ['sage-sync-status'],
    queryFn: () => sageApi.syncStatus(),
    enabled: tab === 'status',
  })

  const pendingExports = useQuery({
    queryKey: ['sage-pending-exports', statusFilter],
    queryFn: () => sageApi.pendingExports(50, statusFilter || undefined),
    enabled: tab === 'pending',
  })

  const entityMap = useQuery({
    queryKey: ['sage-entity-map'],
    queryFn: () => sageApi.entityMap(),
    enabled: tab === 'entityMap',
  })

  const syncInvoices = useMutation({
    mutationFn: () => sageApi.syncInvoices(),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['sage-sync-status'] })
      alert(t('sageDashboard.invoicesSyncQueued'))
    },
    onError: (err) => alert(getErrorMessage(err)),
  })

  const syncSuppliers = useMutation({
    mutationFn: () => sageApi.syncSuppliers(),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['sage-sync-status'] })
      alert(t('sageDashboard.suppliersSyncQueued'))
    },
    onError: (err) => alert(getErrorMessage(err)),
  })

  const statusBadge = (s: string) => {
    if (s === 'success' || s === 'confirmed') return 'bg-green-900/40 text-green-300'
    if (s === 'error' || s === 'errored') return 'bg-red-900/40 text-red-300'
    if (s === 'pending' || s === 'retry') return 'bg-yellow-900/40 text-yellow-300'
    return 'bg-gray-700 text-gray-300'
  }

  return (
    <div className="space-y-4">
      {/* Header */}
      <div className="flex items-center gap-3">
        <ArrowUpDown className="text-[#c8a96e]" size={28} />
        <div>
          <h1 className="text-2xl font-bold text-gray-100">{t('sageDashboard.title')}</h1>
          <p className="text-sm text-gray-500 dark:text-gray-400">{t('sageDashboard.subtitle')}</p>
        </div>
      </div>

      {/* Tabs */}
      <div className="flex flex-wrap gap-1 border-b border-gray-700/50">
        {tabs.map(tb => (
          <button key={tb.key} onClick={() => setTab(tb.key)}
            className={`flex items-center gap-1.5 px-4 py-2 text-sm font-medium rounded-t-lg transition-colors ${
              tab === tb.key
                ? 'bg-gray-800/50 text-[#c8a96e] border-b-2 border-[#c8a96e]'
                : 'text-gray-500 dark:text-gray-400 hover:text-gray-200'
            }`}>
            {tb.icon} {tb.label}
          </button>
        ))}
      </div>

      {/* ── Status Tab ── */}
      {tab === 'status' && (
        <div className="space-y-4">
          {/* Summary cards */}
          {syncStatus.data && (
            <div className="grid grid-cols-1 md:grid-cols-4 gap-3">
              <div className="bg-gray-800/50 border border-gray-700/50 rounded-lg p-4">
                <p className="text-xs text-gray-500 dark:text-gray-400 uppercase">{t('sageDashboard.activeConfigs')}</p>
                <p className="text-2xl font-bold text-gray-100">
                  {(syncStatus.data.sync_configs ?? []).length}
                </p>
              </div>
              <div className="bg-gray-800/50 border border-gray-700/50 rounded-lg p-4">
                <p className="text-xs text-gray-500 dark:text-gray-400 uppercase">{t('sageDashboard.pendingCount')}</p>
                <p className="text-2xl font-bold text-yellow-300">
                  {syncStatus.data.pending_export_count ?? 0}
                </p>
              </div>
              <div className="bg-gray-800/50 border border-gray-700/50 rounded-lg p-4">
                <p className="text-xs text-gray-500 dark:text-gray-400 uppercase">{t('sageDashboard.errors24h')}</p>
                <p className="text-2xl font-bold text-red-400">
                  {syncStatus.data.errors_last_24h ?? 0}
                </p>
              </div>
              <div className="bg-gray-800/50 border border-gray-700/50 rounded-lg p-4">
                <p className="text-xs text-gray-500 dark:text-gray-400 uppercase">{t('sageDashboard.recentLogs')}</p>
                <p className="text-2xl font-bold text-gray-100">
                  {(syncStatus.data.recent_logs ?? []).length}
                </p>
              </div>
            </div>
          )}

          {/* Trigger buttons */}
          <div className="flex gap-3">
            <button
              onClick={() => syncInvoices.mutate()}
              disabled={syncInvoices.isPending}
              className="flex items-center gap-2 px-4 py-2 bg-[#c8a96e] text-gray-900 rounded-lg hover:bg-[#d4b87e] disabled:opacity-50 text-sm font-medium"
            >
              {syncInvoices.isPending ? <Loader2 size={16} className="animate-spin" /> : <FileText size={16} />}
              {t('sageDashboard.syncInvoices')}
            </button>
            <button
              onClick={() => syncSuppliers.mutate()}
              disabled={syncSuppliers.isPending}
              className="flex items-center gap-2 px-4 py-2 bg-[#c8a96e] text-gray-900 rounded-lg hover:bg-[#d4b87e] disabled:opacity-50 text-sm font-medium"
            >
              {syncSuppliers.isPending ? <Loader2 size={16} className="animate-spin" /> : <Send size={16} />}
              {t('sageDashboard.syncSuppliers')}
            </button>
          </div>

          {/* Sync configs table */}
          {syncStatus.isLoading && <div className="flex justify-center py-8"><Loader2 className="animate-spin text-gray-500 dark:text-gray-400" size={32} /></div>}
          {syncStatus.data && (
            <div className="bg-gray-800/50 border border-gray-700/50 rounded-lg overflow-hidden">
              <div className="px-4 py-3 border-b border-gray-700/50">
                <h3 className="text-sm font-semibold text-gray-200">{t('sageDashboard.syncConfigurations')}</h3>
              </div>
              <div className="overflow-x-auto">
                <table className="w-full text-sm">
                  <thead><tr className="bg-gray-900/50">
                    <th className="px-3 py-2 text-left font-medium text-gray-500 dark:text-gray-400">{t('sageDashboard.entity')}</th>
                    <th className="px-3 py-2 text-left font-medium text-gray-500 dark:text-gray-400">{t('sageDashboard.direction')}</th>
                    <th className="px-3 py-2 text-left font-medium text-gray-500 dark:text-gray-400">{t('sageDashboard.sageTable')}</th>
                    <th className="px-3 py-2 text-left font-medium text-gray-500 dark:text-gray-400">{t('sageDashboard.paverTable')}</th>
                    <th className="px-3 py-2 text-center font-medium text-gray-500 dark:text-gray-400">{t('sageDashboard.interval')}</th>
                    <th className="px-3 py-2 text-center font-medium text-gray-500 dark:text-gray-400">{t('sageDashboard.active')}</th>
                    <th className="px-3 py-2 text-left font-medium text-gray-500 dark:text-gray-400">{t('sageDashboard.lastSync')}</th>
                  </tr></thead>
                  <tbody>
                    {(syncStatus.data.sync_configs ?? []).map((c: Record<string, unknown>, i: number) => (
                      <tr key={i} className="border-b border-gray-700/30 hover:bg-gray-700/20">
                        <td className="px-3 py-2 text-gray-200 font-medium">{String(c.entity_name ?? '')}</td>
                        <td className="px-3 py-2 text-gray-300">{String(c.sync_direction ?? '')}</td>
                        <td className="px-3 py-2 font-mono text-xs text-gray-500 dark:text-gray-400">{String(c.sage_table_name ?? '')}</td>
                        <td className="px-3 py-2 font-mono text-xs text-gray-500 dark:text-gray-400">{String(c.paver_schema ?? '')}.{String(c.paver_table_name ?? '')}</td>
                        <td className="px-3 py-2 text-center text-gray-300">{String(c.sync_interval_minutes ?? '')}</td>
                        <td className="px-3 py-2 text-center">
                          {c.is_enabled ? <CheckCircle2 size={16} className="text-green-400 inline" /> : <AlertTriangle size={16} className="text-yellow-400 inline" />}
                        </td>
                        <td className="px-3 py-2 text-xs text-gray-500 dark:text-gray-400">{c.last_sync_at ? String(c.last_sync_at).slice(0, 19) : '-'}</td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            </div>
          )}

          {/* Recent logs */}
          {syncStatus.data?.recent_logs && (syncStatus.data.recent_logs as Record<string, unknown>[]).length > 0 && (
            <div className="bg-gray-800/50 border border-gray-700/50 rounded-lg overflow-hidden">
              <div className="px-4 py-3 border-b border-gray-700/50">
                <h3 className="text-sm font-semibold text-gray-200">{t('sageDashboard.recentLogsTitle')}</h3>
              </div>
              <div className="overflow-x-auto">
                <table className="w-full text-sm">
                  <thead><tr className="bg-gray-900/50">
                    <th className="px-3 py-2 text-left font-medium text-gray-500 dark:text-gray-400">{t('sageDashboard.entity')}</th>
                    <th className="px-3 py-2 text-left font-medium text-gray-500 dark:text-gray-400">{t('sageDashboard.status')}</th>
                    <th className="px-3 py-2 text-center font-medium text-gray-500 dark:text-gray-400">{t('sageDashboard.read')}</th>
                    <th className="px-3 py-2 text-center font-medium text-gray-500 dark:text-gray-400">{t('sageDashboard.created')}</th>
                    <th className="px-3 py-2 text-center font-medium text-gray-500 dark:text-gray-400">{t('sageDashboard.updated')}</th>
                    <th className="px-3 py-2 text-center font-medium text-gray-500 dark:text-gray-400">{t('system.error')}</th>
                    <th className="px-3 py-2 text-left font-medium text-gray-500 dark:text-gray-400">{t('sageDashboard.started')}</th>
                    <th className="px-3 py-2 text-left font-medium text-gray-500 dark:text-gray-400">{t('sageDashboard.triggeredBy')}</th>
                  </tr></thead>
                  <tbody>
                    {(syncStatus.data.recent_logs as Record<string, unknown>[]).map((l, i: number) => (
                      <tr key={i} className="border-b border-gray-700/30 hover:bg-gray-700/20">
                        <td className="px-3 py-2 text-gray-200">{String(l.entity_name ?? '')}</td>
                        <td className="px-3 py-2"><span className={`px-2 py-0.5 rounded text-xs font-medium ${statusBadge(String(l.status ?? ''))}`}>{String(l.status ?? '')}</span></td>
                        <td className="px-3 py-2 text-center text-gray-300">{String(l.records_read ?? 0)}</td>
                        <td className="px-3 py-2 text-center text-green-400">{String(l.records_created ?? 0)}</td>
                        <td className="px-3 py-2 text-center text-blue-400">{String(l.records_updated ?? 0)}</td>
                        <td className="px-3 py-2 text-center text-red-400">{String(l.records_errored ?? 0)}</td>
                        <td className="px-3 py-2 text-xs text-gray-500 dark:text-gray-400">{l.started_at ? String(l.started_at).slice(0, 19) : '-'}</td>
                        <td className="px-3 py-2 text-xs text-gray-500 dark:text-gray-400">{String(l.triggered_by ?? '')}</td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            </div>
          )}
        </div>
      )}

      {/* ── Pending Exports Tab ── */}
      {tab === 'pending' && (
        <div className="space-y-3">
          <div className="flex items-center gap-3">
            <select
              value={statusFilter}
              onChange={e => setStatusFilter(e.target.value)}
              className="bg-gray-800/50 border border-gray-700/50 text-gray-200 rounded-lg px-3 py-1.5 text-sm"
            >
              <option value="">{t('sageDashboard.pendingAndRetry')}</option>
              <option value="pending">{t('sageDashboard.pending')}</option>
              <option value="retry">{t('sageDashboard.retry')}</option>
              <option value="error">{t('sageDashboard.error')}</option>
              <option value="sent">{t('sageDashboard.sent')}</option>
              <option value="confirmed">{t('sageDashboard.confirmed')}</option>
            </select>
            <span className="text-sm text-gray-500 dark:text-gray-400">
              {pendingExports.data?.count ?? 0} {t('sageDashboard.records')}
            </span>
          </div>

          {pendingExports.isLoading && <div className="flex justify-center py-8"><Loader2 className="animate-spin text-gray-500 dark:text-gray-400" size={32} /></div>}
          {pendingExports.data && (
            <div className="bg-gray-800/50 border border-gray-700/50 rounded-lg overflow-hidden">
              <div className="overflow-x-auto">
                <table className="w-full text-sm">
                  <thead><tr className="bg-gray-900/50">
                    <th className="px-3 py-2 text-left font-medium text-gray-500 dark:text-gray-400">{t('sageDashboard.entity')}</th>
                    <th className="px-3 py-2 text-left font-medium text-gray-500 dark:text-gray-400">{t('sageDashboard.operation')}</th>
                    <th className="px-3 py-2 text-left font-medium text-gray-500 dark:text-gray-400">{t('sageDashboard.status')}</th>
                    <th className="px-3 py-2 text-center font-medium text-gray-500 dark:text-gray-400">{t('sageDashboard.priority')}</th>
                    <th className="px-3 py-2 text-center font-medium text-gray-500 dark:text-gray-400">{t('sageDashboard.retries')}</th>
                    <th className="px-3 py-2 text-left font-medium text-gray-500 dark:text-gray-400">{t('sageDashboard.lastError')}</th>
                    <th className="px-3 py-2 text-left font-medium text-gray-500 dark:text-gray-400">{t('sageDashboard.created')}</th>
                  </tr></thead>
                  <tbody>
                    {(pendingExports.data.pending_exports ?? []).map((p: Record<string, unknown>, i: number) => (
                      <tr key={i} className="border-b border-gray-700/30 hover:bg-gray-700/20">
                        <td className="px-3 py-2 text-gray-200">{String(p.entity_name ?? '')}</td>
                        <td className="px-3 py-2 text-gray-300 text-xs">{String(p.operation ?? '')}</td>
                        <td className="px-3 py-2"><span className={`px-2 py-0.5 rounded text-xs font-medium ${statusBadge(String(p.status ?? ''))}`}>{String(p.status ?? '')}</span></td>
                        <td className="px-3 py-2 text-center text-gray-300">{String(p.priority ?? 0)}</td>
                        <td className="px-3 py-2 text-center text-gray-300">{String(p.retry_count ?? 0)}/{String(p.max_retries ?? 3)}</td>
                        <td className="px-3 py-2 text-xs text-red-400 max-w-[200px] truncate">{String(p.last_error ?? '-')}</td>
                        <td className="px-3 py-2 text-xs text-gray-500 dark:text-gray-400">{p.created_at ? String(p.created_at).slice(0, 19) : '-'}</td>
                      </tr>
                    ))}
                    {(pendingExports.data.pending_exports ?? []).length === 0 && (
                      <tr><td colSpan={7} className="px-3 py-8 text-center text-gray-600 dark:text-gray-300">{t('sageDashboard.noPendingExports')}</td></tr>
                    )}
                  </tbody>
                </table>
              </div>
            </div>
          )}
        </div>
      )}

      {/* ── Entity Map Tab ── */}
      {tab === 'entityMap' && (
        <div className="space-y-3">
          {entityMap.isLoading && <div className="flex justify-center py-8"><Loader2 className="animate-spin text-gray-500 dark:text-gray-400" size={32} /></div>}
          {entityMap.data && (
            <div className="bg-gray-800/50 border border-gray-700/50 rounded-lg overflow-hidden">
              <div className="px-4 py-3 border-b border-gray-700/50 flex items-center justify-between">
                <h3 className="text-sm font-semibold text-gray-200">{t('sageDashboard.entityMapping')} ({entityMap.data.count ?? 0} {t('sageDashboard.entities')})</h3>
              </div>
              <div className="overflow-x-auto">
                <table className="w-full text-sm">
                  <thead><tr className="bg-gray-900/50">
                    <th className="px-3 py-2 text-left font-medium text-gray-500 dark:text-gray-400">{t('sageDashboard.entity')}</th>
                    <th className="px-3 py-2 text-left font-medium text-gray-500 dark:text-gray-400">{t('sageDashboard.sageCode')}</th>
                    <th className="px-3 py-2 text-left font-medium text-gray-500 dark:text-gray-400">{t('sageDashboard.paverId')}</th>
                    <th className="px-3 py-2 text-left font-medium text-gray-500 dark:text-gray-400">{t('sageDashboard.syncStatusLabel')}</th>
                    <th className="px-3 py-2 text-left font-medium text-gray-500 dark:text-gray-400">{t('sageDashboard.lastSync')}</th>
                    <th className="px-3 py-2 text-left font-medium text-gray-500 dark:text-gray-400">{t('sageDashboard.conflicts')}</th>
                  </tr></thead>
                  <tbody>
                    {(entityMap.data.entity_map ?? []).map((e: Record<string, unknown>, i: number) => (
                      <tr key={i} className="border-b border-gray-700/30 hover:bg-gray-700/20">
                        <td className="px-3 py-2 text-gray-200">{String(e.entity_name ?? '')}</td>
                        <td className="px-3 py-2 font-mono text-xs text-[#c8a96e]">{String(e.sage_code ?? '')}</td>
                        <td className="px-3 py-2 font-mono text-xs text-gray-500 dark:text-gray-400">{String(e.paver_id ?? '').slice(0, 8)}</td>
                        <td className="px-3 py-2"><span className={`px-2 py-0.5 rounded text-xs font-medium ${statusBadge(String(e.sync_status ?? ''))}`}>{String(e.sync_status ?? '')}</span></td>
                        <td className="px-3 py-2 text-xs text-gray-500 dark:text-gray-400">{e.last_sync_at ? String(e.last_sync_at).slice(0, 19) : '-'}</td>
                        <td className="px-3 py-2 text-xs text-gray-500 dark:text-gray-400">{String(e.conflict_fields ?? '-')}</td>
                      </tr>
                    ))}
                    {(entityMap.data.entity_map ?? []).length === 0 && (
                      <tr><td colSpan={6} className="px-3 py-8 text-center text-gray-600 dark:text-gray-300">{t('sageDashboard.noMappedEntities')}</td></tr>
                    )}
                  </tbody>
                </table>
              </div>
            </div>
          )}
        </div>
      )}
    </div>
  )
}
