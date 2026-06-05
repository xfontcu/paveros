/**
 * OrderInspectionModal - Dimensional Inspection Report modal
 */
import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { Ruler, Plus, Save, X } from 'lucide-react'
import { Button } from '../../components/ui'
import { MasterDataSelect } from '../../components/ui/MasterDataSelect'
import { useQuery } from '@tanstack/react-query'
import { useCreateInspection, useAddMeasurements, useUpdateMeasurement } from '../../hooks/useApi'
import { manufacturingOrders as mfgApi } from '../../services/api'
import { inspStatusColors, inspStatusLabels, MeasRow } from './shared'

interface OrderInspectionModalProps {
  ofId: string
  lineId: string
  onClose: () => void
}

export default function OrderInspectionModal({ ofId, lineId, onClose }: OrderInspectionModalProps) {
  const { t } = useTranslation()
  const { data: report, isLoading, refetch } = useQuery({
    queryKey: ['inspection', ofId, lineId],
    queryFn: () => mfgApi.getInspection(ofId, lineId),
  })

  const createMut = useCreateInspection()
  const addMeasMut = useAddMeasurements()
  const updateMeasMut = useUpdateMeasurement()

  const [newMeas, setNewMeas] = useState<MeasRow[]>([])
  const [editingMeasId, setEditingMeasId] = useState<string | null>(null)
  const [editValue, setEditValue] = useState('')

  const handleCreateReport = () => {
    createMut.mutate({ ofId, lineId, data: {} }, {
      onSuccess: () => refetch(),
    })
  }

  const handleAddRow = () => {
    setNewMeas([...newMeas, { dimension_name: '', nominal_value: '', tolerance_plus: '0.02', tolerance_minus: '0.02' }])
  }

  const handleSaveNewMeasurements = () => {
    if (!report?.id) return
    const measurements = newMeas
      .filter(m => m.dimension_name && m.nominal_value)
      .map(m => ({
        dimension_name: m.dimension_name,
        nominal_value: parseFloat(m.nominal_value),
        tolerance_plus: parseFloat(m.tolerance_plus) || 0.02,
        tolerance_minus: parseFloat(m.tolerance_minus) || 0.02,
      }))
    if (measurements.length === 0) return
    addMeasMut.mutate({ ofId, lineId, reportId: String(report.id), data: { measurements } }, {
      onSuccess: () => { setNewMeas([]); refetch() },
    })
  }

  const handleSaveMeasuredValue = (measId: string, reportId: string) => {
    const val = parseFloat(editValue)
    if (isNaN(val)) return
    updateMeasMut.mutate({ ofId, lineId, reportId, measId, data: { measured_value: val } }, {
      onSuccess: () => { setEditingMeasId(null); setEditValue(''); refetch() },
    })
  }

  const measurements = (report?.measurements || []) as Record<string, unknown>[]

  return (
    <div className="fixed inset-0 bg-black/50 z-50 flex items-center justify-center p-4">
      <div className="bg-white rounded-xl shadow-xl max-w-4xl w-full p-6 space-y-4 max-h-[90vh] overflow-y-auto">
        <div className="flex items-center justify-between">
          <h3 className="text-lg font-bold flex items-center gap-2">
            <Ruler size={20} className="text-amber-600" />
            {t('manufacturingDetail.dimensionalReport')}
          </h3>
          <button onClick={onClose} className="p-1 hover:bg-gray-100 rounded" aria-label={t('common.close')}><X size={20} /></button>
        </div>

        {isLoading ? (
          <div className="animate-pulse h-32 bg-gray-50 rounded" />
        ) : !report ? (
          <div className="text-center py-8">
            <Ruler size={48} className="mx-auto text-gray-300 mb-3" />
            <p className="text-gray-500 dark:text-gray-400 mb-4">{t('manufacturingDetail.noInspectionReport')}</p>
            <Button onClick={handleCreateReport} loading={createMut.isPending}>
              <Plus size={14} /> {t('manufacturingDetail.createReport')}
            </Button>
          </div>
        ) : (
          <>
            {/* Report header */}
            <div className="flex items-center gap-3 text-sm bg-gray-50 rounded-lg p-3">
              <span className="font-mono font-bold">{String(report.report_number)}</span>
              <span className={`inline-flex items-center px-2 py-0.5 rounded-full text-xs font-medium ${inspStatusColors[String(report.status)] || 'bg-gray-100'}`}>
                {inspStatusLabels[String(report.status)] || String(report.status)}
              </span>
              {report.inspector_name && <span className="text-gray-600 dark:text-gray-300">{t('manufacturingDetail.inspector')}: {String(report.inspector_name)}</span>}
              {report.overall_result && (
                <span className={`ml-auto font-bold ${report.overall_result === 'pass' ? 'text-green-600' : 'text-red-600'}`}>
                  {report.overall_result === 'pass' ? t('manufacturingDetail.approved') : t('manufacturingDetail.rejected')}
                </span>
              )}
            </div>

            {/* Measurements table */}
            <div className="overflow-x-auto">
              <table className="w-full text-sm">
                <thead>
                  <tr className="text-left text-gray-600 dark:text-gray-300 border-b">
                    <th className="py-2 pr-2">#</th>
                    <th className="py-2 pr-2">{t('manufacturingDetail.dimension')}</th>
                    <th className="py-2 pr-2 text-right">{t('manufacturingDetail.nominalMm')}</th>
                    <th className="py-2 pr-2 text-right">Tol+</th>
                    <th className="py-2 pr-2 text-right">Tol-</th>
                    <th className="py-2 pr-2 text-right">{t('manufacturingDetail.measuredMm')}</th>
                    <th className="py-2 pr-2">{t('manufacturingDetail.result')}</th>
                    <th className="py-2">{t('manufacturingDetail.action')}</th>
                  </tr>
                </thead>
                <tbody>
                  {measurements.map((m) => (
                    <tr key={String(m.id)} className="border-b last:border-0 hover:bg-gray-50">
                      <td className="py-2 pr-2 text-gray-500 dark:text-gray-400">{Number(m.sequence_number)}</td>
                      <td className="py-2 pr-2 font-medium">{String(m.dimension_name)}</td>
                      <td className="py-2 pr-2 text-right font-mono">{Number(m.nominal_value).toFixed(4)}</td>
                      <td className="py-2 pr-2 text-right font-mono text-gray-600 dark:text-gray-300">+{Number(m.tolerance_plus).toFixed(4)}</td>
                      <td className="py-2 pr-2 text-right font-mono text-gray-600 dark:text-gray-300">-{Number(m.tolerance_minus).toFixed(4)}</td>
                      <td className="py-2 pr-2 text-right font-mono">
                        {editingMeasId === String(m.id) ? (
                          <input
                            type="number" step="0.0001" autoFocus
                            className="w-24 border rounded p-1 text-sm text-right"
                            value={editValue}
                            onChange={e => setEditValue(e.target.value)}
                            onKeyDown={e => e.key === 'Enter' && handleSaveMeasuredValue(String(m.id), String(report.id))}
                          />
                        ) : m.measured_value != null ? (
                          <span className={m.result === 'fail' ? 'text-red-600 font-bold' : 'text-green-700'}>
                            {Number(m.measured_value).toFixed(4)}
                          </span>
                        ) : (
                          <span className="text-gray-300">---</span>
                        )}
                      </td>
                      <td className="py-2 pr-2">
                        {m.result ? (
                          <span className={`inline-flex items-center px-2 py-0.5 rounded-full text-xs font-bold ${
                            m.result === 'pass' ? 'bg-green-100 text-green-800' : 'bg-red-100 text-red-800'
                          }`}>
                            {m.result === 'pass' ? 'PASS' : 'FAIL'}
                          </span>
                        ) : <span className="text-gray-300">---</span>}
                      </td>
                      <td className="py-2">
                        {editingMeasId === String(m.id) ? (
                          <button
                            onClick={() => handleSaveMeasuredValue(String(m.id), String(report.id))}
                            className="p-1 hover:bg-green-50 rounded text-green-600"
                            title={t('common.save')}
                          >
                            <Save size={14} />
                          </button>
                        ) : (
                          <button
                            onClick={() => { setEditingMeasId(String(m.id)); setEditValue(m.measured_value != null ? String(Number(m.measured_value)) : '') }}
                            className="p-1 hover:bg-amber-50 rounded text-amber-600"
                            title={t('manufacturingDetail.measure')}
                          >
                            <Ruler size={14} />
                          </button>
                        )}
                      </td>
                    </tr>
                  ))}

                  {/* New measurement rows */}
                  {newMeas.map((nm, idx) => (
                    <tr key={`new-${idx}`} className="border-b bg-amber-50/50">
                      <td className="py-2 pr-2 text-gray-500 dark:text-gray-400">+</td>
                      <td className="py-2 pr-2">
                        {/* Pilar 2 Zero-Typing: dimension_name del catalogo `quality_dimensions` (no texto libre) */}
                        <MasterDataSelect
                          endpoint="quality_dimensions"
                          value={nm.dimension_name}
                          onChange={(val) => { const u = [...newMeas]; u[idx].dimension_name = val == null ? '' : String(val); setNewMeas(u) }}
                          placeholder={t('manufacturingDetail.dimensionName')}
                          required
                          data-testid={`inspection-dimension-name-${idx}`}
                        />
                      </td>
                      <td className="py-2 pr-2">
                        <input type="number" step="0.01" className="w-20 border rounded p-1 text-sm text-right" placeholder="mm"
                          value={nm.nominal_value}
                          onChange={e => { const u = [...newMeas]; u[idx].nominal_value = e.target.value; setNewMeas(u) }}
                        />
                      </td>
                      <td className="py-2 pr-2">
                        <input type="number" step="0.001" className="w-16 border rounded p-1 text-sm text-right"
                          value={nm.tolerance_plus}
                          onChange={e => { const u = [...newMeas]; u[idx].tolerance_plus = e.target.value; setNewMeas(u) }}
                        />
                      </td>
                      <td className="py-2 pr-2">
                        <input type="number" step="0.001" className="w-16 border rounded p-1 text-sm text-right"
                          value={nm.tolerance_minus}
                          onChange={e => { const u = [...newMeas]; u[idx].tolerance_minus = e.target.value; setNewMeas(u) }}
                        />
                      </td>
                      <td colSpan={3} className="py-2 text-xs text-gray-500 dark:text-gray-400">{t('manufacturingDetail.willMeasureLater')}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>

            {/* Actions */}
            <div className="flex gap-2 items-center">
              <Button size="sm" variant="ghost" onClick={handleAddRow}>
                <Plus size={14} /> {t('manufacturingDetail.addDimension')}
              </Button>
              {newMeas.length > 0 && (
                <Button size="sm" loading={addMeasMut.isPending} onClick={handleSaveNewMeasurements}>
                  <Save size={14} /> {t('manufacturingDetail.saveDimensions')} ({newMeas.filter(m => m.dimension_name && m.nominal_value).length})
                </Button>
              )}
              <div className="flex-1" />
              <span className="text-xs text-gray-500 dark:text-gray-400">
                {measurements.filter((m) => m.measured_value != null).length}/{measurements.length} {t('manufacturingDetail.measurements')}
              </span>
            </div>
          </>
        )}
      </div>
    </div>
  )
}
