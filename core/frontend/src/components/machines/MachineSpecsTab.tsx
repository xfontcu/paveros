/**
 * MachineSpecsTab — Tab de Especificaciones técnicas para detalle de máquina.
 * Muestra resumen de specs clave + formulario dinámico DynamicSpecsForm.
 */
import { useMemo } from 'react'
import { Settings2, Gauge, Ruler, Zap, Clock } from 'lucide-react'
import { useMachineSpecs } from '../../hooks/useApi'
import DynamicSpecsForm from './DynamicSpecsForm'

interface SpecValue {
  field_name: string
  field_label: string
  field_type: string
  is_required: boolean | number
  field_value: string | null
  sort_order: number
}

interface MachineSpecsResponse {
  machine_id: string
  asset_code: string
  specs: SpecValue[]
}

interface Props {
  machineId: string
  machineCategory: string
  machineName: string
}

/** Key spec field names to highlight in the summary card */
const KEY_SPECS = new Set([
  'tonnage_tn', 'force_kn', 'strokes_per_min', 'max_spm', 'stroke_mm',
  'num_axes', 'spindle_rpm_max', 'travel_x_mm', 'travel_y_mm', 'travel_z_mm',
  'kva_rating', 'bowl_capacity_l', 'swing_diameter_mm', 'measuring_range_x_mm',
  'resolution_um', 'machine_weight_kg', 'motor_power_kw', 'spindle_power_kw',
  'rated_power_kw', 'drill_capacity_mm', 'blade_diameter_mm',
])

function getSpecIcon(fieldName: string) {
  if (fieldName.includes('rpm') || fieldName.includes('spm') || fieldName.includes('speed'))
    return <Gauge size={12} className="text-blue-400" />
  if (fieldName.includes('travel') || fieldName.includes('range') || fieldName.includes('dim') || fieldName.includes('diameter') || fieldName.includes('length'))
    return <Ruler size={12} className="text-emerald-400" />
  if (fieldName.includes('power') || fieldName.includes('kva') || fieldName.includes('force') || fieldName.includes('tonnage'))
    return <Zap size={12} className="text-amber-400" />
  return <Settings2 size={12} className="text-gray-500 dark:text-gray-400" />
}

export default function MachineSpecsTab({ machineId, machineCategory, machineName }: Props) {
  const { data: specsData, dataUpdatedAt } = useMachineSpecs(machineId)

  const specs: SpecValue[] = useMemo(() => {
    if (!specsData) return []
    return (specsData as MachineSpecsResponse).specs ?? []
  }, [specsData])

  const keySpecs = useMemo(() =>
    specs.filter(s => KEY_SPECS.has(s.field_name) && s.field_value != null && s.field_value !== ''),
    [specs]
  )

  const lastUpdated = dataUpdatedAt ? new Date(dataUpdatedAt) : null

  return (
    <div className="space-y-4">
      {/* Summary card */}
      {keySpecs.length > 0 && (
        <div className="bg-gradient-to-r from-gray-50 to-blue-50/30 rounded-lg border border-gray-200 p-3">
          <div className="flex items-center gap-2 mb-2">
            <Settings2 size={14} className="text-paver-blue" />
            <span className="text-xs font-semibold text-gray-600 uppercase tracking-wide">
              Resumen — {machineName}
            </span>
          </div>
          <div className="flex flex-wrap gap-3">
            {keySpecs.map(s => (
              <div key={s.field_name}
                className="flex items-center gap-1.5 bg-white rounded-md px-2.5 py-1.5 border border-gray-150 shadow-sm">
                {getSpecIcon(s.field_name)}
                <span className="text-[10px] text-gray-500 dark:text-gray-400 uppercase tracking-wide">
                  {s.field_label.replace(/\s*\([^)]*\)\s*$/, '')}
                </span>
                <span className="text-sm font-bold text-gray-800 ml-1">
                  {s.field_value}
                </span>
                {s.field_label.match(/\(([^)]+)\)/) && (
                  <span className="text-[10px] text-gray-500 dark:text-gray-400 font-mono">
                    {s.field_label.match(/\(([^)]+)\)/)?.[1]}
                  </span>
                )}
              </div>
            ))}
          </div>
        </div>
      )}

      {/* Last updated */}
      {lastUpdated && (
        <div className="flex items-center gap-1.5 text-[10px] text-gray-500 dark:text-gray-400">
          <Clock size={10} />
          Ultima actualización: {lastUpdated.toLocaleString('es-ES', {
            day: '2-digit', month: '2-digit', year: 'numeric',
            hour: '2-digit', minute: '2-digit',
          })}
        </div>
      )}

      {/* Dynamic form */}
      <DynamicSpecsForm
        machineCategory={machineCategory}
        machineId={machineId}
      />
    </div>
  )
}
