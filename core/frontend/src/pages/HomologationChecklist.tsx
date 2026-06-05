/**
 * HomologationChecklist.tsx - PaverBD
 * Sprint 3 / M-11
 *
 * Lista de checklists de Homologación por troquel.
 * Detalle: tabla de items con checkbox por verificación.
 * Firma del responsable por categoria.
 * Badge de progreso (X de Y items verificados).
 */
import { useState } from 'react'
import { useHomologationChecklists, useHomologationChecklist, useCreateHomologationChecklist, useUpdateHomologationItem, useApproveHomologationChecklist } from '../hooks/useApi'
import {
  ClipboardCheck, Plus, ChevronRight, CheckCircle2, XCircle,
  AlertTriangle, Clock, Minus, Loader2, ArrowLeft, FileCheck,
} from 'lucide-react'
import { useTranslation } from 'react-i18next'

interface ChecklistItem {
  id: string
  category: string
  item_number: number
  description: string
  specification: string | null
  notes: string | null
  result: string
  verified_by_name: string | null
  verified_at: string | null
}

interface ChecklistSummary {
  id: string
  die_code: string | null
  checklist_type: string
  status: string
  created_at: string
  created_by_name: string | null
  total_items: number
  items_ok: number
}

interface ChecklistDetail {
  die_code: string | null
  checklist_type: string
  status: string
  created_at: string
  created_by_name: string | null
  items: ChecklistItem[]
}

const CATEGORY_LABELS: Record<string, string> = {
  dimensional: 'homologationChecklist.catDimensional',
  material: 'homologationChecklist.catMaterial',
  ajuste: 'homologationChecklist.catAdjustment',
  prueba_estampado: 'homologationChecklist.catStampingTest',
  calidad_pieza: 'homologationChecklist.catPartQuality',
  Documentación: 'homologationChecklist.catDocumentation',
}

const CATEGORY_COLORS: Record<string, string> = {
  dimensional: 'bg-blue-100 text-blue-700',
  material: 'bg-emerald-100 text-emerald-700',
  ajuste: 'bg-amber-100 text-amber-700',
  prueba_estampado: 'bg-purple-100 text-purple-700',
  calidad_pieza: 'bg-rose-100 text-rose-700',
  Documentación: 'bg-gray-100 text-gray-700',
}

const RESULT_CONFIG: Record<string, { icon: typeof CheckCircle2; color: string; labelKey: string }> = {
  pendiente:   { icon: Clock,         color: 'text-gray-500 dark:text-gray-400',   labelKey: 'homologationChecklist.resultPending' },
  aprobado:    { icon: CheckCircle2,  color: 'text-green-500',  labelKey: 'homologationChecklist.resultApproved' },
  rechazado:   { icon: XCircle,       color: 'text-red-500',    labelKey: 'homologationChecklist.resultRejected' },
  condiciónal: { icon: AlertTriangle, color: 'text-amber-500',  labelKey: 'homologationChecklist.resultConditional' },
  no_aplica:   { icon: Minus,         color: 'text-gray-300',   labelKey: 'homologationChecklist.resultNotApplicable' },
}

const STATUS_BADGES: Record<string, { color: string; labelKey: string }> = {
  en_curso:              { color: 'bg-blue-100 text-blue-700',    labelKey: 'homologationChecklist.statusInProgress' },
  pendiente_aprobación:  { color: 'bg-amber-100 text-amber-700',  labelKey: 'homologationChecklist.statusPendingApproval' },
  aprobado:              { color: 'bg-green-100 text-green-700',  labelKey: 'homologationChecklist.statusApproved' },
  rechazado:             { color: 'bg-red-100 text-red-700',      labelKey: 'homologationChecklist.statusRejected' },
  cancelado:             { color: 'bg-gray-100 text-gray-600 dark:text-gray-300',    labelKey: 'homologationChecklist.statusCanceled' },
}

function ProgressBadge({ total, ok }: { total: number; ok: number }) {
  const pct = total > 0 ? Math.round((ok / total) * 100) : 0
  const color = pct === 100 ? 'bg-green-500' : pct >= 50 ? 'bg-amber-500' : 'bg-gray-400'
  return (
    <div className="flex items-center gap-2">
      <div className="w-24 h-2 bg-gray-200 rounded-full overflow-hidden">
        <div className={`h-full ${color} rounded-full transition-all`} style={{ width: `${pct}%` }} />
      </div>
      <span className="text-xs text-gray-600 dark:text-gray-300 font-medium">{ok}/{total} ({pct}%)</span>
    </div>
  )
}

export default function HomologationChecklist() {
  const { t } = useTranslation('homologationChecklist')
  const [selectedId, setSelectedId] = useState<string | null>(null)
  const [showCreate, setShowCreate] = useState(false)
  const [dieIdFilter, setDieIdFilter] = useState('')
  const [newDieId, setNewDieId] = useState('')

  const { data: checklists, isLoading } = useHomologationChecklists(dieIdFilter || undefined)
  const { data: detail, isLoading: detailLoading } = useHomologationChecklist(selectedId || '')
  const createMutation = useCreateHomologationChecklist()
  const updateItemMutation = useUpdateHomologationItem()
  const approveMutation = useApproveHomologationChecklist()

  const list = (Array.isArray(checklists) ? checklists : []) as ChecklistSummary[]
  const d = detail as ChecklistDetail | undefined

  const handleCreate = () => {
    if (!newDieId.trim()) return
    createMutation.mutate(
      { die_id: newDieId, checklist_type: 'Homologación_inicial', use_template: true },
      {
        onSuccess: () => {
          setShowCreate(false)
          setNewDieId('')
        },
      }
    )
  }

  const handleItemResult = (itemId: string, result: string) => {
    updateItemMutation.mutate({ itemId, data: { result } })
  }

  const handleApprove = (result: string) => {
    if (!selectedId) return
    approveMutation.mutate(
      { checklistId: selectedId, overall_result: result },
      { onSuccess: () => setSelectedId(null) }
    )
  }

  // ── Detail view ──
  if (selectedId && d) {
    const items: ChecklistItem[] = Array.isArray(d?.items) ? d.items : []
    const categories = Object.keys(CATEGORY_LABELS)
    const totalItems = items.length
    const okItems = items.filter((i) => i.result === 'aprobado' || i.result === 'no_aplica').length

    return (
      <div>
        {/* Header */}
        <div className="flex items-center gap-3 mb-6">
          <button onClick={() => setSelectedId(null)} className="p-2 hover:bg-gray-100 rounded-lg">
            <ArrowLeft size={20} />
          </button>
          <div className="flex-1">
            <h1 className="text-2xl font-bold text-gray-800 flex items-center gap-2">
              <ClipboardCheck size={24} className="text-paver-blue" />
              {t('checklistTitle', { code: d.die_code || t('die') })}
            </h1>
            <p className="text-sm text-gray-600 dark:text-gray-300 mt-1">
              {t('checklistMeta', { type: d.checklist_type, date: new Date(d.created_at).toLocaleDateString('es-ES'), creator: d.created_by_name })}
            </p>
          </div>
          <div className="flex items-center gap-3">
            <ProgressBadge total={totalItems} ok={okItems} />
            {d.status && (
              <span className={`text-xs font-bold px-3 py-1 rounded-full ${STATUS_BADGES[d.status]?.color || 'bg-gray-100'}`}>
                {t(STATUS_BADGES[d.status]?.labelKey || d.status)}
              </span>
            )}
          </div>
        </div>

        {/* Items by category */}
        {categories.map(cat => {
          const catItems = items.filter((i) => i.category === cat)
          if (catItems.length === 0) return null
          const catOk = catItems.filter((i) => i.result === 'aprobado' || i.result === 'no_aplica').length

          return (
            <div key={cat} className="mb-6">
              <div className="flex items-center justify-between mb-2">
                <h3 className="flex items-center gap-2">
                  <span className={`text-xs font-bold px-2 py-0.5 rounded ${CATEGORY_COLORS[cat] || 'bg-gray-100'}`}>
                    {t(CATEGORY_LABELS[cat] || cat)}
                  </span>
                  <span className="text-xs text-gray-500 dark:text-gray-400">{t('verifiedCount', { ok: catOk, total: catItems.length })}</span>
                </h3>
              </div>
              <div className="bg-white rounded-lg border border-gray-200 overflow-hidden">
                <table className="w-full text-sm">
                  <thead>
                    <tr className="bg-gray-50 border-b">
                      <th className="text-left px-4 py-2 w-8">#</th>
                      <th className="text-left px-4 py-2">{t('description')}</th>
                      <th className="text-left px-4 py-2 w-48">{t('specification')}</th>
                      <th className="text-center px-4 py-2 w-36">{t('result')}</th>
                      <th className="text-left px-4 py-2 w-40">{t('verifiedBy')}</th>
                    </tr>
                  </thead>
                  <tbody>
                    {catItems.map((item) => {
                      const cfg = RESULT_CONFIG[item.result] || RESULT_CONFIG.pendiente
                      const Icon = cfg.icon
                      return (
                        <tr key={item.id} className="border-b last:border-0 hover:bg-gray-50">
                          <td className="px-4 py-2.5 text-gray-500 dark:text-gray-400 font-mono text-xs">{item.item_number}</td>
                          <td className="px-4 py-2.5">
                            <div className="font-medium text-gray-700">{item.description}</div>
                            {item.notes && <div className="text-xs text-gray-500 dark:text-gray-400 mt-0.5">{item.notes}</div>}
                          </td>
                          <td className="px-4 py-2.5 text-xs text-gray-600 dark:text-gray-300">{item.specification || '-'}</td>
                          <td className="px-4 py-2.5">
                            {d.status === 'en_curso' ? (
                              <select
                                value={item.result}
                                onChange={e => handleItemResult(item.id, e.target.value)}
                                className={`text-xs font-medium border rounded px-2 py-1 w-full ${cfg.color}`}
                                disabled={updateItemMutation.isPending}
                              >
                                <option value="pendiente">{t('resultPending')}</option>
                                <option value="aprobado">{t('resultApproved')}</option>
                                <option value="rechazado">{t('resultRejected')}</option>
                                <option value="condiciónal">{t('resultConditional')}</option>
                                <option value="no_aplica">{t('resultNotApplicable')}</option>
                              </select>
                            ) : (
                              <span className={`flex items-center justify-center gap-1 text-xs font-medium ${cfg.color}`}>
                                <Icon size={14} /> {t(cfg.labelKey)}
                              </span>
                            )}
                          </td>
                          <td className="px-4 py-2.5 text-xs text-gray-600 dark:text-gray-300">
                            {item.verified_by_name || '-'}
                            {item.verified_at && (
                              <div className="text-[10px] text-gray-500 dark:text-gray-400">
                                {new Date(item.verified_at).toLocaleDateString('es-ES')}
                              </div>
                            )}
                          </td>
                        </tr>
                      )
                    })}
                  </tbody>
                </table>
              </div>
            </div>
          )
        })}

        {/* Approve/Reject buttons */}
        {d.status === 'en_curso' && (
          <div className="flex items-center gap-3 mt-6 pt-4 border-t">
            <button
              onClick={() => handleApprove('aprobado')}
              disabled={approveMutation.isPending}
              className="flex items-center gap-2 px-4 py-2 bg-green-600 text-white rounded-lg hover:bg-green-700 text-sm font-medium"
            >
              <CheckCircle2 size={16} /> {t('approve')}
            </button>
            <button
              onClick={() => handleApprove('condiciónal')}
              disabled={approveMutation.isPending}
              className="flex items-center gap-2 px-4 py-2 bg-amber-500 text-white rounded-lg hover:bg-amber-600 text-sm font-medium"
            >
              <AlertTriangle size={16} /> {t('approveConditional')}
            </button>
            <button
              onClick={() => handleApprove('rechazado')}
              disabled={approveMutation.isPending}
              className="flex items-center gap-2 px-4 py-2 bg-red-500 text-white rounded-lg hover:bg-red-600 text-sm font-medium"
            >
              <XCircle size={16} /> {t('reject')}
            </button>
          </div>
        )}
      </div>
    )
  }

  // ── Detail loading ──
  if (selectedId && detailLoading) {
    return (
      <div className="flex items-center justify-center h-[40vh]">
        <Loader2 className="w-8 h-8 text-paver-blue animate-spin" />
      </div>
    )
  }

  // ── List view ──
  return (
    <div>
      <div className="flex items-center justify-between mb-6">
        <div>
          <h1 className="text-2xl font-bold text-gray-800 flex items-center gap-2">
            <ClipboardCheck size={24} className="text-paver-blue" />
            {t('homologation.title')}
          </h1>
          <p className="text-sm text-gray-600 dark:text-gray-300 mt-1">
            {t('subtitle')}
          </p>
        </div>
        <button
          onClick={() => setShowCreate(true)}
          className="flex items-center gap-2 px-4 py-2 bg-paver-blue text-white rounded-lg hover:bg-paver-blue/90 text-sm font-medium"
        >
          <Plus size={16} /> {t('newChecklist')}
        </button>
      </div>

      {/* Filter */}
      <div className="mb-4">
        <input
          type="text"
          value={dieIdFilter}
          onChange={e => setDieIdFilter(e.target.value)}
          placeholder={t('homologationChecklist.filtrarPorIdTroquel')}
          className="border rounded-lg px-3 py-2 text-sm w-64"
        />
      </div>

      {/* Create modal */}
      {showCreate && (
        <div className="mb-6 bg-white rounded-xl border p-4">
          <h3 className="font-semibold text-gray-700 mb-3">{t('createChecklistTitle')}</h3>
          <div className="flex items-end gap-3">
            <div className="flex-1">
              <label className="block text-xs text-gray-600 dark:text-gray-300 mb-1">{t('dieIdLabel')}</label>
              <input
                type="text"
                value={newDieId}
                onChange={e => setNewDieId(e.target.value)}
                placeholder={t('dieIdPlaceholder')}
                className="w-full border rounded-lg px-3 py-2 text-sm"
              />
            </div>
            <button
              onClick={handleCreate}
              disabled={createMutation.isPending || !newDieId.trim()}
              className="px-4 py-2 bg-green-600 text-white rounded-lg hover:bg-green-700 text-sm font-medium disabled:opacity-50"
            >
              {createMutation.isPending ? t('creating') : t('createWithTemplate')}
            </button>
            <button
              onClick={() => { setShowCreate(false); setNewDieId('') }}
              className="px-4 py-2 bg-gray-100 text-gray-600 rounded-lg hover:bg-gray-200 text-sm"
            >
              {t('cancel')}
            </button>
          </div>
        </div>
      )}

      {/* List */}
      {isLoading ? (
        <div className="flex items-center justify-center h-[30vh]">
          <Loader2 className="w-8 h-8 text-paver-blue animate-spin" />
        </div>
      ) : list.length === 0 ? (
        <div className="text-center py-12 bg-white rounded-xl border">
          <FileCheck size={48} className="mx-auto text-gray-300 mb-3" />
          <p className="text-gray-600 dark:text-gray-300">{t('noChecklists')}</p>
          <p className="text-xs text-gray-500 dark:text-gray-400 mt-1">{t('noChecklistsHint')}</p>
        </div>
      ) : (
        <div className="space-y-3">
          {list.map((cl) => {
            const total = cl.total_items || 0
            const ok = cl.items_ok || 0
            const statusBadge = STATUS_BADGES[cl.status] || STATUS_BADGES.en_curso
            return (
              <button
                key={cl.id}
                onClick={() => setSelectedId(cl.id)}
                className="w-full bg-white rounded-xl border p-4 hover:shadow-md hover:border-paver-gold/30 transition-all text-left flex items-center gap-4"
              >
                <div className="w-10 h-10 bg-paver-blue/10 rounded-lg flex items-center justify-center flex-shrink-0">
                  <ClipboardCheck size={20} className="text-paver-blue" />
                </div>
                <div className="flex-1 min-w-0">
                  <div className="flex items-center gap-2">
                    <span className="font-semibold text-gray-800">{cl.die_code || t('die')}</span>
                    <span className={`text-[10px] font-bold px-2 py-0.5 rounded-full ${statusBadge.color}`}>
                      {t(statusBadge.labelKey)}
                    </span>
                  </div>
                  <p className="text-xs text-gray-600 dark:text-gray-300 mt-0.5">
                    {cl.checklist_type} | {cl.created_by_name || 'N/A'} | {new Date(cl.created_at).toLocaleDateString('es-ES')}
                  </p>
                </div>
                <ProgressBadge total={total} ok={ok} />
                <ChevronRight size={18} className="text-gray-300 flex-shrink-0" />
              </button>
            )
          })}
        </div>
      )}
    </div>
  )
}
