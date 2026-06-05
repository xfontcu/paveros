/**
 * ExternalProjectDetail - PaverBD
 * Detalle de proyecto externo con 4 tabs:
 *   General | Hitos | Documentos | Costes
 */
import { useState, useRef, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import { useParams } from 'react-router-dom'
import {
  Globe, Calendar, CheckCircle, Clock, AlertTriangle,
  FileText, DollarSign, Upload, Download, Truck, Users,
  Target, FileSpreadsheet, Package, MapPin, BarChart3,
} from 'lucide-react'
import { Button, Card } from '../components/ui'
import { PageHeader } from '../components/ui/PageHeader'
import EntityLink from '../components/ui/EntityLink'
import { useExternalProject, useExternalProjectMilestones, useExternalProjectDocuments, useExternalProjectCosts, useCompleteMilestone } from '../hooks/useApi'
import DelayMilestoneModal from '../components/external-projects/DelayMilestoneModal'
import { externalProjects, extractItems } from '../services/api'
import { usePermissions } from '../hooks/usePermissions'
import { useQueryClient } from '@tanstack/react-query'
import clsx from 'clsx'

// ---- Config ----
const statusColors: Record<string, { bg: string; text: string }> = {
  borrador:      { bg: 'bg-gray-700',       text: 'text-gray-300' },
  en_curso:      { bg: 'bg-blue-900/60',    text: 'text-blue-300' },
  en_revisión:   { bg: 'bg-yellow-900/60',  text: 'text-yellow-300' },
  completado:    { bg: 'bg-green-900/60',   text: 'text-green-300' },
  cancelado:     { bg: 'bg-red-900/60',     text: 'text-red-300' },
  retrasado:     { bg: 'bg-orange-900/60',  text: 'text-orange-300' },
}
const statusLabelKeys: Record<string, string> = {
  borrador: 'externalProjectDetail.statusDraft',
  en_curso: 'externalProjectDetail.statusInProgress',
  en_revisión: 'externalProjectDetail.statusInReview',
  completado: 'externalProjectDetail.statusCompleted',
  cancelado: 'externalProjectDetail.statusCancelled',
  retrasado: 'externalProjectDetail.statusDelayed',
}

const milestoneColors: Record<string, string> = {
  completado: 'border-green-500 bg-green-900/30',
  en_curso:   'border-orange-500 bg-orange-900/30',
  retrasado:  'border-red-500 bg-red-900/30',
  pendiente:  'border-gray-600 bg-gray-800/50',
}

const milestoneIcons: Record<string, { icon: typeof CheckCircle; color: string }> = {
  completado: { icon: CheckCircle, color: 'text-green-400' },
  en_curso:   { icon: Clock, color: 'text-orange-400' },
  retrasado:  { icon: AlertTriangle, color: 'text-red-400' },
  pendiente:  { icon: Target, color: 'text-gray-600 dark:text-gray-300' },
}

const docIcons: Record<string, typeof FileText> = {
  plano: FileSpreadsheet,
  informe: FileText,
  certificado: CheckCircle,
  factura: DollarSign,
  albaran: Package,
  otro: FileText,
}

type TabKey = 'general' | 'hitos' | 'documentos' | 'costes'
const tabDefs: { key: TabKey; labelKey: string; icon: typeof Globe }[] = [
  { key: 'general', labelKey: 'externalProjectDetail.tabGeneral', icon: Globe },
  { key: 'hitos', labelKey: 'externalProjectDetail.tabMilestones', icon: Target },
  { key: 'documentos', labelKey: 'externalProjectDetail.tabDocuments', icon: FileText },
  { key: 'costes', labelKey: 'externalProjectDetail.tabCosts', icon: DollarSign },
]

export default function ExternalProjectDetail() {
  const { t } = useTranslation()
  const { id } = useParams<{ id: string }>()
  const { data: project, isLoading } = useExternalProject(id!)
  const [activeTab, setActiveTab] = useState<TabKey>('general')

  if (isLoading) {
    return (
      <div className="animate-pulse space-y-4">
        <div className="h-10 bg-gray-700/50 rounded-lg w-1/3" />
        <div className="h-64 bg-gray-700/50 rounded-xl" />
      </div>
    )
  }

  const p = project as Record<string, unknown> | undefined
  if (!p) return <div className="text-center py-12 text-gray-600 dark:text-gray-300">{t('externalProjectDetail.notFound')}</div>

  const status = String(p.status || 'borrador')
  const stCfg = statusColors[status] || statusColors.borrador

  return (
    <div className="space-y-4">
      {/* Header */}
      <PageHeader
        backTo="/external-projects"
        title={String(p.project_name || p.project_code)}
        subtitle={<><span className="font-mono">{String(p.project_code || '')}</span>{Boolean(p.die_number) && <> - {t('externalProjectDetail.die')}: <EntityLink type="die" id={p.die_id as string} label={String(p.die_number)} className="font-mono text-blue-400 hover:text-blue-300" /></>}</>}
        badges={<span className={clsx('inline-flex px-2.5 py-1 rounded-full text-xs font-medium', stCfg.bg, stCfg.text)}>
          {t(statusLabelKeys[status] || status)}
        </span>}
      />

      {/* Tabs */}
      <div className="flex gap-1 bg-gray-800/50 p-1 rounded-lg overflow-x-auto">
        {tabDefs.map(td => {
          const Icon = td.icon
          return (
            <button
              key={td.key}
              onClick={() => setActiveTab(td.key)}
              className={clsx(
                'flex items-center gap-1.5 px-4 py-2 rounded-md text-sm font-medium transition-colors whitespace-nowrap',
                activeTab === td.key
                  ? 'bg-gray-700 text-[#c8a96e] shadow-sm'
                  : 'text-gray-600 dark:text-gray-300 hover:text-gray-300'
              )}
            >
              <Icon size={14} />
              {t(td.labelKey)}
            </button>
          )
        })}
      </div>

      {/* Tab content */}
      {activeTab === 'general' && <TabGeneral p={p} />}
      {activeTab === 'hitos' && <TabHitos projectId={id!} />}
      {activeTab === 'documentos' && <TabDocumentos projectId={id!} />}
      {activeTab === 'costes' && <TabCostes projectId={id!} />}
    </div>
  )
}

// ============================================================
// TAB: General
// ============================================================
function TabGeneral({ p }: { p: Record<string, unknown> }) {
  const { t } = useTranslation()
  const budget = Number(p.budget_eur || 0)
  const actual = Number(p.actual_cost_eur || 0)
  const costPct = budget > 0 ? (actual / budget) * 100 : 0
  const relType = String(p.relationship_type || '')
  const RelIcon = relType === 'subcontratista' ? Users : Truck

  return (
    <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
      <Card title={t('externalProjectDetail.projectInfo')} icon={<Globe size={18} />}>
        <dl className="space-y-3 text-sm">
          <div><dt className="text-gray-600 dark:text-gray-300 text-xs">{t('common.code')}</dt><dd className="font-medium text-gray-200">{String(p.project_code ?? '-')}</dd></div>
          <div><dt className="text-gray-600 dark:text-gray-300 text-xs">{t('common.name')}</dt><dd className="font-medium text-gray-200">{String(p.project_name ?? '-')}</dd></div>
          <div><dt className="text-gray-600 dark:text-gray-300 text-xs">{t('externalProjectDetail.die')}</dt><dd><EntityLink type="die" id={p.die_id as string} label={String(p.die_number || '')} fallback="-" className="font-medium" /></dd></div>
          <div><dt className="text-gray-600 dark:text-gray-300 text-xs">{t('externalProjectDetail.projectType')}</dt><dd className="font-medium text-gray-200">{String(p.project_type || '-')}</dd></div>
          <div><dt className="text-gray-600 dark:text-gray-300 text-xs">{t('externalProjectDetail.deliveryDate')}</dt><dd className="font-medium text-gray-200">{p.delivery_date ? new Date(String(p.delivery_date)).toLocaleDateString('es-ES') : '-'}</dd></div>
          <div><dt className="text-gray-600 dark:text-gray-300 text-xs">{t('documentDetail.created')}</dt><dd className="font-medium text-gray-200">{p.created_at ? new Date(String(p.created_at)).toLocaleDateString('es-ES') : '-'}</dd></div>
        </dl>
      </Card>

      <Card title={t('externalProjectDetail.supplier')} icon={<RelIcon size={18} />}>
        <dl className="space-y-3 text-sm">
          <div>
            <dt className="text-gray-600 dark:text-gray-300 text-xs">{t('externalProjectDetail.supplier')}</dt>
            <dd><EntityLink type="supplier" id={p.supplier_id as string} label={String(p.supplier_name || '')} fallback="-" className="font-medium text-gray-200" /></dd>
          </div>
          <div>
            <dt className="text-gray-600 dark:text-gray-300 text-xs">{t('externalProjectDetail.country')}</dt>
            <dd className="font-medium text-gray-200 flex items-center gap-1.5">
              <MapPin size={14} className="text-gray-600 dark:text-gray-300" />
              {String(p.country_name || p.country_code || '-')}
            </dd>
          </div>
          <div>
            <dt className="text-gray-600 dark:text-gray-300 text-xs">{t('externalProjectDetail.relationshipType')}</dt>
            <dd className="font-medium text-gray-200 flex items-center gap-1.5">
              <RelIcon size={14} className="text-[#c8a96e]" />
              {relType === 'subcontratista' ? t('externalProjectDetail.subcontractor') : t('externalProjectDetail.supplier')}
            </dd>
          </div>
          {relType === 'subcontratista' && (
            <div className="bg-gray-700/30 p-3 rounded-lg">
              <p className="text-xs text-gray-500 dark:text-gray-400">
                {t('externalProjectDetail.subcontractorDesc')}
              </p>
            </div>
          )}
          {relType === 'proveedor' && (
            <div className="bg-gray-700/30 p-3 rounded-lg">
              <p className="text-xs text-gray-500 dark:text-gray-400">
                {t('externalProjectDetail.supplierDesc')}
              </p>
            </div>
          )}
        </dl>
      </Card>

      {/* Budget vs Cost */}
      <Card title={t('externalProjectDetail.budgetVsCost')} icon={<DollarSign size={18} />} className="md:col-span-2">
        <div className="space-y-4">
          <div className="grid grid-cols-3 gap-4 text-center">
            <div>
              <p className="text-xs text-gray-600 dark:text-gray-300">{t('externalProjectDetail.budget')}</p>
              <p className="text-xl font-bold text-gray-200">{budget.toLocaleString('es-ES', { minimumFractionDigits: 2 })} EUR</p>
            </div>
            <div>
              <p className="text-xs text-gray-600 dark:text-gray-300">{t('externalProjectDetail.actualCost')}</p>
              <p className={clsx('text-xl font-bold', costPct > 100 ? 'text-red-400' : 'text-green-400')}>
                {actual.toLocaleString('es-ES', { minimumFractionDigits: 2 })} EUR
              </p>
            </div>
            <div>
              <p className="text-xs text-gray-600 dark:text-gray-300">{t('externalProjectDetail.executedPct')}</p>
              <p className={clsx('text-xl font-bold', costPct > 100 ? 'text-red-400' : costPct > 80 ? 'text-orange-400' : 'text-green-400')}>
                {costPct.toFixed(1)}%
              </p>
            </div>
          </div>
          <div className="h-3 bg-gray-700 rounded-full overflow-hidden">
            <div
              className={clsx('h-full rounded-full transition-all', costPct > 100 ? 'bg-red-500' : costPct > 80 ? 'bg-orange-500' : 'bg-[#c8a96e]')}
              style={{ width: `${Math.min(costPct, 100)}%` }}
            />
          </div>
        </div>
      </Card>
    </div>
  )
}

// ============================================================
// TAB: Hitos
// ============================================================
function TabHitos({ projectId }: { projectId: string }) {
  const { t } = useTranslation()
  const { data: milestonesRaw } = useExternalProjectMilestones(projectId)
  const completeMut = useCompleteMilestone()
  const { canWrite } = usePermissions()
  const [delayModal, setDelayModal] = useState<{ open: boolean; milestoneId?: string; currentDueDate?: string }>({ open: false })

  const milestones = extractItems<Record<string, unknown>>(milestonesRaw)

  const getDaysRemaining = (m: Record<string, unknown>) => {
    const planned = m.planned_date ? new Date(String(m.planned_date)) : null
    if (!planned) return null
    const now = new Date()
    return Math.ceil((planned.getTime() - now.getTime()) / (1000 * 60 * 60 * 24))
  }

  return (
    <Card title={`${t('externalProjectDetail.milestones')} (${milestones.length})`} icon={<Target size={18} />}>
      {milestones.length === 0 ? (
        <div className="text-center py-8 text-gray-600 dark:text-gray-300">
          <Target size={32} className="mx-auto mb-2 opacity-50" />
          <p className="text-sm">{t('externalProjectDetail.noMilestones')}</p>
        </div>
      ) : (
        <div className="relative">
          {/* Timeline line */}
          <div className="absolute left-5 top-4 bottom-4 w-0.5 bg-gray-700" />

          <div className="space-y-4">
            {milestones.map((m, idx) => {
              const mStatus = String(m.status || 'pendiente')
              const mCfg = milestoneIcons[mStatus] || milestoneIcons.pendiente
              const MIcon = mCfg.icon
              const borderCls = milestoneColors[mStatus] || milestoneColors.pendiente
              const daysLeft = getDaysRemaining(m)
              const hasEvidence = Boolean(m.evidence_received)
              const needsEvidence = Boolean(m.evidence_required)

              return (
                <div key={idx} className={clsx('ml-10 border-l-2 rounded-lg p-4 relative', borderCls)}>
                  {/* Icon on timeline */}
                  <div className={clsx('absolute -left-[1.9rem] top-4 w-6 h-6 rounded-full flex items-center justify-center z-10 bg-gray-900', mCfg.color)}>
                    <MIcon size={14} />
                  </div>

                  <div className="flex flex-col sm:flex-row sm:items-start sm:justify-between gap-2">
                    <div className="flex-1">
                      <h4 className="font-semibold text-gray-200 text-sm">{String(m.name || `${t('externalProjectDetail.milestone')} ${idx + 1}`)}</h4>
                      <div className="flex flex-wrap gap-3 mt-1 text-xs text-gray-600 dark:text-gray-300">
                        <span className="flex items-center gap-1">
                          <Calendar size={10} />
                          {t('externalProjectDetail.planned')}: {m.planned_date ? new Date(String(m.planned_date)).toLocaleDateString('es-ES') : '-'}
                        </span>
                        {Boolean(m.actual_date) && (
                          <span className="flex items-center gap-1">
                            <CheckCircle size={10} className="text-green-400" />
                            {t('externalProjectDetail.actual')}: {new Date(String(m.actual_date)).toLocaleDateString('es-ES')}
                          </span>
                        )}
                      </div>
                      <div className="flex gap-2 mt-2">
                        {needsEvidence && (
                          <span className={clsx('inline-flex px-2 py-0.5 rounded text-xs font-medium',
                            hasEvidence ? 'bg-green-900/40 text-green-400' : 'bg-yellow-900/40 text-yellow-400'
                          )}>
                            {hasEvidence ? t('externalProjectDetail.evidenceReceived') : t('externalProjectDetail.evidenceRequired')}
                          </span>
                        )}
                      </div>
                    </div>

                    <div className="flex flex-col items-end gap-2">
                      {daysLeft !== null && mStatus !== 'completado' && (
                        <span className={clsx('inline-flex px-2 py-0.5 rounded text-xs font-semibold',
                          daysLeft < 0 ? 'bg-red-900/40 text-red-400' :
                          daysLeft <= 7 ? 'bg-orange-900/40 text-orange-400' :
                          'bg-green-900/40 text-green-400'
                        )}>
                          {daysLeft < 0 ? `${Math.abs(daysLeft)}d ${t('externalProjectDetail.overdue')}` : `${daysLeft}d ${t('externalProjectDetail.remaining')}`}
                        </span>
                      )}
                      {canWrite('gmao') && mStatus !== 'completado' && (
                        <div className="flex gap-1">
                          <Button variant="success" size="sm"
                            loading={completeMut.isPending}
                            onClick={() => completeMut.mutate({ projectId, milestoneId: String(m.id) })}>
                            {t('externalProjectDetail.complete')}
                          </Button>
                          {mStatus !== 'retrasado' && (
                            <Button variant="danger" size="sm"
                              onClick={() => setDelayModal({ open: true, milestoneId: String(m.id), currentDueDate: String(m.due_date ?? m.planned_date ?? '') })}>
                              {t('externalProjectDetail.delayed')}
                            </Button>
                          )}
                        </div>
                      )}
                    </div>
                  </div>
                </div>
              )
            })}
          </div>
        </div>
      )}
      <DelayMilestoneModal
        isOpen={delayModal.open}
        onClose={() => setDelayModal({ open: false })}
        projectId={projectId}
        milestoneId={delayModal.milestoneId ?? ''}
        currentDueDate={delayModal.currentDueDate ?? ''}
      />
    </Card>
  )
}

// ============================================================
// TAB: Documentos
// ============================================================
function TabDocumentos({ projectId }: { projectId: string }) {
  const { t } = useTranslation()
  const { data: docsRaw } = useExternalProjectDocuments(projectId)
  const docs = extractItems<Record<string, unknown>>(docsRaw)
  const fileInputRef = useRef<HTMLInputElement>(null)
  const qc = useQueryClient()

  const handleUpload = useCallback(async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0]
    if (!file) return
    const formData = new FormData()
    formData.append('file', file)
    try {
      await externalProjects.uploadDocument(projectId, formData)
      qc.invalidateQueries({ queryKey: ['external-project-documents', projectId] })
    } catch {
      // silently handled
    }
    if (fileInputRef.current) fileInputRef.current.value = ''
  }, [projectId, qc])

  return (
    <Card title={`${t('externalProjectDetail.tabDocuments')} (${docs.length})`} icon={<FileText size={18} />}>
      {docs.length === 0 ? (
        <div className="text-center py-8 text-gray-600 dark:text-gray-300">
          <FileText size={32} className="mx-auto mb-2 opacity-50" />
          <p className="text-sm">{t('externalProjectDetail.noDocuments')}</p>
        </div>
      ) : (
        <div className="overflow-x-auto">
          <table className="w-full text-sm">
            <thead>
              <tr className="border-b border-gray-700/50">
                <th className="text-left px-3 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('externalProjectDetail.direction')}</th>
                <th className="text-left px-3 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('common.type')}</th>
                <th className="text-left px-3 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('common.name')}</th>
                <th className="text-left px-3 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('externalProjectDetail.version')}</th>
                <th className="text-left px-3 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('externalProjectDetail.date')}</th>
              </tr>
            </thead>
            <tbody>
              {docs.map((doc, idx) => {
                const direction = String(doc.direction || 'enviado')
                const docType = String(doc.document_type || 'otro')
                const DocIcon = docIcons[docType] || FileText
                return (
                  <tr key={idx} className="border-b border-gray-700/20 hover:bg-gray-700/20 transition-colors">
                    <td className="px-3 py-2">
                      {direction === 'enviado' ? (
                        <Upload size={14} className="text-blue-400" />
                      ) : (
                        <Download size={14} className="text-green-400" />
                      )}
                    </td>
                    <td className="px-3 py-2">
                      <span className="flex items-center gap-1 text-gray-300">
                        <DocIcon size={12} className="text-[#c8a96e]" />
                        {docType}
                      </span>
                    </td>
                    <td className="px-3 py-2 text-gray-200">{String(doc.name || doc.filename || '-')}</td>
                    <td className="px-3 py-2 text-gray-500 dark:text-gray-400 font-mono text-xs">{String(doc.version || 'v1')}</td>
                    <td className="px-3 py-2 text-gray-500 dark:text-gray-400 text-xs">
                      {doc.created_at ? new Date(String(doc.created_at)).toLocaleDateString('es-ES') : '-'}
                    </td>
                  </tr>
                )
              })}
            </tbody>
          </table>
        </div>
      )}

      <div className="mt-4">
        <input ref={fileInputRef} type="file" className="hidden" onChange={handleUpload} />
        <Button variant="secondary" size="sm" icon={<Upload size={14} />} onClick={() => fileInputRef.current?.click()}>
          {t('externalProjectDetail.uploadDocument')}
        </Button>
      </div>
    </Card>
  )
}

// ============================================================
// TAB: Costes
// ============================================================
function TabCostes({ projectId }: { projectId: string }) {
  const { t } = useTranslation()
  const { data: costsRaw } = useExternalProjectCosts(projectId)
  const costs = extractItems<Record<string, unknown>>(costsRaw)

  const totalEstimated = costs.reduce((sum, c) => sum + Number(c.estimated_eur || 0), 0)
  const totalActual = costs.reduce((sum, c) => sum + Number(c.actual_eur || 0), 0)

  return (
    <div className="space-y-4">
      {/* Cost breakdown table */}
      <Card title={t('externalProjectDetail.costBreakdown')} icon={<DollarSign size={18} />}>
        {costs.length === 0 ? (
          <div className="text-center py-8 text-gray-600 dark:text-gray-300">
            <DollarSign size={32} className="mx-auto mb-2 opacity-50" />
            <p className="text-sm">{t('externalProjectDetail.noCostBreakdown')}</p>
          </div>
        ) : (
          <>
            <div className="overflow-x-auto">
              <table className="w-full text-sm">
                <thead>
                  <tr className="border-b border-gray-700/50">
                    <th className="text-left px-3 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('externalProjectDetail.concept')}</th>
                    <th className="text-right px-3 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('externalProjectDetail.estimatedEur')}</th>
                    <th className="text-right px-3 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('externalProjectDetail.actualEur')}</th>
                    <th className="text-right px-3 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('externalProjectDetail.deviation')}</th>
                  </tr>
                </thead>
                <tbody>
                  {costs.map((c, idx) => {
                    const est = Number(c.estimated_eur || 0)
                    const act = Number(c.actual_eur || 0)
                    const dev = est > 0 ? ((act - est) / est) * 100 : 0
                    return (
                      <tr key={idx} className="border-b border-gray-700/20">
                        <td className="px-3 py-2 text-gray-200">{String(c.concept || c.description || '-')}</td>
                        <td className="px-3 py-2 text-right text-gray-500 dark:text-gray-400 font-mono">{est.toLocaleString('es-ES', { minimumFractionDigits: 2 })}</td>
                        <td className="px-3 py-2 text-right text-gray-200 font-mono">{act.toLocaleString('es-ES', { minimumFractionDigits: 2 })}</td>
                        <td className="px-3 py-2 text-right">
                          <span className={clsx('font-mono text-xs font-semibold',
                            dev > 10 ? 'text-red-400' : dev > 0 ? 'text-orange-400' : 'text-green-400'
                          )}>
                            {dev >= 0 ? '+' : ''}{dev.toFixed(1)}%
                          </span>
                        </td>
                      </tr>
                    )
                  })}
                </tbody>
                <tfoot>
                  <tr className="border-t-2 border-gray-600">
                    <td className="px-3 py-2 font-semibold text-gray-200">TOTAL</td>
                    <td className="px-3 py-2 text-right font-mono font-semibold text-gray-300">{totalEstimated.toLocaleString('es-ES', { minimumFractionDigits: 2 })}</td>
                    <td className="px-3 py-2 text-right font-mono font-semibold text-[#c8a96e]">{totalActual.toLocaleString('es-ES', { minimumFractionDigits: 2 })}</td>
                    <td className="px-3 py-2 text-right">
                      {totalEstimated > 0 && (
                        <span className={clsx('font-mono text-xs font-semibold',
                          totalActual > totalEstimated ? 'text-red-400' : 'text-green-400'
                        )}>
                          {totalActual > totalEstimated ? '+' : ''}{(((totalActual - totalEstimated) / totalEstimated) * 100).toFixed(1)}%
                        </span>
                      )}
                    </td>
                  </tr>
                </tfoot>
              </table>
            </div>
          </>
        )}
      </Card>

      {/* Bar chart comparison */}
      {costs.length > 0 && (
        <Card title={t('externalProjectDetail.estimatedVsActual')} icon={<BarChart3 size={18} />}>
          <div className="space-y-3">
            {costs.map((c, idx) => {
              const est = Number(c.estimated_eur || 0)
              const act = Number(c.actual_eur || 0)
              const maxVal = Math.max(est, act, 1)
              return (
                <div key={idx}>
                  <p className="text-xs text-gray-500 dark:text-gray-400 mb-1">{String(c.concept || c.description || `${t('externalProjectDetail.concept')} ${idx + 1}`)}</p>
                  <div className="space-y-1">
                    <div className="flex items-center gap-2">
                      <span className="text-xs text-gray-600 dark:text-gray-300 w-16">{t('externalProjectDetail.estimated')}</span>
                      <div className="flex-1 h-4 bg-gray-700/50 rounded overflow-hidden">
                        <div className="h-full bg-gray-500 rounded" style={{ width: `${(est / maxVal) * 100}%` }} />
                      </div>
                      <span className="text-xs text-gray-500 dark:text-gray-400 font-mono w-20 text-right">{est.toLocaleString('es-ES')}</span>
                    </div>
                    <div className="flex items-center gap-2">
                      <span className="text-xs text-gray-600 dark:text-gray-300 w-16">{t('externalProjectDetail.actualShort')}</span>
                      <div className="flex-1 h-4 bg-gray-700/50 rounded overflow-hidden">
                        <div className={clsx('h-full rounded', act > est ? 'bg-red-500/70' : 'bg-[#c8a96e]')}
                          style={{ width: `${(act / maxVal) * 100}%` }} />
                      </div>
                      <span className="text-xs text-gray-300 font-mono w-20 text-right">{act.toLocaleString('es-ES')}</span>
                    </div>
                  </div>
                </div>
              )
            })}
          </div>
        </Card>
      )}
    </div>
  )
}
