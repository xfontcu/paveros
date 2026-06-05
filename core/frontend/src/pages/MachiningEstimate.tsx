/**
 * MachiningEstimate - PaverBD
 * Estimación de tiempos de mecanizado desde analisis VISI (CSV + 3D).
 *
 * Funciónalidades:
 * - Selector de troquel con analisis existentes
 * - Boton "Importar CSV" (upload del CSV de componentes)
 * - Tabla de componentes con Estimaciónes por Operación
 * - Resumen: total horas estimadas x precio hora = coste estimado
 */
import { useState, useMemo, useCallback, useRef } from 'react'
import { normalizeApiList } from '../utils/normalizeApiList'
import {
  Cpu, Upload, Calculator, Clock, Layers, RefreshCw,
  ChevronDown, ArrowRight, AlertTriangle, ClipboardList,
} from 'lucide-react'
import { useMachiningEstimates, useMachiningEstimate } from '../hooks/useApi'
import { visi } from '../services/api'
import { Button, Card } from '../components/ui'
import { useTranslation } from 'react-i18next'
import { useNavigate } from 'react-router-dom'
import clsx from 'clsx'
import { EmptyDropdownNotice } from '../components/ui/EmptyDropdownNotice'

// ---- Types ----
interface EstimateItem {
  part_analysis_id: string
  die_id: string
  die_number: string
  component_def_id: string
  position_code: string
  component_category: string
  material_grade: string
  hardness_spec: string
  surface_treatment: string
  bbox_x_mm: number | null
  bbox_y_mm: number | null
  bbox_z_mm: number | null
  raw_volume_cm3: number | null
  finished_volume_cm3: number | null
  material_to_remove_cm3: number | null
  total_surface_area_cm2: number | null
  grinding_area_cm2: number | null
  wire_cut_perimeter_mm: number | null
  wire_cut_thickness_mm: number | null
  num_holes: number
  num_pockets: number
  num_slots: number
  source_type: string
  est_desbaste_min: number | null
  est_acabado_min: number | null
  est_edm_hilo_min: number | null
  est_rectificado_min: number | null
  est_total_min: number | null
}

interface DieEstimateSummary {
  die_id: string
  die_number: string
  num_components: number
  total_material_cm3: number
  last_analyzed: string
  source_type: string
}

// ---- Helpers ----
const fmtNum = (v: number | null | undefined, dec = 1): string =>
  v != null ? Number(v).toFixed(dec) : '-'

const fmtMinToHours = (min: number | null | undefined): string => {
  if (min == null || min === 0) return '-'
  const m = Number(min)
  if (m < 60) return `${m.toFixed(0)} min`
  return `${(m / 60).toFixed(1)}h`
}

const PRICE_PER_HOUR = 45 // EUR/h default

// ---- CSV Parser (client-side) ----
function parseDimensions(dimStr: string): [number | null, number | null, number | null] {
  if (!dimStr || dimStr.trim() === '') return [null, null, null]
  try {
    const parts = dimStr.replace(/X/g, '').replace(/Y/g, '').replace(/Z/g, '').split('x')
    return [parseFloat(parts[0].trim()), parseFloat(parts[1].trim()), parseFloat(parts[2].trim())]
  } catch {
    return [null, null, null]
  }
}

function parseCSV(text: string): Record<string, string>[] {
  const lines = text.split('\n').filter(l => l.trim())
  if (lines.length < 2) return []
  const headers = lines[0].split(',').map(h => h.trim())
  return lines.slice(1).map(line => {
    const vals = line.split(',').map(v => v.trim())
    const obj: Record<string, string> = {}
    headers.forEach((h, i) => { obj[h] = vals[i] || '' })
    return obj
  })
}

function csvToAnalysis(rows: Record<string, string>[]) {
  return rows.map(row => {
    const pos = row['Posici\u00f3n'] || row['Posición'] || ''
    const desc = row['Descripci\u00f3n'] || row['Descripción'] || ''
    const rev = row['Revisi\u00f3n'] || row['Revisión'] || ''
    const qty = parseInt(row['Cantidad'] || '1', 10) || 1
    const mat = row['Material'] || ''
    const treat = row['Tratamiento'] || ''
    const finish = row['Acabado'] || ''
    const dimStr = row['Medidas Netas'] || ''
    const [x, y, z] = parseDimensions(dimStr)

    let raw_volume_cm3: number | null = null
    let finished_volume_cm3: number | null = null
    let material_to_remove_cm3: number | null = null
    let total_surface_area_cm2: number | null = null
    let grinding_area_cm2: number | null = null

    if (x != null && y != null && z != null) {
      raw_volume_cm3 = Math.round((x * y * z) / 1000 * 10000) / 10000
      finished_volume_cm3 = Math.round(raw_volume_cm3 * 0.6 * 10000) / 10000
      material_to_remove_cm3 = Math.round((raw_volume_cm3 - finished_volume_cm3) * 10000) / 10000
      total_surface_area_cm2 = Math.round(2 * (x * y + y * z + x * z) / 100 * 10000) / 10000
      grinding_area_cm2 = Math.round(2 * (x * y) / 100 * 10000) / 10000
    }

    return {
      position_code: pos,
      description: desc,
      revisión: rev,
      quantity: qty,
      material_grade: mat,
      hardness_spec: treat,
      surface_treatment: finish,
      bbox_x_mm: x,
      bbox_y_mm: y,
      bbox_z_mm: z,
      raw_volume_cm3,
      finished_volume_cm3,
      material_to_remove_cm3,
      total_surface_area_cm2,
      grinding_area_cm2,
      num_holes: 0,
      num_pockets: 0,
      num_slots: 0,
      source_type: 'csv',
    }
  })
}

// ---- Phase type mapping ----
interface WOPhase {
  phase_type: string
  estimated_minutes: number
  machine_name: string
}

function buildPhasesFromEstimate(items: EstimateItem[]): WOPhase[] {
  const phases: WOPhase[] = []
  const desbaste = items.reduce((s, i) => s + (Number(i.est_desbaste_min) || 0), 0)
  const acabado = items.reduce((s, i) => s + (Number(i.est_acabado_min) || 0), 0)
  const edm = items.reduce((s, i) => s + (Number(i.est_edm_hilo_min) || 0), 0)
  const rectificado = items.reduce((s, i) => s + (Number(i.est_rectificado_min) || 0), 0)

  if (desbaste > 0) phases.push({ phase_type: 'desbaste_cnc', estimated_minutes: Math.round(desbaste), machine_name: 'CNC Desbaste' })
  if (acabado > 0) phases.push({ phase_type: 'acabado_cnc', estimated_minutes: Math.round(acabado), machine_name: 'CNC Acabado' })
  if (edm > 0) phases.push({ phase_type: 'EDM', estimated_minutes: Math.round(edm), machine_name: 'EDM Hilo' })
  if (rectificado > 0) phases.push({ phase_type: 'rectificado', estimated_minutes: Math.round(rectificado), machine_name: 'Rectificadora' })

  return phases
}

// ---- Component ----
export default function MachiningEstimate() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const [selectedDieId, setSelectedDieId] = useState<string>('')
  const [uploading, setUploading] = useState(false)
  const [uploadResult, setUploadResult] = useState<string>('')
  const [pricePerHour, setPricePerHour] = useState(PRICE_PER_HOUR)
  const fileInputRef = useRef<HTMLInputElement>(null)

  // Fetch list of dies with analyses
  const { data: diesRaw, isLoading: loadingDies, refetch: refetchDies } = useMachiningEstimates()
  const diesList = useMemo(() =>
    normalizeApiList<DieEstimateSummary>(diesRaw), [diesRaw])

  // Fetch estimate for selected die
  const { data: estimateRaw, isLoading: loadingEstimate, refetch: refetchEstimate } = useMachiningEstimate(selectedDieId)
  const estimate = useMemo(() => {
    if (!estimateRaw) return { items: [] as EstimateItem[], total_min: 0, total_hours: 0 }
    const data = estimateRaw as { items: EstimateItem[]; total_min: number; total_hours: number }
    return data
  }, [estimateRaw])

  // CSV Upload handler
  const handleCSVUpload = useCallback(async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0]
    if (!file) return

    setUploading(true)
    setUploadResult('')

    try {
      const text = await file.text()
      const rows = parseCSV(text)
      if (rows.length === 0) {
        setUploadResult(`Error: ${t('machiningEstimate.uploadError')}`)
        return
      }

      // Extract die number from filename: Components_M-2395.csv -> M-2395
      const fileName = file.name
      const dieNumber = fileName.replace('Components_', '').replace('.csv', '')

      const components = csvToAnalysis(rows)
      const result = await visi.importAnalysis({ die_number: dieNumber, components })
      setUploadResult(t('machiningEstimate.uploadSuccess', {
        imported: String((result as { imported: number }).imported),
        die_number: dieNumber
      }))

      // Refresh data
      refetchDies()
      if (selectedDieId) refetchEstimate()
    } catch (err: unknown) {
      const msg = err instanceof Error ? err.message : t('machiningEstimate.uploadErrorUnknown')
      setUploadResult(`Error: ${msg}`)
    } finally {
      setUploading(false)
      if (fileInputRef.current) fileInputRef.current.value = ''
    }
  }, [selectedDieId, refetchDies, refetchEstimate, t])

  const totalCost = estimate.total_hours * pricePerHour

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div className="flex items-center gap-3">
          <Calculator className="text-[#c8a96e]" size={28} />
          <h1 className="text-2xl font-bold text-gray-100">{t('machiningEstimate.title')}</h1>
          <span className="px-2.5 py-0.5 rounded-full bg-[#c8a96e]/10 text-[#c8a96e] text-sm font-semibold">
            VISI
          </span>
        </div>

        <div className="flex items-center gap-3">
          {/* Crear OT con estas fases */}
          {selectedDieId && estimate.items.length > 0 && (
            <Button
              variant="secondary"
              size="sm"
              icon={<ClipboardList size={14} />}
              onClick={() => {
                const phases = buildPhasesFromEstimate(estimate.items)
                navigate(`/work-orders/new?die_id=${encodeURIComponent(selectedDieId)}&phases=${encodeURIComponent(JSON.stringify(phases))}`)
              }}
            >
              {t('machiningEstimate.createOtButton')}
            </Button>
          )}
          {/* CSV Upload */}
          <input
            ref={fileInputRef}
            type="file"
            accept=".csv"
            onChange={handleCSVUpload}
            className="hidden"
          />
          <Button
            variant="primary"
            size="sm"
            icon={<Upload size={14} />}
            onClick={() => fileInputRef.current?.click()}
            disabled={uploading}
          >
            {uploading ? t('machiningEstimate.importing') : t('machiningEstimate.importButton')}
          </Button>
        </div>
      </div>

      {/* Upload result message */}
      {uploadResult && (
        <div className={clsx(
          'px-4 py-2 rounded-lg text-sm',
          uploadResult.startsWith('Error')
            ? 'bg-red-900/30 text-red-300 border border-red-700/50'
            : 'bg-green-900/30 text-green-300 border border-green-700/50'
        )}>
          {uploadResult}
        </div>
      )}

      {/* Die Selector + Price per hour */}
      <div className="flex items-end gap-4">
        <div className="flex-1">
          <label className="block text-xs text-gray-600 dark:text-gray-300 mb-1">{t('machiningEstimate.dieWithAnalysis')}</label>
          <div className="relative">
            {diesList.length === 0 && !loadingDies ? (
              <EmptyDropdownNotice entity="troqueles con análisis" masterPath="/dies" hint="Importa primero un análisis VISI para un troquel" />
            ) : (
              <>
                <select
                  value={selectedDieId}
                  onChange={e => setSelectedDieId(e.target.value)}
                  className="w-full bg-gray-800 border border-gray-700 text-gray-200 rounded-lg px-3 py-2 pr-8 text-sm appearance-none focus:outline-none focus:border-[#c8a96e]/50"
                >
                  <option value="">{t('machiningEstimate.selectDie')}</option>
                  {diesList.map(d => (
                    <option key={d.die_id} value={d.die_id}>
                      {d.die_number} ({d.num_components} {t('machiningEstimate.components')})
                    </option>
                  ))}
                </select>
                <ChevronDown size={14} className="absolute right-2.5 top-1/2 -translate-y-1/2 text-gray-600 dark:text-gray-300 pointer-events-none" />
              </>
            )}
          </div>
        </div>

        <div className="w-40">
          <label className="block text-xs text-gray-600 dark:text-gray-300 mb-1">{t('machiningEstimate.hourlyRate')}</label>
          <input
            type="number"
            value={pricePerHour}
            onChange={e => setPricePerHour(Number(e.target.value) || 0)}
            className="w-full bg-gray-800 border border-gray-700 text-gray-200 rounded-lg px-3 py-2 text-sm focus:outline-none focus:border-[#c8a96e]/50"
          />
        </div>

        <Button
          variant="secondary"
          size="sm"
          icon={<RefreshCw size={14} />}
          onClick={() => { refetchDies(); if (selectedDieId) refetchEstimate() }}
        >
          {t('machiningEstimate.refreshButton')}
        </Button>
      </div>

      {/* Loading state */}
      {(loadingDies || loadingEstimate) && (
        <div className="flex items-center justify-center py-8">
          <svg className="animate-spin h-6 w-6 text-[#c8a96e]" viewBox="0 0 24 24">
            <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" fill="none" />
            <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8v4a4 4 0 00-4 4H4z" />
          </svg>
        </div>
      )}

      {/* No die selected */}
      {!selectedDieId && !loadingDies && (
        <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-12 text-center">
          <Layers size={40} className="mx-auto mb-3 text-gray-600" />
          <p className="text-gray-600 dark:text-gray-300 text-sm">{t('machiningEstimate.noSelectedDie')}</p>
        </div>
      )}

      {/* Estimate table */}
      {selectedDieId && estimate.items.length > 0 && (
        <>
          {/* Summary cards */}
          <div className="grid grid-cols-2 md:grid-cols-4 gap-4">
            <div className="bg-gray-800/70 rounded-xl border border-gray-700/50 p-4">
              <p className="text-xs text-gray-600 dark:text-gray-300 mb-1">{t('machiningEstimate.componentsLabel')}</p>
              <p className="text-xl font-bold text-gray-100">{estimate.items.length}</p>
            </div>
            <div className="bg-gray-800/70 rounded-xl border border-gray-700/50 p-4">
              <p className="text-xs text-gray-600 dark:text-gray-300 mb-1">{t('machiningEstimate.totalTimeLabel')}</p>
              <p className="text-xl font-bold text-[#c8a96e]">{estimate.total_hours.toFixed(1)}h</p>
              <p className="text-xs text-gray-600">{estimate.total_min.toFixed(0)} min</p>
            </div>
            <div className="bg-gray-800/70 rounded-xl border border-gray-700/50 p-4">
              <p className="text-xs text-gray-600 dark:text-gray-300 mb-1">{t('machiningEstimate.estimatedCostLabel')}</p>
              <p className="text-xl font-bold text-green-400">{totalCost.toFixed(0)} EUR</p>
              <p className="text-xs text-gray-600">@ {pricePerHour} EUR/h</p>
            </div>
            <div className="bg-gray-800/70 rounded-xl border border-gray-700/50 p-4">
              <p className="text-xs text-gray-600 dark:text-gray-300 mb-1">{t('machiningEstimate.sourceLabel')}</p>
              <p className="text-lg font-semibold text-gray-200">
                {estimate.items[0]?.source_type === 'combined' ? t('machiningEstimate.csvPlus3dSource') : t('machiningEstimate.csvSource')}
              </p>
            </div>
          </div>

          {/* Detail table */}
          <Card title={t('machiningEstimate.detailsTitle')} icon={<Clock size={18} />}>
            <div className="overflow-x-auto">
              <table className="w-full text-sm">
                <thead>
                  <tr className="border-b border-gray-700/50">
                    <th className="text-left px-2 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('machiningEstimate.tableHeaderPosition')}</th>
                    <th className="text-left px-2 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('machiningEstimate.tableHeaderMaterial')}</th>
                    <th className="text-right px-2 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('machiningEstimate.tableHeaderDimensions')}</th>
                    <th className="text-right px-2 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('machiningEstimate.tableHeaderRawVolume')}</th>
                    <th className="text-right px-2 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('machiningEstimate.tableHeaderMachineVolume')}</th>
                    <th className="text-right px-2 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('machiningEstimate.tableHeaderRoughing')}</th>
                    <th className="text-right px-2 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('machiningEstimate.tableHeaderFinishing')}</th>
                    <th className="text-right px-2 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('machiningEstimate.tableHeaderWireEdm')}</th>
                    <th className="text-right px-2 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('machiningEstimate.tableHeaderGrinding')}</th>
                    <th className="text-right px-2 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs font-bold">{t('machiningEstimate.tableHeaderTotal')}</th>
                  </tr>
                </thead>
                <tbody>
                  {estimate.items.map((item, idx) => {
                    const totalMin = Number(item.est_total_min) || 0
                    return (
                      <tr key={idx} className="border-b border-gray-700/20 hover:bg-gray-700/20 transition-colors">
                        <td className="px-2 py-2">
                          <span className="font-mono text-gray-200 text-xs">{item.position_code}</span>
                        </td>
                        <td className="px-2 py-2 text-gray-500 dark:text-gray-400 text-xs">
                          {item.material_grade || '-'}
                          {item.hardness_spec && (
                            <span className="text-gray-600 ml-1">({item.hardness_spec})</span>
                          )}
                        </td>
                        <td className="px-2 py-2 text-right text-gray-300 font-mono text-xs">
                          {item.bbox_x_mm != null
                            ? `${fmtNum(item.bbox_x_mm)}x${fmtNum(item.bbox_y_mm)}x${fmtNum(item.bbox_z_mm)}`
                            : '-'}
                        </td>
                        <td className="px-2 py-2 text-right text-gray-500 dark:text-gray-400 text-xs">
                          {fmtNum(item.raw_volume_cm3)} cm3
                        </td>
                        <td className="px-2 py-2 text-right text-gray-300 text-xs font-medium">
                          {fmtNum(item.material_to_remove_cm3)} cm3
                        </td>
                        <td className="px-2 py-2 text-right text-blue-300 text-xs">
                          {fmtMinToHours(item.est_desbaste_min)}
                        </td>
                        <td className="px-2 py-2 text-right text-cyan-300 text-xs">
                          {fmtMinToHours(item.est_acabado_min)}
                        </td>
                        <td className="px-2 py-2 text-right text-yellow-300 text-xs">
                          {fmtMinToHours(item.est_edm_hilo_min)}
                        </td>
                        <td className="px-2 py-2 text-right text-purple-300 text-xs">
                          {fmtMinToHours(item.est_rectificado_min)}
                        </td>
                        <td className="px-2 py-2 text-right font-bold text-xs">
                          <span className={clsx(
                            totalMin > 480 ? 'text-red-400' : totalMin > 120 ? 'text-[#c8a96e]' : 'text-green-400'
                          )}>
                            {fmtMinToHours(item.est_total_min)}
                          </span>
                        </td>
                      </tr>
                    )
                  })}
                </tbody>
                <tfoot>
                  <tr className="border-t-2 border-gray-600">
                    <td colSpan={5} className="px-2 py-3 text-right text-gray-500 dark:text-gray-400 font-medium text-sm">
                      {t('machiningEstimate.tableFooterTotal')}
                    </td>
                    <td className="px-2 py-3 text-right text-blue-300 text-xs font-medium">
                      {fmtMinToHours(estimate.items.reduce((s, i) => s + (Number(i.est_desbaste_min) || 0), 0))}
                    </td>
                    <td className="px-2 py-3 text-right text-cyan-300 text-xs font-medium">
                      {fmtMinToHours(estimate.items.reduce((s, i) => s + (Number(i.est_acabado_min) || 0), 0))}
                    </td>
                    <td className="px-2 py-3 text-right text-yellow-300 text-xs font-medium">
                      {fmtMinToHours(estimate.items.reduce((s, i) => s + (Number(i.est_edm_hilo_min) || 0), 0))}
                    </td>
                    <td className="px-2 py-3 text-right text-purple-300 text-xs font-medium">
                      {fmtMinToHours(estimate.items.reduce((s, i) => s + (Number(i.est_rectificado_min) || 0), 0))}
                    </td>
                    <td className="px-2 py-3 text-right">
                      <span className="text-[#c8a96e] font-bold text-sm">{estimate.total_hours.toFixed(1)}h</span>
                      <ArrowRight size={12} className="inline mx-1 text-gray-600" />
                      <span className="text-green-400 font-bold text-sm">{totalCost.toFixed(0)} EUR</span>
                    </td>
                  </tr>
                </tfoot>
              </table>
            </div>
          </Card>

          {/* Warning about estimates */}
          <div className="flex items-start gap-2 px-4 py-3 bg-yellow-900/20 border border-yellow-700/30 rounded-lg">
            <AlertTriangle size={16} className="text-yellow-500 mt-0.5 flex-shrink-0" />
            <p className="text-xs text-yellow-400">
              {t('machiningEstimate.estimateWarning')}
            </p>
          </div>
        </>
      )}

      {/* No estimates for selected die */}
      {selectedDieId && !loadingEstimate && estimate.items.length === 0 && (
        <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-12 text-center">
          <Cpu size={40} className="mx-auto mb-3 text-gray-600" />
          <p className="text-gray-600 dark:text-gray-300 text-sm">{t('machiningEstimate.noAnalysisData')}</p>
          <p className="text-gray-600 text-xs mt-1">{t('machiningEstimate.importCsvMessage')}</p>
        </div>
      )}
    </div>
  )
}
