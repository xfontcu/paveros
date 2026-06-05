/**
 * ControlPlanEditor - PaverBD Migration 103
 * CRUD for control plans in the Cascade system.
 * Header, items table, inline editing, approval workflow.
 */
import { useState, useEffect, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import { useParams, useNavigate } from 'react-router-dom'
import {
  Plus, Trash2, Save, CheckCircle, Copy,
  Star, Loader2, GripVertical, AlertTriangle
} from 'lucide-react'
import { PageHeader } from '../components/ui/PageHeader'
import { getErrorMessage } from '../services/api'
import { controlPlansApi } from '../services/api'
import { useAuth } from '../contexts/AuthContext'

interface ControlPlanItem {
  cpi_id: number
  cp_id: number
  item_number: number
  operation_name: string | null
  characteristic: string
  char_type: string
  specification: string | null
  tolerance: string | null
  measurement_method: string | null
  sample_size: string | null
  sample_frequency: string | null
  control_method: string | null
  reaction_plan: string | null
  is_critical: boolean
  is_significant: boolean
  created_at: string
  [key: string]: unknown
}

interface ControlPlan {
  id: string
  plan_code: string
  plan_type: string
  title: string
  revisión: number
  product_id: string | null
  die_id: string | null
  amfe_id: string | null
  status: string
  approved_by: string | null
  approved_at: string | null
  initial_series_count: number
  requires_supervisor_approval: boolean
  created_at: string
  is_active: boolean
  items: ControlPlanItem[]
  [key: string]: unknown
}

export default function ControlPlanEditor() {
  const { t } = useTranslation()

  const statusConfig: Record<string, { label: string; bg: string; text: string }> = {
    borrador:    { label: t('controlPlanEditor.draft'),      bg: 'bg-gray-700',       text: 'text-gray-300' },
    en_revisión: { label: t('controlPlanEditor.inReview'),   bg: 'bg-yellow-900/60', text: 'text-yellow-300' },
    aprobado:    { label: t('controlPlanEditor.approved'),   bg: 'bg-green-900/60',  text: 'text-green-300' },
    aprobada:    { label: t('controlPlanEditor.approved'),   bg: 'bg-green-900/60',  text: 'text-green-300' },
    obsoleto:    { label: t('controlPlanEditor.obsolete'),   bg: 'bg-red-900/60',    text: 'text-red-300' },
    obsoleta:    { label: t('controlPlanEditor.obsolete'),   bg: 'bg-red-900/60',    text: 'text-red-300' },
  }

  const charTypeOptions = [
    { value: 'visual', label: t('controlPlanEditor.visual') },
    { value: 'dimensional', label: t('controlPlanEditor.dimensional') },
    { value: 'funciónal', label: t('controlPlanEditor.functional') },
  ]

  const frequencyOptions = ['100%', '1/50', '1/200', '1/lote']
  const { id: planId } = useParams<{ id: string }>()
  const navigate = useNavigate()
  const { user } = useAuth()
  const [plan, setPlan] = useState<ControlPlan | null>(null)
  const [loading, setLoading] = useState(true)
  const [saving, setSaving] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [showAddItem, setShowAddItem] = useState(false)
  const [newItem, setNewItem] = useState({
    item_number: 1,
    operation_name: '',
    characteristic: '',
    char_type: 'dimensional',
    specification: '',
    tolerance: '',
    measurement_method: '',
    sample_size: '5',
    sample_frequency: '1/50',
    control_method: '',
    reaction_plan: '',
    is_critical: false,
    is_significant: false,
  })

  const isEditable = plan?.status === 'borrador'
  const canApprove = (user?.security_level ?? 0) >= 4

  const loadPlan = useCallback(async () => {
    if (!planId) return
    setLoading(true)
    try {
      const data = await controlPlansApi.detail(planId)
      setPlan(data)
    } catch (err) {
      setError(getErrorMessage(err))
    } finally {
      setLoading(false)
    }
  }, [planId])

  useEffect(() => {
    loadPlan()
  }, [loadPlan])

  const handleAddItem = async () => {
    if (!planId || !newItem.characteristic) return
    setSaving(true)
    try {
      await controlPlansApi.addItem(planId, newItem)
      setShowAddItem(false)
      setNewItem({ ...newItem, item_number: newItem.item_number + 1, characteristic: '', specification: '', tolerance: '' })
      await loadPlan()
    } catch (err) {
      setError(getErrorMessage(err))
    } finally {
      setSaving(false)
    }
  }

  const handleDeleteItem = async (itemId: number) => {
    try {
      await controlPlansApi.deleteItem(itemId)
      await loadPlan()
    } catch (err) {
      setError(getErrorMessage(err))
    }
  }

  const handleApprove = async () => {
    if (!planId) return
    setSaving(true)
    try {
      await controlPlansApi.approve(planId)
      await loadPlan()
    } catch (err) {
      setError(getErrorMessage(err))
    } finally {
      setSaving(false)
    }
  }

  const handleNewRevision = async () => {
    if (!planId) return
    setSaving(true)
    try {
      const result = await controlPlansApi.newRevision(planId)
      navigate(`/quality/control-plans/${result.id}/edit`)
    } catch (err) {
      setError(getErrorMessage(err))
    } finally {
      setSaving(false)
    }
  }

  if (loading) {
    return (
      <div className="min-h-screen bg-gray-950 flex items-center justify-center">
        <Loader2 className="w-8 h-8 animate-spin text-blue-400" />
      </div>
    )
  }

  if (!plan) {
    return (
      <div className="min-h-screen bg-gray-950 text-gray-100 p-6">
        <p className="text-red-400">{t('controlPlanEditor.notFound')}</p>
      </div>
    )
  }

  const sc = statusConfig[plan.status] || statusConfig.borrador

  return (
    <div className="min-h-screen bg-gray-950 text-gray-100 p-6">
      {/* Header */}
      <PageHeader
        onBack={() => navigate(-1)}
        title={plan.plan_code}
        subtitle={<>{plan.title}</>}
        badges={
          <>
            <span className={`px-2.5 py-0.5 rounded-full text-xs font-semibold ${sc.bg} ${sc.text}`}>{sc.label}</span>
            <span className="text-sm text-gray-600 dark:text-gray-300">Rev {plan.revisión}</span>
          </>
        }
        actions={
          <div className="flex items-center gap-2">
            {isEditable && canApprove && (
              <button
                onClick={handleApprove}
                disabled={saving}
                className="flex items-center gap-2 px-4 py-2 bg-green-700 hover:bg-green-600 text-white rounded-lg text-sm font-medium transition-colors disabled:opacity-50"
              >
                <CheckCircle size={16} /> {t('controlPlanEditor.approve')}
              </button>
            )}
            {(plan.status === 'aprobada' || plan.status === 'aprobado') ? (
              <button
                onClick={handleNewRevision}
                disabled={saving}
                className="flex items-center gap-2 px-4 py-2 bg-blue-700 hover:bg-blue-600 text-white rounded-lg text-sm font-medium transition-colors disabled:opacity-50"
              >
                <Copy size={16} /> {t('controlPlanEditor.newRevision')}
              </button>
            ) : null}
          </div>
        }
        className="mb-6"
      />

      {error && (
        <div className="mb-4 px-4 py-3 bg-red-900/30 border border-red-800 rounded-xl text-red-300 text-sm flex items-center gap-2">
          <AlertTriangle size={16} /> {error}
        </div>
      )}

      {/* Plan info cards */}
      <div className="grid grid-cols-2 md:grid-cols-4 gap-4 mb-6">
        <div className="bg-gray-900 rounded-xl border border-gray-800 p-4">
          <p className="text-xs text-gray-600 dark:text-gray-300 mb-1">{t('controlPlanEditor.initialSeries')}</p>
          <p className="text-xl font-bold">{plan.initial_series_count}</p>
        </div>
        <div className="bg-gray-900 rounded-xl border border-gray-800 p-4">
          <p className="text-xs text-gray-600 dark:text-gray-300 mb-1">{t('controlPlanEditor.supervisorRequired')}</p>
          <p className="text-xl font-bold">{plan.requires_supervisor_approval ? t('common.yes') : t('common.no')}</p>
        </div>
        <div className="bg-gray-900 rounded-xl border border-gray-800 p-4">
          <p className="text-xs text-gray-600 dark:text-gray-300 mb-1">{t('controlPlanEditor.items')}</p>
          <p className="text-xl font-bold">{plan.items?.length || 0}</p>
        </div>
        <div className="bg-gray-900 rounded-xl border border-gray-800 p-4">
          <p className="text-xs text-gray-600 dark:text-gray-300 mb-1">{t('controlPlanEditor.critical')}</p>
          <p className="text-xl font-bold text-red-400">
            {plan.items?.filter(i => i.is_critical).length || 0}
          </p>
        </div>
      </div>

      {/* Items table */}
      <div className="bg-gray-900 rounded-xl border border-gray-800 overflow-hidden">
        <div className="flex items-center justify-between px-4 py-3 border-b border-gray-800">
          <h2 className="text-sm font-semibold text-gray-500 dark:text-gray-400">{t('controlPlanEditor.controlPoints')}</h2>
          {isEditable && (
            <button
              onClick={() => setShowAddItem(true)}
              className="flex items-center gap-1.5 px-3 py-1.5 bg-blue-600 hover:bg-blue-500 text-white rounded-lg text-xs font-medium transition-colors"
            >
              <Plus size={14} /> {t('common.add')}
            </button>
          )}
        </div>

        <div className="overflow-x-auto">
          <table className="w-full text-sm">
            <thead>
              <tr className="bg-gray-800/50 text-gray-500 dark:text-gray-400 text-xs">
                <th className="py-2 px-3 text-left w-8">#</th>
                <th className="py-2 px-3 text-left">{t('controlPlanEditor.type')}</th>
                <th className="py-2 px-3 text-left">{t('controlPlanEditor.characteristic')}</th>
                <th className="py-2 px-3 text-left">{t('controlPlanEditor.specification')}</th>
                <th className="py-2 px-3 text-left">{t('controlPlanEditor.tolerance')}</th>
                <th className="py-2 px-3 text-left">{t('controlPlanEditor.method')}</th>
                <th className="py-2 px-3 text-left">{t('controlPlanEditor.frequency')}</th>
                <th className="py-2 px-3 text-center w-8">{t('controlPlanEditor.crit')}</th>
                {isEditable && <th className="py-2 px-3 text-center w-10"></th>}
              </tr>
            </thead>
            <tbody>
              {(plan.items || []).map((item) => (
                <tr key={item.cpi_id} className="border-t border-gray-800 hover:bg-gray-800/30">
                  <td className="py-2 px-3 text-gray-600 dark:text-gray-300 flex items-center gap-1">
                    {isEditable && <GripVertical size={12} className="text-gray-600" />}
                    {item.item_number}
                  </td>
                  <td className="py-2 px-3">
                    <span className={`px-2 py-0.5 rounded text-xs font-medium ${
                      item.char_type === 'visual' ? 'bg-purple-900/40 text-purple-300' :
                      item.char_type === 'dimensional' ? 'bg-blue-900/40 text-blue-300' :
                      'bg-green-900/40 text-green-300'
                    }`}>
                      {item.char_type}
                    </span>
                  </td>
                  <td className="py-2 px-3 text-gray-200">{item.characteristic}</td>
                  <td className="py-2 px-3 text-gray-500 dark:text-gray-400">{item.specification || '-'}</td>
                  <td className="py-2 px-3 text-gray-500 dark:text-gray-400">{item.tolerance || '-'}</td>
                  <td className="py-2 px-3 text-gray-500 dark:text-gray-400">{item.measurement_method || '-'}</td>
                  <td className="py-2 px-3 text-gray-500 dark:text-gray-400">{item.sample_frequency || '-'}</td>
                  <td className="py-2 px-3 text-center">
                    {item.is_critical && <Star size={14} className="text-red-400 fill-red-400 mx-auto" />}
                  </td>
                  {isEditable && (
                    <td className="py-2 px-3 text-center">
                      <button
                        onClick={() => handleDeleteItem(item.cpi_id)}
                        className="p-1 hover:bg-red-900/30 rounded text-red-400"
                      >
                        <Trash2 size={14} />
                      </button>
                    </td>
                  )}
                </tr>
              ))}
              {(!plan.items || plan.items.length === 0) && (
                <tr>
                  <td colSpan={isEditable ? 9 : 8} className="py-8 text-center text-gray-600 dark:text-gray-300">
                    {t('controlPlanEditor.noPoints')}
                  </td>
                </tr>
              )}
            </tbody>
          </table>
        </div>
      </div>

      {/* Add item modal */}
      {showAddItem && (
        <div className="fixed inset-0 z-50 bg-black/60 flex items-center justify-center p-4">
          <div className="bg-gray-900 rounded-2xl border border-gray-700 w-full max-w-lg p-6">
            <h3 className="text-lg font-semibold mb-4">{t('controlPlanEditor.newPoint')}</h3>

            <div className="space-y-3">
              <div className="grid grid-cols-2 gap-3">
                <div>
                  <label className="text-xs text-gray-500 dark:text-gray-400">{t('controlPlanEditor.itemNumber')}</label>
                  <input
                    type="number"
                    value={newItem.item_number}
                    onChange={e => setNewItem({ ...newItem, item_number: parseInt(e.target.value) || 1 })}
                    className="w-full mt-1 px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-sm"
                  />
                </div>
                <div>
                  <label className="text-xs text-gray-500 dark:text-gray-400">{t('controlPlanEditor.typeLabel')}</label>
                  <select
                    value={newItem.char_type}
                    onChange={e => setNewItem({ ...newItem, char_type: e.target.value })}
                    className="w-full mt-1 px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-sm"
                  >
                    {charTypeOptions.map(o => <option key={o.value} value={o.value}>{o.label}</option>)}
                  </select>
                </div>
              </div>

              <div>
                <label className="text-xs text-gray-500 dark:text-gray-400">{t('controlPlanEditor.characteristicRequired')}</label>
                <input
                  type="text"
                  value={newItem.characteristic}
                  onChange={e => setNewItem({ ...newItem, characteristic: e.target.value })}
                  placeholder={t('controlPlanEditor.longitudRebabasGalgaMontaje')}
                  className="w-full mt-1 px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-sm"
                />
              </div>

              {newItem.char_type === 'dimensional' && (
                <div className="grid grid-cols-2 gap-3">
                  <div>
                    <label className="text-xs text-gray-500 dark:text-gray-400">{t('controlPlanEditor.specificationNominal')}</label>
                    <input
                      type="text"
                      value={newItem.specification}
                      onChange={e => setNewItem({ ...newItem, specification: e.target.value })}
                      placeholder="12.50 mm"
                      className="w-full mt-1 px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-sm"
                    />
                  </div>
                  <div>
                    <label className="text-xs text-gray-500 dark:text-gray-400">{t('controlPlanEditor.toleranceLabel')}</label>
                    <input
                      type="text"
                      value={newItem.tolerance}
                      onChange={e => setNewItem({ ...newItem, tolerance: e.target.value })}
                      placeholder="+0.05 / -0.03"
                      className="w-full mt-1 px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-sm"
                    />
                  </div>
                </div>
              )}

              <div className="grid grid-cols-2 gap-3">
                <div>
                  <label className="text-xs text-gray-500 dark:text-gray-400">{t('controlPlanEditor.measurementMethodLabel')}</label>
                  <input
                    type="text"
                    value={newItem.measurement_method}
                    onChange={e => setNewItem({ ...newItem, measurement_method: e.target.value })}
                    placeholder={t('controlPlanEditor.instrumentPlaceholder')}
                    className="w-full mt-1 px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-sm"
                  />
                </div>
                <div>
                  <label className="text-xs text-gray-500 dark:text-gray-400">{t('controlPlanEditor.frequencyLabel')}</label>
                  <select
                    value={newItem.sample_frequency}
                    onChange={e => setNewItem({ ...newItem, sample_frequency: e.target.value })}
                    className="w-full mt-1 px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-sm"
                  >
                    {frequencyOptions.map(f => <option key={f} value={f}>{f}</option>)}
                  </select>
                </div>
              </div>

              <div className="flex items-center gap-4">
                <label className="flex items-center gap-2 cursor-pointer">
                  <input
                    type="checkbox"
                    checked={newItem.is_critical}
                    onChange={e => setNewItem({ ...newItem, is_critical: e.target.checked })}
                    className="rounded bg-gray-800 border-gray-600"
                  />
                  <span className="text-sm text-red-400 flex items-center gap-1">
                    <Star size={12} className="fill-red-400" /> {t('controlPlanEditor.criticalFmea')}
                  </span>
                </label>
              </div>
            </div>

            <div className="flex justify-end gap-3 mt-6">
              <button
                onClick={() => setShowAddItem(false)}
                className="px-4 py-2 text-gray-500 dark:text-gray-400 hover:text-gray-200 text-sm"
              >
                {t('common.cancel')}
              </button>
              <button
                onClick={handleAddItem}
                disabled={saving || !newItem.characteristic}
                className="flex items-center gap-2 px-5 py-2 bg-blue-600 hover:bg-blue-500 text-white rounded-lg text-sm font-medium disabled:opacity-50"
              >
                {saving ? <Loader2 size={14} className="animate-spin" /> : <Save size={14} />}
                {t('common.save')}
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  )
}
