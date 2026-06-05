/**
 * ApprovalDashboard - PaverBD Migration 102
 * Motor de propuestas de aprobación: check troquel, stock, materia prima.
 * Dashboard con tarjetas de propuestas pendientes, filtros, acciones.
 *
 * Experto #5 (Jefe Mantenimiento): aprobación OTs preventivas.
 * Experto #14 (Compras): órdenes de compra auto-propuestas.
 */
import { useState, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import { clsx } from 'clsx'
import {
  CheckCircle, XCircle, Edit3, MessageSquare, Filter,
  AlertTriangle, Clock, Package, Wrench, ShoppingCart,
  ChevronDown, ChevronUp, RefreshCw, Send,
} from 'lucide-react'
import {
  useApprovalsPending,
  useApprovalsDashboard,
  useApprovalApprove,
  useApprovalReject,
  useApprovalModify,
  useApprovalComments,
  useApprovalAddComment,
} from '../hooks/useApi'
// Pilar 2 Zero-Typing wrappers (Sprint P1-B Sonnet, 2026-06-03)
// feedback_zero_typing_constitutional: empleados nunca tecleant texto libre.
import { VoiceInputField } from '../components/ui/VoiceInputField'
import { MasterDataSelect } from '../components/ui/MasterDataSelect'

// ---- Types ----
interface Proposal {
  id: string
  proposal_code: string
  proposal_type: string
  source_type: string
  source_of_id: string | null
  source_of_number: string | null
  target_die_id: string | null
  target_die_number: string | null
  target_machine_id: string | null
  target_machine_name: string | null
  target_component_def_id: string | null
  target_material_id: string | null
  title: string
  description: string | null
  reason: string
  priority: number
  urgency_color: string
  estimated_cost_eur: number | null
  estimated_hours: number | null
  estimated_quantity: number | null
  deadline_date: string | null
  check_data: Record<string, unknown> | null
  status: string
  approver_name: string | null
  approved_at: string | null
  rejection_reason: string | null
  modified_notes: string | null
  result_wo_number: string | null
  created_at: string
  creator_name: string | null
  comment_count: number
}

interface DashboardStats {
  pending: number
  approved_today: number
  rejected: number
  total: number
  critical_pending: number
  by_type: Record<string, number>
  by_urgency: Record<string, number>
}

interface Comment {
  id: string
  comment_text: string
  created_at: string
  author_name: string | null
}

// ---- Helpers ----
const TYPE_LABELS: Record<string, string> = {
  ot_mantenimiento: 'OT Mantenimiento',
  ot_mecanizado: 'OT Mecanizado',
  orden_compra: 'Orden Compra',
  ot_correctiva: 'OT Correctiva',
}

const TYPE_ICONS: Record<string, typeof Wrench> = {
  ot_mantenimiento: Wrench,
  ot_mecanizado: Package,
  orden_compra: ShoppingCart,
  ot_correctiva: AlertTriangle,
}

const getSourceLabel = (t: (key: string) => string, value: string): string => {
  const labels: Record<string, string> = {
    manual: t('approvalDashboard.sourceManual'),
    auto_check_troquel: t('approvalDashboard.sourceAutoDie'),
    auto_check_stock: t('approvalDashboard.sourceAutoStock'),
    auto_check_material: t('approvalDashboard.sourceAutoMaterial'),
  }
  return labels[value] || value
}

const URGENCY_COLORS: Record<string, string> = {
  red: 'bg-red-500',
  yellow: 'bg-yellow-400',
  blue: 'bg-blue-500',
  green: 'bg-green-500',
}

const URGENCY_BG: Record<string, string> = {
  red: 'bg-red-50 border-red-200',
  yellow: 'bg-yellow-50 border-yellow-200',
  blue: 'bg-blue-50 border-blue-200',
  green: 'bg-green-50 border-green-200',
}

// ---- ProposalCard ----
function ProposalCard({
  proposal,
  onApprove,
  onReject,
  onModify,
}: {
  proposal: Proposal
  onApprove: (id: string) => void
  onReject: (id: string, reason: string) => void
  onModify: (id: string, notes: string) => void
}) {
  const { t } = useTranslation()
  const sourceLabel = getSourceLabel(t, proposal.source_type)
  const [expanded, setExpanded] = useState(false)
  const [showReject, setShowReject] = useState(false)
  const [showModify, setShowModify] = useState(false)
  const [rejectReason, setRejectReason] = useState('')
  const [rejectReasonCode, setRejectReasonCode] = useState('')
  const [modifyNotes, setModifyNotes] = useState('')
  const [commentText, setCommentText] = useState('')

  const { data: commentsData } = useApprovalComments(proposal.id, expanded)
  const addComment = useApprovalAddComment()
  const comments: Comment[] = commentsData?.items ?? []

  const TypeIcon = TYPE_ICONS[proposal.proposal_type] ?? Package

  const handleAddComment = () => {
    if (!commentText.trim()) return
    addComment.mutate({ id: proposal.id, text: commentText.trim() })
    setCommentText('')
  }

  return (
    <div className={clsx('border rounded-lg overflow-hidden transition-shadow hover:shadow-md', URGENCY_BG[proposal.urgency_color] || 'bg-white border-gray-200')}>
      {/* Urgency color bar */}
      <div className={clsx('h-1.5', URGENCY_COLORS[proposal.urgency_color] || 'bg-gray-300')} />

      <div className="p-4">
        {/* Header */}
        <div className="flex items-start justify-between gap-3">
          <div className="flex items-center gap-2 min-w-0">
            <TypeIcon className="w-5 h-5 text-gray-600 dark:text-gray-300 flex-shrink-0" />
            <span className="text-xs font-mono text-gray-600 dark:text-gray-300">{proposal.proposal_code}</span>
            <span className="text-xs px-2 py-0.5 rounded-full bg-gray-200 text-gray-700 font-medium">
              {TYPE_LABELS[proposal.proposal_type] ?? proposal.proposal_type}
            </span>
            <span className="text-xs px-2 py-0.5 rounded-full bg-blue-100 text-blue-700">
              P{proposal.priority}
            </span>
          </div>
          <button
            onClick={() => setExpanded(!expanded)}
            className="p-1 hover:bg-gray-200 rounded"
          >
            {expanded ? <ChevronUp className="w-4 h-4" /> : <ChevronDown className="w-4 h-4" />}
          </button>
        </div>

        {/* Title + reason */}
        <h3 className="mt-2 font-semibold text-gray-800 text-sm">{proposal.title}</h3>
        <p className="mt-1 text-xs text-gray-600">{proposal.reason}</p>

        {/* Target info */}
        <div className="mt-2 flex flex-wrap gap-2 text-xs text-gray-600 dark:text-gray-300">
          {proposal.target_die_number && (
            <span className="bg-white px-2 py-0.5 rounded border">{t('approvalDashboard.die')}: {proposal.target_die_number}</span>
          )}
          {proposal.target_machine_name && (
            <span className="bg-white px-2 py-0.5 rounded border">{t('approvalDashboard.machine')}: {proposal.target_machine_name}</span>
          )}
          {proposal.source_of_number && (
            <span className="bg-white px-2 py-0.5 rounded border">{t('approvalDashboard.workOrder')}: {proposal.source_of_number}</span>
          )}
          <span className="bg-white px-2 py-0.5 rounded border">{sourceLabel}</span>
        </div>

        {/* Estimates */}
        <div className="mt-2 flex flex-wrap gap-3 text-xs">
          {proposal.estimated_cost_eur != null && (
            <span className="text-gray-600">
              <strong>{proposal.estimated_cost_eur.toLocaleString('es-ES', { minimumFractionDigits: 2 })}</strong> EUR
            </span>
          )}
          {proposal.estimated_hours != null && (
            <span className="text-gray-600">
              <Clock className="w-3 h-3 inline mr-0.5" />
              {proposal.estimated_hours}h
            </span>
          )}
          {proposal.estimated_quantity != null && (
            <span className="text-gray-600">{t('approvalDashboard.quantity')}: {proposal.estimated_quantity}</span>
          )}
          {proposal.deadline_date && (
            <span className="text-orange-600 font-medium">
              {t('approvalDashboard.deadline')}: {new Date(proposal.deadline_date).toLocaleDateString('es-ES')}
            </span>
          )}
        </div>

        {/* Actions */}
        <div className="mt-3 flex items-center gap-2">
          <button
            onClick={() => onApprove(proposal.id)}
            className="flex items-center gap-1 px-3 py-1.5 bg-green-600 text-white rounded-md text-xs font-medium hover:bg-green-700 transition-colors"
          >
            <CheckCircle className="w-3.5 h-3.5" />
            {t('approvals.approve', 'Aprobar')}
          </button>
          <button
            onClick={() => { setShowReject(!showReject); setShowModify(false) }}
            className="flex items-center gap-1 px-3 py-1.5 bg-red-600 text-white rounded-md text-xs font-medium hover:bg-red-700 transition-colors"
          >
            <XCircle className="w-3.5 h-3.5" />
            {t('approvals.reject', 'Rechazar')}
          </button>
          <button
            onClick={() => { setShowModify(!showModify); setShowReject(false) }}
            className="flex items-center gap-1 px-3 py-1.5 bg-amber-500 text-white rounded-md text-xs font-medium hover:bg-amber-600 transition-colors"
          >
            <Edit3 className="w-3.5 h-3.5" />
            {t('approvals.modify', 'Modificar')}
          </button>
          {proposal.comment_count > 0 && (
            <span className="text-xs text-gray-600 dark:text-gray-300 flex items-center gap-1 ml-auto">
              <MessageSquare className="w-3.5 h-3.5" />
              {proposal.comment_count}
            </span>
          )}
        </div>

        {/* Reject form — Zero-Typing: MasterDataSelect (catalogo motivos rechazo) + VoiceInputField (detalle) */}
        {showReject && (
          <div className="mt-2 space-y-2">
            {/* TODO BD: redactar migracion `master.approval_reject_reasons` (P1-D).
                Hasta entonces el endpoint devuelve 404 y MasterDataSelect cae a error visible. */}
            <MasterDataSelect
              endpoint="approval_reject_reasons"
              value={rejectReasonCode}
              onChange={(v) => setRejectReasonCode((v as string) ?? '')}
              placeholder={t('approvalDashboard.rejectionReasonPlaceholder')}
              data-testid={`approval-reject-reason-code-${proposal.id}`}
              className="w-full"
              required
            />
            <VoiceInputField
              value={rejectReason}
              onChange={setRejectReason}
              placeholder={t('approvalDashboard.rejectionReasonPlaceholder')}
              language="es"
              rows={2}
              maxLength={500}
              data-testid={`approval-reject-reason-${proposal.id}`}
            />
            <button
              onClick={() => {
                const combined = [rejectReasonCode, rejectReason.trim()].filter(Boolean).join(' — ')
                if (combined) {
                  onReject(proposal.id, combined)
                  setRejectReason('')
                  setRejectReasonCode('')
                  setShowReject(false)
                }
              }}
              className="px-2 py-1 bg-red-600 text-white rounded text-xs"
              data-testid={`approval-reject-confirm-${proposal.id}`}
            >
              {t('approvalDashboard.confirm')}
            </button>
          </div>
        )}

        {/* Modify form — Zero-Typing: VoiceInputField para detalle modificaciones */}
        {showModify && (
          <div className="mt-2 space-y-2">
            <VoiceInputField
              value={modifyNotes}
              onChange={setModifyNotes}
              placeholder={t('approvalDashboard.modificationNotesPlaceholder')}
              language="es"
              rows={2}
              maxLength={500}
              data-testid={`approval-modify-notes-${proposal.id}`}
            />
            <button
              onClick={() => { if (modifyNotes.trim()) { onModify(proposal.id, modifyNotes.trim()); setModifyNotes(''); setShowModify(false) } }}
              className="px-2 py-1 bg-amber-500 text-white rounded text-xs"
              data-testid={`approval-modify-send-${proposal.id}`}
            >
              {t('approvalDashboard.send')}
            </button>
          </div>
        )}

        {/* Expanded: check_data + comments */}
        {expanded && (
          <div className="mt-3 border-t pt-3 space-y-3">
            {/* Check data */}
            {proposal.check_data && (
              <div>
                <h4 className="text-xs font-semibold text-gray-700 mb-1">{t('approvalDashboard.checkData')}:</h4>
                <pre className="text-xs bg-white p-2 rounded border overflow-x-auto max-h-40">
                  {JSON.stringify(proposal.check_data, null, 2)}
                </pre>
              </div>
            )}

            {/* Comments */}
            <div>
              <h4 className="text-xs font-semibold text-gray-700 mb-1">{t('approvalDashboard.comments')} ({comments.length})</h4>
              {comments.map(c => (
                <div key={c.id} className="text-xs bg-white p-2 rounded border mb-1">
                  <span className="font-medium">{c.author_name ?? t('approvalDashboard.system')}:</span>{' '}
                  {c.comment_text}
                  <span className="text-gray-500 dark:text-gray-400 ml-2">{new Date(c.created_at).toLocaleString('es-ES')}</span>
                </div>
              ))}
              <div className="flex gap-2 mt-1 items-start">
                {/* Zero-Typing: VoiceInputField para comentario (Sonnet P1-B 2026-06-03) */}
                <div className="flex-1">
                  <VoiceInputField
                    value={commentText}
                    onChange={setCommentText}
                    placeholder={t('approvalDashboard.addCommentPlaceholder')}
                    language="es"
                    rows={2}
                    maxLength={500}
                    data-testid={`approval-comment-text-${proposal.id}`}
                  />
                </div>
                <button
                  onClick={handleAddComment}
                  className="px-2 py-1 bg-blue-600 text-white rounded text-xs flex items-center gap-1"
                  data-testid={`approval-comment-send-${proposal.id}`}
                >
                  <Send className="w-3 h-3" />
                </button>
              </div>
            </div>
          </div>
        )}
      </div>
    </div>
  )
}


// ---- Main Dashboard ----
export default function ApprovalDashboard() {
  const { t } = useTranslation()
  const [filterType, setFilterType] = useState<string>('')
  const [filterPriority, setFilterPriority] = useState<string>('')
  const [filterUrgency, setFilterUrgency] = useState<string>('')

  const params: Record<string, string> = {}
  if (filterType) params.proposal_type = filterType
  if (filterPriority) params.priority = filterPriority
  if (filterUrgency) params.urgency = filterUrgency

  const { data: pendingData, isLoading: loadingPending, refetch: refetchPending } = useApprovalsPending(params)
  const { data: statsData, isLoading: loadingStats, refetch: refetchStats } = useApprovalsDashboard()

  const approveMut = useApprovalApprove()
  const rejectMut = useApprovalReject()
  const modifyMut = useApprovalModify()

  const proposals: Proposal[] = pendingData?.items ?? []
  const stats: DashboardStats = statsData ?? {
    pending: 0, approved_today: 0, rejected: 0, total: 0, critical_pending: 0,
    by_type: {}, by_urgency: {},
  }

  const refetchAll = useCallback(() => {
    refetchPending()
    refetchStats()
  }, [refetchPending, refetchStats])

  const handleApprove = (id: string) => {
    approveMut.mutate(id, { onSuccess: refetchAll })
  }
  const handleReject = (id: string, reason: string) => {
    rejectMut.mutate({ id, reason }, { onSuccess: refetchAll })
  }
  const handleModify = (id: string, notes: string) => {
    modifyMut.mutate({ id, notes }, { onSuccess: refetchAll })
  }

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-2xl font-bold text-gray-800">{t('approvals.title', 'Motor de Aprobaciones')}</h1>
          <p className="text-sm text-gray-600 dark:text-gray-300 mt-1">{t('approvals.subtitle', 'Propuestas automáticas de OTs y órdenes de compra')}</p>
        </div>
        <button
          onClick={refetchAll}
          className="flex items-center gap-2 px-4 py-2 bg-paver-blue text-white rounded-lg hover:bg-paver-blue/90 transition-colors text-sm"
        >
          <RefreshCw className="w-4 h-4" />
          {t('common.refresh', 'Actualizar')}
        </button>
      </div>

      {/* Critical alert banner */}
      {stats.critical_pending > 0 && (
        <div className="bg-red-50 border border-red-300 rounded-lg p-4 flex items-center gap-3">
          <AlertTriangle className="w-6 h-6 text-red-600 flex-shrink-0" />
          <div>
            <p className="font-semibold text-red-800">
              {stats.critical_pending} {t('approvals.criticalPending', 'propuesta(s) crítica(s) pendiente(s)')}
            </p>
            <p className="text-sm text-red-600">{t('approvals.criticalDesc', 'Requieren atención inmediata para evitar paradas de Producción.')}</p>
          </div>
        </div>
      )}

      {/* Stats cards */}
      <div className="grid grid-cols-2 md:grid-cols-4 gap-4">
        <div className="bg-white rounded-lg border p-4 shadow-sm">
          <p className="text-xs text-gray-600 dark:text-gray-300 uppercase tracking-wider">{t('approvals.pending', 'Pendientes')}</p>
          <p className="text-3xl font-bold text-amber-600 mt-1">{stats.pending}</p>
        </div>
        <div className="bg-white rounded-lg border p-4 shadow-sm">
          <p className="text-xs text-gray-600 dark:text-gray-300 uppercase tracking-wider">{t('approvals.approvedToday', 'Aprobadas hoy')}</p>
          <p className="text-3xl font-bold text-green-600 mt-1">{stats.approved_today}</p>
        </div>
        <div className="bg-white rounded-lg border p-4 shadow-sm">
          <p className="text-xs text-gray-600 dark:text-gray-300 uppercase tracking-wider">{t('approvals.rejectedTotal', 'Rechazadas')}</p>
          <p className="text-3xl font-bold text-red-600 mt-1">{stats.rejected}</p>
        </div>
        <div className="bg-white rounded-lg border p-4 shadow-sm">
          <p className="text-xs text-gray-600 dark:text-gray-300 uppercase tracking-wider">{t('approvals.total', 'Total')}</p>
          <p className="text-3xl font-bold text-gray-700 mt-1">{stats.total}</p>
        </div>
      </div>

      {/* Filter bar */}
      <div className="bg-white rounded-lg border p-3 flex flex-wrap items-center gap-3">
        <Filter className="w-4 h-4 text-gray-500 dark:text-gray-400" />
        <select
          value={filterType}
          onChange={e => setFilterType(e.target.value)}
          className="border rounded px-2 py-1 text-sm"
        >
          <option value="">{t('approvals.allTypes', 'Todos los tipos')}</option>
          <option value="ot_mantenimiento">OT Mantenimiento</option>
          <option value="ot_mecanizado">OT Mecanizado</option>
          <option value="orden_compra">Orden Compra</option>
          <option value="ot_correctiva">OT Correctiva</option>
        </select>
        <select
          value={filterPriority}
          onChange={e => setFilterPriority(e.target.value)}
          className="border rounded px-2 py-1 text-sm"
        >
          <option value="">{t('approvals.allPriorities', 'Todas las prioridades')}</option>
          <option value="1">P1 - Crítica</option>
          <option value="2">P2 - Alta</option>
          <option value="3">P3 - Media</option>
          <option value="4">P4 - Baja</option>
          <option value="5">P5 - Mínima</option>
        </select>
        <select
          value={filterUrgency}
          onChange={e => setFilterUrgency(e.target.value)}
          className="border rounded px-2 py-1 text-sm"
        >
          <option value="">{t('approvals.allUrgencies', 'Todas las urgencias')}</option>
          <option value="red">Rojo - Crítico</option>
          <option value="yellow">Amarillo - Atención</option>
          <option value="blue">Azul - Info</option>
          <option value="green">{t('approvalDashboard.greenOk')}</option>
        </select>
      </div>

      {/* Loading */}
      {(loadingPending || loadingStats) && (
        <div className="flex justify-center py-8">
          <div className="animate-spin h-8 w-8 border-4 border-blue-500 border-t-transparent rounded-full" />
        </div>
      )}

      {/* Proposals list */}
      {!loadingPending && proposals.length === 0 && (
        <div className="bg-white rounded-lg border p-8 text-center">
          <CheckCircle className="w-12 h-12 text-green-400 mx-auto mb-3" />
          <p className="text-gray-600 font-medium">{t('approvals.noPending', 'No hay propuestas pendientes')}</p>
          <p className="text-sm text-gray-500 dark:text-gray-400 mt-1">{t('approvals.noPendingDesc', 'Todas las propuestas han sido gestionadas.')}</p>
        </div>
      )}

      <div className="space-y-3">
        {proposals.map(p => (
          <ProposalCard
            key={p.id}
            proposal={p}
            onApprove={handleApprove}
            onReject={handleReject}
            onModify={handleModify}
          />
        ))}
      </div>
    </div>
  )
}
