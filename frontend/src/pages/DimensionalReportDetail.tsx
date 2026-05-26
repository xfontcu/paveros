/**
 * DimensionalReportDetail - PaverBD
 * Detalle de Informe Dimensional
 * Tabla mediciones, agregar medición, editar resultado
 * Dark theme, responsive
 */
import { useState, useEffect } from 'react'
import { useParams, useNavigate } from 'react-router-dom'
import { useTranslation } from 'react-i18next'
import { ArrowLeft, Plus, Edit, Save, X, AlertTriangle } from 'lucide-react'
import { Button, Input, Card } from '../components/ui'
import Table, { type Column } from '../components/ui/Table'
import EntityLink from '../components/ui/EntityLink'

interface Measurement {
  id: string
  measurement_order: number
  characteristic_name: string
  characteristic_type: string
  nominal_value: number | null
  upper_tolerance: number | null
  lower_tolerance: number | null
  measured_value: number | null
  deviation: number | null
  result: string
  sample_count: number
  std_deviation: number | null
  cpk: number | null
  notes: string | null
}

interface DimensionalReport {
  id: string
  report_number: string
  smart_code: string
  die_number: string
  die_id: string
  batch_number: string
  report_date: string
  result: string
  pass_rate_pct: number | null
  inspector_name: string | null
  source_format: string | null
  cmm_machine: string | null
  company_name: string | null
  measurements: Measurement[]
}

const resultBadgeConfig: Record<string, { bg: string; text: string }> = {
  approved: { bg: 'bg-green-900/60', text: 'text-green-300' },
  rejected: { bg: 'bg-red-900/60', text: 'text-red-300' },
  conditional: { bg: 'bg-yellow-900/60', text: 'text-yellow-300' },
  pending: { bg: 'bg-gray-700', text: 'text-gray-300' },
  pass: { bg: 'bg-green-900/60', text: 'text-green-300' },
  fail: { bg: 'bg-red-900/60', text: 'text-red-300' },
}

export default function DimensionalReportDetail() {
  const { t } = useTranslation()
  const { id } = useParams<{ id: string }>()
  const navigate = useNavigate()

  const [report, setReport] = useState<DimensionalReport | null>(null)
  const [isLoading, setIsLoading] = useState(true)
  const [error, setError] = useState('')

  const [editingResult, setEditingResult] = useState(false)
  const [newResult, setNewResult] = useState('')

  const [addingMeasurement, setAddingMeasurement] = useState(false)
  const [newMeasurement, setNewMeasurement] = useState({
    characteristic_name: '',
    nominal_value: '',
    upper_tolerance: '',
    lower_tolerance: '',
    measured_value: '',
  })

  // Fetch report
  useEffect(() => {
    const fetchReport = async () => {
      setIsLoading(true)
      setError('')
      try {
        const response = await fetch(`/api/quality/dimensional-reports/${id}`)
        if (!response.ok) throw new Error(`HTTP ${response.status}`)

        const data = await response.json()
        setReport(data)
        setNewResult(data.result)
      } catch (err) {
        setError(String(err))
      } finally {
        setIsLoading(false)
      }
    }

    if (id) fetchReport()
  }, [id])

  // Handle save result
  const handleSaveResult = async () => {
    if (!report || !newResult.trim()) return

    try {
      const response = await fetch(`/api/quality/dimensional-reports/${id}`, {
        method: 'PATCH',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ result: newResult }),
      })

      if (!response.ok) throw new Error(`HTTP ${response.status}`)

      const updated = await response.json()
      setReport(updated)
      setEditingResult(false)
    } catch (err) {
      setError(String(err))
    }
  }

  // Handle add measurement
  const handleAddMeasurement = async () => {
    if (!report || !newMeasurement.characteristic_name.trim()) {
      setError(t('dimensionalReportDetail.characteristicNameRequired'))
      return
    }

    try {
      const response = await fetch(
        `/api/quality/dimensional-reports/${id}/measurements`,
        {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({
            measurements: [
              {
                characteristic_name: newMeasurement.characteristic_name,
                characteristic_type: 'dimensional',
                nominal_value: newMeasurement.nominal_value
                  ? parseFloat(newMeasurement.nominal_value)
                  : 0,
                upper_tolerance: newMeasurement.upper_tolerance
                  ? parseFloat(newMeasurement.upper_tolerance)
                  : 0,
                lower_tolerance: newMeasurement.lower_tolerance
                  ? parseFloat(newMeasurement.lower_tolerance)
                  : 0,
                measured_value: newMeasurement.measured_value
                  ? parseFloat(newMeasurement.measured_value)
                  : null,
                unit: 'mm',
                sample_count: 1,
              },
            ],
          }),
        }
      )

      if (!response.ok) throw new Error(`HTTP ${response.status}`)

      const updated = await response.json()
      setReport(updated)
      setAddingMeasurement(false)
      setNewMeasurement({
        characteristic_name: '',
        nominal_value: '',
        upper_tolerance: '',
        lower_tolerance: '',
        measured_value: '',
      })
    } catch (err) {
      setError(String(err))
    }
  }

  if (isLoading) {
    return (
      <div className="flex items-center justify-center py-16">
        <svg className="animate-spin h-8 w-8 text-[#c8a96e]" viewBox="0 0 24 24">
          <circle
            className="opacity-25"
            cx="12"
            cy="12"
            r="10"
            stroke="currentColor"
            strokeWidth="4"
            fill="none"
          />
          <path
            className="opacity-75"
            fill="currentColor"
            d="M4 12a8 8 0 018-8v4a4 4 0 00-4 4H4z"
          />
        </svg>
      </div>
    )
  }

  if (!report) {
    return (
      <div className="text-center py-16">
        <AlertTriangle size={48} className="mx-auto mb-4 text-gray-600" />
        <p className="text-gray-500">{t('dimensionalReportDetail.notFound')}</p>
      </div>
    )
  }

  const resultCfg = resultBadgeConfig[report.result] || resultBadgeConfig.pending

  const measurementColumns: Column<Measurement>[] = [
    {
      key: 'measurement_order',
      label: t('dimensionalReportDetail.sequence'),
      render: (m) => <span className="font-mono">{m.measurement_order}</span>,
    },
    {
      key: 'characteristic_name',
      label: t('dimensionalReportDetail.characteristic'),
    },
    {
      key: 'nominal_value',
      label: t('dimensionalReportDetail.nominal'),
      render: (m) => (m.nominal_value != null ? m.nominal_value.toFixed(3) : '-'),
    },
    {
      key: 'lower_tolerance',
      label: t('dimensionalReportDetail.tolMin'),
      render: (m) => (m.lower_tolerance != null ? m.lower_tolerance.toFixed(3) : '-'),
    },
    {
      key: 'upper_tolerance',
      label: t('dimensionalReportDetail.tolMax'),
      render: (m) => (m.upper_tolerance != null ? m.upper_tolerance.toFixed(3) : '-'),
    },
    {
      key: 'measured_value',
      label: t('dimensionalReportDetail.measured'),
      render: (m) => (m.measured_value != null ? m.measured_value.toFixed(3) : '-'),
    },
    {
      key: 'deviation',
      label: t('dimensionalReportDetail.deviation'),
      render: (m) => {
        if (m.deviation == null) return '-'
        const isOutOfTol =
          (m.lower_tolerance != null && m.deviation < -m.lower_tolerance) ||
          (m.upper_tolerance != null && m.deviation > m.upper_tolerance)
        return (
          <span
            className={
              isOutOfTol
                ? 'font-semibold text-red-300'
                : 'text-green-300'
            }
          >
            {m.deviation.toFixed(3)}
          </span>
        )
      },
    },
    {
      key: 'result',
      label: t('dimensionalReportDetail.result'),
      render: (m) => {
        const cfg = resultBadgeConfig[m.result] || resultBadgeConfig.pending
        return (
          <span className={`inline-block px-2.5 py-1 rounded-full text-xs font-medium ${cfg.bg} ${cfg.text}`}>
            {m.result}
          </span>
        )
      },
    },
  ]

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex items-center gap-3">
        <button
          onClick={() => navigate('/quality/dimensional-reports')}
          className="p-2 hover:bg-gray-700/50 rounded-lg transition-colors"
        >
          <ArrowLeft size={20} className="text-gray-400" />
        </button>
        <h1 className="text-2xl font-bold text-gray-100 font-mono">
          {report.report_number}
        </h1>
        <div className="ml-auto flex items-center gap-2">
          <span className={`inline-flex px-2.5 py-1 rounded-full text-xs font-medium ${resultCfg.bg} ${resultCfg.text}`}>
            {report.result}
          </span>
        </div>
      </div>

      {/* Error */}
      {error && (
        <div className="bg-red-900/20 border border-red-700/50 rounded-lg p-3 text-red-300 text-sm">
          {error}
        </div>
      )}

      {/* Info Cards */}
      <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-4">
        <Card className="bg-gray-800/50">
          <span className="text-xs text-gray-500">
            {t('dimensionalReportDetail.smartCode')}
          </span>
          <p className="text-lg font-mono font-semibold text-gray-100 mt-1">
            {report.smart_code}
          </p>
        </Card>

        <Card className="bg-gray-800/50">
          <span className="text-xs text-gray-500">
            {t('dimensionalReportDetail.die')}
          </span>
          <div className="mt-1">
            <EntityLink
              type="die"
              id={report.die_id}
              label={report.die_number}
              fallback={report.die_number || '-'}
            />
          </div>
        </Card>

        <Card className="bg-gray-800/50">
          <span className="text-xs text-gray-500">
            {t('dimensionalReportDetail.batch')}
          </span>
          <p className="text-lg font-mono font-semibold text-gray-100 mt-1">
            {report.batch_number}
          </p>
        </Card>

        <Card className="bg-gray-800/50">
          <span className="text-xs text-gray-500">
            {t('dimensionalReportDetail.date')}
          </span>
          <p className="text-lg font-semibold text-gray-100 mt-1">
            {new Date(report.report_date).toLocaleDateString('es-ES')}
          </p>
        </Card>

        <Card className="bg-gray-800/50">
          <span className="text-xs text-gray-500">
            {t('dimensionalReportDetail.inspector')}
          </span>
          <p className="text-lg font-semibold text-gray-100 mt-1">
            {report.inspector_name || '-'}
          </p>
        </Card>

        <Card className="bg-gray-800/50">
          <span className="text-xs text-gray-500">
            {t('dimensionalReportDetail.cmm')}
          </span>
          <p className="text-lg font-semibold text-gray-100 mt-1">
            {report.cmm_machine || '-'}
          </p>
        </Card>

        <Card className="bg-gray-800/50">
          <span className="text-xs text-gray-500">
            {t('dimensionalReportDetail.passRate')}
          </span>
          <p className="text-lg font-semibold text-gray-100 mt-1">
            {report.pass_rate_pct != null ? `${report.pass_rate_pct.toFixed(1)}%` : '-'}
          </p>
        </Card>

        <Card className="bg-gray-800/50">
          <span className="text-xs text-gray-500">
            {t('dimensionalReportDetail.source')}
          </span>
          <p className="text-lg font-semibold text-gray-100 mt-1">
            {report.source_format || '-'}
          </p>
        </Card>
      </div>

      {/* Edit Result Section */}
      <Card className="bg-gray-800/50 border border-gray-700/50">
        <div className="flex items-center justify-between mb-4">
          <h2 className="text-sm font-semibold text-gray-400">
            {t('dimensionalReportDetail.result')}
          </h2>
          {!editingResult && (
            <button
              onClick={() => setEditingResult(true)}
              className="p-1 text-gray-400 hover:text-blue-400 transition-colors"
            >
              <Edit size={16} />
            </button>
          )}
        </div>

        {editingResult ? (
          <div className="flex gap-2">
            <select
              className="flex-1 border border-gray-700 rounded-lg px-3 py-2 text-sm bg-gray-800 text-gray-100"
              value={newResult}
              onChange={(e) => setNewResult(e.target.value)}
            >
              <option value="approved">{t('dimensionalReportDetail.approved')}</option>
              <option value="rejected">{t('dimensionalReportDetail.rejected')}</option>
              <option value="conditional">{t('dimensionalReportDetail.conditional')}</option>
              <option value="pending">{t('dimensionalReportDetail.pending')}</option>
            </select>
            <Button
              size="sm"
              icon={<Save size={14} />}
              onClick={handleSaveResult}
            >
              {t('common.save')}
            </Button>
            <Button
              variant="ghost"
              size="sm"
              icon={<X size={14} />}
              onClick={() => {
                setEditingResult(false)
                setNewResult(report.result)
              }}
            />
          </div>
        ) : (
          <span className={`inline-block px-2.5 py-1 rounded-full text-xs font-medium ${resultCfg.bg} ${resultCfg.text}`}>
            {report.result}
          </span>
        )}
      </Card>

      {/* Measurements Table */}
      <Card className="bg-gray-800/50 border border-gray-700/50">
        <div className="flex items-center justify-between mb-4">
          <h2 className="text-lg font-semibold text-gray-400">
            {t('dimensionalReportDetail.measurements')}
          </h2>
          <Button
            size="sm"
            icon={<Plus size={14} />}
            onClick={() => setAddingMeasurement(true)}
          >
            {t('dimensionalReportDetail.addMeasurement')}
          </Button>
        </div>

        {/* Add Measurement Form */}
        {addingMeasurement && (
          <div className="bg-gray-700/20 border border-gray-700/50 rounded-lg p-4 mb-4">
            <div className="grid grid-cols-1 md:grid-cols-2 gap-3 mb-3">
              <Input
                placeholder={t('dimensionalReportDetail.placeholderCharacteristicName')}
                value={newMeasurement.characteristic_name}
                onChange={(e) =>
                  setNewMeasurement({
                    ...newMeasurement,
                    characteristic_name: e.target.value,
                  })
                }
              />
              <Input
                type="number"
                step="0.001"
                placeholder={t('dimensionalReportDetail.placeholderNominalValue')}
                value={newMeasurement.nominal_value}
                onChange={(e) =>
                  setNewMeasurement({
                    ...newMeasurement,
                    nominal_value: e.target.value,
                  })
                }
              />
              <Input
                type="number"
                step="0.001"
                placeholder={t('dimensionalReportDetail.placeholderLowerTolerance')}
                value={newMeasurement.lower_tolerance}
                onChange={(e) =>
                  setNewMeasurement({
                    ...newMeasurement,
                    lower_tolerance: e.target.value,
                  })
                }
              />
              <Input
                type="number"
                step="0.001"
                placeholder={t('dimensionalReportDetail.placeholderUpperTolerance')}
                value={newMeasurement.upper_tolerance}
                onChange={(e) =>
                  setNewMeasurement({
                    ...newMeasurement,
                    upper_tolerance: e.target.value,
                  })
                }
              />
              <Input
                type="number"
                step="0.001"
                placeholder={t('dimensionalReportDetail.placeholderMeasuredValue')}
                value={newMeasurement.measured_value}
                onChange={(e) =>
                  setNewMeasurement({
                    ...newMeasurement,
                    measured_value: e.target.value,
                  })
                }
              />
            </div>
            <div className="flex gap-2">
              <Button size="sm" onClick={handleAddMeasurement}>
                {t('common.save')}
              </Button>
              <Button
                variant="ghost"
                size="sm"
                onClick={() => {
                  setAddingMeasurement(false)
                  setNewMeasurement({
                    characteristic_name: '',
                    nominal_value: '',
                    upper_tolerance: '',
                    lower_tolerance: '',
                    measured_value: '',
                  })
                  setError('')
                }}
              >
                {t('common.cancel')}
              </Button>
            </div>
          </div>
        )}

        {/* Measurements Table */}
        <Table
          columns={measurementColumns}
          data={report.measurements || []}
          emptyMessage={t('dimensionalReportDetail.noMeasurements')}
        />
      </Card>
    </div>
  )
}
