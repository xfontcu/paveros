/**
 * FeasibilityEditor - PaverBD Migration 106
 * CRUD for feasibility studies with all study fields,
 * result selector, conditional fields, and list mode.
 */
import { useState, useEffect, useCallback } from 'react'
import { useParams, useNavigate } from 'react-router-dom'
import { useTranslation } from 'react-i18next'
import {
  FileSearch, Save, CheckCircle, ArrowLeft, Plus,
  RefreshCw, AlertTriangle, ChevronRight,
} from 'lucide-react'
import { engineeringWorkflowApi } from '../services/api'

interface FeasibilityStudy {
  id: string
  study_code: string
  status: string
  feasibility_result: string | null
  customer_name: string | null
  part_reference: string | null
  part_description: string | null
  material_grade: string | null
  material_thickness: number | null
  material_width: number | null
  annual_volume: number | null
  part_weight_kg: number | null
  die_type: string | null
  die_stations: number | null
  estimated_force_tons: number | null
  required_press_type: string | null
  estimated_die_cost_eur: number | null
  estimated_piece_cost_eur: number | null
  estimated_lead_weeks: number | null
  risks: string | null
  notes: string | null
  created_at: string
  studied_by_name?: string | null
  approved_by_name?: string | null
}

export default function FeasibilityEditor() {
  const { id } = useParams<{ id: string }>()
  const { t } = useTranslation()
  const navigate = useNavigate()
  const isNew = !id || id === 'new'
  const isListMode = !id

  // List state
  const [studies, setStudies] = useState<FeasibilityStudy[]>([])
  const [listLoading, setListLoading] = useState(false)

  // Editor state
  const [study, setStudy] = useState<Partial<FeasibilityStudy>>({})
  const [loading, setLoading] = useState(false)
  const [saving, setSaving] = useState(false)
  const [error, setError] = useState('')
  const [success, setSuccess] = useState('')

  const loadList = useCallback(async () => {
    setListLoading(true)
    try {
      const res = await engineeringWorkflowApi.feasibilityList()
      setStudies(res.items || [])
    } catch { /* empty */ } finally { setListLoading(false) }
  }, [])

  const loadStudy = useCallback(async (studyId: string) => {
    setLoading(true)
    try {
      const res = await engineeringWorkflowApi.feasibilityGet(studyId)
      setStudy(res)
      setError('')
    } catch { setError('Study not found') } finally { setLoading(false) }
  }, [])

  useEffect(() => {
    if (isListMode) { loadList() }
    else if (!isNew && id) { loadStudy(id) }
  }, [isListMode, isNew, id, loadList, loadStudy])

  const handleSave = async () => {
    setSaving(true)
    setError('')
    setSuccess('')
    try {
      if (isNew) {
        const res = await engineeringWorkflowApi.feasibilityCreate(study)
        setSuccess(`Study ${res.study_code} created`)
        setTimeout(() => navigate('/engineering/feasibility'), 1000)
      } else if (id) {
        await engineeringWorkflowApi.feasibilityUpdate(id, study)
        setSuccess('Study updated')
      }
    } catch (e: unknown) {
      setError(e instanceof Error ? e.message : 'Save failed')
    } finally { setSaving(false) }
  }

  const handleApprove = async () => {
    if (!id) return
    try {
      await engineeringWorkflowApi.feasibilityApprove(id)
      setSuccess('Study approved')
      loadStudy(id)
    } catch (e: unknown) {
      setError(e instanceof Error ? e.message : 'Approve failed')
    }
  }

  const field = (label: string, key: keyof FeasibilityStudy, type = 'text', opts?: { options?: string[]; wide?: boolean }) => (
    <div className={opts?.wide ? 'sm:col-span-2' : ''}>
      <label className="block text-xs font-medium text-gray-600 dark:text-gray-300 mb-1">{label}</label>
      {opts?.options ? (
        <select
          value={(study[key] as string) || ''}
          onChange={e => setStudy(prev => ({ ...prev, [key]: e.target.value || null }))}
          className="w-full px-3 py-2 border rounded-lg text-sm bg-white focus:ring-2 focus:ring-paver-blue/30 focus:border-paver-blue"
        >
          <option value="">--</option>
          {opts.options.map(o => <option key={o} value={o}>{o}</option>)}
        </select>
      ) : (
        <input
          type={type}
          value={(study[key] as string | number) ?? ''}
          onChange={e => setStudy(prev => ({
            ...prev,
            [key]: type === 'number' ? (e.target.value === '' ? null : Number(e.target.value)) : e.target.value
          }))}
          className="w-full px-3 py-2 border rounded-lg text-sm focus:ring-2 focus:ring-paver-blue/30 focus:border-paver-blue"
        />
      )}
    </div>
  )

  // ── List Mode ──
  if (isListMode) {
    const statusColor: Record<string, string> = {
      borrador: 'bg-gray-100 text-gray-700',
      en_estudio: 'bg-blue-100 text-blue-700',
      completado: 'bg-yellow-100 text-yellow-700',
      aprobado: 'bg-green-100 text-green-700',
    }
    return (
      <div className="space-y-4">
        <div className="flex items-center justify-between">
          <h1 className="text-2xl font-bold text-gray-900">
            {t('engWorkflow.feasibilityStudies', 'Feasibility Studies')}
          </h1>
          <button
            onClick={() => navigate('/engineering/feasibility')}
            className="px-4 py-2 bg-paver-blue text-white rounded-lg text-sm font-medium hover:bg-paver-blue/90 flex items-center gap-2"
          >
            <Plus className="w-4 h-4" /> {t('common.new', 'New')}
          </button>
        </div>
        {listLoading ? (
          <div className="flex justify-center py-12"><RefreshCw className="w-6 h-6 animate-spin text-paver-blue" /></div>
        ) : studies.length === 0 ? (
          <div className="bg-white rounded-xl border p-8 text-center text-gray-500 dark:text-gray-400">
            <FileSearch className="w-10 h-10 mx-auto mb-2 opacity-40" />
            <p>{t('engWorkflow.noStudies', 'No feasibility studies yet')}</p>
          </div>
        ) : (
          <div className="bg-white rounded-xl shadow-sm border overflow-hidden">
            <table className="w-full text-sm">
              <thead className="bg-gray-50 border-b">
                <tr>
                  <th className="text-left px-4 py-3 font-medium text-gray-600 dark:text-gray-300">{t('feasibilityEditor.code')}</th>
                  <th className="text-left px-4 py-3 font-medium text-gray-600 dark:text-gray-300">{t('feasibilityEditor.customer')}</th>
                  <th className="text-left px-4 py-3 font-medium text-gray-600 dark:text-gray-300">{t('feasibilityEditor.partRef')}</th>
                  <th className="text-left px-4 py-3 font-medium text-gray-600 dark:text-gray-300">{t('feasibilityEditor.result')}</th>
                  <th className="text-left px-4 py-3 font-medium text-gray-600 dark:text-gray-300">{t('feasibilityEditor.status')}</th>
                  <th className="text-left px-4 py-3 font-medium text-gray-600 dark:text-gray-300">{t('feasibilityEditor.date')}</th>
                  <th className="w-10"></th>
                </tr>
              </thead>
              <tbody className="divide-y">
                {studies.map(s => (
                  <tr
                    key={s.id}
                    onClick={() => navigate(`/engineering/feasibility/${s.id}`)}
                    className="hover:bg-gray-50 cursor-pointer"
                  >
                    <td className="px-4 py-3 font-mono text-xs">{s.study_code}</td>
                    <td className="px-4 py-3">{s.customer_name || '-'}</td>
                    <td className="px-4 py-3">{s.part_reference || '-'}</td>
                    <td className="px-4 py-3">
                      {s.feasibility_result ? (
                        <span className={`px-2 py-0.5 rounded text-xs font-medium ${
                          s.feasibility_result === 'factible' ? 'bg-green-100 text-green-700'
                          : s.feasibility_result === 'no_factible' ? 'bg-red-100 text-red-700'
                          : 'bg-yellow-100 text-yellow-700'
                        }`}>
                          {s.feasibility_result}
                        </span>
                      ) : '-'}
                    </td>
                    <td className="px-4 py-3">
                      <span className={`px-2 py-0.5 rounded text-xs font-medium ${statusColor[s.status] || 'bg-gray-100 text-gray-600'}`}>
                        {s.status}
                      </span>
                    </td>
                    <td className="px-4 py-3 text-gray-500 dark:text-gray-400 text-xs">
                      {s.created_at ? new Date(s.created_at).toLocaleDateString('es-ES') : '-'}
                    </td>
                    <td className="px-4 py-3"><ChevronRight className="w-4 h-4 text-gray-300" /></td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </div>
    )
  }

  // ── Editor Mode ──
  if (loading) {
    return (
      <div className="flex items-center justify-center h-64">
        <RefreshCw className="w-6 h-6 animate-spin text-paver-blue" />
      </div>
    )
  }

  return (
    <div className="space-y-6 max-w-4xl">
      {/* Header */}
      <div className="flex items-center gap-3">
        <button onClick={() => navigate('/engineering/feasibility')} className="p-2 hover:bg-gray-100 rounded-lg">
          <ArrowLeft className="w-5 h-5" />
        </button>
        <div className="flex-1">
          <h1 className="text-xl font-bold text-gray-900">
            {isNew ? t('engWorkflow.newFeasibility', 'New Feasibility Study') : study.study_code}
          </h1>
          {!isNew && <p className="text-xs text-gray-500 dark:text-gray-400">Status: {study.status}</p>}
        </div>
        <div className="flex gap-2">
          {!isNew && study.status !== 'aprobado' && (
            <button onClick={handleApprove} className="px-3 py-2 bg-green-600 text-white rounded-lg text-sm flex items-center gap-1 hover:bg-green-700">
              <CheckCircle className="w-4 h-4" /> {t('feasibilityEditor.approve')}
            </button>
          )}
          <button onClick={handleSave} disabled={saving} className="px-4 py-2 bg-paver-blue text-white rounded-lg text-sm font-medium hover:bg-paver-blue/90 flex items-center gap-1 disabled:opacity-50">
            <Save className="w-4 h-4" /> {saving ? t('feasibilityEditor.saving') : t('common.save', 'Save')}
          </button>
        </div>
      </div>

      {error && <div className="bg-red-50 border border-red-200 rounded-lg p-3 text-sm text-red-700 flex items-center gap-2"><AlertTriangle className="w-4 h-4" />{error}</div>}
      {success && <div className="bg-green-50 border border-green-200 rounded-lg p-3 text-sm text-green-700 flex items-center gap-2"><CheckCircle className="w-4 h-4" />{success}</div>}

      {/* Form sections */}
      <div className="bg-white rounded-xl shadow-sm border p-5 space-y-5">
        <h2 className="text-base font-semibold text-gray-800 border-b pb-2">
          {t('feasibilityEditor.customer')}
        </h2>
        <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
          {field(t('feasibilityEditor.customerName'), 'customer_name')}
          {field(t('feasibilityEditor.partReference'), 'part_reference')}
          {field(t('feasibilityEditor.partDescription'), 'part_description', 'text', { wide: true })}
          {field(t('feasibilityEditor.partWeight'), 'part_weight_kg', 'number')}
          {field(t('feasibilityEditor.annualVolume'), 'annual_volume', 'number')}
        </div>
      </div>

      <div className="bg-white rounded-xl shadow-sm border p-5 space-y-5">
        <h2 className="text-base font-semibold text-gray-800 border-b pb-2">
          {t('feasibilityEditor.material')}
        </h2>
        <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
          {field(t('feasibilityEditor.materialGrade'), 'material_grade')}
          {field(t('feasibilityEditor.materialThickness'), 'material_thickness', 'number')}
          {field(t('feasibilityEditor.materialWidth'), 'material_width', 'number')}
        </div>
      </div>

      <div className="bg-white rounded-xl shadow-sm border p-5 space-y-5">
        <h2 className="text-base font-semibold text-gray-800 border-b pb-2">
          {t('feasibilityEditor.dieEstimation')}
        </h2>
        <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
          {field(t('feasibilityEditor.dieType'), 'die_type', 'text', { options: ['progresivo', 'transfer', 'manual', 'compuesto'] })}
          {field(t('feasibilityEditor.dieStationsLabel'), 'die_stations', 'number')}
          {field(t('feasibilityEditor.estimatedForceTons'), 'estimated_force_tons', 'number')}
          {field(t('feasibilityEditor.requiredPressType'), 'required_press_type')}
          {field(t('feasibilityEditor.estimatedDieCost'), 'estimated_die_cost_eur', 'number')}
          {field(t('feasibilityEditor.estimatedPieceCost'), 'estimated_piece_cost_eur', 'number')}
          {field(t('feasibilityEditor.estimatedLeadWeeks'), 'estimated_lead_weeks', 'number')}
        </div>
      </div>

      <div className="bg-white rounded-xl shadow-sm border p-5 space-y-5">
        <h2 className="text-base font-semibold text-gray-800 border-b pb-2">
          {t('feasibilityEditor.result')}
        </h2>
        <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
          {field(t('feasibilityEditor.resultLabel'), 'feasibility_result', 'text', { options: ['pendiente', 'factible', 'no_factible', 'condiciónal'] })}
          {field(t('feasibilityEditor.status'), 'status', 'text', { options: ['borrador', 'en_estudio', 'completado', 'aprobado'] })}
        </div>
        <div>
          <label className="block text-xs font-medium text-gray-600 dark:text-gray-300 mb-1">{t('feasibilityEditor.notes')}</label>
          <textarea
            value={study.notes || ''}
            onChange={e => setStudy(prev => ({ ...prev, notes: e.target.value }))}
            rows={3}
            className="w-full px-3 py-2 border rounded-lg text-sm focus:ring-2 focus:ring-paver-blue/30"
          />
        </div>
      </div>
    </div>
  )
}
