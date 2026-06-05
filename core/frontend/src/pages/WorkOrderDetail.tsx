/**
 * WorkOrderDetail - PaverBD
 * Detalle de Orden de Trabajo con 5 tabs:
 *   General | Operaciones | Personal | Costes | Trazabilidad
 */
import { useState, useEffect, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import { useParams, useNavigate } from 'react-router-dom'
import { normalizeApiList } from '../utils/normalizeApiList'
import {
  CheckCircle, Play, Pause, PlayCircle, XCircle,
  Clock, DollarSign, Wrench, Users, ClipboardList,
  ExternalLink, User, Cog, Scissors,
  ShoppingCart, Boxes, ShieldCheck, AlertTriangle, Eye,
  BarChart3, Calendar, FileText, Link2, Plus, Trash2,
  ArrowUp, ArrowDown, FileStack, X, GitBranch,
} from 'lucide-react'
import CascadeTreeView from '../components/CascadeTreeView'
import { EmptyDropdownNotice } from '../components/ui/EmptyDropdownNotice'
import EntityLink from '../components/ui/EntityLink'
import { PageHeader } from '../components/ui/PageHeader'
import SectionErrorBoundary from '../components/ui/SectionErrorBoundary'
import { Button, Badge, Card } from '../components/ui'
import {
  useWorkOrder, useCompleteWorkOrder, useStartWorkOrder,
  useHoldWorkOrder, useResumeWorkOrder, useCancelWorkOrder,
  useWoComponents, useWoOperations, useCreateWoOperation,
  useUpdateWoOperation, useDeleteWoOperation, useReorderWoOperations,
  useApplyWoTemplate, useMaintenanceSheet, useAvailableReplacements,
  useAddWoComponentAction, useMachines, useStaffList,
} from '../hooks/useApi'
import { machiningTemplatesApi } from '../services/api'
import { extractItems } from '../services/api'
import { usePermissions } from '../hooks/usePermissions'
import clsx from 'clsx'

// ---- State machine ----
const VALID_TRANSITIONS: Record<string, string[]> = {
  draft: ['assigned', 'cancelled'],
  pending: ['assigned', 'cancelled'],
  assigned: ['in_progress', 'cancelled'],
  in_progress: ['completed', 'on_hold', 'cancelled'],
  on_hold: ['in_progress', 'cancelled'],
}

// NOTE: Type config, status labels, and priority labels are moved inside components
// because they need access to t() function and CANNOT be at module level

type TabKey = 'general' | 'mantenimiento' | 'operaciones' | 'personal' | 'costes' | 'trazabilidad' | 'cascada'

export default function WorkOrderDetail() {
  const { t } = useTranslation()
  const { id } = useParams<{ id: string }>()
  const { data: wo, isLoading } = useWorkOrder(id!)
  const { data: woComponents } = useWoComponents(id!)
  const { canWrite, canApprove } = usePermissions()

  const startMut = useStartWorkOrder()
  const completeMut = useCompleteWorkOrder()
  const holdMut = useHoldWorkOrder()
  const resumeMut = useResumeWorkOrder()
  const cancelMut = useCancelWorkOrder()

  const [activeTab, setActiveTab] = useState<TabKey>('general')
  const [cancelReason, setCancelReason] = useState('')
  const [showCancelDialog, setShowCancelDialog] = useState(false)

  // Type config - needs t() so defined inside component
  const typeConfig: Record<string, { label: string; icon: typeof Wrench; color: string }> = {
    mecanizado:       { label: t('workOrderDetail.mecanizado', 'Mecanizado'),      icon: Cog,            color: 'bg-blue-100 text-blue-700' },
    afilado:          { label: t('workOrderDetail.afilado', 'Afilado'),          icon: Scissors,       color: 'bg-amber-100 text-amber-700' },
    reparacion:       { label: t('workOrderDetail.reparacion', 'Reparación'),       icon: Wrench,         color: 'bg-red-100 text-red-700' },
    compra:           { label: t('workOrderDetail.compra', 'Compra'),           icon: ShoppingCart,   color: 'bg-emerald-100 text-emerald-700' },
    subcontratacion:  { label: t('workOrderDetail.subcontratacion', 'Subcontratacion'),  icon: Users,          color: 'bg-violet-100 text-violet-700' },
    montaje:          { label: t('workOrderDetail.montaje', 'Montaje'),          icon: Boxes,          color: 'bg-cyan-100 text-cyan-700' },
    preventive:       { label: t('workOrderDetail.preventive', 'Preventivo'),       icon: ShieldCheck,    color: 'bg-green-100 text-green-700' },
    corrective:       { label: t('workOrderDetail.corrective', 'Correctivo'),       icon: AlertTriangle,  color: 'bg-orange-100 text-orange-700' },
    predictive:       { label: t('workOrderDetail.predictive', 'Predictivo'),       icon: BarChart3,      color: 'bg-indigo-100 text-indigo-700' },
    inspection:       { label: t('workOrderDetail.inspection', 'Inspección'),       icon: Eye,            color: 'bg-teal-100 text-teal-700' },
  }

  const tabs: { key: TabKey; label: string; icon: typeof Wrench }[] = [
    { key: 'general', label: t('workOrderDetail.tabGeneral', 'General'), icon: ClipboardList },
    { key: 'mantenimiento', label: t('workOrderDetail.tabMaintenance', 'Hoja Mant.'), icon: Wrench },
    { key: 'operaciones', label: t('workOrderDetail.tabOperations', 'Operaciones'), icon: Cog },
    { key: 'personal', label: t('workOrderDetail.tabStaff', 'Personal'), icon: Users },
    { key: 'costes', label: t('workOrderDetail.tabCosts', 'Costes'), icon: DollarSign },
    { key: 'trazabilidad', label: t('workOrderDetail.tabTraceability', 'Trazabilidad'), icon: Link2 },
    { key: 'cascada', label: t('workOrderDetail.tabCascade', 'Cascada'), icon: GitBranch },
  ]

  if (isLoading) {
    return (
      <div className="animate-pulse space-y-4">
        <div className="h-10 bg-gray-100 rounded-lg w-1/3" />
        <div className="h-64 bg-gray-100 rounded-xl" />
      </div>
    )
  }

  const w = wo as Record<string, unknown> | undefined
  if (!w) return <div className="text-center py-12 text-gray-500 dark:text-gray-400">{t('workOrder.notFound')}</div>

  const status = String(w.status)
  const allowed = VALID_TRANSITIONS[status] || []
  const anyPending = startMut.isPending || completeMut.isPending || holdMut.isPending || resumeMut.isPending || cancelMut.isPending
  const mType = String(w.maintenance_type || '')
  const tCfg = typeConfig[mType]
  const comps = (woComponents as Array<Record<string, unknown>>) || []

  const handleCancel = () => {
    if (cancelReason.length < 5) return
    cancelMut.mutate({ id: id!, reason: cancelReason }, {
      onSuccess: () => setShowCancelDialog(false),
    })
  }

  return (
    <div className="space-y-4">
      {/* Header */}
      <PageHeader
        backTo="/work-orders"
        entityType="troquel"
        entityId={w.die_id ? String(w.die_id) : undefined}
        imageAlt={String(w.die_number || 'Troquel')}
        imageSize="sm"
        title={String(w.wo_number)}
        subtitle={
          <>
            <span>{t('workOrderDetail.die', 'Troquel')}:</span>
            <EntityLink type="die" id={String(w.die_id || '')} label={String(w.die_number || '')} fallback={t('workOrderDetail.noDie', 'Sin troquel')} className="text-sm" />
            {w.of_number ? <>
              <span className="mx-1">·</span>
              <span>{t('workOrderDetail.of', 'OF')}:</span>
              <EntityLink type="manufacturing-order" id={String(w.of_id || '')} label={String(w.of_number || '')} className="text-sm" />
            </> : null}
          </>
        }
        badges={
          <>
            <Badge value={status} type="wo-status" />
            <Badge value={String(w.priority)} type="priority" />
            {tCfg && (
              <span className={clsx('inline-flex items-center gap-1.5 px-2.5 py-1 rounded-full text-xs font-medium', tCfg.color)}>
                <tCfg.icon size={12} />
                {tCfg.label}
              </span>
            )}
          </>
        }
        actions={
          <div className="flex gap-2 flex-wrap">
            {allowed.includes('in_progress') && status === 'assigned' && canWrite('maintenance') && (
              <Button variant="primary" icon={<Play size={16} />}
                loading={startMut.isPending} disabled={anyPending}
                onClick={() => startMut.mutate(id!)}>
                {t('workOrderDetail.buttonStart', 'Iniciar')}
              </Button>
            )}
            {allowed.includes('in_progress') && status === 'on_hold' && canWrite('maintenance') && (
              <Button variant="primary" icon={<PlayCircle size={16} />}
                loading={resumeMut.isPending} disabled={anyPending}
                onClick={() => resumeMut.mutate(id!)}>
                {t('workOrderDetail.buttonResume', 'Reanudar')}
              </Button>
            )}
            {allowed.includes('on_hold') && canWrite('maintenance') && (
              <Button variant="secondary" icon={<Pause size={16} />}
                loading={holdMut.isPending} disabled={anyPending}
                onClick={() => holdMut.mutate(id!)}>
                {t('workOrderDetail.buttonPause', 'Pausar')}
              </Button>
            )}
            {allowed.includes('completed') && canApprove('maintenance') && (
              <Button variant="success" icon={<CheckCircle size={16} />}
                loading={completeMut.isPending} disabled={anyPending}
                onClick={() => completeMut.mutate(id!)}>
                {t('workOrderDetail.buttonComplete', 'Completar')}
              </Button>
            )}
            {allowed.includes('cancelled') && canApprove('maintenance') && (
              <Button variant="danger" icon={<XCircle size={16} />}
                disabled={anyPending}
                onClick={() => setShowCancelDialog(true)}>
                {t('workOrderDetail.buttonCancel', 'Cancelar')}
              </Button>
            )}
          </div>
        }
      />

      {/* Cancel dialog */}
      {showCancelDialog && (
        <Card title={t('workOrderDetail.cancelWorkOrder', 'Cancelar Orden de Trabajo')}>
          <div className="space-y-3">
            <p className="text-sm text-gray-600">{t('workOrderDetail.cancelReasonPrompt', 'Indica el motivo de la cancelacion (min. 5 caracteres):')}</p>
            <textarea
              className="w-full border border-gray-200 rounded-lg p-2 text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20"
              rows={3}
              value={cancelReason}
              onChange={e => setCancelReason(e.target.value)}
              placeholder={t('workOrderDetail.cancelReasonPlaceholder', 'Motivo de cancelacion...')}
            />
            <div className="flex gap-2 justify-end">
              <Button variant="ghost" size="sm" onClick={() => setShowCancelDialog(false)}>
                {t('common.cancel')}
              </Button>
              <Button variant="danger" size="sm"
                loading={cancelMut.isPending}
                disabled={cancelReason.length < 5}
                onClick={handleCancel}>
                {t('workOrderDetail.confirmCancel', 'Confirmar Cancelación')}
              </Button>
            </div>
          </div>
        </Card>
      )}

      {/* Tabs */}
      <div className="flex gap-1 bg-gray-100 p-1 rounded-lg overflow-x-auto">
        {tabs.map(tb => {
          const Icon = tb.icon
          return (
            <button
              key={tb.key}
              data-tour={`tab-${tb.key}`}
              onClick={() => setActiveTab(tb.key)}
              className={clsx(
                'flex items-center gap-1.5 px-4 py-2 rounded-md text-sm font-medium transition-colors whitespace-nowrap',
                activeTab === tb.key
                  ? 'bg-white text-paver-blue shadow-sm'
                  : 'text-gray-600 dark:text-gray-300 hover:text-gray-700'
              )}
            >
              <Icon size={14} />
              {tb.label}
            </button>
          )
        })}
      </div>

      {/* Tab content */}
      {activeTab === 'general' && <SectionErrorBoundary fallbackTitle={t('workOrderDetail.errorLoadingGeneral', 'Error cargando información general')}><TabGeneral w={w} comps={comps} status={status} /></SectionErrorBoundary>}
      {activeTab === 'mantenimiento' && <SectionErrorBoundary fallbackTitle={t('workOrderDetail.errorLoadingMaintenance', 'Error cargando hoja de mantenimiento')}><TabMantenimiento woId={id!} status={status} /></SectionErrorBoundary>}
      {activeTab === 'operaciones' && <SectionErrorBoundary fallbackTitle={t('workOrderDetail.errorLoadingOperations', 'Error cargando operaciones')}><TabOperaciones w={w} comps={comps} /></SectionErrorBoundary>}
      {activeTab === 'personal' && <SectionErrorBoundary fallbackTitle={t('workOrderDetail.errorLoadingStaff', 'Error cargando personal')}><TabPersonal w={w} comps={comps} /></SectionErrorBoundary>}
      {activeTab === 'costes' && <SectionErrorBoundary fallbackTitle={t('workOrderDetail.errorLoadingCosts', 'Error cargando costes')}><TabCostes w={w} /></SectionErrorBoundary>}
      {activeTab === 'trazabilidad' && <SectionErrorBoundary fallbackTitle={t('workOrderDetail.errorLoadingTraceability', 'Error cargando trazabilidad')}><TabTrazabilidad w={w} status={status} /></SectionErrorBoundary>}
      {activeTab === 'cascada' && id && <SectionErrorBoundary fallbackTitle={t('workOrderDetail.errorLoadingCascade', 'Error cargando cascada documental')}><CascadeTreeView entityType="wo" entityId={id} /></SectionErrorBoundary>}
    </div>
  )
}

// ============================================================
// TAB: General
// ============================================================
function TabGeneral({ w, status }: { w: Record<string, unknown>; comps: Array<Record<string, unknown>>; status: string }) {
  const { t } = useTranslation()

  // Need local config since typeConfig/statusLabels/priorityLabels are in parent scope
  // For now we'll create them locally - alternativ would be to pass as props
  const getTypeLabel = (type: string) => {
    const typeMap: Record<string, string> = {
      mecanizado: t('workOrderDetail.mecanizado', 'Mecanizado'),
      afilado: t('workOrderDetail.afilado', 'Afilado'),
      reparacion: t('workOrderDetail.reparacion', 'Reparación'),
      compra: t('workOrderDetail.compra', 'Compra'),
      subcontratacion: t('workOrderDetail.subcontratacion', 'Subcontratacion'),
      montaje: t('workOrderDetail.montaje', 'Montaje'),
      preventive: t('workOrderDetail.preventive', 'Preventivo'),
      corrective: t('workOrderDetail.corrective', 'Correctivo'),
      predictive: t('workOrderDetail.predictive', 'Predictivo'),
      inspection: t('workOrderDetail.inspection', 'Inspección'),
    }
    return typeMap[type] || type
  }

  const getPriorityLabel = (priority: number) => {
    const priorityMap: Record<number, string> = {
      1: t('workOrderDetail.priorityCritical', 'Critica'),
      2: t('workOrderDetail.priorityHigh', 'Alta'),
      3: t('workOrderDetail.priorityMedium', 'Media'),
      4: t('workOrderDetail.priorityLow', 'Baja'),
      5: t('workOrderDetail.priorityMinimal', 'Minima'),
    }
    return priorityMap[priority] || ''
  }

  return (
    <div className="space-y-4">
      {/* Info grid */}
      <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
        <Card title={t('workOrderDetail.orderInformation', 'Información de la Orden')} icon={<ClipboardList size={18} />}>
          <dl className="grid grid-cols-2 gap-3 text-sm">
            <div><dt className="text-gray-600 dark:text-gray-300 text-xs">{t('workOrderDetail.number', 'Número')}</dt><dd className="font-medium text-gray-800 font-mono">{String(w.wo_number)}</dd></div>
            <div><dt className="text-gray-600 dark:text-gray-300 text-xs">{t('workOrderDetail.type', 'Tipo')}</dt><dd className="font-medium text-gray-800">{getTypeLabel(String(w.maintenance_type))}</dd></div>
            <div><dt className="text-gray-600 dark:text-gray-300 text-xs">{t('workOrderDetail.priority', 'Prioridad')}</dt><dd className="font-medium text-gray-800">{String(w.priority)} - {getPriorityLabel(Number(w.priority))}</dd></div>
            <div><dt className="text-gray-600 dark:text-gray-300 text-xs">{t('workOrderDetail.die', 'Troquel')}</dt><dd><EntityLink type="die" id={String(w.die_id || '')} label={String(w.die_number || '')} fallback={t('workOrderDetail.noDie', 'Sin troquel')} /></dd></div>
            {w.of_number ? <div><dt className="text-gray-600 dark:text-gray-300 text-xs">{t('workOrderDetail.parentOf', 'OF Padre')}</dt><dd><EntityLink type="manufacturing-order" id={String(w.of_id || '')} label={String(w.of_number || '')} /></dd></div> : null}
            <div><dt className="text-gray-600 dark:text-gray-300 text-xs">{t('workOrderDetail.assignedTo', 'Asignado a')}</dt><dd><EntityLink type="staff" id={w.assigned_to as string} label={w.assigned_to_name as string} fallback={t('workOrderDetail.unassigned', 'Sin asignar')} /></dd></div>
            <div><dt className="text-gray-600 dark:text-gray-300 text-xs">{t('workOrderDetail.scheduledDate', 'Fecha programada')}</dt><dd className="font-medium text-gray-800">{w.scheduled_date ? new Date(String(w.scheduled_date)).toLocaleDateString('es-ES') : '-'}</dd></div>
            <div><dt className="text-gray-600 dark:text-gray-300 text-xs">{t('workOrderDetail.start', 'Inicio')}</dt><dd className="font-medium text-gray-800">{w.started_at ? new Date(String(w.started_at)).toLocaleString('es-ES') : '-'}</dd></div>
            <div><dt className="text-gray-600 dark:text-gray-300 text-xs">{t('workOrderDetail.end', 'Fin')}</dt><dd className="font-medium text-gray-800">{w.completed_at ? new Date(String(w.completed_at)).toLocaleString('es-ES') : '-'}</dd></div>
          </dl>
        </Card>

        <Card title={t('workOrderDetail.description', 'Descripción')} icon={<FileText size={18} />}>
          <p className="text-sm text-gray-700 whitespace-pre-wrap">
            {String(w.description || t('workOrderDetail.noDescription', 'Sin Descripción'))}
          </p>
        </Card>
      </div>

      {/* Status flow */}
      <Card title={t('workOrderDetail.statusFlow', 'Flujo de Estado')}>
        <div className="flex items-center gap-1 text-xs overflow-x-auto pb-2">
          {['draft', 'assigned', 'in_progress', 'completed'].map((s, i) => {
            const statusLabelMap: Record<string, string> = {
              draft: t('workOrderDetail.statusDraft', 'Borrador'),
              assigned: t('workOrderDetail.statusAssigned', 'Asignada'),
              in_progress: t('workOrderDetail.statusInProgress', 'En Progreso'),
              completed: t('workOrderDetail.statusCompleted', 'Completada'),
            }
            const isActive = s === status
            const isPast = ['draft', 'assigned', 'in_progress', 'completed'].indexOf(status) > i
            const isCancelled = status === 'cancelled'
            return (
              <div key={s} className="flex items-center">
                {i > 0 && <div className={clsx('w-8 h-0.5', isPast ? 'bg-green-400' : 'bg-gray-200')} />}
                <div className={clsx('px-3 py-1.5 rounded-full font-medium whitespace-nowrap',
                  isCancelled && isActive ? 'bg-red-100 text-red-700' :
                  isActive ? 'bg-paver-blue text-white' :
                  isPast ? 'bg-green-100 text-green-700' :
                  'bg-gray-100 text-gray-500 dark:text-gray-400'
                )}>
                  {statusLabelMap[s] || s}
                </div>
              </div>
            )
          })}
          {status === 'on_hold' && (
            <>
              <div className="w-8 h-0.5 bg-yellow-300" />
              <div className="px-3 py-1.5 rounded-full font-medium bg-yellow-100 text-yellow-700 whitespace-nowrap">
                <Clock size={12} className="inline mr-1" />{t('workOrderDetail.statusOnHold', 'En Espera')}
              </div>
            </>
          )}
          {status === 'cancelled' && (
            <>
              <div className="w-8 h-0.5 bg-red-300" />
              <div className="px-3 py-1.5 rounded-full font-medium bg-red-100 text-red-700 whitespace-nowrap">
                <XCircle size={12} className="inline mr-1" />{t('workOrderDetail.statusCancelled', 'Cancelada')}
              </div>
            </>
          )}
        </div>
      </Card>

      {/* Root cause / Resolution for terminal states */}
      {(status === 'completed' || status === 'cancelled') && (
        <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
          <Card title={t('workOrderDetail.rootCause', 'Causa Raiz')}>
            <p className="text-sm text-gray-700 whitespace-pre-wrap">{String(w.root_cause || t('workOrderDetail.notSpecified', 'No especificada'))}</p>
          </Card>
          <Card title={status === 'cancelled' ? t('workOrderDetail.cancellationReason', 'Motivo Cancelacion') : t('workOrderDetail.resolution', 'Resolución')}>
            <p className="text-sm text-gray-700 whitespace-pre-wrap">{String(w.resolution || t('workOrderDetail.notSpecified', 'No especificada'))}</p>
          </Card>
        </div>
      )}
    </div>
  )
}

// ============================================================
// TAB: Operaciones (Fases editables)
// ============================================================
function TabOperaciones({ w }: { w: Record<string, unknown>; comps: Array<Record<string, unknown>> }) {
  const { t } = useTranslation()
  const { id: woId } = useParams<{ id: string }>()
  const { canWrite } = usePermissions()
  const { data: opsData, isLoading: opsLoading } = useWoOperations(woId || '')
  const createOp = useCreateWoOperation()
  const updateOp = useUpdateWoOperation()
  const deleteOp = useDeleteWoOperation()
  const reorderOps = useReorderWoOperations()
  const applyTpl = useApplyWoTemplate()

  const [editingOp, setEditingOp] = useState<string | null>(null)
  const [editForm, setEditForm] = useState<Record<string, unknown>>({})
  const [showAddModal, setShowAddModal] = useState(false)
  const [showEditModal, setShowEditModal] = useState(false)
  const [showTemplateModal, setShowTemplateModal] = useState(false)
  const [newOpName, setNewOpName] = useState('')
  const [newOpMinutes, setNewOpMinutes] = useState('')
  const [templates, setTemplates] = useState<Array<Record<string, unknown>>>([])
  const [selectedTemplateId, setSelectedTemplateId] = useState('')
  const [selectedTemplateDetail, setSelectedTemplateDetail] = useState<Record<string, unknown> | null>(null)
  const [clearOnApply, setClearOnApply] = useState(true)

  const ops = (opsData as Array<Record<string, unknown>>) || []
  const woStatus = String(w.status)
  const isEditable = canWrite('maintenance') && !['completed', 'cancelled'].includes(woStatus)

  const opStatusColors: Record<string, string> = {
    pendiente: 'bg-gray-100 text-gray-600',
    asignada: 'bg-blue-100 text-blue-800',
    en_progreso: 'bg-indigo-100 text-indigo-800',
    pausada: 'bg-yellow-100 text-yellow-800',
    completada: 'bg-green-100 text-green-800',
    cancelada: 'bg-red-100 text-red-800',
  }

  const opStatusLabels: Record<string, string> = {
    pendiente: t('workOrderDetail.opStatusPending', 'Pendiente'),
    asignada: t('workOrderDetail.opStatusAssigned', 'Asignada'),
    en_progreso: t('workOrderDetail.opStatusInProgress', 'En Curso'),
    pausada: t('workOrderDetail.opStatusPaused', 'Pausada'),
    completada: t('workOrderDetail.opStatusCompleted', 'Completado'),
    cancelada: t('workOrderDetail.opStatusCancelled', 'Cancelado'),
  }

  const totalEstimated = ops.reduce((sum, op) => sum + Number(op.estimated_minutes || 0), 0)
  const totalActual = ops.reduce((sum, op) => sum + Number(op.actual_minutes || 0), 0)

  // Helper: Semáforo horas reales vs estimadas
  const getTimeStatusColor = (estimated: number | null, actual: number | null): string => {
    if (!actual || !estimated || estimated === 0) return 'bg-gray-300'
    const ratio = actual / estimated
    if (ratio <= 1.1) return 'bg-green-500'      // Verde: <= +10%
    if (ratio <= 1.3) return 'bg-yellow-500'     // Amarillo: <= +30%
    return 'bg-red-500'                          // Rojo: > +30%
  }

  const loadTemplates = useCallback(async () => {
    try {
      const res = await machiningTemplatesApi.list()
      const items = normalizeApiList(res)
      setTemplates(items as Array<Record<string, unknown>>)
    } catch { /* silent */ }
  }, [])

  useEffect(() => {
    if (showTemplateModal) loadTemplates()
  }, [showTemplateModal, loadTemplates])

  // Load template detail (with phases) when a template is selected
  useEffect(() => {
    if (!selectedTemplateId) {
      setSelectedTemplateDetail(null)
      return
    }
    machiningTemplatesApi.get(selectedTemplateId)
      .then(res => setSelectedTemplateDetail(res as Record<string, unknown>))
      .catch(() => setSelectedTemplateDetail(null))
  }, [selectedTemplateId])

  const handleStartEdit = (op: Record<string, unknown>) => {
    setEditingOp(String(op.id))
    setEditForm({
      operation_name: op.operation_name || '',
      estimated_minutes: op.estimated_minutes,
      machine_id: op.machine_id || '',
      assigned_operator_id: op.assigned_operator_id || '',
      notes: op.notes || '',
    })
    setShowEditModal(true)
  }

  const handleSaveEdit = () => {
    if (!woId || !editingOp) return
    updateOp.mutate({ woId, opId: editingOp, data: editForm }, {
      onSuccess: () => {
        setEditingOp(null)
        setShowEditModal(false)
      },
    })
  }

  const handleAddOperation = () => {
    if (!woId || !newOpName.trim()) return
    const maxSeq = ops.length > 0 ? Math.max(...ops.map(o => Number(o.sequence_order || 0))) : 0
    createOp.mutate({
      woId,
      data: {
        operation_name: newOpName.trim(),
        estimated_minutes: newOpMinutes ? Number(newOpMinutes) : null,
        sequence_order: maxSeq + 1,
      }
    }, {
      onSuccess: () => {
        setShowAddModal(false)
        setNewOpName('')
        setNewOpMinutes('')
      },
    })
  }

  const handleDelete = (opId: string, opName: string) => {
    if (!woId) return
    if (!confirm(t('workOrderDetail.confirmDeletePhase', `Eliminar fase "${opName}"?`))) return
    deleteOp.mutate({ woId, opId })
  }

  const handleMoveUp = (idx: number) => {
    if (idx <= 0 || !woId) return
    const newOps = [...ops]
    const reordered = [
      { operation_id: String(newOps[idx].id), sequence_order: Number(newOps[idx - 1].sequence_order) },
      { operation_id: String(newOps[idx - 1].id), sequence_order: Number(newOps[idx].sequence_order) },
    ]
    reorderOps.mutate({ woId, operations: reordered })
  }

  const handleMoveDown = (idx: number) => {
    if (idx >= ops.length - 1 || !woId) return
    const newOps = [...ops]
    const reordered = [
      { operation_id: String(newOps[idx].id), sequence_order: Number(newOps[idx + 1].sequence_order) },
      { operation_id: String(newOps[idx + 1].id), sequence_order: Number(newOps[idx].sequence_order) },
    ]
    reorderOps.mutate({ woId, operations: reordered })
  }

  const handleApplyTemplate = () => {
    if (!woId || !selectedTemplateId) return
    applyTpl.mutate({ woId, templateId: selectedTemplateId, clearExisting: clearOnApply }, {
      onSuccess: () => {
        setShowTemplateModal(false)
        setSelectedTemplateId('')
        setSelectedTemplateDetail(null)
      },
    })
  }

  const isMetrologia = (name: string) => name.toLowerCase().includes('metrolog')

  if (opsLoading) {
    return (
      <Card title={t('workOrderDetail.operations', 'Operaciones')} icon={<Cog size={18} />}>
        <div className="animate-pulse space-y-3">
          {[1, 2, 3].map(i => <div key={i} className="h-12 bg-gray-100 rounded-lg" />)}
        </div>
      </Card>
    )
  }

  return (
    <div className="space-y-4">
      {/* Action bar */}
      {isEditable && (
        <div className="flex gap-2 flex-wrap">
          <Button variant="primary" size="sm" icon={<Plus size={14} />} onClick={() => setShowAddModal(true)}>
            {t('workOrderDetail.addPhase', 'Anadir Fase')}
          </Button>
          <Button variant="secondary" size="sm" icon={<FileStack size={14} />} onClick={() => setShowTemplateModal(true)}>
            {t('workOrderDetail.applyTemplate', 'Aplicar Plantilla')}
          </Button>
        </div>
      )}

      {/* Operations table */}
      <Card title={`${t('workOrderDetail.phasesOperations', 'Fases / Operaciones')} (${ops.length})`} icon={<Cog size={18} />}>
        {ops.length === 0 ? (
          <div className="text-center py-8 text-gray-500 dark:text-gray-400">
            <Cog size={32} className="mx-auto mb-2 opacity-50" />
            <p className="text-sm">{t('workOrderDetail.noPhases', 'Sin fases registradas')}</p>
            {isEditable && <p className="text-xs mt-1">{t('workOrderDetail.useTemplateHint', 'Usa "Aplicar Plantilla" para cargar fases automaticamente')}</p>}
          </div>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="border-b border-gray-200 text-left">
                  <th className="py-2 px-2 text-gray-600 dark:text-gray-300 font-medium text-xs w-10">#</th>
                  <th className="py-2 px-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('workOrderDetail.phase', 'Fase')}</th>
                  <th className="py-2 px-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('workOrderDetail.machine', 'Maquina')}</th>
                  <th className="py-2 px-2 text-gray-600 dark:text-gray-300 font-medium text-xs text-right">{t('workOrderDetail.estimatedMin', 'Est. (min)')}</th>
                  <th className="py-2 px-2 text-gray-600 dark:text-gray-300 font-medium text-xs text-right">{t('workOrderDetail.actualMin', 'Real (min)')}</th>
                  <th className="py-2 px-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('workOrderDetail.status', 'Estado')}</th>
                  {isEditable && <th className="py-2 px-2 text-gray-600 dark:text-gray-300 font-medium text-xs w-32">{t('workOrderDetail.actions', 'Acciónes')}</th>}
                </tr>
              </thead>
              <tbody>
                {ops.map((op, idx) => {
                  const opId = String(op.id)
                  const opStatus = String(op.status || 'pendiente')
                  const opName = String(op.operation_name || `Fase ${idx + 1}`)
                  const isNonDeletable = isMetrologia(opName)

                  return (
                    <tr key={opId} className="border-b border-gray-50 hover:bg-gray-50/50">
                      <td className="py-2 px-2 text-gray-500 dark:text-gray-400 font-mono text-xs">{Number(op.sequence_order || idx + 1)}</td>
                      <td className="py-2 px-2">
                        <div>
                          <span className="font-medium text-gray-800">{opName}</span>
                          {isNonDeletable && (
                            <span className="ml-1.5 px-1.5 py-0.5 rounded text-[10px] bg-purple-50 text-purple-600 font-medium">{t('workOrderDetail.mandatory', 'Obligatoria')}</span>
                          )}
                          {op.notes ? <p className="text-xs text-gray-500 dark:text-gray-400 mt-0.5 truncate max-w-[200px]">{String(op.notes)}</p> : null}
                        </div>
                      </td>
                      <td className="py-2 px-2 text-xs text-gray-600">{String(op.machine_name || '-')}</td>
                      <td className="py-2 px-2 text-right font-mono text-xs">
                        {op.estimated_minutes != null ? Number(op.estimated_minutes).toFixed(0) : '-'}
                      </td>
                      <td className="py-2 px-2 text-right font-mono text-xs">
                        <div className="flex items-center justify-end gap-1.5">
                          <span>{op.actual_minutes != null ? Number(op.actual_minutes).toFixed(0) : '-'}</span>
                          <div
                            className={clsx(
                              'w-3 h-3 rounded-full',
                              getTimeStatusColor(
                                op.estimated_minutes ? Number(op.estimated_minutes) : null,
                                op.actual_minutes ? Number(op.actual_minutes) : null
                              )
                            )}
                            title={
                              op.estimated_minutes && op.actual_minutes
                                ? `Real vs Est: ${((Number(op.actual_minutes) / Number(op.estimated_minutes)) * 100 - 100).toFixed(0)}%`
                                : undefined
                            }
                          />
                        </div>
                      </td>
                      <td className="py-2 px-2">
                        <span className={clsx('px-2 py-0.5 rounded-full text-xs font-medium', opStatusColors[opStatus] || 'bg-gray-100 text-gray-600')}>
                          {opStatusLabels[opStatus] || opStatus}
                        </span>
                      </td>
                      {isEditable && (
                        <td className="py-2 px-2">
                          <div className="flex items-center gap-1">
                            <button onClick={() => handleStartEdit(op)} className="p-1 hover:bg-blue-50 rounded text-blue-500" title={t('workOrderDetail.edit')}>
                              <Cog size={14} />
                            </button>
                            <button onClick={() => handleMoveUp(idx)} disabled={idx === 0} className="p-1 hover:bg-gray-100 rounded text-gray-500 dark:text-gray-400 disabled:opacity-30" title={t('workOrderDetail.moveUp')}>
                              <ArrowUp size={14} />
                            </button>
                            <button onClick={() => handleMoveDown(idx)} disabled={idx === ops.length - 1} className="p-1 hover:bg-gray-100 rounded text-gray-500 dark:text-gray-400 disabled:opacity-30" title={t('workOrderDetail.moveDown')}>
                              <ArrowDown size={14} />
                            </button>
                            {!isNonDeletable && opStatus !== 'completada' && (
                              <button onClick={() => handleDelete(opId, opName)} className="p-1 hover:bg-red-50 rounded text-red-400" title={t('workOrderDetail.delete')}>
                                <Trash2 size={14} />
                              </button>
                            )}
                          </div>
                        </td>
                      )}
                    </tr>
                  )
                })}
              </tbody>
              <tfoot>
                <tr className="border-t border-gray-200 font-medium">
                  <td colSpan={3} className="py-2 px-2 text-sm text-gray-700">{t('workOrderDetail.total', 'Total')}</td>
                  <td className="py-2 px-2 text-right font-mono text-sm">{totalEstimated.toFixed(0)}</td>
                  <td className="py-2 px-2 text-right font-mono text-sm">{totalActual > 0 ? totalActual.toFixed(0) : '-'}</td>
                  <td colSpan={isEditable ? 2 : 1} className="py-2 px-2 text-xs text-gray-600 dark:text-gray-300">
                    {totalEstimated > 0 && `${(totalEstimated / 60).toFixed(1)} h estimadas`}
                  </td>
                </tr>
              </tfoot>
            </table>
          </div>
        )}
      </Card>

      {/* Add operation modal */}
      {showAddModal && (
        <div className="fixed inset-0 bg-black/30 flex items-center justify-center z-50">
          <div className="bg-white rounded-xl shadow-xl p-6 w-full max-w-md">
            <h3 className="text-lg font-semibold text-gray-800 mb-4">{t('workOrderDetail.addPhase', 'Anadir Fase')}</h3>
            <div className="space-y-3">
              <div>
                <label className="text-sm text-gray-600 block mb-1">{t('workOrderDetail.phaseName', 'Nombre de la fase *')}</label>
                <input
                  className="w-full border border-gray-200 rounded-lg px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20"
                  value={newOpName}
                  onChange={e => setNewOpName(e.target.value)}
                  placeholder={t('workOrderDetail.phaseExample', 'Ej: Desbaste CNC, Rectificado, EDM hilo...')}
                />
              </div>
              <div>
                <label className="text-sm text-gray-600 block mb-1">{t('workOrderDetail.estimatedTime', 'Tiempo estimado (min)')}</label>
                <input
                  type="number"
                  className="w-full border border-gray-200 rounded-lg px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20"
                  value={newOpMinutes}
                  onChange={e => setNewOpMinutes(e.target.value)}
                  placeholder="120"
                />
              </div>
            </div>
            <div className="flex gap-2 justify-end mt-5">
              <Button variant="ghost" size="sm" onClick={() => setShowAddModal(false)}>{t('common.cancel', 'Cancelar')}</Button>
              <Button variant="primary" size="sm" disabled={!newOpName.trim()} loading={createOp.isPending} onClick={handleAddOperation}>
                {t('workOrderDetail.createPhase', 'Crear Fase')}
              </Button>
            </div>
          </div>
        </div>
      )}

      {/* Apply template modal */}
      {showTemplateModal && (
        <div className="fixed inset-0 bg-black/30 flex items-center justify-center z-50">
          <div className="bg-white rounded-xl shadow-xl p-6 w-full max-w-lg max-h-[90vh] overflow-y-auto">
            <div className="flex items-start justify-between mb-4">
              <div>
                <h3 className="text-lg font-semibold text-gray-800">{t('workOrderDetail.applyTemplate', 'Aplicar Plantilla de Mecanizado')}</h3>
                <p className="text-xs text-gray-600 dark:text-gray-300 mt-0.5">{t('workOrderDetail.applyTemplateHint', 'Las fases de la plantilla se copiarán en esta OT y serán editables')}</p>
              </div>
              <button onClick={() => setShowTemplateModal(false)} className="p-1 hover:bg-gray-100 rounded text-gray-500 dark:text-gray-400">
                <X size={20} />
              </button>
            </div>
            <div className="space-y-3">
              <div>
                <label className="text-sm text-gray-600 block mb-1">{t('workOrderDetail.template', 'Plantilla')}</label>
                {templates.length === 0 ? (
                  <EmptyDropdownNotice
                    entity="plantillas de mecanizado"
                    masterPath="/machining-templates"
                    hint="Crea plantillas para aplicarlas a esta OT"
                  />
                ) : (
                <select
                  className="w-full border border-gray-200 rounded-lg px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20"
                  value={selectedTemplateId}
                  onChange={e => setSelectedTemplateId(e.target.value)}
                >
                  <option value="">{t('workOrderDetail.selectTemplate', 'Selecciónar plantilla...')}</option>
                  {templates.map(tmpl => (
                    <option key={String(tmpl.id)} value={String(tmpl.id)}>
                      {String(tmpl.template_name || tmpl.template_code)} — {String(tmpl.component_category || '')}
                      {tmpl.total_phases ? ` (${String(tmpl.total_phases)} fases)` : ''}
                    </option>
                  ))}
                </select>
                )}
              </div>

              {/* EntityLink to template */}
              {selectedTemplateId && (
                <div className="flex items-center gap-1.5 text-xs text-gray-500 dark:text-gray-400">
                  <span>{t('workOrderDetail.viewTemplate', 'Ver plantilla')}:</span>
                  <EntityLink
                    type="machining-template"
                    id={selectedTemplateId}
                    label={String(templates.find(t => String(t.id) === selectedTemplateId)?.template_name || selectedTemplateId)}
                    className="text-xs"
                  />
                </div>
              )}

              {/* Phase preview */}
              {selectedTemplateDetail && Array.isArray((selectedTemplateDetail as Record<string, unknown>).phases) && (
                <div className="border border-gray-200 rounded-lg overflow-hidden">
                  <div className="flex items-center justify-between px-3 py-2 bg-gray-50 border-b border-gray-200">
                    <span className="text-xs font-semibold text-gray-600 uppercase tracking-wide">
                      {t('workOrderDetail.templatePhasePreview', 'Fases que se copiarán')}
                    </span>
                    <div className="flex items-center gap-2 text-xs text-gray-600 dark:text-gray-300">
                      <Clock size={11} />
                      {((selectedTemplateDetail as Record<string, unknown>).phases as Array<Record<string, unknown>>)
                        .reduce((s, p) => s + Number(p.estimated_minutes || 0), 0)} min
                    </div>
                  </div>
                  <div className="divide-y divide-gray-100 max-h-48 overflow-y-auto">
                    {((selectedTemplateDetail as Record<string, unknown>).phases as Array<Record<string, unknown>>).map((phase, idx) => (
                      <div key={idx} className="px-3 py-2 flex items-center gap-3 text-sm">
                        <span className="text-gray-500 dark:text-gray-400 w-5 text-right font-mono text-xs">{String(phase.phase_order || idx + 1)}</span>
                        <span className="text-gray-800 flex-1">{String(phase.phase_name || '')}</span>
                        {!!phase.is_mandatory && (
                          <span className="px-1.5 py-0.5 rounded text-[10px] bg-purple-50 text-purple-600 font-medium">
                            {t('workOrderDetail.mandatory', 'Obligatoria')}
                          </span>
                        )}
                        <span className="text-xs text-gray-500 dark:text-gray-400 whitespace-nowrap">
                          {String(phase.estimated_minutes || 0)} min
                        </span>
                      </div>
                    ))}
                  </div>
                </div>
              )}

              <label className="flex items-center gap-2 text-sm text-gray-600 cursor-pointer">
                <input
                  type="checkbox"
                  checked={clearOnApply}
                  onChange={e => setClearOnApply(e.target.checked)}
                  className="rounded border-gray-300"
                />
                {t('workOrderDetail.replaceExistingPhases', 'Reemplazar fases existentes (no completadas)')}
              </label>
            </div>
            <div className="flex gap-2 justify-end mt-5">
              <Button variant="ghost" size="sm" onClick={() => { setShowTemplateModal(false); setSelectedTemplateId(''); setSelectedTemplateDetail(null) }}>{t('common.cancel', 'Cancelar')}</Button>
              <Button variant="primary" size="sm" disabled={!selectedTemplateId} loading={applyTpl.isPending} onClick={handleApplyTemplate}>
                {t('workOrderDetail.apply', 'Aplicar')}
              </Button>
            </div>
          </div>
        </div>
      )}

      {/* Edit operation modal */}
      {showEditModal && editingOp && (
        <EditOperationModal
          operation={ops.find(o => String(o.id) === editingOp)}
          editForm={editForm}
          setEditForm={setEditForm}
          onSave={handleSaveEdit}
          onCancel={() => {
            setEditingOp(null)
            setShowEditModal(false)
          }}
          isLoading={updateOp.isPending}
        />
      )}
    </div>
  )
}

// ============================================================
// TAB: Hoja de Mantenimiento
// ============================================================
function TabMantenimiento({ woId, status }: { woId: string; status: string }) {
  const { t } = useTranslation()
  const { data: sheet, isLoading } = useMaintenanceSheet(woId)
  const addAction = useAddWoComponentAction()
  const [selectedDefId, setSelectedDefId] = useState<string | null>(null)
  const [actionForm, setActionForm] = useState<{
    action_type: string
    component_instance_id: string
    old_instance_id: string
    old_instance_destination: string
    notes: string
  }>({ action_type: '', component_instance_id: '', old_instance_id: '', old_instance_destination: '', notes: '' })

  const isEditable = status === 'in_progress'
  const s = sheet as Record<string, unknown> | undefined
  const components = (s?.components as Array<Record<string, unknown>>) || []

  if (isLoading) {
    return (
      <Card title={t('workOrderDetail.maintenanceSheet', 'Hoja de Mantenimiento')} icon={<Wrench size={18} />}>
        <div className="animate-pulse space-y-3">
          {[1, 2, 3, 4].map(i => <div key={i} className="h-16 bg-gray-100 rounded-lg" />)}
        </div>
      </Card>
    )
  }

  if (!s) {
    return (
      <Card title={t('workOrderDetail.maintenanceSheet', 'Hoja de Mantenimiento')} icon={<Wrench size={18} />}>
        <p className="text-sm text-gray-500 dark:text-gray-400 text-center py-8">{t('workOrderDetail.failedLoadMaintenance', 'No se pudo cargar la hoja de mantenimiento')}</p>
      </Card>
    )
  }

  const handleOpenAction = (defId: string, comp: Record<string, unknown>) => {
    setSelectedDefId(defId)
    setActionForm({
      action_type: 'inspected',
      component_instance_id: '',
      old_instance_id: comp.instance_id ? String(comp.instance_id) : '',
      old_instance_destination: 'sharpening',
      notes: '',
    })
  }

  const handleSubmitAction = () => {
    if (!selectedDefId || !actionForm.action_type) return
    const payload: Record<string, unknown> = {
      component_def_id: selectedDefId,
      action_type: actionForm.action_type,
      quantity: 1,
      notes: actionForm.notes || null,
    }
    if (actionForm.component_instance_id) payload.component_instance_id = actionForm.component_instance_id
    if (actionForm.old_instance_id && ['replaced', 'removed'].includes(actionForm.action_type)) {
      payload.old_instance_id = actionForm.old_instance_id
      payload.old_instance_destination = actionForm.old_instance_destination || 'sharpening'
    }
    addAction.mutate({ woId, data: payload }, {
      onSuccess: () => setSelectedDefId(null),
    })
  }

  const categoryColors: Record<string, string> = {
    punch: 'bg-blue-100 text-blue-800 border-blue-300',
    die: 'bg-red-100 text-red-800 border-red-300',
    spring: 'bg-green-100 text-green-800 border-green-300',
    guide: 'bg-purple-100 text-purple-800 border-purple-300',
    ejector: 'bg-orange-100 text-orange-800 border-orange-300',
    cutting_edge: 'bg-amber-100 text-amber-800 border-amber-300',
    stripper: 'bg-cyan-100 text-cyan-800 border-cyan-300',
    holder: 'bg-slate-100 text-slate-800 border-slate-300',
  }

  const categoryLabels: Record<string, string> = {
    punch: t('workOrderDetail.catPunch', 'Punzon'),
    die: t('workOrderDetail.catDie', 'Matriz'),
    spring: t('workOrderDetail.catSpring', 'Muelle'),
    guide: t('workOrderDetail.catGuide', 'Guia'),
    ejector: t('workOrderDetail.catEjector', 'Expulsor'),
    cutting_edge: t('workOrderDetail.catCuttingEdge', 'Filo corte'),
    stripper: t('workOrderDetail.catStripper', 'Pisador'),
    holder: t('workOrderDetail.catHolder', 'Portante'),
  }

  const actionLabels: Record<string, string> = {
    installed: t('workOrderDetail.actionInstalled', 'Instalado'),
    removed: t('workOrderDetail.actionRemoved', 'Retirado'),
    replaced: t('workOrderDetail.actionReplaced', 'Sustituido'),
    inspected: t('workOrderDetail.actionInspected', 'Inspecciónado'),
    ground: t('workOrderDetail.actionGround', 'Afilado'),
    reconditioned: t('workOrderDetail.actionReconditioned', 'Reacondiciónado'),
    adjusted: t('workOrderDetail.actionAdjusted', 'Ajustado'),
  }

  const actionIcons: Record<string, string> = {
    installed: '🔧', removed: '📤', replaced: '🔄',
    inspected: '🔍', ground: '⚙️', reconditioned: '🛠️', adjusted: '📐',
  }

  const instanceStatusLabels: Record<string, { label: string; css: string }> = {
    installed: { label: t('workOrderDetail.instStatusInstalled', 'Montado'), css: 'bg-green-100 text-green-800 border-green-300' },
    in_stock: { label: t('workOrderDetail.instStatusInStock', 'En stock'), css: 'bg-blue-100 text-blue-800 border-blue-300' },
    in_rework: { label: t('workOrderDetail.instStatusInRework', 'En reacondic.'), css: 'bg-yellow-100 text-yellow-800 border-yellow-300' },
    discarded: { label: t('workOrderDetail.instStatusDiscarded', 'Descartado'), css: 'bg-red-100 text-red-800 border-red-300' },
    quality_hold: { label: t('workOrderDetail.instStatusQualityHold', 'Retenido calidad'), css: 'bg-orange-100 text-orange-800 border-orange-300' },
  }

  // Calcular resumen
  const totalComps = components.length
  const withInstance = components.filter(c => !!c.instance_id).length
  const withoutInstance = totalComps - withInstance
  const totalActions = components.reduce((sum, c) => sum + ((c.actions as Array<unknown>) || []).length, 0)

  return (
    <div className="space-y-4" data-tour="maint-sheet">
      {/* Cabecera con resumen */}
      <Card title={`${t('workOrderDetail.die', 'Troquel')} ${String(s.die_number)} — ${t('workOrderDetail.maintenanceSheet', 'Hoja de Mantenimiento')}`} icon={<Wrench size={18} />}>
        <div className="flex flex-wrap gap-4 mb-2">
          <div className="flex items-center gap-2">
            <span className="text-xs text-gray-600 dark:text-gray-300">{t('workOrderDetail.woLabel', 'OT')}:</span>
            <span className="text-sm font-mono font-medium text-gray-800">{String(s.wo_number)}</span>
          </div>
          <div className="flex items-center gap-2">
            <span className="text-xs text-gray-600 dark:text-gray-300">{t('workOrderDetail.status', 'Estado')}:</span>
            <Badge value={status} type="wo-status" />
          </div>
        </div>
        <div className="grid grid-cols-2 sm:grid-cols-4 gap-3 mt-3" data-tour="maint-summary">
          <div className="bg-gray-50 rounded-lg p-3 text-center">
            <p className="text-2xl font-bold text-gray-800">{totalComps}</p>
            <p className="text-xs text-gray-600 dark:text-gray-300">{t('workOrderDetail.positions', 'Posiciónes')}</p>
          </div>
          <div className="bg-green-50 rounded-lg p-3 text-center">
            <p className="text-2xl font-bold text-green-700">{withInstance}</p>
            <p className="text-xs text-gray-600 dark:text-gray-300">{t('workOrderDetail.withInstalledPiece', 'Con pieza montada')}</p>
          </div>
          <div className={clsx('rounded-lg p-3 text-center', withoutInstance > 0 ? 'bg-red-50' : 'bg-gray-50')}>
            <p className={clsx('text-2xl font-bold', withoutInstance > 0 ? 'text-red-700' : 'text-gray-500 dark:text-gray-400')}>{withoutInstance}</p>
            <p className="text-xs text-gray-600 dark:text-gray-300">{t('workOrderDetail.withoutPiece', 'Sin pieza')}</p>
          </div>
          <div className="bg-blue-50 rounded-lg p-3 text-center">
            <p className="text-2xl font-bold text-blue-700">{totalActions}</p>
            <p className="text-xs text-gray-600 dark:text-gray-300">{t('workOrderDetail.actionsPerformed', 'Acciónes realizadas')}</p>
          </div>
        </div>
      </Card>

      {/* Lista de componentes */}
      <div className="space-y-3" data-tour="maint-components">
        {components.map((comp) => {
          const defId = String(comp.component_def_id)
          const cat = String(comp.component_category || 'other')
          const actions = (comp.actions as Array<Record<string, unknown>>) || []
          const hasInstance = !!comp.instance_id
          const isSelected = selectedDefId === defId
          const instStatus = String(comp.instance_status || '')
          const stCfg = instanceStatusLabels[instStatus]

          // Alertas visuales
          const regrindCount = comp.regrind_count != null ? Number(comp.regrind_count) : 0
          const maxRegrinds = comp.max_regrind_cycles != null ? Number(comp.max_regrind_cycles) : null
          const currentLen = comp.current_length_mm != null ? Number(comp.current_length_mm) : null
          const minSafeLen = comp.min_safe_length_mm != null ? Number(comp.min_safe_length_mm) : null
          const nearRegrindLimit = maxRegrinds != null && regrindCount >= maxRegrinds - 1
          const nearLengthLimit = currentLen != null && minSafeLen != null && currentLen <= minSafeLen * 1.1
          const isAlert = nearRegrindLimit || nearLengthLimit

          return (
            <div key={defId} className={clsx(
              'bg-white border rounded-xl shadow-sm overflow-hidden transition-shadow',
              isAlert && 'border-amber-400 shadow-amber-100',
              isSelected && 'ring-2 ring-blue-400',
            )} data-tour="maint-component-card">
              {/* Cabecera del componente */}
              <div className="px-4 py-3 flex items-start justify-between gap-3">
                <div className="flex-1 min-w-0">
                  {/* Fila 1: Posición + Categoria + Estado */}
                  <div className="flex items-center gap-2 flex-wrap mb-2">
                    <span className="text-sm font-mono font-bold bg-gray-800 text-white px-2.5 py-0.5 rounded">
                      {String(comp.position_code)}
                    </span>
                    <span className={clsx('text-xs px-2 py-0.5 rounded-full font-medium border', categoryColors[cat] || 'bg-gray-100 text-gray-600 border-gray-300')}>
                      {categoryLabels[cat] || cat}
                    </span>
                    {hasInstance && stCfg && (
                      <span className={clsx('text-xs px-2 py-0.5 rounded-full font-medium border', stCfg.css)}>
                        {stCfg.label}
                      </span>
                    )}
                    {isAlert && (
                      <span className="text-xs px-2 py-0.5 rounded-full font-medium bg-amber-100 text-amber-800 border border-amber-300 animate-pulse">
                        ⚠ {t('workOrderDetail.wearAlert', 'Alerta desgaste')}
                      </span>
                    )}
                  </div>

                  {/* Fila 2: Datos de la instancia montada */}
                  {hasInstance ? (
                    <div className="bg-gray-50 rounded-lg p-3 space-y-2">
                      {/* Identificacion */}
                      <div className="flex items-center gap-3 flex-wrap">
                        <div>
                          <span className="text-[10px] uppercase tracking-wider text-gray-500 dark:text-gray-400">{t('workOrderDetail.barcode', 'Código barras')}</span>
                          <p className="text-sm font-mono font-bold text-gray-900">{String(comp.barcode_id)}</p>
                        </div>
                        {comp.manufacturing_batch != null && (
                          <div>
                            <span className="text-[10px] uppercase tracking-wider text-gray-500 dark:text-gray-400">{t('workOrderDetail.batch', 'Lote')}</span>
                            <p className="text-sm font-mono font-semibold text-indigo-700">{String(comp.manufacturing_batch)}</p>
                          </div>
                        )}
                        {comp.serial_number != null && (
                          <div>
                            <span className="text-[10px] uppercase tracking-wider text-gray-500 dark:text-gray-400">{t('workOrderDetail.serialNumber', 'N/S')}</span>
                            <p className="text-sm font-mono text-gray-700">{String(comp.serial_number)}</p>
                          </div>
                        )}
                      </div>
                      {/* Metricas */}
                      <div className="grid grid-cols-2 sm:grid-cols-4 gap-2">
                        {currentLen != null && (
                          <div className={clsx('rounded-md px-2 py-1.5', nearLengthLimit ? 'bg-red-50 border border-red-200' : 'bg-white border border-gray-200')}>
                            <span className="text-[10px] uppercase tracking-wider text-gray-500 dark:text-gray-400 block">{t('workOrderDetail.length', 'Longitud')}</span>
                            <span className={clsx('text-sm font-bold', nearLengthLimit ? 'text-red-700' : 'text-gray-800')}>
                              {currentLen.toFixed(2)} mm
                            </span>
                            {minSafeLen != null && (
                              <span className="text-[10px] text-gray-500 dark:text-gray-400 block">min: {minSafeLen.toFixed(2)}</span>
                            )}
                          </div>
                        )}
                        <div className={clsx('rounded-md px-2 py-1.5', nearRegrindLimit ? 'bg-red-50 border border-red-200' : 'bg-white border border-gray-200')}>
                          <span className="text-[10px] uppercase tracking-wider text-gray-500 dark:text-gray-400 block">{t('workOrderDetail.sharpened', 'Afilados')}</span>
                          <span className={clsx('text-sm font-bold', nearRegrindLimit ? 'text-red-700' : 'text-gray-800')}>
                            {regrindCount}{maxRegrinds != null ? ` / ${maxRegrinds}` : ''}
                          </span>
                        </div>
                        {comp.total_strokes != null && (
                          <div className="bg-white border border-gray-200 rounded-md px-2 py-1.5">
                            <span className="text-[10px] uppercase tracking-wider text-gray-500 dark:text-gray-400 block">{t('workOrderDetail.strokes', 'Golpes')}</span>
                            <span className="text-sm font-bold text-gray-800">{Number(comp.total_strokes).toLocaleString('es-ES')}</span>
                          </div>
                        )}
                        {comp.installed_at != null && (
                          <div className="bg-white border border-gray-200 rounded-md px-2 py-1.5">
                            <span className="text-[10px] uppercase tracking-wider text-gray-500 dark:text-gray-400 block">{t('workOrderDetail.installed', 'Montado')}</span>
                            <span className="text-xs text-gray-700">{new Date(String(comp.installed_at)).toLocaleDateString('es-ES')}</span>
                          </div>
                        )}
                      </div>
                    </div>
                  ) : (
                    <div className="bg-red-50 border border-red-200 rounded-lg p-3">
                      <p className="text-sm text-red-700 font-medium">⚠ {t('workOrderDetail.noPieceInstalled', 'Sin pieza montada en esta posición')}</p>
                      <p className="text-xs text-red-500 mt-0.5">{t('workOrderDetail.requiresInstallation', 'Requiere instalación antes de producir')}</p>
                    </div>
                  )}
                </div>

                {/* Columna derecha: stock + boton acción */}
                <div className="flex flex-col items-end gap-2 flex-shrink-0">
                  <div className={clsx('text-xs px-3 py-1 rounded-full font-medium border',
                    Number(comp.stock_available) > 0 ? 'bg-green-50 text-green-700 border-green-300' : 'bg-red-50 text-red-700 border-red-300'
                  )}>
                    {t('workOrderDetail.stock', 'Stock')}: {String(comp.stock_available)}
                  </div>
                  {isEditable && (
                    <button
                      onClick={() => isSelected ? setSelectedDefId(null) : handleOpenAction(defId, comp)}
                      className={clsx('px-4 py-2 rounded-lg text-sm font-semibold transition-all',
                        isSelected
                          ? 'bg-gray-200 text-gray-600 hover:bg-gray-300'
                          : 'bg-paver-blue text-white hover:bg-blue-700 shadow-sm hover:shadow'
                      )}
                      data-tour="maint-action-btn"
                    >
                      {isSelected ? `✕ ${t('workOrderDetail.close', 'Cerrar')}` : `✎ ${t('workOrderDetail.noteAction', 'Anotar acción')}`}
                    </button>
                  )}
                </div>
              </div>

              {/* Historial de acciónes en esta OT */}
              {actions.length > 0 && (
                <div className="border-t bg-gray-50 px-4 py-3" data-tour="maint-action-history">
                  <p className="text-xs font-semibold text-gray-600 mb-2 uppercase tracking-wider">{t('workOrderDetail.actionsInThisWO', 'Acciónes en esta OT')}</p>
                  <div className="space-y-1.5">
                    {actions.map((a, i) => (
                      <div key={i} className="flex items-center gap-2 bg-white rounded-lg px-3 py-2 border border-gray-100">
                        <span className="text-base">{actionIcons[String(a.action_type)] || '📋'}</span>
                        <span className="text-sm font-semibold text-gray-800">
                          {actionLabels[String(a.action_type)] || String(a.action_type)}
                        </span>
                        {a.notes != null && (
                          <span className="text-xs text-gray-600 dark:text-gray-300 italic truncate max-w-[200px]" title={t('workOrderDetail.notes', String(a.notes) || 'Notas')}>
                            — {String(a.notes)}
                          </span>
                        )}
                        <span className="ml-auto text-xs text-gray-500 dark:text-gray-400 whitespace-nowrap flex items-center gap-1">
                          {a.created_by_name != null && <EntityLink type="staff" id={a.created_by as string} label={String(a.created_by_name)} showIcon={false} className="text-xs" />}
                          {a.created_at != null && (
                            <span>· {new Date(String(a.created_at)).toLocaleString('es-ES', { day: '2-digit', month: '2-digit', hour: '2-digit', minute: '2-digit' })}</span>
                          )}
                        </span>
                      </div>
                    ))}
                  </div>
                </div>
              )}

              {/* Formulario de acción inline */}
              {isSelected && isEditable && (
                <ActionFormInline
                  woId={woId}
                  defId={defId}
                  form={actionForm}
                  setForm={setActionForm}
                  onSubmit={handleSubmitAction}
                  onCancel={() => setSelectedDefId(null)}
                  isPending={addAction.isPending}
                />
              )}
            </div>
          )
        })}
      </div>

      {components.length === 0 && (
        <Card>
          <div className="text-center py-8 text-gray-500 dark:text-gray-400">
            <Wrench size={32} className="mx-auto mb-2 opacity-50" />
            <p className="text-sm">{t('workOrderDetail.noDieComponents', 'Este troquel no tiene componentes definidos')}</p>
          </div>
        </Card>
      )}
    </div>
  )
}

// ---- Action form inline sub-component ----
function ActionFormInline({
  woId, defId, form, setForm, onSubmit, onCancel, isPending,
}: {
  woId: string
  defId: string
  form: { action_type: string; component_instance_id: string; old_instance_id: string; old_instance_destination: string; notes: string }
  setForm: React.Dispatch<React.SetStateAction<typeof form>>
  onSubmit: () => void
  onCancel: () => void
  isPending: boolean
}) {
  const { t } = useTranslation()
  const needsNewInstance = ['replaced', 'installed'].includes(form.action_type)
  const needsOldInstance = ['replaced', 'removed'].includes(form.action_type)
  const { data: replacements, isLoading: loadingRepl } = useAvailableReplacements(
    needsNewInstance ? woId : '', needsNewInstance ? defId : ''
  )
  const replList = (replacements as Array<Record<string, unknown>>) || []

  return (
    <div className="border-t px-4 py-3 bg-blue-50/50 space-y-3">
      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-3">
        {/* Action type */}
        <div>
          <label className="text-xs text-gray-600 block mb-1">{t('workOrderDetail.actionType', 'Tipo de acción')}</label>
          <select
            className="w-full border border-gray-200 rounded-lg px-2 py-1.5 text-sm"
            value={form.action_type}
            onChange={e => setForm(f => ({ ...f, action_type: e.target.value, component_instance_id: '' }))}
          >
            <option value="inspected">{t('workOrderDetail.actionInspection', 'Inspección')}</option>
            <option value="adjusted">{t('workOrderDetail.actionAdjustment', 'Ajuste')}</option>
            <option value="ground">{t('workOrderDetail.actionSharpening', 'Afilado')}</option>
            <option value="reconditioned">{t('workOrderDetail.actionReconditioned', 'Reacondiciónado')}</option>
            <option value="replaced">{t('workOrderDetail.actionReplacement', 'Sustitución')}</option>
            <option value="removed">{t('workOrderDetail.actionRemoval', 'Retirada')}</option>
            <option value="installed">{t('workOrderDetail.actionInstallation', 'Instalación')}</option>
          </select>
        </div>

        {/* New instance picker (for replaced/installed) */}
        {needsNewInstance && (
          <div>
            <label className="text-xs text-gray-600 block mb-1">
              {t('workOrderDetail.newPiece', 'Nueva pieza')} {loadingRepl && '(cargando...)'}
            </label>
            <select
              className="w-full border border-gray-200 rounded-lg px-2 py-1.5 text-sm"
              value={form.component_instance_id}
              onChange={e => setForm(f => ({ ...f, component_instance_id: e.target.value }))}
            >
              <option value="">{t('workOrderDetail.selectFromWarehouse', 'Selecciónar del Almacén...')}</option>
              {replList.map(r => (
                <option key={String(r.instance_id)} value={String(r.instance_id)}>
                  {String(r.barcode_id)}
                  {r.current_length_mm != null ? ` — ${Number(r.current_length_mm).toFixed(1)}mm` : ''}
                  {r.regrind_count ? ` (${r.regrind_count} afil.)` : ''}
                  {r.location_name ? ` [${String(r.location_name)}]` : ''}
                </option>
              ))}
            </select>
            {replList.length === 0 && !loadingRepl && (
              <p className="text-xs text-red-500 mt-0.5">{t('workOrderDetail.noStockAvailable', 'Sin stock disponible')}</p>
            )}
          </div>
        )}

        {/* Old instance destination (for replaced/removed) */}
        {needsOldInstance && (
          <div>
            <label className="text-xs text-gray-600 block mb-1">{t('workOrderDetail.removedPieceDestination', 'Destino pieza retirada')}</label>
            <select
              className="w-full border border-gray-200 rounded-lg px-2 py-1.5 text-sm"
              value={form.old_instance_destination}
              onChange={e => setForm(f => ({ ...f, old_instance_destination: e.target.value }))}
            >
              <option value="sharpening">{t('workOrderDetail.destSharpening', 'Afilado')}</option>
              <option value="rework">{t('workOrderDetail.destRework', 'Reacondiciónamiento')}</option>
              <option value="quality_hold">{t('workOrderDetail.destQualityHold', 'Retencion calidad')}</option>
              <option value="scrapped">{t('workOrderDetail.destScrapped', 'Agotado / Descarte')}</option>
            </select>
          </div>
        )}

        {/* Notes */}
        <div>
          <label className="text-xs text-gray-600 block mb-1">{t('workOrderDetail.notes', 'Notas')}</label>
          <input
            className="w-full border border-gray-200 rounded-lg px-2 py-1.5 text-sm"
            value={form.notes}
            onChange={e => setForm(f => ({ ...f, notes: e.target.value }))}
            placeholder={t('workOrderDetail.observationsPlaceholder', 'Observaciones...')}
          />
        </div>
      </div>

      <div className="flex gap-2 justify-end">
        <button onClick={onCancel} className="px-3 py-1.5 text-xs text-gray-600 hover:bg-gray-100 rounded">
          {t('common.cancel', 'Cancelar')}
        </button>
        <button
          onClick={onSubmit}
          disabled={isPending || (needsNewInstance && !form.component_instance_id)}
          className="px-4 py-1.5 text-xs bg-paver-blue text-white rounded hover:bg-blue-700 disabled:opacity-50"
        >
          {isPending ? t('workOrderDetail.saving', 'Guardando...') : t('workOrderDetail.recordAction', 'Registrar Acción')}
        </button>
      </div>
    </div>
  )
}

// ============================================================
// TAB: Personal
// ============================================================
function TabPersonal({ w, comps }: { w: Record<string, unknown>; comps: Array<Record<string, unknown>> }) {
  const { t } = useTranslation()
  // Aggregate personnel from components and main assignment
  const personnel: Array<{ name: string; role: string; source: string }> = []

  if (w.assigned_to_name) {
    personnel.push({ name: String(w.assigned_to_name), role: t('workOrderDetail.roleResponsible', 'Responsable'), source: t('workOrderDetail.sourcePrimaryAssignment', 'Asignación principal') })
  }

  comps.forEach(c => {
    if (c.created_by_name && !personnel.find(p => p.name === String(c.created_by_name))) {
      personnel.push({ name: String(c.created_by_name), role: t('workOrderDetail.roleOperator', 'Operario'), source: String(c.position_code || t('workOrderDetail.operation', 'Operación')) })
    }
  })

  return (
    <Card title={`${t('workOrderDetail.staff', 'Personal')} (${personnel.length})`} icon={<Users size={18} />}>
      {personnel.length === 0 ? (
        <div className="text-center py-8 text-gray-500 dark:text-gray-400">
          <Users size={32} className="mx-auto mb-2 opacity-50" />
          <p className="text-sm">{t('workOrderDetail.noStaffAssigned', 'Sin personal asignado')}</p>
        </div>
      ) : (
        <div className="divide-y divide-gray-100">
          {personnel.map((p, idx) => (
            <div key={idx} className="flex items-center gap-3 py-3">
              <div className="w-8 h-8 rounded-full bg-paver-blue/10 flex items-center justify-center">
                <User size={16} className="text-paver-blue" />
              </div>
              <div className="flex-1 min-w-0">
                <p className="text-sm font-medium text-gray-800 truncate">{p.name}</p>
                <p className="text-xs text-gray-600 dark:text-gray-300">{p.role}</p>
              </div>
              <span className="text-xs text-gray-500 dark:text-gray-400">{p.source}</span>
            </div>
          ))}
        </div>
      )}

      {/* Summary */}
      {personnel.length > 0 && (
        <div className="mt-4 pt-4 border-t border-gray-100">
          <div className="flex justify-between text-sm">
            <span className="text-gray-600 dark:text-gray-300">{t('workOrderDetail.totalLaborHours', 'Horas trabajo total')}</span>
            <span className="font-semibold text-gray-800">{Number(w.total_labor_hours || 0).toFixed(1)} h</span>
          </div>
        </div>
      )}
    </Card>
  )
}

// ============================================================
// TAB: Costes
// ============================================================
function TabCostes({ w }: { w: Record<string, unknown> }) {
  const { t } = useTranslation()
  const laborHours = Number(w.total_labor_hours || 0)
  const partsCost = Number(w.total_parts_cost || 0)
  const totalCost = Number(w.total_cost || 0)
  // Estimate labor cost (remaining after parts)
  const laborCost = Math.max(0, totalCost - partsCost)

  return (
    <div className="space-y-4">
      <Card title={t('workOrderDetail.costSummary', 'Resumen de Costes')} icon={<DollarSign size={18} />}>
        <div className="space-y-3">
          <CostRow label={t('workOrderDetail.labor', 'Mano de obra')} hours={laborHours} cost={laborCost} icon={<Users size={14} className="text-blue-500" />} />
          <CostRow label={t('workOrderDetail.piecesAndMaterials', 'Piezas / Materiales')} cost={partsCost} icon={<Wrench size={14} className="text-orange-500" />} />
          <div className="border-t border-gray-200 pt-3 mt-3">
            <div className="flex items-center justify-between">
              <span className="text-gray-800 font-semibold flex items-center gap-2">
                <DollarSign size={16} className="text-paver-blue" />
                {t('workOrderDetail.totalCost', 'Coste Total')}
              </span>
              <span className="text-xl font-bold text-paver-blue">{totalCost.toFixed(2)} EUR</span>
            </div>
          </div>
        </div>
      </Card>

      {/* Cost breakdown visual */}
      {totalCost > 0 && (
        <Card title={t('workOrderDetail.costDistribution', 'Distribucion de Costes')}>
          <div className="space-y-3">
            <CostBar label={t('workOrderDetail.labor', 'Mano de obra')} value={laborCost} total={totalCost} color="bg-blue-500" />
            <CostBar label={t('workOrderDetail.pieces', 'Piezas')} value={partsCost} total={totalCost} color="bg-orange-500" />
          </div>
        </Card>
      )}
    </div>
  )
}

function CostRow({ label, hours, cost, icon }: { label: string; hours?: number; cost: number; icon: React.ReactNode }) {
  return (
    <div className="flex items-center justify-between py-1">
      <div className="flex items-center gap-2">
        {icon}
        <span className="text-sm text-gray-600">{label}</span>
      </div>
      <div className="text-right">
        {hours != null && hours > 0 && (
          <span className="text-xs text-gray-500 dark:text-gray-400 mr-3">{hours.toFixed(1)} h</span>
        )}
        <span className="text-sm font-medium text-gray-800">{cost.toFixed(2)} EUR</span>
      </div>
    </div>
  )
}

function CostBar({ label, value, total, color }: { label: string; value: number; total: number; color: string }) {
  const pct = total > 0 ? (value / total) * 100 : 0
  return (
    <div>
      <div className="flex items-center justify-between text-xs mb-1">
        <span className="text-gray-600">{label}</span>
        <span className="text-gray-800 font-medium">{pct.toFixed(1)}%</span>
      </div>
      <div className="h-2 bg-gray-100 rounded-full overflow-hidden">
        <div className={clsx('h-full rounded-full transition-all', color)} style={{ width: `${pct}%` }} />
      </div>
    </div>
  )
}

// ============================================================
// TAB: Trazabilidad
// ============================================================
function TabTrazabilidad({ w, status }: { w: Record<string, unknown>; status: string }) {
  const { t } = useTranslation()
  const navigate = useNavigate()

  // Build timeline events
  const events: Array<{ date: string; label: string; detail?: string }> = []

  if (w.created_at) {
    events.push({ date: String(w.created_at), label: t('workOrderDetail.ordenCreada', 'Orden creada') })
  }
  if (w.scheduled_date) {
    events.push({ date: String(w.scheduled_date), label: t('workOrderDetail.fechaProgramada', 'Fecha programada'), detail: t('workOrderDetail.planning', 'Planificación') })
  }
  if (w.started_at) {
    events.push({ date: String(w.started_at), label: t('workOrderDetail.workStarted', 'Trabajo iniciado') })
  }
  if (w.completed_at) {
    events.push({ date: String(w.completed_at), label: status === 'cancelled' ? t('workOrderDetail.orderCancelled', 'Orden cancelada') : t('workOrderDetail.workCompleted', 'Trabajo completado') })
  }

  events.sort((a, b) => new Date(a.date).getTime() - new Date(b.date).getTime())

  return (
    <div className="space-y-4">
      {/* Links to related entities */}
      <Card title={t('workOrderDetail.relatedLinks', 'Enlaces Relacionados')} icon={<Link2 size={18} />}>
        <div className="space-y-2">
          {!!w.die_id && (
            <button
              onClick={() => navigate(`/dies/${w.die_id}`)}
              className="flex items-center gap-2 text-sm text-paver-blue hover:underline"
            >
              <ExternalLink size={14} />
              {t('workOrderDetail.viewDie', 'Ver Troquel')}: <span className="font-mono">{String(w.die_number || w.die_id)}</span>
            </button>
          )}
          {!!w.of_id && (
            <button
              onClick={() => navigate(`/manufacturing-orders/${w.of_id}`)}
              className="flex items-center gap-2 text-sm text-paver-blue hover:underline"
            >
              <ExternalLink size={14} />
              {t('workOrderDetail.viewParentOf', 'Ver OF Padre')}: <span className="font-mono">{String(w.of_number || w.of_id)}</span>
            </button>
          )}
          {!w.die_id && !w.of_id && (
            <p className="text-sm text-gray-500 dark:text-gray-400">{t('workOrderDetail.noRelatedLinks', 'Sin enlaces relacionados')}</p>
          )}
        </div>
      </Card>

      {/* Timeline */}
      <Card title={t('workOrderDetail.eventTimeline', 'Timeline de Eventos')} icon={<Calendar size={18} />}>
        {events.length === 0 ? (
          <p className="text-sm text-gray-500 dark:text-gray-400 text-center py-4">{t('workOrderDetail.noEventsRecorded', 'Sin eventos registrados')}</p>
        ) : (
          <div className="relative">
            <div className="absolute left-3 top-2 bottom-2 w-0.5 bg-gray-200" />
            <div className="space-y-4">
              {events.map((ev, idx) => (
                <div key={idx} className="flex items-start gap-3 relative">
                  <div className={clsx(
                    'w-6 h-6 rounded-full flex items-center justify-center flex-shrink-0 z-10',
                    idx === events.length - 1 ? 'bg-paver-blue text-white' : 'bg-gray-200 text-gray-600 dark:text-gray-300'
                  )}>
                    <div className="w-2 h-2 rounded-full bg-current" />
                  </div>
                  <div className="flex-1 min-w-0 pb-1">
                    <p className="text-sm font-medium text-gray-800">{ev.label}</p>
                    {ev.detail && <p className="text-xs text-gray-600 dark:text-gray-300">{ev.detail}</p>}
                    <p className="text-xs text-gray-500 dark:text-gray-400 mt-0.5">
                      {new Date(ev.date).toLocaleString('es-ES', {
                        day: '2-digit', month: 'short', year: 'numeric',
                        hour: '2-digit', minute: '2-digit',
                      })}
                    </p>
                  </div>
                </div>
              ))}
            </div>
          </div>
        )}
      </Card>
    </div>
  )
}

// ============================================================
// MODAL: Editar Operación (Fase)
// ============================================================

interface EditOperationModalProps {
  operation?: Record<string, unknown>
  editForm: Record<string, any>
  setEditForm: (form: Record<string, any>) => void
  onSave: () => void
  onCancel: () => void
  isLoading: boolean
}

function EditOperationModal({
  operation,
  editForm,
  setEditForm,
  onSave,
  onCancel,
  isLoading,
}: EditOperationModalProps) {
  const { t } = useTranslation()
  const { data: machinesData } = useMachines({ status: 'operational', page_size: 200 })
  const { data: staffData } = useStaffList({ page_size: 200, is_active: true })
  const machineList = extractItems<Record<string, unknown>>(machinesData)
  const staffList = extractItems<Record<string, unknown>>(staffData)

  if (!operation) return null

  return (
    <div className="fixed inset-0 bg-black/30 flex items-center justify-center z-50">
      <div className="bg-white rounded-xl shadow-xl p-8 w-full max-w-2xl max-h-[90vh] overflow-y-auto">
        <div className="flex items-start justify-between mb-6">
          <div>
            <h2 className="text-2xl font-semibold text-gray-800">{t('workOrderDetail.editPhaseTitle')}</h2>
            <p className="text-sm text-gray-600 dark:text-gray-300 mt-1">{t('workOrderDetail.editPhaseSubtitle')}</p>
          </div>
          <button onClick={onCancel} className="p-1 hover:bg-gray-100 rounded text-gray-500 dark:text-gray-400">
            <X size={24} />
          </button>
        </div>

        <div className="space-y-6">
          <div>
            <label className="text-sm font-medium text-gray-700 block mb-2">{t('workOrderDetail.phaseNameLabel')}</label>
            <input
              type="text"
              className="w-full border border-gray-200 rounded-lg px-4 py-2.5 text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
              value={String(editForm.operation_name || '')}
              onChange={e => setEditForm({ ...editForm, operation_name: e.target.value })}
              placeholder={t('workOrderDetail.phaseExample')}
            />
          </div>

          <div className="grid grid-cols-2 gap-4">
            <div>
              <label className="text-sm font-medium text-gray-700 block mb-2">{t('workOrderDetail.estimatedMinutesLabel')}</label>
              <input
                type="number"
                className="w-full border border-gray-200 rounded-lg px-4 py-2.5 text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
                value={editForm.estimated_minutes != null ? String(editForm.estimated_minutes) : ''}
                onChange={e => setEditForm({ ...editForm, estimated_minutes: e.target.value ? Number(e.target.value) : null })}
                placeholder="120"
              />
              {editForm.estimated_minutes ? (
                <p className="text-xs text-gray-600 dark:text-gray-300 mt-1">{(Number(editForm.estimated_minutes) / 60).toFixed(1)}{t('workOrderDetail.hoursApprox')}</p>
              ) : null}
            </div>

            <div>
              <label className="text-sm font-medium text-gray-700 block mb-2">{t('workOrderDetail.machineLabel')}</label>
              {machineList.length === 0 ? (
                <EmptyDropdownNotice
                  entity="máquinas"
                  masterPath="/master-data"
                  hint="Da de alta máquinas para asignarlas a OT"
                />
              ) : (
              <select
                className="w-full border border-gray-200 rounded-lg px-4 py-2.5 text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
                value={String(editForm.machine_id || '')}
                onChange={e => setEditForm({ ...editForm, machine_id: e.target.value })}
              >
                <option value="">{t('masterData.unassigned', 'Sin asignar')}</option>
                {machineList.map(m => (
                  <option key={String(m.id)} value={String(m.id)}>
                    {String(m.asset_code || m.machine_name || m.name || m.id)}
                    {m.machine_category ? ` — ${String(m.machine_category)}` : ''}
                  </option>
                ))}
              </select>
              )}
              {editForm.machine_id && (
                <div className="mt-1">
                  <EntityLink type="machine" id={String(editForm.machine_id)} label={
                    String(machineList.find(m => String(m.id) === String(editForm.machine_id))?.asset_code
                      || machineList.find(m => String(m.id) === String(editForm.machine_id))?.machine_name
                      || editForm.machine_id)
                  } className="text-xs" />
                </div>
              )}
            </div>
          </div>

          <div>
            <label className="text-sm font-medium text-gray-700 block mb-2">{t('workOrderDetail.operatorLabel')}</label>
            {staffList.length === 0 ? (
              <EmptyDropdownNotice
                entity="empleados"
                masterPath="/staff"
                hint="Da de alta empleados para asignar operador"
              />
            ) : (
            <select
              className="w-full border border-gray-200 rounded-lg px-4 py-2.5 text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
              value={String(editForm?.assigned_operator_id as string || '')}
              onChange={e => setEditForm({ ...editForm, assigned_operator_id: e.target.value })}
            >
              <option value="">{t('masterData.unassigned', 'Sin asignar')}</option>
              {staffList.map(s => (
                <option key={String(s.id)} value={String(s.id)}>
                  {[String(s.first_name || ''), String(s.last_name || '')].filter(Boolean).join(' ') || String(s.username || s.id)}
                </option>
              ))}
            </select>
            )}
            {editForm.assigned_operator_id && (
              <div className="mt-1">
                <EntityLink type="staff" id={String(editForm.assigned_operator_id)} label={
                  (() => {
                    const s = staffList.find(x => String(x.id) === String(editForm.assigned_operator_id))
                    return s ? [String(s.first_name || ''), String(s.last_name || '')].filter(Boolean).join(' ') : String(editForm.assigned_operator_id)
                  })()
                } className="text-xs" />
              </div>
            )}
          </div>

          <div>
            <label className="text-sm font-medium text-gray-700 block mb-2">{t('workOrderDetail.notesLabel')}</label>
            <textarea
              className="w-full border border-gray-200 rounded-lg px-4 py-2.5 text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue resize-none"
              rows={3}
              value={String(editForm.notes || '')}
              onChange={e => setEditForm({ ...editForm, notes: e.target.value })}
              placeholder={t('workOrderDetail.notesPlaceholder')}
            />
          </div>

          {operation && operation.created_at ? (
            <div className="border-t pt-4">
              <p className="text-xs text-gray-500 dark:text-gray-400">
                {`${t('workOrderDetail.createdAt')} ${new Date(String(operation.created_at)).toLocaleDateString('es-ES')} ${new Date(String(operation.created_at)).toLocaleTimeString('es-ES')}`}
              </p>
            </div>
          ) : null}
        </div>

        <div className="flex gap-3 justify-end mt-8">
          <Button variant="ghost" size="md" onClick={onCancel}>
            {t('common.cancel')}
          </Button>
          <Button variant="primary" size="md" loading={isLoading} onClick={onSave}>
            {t('workOrderDetail.savePhase')}
          </Button>
        </div>
      </div>
    </div>
  )
}
