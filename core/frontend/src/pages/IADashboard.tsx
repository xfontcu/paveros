/**
 * IADashboard.tsx — PaverBD
 * Vista unificada del estado del layer IA.
 * Auto-refresh cada 30s. Acciones aprobar/rechazar proposals con confirm dialog.
 * Requiere nivel de seguridad 3 (supervisor). Aprobar/rechazar requiere nivel 5.
 */
import { useState, useEffect, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import {
  Brain, Database, AlertTriangle, ShieldAlert, FileCheck, Zap,
  RefreshCw, CheckCircle, XCircle, Clock, Activity, Server,
  ChevronDown, ChevronRight, Cpu, Eye, AlertCircle,
} from 'lucide-react'
import { clsx } from 'clsx'
import api from '../services/api'
import { StatsCard, Modal } from '../components/ui'
import { useAuth } from '../contexts/AuthContext'

// ── Types ──────────────────────────────────────────────────────────────────

interface EmbeddingQueueCounts {
  pending?: number
  processing?: number
  done?: number
  failed?: number
  [key: string]: number | undefined
}

interface PredictionModelStat {
  total: number
  pending: number
  done: number
  failed: number
}

interface PredictionsCounts {
  [model: string]: PredictionModelStat
}

interface AnomalyCounts {
  [severity: string]: {
    [verdict: string]: number
  }
}

interface ZeroTypingCounts {
  [severity: string]: {
    [status: string]: number
  }
}

interface DashboardSummary {
  embedding_queue: EmbeddingQueueCounts
  predictions: PredictionsCounts
  anomalies: AnomalyCounts
  zero_typing_violations: ZeroTypingCounts
  gdpr_proposals: { [status: string]: number }
  index_proposals: { [status: string]: number }
  concilio_reviews: { [verdict: string]: number }
}

interface EmbeddingQueueEntry {
  id: number
  entity_type: string
  entity_id: string
  status: string
  created_at: string
  processed_at: string | null
  error_message: string | null
  retry_count: number
}

interface AnomalyEntry {
  id: number
  anomaly_type: string
  severity: string
  verdict: string
  detected_at: string
  description: string | null
  table_name: string | null
  record_id: string | null
  ai_model: string | null
  score: number | null
}

interface IndexProposal {
  id: number
  table_schema: string
  table_name: string
  column_names: string
  index_type: string
  estimated_gain_pct: number | null
  approval_status: string
  created_at: string
  rationale: string | null
}

interface GdprProposal {
  id: number
  table_schema: string
  table_name: string
  column_name: string
  action: string
  rows_affected: number | null
  approval_status: string
  created_at: string
  rationale: string | null
  legal_basis: string | null
}

interface ConcilioReview {
  id: number
  request_type: string
  entity_type: string
  entity_id: string | null
  aggregate_verdict: string | null
  score: number | null
  quorum_reached: boolean | null
  created_at: string
  resolved_at: string | null
  summary: string | null
}

interface ProposalsData {
  index_proposals: IndexProposal[]
  gdpr_proposals: GdprProposal[]
  concilio_reviews: ConcilioReview[]
}

type ProposalType = 'index_create' | 'gdpr' | 'concilio'

interface ConfirmAction {
  type: ProposalType
  id: number
  action: 'approve' | 'reject'
  label: string
}

// ── Helpers ────────────────────────────────────────────────────────────────

function sumCounts(obj: Record<string, number | undefined>): number {
  return Object.values(obj).reduce<number>((acc, v) => acc + (v ?? 0), 0)
}

function sumNested(obj: Record<string, Record<string, number>>): number {
  return Object.values(obj).reduce<number>((acc, inner) => {
    return acc + Object.values(inner).reduce<number>((a, v) => a + v, 0)
  }, 0)
}

function fmtDate(d: string | null | undefined): string {
  if (!d) return '-'
  try {
    return new Date(d).toLocaleString('es-ES', {
      day: '2-digit', month: '2-digit', year: 'numeric',
      hour: '2-digit', minute: '2-digit',
    })
  } catch { return d }
}

function fmtRelative(d: string | null | undefined): string {
  if (!d) return '-'
  try {
    const diff = Date.now() - new Date(d).getTime()
    const mins = Math.floor(diff / 60000)
    if (mins < 1) return 'ahora'
    if (mins < 60) return `hace ${mins}m`
    const hours = Math.floor(mins / 60)
    if (hours < 24) return `hace ${hours}h`
    return `hace ${Math.floor(hours / 24)}d`
  } catch { return d }
}

const STATUS_COLORS: Record<string, string> = {
  pending:    'bg-yellow-100 text-yellow-800 border-yellow-300',
  processing: 'bg-blue-100 text-blue-800 border-blue-300',
  done:       'bg-green-100 text-green-800 border-green-300',
  failed:     'bg-red-100 text-red-800 border-red-300',
  approved:   'bg-green-100 text-green-800 border-green-300',
  rejected:   'bg-red-100 text-red-800 border-red-300',
}

const SEVERITY_COLORS: Record<string, string> = {
  critical: 'bg-red-100 text-red-700 border-red-300',
  high:     'bg-orange-100 text-orange-700 border-orange-300',
  medium:   'bg-yellow-100 text-yellow-700 border-yellow-300',
  low:      'bg-green-100 text-green-700 border-green-300',
}

function StatusBadge({ status }: { status: string }) {
  return (
    <span className={clsx(
      'inline-flex items-center px-2 py-0.5 rounded-full text-xs font-semibold border',
      STATUS_COLORS[status] ?? 'bg-gray-100 text-gray-700 border-gray-300',
    )}>
      {status}
    </span>
  )
}

function SeverityBadge({ severity }: { severity: string }) {
  return (
    <span className={clsx(
      'inline-flex items-center px-2 py-0.5 rounded-full text-xs font-semibold border',
      SEVERITY_COLORS[severity] ?? 'bg-gray-100 text-gray-700 border-gray-300',
    )}>
      {severity}
    </span>
  )
}

// ── Worker Status Card ────────────────────────────────────────────────────

interface WorkerDef {
  id: number
  name: string
  label: string
  description: string
  active: boolean
}

const WORKERS: WorkerDef[] = [
  { id: 9,  name: 'embedding_worker',    label: 'Worker 9 — Embedding',    description: 'Procesa ai.embedding_queue via Ollama', active: true },
  { id: 10, name: 'predictions_worker',  label: 'Worker 10 — Predictions',  description: 'Genera predicciones por 5 modelos', active: true },
  { id: 11, name: 'concilio_worker',     label: 'Worker 11 — Concilio',     description: 'Revisa requests con 9 expertos IA', active: true },
  { id: 12, name: 'audit_anomaly_worker',label: 'Worker 12 — Anomalías',    description: 'Detecta anomalías en ai.audit_anomalies', active: true },
]

function WorkerCard({ worker }: { worker: WorkerDef }) {
  return (
    <div className="flex items-center gap-3 p-3 bg-white rounded-lg border border-gray-200 hover:border-blue-300 transition-colors">
      <div className={clsx(
        'w-2.5 h-2.5 rounded-full flex-shrink-0',
        worker.active ? 'bg-green-500 animate-pulse' : 'bg-gray-400',
      )} />
      <div className="flex-1 min-w-0">
        <p className="text-sm font-semibold text-gray-900 truncate">{worker.label}</p>
        <p className="text-xs text-gray-600 dark:text-gray-300 truncate">{worker.description}</p>
      </div>
      <span className={clsx(
        'text-xs px-2 py-0.5 rounded-full font-medium',
        worker.active ? 'bg-green-100 text-green-700' : 'bg-gray-100 text-gray-600 dark:text-gray-300',
      )}>
        {worker.active ? 'activo' : 'inactivo'}
      </span>
    </div>
  )
}

// ── Section: Collapsible ──────────────────────────────────────────────────

function Section({
  title, icon: Icon, count, color, children, defaultOpen = true,
}: {
  title: string
  icon: typeof Brain
  count?: number
  color: string
  children: React.ReactNode
  defaultOpen?: boolean
}) {
  const [open, setOpen] = useState(defaultOpen)
  return (
    <div className="bg-white rounded-xl shadow-sm border border-gray-100 overflow-hidden">
      <button
        onClick={() => setOpen(!open)}
        className={clsx('w-full flex items-center gap-3 px-5 py-4 text-left', color)}
      >
        <Icon size={18} className="text-white flex-shrink-0" />
        <span className="font-semibold text-white flex-1">{title}</span>
        {count != null && (
          <span className="text-xs bg-white/30 text-white px-2 py-0.5 rounded-full font-bold mr-2">
            {count}
          </span>
        )}
        {open ? <ChevronDown size={16} className="text-white" /> : <ChevronRight size={16} className="text-white" />}
      </button>
      {open && <div className="p-4">{children}</div>}
    </div>
  )
}

// ── Main Component ────────────────────────────────────────────────────────

export default function IADashboard() {
  const { t } = useTranslation()
  const { user } = useAuth()
  const canApprove = (user?.security_level ?? 0) >= 5

  const [summary, setSummary] = useState<DashboardSummary | null>(null)
  const [embQueue, setEmbQueue] = useState<EmbeddingQueueEntry[]>([])
  const [anomalies, setAnomalies] = useState<AnomalyEntry[]>([])
  const [proposals, setProposals] = useState<ProposalsData | null>(null)
  const [loading, setLoading] = useState(true)
  const [refreshing, setRefreshing] = useState(false)
  const [lastRefresh, setLastRefresh] = useState<Date | null>(null)
  const [error, setError] = useState<string | null>(null)

  // Confirm dialog state
  const [confirmAction, setConfirmAction] = useState<ConfirmAction | null>(null)
  const [confirmReason, setConfirmReason] = useState('')
  const [actionLoading, setActionLoading] = useState(false)

  const fetchAll = useCallback(async (silent = false) => {
    if (!silent) setLoading(true)
    else setRefreshing(true)
    setError(null)

    try {
      const [sumRes, queueRes, anomRes, propRes] = await Promise.allSettled([
        api.get('/ai/dashboard/summary'),
        api.get('/ai/dashboard/embedding-queue'),
        api.get('/ai/dashboard/anomalies'),
        api.get('/ai/dashboard/proposals'),
      ])

      if (sumRes.status === 'fulfilled') setSummary(sumRes.value.data)
      if (queueRes.status === 'fulfilled') setEmbQueue(queueRes.value.data?.items ?? [])
      if (anomRes.status === 'fulfilled') setAnomalies(anomRes.value.data?.items ?? [])
      if (propRes.status === 'fulfilled') setProposals(propRes.value.data)

      setLastRefresh(new Date())
    } catch (e: unknown) {
      const msg = (e as { message?: string })?.message ?? 'Error de red'
      setError(msg)
    } finally {
      setLoading(false)
      setRefreshing(false)
    }
  }, [])

  // Initial load
  useEffect(() => {
    fetchAll(false)
  }, [fetchAll])

  // Auto-refresh every 30s
  useEffect(() => {
    const interval = setInterval(() => fetchAll(true), 30000)
    return () => clearInterval(interval)
  }, [fetchAll])

  // Approve / reject handler
  const handleProposalAction = async () => {
    if (!confirmAction) return
    setActionLoading(true)
    try {
      await api.post(
        `/ai/dashboard/proposals/${confirmAction.type}/${confirmAction.id}/${confirmAction.action}`,
        { reason: confirmReason || null },
      )
      setConfirmAction(null)
      setConfirmReason('')
      await fetchAll(true)
    } catch (e: unknown) {
      const msg = (e as { response?: { data?: { detail?: string }; message?: string }; message?: string })
        ?.response?.data?.detail ?? (e as { message?: string })?.message ?? 'Error al procesar acción'
      setError(msg)
    } finally {
      setActionLoading(false)
    }
  }

  // ── Computed counts ──────────────────────────────────────────────────────

  const embTotal = summary ? sumCounts(summary.embedding_queue as Record<string, number | undefined>) : 0
  const embDone = summary?.embedding_queue?.done ?? 0
  const predPending = summary
    ? Object.values(summary.predictions).reduce((acc, m) => acc + (m?.pending ?? 0), 0)
    : 0
  const anomCritical = summary?.anomalies?.critical
    ? Object.values(summary.anomalies.critical).reduce((a, v) => a + v, 0)
    : 0
  const ztTotal = summary ? sumNested(summary.zero_typing_violations as Record<string, Record<string, number>>) : 0
  const gdprPending = summary?.gdpr_proposals?.pending ?? 0
  const indexPending = summary?.index_proposals?.pending ?? 0

  if (loading) {
    return (
      <div className="flex items-center justify-center h-64">
        <div className="text-center">
          <div className="animate-spin h-10 w-10 border-4 border-blue-500 border-t-transparent rounded-full mx-auto mb-3" />
          <p className="text-sm text-gray-600 dark:text-gray-300">{t('iaDashboard.loading', 'Cargando estado IA...')}</p>
        </div>
      </div>
    )
  }

  return (
    <div className="space-y-6 p-4 sm:p-6">
      {/* Header */}
      <div className="flex items-center justify-between flex-wrap gap-3">
        <div>
          <h1 className="text-2xl font-bold text-gray-900 flex items-center gap-2">
            <Brain size={24} className="text-purple-600" />
            {t('iaDashboard.title', 'Dashboard IA')}
          </h1>
          <p className="text-sm text-gray-600 dark:text-gray-300 mt-0.5">
            {t('iaDashboard.subtitle', 'Estado unificado del layer de inteligencia artificial')}
          </p>
        </div>
        <div className="flex items-center gap-3">
          {lastRefresh && (
            <span className="text-xs text-gray-500 dark:text-gray-400">
              {t('iaDashboard.lastRefresh', 'Actualizado')}: {fmtRelative(lastRefresh.toISOString())}
            </span>
          )}
          <button
            onClick={() => fetchAll(true)}
            disabled={refreshing}
            className="flex items-center gap-1.5 px-3 py-1.5 text-sm bg-white border border-gray-300 rounded-lg hover:bg-gray-50 transition-colors disabled:opacity-50"
          >
            <RefreshCw size={14} className={refreshing ? 'animate-spin' : ''} />
            {t('iaDashboard.refresh', 'Actualizar')}
          </button>
        </div>
      </div>

      {error && (
        <div className="flex items-center gap-2 px-4 py-3 bg-red-50 border border-red-200 rounded-lg text-sm text-red-700">
          <AlertCircle size={16} />
          {error}
        </div>
      )}

      {/* ── 6 KPI Cards ─────────────────────────────────────────────────── */}
      <div className="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-6 gap-3">
        <StatsCard
          icon={<Database size={18} />}
          label={t('iaDashboard.kpi.embeddings', 'Embeddings')}
          value={`${embDone} / ${embTotal}`}
          color="blue"
        />
        <StatsCard
          icon={<Cpu size={18} />}
          label={t('iaDashboard.kpi.predPending', 'Predicciones pendientes')}
          value={predPending}
          color={predPending > 50 ? 'orange' : 'green'}
        />
        <StatsCard
          icon={<AlertTriangle size={18} />}
          label={t('iaDashboard.kpi.anomCritical', 'Anomalías críticas')}
          value={anomCritical}
          color={anomCritical > 0 ? 'red' : 'green'}
        />
        <StatsCard
          icon={<ShieldAlert size={18} />}
          label={t('iaDashboard.kpi.zeroTyping', 'Violaciones Zero-Typing')}
          value={ztTotal}
          color={ztTotal > 0 ? 'orange' : 'green'}
        />
        <StatsCard
          icon={<FileCheck size={18} />}
          label={t('iaDashboard.kpi.gdprProposals', 'GDPR pendientes')}
          value={gdprPending}
          color={gdprPending > 0 ? 'orange' : 'green'}
        />
        <StatsCard
          icon={<Zap size={18} />}
          label={t('iaDashboard.kpi.indexProposals', 'Índices propuestos')}
          value={indexPending}
          color={indexPending > 0 ? 'gold' : 'green'}
        />
      </div>

      {/* ── Sección 1: Pendientes Director ──────────────────────────────── */}
      <Section
        title={t('iaDashboard.sections.pendingDirector', 'Pendientes Director')}
        icon={Eye}
        count={(proposals?.index_proposals.length ?? 0) + (proposals?.gdpr_proposals.length ?? 0) + (proposals?.concilio_reviews.length ?? 0)}
        color="bg-gradient-to-r from-purple-600 to-purple-700"
      >
        {/* Index proposals */}
        {(proposals?.index_proposals ?? []).length > 0 && (
          <div className="mb-4">
            <h3 className="text-sm font-semibold text-gray-700 mb-2 flex items-center gap-1.5">
              <Zap size={14} className="text-amber-500" />
              {t('iaDashboard.proposals.indexCreate', 'Propuestas de índices')} ({proposals!.index_proposals.length})
            </h3>
            <div className="space-y-2">
              {proposals!.index_proposals.map((p) => (
                <div key={p.id} className="flex items-start justify-between gap-3 p-3 bg-amber-50 border border-amber-200 rounded-lg">
                  <div className="flex-1 min-w-0">
                    <p className="text-sm font-medium text-gray-900">
                      {p.table_schema}.{p.table_name} — <span className="font-mono text-xs">{p.column_names}</span>
                    </p>
                    {p.rationale && <p className="text-xs text-gray-600 dark:text-gray-300 mt-0.5 line-clamp-2">{p.rationale}</p>}
                    <div className="flex items-center gap-2 mt-1">
                      <StatusBadge status={p.approval_status} />
                      {p.estimated_gain_pct != null && (
                        <span className="text-xs text-amber-700 font-medium">+{p.estimated_gain_pct}% rendimiento</span>
                      )}
                      <span className="text-xs text-gray-500 dark:text-gray-400">{fmtDate(p.created_at)}</span>
                    </div>
                  </div>
                  {canApprove && (
                    <div className="flex items-center gap-1.5 flex-shrink-0">
                      <button
                        onClick={() => setConfirmAction({ type: 'index_create', id: p.id, action: 'approve', label: `Índice en ${p.table_schema}.${p.table_name}` })}
                        className="flex items-center gap-1 px-2.5 py-1 text-xs bg-green-600 text-white rounded-lg hover:bg-green-700 transition-colors"
                      >
                        <CheckCircle size={12} />
                        {t('iaDashboard.actions.approve', 'Aprobar')}
                      </button>
                      <button
                        onClick={() => setConfirmAction({ type: 'index_create', id: p.id, action: 'reject', label: `Índice en ${p.table_schema}.${p.table_name}` })}
                        className="flex items-center gap-1 px-2.5 py-1 text-xs bg-red-600 text-white rounded-lg hover:bg-red-700 transition-colors"
                      >
                        <XCircle size={12} />
                        {t('iaDashboard.actions.reject', 'Rechazar')}
                      </button>
                    </div>
                  )}
                </div>
              ))}
            </div>
          </div>
        )}

        {/* GDPR proposals */}
        {(proposals?.gdpr_proposals ?? []).length > 0 && (
          <div className="mb-4">
            <h3 className="text-sm font-semibold text-gray-700 mb-2 flex items-center gap-1.5">
              <ShieldAlert size={14} className="text-red-500" />
              {t('iaDashboard.proposals.gdpr', 'Propuestas GDPR')} ({proposals!.gdpr_proposals.length})
            </h3>
            <div className="space-y-2">
              {proposals!.gdpr_proposals.map((p) => (
                <div key={p.id} className="flex items-start justify-between gap-3 p-3 bg-red-50 border border-red-200 rounded-lg">
                  <div className="flex-1 min-w-0">
                    <p className="text-sm font-medium text-gray-900">
                      {p.table_schema}.{p.table_name}.{p.column_name} — <span className="font-mono text-xs">{p.action}</span>
                    </p>
                    {p.rationale && <p className="text-xs text-gray-600 dark:text-gray-300 mt-0.5 line-clamp-2">{p.rationale}</p>}
                    <div className="flex items-center gap-2 mt-1">
                      <StatusBadge status={p.approval_status} />
                      {p.rows_affected != null && (
                        <span className="text-xs text-red-700 font-medium">{p.rows_affected.toLocaleString('es-ES')} filas</span>
                      )}
                      {p.legal_basis && <span className="text-xs text-gray-500 dark:text-gray-400">{p.legal_basis}</span>}
                      <span className="text-xs text-gray-500 dark:text-gray-400">{fmtDate(p.created_at)}</span>
                    </div>
                  </div>
                  {canApprove && (
                    <div className="flex items-center gap-1.5 flex-shrink-0">
                      <button
                        onClick={() => setConfirmAction({ type: 'gdpr', id: p.id, action: 'approve', label: `GDPR: ${p.table_schema}.${p.table_name}.${p.column_name}` })}
                        className="flex items-center gap-1 px-2.5 py-1 text-xs bg-green-600 text-white rounded-lg hover:bg-green-700 transition-colors"
                      >
                        <CheckCircle size={12} />
                        {t('iaDashboard.actions.approve', 'Aprobar')}
                      </button>
                      <button
                        onClick={() => setConfirmAction({ type: 'gdpr', id: p.id, action: 'reject', label: `GDPR: ${p.table_schema}.${p.table_name}.${p.column_name}` })}
                        className="flex items-center gap-1 px-2.5 py-1 text-xs bg-red-600 text-white rounded-lg hover:bg-red-700 transition-colors"
                      >
                        <XCircle size={12} />
                        {t('iaDashboard.actions.reject', 'Rechazar')}
                      </button>
                    </div>
                  )}
                </div>
              ))}
            </div>
          </div>
        )}

        {/* Concilio reviews */}
        {(proposals?.concilio_reviews ?? []).length > 0 && (
          <div>
            <h3 className="text-sm font-semibold text-gray-700 mb-2 flex items-center gap-1.5">
              <Brain size={14} className="text-purple-500" />
              {t('iaDashboard.proposals.concilio', 'Revisiones Concilio')} ({proposals!.concilio_reviews.length})
            </h3>
            <div className="space-y-2">
              {proposals!.concilio_reviews.map((r) => (
                <div key={r.id} className="flex items-start justify-between gap-3 p-3 bg-purple-50 border border-purple-200 rounded-lg">
                  <div className="flex-1 min-w-0">
                    <p className="text-sm font-medium text-gray-900">
                      [{r.request_type}] {r.entity_type}{r.entity_id ? ` #${r.entity_id}` : ''}
                    </p>
                    {r.summary && <p className="text-xs text-gray-600 dark:text-gray-300 mt-0.5 line-clamp-2">{r.summary}</p>}
                    <div className="flex items-center gap-2 mt-1">
                      <StatusBadge status={r.aggregate_verdict ?? 'pending'} />
                      {r.score != null && (
                        <span className="text-xs text-purple-700 font-medium">Score: {r.score.toFixed(2)}</span>
                      )}
                      {r.quorum_reached != null && (
                        <span className={clsx('text-xs font-medium', r.quorum_reached ? 'text-green-600' : 'text-orange-600')}>
                          {r.quorum_reached ? 'Quórum OK' : 'Sin quórum'}
                        </span>
                      )}
                      <span className="text-xs text-gray-500 dark:text-gray-400">{fmtDate(r.created_at)}</span>
                    </div>
                  </div>
                  {canApprove && (
                    <div className="flex items-center gap-1.5 flex-shrink-0">
                      <button
                        onClick={() => setConfirmAction({ type: 'concilio', id: r.id, action: 'approve', label: `Concilio: ${r.request_type} ${r.entity_type}` })}
                        className="flex items-center gap-1 px-2.5 py-1 text-xs bg-green-600 text-white rounded-lg hover:bg-green-700 transition-colors"
                      >
                        <CheckCircle size={12} />
                        {t('iaDashboard.actions.approve', 'Aprobar')}
                      </button>
                      <button
                        onClick={() => setConfirmAction({ type: 'concilio', id: r.id, action: 'reject', label: `Concilio: ${r.request_type} ${r.entity_type}` })}
                        className="flex items-center gap-1 px-2.5 py-1 text-xs bg-red-600 text-white rounded-lg hover:bg-red-700 transition-colors"
                      >
                        <XCircle size={12} />
                        {t('iaDashboard.actions.reject', 'Rechazar')}
                      </button>
                    </div>
                  )}
                </div>
              ))}
            </div>
          </div>
        )}

        {(proposals?.index_proposals ?? []).length === 0 &&
         (proposals?.gdpr_proposals ?? []).length === 0 &&
         (proposals?.concilio_reviews ?? []).length === 0 && (
          <div className="flex items-center gap-2 text-sm text-gray-600 dark:text-gray-300 py-4">
            <CheckCircle size={16} className="text-green-500" />
            {t('iaDashboard.proposals.noPending', 'No hay proposals pendientes. Todo en orden.')}
          </div>
        )}

        {!canApprove && (
          <p className="text-xs text-gray-500 dark:text-gray-400 mt-3 italic">
            {t('iaDashboard.proposals.noPermission', 'Se requiere nivel de seguridad 5 para aprobar o rechazar proposals.')}
          </p>
        )}
      </Section>

      {/* ── Sección 2: Última actividad (embedding queue 24h) ───────────── */}
      <Section
        title={t('iaDashboard.sections.recentActivity', 'Última actividad — Cola de Embeddings')}
        icon={Activity}
        count={embQueue.length}
        color="bg-gradient-to-r from-blue-600 to-blue-700"
        defaultOpen={true}
      >
        {embQueue.length === 0 ? (
          <p className="text-sm text-gray-600 dark:text-gray-300 py-2">{t('iaDashboard.queue.empty', 'Cola vacía.')}</p>
        ) : (
          <div className="overflow-x-auto">
            <table className="min-w-full text-xs">
              <thead>
                <tr className="border-b border-gray-200">
                  <th className="px-3 py-2 text-left font-semibold text-gray-600">ID</th>
                  <th className="px-3 py-2 text-left font-semibold text-gray-600">{t('iaDashboard.queue.entityType', 'Tipo')}</th>
                  <th className="px-3 py-2 text-left font-semibold text-gray-600">{t('iaDashboard.queue.entityId', 'Entidad')}</th>
                  <th className="px-3 py-2 text-left font-semibold text-gray-600">{t('iaDashboard.queue.status', 'Estado')}</th>
                  <th className="px-3 py-2 text-left font-semibold text-gray-600">{t('iaDashboard.queue.retries', 'Reintentos')}</th>
                  <th className="px-3 py-2 text-left font-semibold text-gray-600">{t('iaDashboard.queue.createdAt', 'Creado')}</th>
                  <th className="px-3 py-2 text-left font-semibold text-gray-600">{t('iaDashboard.queue.processedAt', 'Procesado')}</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-gray-100">
                {embQueue.map((e) => (
                  <tr key={e.id} className="hover:bg-gray-50">
                    <td className="px-3 py-2 font-mono text-gray-600 dark:text-gray-300">{e.id}</td>
                    <td className="px-3 py-2 text-gray-700">{e.entity_type}</td>
                    <td className="px-3 py-2 text-gray-700 max-w-[120px] truncate" title={e.entity_id}>{e.entity_id}</td>
                    <td className="px-3 py-2"><StatusBadge status={e.status} /></td>
                    <td className="px-3 py-2 text-gray-600 dark:text-gray-300 text-center">{e.retry_count}</td>
                    <td className="px-3 py-2 text-gray-500 dark:text-gray-400 whitespace-nowrap">{fmtRelative(e.created_at)}</td>
                    <td className="px-3 py-2 text-gray-500 dark:text-gray-400 whitespace-nowrap">{e.processed_at ? fmtRelative(e.processed_at) : '-'}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}

        {/* Anomalies table */}
        {anomalies.length > 0 && (
          <div className="mt-4">
            <h3 className="text-sm font-semibold text-gray-700 mb-2 flex items-center gap-1.5">
              <AlertTriangle size={14} className="text-orange-500" />
              {t('iaDashboard.anomalies.title', 'Últimas anomalías detectadas')} ({anomalies.length})
            </h3>
            <div className="overflow-x-auto">
              <table className="min-w-full text-xs">
                <thead>
                  <tr className="border-b border-gray-200">
                    <th className="px-3 py-2 text-left font-semibold text-gray-600">{t('iaDashboard.anomalies.type', 'Tipo')}</th>
                    <th className="px-3 py-2 text-left font-semibold text-gray-600">{t('iaDashboard.anomalies.severity', 'Severidad')}</th>
                    <th className="px-3 py-2 text-left font-semibold text-gray-600">{t('iaDashboard.anomalies.verdict', 'Veredicto')}</th>
                    <th className="px-3 py-2 text-left font-semibold text-gray-600">{t('iaDashboard.anomalies.table', 'Tabla')}</th>
                    <th className="px-3 py-2 text-left font-semibold text-gray-600">{t('iaDashboard.anomalies.score', 'Score')}</th>
                    <th className="px-3 py-2 text-left font-semibold text-gray-600">{t('iaDashboard.anomalies.detected', 'Detectado')}</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-gray-100">
                  {anomalies.map((a) => (
                    <tr key={a.id} className="hover:bg-gray-50">
                      <td className="px-3 py-2 text-gray-700">{a.anomaly_type}</td>
                      <td className="px-3 py-2"><SeverityBadge severity={a.severity} /></td>
                      <td className="px-3 py-2"><StatusBadge status={a.verdict} /></td>
                      <td className="px-3 py-2 text-gray-600 dark:text-gray-300 font-mono text-xs">{a.table_name ?? '-'}</td>
                      <td className="px-3 py-2 text-gray-600 dark:text-gray-300">{a.score != null ? a.score.toFixed(2) : '-'}</td>
                      <td className="px-3 py-2 text-gray-500 dark:text-gray-400 whitespace-nowrap">{fmtRelative(a.detected_at)}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </div>
        )}
      </Section>

      {/* ── Sección 3: Worker status ─────────────────────────────────────── */}
      <Section
        title={t('iaDashboard.sections.workerStatus', 'Estado de Workers IA')}
        icon={Server}
        color="bg-gradient-to-r from-green-600 to-green-700"
        defaultOpen={true}
      >
        <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
          {WORKERS.map((w) => <WorkerCard key={w.id} worker={w} />)}
        </div>

        {/* Summary de counts de modelos de predicción */}
        {summary && Object.keys(summary.predictions).length > 0 && (
          <div className="mt-4">
            <h3 className="text-sm font-semibold text-gray-700 mb-2 flex items-center gap-1.5">
              <Cpu size={14} className="text-blue-500" />
              {t('iaDashboard.workers.predModels', 'Modelos de predicción')}
            </h3>
            <div className="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-5 gap-2">
              {Object.entries(summary.predictions).map(([model, stats]) => (
                <div key={model} className="p-3 bg-blue-50 border border-blue-200 rounded-lg">
                  <p className="text-xs font-semibold text-blue-800 truncate" title={model}>{model}</p>
                  <div className="mt-1.5 space-y-0.5 text-xs">
                    <div className="flex justify-between">
                      <span className="text-gray-600 dark:text-gray-300">{t('iaDashboard.workers.pending', 'Pendiente')}</span>
                      <span className="font-bold text-yellow-600">{stats.pending}</span>
                    </div>
                    <div className="flex justify-between">
                      <span className="text-gray-600 dark:text-gray-300">{t('iaDashboard.workers.done', 'Hecho')}</span>
                      <span className="font-bold text-green-600">{stats.done}</span>
                    </div>
                    <div className="flex justify-between">
                      <span className="text-gray-600 dark:text-gray-300">{t('iaDashboard.workers.failed', 'Fallido')}</span>
                      <span className="font-bold text-red-600">{stats.failed}</span>
                    </div>
                  </div>
                </div>
              ))}
            </div>
          </div>
        )}

        {/* Embedding queue summary */}
        {summary && (
          <div className="mt-4 p-3 bg-gray-50 border border-gray-200 rounded-lg">
            <h3 className="text-sm font-semibold text-gray-700 mb-2 flex items-center gap-1.5">
              <Database size={14} className="text-gray-600 dark:text-gray-300" />
              {t('iaDashboard.workers.embQueueBreakdown', 'Desglose cola embeddings')}
            </h3>
            <div className="flex flex-wrap gap-3">
              {(['pending', 'processing', 'done', 'failed'] as const).map((s) => (
                <div key={s} className="flex items-center gap-1.5">
                  <span className={clsx('w-2.5 h-2.5 rounded-full', {
                    'bg-yellow-500': s === 'pending',
                    'bg-blue-500': s === 'processing',
                    'bg-green-500': s === 'done',
                    'bg-red-500': s === 'failed',
                  })} />
                  <span className="text-xs text-gray-600 capitalize">{s}</span>
                  <span className="text-xs font-bold text-gray-900">{summary.embedding_queue[s] ?? 0}</span>
                </div>
              ))}
            </div>
          </div>
        )}
      </Section>

      {/* ── Auto-refresh note ────────────────────────────────────────────── */}
      <p className="text-xs text-center text-gray-500 dark:text-gray-400 flex items-center justify-center gap-1">
        <Clock size={12} />
        {t('iaDashboard.autoRefresh', 'Auto-actualización cada 30 segundos')}
      </p>

      {/* ── Confirm Dialog ───────────────────────────────────────────────── */}
      <Modal
        isOpen={confirmAction != null}
        onClose={() => { setConfirmAction(null); setConfirmReason('') }}
        title={confirmAction?.action === 'approve'
          ? t('iaDashboard.confirm.approveTitle', 'Confirmar aprobación')
          : t('iaDashboard.confirm.rejectTitle', 'Confirmar rechazo')}
        size="sm"
        footer={
          <div className="flex justify-end gap-2">
            <button
              onClick={() => { setConfirmAction(null); setConfirmReason('') }}
              disabled={actionLoading}
              className="px-4 py-2 text-sm border border-gray-300 rounded-lg hover:bg-gray-50 transition-colors disabled:opacity-50"
            >
              {t('iaDashboard.confirm.cancel', 'Cancelar')}
            </button>
            <button
              onClick={handleProposalAction}
              disabled={actionLoading}
              className={clsx(
                'px-4 py-2 text-sm text-white rounded-lg transition-colors disabled:opacity-50 flex items-center gap-1.5',
                confirmAction?.action === 'approve' ? 'bg-green-600 hover:bg-green-700' : 'bg-red-600 hover:bg-red-700',
              )}
            >
              {actionLoading && <RefreshCw size={12} className="animate-spin" />}
              {confirmAction?.action === 'approve'
                ? t('iaDashboard.confirm.approveBtn', 'Aprobar')
                : t('iaDashboard.confirm.rejectBtn', 'Rechazar')}
            </button>
          </div>
        }
      >
        <div className="space-y-3">
          <p className="text-sm text-gray-700">
            {confirmAction?.action === 'approve'
              ? t('iaDashboard.confirm.approveMsg', '¿Aprobar esta proposal?')
              : t('iaDashboard.confirm.rejectMsg', '¿Rechazar esta proposal?')}
          </p>
          {confirmAction && (
            <p className="text-xs font-mono bg-gray-100 px-3 py-2 rounded-lg text-gray-700 break-all">
              {confirmAction.label}
            </p>
          )}
          <div>
            <label className="block text-xs font-medium text-gray-600 mb-1">
              {t('iaDashboard.confirm.reasonLabel', 'Razón (opcional)')}
            </label>
            <textarea
              value={confirmReason}
              onChange={(e) => setConfirmReason(e.target.value)}
              rows={3}
              maxLength={2000}
              placeholder={t('iaDashboard.confirm.reasonPlaceholder', 'Añade una justificación opcional...')}
              className="w-full text-sm border border-gray-300 rounded-lg px-3 py-2 focus:outline-none focus:border-blue-400 resize-none"
            />
          </div>
        </div>
      </Modal>
    </div>
  )
}
