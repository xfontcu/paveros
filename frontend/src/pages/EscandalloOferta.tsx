/**
 * EscandalloOferta.tsx — Escandallo de costes previo a OF
 * Compara coste estimado vs real con varianza y estado visual.
 */
import { useState } from 'react'
import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query'
import {
  Calculator, Plus, CheckCircle, XCircle, TrendingUp, TrendingDown, Minus,
  ChevronDown, ChevronRight, AlertTriangle,
} from 'lucide-react'
import { useTranslation } from 'react-i18next'
import api from '../services/api'
import EntityLink from '../components/ui/EntityLink'
import { GoToMaster, AddNewButton } from '../components/ui/DropdownActions'

interface CostEstimate {
  id: string
  of_number: string | null
  die_number: string | null
  manufacturing_order_id: string | null
  die_id: string | null
  material_cost_eur: number
  labor_cost_eur: number
  machining_cost_eur: number
  subcontract_cost_eur: number
  overhead_pct: number
  margin_pct: number
  total_estimated_eur: number
  total_real_eur: number | null
  variance_pct: number | null
  variance_status: 'ok' | 'warning' | 'critical' | 'pending'
  status: 'draft' | 'approved' | 'closed'
  notes: string | null
  created_at: string
  approved_at: string | null
  closed_at: string | null
}

const statusColor: Record<string, string> = {
  draft:    'bg-gray-100 text-gray-700',
  approved: 'bg-blue-100 text-blue-700',
  closed:   'bg-green-100 text-green-700',
}
function getStatusLabel(status: string, t: (key: string) => string): string {
  const labels: Record<string, string> = {
    draft: t('escandalloOferta.statusDraft'),
    approved: t('escandalloOferta.statusApproved'),
    closed: t('escandalloOferta.statusClosed'),
  }
  return labels[status] ?? status
}


const varianceColor: Record<string, string> = {
  ok:       'text-green-600',
  warning:  'text-amber-600',
  critical: 'text-red-600',
  pending:  'text-gray-500 dark:text-gray-400',
}

function VarianceIcon({ status }: { status: string }) {
  if (status === 'ok') return <TrendingDown size={14} className="inline text-green-500" />
  if (status === 'warning') return <TrendingUp size={14} className="inline text-amber-500" />
  if (status === 'critical') return <AlertTriangle size={14} className="inline text-red-500" />
  return <Minus size={14} className="inline text-gray-500 dark:text-gray-400" />
}

const emptyForm = {
  material_cost_eur: 0,
  labor_cost_eur: 0,
  machining_cost_eur: 0,
  subcontract_cost_eur: 0,
  overhead_pct: 15,
  margin_pct: 20,
  notes: '',
  manufacturing_order_id: '',
  die_id: '',
}

function fmt(n: number | null | undefined) {
  if (n == null) return '—'
  return n.toLocaleString('es-ES', { style: 'currency', currency: 'EUR', maximumFractionDigits: 0 })
}

export default function EscandalloOferta() {
  const { t } = useTranslation('escandalloOferta')
  const qc = useQueryClient()
  const [filterStatus, setFilterStatus] = useState<string>('')
  const [showForm, setShowForm] = useState(false)
  const [form, setForm] = useState({ ...emptyForm })
  const [formError, setFormError] = useState('')
  const [expanded, setExpanded] = useState<string | null>(null)
  const [closeModal, setCloseModal] = useState<{ id: string; name: string } | null>(null)
  const [realCost, setRealCost] = useState('')
  const [realNotes, setRealNotes] = useState('')

  const { data, isLoading } = useQuery<CostEstimate[]>({
    queryKey: ['cost-estimates', filterStatus],
    queryFn: () =>
      api.get('/commercial/cost-estimates', {
        params: { status: filterStatus || undefined, limit: 100 },
      }).then(r => (Array.isArray(r.data) ? r.data : (r.data?.items ?? []))),
  })

  const createMut = useMutation({
    mutationFn: (d: typeof emptyForm) => api.post('/commercial/cost-estimates', d),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['cost-estimates'] })
      setShowForm(false)
      setForm({ ...emptyForm })
      setFormError('')
    },
    onError: (e: unknown) => {
      const msg = (e as { response?: { data?: { detail?: string } } })?.response?.data?.detail
      setFormError(msg || 'Error al crear')
    },
  })

  const approveMut = useMutation({
    mutationFn: (id: string) => api.put(`/commercial/cost-estimates/${id}/approve`),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['cost-estimates'] }),
  })

  const closeMut = useMutation({
    mutationFn: ({ id, total_real_eur, notes }: { id: string; total_real_eur: number; notes?: string }) =>
      api.put(`/commercial/cost-estimates/${id}/close`, { total_real_eur, notes }),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['cost-estimates'] })
      setCloseModal(null)
      setRealCost('')
      setRealNotes('')
    },
  })

  const items = data ?? []

  // Totals
  const totals = items.reduce(
    (acc, ce) => {
      acc.estimated += ce.total_estimated_eur ?? 0
      if (ce.total_real_eur != null) acc.real += ce.total_real_eur
      return acc
    },
    { estimated: 0, real: 0 },
  )

  return (
    <div className="p-6 space-y-6">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div className="flex items-center gap-3">
          <Calculator size={24} className="text-yellow-600" />
          <div>
            <h1 className="text-2xl font-bold text-gray-900">{t('escandallo.title')}</h1>
            <p className="text-sm text-gray-600 dark:text-gray-300">{t('escandallo.subtitle')}</p>
          </div>
        </div>
        <button
          onClick={() => setShowForm(true)}
          className="flex items-center gap-2 bg-yellow-600 text-white px-4 py-2 rounded-lg hover:bg-yellow-700 text-sm font-medium"
        >
          <Plus size={16} /> {t('new')}
        </button>
      </div>

      {/* KPIs */}
      <div className="grid grid-cols-3 gap-4">
        <div className="bg-white rounded-xl border p-4">
          <p className="text-xs text-gray-600 dark:text-gray-300 mb-1">{t('costEstimates')}</p>
          <p className="text-2xl font-bold">{items.length}</p>
        </div>
        <div className="bg-white rounded-xl border p-4">
          <p className="text-xs text-gray-600 dark:text-gray-300 mb-1">{t('totalEstimated')}</p>
          <p className="text-2xl font-bold text-blue-700">{fmt(totals.estimated)}</p>
        </div>
        <div className="bg-white rounded-xl border p-4">
          <p className="text-xs text-gray-600 dark:text-gray-300 mb-1">{t('totalRealClosed')}</p>
          <p className="text-2xl font-bold text-green-700">{fmt(totals.real)}</p>
        </div>
      </div>

      {/* Filtros */}
      <div className="flex gap-2">
        {['', 'draft', 'approved', 'closed'].map(s => (
          <button
            key={s}
            onClick={() => setFilterStatus(s)}
            className={`px-3 py-1.5 text-sm rounded-lg border transition-colors ${
              filterStatus === s
                ? 'bg-yellow-600 text-white border-yellow-600'
                : 'bg-white text-gray-700 border-gray-300 hover:bg-gray-50'
            }`}
          >
            {s === '' ? t('all') : getStatusLabel(s, t)}
          </button>
        ))}
      </div>

      {/* Tabla */}
      <div className="bg-white rounded-xl border overflow-hidden">
        {isLoading ? (
          <div className="flex items-center justify-center h-32">
            <div className="animate-spin h-6 w-6 border-2 border-yellow-600 border-t-transparent rounded-full" />
          </div>
        ) : items.length === 0 ? (
          <div className="text-center py-16 text-gray-500 dark:text-gray-400">
            <Calculator size={40} className="mx-auto mb-2 opacity-30" />
            <p>{t('noItems')}</p>
          </div>
        ) : (
          <table className="w-full text-sm">
            <thead className="bg-gray-50 border-b">
              <tr>
                <th className="text-left px-4 py-3 text-xs font-semibold text-gray-600 uppercase tracking-wide w-6" />
                <th className="text-left px-4 py-3 text-xs font-semibold text-gray-600 uppercase tracking-wide">{t('ofDie')}</th>
                <th className="text-right px-4 py-3 text-xs font-semibold text-gray-600 uppercase tracking-wide">{t('estimated')}</th>
                <th className="text-right px-4 py-3 text-xs font-semibold text-gray-600 uppercase tracking-wide">{t('real')}</th>
                <th className="text-right px-4 py-3 text-xs font-semibold text-gray-600 uppercase tracking-wide">{t('variance')}</th>
                <th className="text-left px-4 py-3 text-xs font-semibold text-gray-600 uppercase tracking-wide">{t('status')}</th>
                <th className="text-right px-4 py-3 text-xs font-semibold text-gray-600 uppercase tracking-wide">{t('actions')}</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-gray-100">
              {items.map(ce => (
                <>
                  <tr
                    key={ce.id}
                    className="hover:bg-gray-50 cursor-pointer"
                    onClick={() => setExpanded(expanded === ce.id ? null : ce.id)}
                  >
                    <td className="px-4 py-3 text-gray-500 dark:text-gray-400">
                      {expanded === ce.id ? <ChevronDown size={14} /> : <ChevronRight size={14} />}
                    </td>
                    <td className="px-4 py-3">
                      <div className="space-y-0.5">
                        {ce.manufacturing_order_id && ce.of_number ? (
                          <EntityLink type="manufacturing-order" id={ce.manufacturing_order_id} label={`OF ${ce.of_number}`} showIcon />
                        ) : (
                          <span className="text-gray-500 dark:text-gray-400 text-xs">{t('escandalloOferta.noOf')}</span>
                        )}
                        {ce.die_id && ce.die_number ? (
                          <EntityLink type="die" id={ce.die_id} label={ce.die_number} showIcon />
                        ) : (
                          <span className="text-gray-500 dark:text-gray-400 text-xs">{t('escandalloOferta.noDie')}</span>
                        )}
                      </div>
                    </td>
                    <td className="px-4 py-3 text-right font-medium text-blue-700">
                      {fmt(ce.total_estimated_eur)}
                    </td>
                    <td className="px-4 py-3 text-right font-medium">
                      {ce.total_real_eur != null ? fmt(ce.total_real_eur) : <span className="text-gray-500 dark:text-gray-400">—</span>}
                    </td>
                    <td className={`px-4 py-3 text-right font-medium ${varianceColor[ce.variance_status]}`}>
                      <VarianceIcon status={ce.variance_status} />
                      {ce.variance_pct != null ? ` ${ce.variance_pct > 0 ? '+' : ''}${ce.variance_pct.toFixed(1)}%` : ' —'}
                    </td>
                    <td className="px-4 py-3">
                      <span className={`px-2 py-0.5 rounded-full text-xs font-medium ${statusColor[ce.status]}`}>
                        {getStatusLabel(ce.status, t)}
                      </span>
                    </td>
                    <td className="px-4 py-3 text-right">
                      <div className="flex items-center justify-end gap-2" onClick={e => e.stopPropagation()}>
                        {ce.status === 'draft' && (
                          <button
                            onClick={() => approveMut.mutate(ce.id)}
                            className="p-1.5 rounded hover:bg-blue-50 text-blue-600"
                            title={t('approve')}
                          >
                            <CheckCircle size={15} />
                          </button>
                        )}
                        {(ce.status === 'draft' || ce.status === 'approved') && (
                          <button
                            onClick={() => setCloseModal({ id: ce.id, name: ce.of_number || ce.die_number || ce.id.slice(0,8) })}
                            className="p-1.5 rounded hover:bg-green-50 text-green-600"
                            title={t('close')}
                          >
                            <XCircle size={15} />
                          </button>
                        )}
                      </div>
                    </td>
                  </tr>
                  {expanded === ce.id && (
                    <tr key={`${ce.id}-detail`} className="bg-yellow-50">
                      <td colSpan={7} className="px-6 py-4">
                        <div className="grid grid-cols-4 gap-4 text-sm">
                          <div>
                            <p className="text-xs text-gray-600 dark:text-gray-300 mb-1">{t('material')}</p>
                            <p className="font-medium">{fmt(ce.material_cost_eur)}</p>
                          </div>
                          <div>
                            <p className="text-xs text-gray-600 dark:text-gray-300 mb-1">{t('labor')}</p>
                            <p className="font-medium">{fmt(ce.labor_cost_eur)}</p>
                          </div>
                          <div>
                            <p className="text-xs text-gray-600 dark:text-gray-300 mb-1">{t('machining')}</p>
                            <p className="font-medium">{fmt(ce.machining_cost_eur)}</p>
                          </div>
                          <div>
                            <p className="text-xs text-gray-600 dark:text-gray-300 mb-1">{t('subcontract')}</p>
                            <p className="font-medium">{fmt(ce.subcontract_cost_eur)}</p>
                          </div>
                          <div>
                            <p className="text-xs text-gray-600 dark:text-gray-300 mb-1">{t('overhead')}</p>
                            <p className="font-medium">{ce.overhead_pct}%</p>
                          </div>
                          <div>
                            <p className="text-xs text-gray-600 dark:text-gray-300 mb-1">{t('margin')}</p>
                            <p className="font-medium">{ce.margin_pct}%</p>
                          </div>
                          <div>
                            <p className="text-xs text-gray-600 dark:text-gray-300 mb-1">{t('approved')}</p>
                            <p className="font-medium">{ce.approved_at ? new Date(ce.approved_at).toLocaleDateString('es-ES') : '—'}</p>
                          </div>
                          <div>
                            <p className="text-xs text-gray-600 dark:text-gray-300 mb-1">{t('closed')}</p>
                            <p className="font-medium">{ce.closed_at ? new Date(ce.closed_at).toLocaleDateString('es-ES') : '—'}</p>
                          </div>
                          {ce.notes && (
                            <div className="col-span-4">
                              <p className="text-xs text-gray-600 dark:text-gray-300 mb-1">{t('notes')}</p>
                              <p className="text-gray-700">{ce.notes}</p>
                            </div>
                          )}
                        </div>
                      </td>
                    </tr>
                  )}
                </>
              ))}
            </tbody>
          </table>
        )}
      </div>

      {/* Modal Nuevo Escandallo */}
      {showForm && (
        <div className="fixed inset-0 bg-black/50 flex items-center justify-center z-50">
          <div className="bg-white rounded-xl p-6 w-full max-w-lg space-y-4 shadow-xl">
            <h2 className="text-lg font-semibold flex items-center gap-2">
              <Calculator size={18} className="text-yellow-600" /> {t('new')}
            </h2>
            <div className="grid grid-cols-2 gap-3">
              {[
                { key: 'material_cost_eur',     label: t('material') },
                { key: 'labor_cost_eur',         label: t('laborLabel') },
                { key: 'machining_cost_eur',     label: t('machiningLabel') },
                { key: 'subcontract_cost_eur',   label: t('subcontractLabel') },
                { key: 'overhead_pct',           label: t('overheadLabel') },
                { key: 'margin_pct',             label: t('marginLabel') },
              ].map(({ key, label }) => (
                <div key={key}>
                  <label className="text-xs text-gray-600">{label}</label>
                  <input
                    type="number"
                    step="0.01"
                    className="w-full border rounded px-2 py-1 text-sm mt-0.5"
                    value={(form as Record<string, unknown>)[key] as number}
                    onChange={e => setForm(f => ({ ...f, [key]: parseFloat(e.target.value) || 0 }))}
                  />
                </div>
              ))}
            </div>
            <div>
              <div className="flex items-center gap-1 mb-0.5">
                <label className="text-xs text-gray-600">{t('ofIdLabel')}</label>
                <GoToMaster path="/manufacturing-orders" title={t('escandalloOferta.manufacturingOrders')} />
                <AddNewButton path="/manufacturing-orders?new=true" title={t('escandalloOferta.manufacturingOrder')} />
              </div>
              <input
                type="text"
                placeholder={t('ofIdPlaceholder')}
                className="w-full border rounded px-2 py-1 text-sm mt-0.5"
                value={form.manufacturing_order_id}
                onChange={e => setForm(f => ({ ...f, manufacturing_order_id: e.target.value }))}
              />
            </div>
            <div>
              <div className="flex items-center gap-1 mb-0.5">
                <label className="text-xs text-gray-600">{t('dieIdLabel')}</label>
                <GoToMaster path="/dies" title={t('escandalloOferta.dies')} />
                <AddNewButton path="/dies/new" title={t('escandalloOferta.die')} />
              </div>
              <input
                type="text"
                placeholder={t('dieIdPlaceholder')}
                className="w-full border rounded px-2 py-1 text-sm mt-0.5"
                value={form.die_id}
                onChange={e => setForm(f => ({ ...f, die_id: e.target.value }))}
              />
            </div>
            <div>
              <label className="text-xs text-gray-600">{t('notes')}</label>
              <textarea
                rows={2}
                className="w-full border rounded px-2 py-1 text-sm mt-0.5"
                value={form.notes}
                onChange={e => setForm(f => ({ ...f, notes: e.target.value }))}
              />
            </div>
            {/* Preview total estimado */}
            <div className="bg-yellow-50 rounded-lg p-3 text-sm">
              <span className="text-gray-600">{t('totalEstimated')}: </span>
              <span className="font-bold text-yellow-700">
                {fmt(
                  (form.material_cost_eur + form.labor_cost_eur + form.machining_cost_eur + form.subcontract_cost_eur)
                  * (1 + form.overhead_pct / 100)
                  * (1 + form.margin_pct / 100)
                )}
              </span>
            </div>
            {formError && <p className="text-red-600 text-sm">{formError}</p>}
            <div className="flex justify-end gap-2">
              <button onClick={() => setShowForm(false)} className="px-4 py-2 rounded border text-sm text-gray-600 hover:bg-gray-50">
                {t('cancel')}
              </button>
              <button
                onClick={() => {
                  const payload = {
                    ...form,
                    manufacturing_order_id: form.manufacturing_order_id || undefined,
                    die_id: form.die_id || undefined,
                    notes: form.notes || undefined,
                  }
                  createMut.mutate(payload as typeof emptyForm)
                }}
                disabled={createMut.isPending}
                className="px-4 py-2 rounded bg-yellow-600 text-white text-sm font-medium hover:bg-yellow-700 disabled:opacity-50"
              >
                {createMut.isPending ? t('creating') : t('create')}
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Modal Cerrar con coste real */}
      {closeModal && (
        <div className="fixed inset-0 bg-black/50 flex items-center justify-center z-50">
          <div className="bg-white rounded-xl p-6 w-full max-w-sm space-y-4 shadow-xl">
            <h2 className="text-lg font-semibold">{t('close')}</h2>
            <p className="text-sm text-gray-600">{t('closeDescription', { name: closeModal.name })}</p>
            <div>
              <label className="text-xs text-gray-600">{t('realCostLabel')}</label>
              <input
                type="number"
                step="0.01"
                className="w-full border rounded px-2 py-1 text-sm mt-0.5"
                value={realCost}
                onChange={e => setRealCost(e.target.value)}
              />
            </div>
            <div>
              <label className="text-xs text-gray-600">{t('notesOptional')}</label>
              <textarea
                rows={2}
                className="w-full border rounded px-2 py-1 text-sm mt-0.5"
                value={realNotes}
                onChange={e => setRealNotes(e.target.value)}
              />
            </div>
            <div className="flex justify-end gap-2">
              <button onClick={() => setCloseModal(null)} className="px-4 py-2 rounded border text-sm text-gray-600 hover:bg-gray-50">
                {t('cancel')}
              </button>
              <button
                disabled={!realCost || closeMut.isPending}
                onClick={() =>
                  closeMut.mutate({
                    id: closeModal.id,
                    total_real_eur: parseFloat(realCost),
                    notes: realNotes || undefined,
                  })
                }
                className="px-4 py-2 rounded bg-green-600 text-white text-sm font-medium hover:bg-green-700 disabled:opacity-50"
              >
                {closeMut.isPending ? t('closing') : t('closeEscandallo')}
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  )
}
