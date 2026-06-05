/**
 * ComponentNew — Crear nuevo componente de troquel.
 * Director 2026-05-29: gap detectado "no puedo crear componentes".
 *
 * Acepta query param ?die_id=UUID para preseleccionar troquel.
 * Campos mínimos backend ComponentDefCreate:
 *   - die_id (UUID, viene del troquel o se selecciona)
 *   - position_code [A-Z0-9][0-9]{3} (ej A001)
 *   - revision_code [0-9]{2} (default 00)
 *   - component_category enum (13 valores)
 *   - material_id (UUID)
 * Opcionales: coating, dimensiones, supplier, costes.
 */
import { useState, useEffect } from 'react'
import { useNavigate, useSearchParams } from 'react-router-dom'
import { Save, X, Plus } from 'lucide-react'
import api, { components } from '../services/api'
import { PageHeader } from '../components/ui/PageHeader'
import { EmptyDropdownNotice } from '../components/ui/EmptyDropdownNotice'
import { MdctCodificationPanel } from '../components/ui/MdctCodificationPanel'

// LEGACY: CATEGORIES eliminado 2026-05-31 — el component_category se deriva
// automáticamente del tipo MDCT v6.4 seleccionado (master.mdct_component_types).
// Mapeo legacy mantenido en BD por backwards-compat con componentes pre-V606.
// El usuario YA NO elige categoría manualmente (zero-typing constitucional).

interface Die { id: string; die_number: string }
interface Master { id: string; name: string }

export default function ComponentNew() {
  const navigate = useNavigate()
  const [searchParams] = useSearchParams()
  const initialDieId = searchParams.get('die_id') ?? ''

  const [form, setForm] = useState({
    die_id: initialDieId,
    position_code: '',
    revision_code: '00',
    component_category: '',  // se deriva del tipo MDCT seleccionado
    mdct_layer: '',
    mdct_sub_category: '',
    mdct_component_type_id: '',  // V606 Director 2026-05-31: tipo del manual
    material_id: '',
    coating_id: '',
    nominal_length_mm: '',
    minimum_safe_length_mm: '',
    max_regrind_cycles: '',
    supplier_id: '',
    supplier_ref: '',
    unit_cost_eur: '0',
    min_stock_level: '0',
    reorder_quantity: '0',
  })

  // Mapeo MDCT v6.4 type code → component_category legacy (backwards-compat BD)
  // Permite seguir llenando die_components.component_category sin nuevos cambios BD.
  const deriveLegacyCategory = (typeCode: string): string => {
    if (typeCode.startsWith('punzon_corte')) return 'cutting_punch'
    if (typeCode.startsWith('punzon_doblado')) return 'punch'
    if (typeCode.startsWith('punzon_normalizado')) return 'punch'
    if (typeCode.startsWith('placa_matriz')) return 'die'
    if (typeCode.startsWith('placa_base') || typeCode === 'placa_intermedia' || typeCode === 'placa_superior') return 'plate'
    if (typeCode.startsWith('postizo_doblado')) return 'bending_insert'
    if (typeCode.startsWith('tornillo')) return 'screw'
    if (typeCode.startsWith('pasador')) return 'dowel'
    if (typeCode.startsWith('casquillo_guiado')) return 'guide_bush'
    if (typeCode === 'casquillo_corte') return 'cutting_bush'
    if (typeCode === 'casquillo_doblado') return 'bending_bush'
    if (typeCode === 'columna_guiado') return 'guide_column'
    return 'other'
  }

  // MDCT v6.4 §4.3.1 rangos (Director 2026-05-31: tipo→posición auto)
  interface MdctRange {
    id: number
    layer: 'INFERIOR' | 'INTERMEDIA' | 'SUPERIOR'
    sub_category: string
    range_min: number
    range_max: number
    manual_section: string
    material_canon: string | null
    hardness_canon: string | null
    notes: string | null
  }
  // V606 tabla maestra master.mdct_component_types
  interface MdctComponentType {
    id: number
    code: string
    name_es: string
    name_en: string | null
    manual_section: string
    mdct_range_id: number
    layer: 'INFERIOR' | 'INTERMEDIA' | 'SUPERIOR'
    sub_category: string
    range_min: number
    range_max: number
    default_material: string | null
    default_hardness: string | null
    is_normalized: boolean
    typical_min_qty: number | null
    notes: string | null
  }
  const [, setMdctRanges] = useState<MdctRange[]>([])  // ranges cargados para fallback display
  const [mdctTypes, setMdctTypes] = useState<MdctComponentType[]>([])
  const [nextPosLoading, setNextPosLoading] = useState(false)
  const [nextPosUsed, setNextPosUsed] = useState<{ used: number; total: number } | null>(null)
  const [nextPosError, setNextPosError] = useState<string | null>(null)
  const [dies, setDies] = useState<Die[]>([])
  const [materials, setMaterials] = useState<Master[]>([])
  const [coatings, setCoatings] = useState<Master[]>([])
  const [suppliers, setSuppliers] = useState<Master[]>([])
  const [submitting, setSubmitting] = useState(false)
  const [error, setError] = useState<string | null>(null)

  // V599+V600 Director 2026-05-30: material estampado condiciona steel+coating
  interface MaterialRecommendation {
    component_operation: string
    recommended_steel_grade: string
    recommended_coating: string | null
    priority_rank: number
    rationale: string
  }
  const [recommendations, setRecommendations] = useState<MaterialRecommendation[]>([])
  const [stampedMaterialFamily, setStampedMaterialFamily] = useState<string | null>(null)
  const [stampedMaterialName, setStampedMaterialName] = useState<string | null>(null)

  useEffect(() => {
    const norm = (d: any): any[] => Array.isArray(d) ? d : (d?.items ?? [])
    Promise.all([
      api.get('/dies/').then(r => r.data),
      api.get('/masters/materials').then(r => r.data),
      api.get('/masters/coatings').then(r => r.data),
      api.get('/masters/suppliers').then(r => r.data),
      api.get('/components/mdct/ranges').then(r => r.data),
      api.get('/components/mdct/types').then(r => r.data),
    ]).then(([dl, ml, cl, sl, mr, mt]) => {
      setDies(norm(dl))
      setMaterials(norm(ml))
      setCoatings(norm(cl))
      setSuppliers(norm(sl))
      setMdctRanges(norm(mr))
      setMdctTypes(norm(mt))
    }).catch(() => { /* silent */ })
  }, [])

  // BD autoasigna position_code cuando user elige die + (layer + sub_category)
  useEffect(() => {
    if (!form.die_id || !form.mdct_layer || !form.mdct_sub_category) {
      setForm(f => ({ ...f, position_code: '' }))
      setNextPosUsed(null)
      setNextPosError(null)
      return
    }
    setNextPosLoading(true)
    setNextPosError(null)
    const params = new URLSearchParams({
      die_id: form.die_id,
      layer: form.mdct_layer,
      sub_category: form.mdct_sub_category,
    })
    api.get(`/components/next-position?${params}`)
      .then(r => {
        const d = r.data
        setForm(f => ({ ...f, position_code: d.next_position_code }))
        setNextPosUsed({ used: d.used_in_range, total: d.total_in_range })
      })
      .catch(e => {
        const msg = e?.response?.data?.detail || e?.message || 'Error asignando posición'
        setNextPosError(msg)
        setForm(f => ({ ...f, position_code: '' }))
      })
      .finally(() => setNextPosLoading(false))
  }, [form.die_id, form.mdct_layer, form.mdct_sub_category])

  // Cargar recomendaciones cuando cambia el troquel
  useEffect(() => {
    if (!form.die_id) {
      setRecommendations([])
      setStampedMaterialFamily(null)
      setStampedMaterialName(null)
      return
    }
    api.get(`/engineering/material-recommendations/for-die/${form.die_id}`)
      .then(r => {
        const data = r.data
        setRecommendations(data.items || [])
        setStampedMaterialFamily(data.material_family || null)
        setStampedMaterialName(data.material_name || null)
      })
      .catch(() => {
        setRecommendations([])
        setStampedMaterialFamily(null)
        setStampedMaterialName(null)
      })
  }, [form.die_id])

  // Detecta si el material+coating seleccionado coincide con alguna recomendación
  const matchesRecommendation = (): MaterialRecommendation | null => {
    if (!form.material_id || recommendations.length === 0) return null
    const selectedMat = materials.find(m => m.id === form.material_id)
    const selectedCoat = coatings.find(c => c.id === form.coating_id)
    if (!selectedMat) return null
    return recommendations.find(r => {
      const matMatch = r.recommended_steel_grade && selectedMat.name &&
        (r.recommended_steel_grade.toUpperCase().includes(selectedMat.name.toUpperCase()) ||
         selectedMat.name.toUpperCase().includes(r.recommended_steel_grade.toUpperCase()))
      const coatMatch = !r.recommended_coating
        ? !form.coating_id
        : (selectedCoat && r.recommended_coating.toUpperCase() === selectedCoat.name.toUpperCase())
      return matMatch && coatMatch
    }) || null
  }

  const isValid =
    form.die_id &&
    form.mdct_component_type_id &&
    form.mdct_layer &&
    form.mdct_sub_category &&
    form.position_code &&
    /^[0-9]{4}$/.test(form.position_code) &&
    /^[0-9]{2}$/.test(form.revision_code) &&
    form.component_category &&
    form.material_id

  const handleSubmit = async () => {
    if (!isValid) return
    setSubmitting(true)
    setError(null)
    try {
      const payload: Record<string, unknown> = {
        die_id: form.die_id,
        position_code: form.position_code,
        revision_code: form.revision_code,
        component_category: form.component_category,
        mdct_component_type_id: parseInt(form.mdct_component_type_id, 10),
        material_id: form.material_id,
        unit_cost_eur: parseFloat(form.unit_cost_eur) || 0,
        min_stock_level: parseInt(form.min_stock_level, 10) || 0,
        reorder_quantity: parseInt(form.reorder_quantity, 10) || 0,
      }
      if (form.coating_id) payload.coating_id = form.coating_id
      if (form.supplier_id) payload.supplier_id = form.supplier_id
      if (form.supplier_ref.trim()) payload.supplier_ref = form.supplier_ref.trim()
      if (form.nominal_length_mm) payload.nominal_length_mm = parseFloat(form.nominal_length_mm)
      if (form.minimum_safe_length_mm) payload.minimum_safe_length_mm = parseFloat(form.minimum_safe_length_mm)
      if (form.max_regrind_cycles) payload.max_regrind_cycles = parseInt(form.max_regrind_cycles, 10)

      const resp = await components.create(payload)
      const newId = (resp as { id?: string })?.id
      if (newId) navigate(`/components/${newId}`)
      else navigate(`/dies/${form.die_id}`)
    } catch (e: any) {
      setError(e?.response?.data?.detail || e?.message || 'Error al crear componente')
    } finally {
      setSubmitting(false)
    }
  }

  return (
    <div className="container mx-auto p-6 max-w-3xl space-y-4">
      <PageHeader
        backTo={initialDieId ? `/dies/${initialDieId}` : '/components'}
        title="Nuevo componente"
        subtitle="Definición técnica del componente de troquel"
        actions={
          <button
            onClick={handleSubmit}
            disabled={!isValid || submitting}
            className="inline-flex items-center gap-2 px-4 py-2 bg-paver-gold hover:bg-paver-gold/90 text-white rounded-md text-sm font-semibold disabled:opacity-50"
          >
            <Save className="w-4 h-4" /> {submitting ? 'Creando…' : 'Crear componente'}
          </button>
        }
      />

      <div className="bg-white rounded-lg shadow border border-gray-200 p-5 space-y-5">
        {/* Identidad */}
        <section>
          <h2 className="text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase tracking-wide mb-2">Identidad</h2>
          <div className="grid grid-cols-1 md:grid-cols-2 gap-3">
            <label className="block">
              <span className="text-xs text-gray-600">Troquel *</span>
              {dies.length === 0 ? (
                <div className="mt-1">
                  <EmptyDropdownNotice
                    entity="troqueles"
                    masterPath="/dies/new"
                    hint="Crea el primer troquel para vincular componentes"
                  />
                </div>
              ) : (
                <select required value={form.die_id} onChange={e => setForm(f => ({ ...f, die_id: e.target.value }))}
                  className="mt-1 block w-full border rounded-md text-sm py-1.5 px-2 border-gray-300">
                  <option value="">— selecciona —</option>
                  {dies.map(d => <option key={d.id} value={d.id}>{d.die_number}</option>)}
                </select>
              )}
            </label>
            <label className="block md:col-span-2">
              <span className="text-xs text-gray-600 dark:text-gray-400">
                Tipo de componente (Manual MDCT v6.4) *
                <span className="ml-1 text-[10px] text-gray-500 dark:text-gray-500">
                  (elige tipo del manual → BD autoasigna posición + material canónico)
                </span>
              </span>
              {mdctTypes.length === 0 ? (
                <div className="mt-1 text-xs text-amber-700 dark:text-amber-300">
                  Catálogo tipos MDCT no disponible — aplicar V606 o recargar página.
                </div>
              ) : (
                <select
                  required
                  disabled={!form.die_id}
                  value={form.mdct_component_type_id}
                  onChange={e => {
                    const id = e.target.value
                    if (!id) {
                      setForm(f => ({
                        ...f,
                        mdct_component_type_id: '',
                        mdct_layer: '',
                        mdct_sub_category: '',
                        component_category: '',
                      }))
                      return
                    }
                    const t = mdctTypes.find(x => String(x.id) === id)
                    if (!t) return
                    setForm(f => ({
                      ...f,
                      mdct_component_type_id: id,
                      mdct_layer: t.layer,
                      mdct_sub_category: t.sub_category,
                      component_category: deriveLegacyCategory(t.code),
                    }))
                  }}
                  className="mt-1 block w-full border rounded-md text-sm py-1.5 px-2 border-gray-300 disabled:bg-gray-100 disabled:cursor-not-allowed"
                >
                  <option value="">— elige tipo del manual —</option>
                  {(['INFERIOR', 'INTERMEDIA', 'SUPERIOR'] as const).map(layer => (
                    <optgroup key={layer} label={`${layer} (${mdctTypes.filter(t => t.layer === layer).length})`}>
                      {mdctTypes.filter(t => t.layer === layer).map(t => (
                        <option key={t.id} value={String(t.id)}>
                          {t.name_es} · §{t.manual_section}
                          {t.default_material ? ` · ${t.default_material}` : ''}
                          {t.default_hardness ? ` · ${t.default_hardness}` : ''}
                        </option>
                      ))}
                    </optgroup>
                  ))}
                </select>
              )}
              {form.mdct_component_type_id && (() => {
                const t = mdctTypes.find(x => String(x.id) === form.mdct_component_type_id)
                if (!t?.notes) return null
                return (
                  <p className="mt-1 text-[10px] text-gray-500 dark:text-gray-400 italic">
                    {t.notes}
                  </p>
                )
              })()}
            </label>

            <label className="block">
              <span className="text-xs text-gray-600 dark:text-gray-400">
                Posición * <span className="text-[10px] text-paver-gold">(BD auto)</span>
              </span>
              <div className="mt-1 relative">
                <input
                  readOnly
                  value={
                    nextPosLoading
                      ? 'asignando…'
                      : form.position_code
                      ? form.position_code
                      : nextPosError
                      ? '—'
                      : 'elige tipo MDCT'
                  }
                  className={`block w-full border rounded-md text-sm py-1.5 px-2 font-mono cursor-not-allowed ${
                    form.position_code
                      ? 'border-paver-gold bg-paver-gold/10 text-paver-gold-dark dark:text-paver-gold font-bold'
                      : 'border-gray-300 bg-gray-50 dark:bg-gray-800 text-gray-500'
                  }`}
                />
                {nextPosUsed && form.position_code && (
                  <span className="absolute right-2 top-1/2 -translate-y-1/2 text-[9px] text-gray-500 dark:text-gray-400">
                    {nextPosUsed.used}/{nextPosUsed.total} ocupadas
                  </span>
                )}
              </div>
              {nextPosError && (
                <p className="mt-1 text-[10px] text-red-600 dark:text-red-400">{nextPosError}</p>
              )}
            </label>

            <label className="block">
              <span className="text-xs text-gray-600">Revisión * (00, 01, …)</span>
              <input required value={form.revision_code} onChange={e => setForm(f => ({ ...f, revision_code: e.target.value }))}
                placeholder="00" maxLength={2}
                className="mt-1 block w-full border rounded-md text-sm py-1.5 px-2 border-gray-300 font-mono" />
            </label>
          </div>

          {/* Preview codificación MDCT v6.4 (Director 2026-05-31) */}
          {form.position_code && form.die_id && (
            <MdctCodificationPanel
              positionCode={form.position_code}
              revisionCode={form.revision_code}
              dieNumber={dies.find(d => d.id === form.die_id)?.die_number}
            />
          )}
        </section>

        {/* Material */}
        <section>
          <h2 className="text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase tracking-wide mb-2">Material y recubrimiento</h2>

          {/* V599+V600 Director 2026-05-30: Recomendaciones según material estampado del troquel */}
          {stampedMaterialFamily && (
            <div className="mb-3 rounded-md border border-paver-gold/40 bg-paver-gold/5 dark:bg-paver-gold/10 p-3">
              <div className="text-xs text-gray-700 dark:text-gray-200 mb-1">
                Troquel diseñado para estampar: <strong>{stampedMaterialName || stampedMaterialFamily}</strong>
                <span className="text-gray-500 dark:text-gray-400"> (familia {stampedMaterialFamily})</span>
              </div>
              {recommendations.length > 0 ? (
                <div className="text-xs text-gray-600 dark:text-gray-300">
                  <strong>Combinaciones recomendadas:</strong>
                  <ul className="mt-1 space-y-0.5 ml-4 list-disc">
                    {recommendations.slice(0, 5).map((r, i) => (
                      <li key={i}>
                        <span className="font-mono">{r.recommended_steel_grade}</span>
                        {r.recommended_coating && (
                          <> + <span className="font-mono">{r.recommended_coating}</span></>
                        )}
                        {!r.recommended_coating && <em className="text-gray-500 dark:text-gray-400"> (sin recubrimiento)</em>}
                        <span className="text-gray-500 dark:text-gray-400"> · {r.component_operation} · prioridad {r.priority_rank}</span>
                      </li>
                    ))}
                  </ul>
                </div>
              ) : (
                <div className="text-xs text-gray-500 dark:text-gray-400 italic">
                  Sin recomendaciones registradas para esta familia. Director valida combinación manual.
                </div>
              )}
            </div>
          )}
          {form.die_id && !stampedMaterialFamily && (
            <div className="mb-3 rounded-md border border-amber-400/40 bg-amber-50 dark:bg-amber-900/20 p-3 text-xs text-amber-800 dark:text-amber-200">
              ⚠ Este troquel <strong>no tiene material a estampar declarado</strong>. Editar troquel para activar recomendaciones automáticas de material+coating compatibles.
            </div>
          )}

          <div className="grid grid-cols-1 md:grid-cols-2 gap-3">
            <label className="block">
              <span className="text-xs text-gray-600">Material *</span>
              {materials.length === 0 ? (
                <div className="mt-1">
                  <EmptyDropdownNotice
                    entity="materiales"
                    masterPath="/master-data"
                    hint="Añade materiales en Master Data > Materiales antes de crear componentes"
                  />
                </div>
              ) : (
                <select required value={form.material_id} onChange={e => setForm(f => ({ ...f, material_id: e.target.value }))}
                  className="mt-1 block w-full border rounded-md text-sm py-1.5 px-2 border-gray-300">
                  <option value="">— selecciona —</option>
                  {materials.map(m => <option key={m.id} value={m.id}>{m.name}</option>)}
                </select>
              )}
            </label>
            <label className="block">
              <span className="text-xs text-gray-600">Recubrimiento (opcional)</span>
              <select value={form.coating_id} onChange={e => setForm(f => ({ ...f, coating_id: e.target.value }))}
                className="mt-1 block w-full border rounded-md text-sm py-1.5 px-2 border-gray-300">
                <option value="">— sin recubrimiento —</option>
                {coatings.map(c => <option key={c.id} value={c.id}>{c.name}</option>)}
              </select>
            </label>
          </div>

          {/* Feedback compatibilidad si hay material + coating seleccionados */}
          {form.material_id && stampedMaterialFamily && (() => {
            const match = matchesRecommendation()
            if (match) {
              return (
                <div className="mt-2 text-xs text-emerald-700 dark:text-emerald-300">
                  ✓ Combinación coincide con recomendación experta (prioridad {match.priority_rank}). {match.rationale}
                </div>
              )
            }
            if (recommendations.length > 0) {
              return (
                <div className="mt-2 text-xs text-amber-700 dark:text-amber-300">
                  ⚠ Combinación seleccionada no coincide con recomendaciones para <strong>{stampedMaterialFamily}</strong>. Verifica con Director antes de proceder.
                </div>
              )
            }
            return null
          })()}
        </section>

        {/* Dimensiones */}
        <section>
          <h2 className="text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase tracking-wide mb-2">Dimensiones (opcional)</h2>
          <div className="grid grid-cols-1 md:grid-cols-3 gap-3">
            <label className="block">
              <span className="text-xs text-gray-600">Longitud nominal (mm)</span>
              <input type="number" step="0.01" value={form.nominal_length_mm} onChange={e => setForm(f => ({ ...f, nominal_length_mm: e.target.value }))}
                className="mt-1 block w-full border rounded-md text-sm py-1.5 px-2 border-gray-300" />
            </label>
            <label className="block">
              <span className="text-xs text-gray-600">Longitud mín. segura (mm)</span>
              <input type="number" step="0.01" value={form.minimum_safe_length_mm} onChange={e => setForm(f => ({ ...f, minimum_safe_length_mm: e.target.value }))}
                className="mt-1 block w-full border rounded-md text-sm py-1.5 px-2 border-gray-300" />
            </label>
            <label className="block">
              <span className="text-xs text-gray-600">Máx. ciclos rectificado</span>
              <input type="number" min="0" value={form.max_regrind_cycles} onChange={e => setForm(f => ({ ...f, max_regrind_cycles: e.target.value }))}
                className="mt-1 block w-full border rounded-md text-sm py-1.5 px-2 border-gray-300" />
            </label>
          </div>
        </section>

        {/* Comercial */}
        <section>
          <h2 className="text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase tracking-wide mb-2">Comercial y stock</h2>
          <div className="grid grid-cols-1 md:grid-cols-2 gap-3">
            <label className="block">
              <span className="text-xs text-gray-600">Proveedor</span>
              <select value={form.supplier_id} onChange={e => setForm(f => ({ ...f, supplier_id: e.target.value }))}
                className="mt-1 block w-full border rounded-md text-sm py-1.5 px-2 border-gray-300">
                <option value="">— ninguno —</option>
                {suppliers.map(s => <option key={s.id} value={s.id}>{s.name}</option>)}
              </select>
            </label>
            <label className="block">
              <span className="text-xs text-gray-600">Ref. proveedor</span>
              <input value={form.supplier_ref} onChange={e => setForm(f => ({ ...f, supplier_ref: e.target.value }))}
                className="mt-1 block w-full border rounded-md text-sm py-1.5 px-2 border-gray-300" />
            </label>
            <label className="block">
              <span className="text-xs text-gray-600">Coste unitario (€)</span>
              <input type="number" step="0.01" min="0" value={form.unit_cost_eur} onChange={e => setForm(f => ({ ...f, unit_cost_eur: e.target.value }))}
                className="mt-1 block w-full border rounded-md text-sm py-1.5 px-2 border-gray-300" />
            </label>
            <div className="grid grid-cols-2 gap-2">
              <label className="block">
                <span className="text-xs text-gray-600">Stock mínimo</span>
                <input type="number" min="0" value={form.min_stock_level} onChange={e => setForm(f => ({ ...f, min_stock_level: e.target.value }))}
                  className="mt-1 block w-full border rounded-md text-sm py-1.5 px-2 border-gray-300" />
              </label>
              <label className="block">
                <span className="text-xs text-gray-600">Lote reposición</span>
                <input type="number" min="0" value={form.reorder_quantity} onChange={e => setForm(f => ({ ...f, reorder_quantity: e.target.value }))}
                  className="mt-1 block w-full border rounded-md text-sm py-1.5 px-2 border-gray-300" />
              </label>
            </div>
          </div>
        </section>

        {error && <div className="bg-red-50 border-l-4 border-red-500 p-3 text-sm text-red-700">{error}</div>}

        <div className="flex justify-end gap-2 pt-2 border-t">
          <button onClick={() => navigate(initialDieId ? `/dies/${initialDieId}` : '/components')}
            className="inline-flex items-center gap-1 px-3 py-2 text-sm text-gray-600 hover:text-gray-900">
            <X className="w-4 h-4" /> Cancelar
          </button>
          <button onClick={handleSubmit} disabled={!isValid || submitting}
            className="inline-flex items-center gap-2 px-4 py-2 bg-paver-gold hover:bg-paver-gold/90 text-white rounded-md text-sm font-semibold disabled:opacity-50">
            {submitting ? 'Creando…' : <><Plus className="w-4 h-4" /> Crear componente</>}
          </button>
        </div>
      </div>
    </div>
  )
}
