/**
 * TraceabilityView - PaverBD
 * Trazabilidad Atomica: imputacion atomica de materiales, espectrometria y tratamiento termico.
 */
import { useState, useMemo } from 'react'
import { useTranslation } from 'react-i18next'
import { useTraceability, useCreateTrace, useValidateComponent, useMaterials } from '../hooks/useApi'
import { Fingerprint, Plus, Search, Check, X as XIcon, ChevronDown, ChevronRight, AlertTriangle, ShieldCheck } from 'lucide-react'
import { extractItems } from '../services/api'
import { EmptyDropdownNotice } from '../components/ui/EmptyDropdownNotice'
import clsx from 'clsx'

// ---- Types ----
interface TraceRecord {
  id: string
  component_instance_id: string
  component_barcode?: string
  material_code: string
  material_name?: string
  heat_lot: string
  hardness_hrc?: number
  spectrometry_verified: boolean
  spectrometry_result?: Record<string, unknown>
  thermal_validated: boolean
  thermal_overstock_mm?: number
  status: string
  created_at: string
}

interface Material {
  id: string
  code: string
  name: string
}

interface ValidationResult {
  passed: boolean
  checks: { name: string; passed: boolean; detail?: string }[]
}

// ---- Status config ----
const getTraceStatusConfig = (t: (key: string) => string): Record<string, { label: string; bg: string; text: string }> => ({
  pending:   { label: t('traceabilityView.statusPending'),  bg: 'bg-yellow-100', text: 'text-yellow-700' },
  validated: { label: t('traceabilityView.statusValidated'),   bg: 'bg-green-100',  text: 'text-green-700' },
  rejected:  { label: t('traceabilityView.statusRejected'),  bg: 'bg-red-100',    text: 'text-red-700' },
  partial:   { label: t('traceabilityView.statusPartial'),    bg: 'bg-blue-100',   text: 'text-blue-700' },
})

export default function TraceabilityView() {
  const { t } = useTranslation()
  // ---- Filters ----
  const [searchQuery, setSearchQuery] = useState('')
  const [showCreateModal, setShowCreateModal] = useState(false)
  const [expandedRow, setExpandedRow] = useState<string | null>(null)
  const [validatingId, setValidatingId] = useState<string | null>(null)

  // ---- API hooks ----
  const filters: Record<string, unknown> = {}
  if (searchQuery) filters.search = searchQuery

  const { data: rawData, isLoading } = useTraceability(filters)

  const items = useMemo(() => {
    return extractItems<TraceRecord>(rawData)
  }, [rawData])

  // ---- Summary stats ----
  const summaryStats = useMemo(() => {
    const total = items.length
    const specVerified = items.filter(i => i.spectrometry_verified).length
    const thermalValidated = items.filter(i => i.thermal_validated).length
    return {
      total,
      specPct: total > 0 ? ((specVerified / total) * 100).toFixed(1) : '0.0',
      thermalPct: total > 0 ? ((thermalValidated / total) * 100).toFixed(1) : '0.0',
    }
  }, [items])

  const toggleRow = (id: string) => {
    setExpandedRow(prev => prev === id ? null : id)
  }

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-3">
        <div className="flex items-center gap-3">
          <Fingerprint className="text-paver-blue" size={28} />
          <h1 className="text-2xl font-bold text-gray-800">{t('traceability.title')}</h1>
        </div>
        <button
          onClick={() => setShowCreateModal(true)}
          className="flex items-center gap-2 px-4 py-2.5 bg-paver-blue text-white rounded-lg hover:bg-paver-blue/90 transition-colors text-sm font-medium"
        >
          <Plus size={16} />
          {t('traceability.newRecord')}
        </button>
      </div>

      {/* Search bar */}
      <div className="relative">
        <Search size={16} className="absolute left-3 top-1/2 -translate-y-1/2 text-gray-500 dark:text-gray-400" />
        <input
          type="text"
          value={searchQuery}
          onChange={e => setSearchQuery(e.target.value)}
          placeholder={t('traceability.searchPlaceholder')}
          className="w-full pl-9 pr-3 py-2.5 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue bg-white"
        />
      </div>

      {/* Summary cards */}
      <div className="grid grid-cols-2 lg:grid-cols-3 gap-4">
        <SummaryCard label={t('traceability.totalRecords')} value={summaryStats.total} color="blue" />
        <SummaryCard label={t('traceability.spectrometry')} value={`${summaryStats.specPct}%`} color="green" />
        <SummaryCard label={t('traceability.thermal')} value={`${summaryStats.thermalPct}%`} color="green" />
      </div>

      {/* Table */}
      <div className="bg-white rounded-xl shadow-sm border border-gray-100 overflow-x-auto">
        {isLoading ? (
          <div className="flex items-center justify-center py-16">
            <svg className="animate-spin h-8 w-8 text-paver-blue" viewBox="0 0 24 24">
              <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" fill="none" />
              <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8v4a4 4 0 00-4 4H4z" />
            </svg>
          </div>
        ) : items.length === 0 ? (
          <div className="flex flex-col items-center justify-center py-16 text-gray-500 dark:text-gray-400">
            <Fingerprint size={40} className="mb-3 opacity-50" />
            <p className="text-sm">{t('traceability.noRecords')}</p>
          </div>
        ) : (
          <table className="w-full text-sm">
            <thead>
              <tr className="border-b border-gray-100 bg-gray-50/50">
                <th className="w-8 px-2 py-3" />
                <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('traceability.component')}</th>
                <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('traceability.material')}</th>
                <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('traceability.heatLot')}</th>
                <th className="text-left px-4 py-3 font-semibold text-gray-600">HRC</th>
                <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('traceability.spectrometry')}</th>
                <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('traceability.thermalTreatment')}</th>
                <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('traceability.status')}</th>
                <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('traceability.actions')}</th>
              </tr>
            </thead>
            <tbody>
              {items.map(record => (
                <TraceRow
                  key={record.id}
                  record={record}
                  expanded={expandedRow === record.id}
                  onToggle={() => toggleRow(record.id)}
                  onValidate={() => setValidatingId(record.component_instance_id)}
                />
              ))}
            </tbody>
          </table>
        )}
      </div>

      {/* Create Modal */}
      {showCreateModal && <CreateTraceModal onClose={() => setShowCreateModal(false)} />}

      {/* Validate Modal */}
      {validatingId && (
        <ValidateModal
          instanceId={validatingId}
          onClose={() => setValidatingId(null)}
        />
      )}
    </div>
  )
}

// ---- Sub-components ----

function SummaryCard({ label, value, color }: { label: string; value: number | string; color: string }) {
  const colorMap: Record<string, string> = {
    blue:  'bg-blue-50 text-blue-600',
    green: 'bg-green-50 text-green-600',
    red:   'bg-red-50 text-red-600',
  }
  return (
    <div className="bg-white rounded-xl shadow-sm border border-gray-100 p-4">
      <p className={clsx('text-2xl font-bold', colorMap[color]?.split(' ')[1] || 'text-gray-800')}>{value}</p>
      <p className="text-xs text-gray-600 dark:text-gray-300 mt-1">{label}</p>
    </div>
  )
}

function VerificationIcon({ verified }: { verified: boolean }) {
  return verified ? (
    <span className="inline-flex items-center gap-1 text-green-600">
      <Check size={16} />
    </span>
  ) : (
    <span className="inline-flex items-center gap-1 text-red-500">
      <XIcon size={16} />
    </span>
  )
}

function TraceRow({ record, expanded, onToggle, onValidate }: {
  record: TraceRecord
  expanded: boolean
  onToggle: () => void
  onValidate: () => void
}) {
  const { t } = useTranslation()
  const traceStatusConfig = getTraceStatusConfig(t)
  const stCfg = traceStatusConfig[record.status] || traceStatusConfig.pending
  return (
    <>
      <tr className="border-b border-gray-50 hover:bg-gray-50/50 transition-colors">
        <td className="px-2 py-3">
          <button onClick={onToggle} className="p-1 hover:bg-gray-100 rounded transition-colors text-gray-500 dark:text-gray-400">
            {expanded ? <ChevronDown size={14} /> : <ChevronRight size={14} />}
          </button>
        </td>
        <td className="px-4 py-3 font-mono font-semibold text-gray-800">
          {record.component_barcode || record.component_instance_id}
        </td>
        <td className="px-4 py-3 text-gray-600">
          {record.material_name || record.material_code}
        </td>
        <td className="px-4 py-3 font-mono text-gray-600">{record.heat_lot}</td>
        <td className="px-4 py-3 text-gray-600">
          {record.hardness_hrc != null ? `${record.hardness_hrc} HRC` : '-'}
        </td>
        <td className="px-4 py-3">
          <VerificationIcon verified={record.spectrometry_verified} />
        </td>
        <td className="px-4 py-3">
          <VerificationIcon verified={record.thermal_validated} />
        </td>
        <td className="px-4 py-3">
          <span className={clsx('inline-flex px-2.5 py-1 rounded-full text-xs font-medium', stCfg.bg, stCfg.text)}>
            {stCfg.label}
          </span>
        </td>
        <td className="px-4 py-3">
          <button
            title={t('traceability.validateComponent')}
            onClick={onValidate}
            className="flex items-center gap-1.5 px-3 py-1.5 text-xs font-medium text-paver-blue hover:bg-paver-blue/10 rounded-lg transition-colors"
          >
            <ShieldCheck size={14} />
            {t('traceability.validate')}
          </button>
        </td>
      </tr>
      {expanded && (
        <tr className="bg-gray-50/30">
          <td colSpan={9} className="px-8 py-4">
            <div className="grid grid-cols-1 md:grid-cols-2 gap-4 text-sm">
              <div>
                <p className="text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase mb-1">{t('traceability.spectrometryResult')}</p>
                {record.spectrometry_result ? (
                  <pre className="bg-white border border-gray-200 rounded-lg p-3 text-xs text-gray-700 overflow-x-auto">
                    {JSON.stringify(record.spectrometry_result, null, 2)}
                  </pre>
                ) : (
                  <p className="text-gray-500 dark:text-gray-400">{t('traceability.noSpectrometry')}</p>
                )}
              </div>
              <div>
                <p className="text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase mb-1">{t('traceability.thermalTreatment')}</p>
                {record.thermal_overstock_mm != null ? (
                  <div className="bg-white border border-gray-200 rounded-lg p-3">
                    <p className="text-gray-700">{t('traceability.overstock')}: <span className="font-mono font-semibold">{record.thermal_overstock_mm} mm</span></p>
                  </div>
                ) : (
                  <p className="text-gray-500 dark:text-gray-400">{t('traceability.noThermal')}</p>
                )}
              </div>
            </div>
          </td>
        </tr>
      )}
    </>
  )
}

// ---- Validate Modal ----

function ValidateModal({ instanceId, onClose }: { instanceId: string; onClose: () => void }) {
  const { t } = useTranslation()
  const { data: validationRaw, isLoading } = useValidateComponent(instanceId)
  const validation = validationRaw as ValidationResult | undefined

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/50" onClick={onClose}>
      <div className="bg-white rounded-2xl shadow-xl w-full max-w-md mx-4 max-h-[90vh] overflow-y-auto" onClick={e => e.stopPropagation()}>
        {/* Header */}
        <div className="flex items-center justify-between px-6 py-4 border-b border-gray-100">
          <div className="flex items-center gap-2">
            <ShieldCheck size={20} className="text-paver-blue" />
            <h2 className="text-lg font-bold text-gray-800">{t('traceability.componentValidation')}</h2>
          </div>
          <button onClick={onClose} className="p-1.5 hover:bg-gray-100 rounded-lg transition-colors">
            <XIcon size={18} className="text-gray-600 dark:text-gray-300" />
          </button>
        </div>

        <div className="p-6">
          {isLoading ? (
            <div className="flex items-center justify-center py-8">
              <svg className="animate-spin h-8 w-8 text-paver-blue" viewBox="0 0 24 24">
                <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" fill="none" />
                <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8v4a4 4 0 00-4 4H4z" />
              </svg>
            </div>
          ) : validation ? (
            <div className="space-y-4">
              {/* Overall result */}
              <div className={clsx(
                'flex items-center gap-3 px-4 py-3 rounded-lg',
                validation.passed ? 'bg-green-50' : 'bg-red-50'
              )}>
                {validation.passed ? (
                  <Check size={20} className="text-green-600" />
                ) : (
                  <AlertTriangle size={20} className="text-red-600" />
                )}
                <span className={clsx('font-semibold text-sm', validation.passed ? 'text-green-700' : 'text-red-700')}>
                  {validation.passed ? t('traceability.validatedComponent') : t('traceability.validationFailed')}
                </span>
              </div>

              {/* Checklist */}
              <div className="space-y-2">
                {validation.checks.map((check, idx) => (
                  <div
                    key={idx}
                    className={clsx(
                      'flex items-center gap-3 px-3 py-2 rounded-lg border text-sm',
                      check.passed ? 'border-green-200 bg-green-50/50' : 'border-red-200 bg-red-50/50'
                    )}
                  >
                    {check.passed ? (
                      <Check size={16} className="text-green-600 flex-shrink-0" />
                    ) : (
                      <XIcon size={16} className="text-red-500 flex-shrink-0" />
                    )}
                    <div className="min-w-0 flex-1">
                      <p className={clsx('font-medium', check.passed ? 'text-green-700' : 'text-red-700')}>
                        {check.name}
                      </p>
                      {check.detail && (
                        <p className="text-xs text-gray-600 dark:text-gray-300 mt-0.5">{check.detail}</p>
                      )}
                    </div>
                  </div>
                ))}
              </div>
            </div>
          ) : (
            <p className="text-gray-500 dark:text-gray-400 text-sm text-center py-4">{t('traceability.cannotObtainValidation')}</p>
          )}

          <div className="flex justify-end pt-4">
            <button
              onClick={onClose}
              className="px-4 py-2 text-sm text-gray-600 hover:bg-gray-100 rounded-lg transition-colors"
            >
              {t('traceability.close')}
            </button>
          </div>
        </div>
      </div>
    </div>
  )
}

// ---- Create Modal ----

function CreateTraceModal({ onClose }: { onClose: () => void }) {
  const { t } = useTranslation()
  const createTrace = useCreateTrace()
  const { data: materialsRaw } = useMaterials()
  const materialsList = extractItems<Material>(materialsRaw)

  const [form, setForm] = useState({
    component_instance_id: '',
    material_code: '',
    heat_lot: '',
    hardness_hrc: '',
  })

  const handleChange = (e: React.ChangeEvent<HTMLInputElement | HTMLSelectElement>) => {
    setForm(prev => ({ ...prev, [e.target.name]: e.target.value }))
  }

  const handleSubmit = (e: React.FormEvent) => {
    e.preventDefault()
    createTrace.mutate(
      {
        component_instance_id: form.component_instance_id,
        material_code: form.material_code,
        heat_lot: form.heat_lot,
        hardness_hrc: form.hardness_hrc ? Number(form.hardness_hrc) : undefined,
      },
      { onSuccess: () => onClose() }
    )
  }

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/50" onClick={onClose}>
      <div className="bg-white rounded-2xl shadow-xl w-full max-w-lg mx-4 max-h-[90vh] overflow-y-auto" onClick={e => e.stopPropagation()}>
        {/* Header */}
        <div className="flex items-center justify-between px-6 py-4 border-b border-gray-100">
          <div className="flex items-center gap-2">
            <Fingerprint size={20} className="text-paver-blue" />
            <h2 className="text-lg font-bold text-gray-800">{t('traceability.newTraceabilityRecord')}</h2>
          </div>
          <button onClick={onClose} className="p-1.5 hover:bg-gray-100 rounded-lg transition-colors">
            <XIcon size={18} className="text-gray-600 dark:text-gray-300" />
          </button>
        </div>

        {/* Form */}
        <form onSubmit={handleSubmit} className="p-6 space-y-4">
          {/* Component instance ID */}
          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1">{t('traceability.componentInstanceId')} *</label>
            <input
              name="component_instance_id"
              value={form.component_instance_id}
              onChange={handleChange}
              required
              placeholder={t('traceability.componentInstanceIdPlaceholder')}
              className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
            />
          </div>

          {/* Material & Heat lot */}
          <div className="grid grid-cols-2 gap-4">
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1">{t('traceability.material')} *</label>
              {materialsList.length === 0 ? (
                <EmptyDropdownNotice
                  entity="materiales"
                  masterPath="/master-data"
                  hint="Da de alta materiales antes de registrar trazabilidad"
                />
              ) : (
                <select
                  name="material_code"
                  value={form.material_code}
                  onChange={handleChange}
                  required
                  className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
                >
                  <option value="">{t('traceability.selectMaterial')}</option>
                  {materialsList.map(m => (
                    <option key={m.id} value={m.code}>{m.code} - {m.name}</option>
                  ))}
                </select>
              )}
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1">{t('traceability.heatLot')} *</label>
              <input
                name="heat_lot"
                value={form.heat_lot}
                onChange={handleChange}
                required
                placeholder={t('traceability.heatLotPlaceholder')}
                className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
              />
            </div>
          </div>

          {/* Hardness */}
          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1">{t('traceability.hardnessHrc')}</label>
            <input
              name="hardness_hrc"
              type="number"
              step="0.1"
              min={0}
              max={70}
              value={form.hardness_hrc}
              onChange={handleChange}
              placeholder={t('traceability.hardnessPlaceholder')}
              className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
            />
          </div>

          {/* Error */}
          {createTrace.isError && (
            <div className="flex items-center gap-2 text-red-600 bg-red-50 px-3 py-2 rounded-lg text-sm">
              <AlertTriangle size={15} />
              <span>{t('traceability.createError')}</span>
            </div>
          )}

          {/* Actions */}
          <div className="flex justify-end gap-3 pt-2">
            <button
              type="button"
              onClick={onClose}
              className="px-4 py-2 text-sm text-gray-600 hover:bg-gray-100 rounded-lg transition-colors"
            >
              {t('traceability.cancel')}
            </button>
            <button
              type="submit"
              disabled={createTrace.isPending || !form.component_instance_id || !form.material_code || !form.heat_lot}
              className="flex items-center gap-2 px-4 py-2 bg-paver-blue text-white rounded-lg hover:bg-paver-blue/90 transition-colors text-sm font-medium disabled:opacity-50 disabled:cursor-not-allowed"
            >
              {createTrace.isPending ? (
                <svg className="animate-spin h-4 w-4" viewBox="0 0 24 24">
                  <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" fill="none" />
                  <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8v4a4 4 0 00-4 4H4z" />
                </svg>
              ) : (
                <Plus size={16} />
              )}
              {t('traceability.createRecord')}
            </button>
          </div>
        </form>
      </div>
    </div>
  )
}
