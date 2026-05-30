/**
 * BdMaintenanceDashboard.tsx -- PaverBD
 * Dashboard completo de Mantenimiento de Base de Datos.
 * 5 Tabs: Dashboard, Programación, Historial, Alertas, Resumen IA.
 */
import { useState, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query'
import { maintenanceBdApi } from '../services/api'
import { getErrorMessage } from '../services/api'
import {
  Database, RefreshCw, CheckCircle, AlertTriangle, Settings,
  FileText, Play, Calendar, Shield, BarChart3, ChevronDown,
  ChevronRight, Pause, Eye, X, Clock, Activity, Layers,
  Server, HardDrive,
} from 'lucide-react'
import { clsx } from 'clsx'
import SectionErrorBoundary from '../components/ui/SectionErrorBoundary'

// ── Types ──────────────────────────────────────────────────────────────────

interface BdSummary {
  tables: number
  views: number
  sps: number
  triggers: number
  indexes: number
  partitions: number
  total_size_mb: number
}

interface AgentJob {
  name: string
  last_status: string
  last_run: string | null
  run_duration: number | null
}

interface SchemaGrowth {
  schema_name: string
  total_rows: number
  size_mb: number
}

interface BigTable {
  table_name: string
  rows: number
  size_mb: number
}

interface BackupStatus {
  status: string
  last_full: string | null
  size_mb: number
}

interface FragmentedIndex {
  table_name: string
  index_name: string
  frag_pct: number
  page_count: number
}

interface HealthCheck {
  id: number
  operation_type: string
  started_at: string
  completed_at: string | null
  duration_seconds: number | null
  result_summary: string | null
  status: string
}

interface BdStatusResponse {
  last_health_check: HealthCheck | null
  agent_jobs: AgentJob[]
  schema_growth: SchemaGrowth[]
  biggest_tables: BigTable[]
  backup_status: BackupStatus | null
  summary: BdSummary | null
  fragmented_indexes: FragmentedIndex[]
}

interface Schedule {
  job_name: string
  is_enabled: number
  description: string
  schedule_name: string
  schedule_description: string
  start_time_formatted: string
  last_status_text: string
  last_run: string
  freq_type: number
  freq_interval: number
  start_hour: number
  start_minute: number
}

interface MaintenanceReport {
  id: number
  operation_type: string
  started_at: string
  completed_at: string | null
  duration_seconds: number | null
  tables_affected: number | null
  errors_found: number | null
  notes: string | null
  executed_by: string | null
  related_alerts?: Alert[]
}

interface Alert {
  id: number
  alert_type: string
  severity: string
  message: string
  details: string | null
  detected_at: string
  acknowledged_at: string | null
  is_active: boolean
}

interface MaintenanceSummary {
  operations_last_30d: { operation_type: string; count: number; avg_duration: number }[]
  active_alerts: Alert[]
  last_monthly_report: { id: number; notes: string; completed_at: string } | null
  fragmented_indexes_count: number
}

interface ReportsResponse {
  items: MaintenanceReport[]
  total: number
  page: number
  page_size: number
}

// ── Helpers ────────────────────────────────────────────────────────────────

function formatDate(dateStr: string | null | undefined, locale: string = 'es-ES'): string {
  if (!dateStr) return '-'
  try {
    return new Date(dateStr).toLocaleString(locale, {
      day: '2-digit', month: '2-digit', year: 'numeric',
      hour: '2-digit', minute: '2-digit',
    })
  } catch { return dateStr }
}

function formatRelativeDate(dateStr: string | null | undefined, t?: (key: string) => string): string {
  if (!dateStr) return '-'
  try {
    const diff = Date.now() - new Date(dateStr).getTime()
    const mins = Math.floor(diff / 60000)
    if (mins < 1) return t ? t('bdMaintenance.now') : 'ahora'
    if (mins < 60) return `${t ? t('bdMaintenance.ago') : 'hace'} ${mins} min`
    const hours = Math.floor(mins / 60)
    if (hours < 24) return `${t ? t('bdMaintenance.ago') : 'hace'} ${hours}h`
    const days = Math.floor(hours / 24)
    if (days < 30) return `${t ? t('bdMaintenance.ago') : 'hace'} ${days}d`
    return formatDate(dateStr)
  } catch { return dateStr }
}

function formatDuration(seconds: number | null | undefined, t?: (key: string) => string): string {
  if (seconds == null) return '-'
  if (seconds < 60) return `${Math.round(seconds)}${t ? t('bdMaintenance.sec') : 's'}`
  const m = Math.floor(seconds / 60)
  const s = Math.round(seconds % 60)
  if (m < 60) return `${m}${t ? t('bdMaintenance.min') : 'm'} ${s}${t ? t('bdMaintenance.sec') : 's'}`
  const h = Math.floor(m / 60)
  return `${h}${t ? t('bdMaintenance.hour') : 'h'} ${m % 60}${t ? t('bdMaintenance.min') : 'm'}`
}

function formatNumber(n: number | null | undefined): string {
  if (n == null) return '-'
  return n.toLocaleString('es-ES')
}

type TabId = 'dashboard' | 'schedules' | 'reports' | 'alerts' | 'summary'

const TABS: { id: TabId; icon: typeof Database; labelKey: string }[] = [
  { id: 'dashboard', icon: BarChart3, labelKey: 'bdMaintenance.tabs.dashboard' },
  { id: 'schedules', icon: Calendar, labelKey: 'bdMaintenance.tabs.schedules' },
  { id: 'reports', icon: FileText, labelKey: 'bdMaintenance.tabs.reports' },
  { id: 'alerts', icon: AlertTriangle, labelKey: 'bdMaintenance.tabs.alerts' },
  { id: 'summary', icon: Shield, labelKey: 'bdMaintenance.tabs.summary' },
]

const OPERATION_TYPES = [
  '', 'health_check', 'index_rebuild', 'statistics', 'monthly_report',
  'alert_check', 'growth_projection', 'backup',
]

const SEVERITY_COLORS: Record<string, string> = {
  critical: 'bg-red-500/20 text-red-400 border-red-500/30',
  warning: 'bg-amber-500/20 text-amber-400 border-amber-500/30',
  info: 'bg-blue-500/20 text-blue-400 border-blue-500/30',
}

const ALERT_TYPE_COLORS: Record<string, string> = {
  backup_overdue: 'bg-red-500/20 text-red-400',
  index_fragmented: 'bg-orange-500/20 text-orange-400',
  growth_warning: 'bg-yellow-500/20 text-yellow-400',
  statistics_stale: 'bg-blue-500/20 text-blue-400',
  health_check_failed: 'bg-red-500/20 text-red-400',
}

const FRAG_COLOR = (pct: number) =>
  pct > 70 ? 'text-red-400' : pct > 50 ? 'text-orange-400' : 'text-amber-400'

// ── Component ─────────────────────────────────────────────────────────────

export default function BdMaintenanceDashboard() {
  const { t } = useTranslation()
  const queryClient = useQueryClient()
  const [activeTab, setActiveTab] = useState<TabId>('dashboard')

  return (
    <div className="space-y-4">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div className="flex items-center gap-3">
          <Database className="w-7 h-7 text-[#c8a96e]" />
          <h1 className="text-2xl font-bold text-white">
            {t('bdMaintenance.title')}
          </h1>
        </div>
      </div>

      {/* Tabs */}
      <div className="flex gap-1 border-b border-gray-700/50">
        {TABS.map(tab => {
          const Icon = tab.icon
          const isActive = activeTab === tab.id
          return (
            <button
              key={tab.id}
              onClick={() => setActiveTab(tab.id)}
              className={clsx(
                'flex items-center gap-2 px-4 py-2.5 text-sm font-medium transition-colors border-b-2 -mb-px',
                isActive
                  ? 'border-[#c8a96e] text-[#c8a96e]'
                  : 'border-transparent text-gray-500 dark:text-gray-400 hover:text-gray-200 hover:border-gray-600'
              )}
            >
              <Icon className="w-4 h-4" />
              {t(tab.labelKey)}
            </button>
          )
        })}
      </div>

      {/* Tab Content */}
      {activeTab === 'dashboard' && <SectionErrorBoundary fallbackTitle={t('bdMaintenance.errorDashboard')}><DashboardTab queryClient={queryClient} /></SectionErrorBoundary>}
      {activeTab === 'schedules' && <SectionErrorBoundary fallbackTitle={t('bdMaintenance.errorSchedules')}><SchedulesTab queryClient={queryClient} /></SectionErrorBoundary>}
      {activeTab === 'reports' && <SectionErrorBoundary fallbackTitle={t('bdMaintenance.errorReports')}><ReportsTab /></SectionErrorBoundary>}
      {activeTab === 'alerts' && <SectionErrorBoundary fallbackTitle={t('bdMaintenance.errorAlerts')}><AlertsTab queryClient={queryClient} /></SectionErrorBoundary>}
      {activeTab === 'summary' && <SectionErrorBoundary fallbackTitle={t('bdMaintenance.errorSummary')}><SummaryTab /></SectionErrorBoundary>}
    </div>
  )
}

// ═══════════════════════════════════════════════════════════════════════════
// TAB 1: DASHBOARD
// ═══════════════════════════════════════════════════════════════════════════

function DashboardTab({ queryClient }: { queryClient: ReturnType<typeof useQueryClient> }) {
  const { t } = useTranslation()
  const [healthRunning, setHealthRunning] = useState(false)
  const [alertsRunning, setAlertsRunning] = useState(false)
  const [reportRunning, setReportRunning] = useState(false)

  const { data, isLoading, error, refetch } = useQuery<BdStatusResponse>({
    queryKey: ['bd-status'],
    queryFn: () => maintenanceBdApi.status(),
    refetchInterval: 5 * 60_000,
  })

  const healthCheckMut = useMutation({
    mutationFn: () => {
      setHealthRunning(true)
      return maintenanceBdApi.runHealthCheck()
    },
    onSettled: () => {
      setHealthRunning(false)
      queryClient.invalidateQueries({ queryKey: ['bd-status'] })
    },
  })

  const generateAlertsMut = useMutation({
    mutationFn: () => {
      setAlertsRunning(true)
      return maintenanceBdApi.generateAlerts()
    },
    onSettled: () => {
      setAlertsRunning(false)
      queryClient.invalidateQueries({ queryKey: ['bd-alerts'] })
    },
  })

  const monthlyReportMut = useMutation({
    mutationFn: () => {
      setReportRunning(true)
      return maintenanceBdApi.monthlyReport()
    },
    onSettled: () => {
      setReportRunning(false)
      queryClient.invalidateQueries({ queryKey: ['bd-reports'] })
    },
  })

  const summary = data?.summary
  const backup = data?.backup_status
  const maxSchemaSize = data?.schema_growth?.length
    ? Math.max(...data.schema_growth.map(s => s.size_mb))
    : 1
  const maxTableSize = data?.biggest_tables?.length
    ? Math.max(...data.biggest_tables.map(t => t.size_mb))
    : 1

  if (isLoading) {
    return (
      <div className="flex items-center justify-center h-64 text-gray-500 dark:text-gray-400">
        <RefreshCw className="w-6 h-6 animate-spin mr-2" />
        {t('bdMaintenance.loading')}
      </div>
    )
  }

  if (error) {
    return (
      <div className="p-6 text-red-400 bg-red-900/20 rounded-lg">
        <AlertTriangle className="w-5 h-5 inline mr-2" />
        {getErrorMessage(error)}
      </div>
    )
  }

  return (
    <div className="space-y-6">
      {/* Action Buttons */}
      <div className="flex flex-wrap gap-3">
        <ActionButton
          onClick={() => refetch()}
          icon={<RefreshCw className="w-4 h-4" />}
          label={t('bdMaintenance.refresh')}
        />
        <ActionButton
          onClick={() => healthCheckMut.mutate()}
          icon={healthRunning ? <RefreshCw className="w-4 h-4 animate-spin" /> : <Play className="w-4 h-4" />}
          label={healthRunning ? t('bdMaintenance.running') : t('bdMaintenance.runHealthCheck')}
          variant="green"
          disabled={healthRunning}
        />
        <ActionButton
          onClick={() => generateAlertsMut.mutate()}
          icon={alertsRunning ? <RefreshCw className="w-4 h-4 animate-spin" /> : <AlertTriangle className="w-4 h-4" />}
          label={alertsRunning ? t('bdMaintenance.running') : t('bdMaintenance.generateAlerts')}
          variant="amber"
          disabled={alertsRunning}
        />
        <ActionButton
          onClick={() => monthlyReportMut.mutate()}
          icon={reportRunning ? <RefreshCw className="w-4 h-4 animate-spin" /> : <FileText className="w-4 h-4" />}
          label={reportRunning ? t('bdMaintenance.running') : t('bdMaintenance.monthlyReport')}
          variant="blue"
          disabled={reportRunning}
        />
      </div>

      {/* KPI Cards */}
      <div className="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-6 gap-4">
        <KpiCard icon={<Layers className="w-5 h-5 text-blue-400" />} label={t('bdMaintenance.tables')} value={formatNumber(summary?.tables)} />
        <KpiCard icon={<Activity className="w-5 h-5 text-purple-400" />} label={t('bdMaintenance.views')} value={formatNumber(summary?.views)} />
        <KpiCard icon={<Server className="w-5 h-5 text-green-400" />} label={t('bdMaintenance.sps')} value={formatNumber(summary?.sps)} />
        <KpiCard icon={<BarChart3 className="w-5 h-5 text-amber-400" />} label={t('bdMaintenance.indexes')} value={formatNumber(summary?.indexes)} />
        <KpiCard icon={<HardDrive className="w-5 h-5 text-cyan-400" />} label={t('bdMaintenance.totalSize')} value={summary?.total_size_mb != null ? `${summary.total_size_mb} MB` : '-'} />
        <KpiCard
          icon={backup?.status === 'ok' ? <CheckCircle className="w-5 h-5 text-green-400" /> : <AlertTriangle className="w-5 h-5 text-amber-400" />}
          label={t('bdMaintenance.backup')}
          value={backup?.status === 'ok' ? 'OK' : (backup?.status ?? '-')}
          className={backup?.status === 'warning' ? 'border-amber-500/40' : ''}
        />
      </div>

      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
        {/* Agent Jobs */}
        <Card title={t('bdMaintenance.agentJobs')} icon={<Clock className="w-5 h-5 text-blue-400" />}>
          {data?.agent_jobs?.length ? (
            <table className="w-full text-sm">
              <thead>
                <tr className="text-gray-500 dark:text-gray-400 border-b border-gray-700/50">
                  <th className="text-left py-2 px-2">{t('bdMaintenance.jobName')}</th>
                  <th className="text-center py-2 px-2">{t('bdMaintenance.jobStatus')}</th>
                  <th className="text-left py-2 px-2">{t('bdMaintenance.lastRun')}</th>
                  <th className="text-right py-2 px-2">{t('bdMaintenance.duration')}</th>
                </tr>
              </thead>
              <tbody>
                {data.agent_jobs.map((job, i) => (
                  <tr key={i} className="border-b border-gray-700/30 text-gray-300">
                    <td className="py-2 px-2 font-mono text-xs">{job.name}</td>
                    <td className="py-2 px-2 text-center">
                      <StatusBadge status={job.last_status} />
                    </td>
                    <td className="py-2 px-2 text-xs">{formatDate(job.last_run)}</td>
                    <td className="py-2 px-2 text-right text-xs">{job.run_duration != null ? formatDuration(job.run_duration) : '-'}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          ) : (
            <p className="text-gray-600 dark:text-gray-300 text-sm">{t('bdMaintenance.noJobs')}</p>
          )}
        </Card>

        {/* Schema Growth */}
        <Card title={t('bdMaintenance.schemaGrowth')} icon={<BarChart3 className="w-5 h-5 text-purple-400" />}>
          {data?.schema_growth?.length ? (
            <div className="space-y-2">
              {data.schema_growth.map((s, i) => (
                <div key={i} className="flex items-center gap-3">
                  <span className="text-xs font-mono text-gray-500 dark:text-gray-400 w-28 truncate" title={s.schema_name}>
                    {s.schema_name}
                  </span>
                  <div className="flex-1 bg-gray-800 rounded-full h-5 relative overflow-hidden">
                    <div
                      className="bg-gradient-to-r from-blue-600 to-blue-400 h-full rounded-full transition-all"
                      style={{ width: `${Math.max(2, (s.size_mb / maxSchemaSize) * 100)}%` }}
                    />
                    <span className="absolute inset-0 flex items-center justify-center text-[10px] text-white font-medium">
                      {s.size_mb} MB
                    </span>
                  </div>
                  <span className="text-xs text-gray-600 dark:text-gray-300 w-20 text-right">
                    {formatNumber(s.total_rows)} rows
                  </span>
                </div>
              ))}
            </div>
          ) : (
            <p className="text-gray-600 dark:text-gray-300 text-sm">{t('bdMaintenance.noData')}</p>
          )}
        </Card>
      </div>

      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
        {/* Top 10 Biggest Tables */}
        <Card title={t('bdMaintenance.biggestTables')} icon={<Database className="w-5 h-5 text-amber-400" />}>
          {data?.biggest_tables?.length ? (
            <div className="space-y-2">
              {data.biggest_tables.map((tbl, i) => (
                <div key={i} className="flex items-center gap-3">
                  <span className="text-xs font-mono text-gray-500 dark:text-gray-400 w-40 truncate" title={tbl.table_name}>
                    {tbl.table_name}
                  </span>
                  <div className="flex-1 bg-gray-800 rounded-full h-4 relative overflow-hidden">
                    <div
                      className="bg-gradient-to-r from-amber-600 to-amber-400 h-full rounded-full transition-all"
                      style={{ width: `${Math.max(2, (tbl.size_mb / maxTableSize) * 100)}%` }}
                    />
                  </div>
                  <span className="text-xs text-gray-500 dark:text-gray-400 w-16 text-right">{tbl.size_mb} MB</span>
                  <span className="text-xs text-gray-600 dark:text-gray-300 w-20 text-right">{formatNumber(tbl.rows)}</span>
                </div>
              ))}
            </div>
          ) : (
            <p className="text-gray-600 dark:text-gray-300 text-sm">{t('bdMaintenance.noData')}</p>
          )}
        </Card>

        {/* Fragmented Indexes */}
        <Card title={t('bdMaintenance.fragmentedIndexes')} icon={<AlertTriangle className="w-5 h-5 text-red-400" />}>
          {data?.fragmented_indexes?.length ? (
            <table className="w-full text-sm">
              <thead>
                <tr className="text-gray-500 dark:text-gray-400 border-b border-gray-700/50">
                  <th className="text-left py-2 px-2">{t('bdMaintenance.tableName')}</th>
                  <th className="text-left py-2 px-2">{t('bdMaintenance.indexName')}</th>
                  <th className="text-right py-2 px-2">%</th>
                  <th className="text-right py-2 px-2">{t('bdMaintenance.pages')}</th>
                </tr>
              </thead>
              <tbody>
                {data.fragmented_indexes.map((idx, i) => (
                  <tr key={i} className="border-b border-gray-700/30 text-gray-300">
                    <td className="py-2 px-2 font-mono text-xs">{idx.table_name}</td>
                    <td className="py-2 px-2 font-mono text-xs">{idx.index_name}</td>
                    <td className={clsx('py-2 px-2 text-right text-xs font-bold', FRAG_COLOR(idx.frag_pct))}>
                      {idx.frag_pct}%
                    </td>
                    <td className="py-2 px-2 text-right text-xs">{formatNumber(idx.page_count)}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          ) : (
            <p className="text-green-400 text-sm flex items-center gap-2">
              <CheckCircle className="w-4 h-4" />
              {t('bdMaintenance.noFragmentation')}
            </p>
          )}
        </Card>
      </div>

      {/* Last Health Check + Backup */}
      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <Card title={t('bdMaintenance.healthCheck')} icon={<Activity className="w-5 h-5 text-green-400" />}>
          {data?.last_health_check ? (
            <div className="space-y-2 text-sm text-gray-300">
              <InfoRow label={t('bdMaintenance.lastExecution')} value={formatDate(data.last_health_check.started_at)} />
              <InfoRow label={t('bdMaintenance.duration')} value={formatDuration(data.last_health_check.duration_seconds)} />
              <InfoRow label={t('bdMaintenance.status')}>
                <span className={clsx('font-medium', data.last_health_check.status === 'completed' ? 'text-green-400' : 'text-amber-400')}>
                  {data.last_health_check.status}
                </span>
              </InfoRow>
              {data.last_health_check.result_summary && (
                <div className="mt-2 p-2 bg-gray-800 rounded text-xs text-gray-500 dark:text-gray-400 whitespace-pre-wrap max-h-40 overflow-y-auto">
                  {data.last_health_check.result_summary}
                </div>
              )}
            </div>
          ) : (
            <p className="text-gray-600 dark:text-gray-300 text-sm">{t('bdMaintenance.noHealthCheck')}</p>
          )}
        </Card>

        {backup && (
          <Card title={t('bdMaintenance.backupDetails')} icon={<HardDrive className="w-5 h-5 text-cyan-400" />}>
            <div className="space-y-2 text-sm text-gray-300">
              <InfoRow label={t('bdMaintenance.lastFull')} value={formatDate(backup.last_full)} />
              <InfoRow label={t('bdMaintenance.backupSize')} value={`${backup.size_mb} MB`} />
              <InfoRow label={t('bdMaintenance.status')}>
                <span className={clsx('font-medium', backup.status === 'ok' ? 'text-green-400' : 'text-amber-400')}>
                  {backup.status === 'ok' ? 'OK' : 'WARNING (>25h)'}
                </span>
              </InfoRow>
            </div>
          </Card>
        )}
      </div>
    </div>
  )
}

// ═══════════════════════════════════════════════════════════════════════════
// TAB 2: SCHEDULES
// ═══════════════════════════════════════════════════════════════════════════

function SchedulesTab({ queryClient }: { queryClient: ReturnType<typeof useQueryClient> }) {
  const { t } = useTranslation()
  const [editingJob, setEditingJob] = useState<Schedule | null>(null)
  const [runningJob, setRunningJob] = useState<string | null>(null)

  const { data: schedules, isLoading } = useQuery<Schedule[]>({
    queryKey: ['bd-schedules'],
    queryFn: () => maintenanceBdApi.schedules(),
  })

  const updateMut = useMutation({
    mutationFn: ({ jobName, data }: { jobName: string; data: Record<string, unknown> }) =>
      maintenanceBdApi.updateSchedule(jobName, data),
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['bd-schedules'] })
      setEditingJob(null)
    },
  })

  const runJobMut = useMutation({
    mutationFn: (jobName: string) => {
      setRunningJob(jobName)
      return maintenanceBdApi.runJob(jobName)
    },
    onSettled: () => {
      setRunningJob(null)
      queryClient.invalidateQueries({ queryKey: ['bd-schedules'] })
      queryClient.invalidateQueries({ queryKey: ['bd-status'] })
    },
  })

  const toggleEnabled = useCallback((job: Schedule) => {
    updateMut.mutate({
      jobName: job.job_name,
      data: { enabled: job.is_enabled === 0 },
    })
  }, [updateMut])

  if (isLoading) {
    return <LoadingSpinner label={t('bdMaintenance.loadingSchedules')} />
  }

  return (
    <div className="space-y-4">
      <Card title={t('bdMaintenance.schedules.title')} icon={<Calendar className="w-5 h-5 text-[#c8a96e]" />}>
        {schedules?.length ? (
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="text-gray-500 dark:text-gray-400 border-b border-gray-700/50">
                  <th className="text-left py-2 px-2">{t('bdMaintenance.jobName')}</th>
                  <th className="text-left py-2 px-2">{t('bdMaintenance.schedules.schedule')}</th>
                  <th className="text-center py-2 px-2">{t('bdMaintenance.jobStatus')}</th>
                  <th className="text-left py-2 px-2">{t('bdMaintenance.lastRun')}</th>
                  <th className="text-left py-2 px-2">{t('bdMaintenance.schedules.lastResult')}</th>
                  <th className="text-center py-2 px-2">{t('bdMaintenance.schedules.actions')}</th>
                </tr>
              </thead>
              <tbody>
                {schedules.map((job) => (
                  <tr key={job.job_name} className="border-b border-gray-700/30 text-gray-300 hover:bg-gray-800/30">
                    <td className="py-2 px-2 font-mono text-xs">{job.job_name}</td>
                    <td className="py-2 px-2 text-xs">{job.schedule_description || job.start_time_formatted || '-'}</td>
                    <td className="py-2 px-2 text-center">
                      <button
                        onClick={() => toggleEnabled(job)}
                        className={clsx(
                          'inline-flex items-center gap-1 px-2 py-0.5 rounded text-xs font-medium transition-colors',
                          job.is_enabled
                            ? 'bg-green-500/20 text-green-400 hover:bg-green-500/30'
                            : 'bg-gray-700/50 text-gray-600 dark:text-gray-300 hover:bg-gray-700'
                        )}
                      >
                        {job.is_enabled ? <Play className="w-3 h-3" /> : <Pause className="w-3 h-3" />}
                        {job.is_enabled ? t('bdMaintenance.schedules.enabled') : t('bdMaintenance.schedules.disabled')}
                      </button>
                    </td>
                    <td className="py-2 px-2 text-xs">{formatDate(job.last_run)}</td>
                    <td className="py-2 px-2 text-xs">
                      <StatusBadge status={job.last_status_text} />
                    </td>
                    <td className="py-2 px-2 text-center">
                      <div className="flex items-center justify-center gap-1">
                        <button
                          onClick={() => runJobMut.mutate(job.job_name)}
                          disabled={runningJob === job.job_name}
                          className="p-1 rounded hover:bg-green-500/20 text-green-400 transition-colors disabled:opacity-50"
                          title={t('bdMaintenance.schedules.runNow')}
                        >
                          {runningJob === job.job_name
                            ? <RefreshCw className="w-4 h-4 animate-spin" />
                            : <Play className="w-4 h-4" />
                          }
                        </button>
                        <button
                          onClick={() => setEditingJob(job)}
                          className="p-1 rounded hover:bg-blue-500/20 text-blue-400 transition-colors"
                          title={t('bdMaintenance.schedules.editSchedule')}
                        >
                          <Settings className="w-4 h-4" />
                        </button>
                      </div>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        ) : (
          <p className="text-gray-600 dark:text-gray-300 text-sm">{t('bdMaintenance.noJobs')}</p>
        )}
      </Card>

      {/* Edit Schedule Modal */}
      {editingJob && (
        <ScheduleEditModal
          job={editingJob}
          onSave={(data) => updateMut.mutate({ jobName: editingJob.job_name, data })}
          onClose={() => setEditingJob(null)}
          saving={updateMut.isPending}
        />
      )}
    </div>
  )
}

// ── Schedule Edit Modal ──

function ScheduleEditModal({ job, onSave, onClose, saving }: {
  job: Schedule
  onSave: (data: Record<string, unknown>) => void
  onClose: () => void
  saving: boolean
}) {
  const { t } = useTranslation()
  const [hour, setHour] = useState(job.start_hour ?? 0)
  const [minute, setMinute] = useState(job.start_minute ?? 0)
  const [freqType, setFreqType] = useState(job.freq_type ?? 4)
  const [freqInterval, setFreqInterval] = useState(job.freq_interval ?? 1)
  const [enabled, setEnabled] = useState(Boolean(job.is_enabled))
  const [weekDays, setWeekDays] = useState<number[]>(() => {
    if (job.freq_type === 8 && job.freq_interval) {
      const days: number[] = []
      for (let i = 0; i < 7; i++) {
        if (job.freq_interval & (1 << i)) days.push(i)
      }
      return days
    }
    return [0]
  })

  const DAY_NAMES = [
    t('bdMaintenance.schedules.days.mon'),
    t('bdMaintenance.schedules.days.tue'),
    t('bdMaintenance.schedules.days.wed'),
    t('bdMaintenance.schedules.days.thu'),
    t('bdMaintenance.schedules.days.fri'),
    t('bdMaintenance.schedules.days.sat'),
    t('bdMaintenance.schedules.days.sun'),
  ]

  const toggleDay = (dayIdx: number) => {
    setWeekDays(prev =>
      prev.includes(dayIdx) ? prev.filter(d => d !== dayIdx) : [...prev, dayIdx]
    )
  }

  const handleSave = () => {
    const interval = freqType === 8
      ? weekDays.reduce((acc, d) => acc | (1 << d), 0)
      : freqInterval
    onSave({
      enabled,
      start_hour: hour,
      start_minute: minute,
      freq_type: freqType,
      freq_interval: interval,
    })
  }

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/60" onClick={onClose}>
      <div className="bg-[#16213e] border border-gray-700/50 rounded-lg p-6 w-full max-w-md space-y-4" onClick={e => e.stopPropagation()}>
        <div className="flex items-center justify-between">
          <h3 className="text-lg font-semibold text-white">{t('bdMaintenance.schedules.editSchedule')}</h3>
          <button onClick={onClose} className="text-gray-500 dark:text-gray-400 hover:text-white"><X className="w-5 h-5" /></button>
        </div>

        <div className="text-sm text-gray-500 dark:text-gray-400 font-mono">{job.job_name}</div>

        {/* Enabled toggle */}
        <div className="flex items-center justify-between">
          <span className="text-sm text-gray-300">{t('bdMaintenance.schedules.enabledLabel')}</span>
          <button
            onClick={() => setEnabled(!enabled)}
            className={clsx(
              'w-12 h-6 rounded-full transition-colors relative',
              enabled ? 'bg-green-500' : 'bg-gray-600'
            )}
          >
            <span className={clsx(
              'absolute top-0.5 w-5 h-5 bg-white rounded-full transition-transform',
              enabled ? 'translate-x-6' : 'translate-x-0.5'
            )} />
          </button>
        </div>

        {/* Hour/Minute */}
        <div className="grid grid-cols-2 gap-4">
          <div>
            <label className="block text-xs text-gray-500 dark:text-gray-400 mb-1">{t('bdMaintenance.schedules.hour')}</label>
            <select value={hour} onChange={e => setHour(Number(e.target.value))}
              className="w-full bg-gray-800 border border-gray-700 rounded px-3 py-2 text-sm text-white">
              {Array.from({ length: 24 }, (_, i) => (
                <option key={i} value={i}>{String(i).padStart(2, '0')}</option>
              ))}
            </select>
          </div>
          <div>
            <label className="block text-xs text-gray-500 dark:text-gray-400 mb-1">{t('bdMaintenance.schedules.minute')}</label>
            <select value={minute} onChange={e => setMinute(Number(e.target.value))}
              className="w-full bg-gray-800 border border-gray-700 rounded px-3 py-2 text-sm text-white">
              {Array.from({ length: 60 }, (_, i) => (
                <option key={i} value={i}>{String(i).padStart(2, '0')}</option>
              ))}
            </select>
          </div>
        </div>

        {/* Frequency */}
        <div>
          <label className="block text-xs text-gray-500 dark:text-gray-400 mb-1">{t('bdMaintenance.schedules.frequency')}</label>
          <select value={freqType} onChange={e => setFreqType(Number(e.target.value))}
            className="w-full bg-gray-800 border border-gray-700 rounded px-3 py-2 text-sm text-white">
            <option value={4}>{t('bdMaintenance.schedules.freqDaily')}</option>
            <option value={8}>{t('bdMaintenance.schedules.freqWeekly')}</option>
            <option value={16}>{t('bdMaintenance.schedules.freqMonthly')}</option>
          </select>
        </div>

        {/* Weekly Day Checkboxes */}
        {freqType === 8 && (
          <div>
            <label className="block text-xs text-gray-500 dark:text-gray-400 mb-2">{t('bdMaintenance.schedules.selectDays')}</label>
            <div className="flex flex-wrap gap-2">
              {DAY_NAMES.map((name, i) => (
                <button
                  key={i}
                  onClick={() => toggleDay(i)}
                  className={clsx(
                    'px-3 py-1 rounded text-xs font-medium transition-colors',
                    weekDays.includes(i)
                      ? 'bg-[#c8a96e] text-gray-900'
                      : 'bg-gray-700 text-gray-500 dark:text-gray-400 hover:bg-gray-600'
                  )}
                >
                  {name}
                </button>
              ))}
            </div>
          </div>
        )}

        {/* Monthly interval */}
        {freqType === 16 && (
          <div>
            <label className="block text-xs text-gray-500 dark:text-gray-400 mb-1">{t('bdMaintenance.schedules.dayOfMonth')}</label>
            <input
              type="number" min={1} max={28} value={freqInterval}
              onChange={e => setFreqInterval(Number(e.target.value))}
              className="w-full bg-gray-800 border border-gray-700 rounded px-3 py-2 text-sm text-white"
            />
          </div>
        )}

        {/* Buttons */}
        <div className="flex justify-end gap-3 pt-2">
          <button onClick={onClose} className="px-4 py-2 rounded text-sm text-gray-500 dark:text-gray-400 hover:text-white transition-colors">
            {t('bdMaintenance.schedules.cancel')}
          </button>
          <button
            onClick={handleSave}
            disabled={saving}
            className="px-4 py-2 rounded text-sm font-medium bg-[#c8a96e] text-gray-900 hover:bg-[#d4b87a] transition-colors disabled:opacity-50"
          >
            {saving ? t('bdMaintenance.running') : t('bdMaintenance.schedules.save')}
          </button>
        </div>
      </div>
    </div>
  )
}

// ═══════════════════════════════════════════════════════════════════════════
// TAB 3: REPORTS HISTORY
// ═══════════════════════════════════════════════════════════════════════════

function ReportsTab() {
  const { t } = useTranslation()
  const [page, setPage] = useState(1)
  const [operationType, setOperationType] = useState('')
  const [expandedId, setExpandedId] = useState<number | null>(null)

  const { data, isLoading } = useQuery<ReportsResponse>({
    queryKey: ['bd-reports', page, operationType],
    queryFn: () => maintenanceBdApi.reports(page, 20, operationType || undefined),
  })

  const { data: expandedReport } = useQuery<MaintenanceReport>({
    queryKey: ['bd-report-detail', expandedId],
    queryFn: () => maintenanceBdApi.reportDetail(expandedId!),
    enabled: expandedId != null,
  })

  const totalPages = data ? Math.ceil(data.total / data.page_size) : 0

  if (isLoading) {
    return <LoadingSpinner label={t('bdMaintenance.loadingReports')} />
  }

  return (
    <div className="space-y-4">
      {/* Filter */}
      <div className="flex items-center gap-4">
        <div>
          <label className="block text-xs text-gray-500 dark:text-gray-400 mb-1">{t('bdMaintenance.reports.filterType')}</label>
          <select
            value={operationType}
            onChange={e => { setOperationType(e.target.value); setPage(1) }}
            className="bg-gray-800 border border-gray-700 rounded px-3 py-2 text-sm text-white"
          >
            <option value="">{t('bdMaintenance.reports.allTypes')}</option>
            {OPERATION_TYPES.filter(Boolean).map(op => (
              <option key={op} value={op}>{t(`bdMaintenance.reports.type_${op}`, op)}</option>
            ))}
          </select>
        </div>
        <div className="text-sm text-gray-500 dark:text-gray-400 self-end pb-2">
          {data?.total ?? 0} {t('bdMaintenance.reports.totalRecords')}
        </div>
      </div>

      {/* Table */}
      <Card title={t('bdMaintenance.reports.title')} icon={<FileText className="w-5 h-5 text-[#c8a96e]" />}>
        {data?.items?.length ? (
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="text-gray-500 dark:text-gray-400 border-b border-gray-700/50">
                  <th className="w-6" />
                  <th className="text-left py-2 px-2">{t('bdMaintenance.reports.operationType')}</th>
                  <th className="text-left py-2 px-2">{t('bdMaintenance.reports.startDate')}</th>
                  <th className="text-right py-2 px-2">{t('bdMaintenance.duration')}</th>
                  <th className="text-right py-2 px-2">{t('bdMaintenance.reports.tablesAffected')}</th>
                  <th className="text-right py-2 px-2">{t('bdMaintenance.reports.errorsFound')}</th>
                  <th className="text-left py-2 px-2">{t('bdMaintenance.reports.executedBy')}</th>
                </tr>
              </thead>
              <tbody>
                {data.items.map(report => (
                  <ReportRow
                    key={report.id}
                    report={report}
                    isExpanded={expandedId === report.id}
                    expandedReport={expandedId === report.id ? expandedReport : undefined}
                    onToggle={() => setExpandedId(expandedId === report.id ? null : report.id)}
                  />
                ))}
              </tbody>
            </table>
          </div>
        ) : (
          <p className="text-gray-600 dark:text-gray-300 text-sm">{t('bdMaintenance.noData')}</p>
        )}

        {/* Pagination */}
        {totalPages > 1 && (
          <div className="flex items-center justify-center gap-2 mt-4 pt-4 border-t border-gray-700/50">
            <button
              onClick={() => setPage(p => Math.max(1, p - 1))}
              disabled={page <= 1}
              className="px-3 py-1 rounded text-sm bg-gray-800 text-gray-300 hover:bg-gray-700 disabled:opacity-40"
            >
              {t('bdMaintenance.reports.prev')}
            </button>
            <span className="text-sm text-gray-500 dark:text-gray-400">
              {page} / {totalPages}
            </span>
            <button
              onClick={() => setPage(p => Math.min(totalPages, p + 1))}
              disabled={page >= totalPages}
              className="px-3 py-1 rounded text-sm bg-gray-800 text-gray-300 hover:bg-gray-700 disabled:opacity-40"
            >
              {t('bdMaintenance.reports.next')}
            </button>
          </div>
        )}
      </Card>
    </div>
  )
}

function ReportRow({ report, isExpanded, expandedReport, onToggle }: {
  report: MaintenanceReport
  isExpanded: boolean
  expandedReport?: MaintenanceReport
  onToggle: () => void
}) {
  const { t } = useTranslation()
  return (
    <>
      <tr
        className="border-b border-gray-700/30 text-gray-300 hover:bg-gray-800/30 cursor-pointer"
        onClick={onToggle}
      >
        <td className="py-2 px-1">
          {isExpanded ? <ChevronDown className="w-4 h-4 text-gray-500 dark:text-gray-400" /> : <ChevronRight className="w-4 h-4 text-gray-500 dark:text-gray-400" />}
        </td>
        <td className="py-2 px-2">
          <OperationTypeBadge type={report.operation_type} />
        </td>
        <td className="py-2 px-2 text-xs">{formatDate(report.started_at)}</td>
        <td className="py-2 px-2 text-right text-xs">{formatDuration(report.duration_seconds)}</td>
        <td className="py-2 px-2 text-right text-xs">{report.tables_affected ?? '-'}</td>
        <td className={clsx('py-2 px-2 text-right text-xs font-medium', (report.errors_found ?? 0) > 0 ? 'text-red-400' : 'text-gray-500 dark:text-gray-400')}>
          {report.errors_found ?? 0}
        </td>
        <td className="py-2 px-2 text-xs text-gray-500 dark:text-gray-400">{report.executed_by ?? 'system'}</td>
      </tr>
      {isExpanded && (
        <tr>
          <td colSpan={7} className="px-4 py-3 bg-gray-800/20">
            <div className="space-y-3">
              {/* Notes */}
              {(expandedReport?.notes || report.notes) && (
                <div>
                  <span className="text-xs text-gray-500 dark:text-gray-400 font-medium">{t('bdMaintenance.reports.notes')}:</span>
                  <div className="mt-1 p-3 bg-gray-800 rounded text-xs text-gray-300 whitespace-pre-wrap max-h-48 overflow-y-auto">
                    {expandedReport?.notes || report.notes}
                  </div>
                </div>
              )}
              {/* Related alerts */}
              {expandedReport?.related_alerts && expandedReport.related_alerts.length > 0 && (
                <div>
                  <span className="text-xs text-gray-500 dark:text-gray-400 font-medium">
                    {t('bdMaintenance.reports.relatedAlerts')} ({expandedReport.related_alerts.length}):
                  </span>
                  <div className="mt-1 space-y-1">
                    {expandedReport.related_alerts.map(alert => (
                      <div key={alert.id} className="flex items-center gap-2 p-2 bg-gray-800 rounded text-xs">
                        <SeverityBadge severity={alert.severity} />
                        <span className="text-gray-300">{alert.message}</span>
                      </div>
                    ))}
                  </div>
                </div>
              )}
            </div>
          </td>
        </tr>
      )}
    </>
  )
}

// ═══════════════════════════════════════════════════════════════════════════
// TAB 4: ALERTS
// ═══════════════════════════════════════════════════════════════════════════

function AlertsTab({ queryClient }: { queryClient: ReturnType<typeof useQueryClient> }) {
  const { t } = useTranslation()
  const [activeOnly, setActiveOnly] = useState(true)

  const { data: alerts, isLoading } = useQuery<Alert[]>({
    queryKey: ['bd-alerts', activeOnly],
    queryFn: () => maintenanceBdApi.alerts(activeOnly),
  })

  const acknowledgeMut = useMutation({
    mutationFn: (id: number) => maintenanceBdApi.acknowledgeAlert(id),
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['bd-alerts'] })
    },
  })

  if (isLoading) {
    return <LoadingSpinner label={t('bdMaintenance.loadingAlerts')} />
  }

  return (
    <div className="space-y-4">
      {/* Filter */}
      <div className="flex items-center gap-4">
        <div className="flex items-center gap-2">
          <button
            onClick={() => setActiveOnly(true)}
            className={clsx(
              'px-3 py-1.5 rounded text-sm font-medium transition-colors',
              activeOnly ? 'bg-[#c8a96e] text-gray-900' : 'bg-gray-800 text-gray-500 dark:text-gray-400 hover:bg-gray-700'
            )}
          >
            {t('bdMaintenance.alerts.activeOnly')}
          </button>
          <button
            onClick={() => setActiveOnly(false)}
            className={clsx(
              'px-3 py-1.5 rounded text-sm font-medium transition-colors',
              !activeOnly ? 'bg-[#c8a96e] text-gray-900' : 'bg-gray-800 text-gray-500 dark:text-gray-400 hover:bg-gray-700'
            )}
          >
            {t('bdMaintenance.alerts.showAll')}
          </button>
        </div>
        <span className="text-sm text-gray-500 dark:text-gray-400">{alerts?.length ?? 0} {t('bdMaintenance.alerts.total')}</span>
      </div>

      <Card title={t('bdMaintenance.alerts.title')} icon={<AlertTriangle className="w-5 h-5 text-amber-400" />}>
        {alerts?.length ? (
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="text-gray-500 dark:text-gray-400 border-b border-gray-700/50">
                  <th className="text-left py-2 px-2">{t('bdMaintenance.alerts.type')}</th>
                  <th className="text-center py-2 px-2">{t('bdMaintenance.alerts.severity')}</th>
                  <th className="text-left py-2 px-2">{t('bdMaintenance.alerts.message')}</th>
                  <th className="text-left py-2 px-2">{t('bdMaintenance.alerts.detected')}</th>
                  <th className="text-center py-2 px-2">{t('bdMaintenance.jobStatus')}</th>
                  <th className="text-center py-2 px-2">{t('bdMaintenance.schedules.actions')}</th>
                </tr>
              </thead>
              <tbody>
                {alerts.map(alert => (
                  <tr key={alert.id} className="border-b border-gray-700/30 text-gray-300 hover:bg-gray-800/30">
                    <td className="py-2 px-2">
                      <AlertTypeBadge type={alert.alert_type} />
                    </td>
                    <td className="py-2 px-2 text-center">
                      <SeverityBadge severity={alert.severity} />
                    </td>
                    <td className="py-2 px-2 text-xs max-w-sm truncate" title={alert.message}>{alert.message}</td>
                    <td className="py-2 px-2 text-xs" title={formatDate(alert.detected_at)}>
                      {formatRelativeDate(alert.detected_at)}
                    </td>
                    <td className="py-2 px-2 text-center">
                      <span className={clsx(
                        'px-2 py-0.5 rounded text-xs font-medium',
                        alert.is_active
                          ? 'bg-red-500/20 text-red-400'
                          : alert.acknowledged_at
                            ? 'bg-blue-500/20 text-blue-400'
                            : 'bg-green-500/20 text-green-400'
                      )}>
                        {alert.is_active
                          ? t('bdMaintenance.alerts.statusActive')
                          : alert.acknowledged_at
                            ? t('bdMaintenance.alerts.statusAcknowledged')
                            : t('bdMaintenance.alerts.statusResolved')
                        }
                      </span>
                    </td>
                    <td className="py-2 px-2 text-center">
                      {alert.is_active && (
                        <button
                          onClick={() => acknowledgeMut.mutate(alert.id)}
                          className="inline-flex items-center gap-1 px-2 py-1 rounded text-xs bg-blue-500/20 text-blue-400 hover:bg-blue-500/30 transition-colors"
                        >
                          <Eye className="w-3 h-3" />
                          {t('bdMaintenance.alerts.acknowledge')}
                        </button>
                      )}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        ) : (
          <p className="text-green-400 text-sm flex items-center gap-2">
            <CheckCircle className="w-4 h-4" />
            {t('bdMaintenance.alerts.noAlerts')}
          </p>
        )}
      </Card>
    </div>
  )
}

// ═══════════════════════════════════════════════════════════════════════════
// TAB 5: AI SUMMARY
// ═══════════════════════════════════════════════════════════════════════════

function SummaryTab() {
  const { t } = useTranslation()

  const { data, isLoading } = useQuery<MaintenanceSummary>({
    queryKey: ['bd-maintenance-summary'],
    queryFn: () => maintenanceBdApi.summary(),
  })

  if (isLoading) {
    return <LoadingSpinner label={t('bdMaintenance.loadingSummary')} />
  }

  return (
    <div className="space-y-6">
      {/* Operations last 30 days */}
      <Card title={t('bdMaintenance.summary.operationsTitle')} icon={<BarChart3 className="w-5 h-5 text-blue-400" />}>
        {data?.operations_last_30d?.length ? (
          <table className="w-full text-sm">
            <thead>
              <tr className="text-gray-500 dark:text-gray-400 border-b border-gray-700/50">
                <th className="text-left py-2 px-2">{t('bdMaintenance.reports.operationType')}</th>
                <th className="text-right py-2 px-2">{t('bdMaintenance.summary.count')}</th>
                <th className="text-right py-2 px-2">{t('bdMaintenance.summary.avgDuration')}</th>
              </tr>
            </thead>
            <tbody>
              {data.operations_last_30d.map((op, i) => (
                <tr key={i} className="border-b border-gray-700/30 text-gray-300">
                  <td className="py-2 px-2"><OperationTypeBadge type={op.operation_type} /></td>
                  <td className="py-2 px-2 text-right">{op.count}</td>
                  <td className="py-2 px-2 text-right text-xs">{formatDuration(op.avg_duration)}</td>
                </tr>
              ))}
            </tbody>
          </table>
        ) : (
          <p className="text-gray-600 dark:text-gray-300 text-sm">{t('bdMaintenance.noData')}</p>
        )}
      </Card>

      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
        {/* Active Alerts */}
        <Card title={t('bdMaintenance.summary.activeAlertsTitle')} icon={<AlertTriangle className="w-5 h-5 text-amber-400" />}>
          {data?.active_alerts?.length ? (
            <div className="space-y-2">
              {data.active_alerts.map(alert => (
                <div key={alert.id} className="flex items-start gap-2 p-2 bg-gray-800 rounded">
                  <SeverityBadge severity={alert.severity} />
                  <div className="flex-1">
                    <AlertTypeBadge type={alert.alert_type} />
                    <p className="text-xs text-gray-300 mt-1">{alert.message}</p>
                  </div>
                  <span className="text-xs text-gray-600 dark:text-gray-300">{formatRelativeDate(alert.detected_at)}</span>
                </div>
              ))}
            </div>
          ) : (
            <p className="text-green-400 text-sm flex items-center gap-2">
              <CheckCircle className="w-4 h-4" />
              {t('bdMaintenance.alerts.noAlerts')}
            </p>
          )}
        </Card>

        {/* Fragmented Indexes Count + AI Link */}
        <Card title={t('bdMaintenance.summary.systemHealth')} icon={<Shield className="w-5 h-5 text-green-400" />}>
          <div className="space-y-4">
            <div className="flex items-center justify-between p-3 bg-gray-800 rounded">
              <span className="text-sm text-gray-300">{t('bdMaintenance.summary.fragmentedCount')}</span>
              <span className={clsx(
                'text-xl font-bold',
                (data?.fragmented_indexes_count ?? 0) > 5 ? 'text-amber-400' : 'text-green-400'
              )}>
                {data?.fragmented_indexes_count ?? 0}
              </span>
            </div>

            <a
              href="/ai/chat"
              className="flex items-center justify-center gap-2 w-full px-4 py-3 rounded bg-[#c8a96e]/20 text-[#c8a96e] hover:bg-[#c8a96e]/30 transition-colors text-sm font-medium"
            >
              <Shield className="w-4 h-4" />
              {t('bdMaintenance.summary.sendToAi')}
            </a>
          </div>
        </Card>
      </div>

      {/* Last Monthly Report */}
      {data?.last_monthly_report && (
        <Card title={t('bdMaintenance.summary.lastMonthlyTitle')} icon={<FileText className="w-5 h-5 text-[#c8a96e]" />}>
          <div className="space-y-2">
            <div className="text-xs text-gray-500 dark:text-gray-400">
              {t('bdMaintenance.summary.generatedAt')}: {formatDate(data.last_monthly_report.completed_at)}
            </div>
            <div className="p-3 bg-gray-800 rounded text-xs text-gray-300 whitespace-pre-wrap max-h-64 overflow-y-auto">
              {data.last_monthly_report.notes}
            </div>
          </div>
        </Card>
      )}
    </div>
  )
}

// ═══════════════════════════════════════════════════════════════════════════
// SHARED COMPONENTS
// ═══════════════════════════════════════════════════════════════════════════

function Card({ title, icon, children }: { title: string; icon: React.ReactNode; children: React.ReactNode }) {
  return (
    <section className="bg-[#16213e] rounded-lg border border-gray-700/50 p-4">
      <h2 className="text-lg font-semibold text-white mb-3 flex items-center gap-2">
        {icon}
        {title}
      </h2>
      {children}
    </section>
  )
}

function KpiCard({ icon, label, value, className = '' }: {
  icon: React.ReactNode; label: string; value: string; className?: string
}) {
  return (
    <div className={clsx(
      'bg-[#16213e] rounded-lg border border-gray-700/50 p-4 flex flex-col items-center gap-2',
      className
    )}>
      {icon}
      <span className="text-2xl font-bold text-white">{value}</span>
      <span className="text-xs text-gray-500 dark:text-gray-400">{label}</span>
    </div>
  )
}

function StatusBadge({ status }: { status: string }) {
  const normalized = status?.toLowerCase() ?? ''
  const isSuccess = normalized.includes('success') || normalized.includes('succeeded') || normalized === 'completed'
  const isFailed = normalized.includes('fail') || normalized.includes('error')
  return (
    <span className={clsx(
      'inline-flex items-center gap-1 px-2 py-0.5 rounded text-xs font-medium',
      isSuccess ? 'bg-green-500/20 text-green-400'
        : isFailed ? 'bg-red-500/20 text-red-400'
        : 'bg-gray-700/50 text-gray-500 dark:text-gray-400'
    )}>
      {isSuccess && <CheckCircle className="w-3 h-3" />}
      {isFailed && <X className="w-3 h-3" />}
      {status || '-'}
    </span>
  )
}

function SeverityBadge({ severity }: { severity: string }) {
  return (
    <span className={clsx(
      'px-2 py-0.5 rounded text-xs font-medium border',
      SEVERITY_COLORS[severity] ?? 'bg-gray-700/50 text-gray-500 dark:text-gray-400 border-gray-600'
    )}>
      {severity}
    </span>
  )
}

function AlertTypeBadge({ type }: { type: string }) {
  return (
    <span className={clsx(
      'px-2 py-0.5 rounded text-xs font-medium',
      ALERT_TYPE_COLORS[type] ?? 'bg-gray-700/50 text-gray-500 dark:text-gray-400'
    )}>
      {type}
    </span>
  )
}

function OperationTypeBadge({ type }: { type: string }) {
  const colors: Record<string, string> = {
    health_check: 'bg-green-500/20 text-green-400',
    index_rebuild: 'bg-purple-500/20 text-purple-400',
    statistics: 'bg-blue-500/20 text-blue-400',
    monthly_report: 'bg-[#c8a96e]/20 text-[#c8a96e]',
    alert_check: 'bg-amber-500/20 text-amber-400',
    growth_projection: 'bg-cyan-500/20 text-cyan-400',
    backup: 'bg-teal-500/20 text-teal-400',
  }
  return (
    <span className={clsx('px-2 py-0.5 rounded text-xs font-medium', colors[type] ?? 'bg-gray-700/50 text-gray-500 dark:text-gray-400')}>
      {type}
    </span>
  )
}

function ActionButton({ onClick, icon, label, variant = 'default', disabled = false }: {
  onClick: () => void; icon: React.ReactNode; label: string; variant?: 'default' | 'green' | 'amber' | 'blue'; disabled?: boolean
}) {
  const colors = {
    default: 'bg-gray-800 hover:bg-gray-700 text-gray-300',
    green: 'bg-green-600/20 hover:bg-green-600/30 text-green-400',
    amber: 'bg-amber-600/20 hover:bg-amber-600/30 text-amber-400',
    blue: 'bg-blue-600/20 hover:bg-blue-600/30 text-blue-400',
  }
  return (
    <button
      onClick={onClick}
      disabled={disabled}
      className={clsx(
        'flex items-center gap-2 px-3 py-2 rounded text-sm transition-colors disabled:opacity-50 disabled:cursor-not-allowed',
        colors[variant]
      )}
    >
      {icon}
      {label}
    </button>
  )
}

function InfoRow({ label, value, children }: { label: string; value?: string; children?: React.ReactNode }) {
  return (
    <div className="flex justify-between">
      <span className="text-gray-500 dark:text-gray-400">{label}:</span>
      {children ?? <span>{value}</span>}
    </div>
  )
}

function LoadingSpinner({ label }: { label: string }) {
  return (
    <div className="flex items-center justify-center h-48 text-gray-500 dark:text-gray-400">
      <RefreshCw className="w-5 h-5 animate-spin mr-2" />
      {label}
    </div>
  )
}
