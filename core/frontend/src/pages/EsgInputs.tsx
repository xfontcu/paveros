/**
 * EsgInputs — Altas ESG combinadas (ISO 14067, ISO 14001, ISO 50001).
 * Ola 2 (2026-06-08): una pantalla con varias secciones de alta sobre el backend
 * de sostenibilidad ya existente (POST sin pantalla de captura). Rutas reales:
 *   POST /api/v1/pcf                          → Huella de carbono de producto (nivel 2)
 *   POST /api/v1/water                        → Consumo de agua (nivel 2)
 *   POST /api/v1/supplier-esg                 → Evaluación ESG de proveedor (nivel 2)
 *   POST /api/v1/sustainability/carbon/targets → Objetivo de carbono (nivel 4, Manager+)
 * OJO: las 3 primeras están en sustainability_esg.router (montado en /api/v1) y
 * piden nivel 2. La de objetivos vive en sustainability.router (montado en
 * /api/v1/sustainability) y exige require_security_level(4); por eso devuelve 403
 * para usuarios de nivel 2-3 (mensaje explícito).
 * Tema oscuro, autocontenido. Castellano (deuda i18n conocida).
 */
import { useState, Fragment } from 'react'
import { Leaf, Save, Droplets, Factory, Target, CheckCircle2 } from 'lucide-react'
import { api } from '../api/common/httpClient'

type SectionKey = 'pcf' | 'water' | 'supplier' | 'target'

interface SectionDef {
  key: SectionKey
  title: string
  subtitle: string
  icon: typeof Leaf
  endpoint: string
  initial: Record<string, unknown>
  // Construye el payload final (numéricos/null) a partir del estado del formulario.
  build: (f: Record<string, unknown>) => Record<string, unknown>
}

const numOrNull = (v: unknown) => (v === '' || v == null ? null : Number(v))
const strOrNull = (v: unknown) => (v === '' || v == null ? null : v)

const SECTIONS: SectionDef[] = [
  {
    key: 'pcf',
    title: 'Huella de carbono de producto (PCF)',
    subtitle: 'ISO 14067 §7.2.4 · Desglose CO2 por fase del ciclo de vida',
    icon: Leaf,
    endpoint: '/pcf',
    initial: {
      product_id: '', die_id: '', calculation_date: new Date().toISOString().slice(0, 10),
      material_co2_kg: 0, energy_co2_kg: 0, transport_co2_kg: 0,
      waste_co2_kg: 0, recycling_credit_kg: 0, total_co2_kg: 0,
      co2_per_piece_kg: '', pieces_produced: '',
    },
    build: (f) => ({
      product_id: strOrNull(f.product_id),
      die_id: strOrNull(f.die_id),
      calculation_date: f.calculation_date,
      material_co2_kg: Number(f.material_co2_kg) || 0,
      energy_co2_kg: Number(f.energy_co2_kg) || 0,
      transport_co2_kg: Number(f.transport_co2_kg) || 0,
      waste_co2_kg: Number(f.waste_co2_kg) || 0,
      recycling_credit_kg: Number(f.recycling_credit_kg) || 0,
      total_co2_kg: Number(f.total_co2_kg) || 0,
      co2_per_piece_kg: numOrNull(f.co2_per_piece_kg),
      pieces_produced: numOrNull(f.pieces_produced),
    }),
  },
  {
    key: 'water',
    title: 'Consumo de agua',
    subtitle: 'ISO 14001 §8.1 · Lectura de consumo por área y fuente',
    icon: Droplets,
    endpoint: '/water',
    initial: {
      source: '', consumption_m3: '', reading_date: new Date().toISOString().slice(0, 10),
      area: '', cost_eur: '',
    },
    build: (f) => ({
      source: strOrNull(f.source),
      consumption_m3: Number(f.consumption_m3),
      reading_date: f.reading_date,
      area: strOrNull(f.area),
      cost_eur: numOrNull(f.cost_eur),
    }),
  },
  {
    key: 'supplier',
    title: 'Evaluación ESG de proveedor',
    subtitle: 'ISO 14001 §8.1 · Puntuación ambiental, social y de gobernanza',
    icon: Factory,
    endpoint: '/supplier-esg',
    initial: {
      supplier_id: '', evaluation_date: new Date().toISOString().slice(0, 10),
      environmental_score: '', social_score: '', governance_score: '',
      overall_score: '', certifications: '', notes: '',
    },
    build: (f) => ({
      supplier_id: f.supplier_id,
      evaluation_date: f.evaluation_date,
      environmental_score: numOrNull(f.environmental_score),
      social_score: numOrNull(f.social_score),
      governance_score: numOrNull(f.governance_score),
      overall_score: numOrNull(f.overall_score),
      certifications: strOrNull(f.certifications),
      notes: strOrNull(f.notes),
    }),
  },
  {
    key: 'target',
    title: 'Objetivo de reducción de carbono',
    subtitle: 'ISO 50001 §6.2 · Meta de CO2/kWh/residuos (requiere nivel 4)',
    icon: Target,
    endpoint: '/sustainability/carbon/targets',
    initial: {
      target_year: new Date().getFullYear() + 1, target_quarter: '',
      target_co2_tons: '', target_kwh: '', target_waste_kg: '',
      baseline_year: new Date().getFullYear(), reduction_pct: 0,
    },
    build: (f) => ({
      target_year: Number(f.target_year),
      target_quarter: numOrNull(f.target_quarter),
      target_co2_tons: Number(f.target_co2_tons),
      target_kwh: numOrNull(f.target_kwh),
      target_waste_kg: numOrNull(f.target_waste_kg),
      baseline_year: Number(f.baseline_year),
      reduction_pct: Number(f.reduction_pct) || 0,
    }),
  },
]

// Etiquetas legibles por campo (castellano).
const FIELD_LABELS: Record<string, string> = {
  product_id: 'Producto (ID, opcional)', die_id: 'Troquel (ID, opcional)',
  calculation_date: 'Fecha de cálculo', material_co2_kg: 'CO2 materiales (kg)',
  energy_co2_kg: 'CO2 energía (kg)', transport_co2_kg: 'CO2 transporte (kg)',
  waste_co2_kg: 'CO2 residuos (kg)', recycling_credit_kg: 'Crédito reciclaje (kg)',
  total_co2_kg: 'CO2 total (kg)', co2_per_piece_kg: 'CO2 por pieza (kg)',
  pieces_produced: 'Piezas producidas',
  source: 'Fuente (red, pozo…)', consumption_m3: 'Consumo (m³)',
  reading_date: 'Fecha de lectura', area: 'Área / planta', cost_eur: 'Coste (€)',
  supplier_id: 'Proveedor (ID)', evaluation_date: 'Fecha de evaluación',
  environmental_score: 'Puntuación ambiental', social_score: 'Puntuación social',
  governance_score: 'Puntuación gobernanza', overall_score: 'Puntuación global',
  certifications: 'Certificaciones', notes: 'Notas',
  target_year: 'Año objetivo', target_quarter: 'Trimestre (opcional)',
  target_co2_tons: 'Objetivo CO2 (toneladas)', target_kwh: 'Objetivo kWh',
  target_waste_kg: 'Objetivo residuos (kg)', baseline_year: 'Año base',
  reduction_pct: 'Reducción (%)',
}

// Campos que se renderizan como input numérico.
const NUMERIC_FIELDS = new Set([
  'material_co2_kg', 'energy_co2_kg', 'transport_co2_kg', 'waste_co2_kg',
  'recycling_credit_kg', 'total_co2_kg', 'co2_per_piece_kg', 'pieces_produced',
  'consumption_m3', 'cost_eur', 'environmental_score', 'social_score',
  'governance_score', 'overall_score', 'target_year', 'target_quarter',
  'target_co2_tons', 'target_kwh', 'target_waste_kg', 'baseline_year', 'reduction_pct',
])
// Campos de tipo fecha.
const DATE_FIELDS = new Set(['calculation_date', 'reading_date', 'evaluation_date'])

function EsgSection({ def }: { def: SectionDef }) {
  const [form, setForm] = useState<Record<string, unknown>>({ ...def.initial })
  const [saving, setSaving] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [ok, setOk] = useState(false)
  const Icon = def.icon

  const submit = async () => {
    setSaving(true); setError(null); setOk(false)
    try {
      await api.post(def.endpoint, def.build(form))
      setForm({ ...def.initial }); setOk(true)
      setTimeout(() => setOk(false), 3000)
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403
        ? (def.key === 'target' ? 'Crear objetivos requiere nivel 4 (Manager+).' : 'Sin permiso (nivel 2+).')
        : 'No se pudo guardar el registro.')
    } finally { setSaving(false) }
  }

  const inputCls = 'w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]'

  return (
    <div className="rounded-xl border border-gray-700 bg-gray-800/50 p-4 space-y-3">
      <div className="flex items-center gap-2">
        <Icon className="text-[#c8a96e]" size={18} />
        <div>
          <h2 className="text-sm font-semibold text-gray-200">{def.title}</h2>
          <p className="text-xs text-gray-400">{def.subtitle}</p>
        </div>
        {ok && (
          <span className="ml-auto inline-flex items-center gap-1 text-xs text-green-300">
            <CheckCircle2 size={14} /> Guardado
          </span>
        )}
      </div>

      {error && <div className="p-2 rounded-lg bg-red-900/40 text-red-300 text-xs">{error}</div>}

      <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
        {Object.keys(def.initial).map((k) => (
          <Fragment key={k}>
            <label className="text-xs text-gray-400">{FIELD_LABELS[k] || k}
              <input
                type={DATE_FIELDS.has(k) ? 'date' : NUMERIC_FIELDS.has(k) ? 'number' : 'text'}
                step={NUMERIC_FIELDS.has(k) ? 'any' : undefined}
                className={inputCls}
                value={String(form[k] ?? '')}
                onChange={e => setForm({ ...form, [k]: e.target.value })}
              />
            </label>
          </Fragment>
        ))}
      </div>

      <div className="flex justify-end">
        <button onClick={() => void submit()} disabled={saving}
          className="inline-flex items-center gap-1.5 px-4 py-2 text-sm rounded-lg bg-[#c8a96e] text-gray-900 font-medium hover:bg-[#c8a96e]/90 disabled:opacity-50">
          <Save size={15} /> {saving ? 'Guardando…' : 'Guardar'}
        </button>
      </div>
    </div>
  )
}

export default function EsgInputs() {
  return (
    <div className="space-y-6 p-2">
      {/* Header */}
      <div className="flex items-center gap-3">
        <Leaf className="text-[#c8a96e]" size={22} />
        <div>
          <h1 className="text-xl font-bold text-gray-100">Altas ESG</h1>
          <p className="text-xs text-gray-400">ISO 14067 / ISO 14001 / ISO 50001 · Captura de datos ambientales y de sostenibilidad</p>
        </div>
      </div>

      {SECTIONS.map((def) => (
        <EsgSection key={def.key} def={def} />
      ))}
    </div>
  )
}
