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

const CATEGORIES = [
  'punch', 'die', 'spring', 'guide', 'ejector', 'cutting_edge',
  'lift_pin', 'ruler', 'centerer', 'holder', 'intermediate_plate',
  'stripper', 'other',
]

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
    component_category: 'punch',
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
  const [dies, setDies] = useState<Die[]>([])
  const [materials, setMaterials] = useState<Master[]>([])
  const [coatings, setCoatings] = useState<Master[]>([])
  const [suppliers, setSuppliers] = useState<Master[]>([])
  const [submitting, setSubmitting] = useState(false)
  const [error, setError] = useState<string | null>(null)

  useEffect(() => {
    const norm = (d: any): any[] => Array.isArray(d) ? d : (d?.items ?? [])
    Promise.all([
      api.get('/dies/').then(r => r.data),
      api.get('/masters/materials').then(r => r.data),
      api.get('/masters/coatings').then(r => r.data),
      api.get('/masters/suppliers').then(r => r.data),
    ]).then(([dl, ml, cl, sl]) => {
      setDies(norm(dl))
      setMaterials(norm(ml))
      setCoatings(norm(cl))
      setSuppliers(norm(sl))
    }).catch(() => { /* silent */ })
  }, [])

  const isValid =
    form.die_id &&
    form.position_code &&
    /^[A-Z0-9][0-9]{3}$/.test(form.position_code) &&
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
        position_code: form.position_code.toUpperCase(),
        revision_code: form.revision_code,
        component_category: form.component_category,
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
              <select required value={form.die_id} onChange={e => setForm(f => ({ ...f, die_id: e.target.value }))}
                className="mt-1 block w-full border rounded-md text-sm py-1.5 px-2 border-gray-300">
                <option value="">— selecciona —</option>
                {dies.map(d => <option key={d.id} value={d.id}>{d.die_number}</option>)}
              </select>
            </label>
            <label className="block">
              <span className="text-xs text-gray-600">Posición * (formato A001)</span>
              <input required value={form.position_code} onChange={e => setForm(f => ({ ...f, position_code: e.target.value.toUpperCase() }))}
                placeholder="A001" maxLength={4}
                className="mt-1 block w-full border rounded-md text-sm py-1.5 px-2 border-gray-300 font-mono uppercase" />
            </label>
            <label className="block">
              <span className="text-xs text-gray-600">Revisión * (00, 01, …)</span>
              <input required value={form.revision_code} onChange={e => setForm(f => ({ ...f, revision_code: e.target.value }))}
                placeholder="00" maxLength={2}
                className="mt-1 block w-full border rounded-md text-sm py-1.5 px-2 border-gray-300 font-mono" />
            </label>
            <label className="block">
              <span className="text-xs text-gray-600">Categoría *</span>
              <select required value={form.component_category} onChange={e => setForm(f => ({ ...f, component_category: e.target.value }))}
                className="mt-1 block w-full border rounded-md text-sm py-1.5 px-2 border-gray-300">
                {CATEGORIES.map(c => <option key={c} value={c}>{c}</option>)}
              </select>
            </label>
          </div>
        </section>

        {/* Material */}
        <section>
          <h2 className="text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase tracking-wide mb-2">Material y recubrimiento</h2>
          <div className="grid grid-cols-1 md:grid-cols-2 gap-3">
            <label className="block">
              <span className="text-xs text-gray-600">Material *</span>
              <select required value={form.material_id} onChange={e => setForm(f => ({ ...f, material_id: e.target.value }))}
                className="mt-1 block w-full border rounded-md text-sm py-1.5 px-2 border-gray-300">
                <option value="">— selecciona —</option>
                {materials.map(m => <option key={m.id} value={m.id}>{m.name}</option>)}
              </select>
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
