/**
 * DynamicSpecsForm — Formulario dinámico de Especificaciones por categoría de máquina.
 * Obtiene los campos definidos para la categoría y los valores actuales,
 * renderiza inputs según field_type (number, text, boolean, select, decimal).
 * Agrupación por prefijo común, tooltips con label completo, unidad extraída del label.
 */
import { useState, useEffect, useMemo, useCallback } from 'react'
import { Save, Check, Loader2, AlertCircle, ChevronDown, ChevronRight, HelpCircle } from 'lucide-react'
import { useMachineCategorySpecs, useMachineSpecs, useUpdateMachineSpecs } from '../../hooks/useApi'

// ── Types ──

interface SpecField {
  id: string
  field_name: string
  field_label: string
  field_type: string       // 'number' | 'text' | 'boolean' | 'select' | 'decimal'
  is_required: boolean | number
  default_value: string | null
  sort_order: number
  group_name?: string | null
  unit?: string | null
  min_value?: number | null
  max_value?: number | null
}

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
  machineCategory: string
  machineId: string
  onSaved?: () => void
}

// ── Helpers ──

/** Extract unit from label like "Tonelaje (t)" => "t", "Recorrido X (mm)" => "mm" */
function extractUnit(label: string): string | null {
  const match = label.match(/\(([^)]+)\)\s*$/)
  return match ? match[1] : null
}

/** Extract clean label without unit: "Tonelaje (t)" => "Tonelaje" */
function cleanLabel(label: string): string {
  return label.replace(/\s*\([^)]*\)\s*$/, '').trim()
}

/** Group fields by their group_name from BD, with fallback to heuristic grouping */
function groupFields(fields: SpecField[]): Map<string, SpecField[]> {
  const groups = new Map<string, SpecField[]>()

  // Heuristic grouping fallback: fields sharing a common prefix before '_' get grouped
  // Only used if field.group_name is not set
  const groupMapFallback: Record<string, string> = {
    tonnage: 'Capacidad / Fuerza',
    force: 'Capacidad / Fuerza',
    stroke: 'Capacidad / Fuerza',
    strokes: 'Capacidad / Fuerza',
    max_spm: 'Capacidad / Fuerza',
    travel: 'Recorridos / Dimensiones',
    bed: 'Recorridos / Dimensiones',
    table: 'Recorridos / Dimensiones',
    shut_height: 'Recorridos / Dimensiones',
    die_space: 'Recorridos / Dimensiones',
    measuring_range: 'Recorridos / Dimensiones',
    spindle: 'Husillo / Motor',
    motor: 'Husillo / Motor',
    rated_power: 'Husillo / Motor',
    num_axes: 'Configuración',
    num_slides: 'Configuración',
    cnc_control: 'Configuración',
    drive_type: 'Configuración',
    clutch_type: 'Configuración',
    programmable: 'Configuración',
    slide_motion: 'Configuración',
    mill_type: 'Configuración',
    grinder_type: 'Configuración',
    saw_type: 'Configuración',
    bench_type: 'Configuración',
    cmm_type: 'Configuración',
    welder_type: 'Configuración',
    degreaser_type: 'Configuración',
    feeder_type: 'Configuración',
    machine_weight: 'Peso / Otros',
    cooling: 'Refrigeracion / Accesorios',
    coolant: 'Refrigeracion / Accesorios',
    auto: 'Automatización',
    servo: 'Automatización',
  }

  for (const field of fields) {
    // Use group_name from BD if available, otherwise fallback to heuristic
    let group = field.group_name || 'General'

    if (!field.group_name) {
      // Fallback heuristic grouping
      const parts = field.field_name.split('_')
      const prefix2 = parts.slice(0, 2).join('_')
      const prefix1 = parts[0]
      if (groupMapFallback[prefix2]) {
        group = groupMapFallback[prefix2]
      } else if (groupMapFallback[prefix1]) {
        group = groupMapFallback[prefix1]
      }
    }

    if (!groups.has(group)) groups.set(group, [])
    groups.get(group)!.push(field)
  }

  // If only 1 group, just call it "Especificaciones"
  if (groups.size === 1) {
    const fields = groups.values().next().value
    groups.clear()
    if (fields) groups.set('Especificaciones', fields)
  }

  return groups
}

// ── Select options for known 'select' fields ──
const SELECT_OPTIONS: Record<string, { value: string; label: string }[]> = {
  drive_type: [
    { value: 'eccentric', label: 'Excentrica' },
    { value: 'crankshaft', label: 'Ciguenal' },
    { value: 'knuckle', label: 'Toggle / Knuckle' },
    { value: 'link', label: 'Link Drive' },
  ],
  clutch_type: [
    { value: 'friction', label: 'Friccion' },
    { value: 'pneumatic', label: 'Neumatico' },
    { value: 'hydraulic', label: 'Hidraulico' },
  ],
  grinder_type: [
    { value: 'surface', label: 'Plana' },
    { value: 'cylindrical', label: 'Cilindrica' },
    { value: 'internal', label: 'Interior' },
    { value: 'centerless', label: 'Sin centros' },
    { value: 'profile', label: 'Perfil' },
  ],
  mill_type: [
    { value: 'vertical', label: 'Vertical' },
    { value: 'horizontal', label: 'Horizontal' },
    { value: 'universal', label: 'Universal' },
    { value: '5axis', label: '5 ejes' },
    { value: 'gantry', label: 'Portico' },
  ],
  saw_type: [
    { value: 'band_horizontal', label: 'Cinta horizontal' },
    { value: 'band_vertical', label: 'Cinta vertical' },
    { value: 'circular', label: 'Disco' },
    { value: 'hack', label: 'Vaiven' },
  ],
  bench_type: [
    { value: 'drill_press', label: 'Taladro columna' },
    { value: 'workstation', label: 'Puesto trabajo' },
    { value: 'assembly', label: 'Montaje' },
    { value: 'inspection', label: 'Inspección' },
  ],
  cmm_type: [
    { value: 'bridge', label: 'Puente' },
    { value: 'cantilever', label: 'Cantilever' },
    { value: 'articulated_arm', label: 'Brazo articulado' },
    { value: 'optical', label: 'Optico' },
    { value: 'vision', label: 'Vision' },
    { value: 'hardness', label: 'Durometro' },
    { value: 'roughness', label: 'Rugosimetro' },
    { value: 'projector', label: 'Proyector perfil' },
  ],
  welder_type: [
    { value: 'spot', label: 'Punto' },
    { value: 'projection', label: 'Proyeccion' },
    { value: 'seam', label: 'Costura' },
    { value: 'mig', label: 'MIG' },
    { value: 'tig', label: 'TIG' },
    { value: 'laser', label: 'Laser' },
  ],
  cooling_type: [
    { value: 'water', label: 'Agua' },
    { value: 'air', label: 'Aire' },
    { value: 'oil', label: 'Aceite' },
  ],
  degreaser_type: [
    { value: 'aqueous', label: 'Acuoso' },
    { value: 'solvent', label: 'Disolvente' },
    { value: 'ultrasonic', label: 'Ultrasonidos' },
    { value: 'vapor', label: 'Vapor' },
  ],
}

// ── Component ──

export default function DynamicSpecsForm({ machineCategory, machineId, onSaved }: Props) {
  const { data: fieldsData, isLoading: fieldsLoading, isError: fieldsError } = useMachineCategorySpecs(machineCategory)
  const { data: specsData, isLoading: specsLoading } = useMachineSpecs(machineId)
  const updateMut = useUpdateMachineSpecs()

  const [draft, setDraft] = useState<Record<string, string>>({})
  const [dirty, setDirty] = useState(false)
  const [collapsedGroups, setCollapsedGroups] = useState<Set<string>>(new Set())
  const [savedMsg, setSavedMsg] = useState(false)

  // Spec fields for this category
  const fields: SpecField[] = useMemo(() => {
    if (!fieldsData) return []
    return (fieldsData as SpecField[]).sort((a, b) => a.sort_order - b.sort_order)
  }, [fieldsData])

  // Current values indexed by field_name
  const currentValues: Record<string, string> = useMemo(() => {
    if (!specsData) return {}
    const resp = specsData as MachineSpecsResponse
    const map: Record<string, string> = {}
    for (const s of resp.specs ?? []) {
      if (s.field_value != null) map[s.field_name] = s.field_value
    }
    return map
  }, [specsData])

  // Initialize draft from current values + defaults
  useEffect(() => {
    const initial: Record<string, string> = {}
    for (const f of fields) {
      initial[f.field_name] = currentValues[f.field_name] ?? f.default_value ?? ''
    }
    setDraft(initial)
    setDirty(false)
  }, [fields, currentValues])

  const handleChange = useCallback((fieldName: string, value: string) => {
    setDraft(prev => ({ ...prev, [fieldName]: value }))
    setDirty(true)
  }, [])

  const handleSave = useCallback(() => {
    const payload = Object.entries(draft)
      .filter(([, v]) => v.trim() !== '')
      .map(([field_name, field_value]) => ({ field_name, field_value }))

    updateMut.mutate({ id: machineId, specs: payload }, {
      onSuccess: () => {
        setDirty(false)
        setSavedMsg(true)
        setTimeout(() => setSavedMsg(false), 2500)
        onSaved?.()
      },
    })
  }, [draft, machineId, updateMut, onSaved])

  const toggleGroup = useCallback((group: string) => {
    setCollapsedGroups(prev => {
      const next = new Set(prev)
      if (next.has(group)) next.delete(group)
      else next.add(group)
      return next
    })
  }, [])

  // Grouped fields
  const groupedFields = useMemo(() => groupFields(fields), [fields])

  // ── Loading states ──
  if (fieldsLoading || specsLoading) {
    return (
      <div className="flex items-center gap-2 py-6 justify-center text-gray-500 dark:text-gray-400 text-sm">
        <Loader2 size={16} className="animate-spin" />
        Cargando Especificaciones de categoría...
      </div>
    )
  }

  if (fieldsError || fields.length === 0) {
    return (
      <div className="flex items-center gap-2 py-4 justify-center text-gray-500 dark:text-gray-400 text-sm">
        <AlertCircle size={14} />
        Sin campos de Especificación definidos para esta categoría.
      </div>
    )
  }

  // Completeness
  const filled = fields.filter(f => (draft[f.field_name] ?? '').trim() !== '').length
  const pct = Math.round((filled / fields.length) * 100)

  return (
    <div className="space-y-4">
      {/* Header with completeness */}
      <div className="flex items-center justify-between">
        <div className="flex items-center gap-3">
          <span className="text-sm font-semibold text-gray-700">
            Especificaciones técnicas
          </span>
          <span className={`text-xs px-2 py-0.5 rounded-full font-medium ${
            pct >= 80 ? 'bg-green-100 text-green-700' :
            pct >= 50 ? 'bg-amber-100 text-amber-700' :
            'bg-red-100 text-red-600'
          }`}>
            {pct}% ({filled}/{fields.length})
          </span>
          {savedMsg && (
            <span className="text-xs text-green-600 flex items-center gap-1 animate-pulse">
              <Check size={12} /> Guardado
            </span>
          )}
        </div>
        <button
          onClick={handleSave}
          disabled={!dirty || updateMut.isPending}
          className={`flex items-center gap-1.5 px-3 py-1.5 rounded-lg text-sm font-medium transition-all ${
            dirty
              ? 'bg-paver-gold text-gray-900 hover:bg-yellow-400 shadow-sm'
              : 'bg-gray-100 text-gray-500 dark:text-gray-400 cursor-not-allowed'
          }`}
        >
          {updateMut.isPending ? (
            <><Loader2 size={14} className="animate-spin" /> Guardando...</>
          ) : (
            <><Save size={14} /> Guardar Especificaciones</>
          )}
        </button>
      </div>

      {/* Error message */}
      {updateMut.isError && (
        <div className="flex items-center gap-2 text-sm text-red-600 bg-red-50 rounded-lg px-3 py-2">
          <AlertCircle size={14} />
          {(updateMut.error as { response?: { data?: { detail?: string } } })?.response?.data?.detail || 'Error al guardar Especificaciones'}
        </div>
      )}

      {/* Grouped fields */}
      {Array.from(groupedFields.entries()).map(([group, groupFields]) => {
        const isCollapsed = collapsedGroups.has(group)
        const groupFilled = groupFields.filter(f => (draft[f.field_name] ?? '').trim() !== '').length

        return (
          <div key={group} className="border border-gray-200 rounded-lg overflow-hidden">
            {/* Group header (only clickable if multiple groups) */}
            <button
              onClick={() => groupedFields.size > 1 && toggleGroup(group)}
              className={`w-full flex items-center justify-between px-3 py-2 text-left text-xs font-semibold uppercase tracking-wide ${
                groupedFields.size > 1 ? 'hover:bg-gray-100 cursor-pointer' : 'cursor-default'
              } bg-gray-50 text-gray-600 dark:text-gray-300 border-b border-gray-200`}
            >
              <span className="flex items-center gap-2">
                {groupedFields.size > 1 && (
                  isCollapsed ? <ChevronRight size={12} /> : <ChevronDown size={12} />
                )}
                {group}
                <span className="text-[10px] font-normal text-gray-500 dark:text-gray-400">
                  ({groupFilled}/{groupFields.length})
                </span>
              </span>
            </button>

            {/* Fields grid */}
            {!isCollapsed && (
              <div className="grid grid-cols-2 md:grid-cols-3 lg:grid-cols-4 xl:grid-cols-5 gap-3 p-3">
                {groupFields.map(field => (
                  <SpecFieldInput
                    key={field.field_name}
                    field={field}
                    value={draft[field.field_name] ?? ''}
                    onChange={handleChange}
                  />
                ))}
              </div>
            )}
          </div>
        )
      })}
    </div>
  )
}

// ── Individual field input ──

interface FieldInputProps {
  field: SpecField
  value: string
  onChange: (fieldName: string, value: string) => void
}

function SpecFieldInput({ field, value, onChange }: FieldInputProps) {
  // Prefer unit from DB column, fallback to extraction from label
  const unit = field.unit || extractUnit(field.field_label)
  const label = cleanLabel(field.field_label)
  const isRequired = field.is_required === true || field.is_required === 1
  const options = SELECT_OPTIONS[field.field_name]

  // Validation: check if value is within range for numeric fields
  const isNumericField = field.field_type === 'number' || field.field_type === 'decimal'
  const numValue = value ? parseFloat(value) : null
  const hasMinError = isNumericField && numValue !== null && field.min_value != null && numValue < field.min_value
  const hasMaxError = isNumericField && numValue !== null && field.max_value != null && numValue > field.max_value
  const hasRangeError = hasMinError || hasMaxError

  const baseInputClasses = 'w-full border rounded-md px-2 py-1.5 text-sm transition-colors bg-white'
  const inputClasses = hasRangeError
    ? `${baseInputClasses} border-red-300 focus:ring-1 focus:ring-red-400 focus:border-red-400`
    : `${baseInputClasses} border-gray-300 focus:ring-1 focus:ring-paver-gold focus:border-paver-gold`

  return (
    <div className="space-y-1">
      <div className="flex items-center justify-between gap-2">
        <label className="flex items-center gap-1 text-xs text-gray-600 dark:text-gray-300 flex-1">
          <span className="truncate" title={field.field_label}>
            {label}
            {isRequired && <span className="text-red-400 ml-0.5">*</span>}
          </span>
          {unit && (
            <span className="text-[10px] text-gray-500 dark:text-gray-400 font-mono shrink-0">
              [{unit}]
            </span>
          )}
          <span className="cursor-help" title={field.field_label}>
            <HelpCircle size={10} className="text-gray-300 hover:text-gray-500" />
          </span>
        </label>

        {/* Show range hint if defined */}
        {isNumericField && (field.min_value !== null || field.max_value !== null) && (
          <span className="text-[9px] text-gray-500 dark:text-gray-400 font-mono shrink-0 whitespace-nowrap">
            {field.min_value !== null && field.max_value !== null && `${field.min_value}–${field.max_value}`}
            {field.min_value !== null && field.max_value === null && `≥${field.min_value}`}
            {field.min_value === null && field.max_value !== null && `≤${field.max_value}`}
          </span>
        )}
      </div>

      {/* Boolean → toggle */}
      {field.field_type === 'boolean' ? (
        <select
          className={inputClasses}
          value={value}
          onChange={e => onChange(field.field_name, e.target.value)}
        >
          <option value="">—</option>
          <option value="true">Si</option>
          <option value="false">No</option>
        </select>
      ) : field.field_type === 'select' && options ? (
        /* Select with known options */
        <select
          className={inputClasses}
          value={value}
          onChange={e => onChange(field.field_name, e.target.value)}
        >
          <option value="">— Selecciónar —</option>
          {options.map(opt => (
            <option key={opt.value} value={opt.value}>{opt.label}</option>
          ))}
        </select>
      ) : field.field_type === 'select' ? (
        /* Select without predefined options → text input with datalist */
        <input
          type="text"
          className={inputClasses}
          value={value}
          placeholder={`Escribir ${label.toLowerCase()}...`}
          onChange={e => onChange(field.field_name, e.target.value)}
        />
      ) : field.field_type === 'decimal' ? (
        <input
          type="number"
          step="0.01"
          min={field.min_value != null ? field.min_value : undefined}
          max={field.max_value != null ? field.max_value : undefined}
          className={inputClasses}
          value={value}
          placeholder="0.00"
          onChange={e => onChange(field.field_name, e.target.value)}
        />
      ) : field.field_type === 'number' ? (
        <input
          type="number"
          step="1"
          min={field.min_value != null ? field.min_value : undefined}
          max={field.max_value != null ? field.max_value : undefined}
          className={inputClasses}
          value={value}
          placeholder="0"
          onChange={e => onChange(field.field_name, e.target.value)}
        />
      ) : (
        /* text / varchar / default */
        <input
          type="text"
          className={inputClasses}
          value={value}
          placeholder={`Escribir ${label.toLowerCase()}...`}
          onChange={e => onChange(field.field_name, e.target.value)}
        />
      )}

      {/* Validation errors */}
      {hasRangeError && (
        <div className="text-[10px] text-red-500 flex items-center gap-1">
          <AlertCircle size={10} />
          {hasMinError && `Mínimo: ${field.min_value}`}
          {hasMaxError && `Máximo: ${field.max_value}`}
          {hasMinError && hasMaxError && `Rango: ${field.min_value}–${field.max_value}`}
        </div>
      )}

      {/* Show if value differs from default */}
      {field.default_value && value === '' && (
        <span className="text-[10px] text-gray-300">
          Default: {field.default_value}
        </span>
      )}
    </div>
  )
}
