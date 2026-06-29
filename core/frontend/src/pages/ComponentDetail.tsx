/**
 * ComponentDetail - PaverBD
 * Detalle completo de definición de componente (engineering.die_components).
 * Muestra TODOS los campos organizados por secciones:
 *   - Identidad + Smart-Code
 *   - Clasificación MDCT auto (V476/V477)
 *   - Recambio (V478d)
 *   - Texto VISI raw (V480)
 *   - FK a maestros
 *   - Geometría / dimensiones
 *   - Especificaciones técnicas
 *   - Comercial / stock
 *   - Imagen
 *   - Auditoría
 */
import { useEffect, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useParams, Link, useNavigate } from 'react-router-dom'
import {
  Package, Tag, Wrench, Image as ImageIcon, FileText, Layers, Ruler,
  Shield, Euro, Clock, Hash, ArrowLeft, XCircle, AlertTriangle, Edit, Save, X,
  CheckSquare, GitMerge, Trash2,
} from 'lucide-react'
import { components } from '../services/api'
import { Card } from '../components/ui'
import EntityLink from '../components/ui/EntityLink'
import { EntityImageHero } from '../components/ui/EntityImageHero'
import { MdctCodificationPanel } from '../components/ui/MdctCodificationPanel'
import ComponentAttachmentsPanel from '../components/ComponentAttachmentsPanel'
import { EmptyDropdownNotice } from '../components/ui/EmptyDropdownNotice'
import clsx from 'clsx'

interface Row { label: string; value: unknown; mono?: boolean; badge?: 'green' | 'red' | 'yellow' | 'gray' | 'blue' }

function Section({ title, icon, children }: { title: string; icon: React.ReactNode; children: React.ReactNode }) {
  return (
    <Card>
      <div className="p-5">
        <h3 className="text-sm font-semibold text-gray-700 mb-3 flex items-center gap-2">
          {icon}{title}
        </h3>
        <div className="space-y-1">{children}</div>
      </div>
    </Card>
  )
}

function InfoRow({ label, value, mono, badge }: Row) {
  const display = value === null || value === undefined || value === '' ? '—' : String(value)
  const badgeClass = badge ? clsx(
    'inline-block px-2 py-0.5 rounded text-xs font-medium',
    badge === 'green' && 'bg-green-100 text-green-700',
    badge === 'red' && 'bg-red-100 text-red-700',
    badge === 'yellow' && 'bg-yellow-100 text-yellow-700',
    badge === 'blue' && 'bg-blue-100 text-blue-700',
    badge === 'gray' && 'bg-gray-100 text-gray-600',
  ) : ''
  return (
    <div className="flex justify-between items-center py-1.5 border-b border-gray-100 last:border-b-0">
      <span className="text-xs text-gray-600 dark:text-gray-300 flex-shrink-0">{label}</span>
      <span className={clsx('text-sm text-right ml-2 break-all', mono && 'font-mono', badge && badgeClass)}>
        {display}
      </span>
    </div>
  )
}

function fmtBool(v: unknown): { label: string; badge: Row['badge'] } {
  if (v === null || v === undefined) return { label: 'NULL', badge: 'gray' }
  return v ? { label: 'Sí', badge: 'green' } : { label: 'No', badge: 'red' }
}

function fmtDate(v: unknown): string {
  if (!v || typeof v !== 'string') return '—'
  try { return new Date(v).toLocaleString('es-ES') } catch { return v }
}

// CMP-EDIT #107 — Director 2026-05-29: gap "no se pueden editar componentes" cerrado.
// 2026-05-31: CATEGORIES legacy eliminado. Modal edit usa master.mdct_component_types (V606).
// component_category sigue en BD como legacy (backwards-compat) pero NO se elige manualmente.

interface MdctComponentType {
  id: number
  code: string
  name_es: string
  manual_section: string
  mdct_range_id: number
  layer: 'INFERIOR' | 'INTERMEDIA' | 'SUPERIOR'
  sub_category: string
  default_material: string | null
  default_hardness: string | null
}

interface EditForm {
  mdct_component_type_id: string
  material_id: string
  coating_id: string
  nominal_length_mm: string
  minimum_safe_length_mm: string
  max_regrind_cycles: string
  supplier_id: string
  supplier_ref: string
  unit_cost_eur: string
  min_stock_level: string
  reorder_quantity: string
  estimated_fab_minutes: string
  lot_id: string
}

function emptyEditForm(): EditForm {
  return {
    mdct_component_type_id: '', material_id: '', coating_id: '',
    nominal_length_mm: '', minimum_safe_length_mm: '', max_regrind_cycles: '',
    supplier_id: '', supplier_ref: '',
    unit_cost_eur: '', min_stock_level: '', reorder_quantity: '',
    estimated_fab_minutes: '', lot_id: '',
  }
}

// Mapeo MDCT v6.4 type code → component_category legacy (backwards-compat BD)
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

export default function ComponentDetail() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const { id } = useParams<{ id: string }>()
  const [comp, setComp] = useState<any>(null)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [editing, setEditing] = useState(false)
  const [editForm, setEditForm] = useState<EditForm>(emptyEditForm())
  const [saving, setSaving] = useState(false)
  const [materials, setMaterials] = useState<Array<{id: string; name: string}>>([])
  const [coatings, setCoatings] = useState<Array<{id: string; name: string}>>([])
  const [suppliers, setSuppliers] = useState<Array<{id: string; name: string}>>([])
  const [mdctTypes, setMdctTypes] = useState<MdctComponentType[]>([])
  const [lots, setLots] = useState<Array<{id: string; name: string; lot_code?: string; lot_number?: string}>>([])
  const [showDeactivateModal, setShowDeactivateModal] = useState(false)
  const [deactivateReason, setDeactivateReason] = useState('')
  const [deactivating, setDeactivating] = useState(false)
  const [deactivateError, setDeactivateError] = useState<string | null>(null)

  // Lazy panels: CSR links + Interchangeability groups
  const [csrLinks, setCsrLinks] = useState<any[]>([])
  const [csrLoading, setCsrLoading] = useState(false)
  const [csrError, setCsrError] = useState<string | null>(null)
  const [interchangeGroups, setInterchangeGroups] = useState<any[]>([])
  const [interchangeLoading, setInterchangeLoading] = useState(false)
  const [interchangeError, setInterchangeError] = useState<string | null>(null)

  const reload = () => {
    if (!id) return
    setLoading(true)
    components.get(id)
      .then((response) => {
        setComp(response.data ? { ...response.data, _etag: response.etag } : response)
      })
      .catch((e: any) => setError(e?.response?.data?.detail || e?.message || 'Error'))
      .finally(() => setLoading(false))
  }

  useEffect(() => {
    if (!id) return
    let cancelled = false
    setLoading(true)
    components.get(id)
      .then(response => {
        if (!cancelled) setComp(response.data ? { ...response.data, _etag: response.etag } : response)
      })
      .catch((e: any) => { if (!cancelled) setError(e?.response?.data?.detail || e?.message || 'Error') })
      .finally(() => { if (!cancelled) setLoading(false) })
    return () => { cancelled = true }
  }, [id])

  // Carga catálogos cuando se abre el modal
  useEffect(() => {
    if (!editing || !comp) return
    import('../services/api').then(({ default: api }) => {
      Promise.all([
        api.get('/masters/materials').then(r => r.data),
        api.get('/masters/coatings').then(r => r.data),
        api.get('/masters/suppliers').then(r => r.data),
        api.get('/components/mdct/types').then(r => r.data),
        api.get('/raw-materials/lots').then(r => r.data).catch(() => []),
      ]).then(([mats, coat, sup, mt, lots_data]) => {
        const norm = (d: any) => Array.isArray(d) ? d : (d?.items ?? [])
        setMaterials(norm(mats))
        setCoatings(norm(coat))
        setSuppliers(norm(sup))
        setMdctTypes(norm(mt))
        setLots(norm(lots_data))
      }).catch(() => { /* silent */ })
    })
    setEditForm({
      mdct_component_type_id: comp.mdct_component_type_id != null ? String(comp.mdct_component_type_id) : '',
      material_id: comp.material_id || '',
      coating_id: comp.coating_id || '',
      nominal_length_mm: comp.nominal_length_mm != null ? String(comp.nominal_length_mm) : '',
      minimum_safe_length_mm: comp.minimum_safe_length_mm != null ? String(comp.minimum_safe_length_mm) : '',
      max_regrind_cycles: comp.max_regrind_cycles != null ? String(comp.max_regrind_cycles) : '',
      supplier_id: comp.supplier_id || '',
      supplier_ref: comp.supplier_ref || '',
      unit_cost_eur: comp.unit_cost_eur != null ? String(comp.unit_cost_eur) : '',
      min_stock_level: comp.min_stock_level != null ? String(comp.min_stock_level) : '',
      reorder_quantity: comp.reorder_quantity != null ? String(comp.reorder_quantity) : '',
      estimated_fab_minutes: comp.estimated_fab_minutes != null ? String(comp.estimated_fab_minutes) : '',
      lot_id: comp.lot_id || '',
    })
  }, [editing, comp])

  // Lazy fetch CSR links cuando el componente principal ya está cargado
  useEffect(() => {
    if (!id || !comp) return
    let cancelled = false
    setCsrLoading(true)
    setCsrError(null)
    import('../services/api').then(({ default: api }) =>
      api.get(`/components/${id}/csr-links`).then(r => {
        if (!cancelled) setCsrLinks(r.data?.items ?? [])
      }).catch((e: any) => {
        if (!cancelled) setCsrError(e?.response?.data?.detail || e?.message || 'Error cargando CSR')
      }).finally(() => { if (!cancelled) setCsrLoading(false) })
    )
    return () => { cancelled = true }
  }, [id, comp])

  // Lazy fetch interchangeability groups cuando el componente principal ya está cargado
  useEffect(() => {
    if (!id || !comp) return
    let cancelled = false
    setInterchangeLoading(true)
    setInterchangeError(null)
    import('../services/api').then(({ default: api }) =>
      api.get(`/components/${id}/interchangeability-groups`).then(r => {
        if (!cancelled) setInterchangeGroups(r.data?.items ?? [])
      }).catch((e: any) => {
        if (!cancelled) setInterchangeError(e?.response?.data?.detail || e?.message || 'Error cargando grupos')
      }).finally(() => { if (!cancelled) setInterchangeLoading(false) })
    )
    return () => { cancelled = true }
  }, [id, comp])

  const handleSave = async () => {
    if (!id) return
    setSaving(true)
    setError(null)
    try {
      const payload: Record<string, unknown> = {}
      const f = editForm
      if (f.mdct_component_type_id) {
        const t = mdctTypes.find(x => String(x.id) === f.mdct_component_type_id)
        payload.mdct_component_type_id = parseInt(f.mdct_component_type_id, 10)
        if (t) payload.component_category = deriveLegacyCategory(t.code)
      }
      if (f.material_id) payload.material_id = f.material_id
      if (f.coating_id) payload.coating_id = f.coating_id
      if (f.supplier_id) payload.supplier_id = f.supplier_id
      if (f.supplier_ref.trim()) payload.supplier_ref = f.supplier_ref.trim()
      if (f.nominal_length_mm) payload.nominal_length_mm = parseFloat(f.nominal_length_mm)
      if (f.minimum_safe_length_mm) payload.minimum_safe_length_mm = parseFloat(f.minimum_safe_length_mm)
      if (f.max_regrind_cycles) payload.max_regrind_cycles = parseInt(f.max_regrind_cycles, 10)
      if (f.unit_cost_eur) payload.unit_cost_eur = parseFloat(f.unit_cost_eur)
      if (f.min_stock_level) payload.min_stock_level = parseInt(f.min_stock_level, 10)
      if (f.reorder_quantity) payload.reorder_quantity = parseInt(f.reorder_quantity, 10)
      if (f.estimated_fab_minutes) payload.estimated_fab_minutes = parseFloat(f.estimated_fab_minutes)
      if (f.lot_id) payload.lot_id = f.lot_id

      const etag = (comp as any)?._etag
      const result = await components.update(id, payload, etag)
      setEditing(false)
      // Update comp with new etag from result
      setComp({ ...comp, _etag: result.etag })
      reload()
    } catch (e: any) {
      // Handle 409 Conflict responses from concurrent edits
      if (e.response?.status === 409) {
        setError('Componente fue modificado por otro usuario. Recarga la página y reintenta.')
      } else {
        setError(e?.response?.data?.detail || e?.message || 'Error al guardar')
      }
    } finally {
      setSaving(false)
    }
  }

  const handleDeactivate = async () => {
    if (!id || !deactivateReason.trim()) return
    setDeactivating(true)
    setDeactivateError(null)
    try {
      await components.delete(id, {
        reason: deactivateReason.trim()
      })
      setShowDeactivateModal(false)
      // Mostrar toastr exitoso y redirigir
      setTimeout(() => {
        navigate('/components')
      }, 1500)
    } catch (e: any) {
      const errMsg = e?.response?.data?.detail || e?.message || 'Error al desactivar'
      // Manejo de error TR_spi_block_deactivate_mounted
      if (errMsg.includes('TR_spi_block_deactivate_mounted') || errMsg.includes('mounted')) {
        setDeactivateError(t('components.deactivateError.mounted') || 'No se puede desactivar: hay componentes instalados. Retire las piezas primero.')
      } else {
        setDeactivateError(errMsg)
      }
    } finally {
      setDeactivating(false)
    }
  }

  if (loading) return <div className="p-6 text-gray-600 dark:text-gray-300">Cargando…</div>
  if (error) return <div className="p-6"><div className="bg-red-50 border-l-4 border-red-500 p-4 text-red-700">{error}</div></div>
  if (!comp) return <div className="p-6 text-gray-600 dark:text-gray-300">No encontrado</div>

  const sparePart = fmtBool(comp.is_spare_part)
  const sparePartMdct = fmtBool(comp.is_spare_part_mdct)
  const sparePartEff = fmtBool(comp.is_spare_part_effective)
  const driftFlag = fmtBool(comp.mdct_drift_flag)

  return (
    <div className="container mx-auto p-6 max-w-7xl space-y-4">
      {/* Header */}
      <div className="flex items-start justify-between gap-4">
        <div className="flex items-start gap-3">
          <Link to="/components" className="text-gray-600 dark:text-gray-300 hover:text-gray-700 mt-1.5">
            <ArrowLeft className="w-5 h-5" />
          </Link>
          {/* Foto componente parte superior izquierda — experto ergonomía visual 2026-05-29 */}
          {comp.id && (
            <div className="w-24 h-24 md:w-32 md:h-32 flex-shrink-0">
              <EntityImageHero entityType="componente" entityId={String(comp.id)} alt={`Foto componente ${comp.position_code}`} heightClass="h-full" />
            </div>
          )}
          <div className="space-y-2">
            {/* Smart-code MDCT 4.3.35 (POS-DescCamel-REV-NºTroquel) — Director constitucional 2026-05-25 */}
            <h1 className="text-2xl font-bold font-mono text-paver-gold leading-tight">
              {comp.smart_code_canonical || `${comp.position_code}-${comp.revision_code || '//'}-${comp.die_number_cache || ''}`}
            </h1>
            <div className="text-sm text-gray-600 dark:text-gray-300 flex items-center gap-2 flex-wrap">
              <span className="font-mono">{comp.position_code}<span className="text-gray-500 dark:text-gray-400">-</span>{comp.revision_code}</span>
              <span>·</span>
              <span>Troquel <EntityLink type="die" id={comp.die_id} label={comp.die_number || ''} /></span>
              {comp.smart_code_base && comp.smart_code_base !== comp.smart_code_canonical && (
                <>
                  <span>·</span>
                  <span className="font-mono text-gray-500 dark:text-gray-400">base: {comp.smart_code_base}</span>
                </>
              )}
            </div>

            {/* Badges row */}
            <div className="flex items-center gap-2 flex-wrap">
              {/* Tipo MDCT v6.4 — Director 2026-05-31 (badge principal) */}
              <span className="inline-flex items-center px-2.5 py-1 rounded-md bg-paver-gold/20 text-paver-gold-dark dark:text-paver-gold text-xs font-semibold border border-paver-gold/40">
                <Tag className="w-3 h-3 mr-1" />
                {comp.mdct_component_type_name_es || comp.component_category || 'sin tipo MDCT'}
              </span>

              {/* MDCT layer + subcategory */}
              {comp.mdct_layer && comp.mdct_layer !== 'UNKNOWN' ? (
                <span className={clsx(
                  'inline-flex items-center px-2.5 py-1 rounded-md text-xs font-medium',
                  comp.mdct_layer === 'INFERIOR' && 'bg-amber-100 text-amber-800',
                  comp.mdct_layer === 'INTERMEDIA' && 'bg-purple-100 text-purple-800',
                  comp.mdct_layer === 'SUPERIOR' && 'bg-sky-100 text-sky-800',
                )}>
                  <Layers className="w-3 h-3 mr-1" />
                  {comp.mdct_layer} · {comp.mdct_subcategory}
                </span>
              ) : (
                <span className="inline-flex items-center px-2.5 py-1 rounded-md bg-gray-200 text-gray-600 dark:text-gray-300 text-xs font-medium">
                  <AlertTriangle className="w-3 h-3 mr-1" />
                  MDCT UNKNOWN
                </span>
              )}

              {/* Wear class */}
              {comp.wear_class && (
                <span className={clsx(
                  'inline-flex items-center px-2.5 py-1 rounded-md text-xs font-mono font-bold',
                  comp.wear_class === 'A' && 'bg-red-100 text-red-700',
                  comp.wear_class === 'B' && 'bg-orange-100 text-orange-700',
                  comp.wear_class === 'C' && 'bg-emerald-100 text-emerald-700',
                )}>
                  Wear {comp.wear_class}
                </span>
              )}

              {/* RECAMBIO */}
              {comp.is_spare_part_effective === true && (
                <span className="inline-flex items-center px-2.5 py-1 rounded-md bg-green-600 text-white text-xs font-semibold uppercase tracking-wide">
                  <Wrench className="w-3 h-3 mr-1" />
                  Recambio
                </span>
              )}
              {comp.is_spare_part_effective === false && (
                <span className="inline-flex items-center px-2.5 py-1 rounded-md bg-gray-100 text-gray-600 dark:text-gray-300 text-xs font-medium">
                  <XCircle className="w-3 h-3 mr-1" />
                  No recambio
                </span>
              )}

              {/* Override manual indicator */}
              {comp.is_spare_part !== null && comp.is_spare_part !== undefined && (
                <span className="inline-flex items-center px-2 py-0.5 rounded bg-blue-50 text-blue-700 text-[10px] font-medium uppercase">
                  override manual
                </span>
              )}

              {/* Drift flag */}
              {comp.mdct_drift_flag === true && (
                <span className="inline-flex items-center px-2.5 py-1 rounded-md bg-yellow-100 text-yellow-800 text-xs font-medium" title="Categoría legacy no coincide con MDCT 4.3.1">
                  <AlertTriangle className="w-3 h-3 mr-1" />
                  Drift codificación
                </span>
              )}

              {/* Active/inactive */}
              {!comp.is_active && (
                <span className="inline-flex items-center px-2.5 py-1 rounded-md bg-red-600 text-white text-xs font-semibold">
                  INACTIVO
                </span>
              )}
            </div>

            {/* Codificación Manual MDCT v6.4 (Director 2026-05-31) */}
            <MdctCodificationPanel
              positionCode={comp.position_code}
              revisionCode={comp.revision_code}
              dieNumber={comp.die_number || comp.die_number_cache}
              smartCodeCanonical={comp.smart_code_canonical}
              smartCodeBase={comp.smart_code_base}
              mdctLayer={comp.mdct_layer}
              mdctSubcategory={comp.mdct_subcategory}
              lotId={comp.lot_id}
            />

            {/* Documentación técnica IATF §8.3.5.2 — plano + VISI + STEP (Director 2026-05-31) */}
            {comp.id && (
              <ComponentAttachmentsPanel componentId={String(comp.id)} />
            )}
          </div>
        </div>

        {/* Botones Editar + Desactivar — CMP-EDIT #107 + Deactivate */}
        <div className="flex items-center gap-2">
          <button
            onClick={() => setEditing(true)}
            className="inline-flex items-center gap-2 px-3 py-2 bg-paver-gold hover:bg-paver-gold/90 text-white rounded-md text-sm font-semibold transition-colors"
          >
            <Edit className="w-4 h-4" /> Editar
          </button>
          {comp.is_active && (
            <button
              onClick={() => setShowDeactivateModal(true)}
              className="inline-flex items-center gap-2 px-3 py-2 bg-red-600 hover:bg-red-700 text-white rounded-md text-sm font-semibold transition-colors"
            >
              <Trash2 className="w-4 h-4" /> {t('components.deactivate') || 'Desactivar'}
            </button>
          )}
        </div>
      </div>

      {/* Modal de edición — agrupado en 3 secciones por experto ergonomía visual */}
      {editing && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4">
          <div className="fixed inset-0 bg-black/50" onClick={() => !saving && setEditing(false)} />
          <div className="relative bg-white rounded-lg shadow-2xl max-w-3xl w-full max-h-[90vh] overflow-y-auto">
            <div className="sticky top-0 bg-white border-b border-gray-200 px-5 py-3 flex items-center justify-between">
              <h2 className="text-lg font-semibold">Editar componente <span className="font-mono text-paver-gold">{comp.position_code}</span></h2>
              <button onClick={() => setEditing(false)} disabled={saving} className="text-gray-500 dark:text-gray-400 hover:text-gray-700 disabled:opacity-50">
                <X className="w-5 h-5" />
              </button>
            </div>

            <div className="p-5 space-y-5">
              {/* 1. Identidad técnica */}
              <section>
                <h3 className="text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase tracking-wide mb-2 flex items-center gap-1"><Tag className="w-3 h-3" /> Identidad técnica</h3>
                <div className="grid grid-cols-1 md:grid-cols-2 gap-3">
                  <label className="block md:col-span-2">
                    <span className="text-xs text-gray-600 dark:text-gray-400">
                      Tipo de componente (Manual MDCT v6.4)
                    </span>
                    <select
                      value={editForm.mdct_component_type_id}
                      onChange={e => setEditForm(f => ({ ...f, mdct_component_type_id: e.target.value }))}
                      className="mt-1 block w-full border-gray-300 rounded-md text-sm py-1.5 px-2 border"
                    >
                      <option value="">— sin cambios —</option>
                      {(['INFERIOR', 'INTERMEDIA', 'SUPERIOR'] as const).map(layer => (
                        <optgroup key={layer} label={layer}>
                          {mdctTypes.filter(t => t.layer === layer).map(t => (
                            <option key={t.id} value={String(t.id)}>
                              {t.name_es} · §{t.manual_section}
                              {t.default_material ? ` · ${t.default_material}` : ''}
                            </option>
                          ))}
                        </optgroup>
                      ))}
                    </select>
                  </label>
                  <label className="block">
                    <span className="text-xs text-gray-600">Material</span>
                    {materials.length === 0 ? (
                      <EmptyDropdownNotice
                        entity="materiales"
                        masterPath="/master-data"
                        hint="Añade materiales en Master Data antes de editar"
                      />
                    ) : (
                      <select value={editForm.material_id} onChange={e => setEditForm(f => ({ ...f, material_id: e.target.value }))}
                        className="mt-1 block w-full border-gray-300 rounded-md text-sm py-1.5 px-2 border">
                        <option value="">— sin cambios —</option>
                        {materials.map(m => <option key={m.id} value={m.id}>{m.name}</option>)}
                      </select>
                    )}
                  </label>
                  <label className="block">
                    <span className="text-xs text-gray-600">Recubrimiento</span>
                    {coatings.length === 0 ? (
                      <EmptyDropdownNotice
                        entity="recubrimientos"
                        masterPath="/master-data"
                        hint="Añade recubrimientos en Master Data"
                      />
                    ) : (
                      <select value={editForm.coating_id} onChange={e => setEditForm(f => ({ ...f, coating_id: e.target.value }))}
                        className="mt-1 block w-full border-gray-300 rounded-md text-sm py-1.5 px-2 border">
                        <option value="">— sin cambios —</option>
                        {coatings.map(c => <option key={c.id} value={c.id}>{c.name}</option>)}
                      </select>
                    )}
                  </label>
                </div>
              </section>

              {/* 2. Dimensiones / desgaste */}
              <section>
                <h3 className="text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase tracking-wide mb-2 flex items-center gap-1"><Ruler className="w-3 h-3" /> Dimensiones y desgaste</h3>
                <div className="grid grid-cols-1 md:grid-cols-3 gap-3">
                  <label className="block">
                    <span className="text-xs text-gray-600">Longitud nominal (mm)</span>
                    <input type="number" step="0.01" value={editForm.nominal_length_mm} onChange={e => setEditForm(f => ({ ...f, nominal_length_mm: e.target.value }))}
                      className="mt-1 block w-full border-gray-300 rounded-md text-sm py-1.5 px-2 border" />
                  </label>
                  <label className="block">
                    <span className="text-xs text-gray-600">Longitud mín. segura (mm)</span>
                    <input type="number" step="0.01" value={editForm.minimum_safe_length_mm} onChange={e => setEditForm(f => ({ ...f, minimum_safe_length_mm: e.target.value }))}
                      className="mt-1 block w-full border-gray-300 rounded-md text-sm py-1.5 px-2 border" />
                  </label>
                  <label className="block">
                    <span className="text-xs text-gray-600">Máx. ciclos de rectificado</span>
                    <input type="number" min="0" value={editForm.max_regrind_cycles} onChange={e => setEditForm(f => ({ ...f, max_regrind_cycles: e.target.value }))}
                      className="mt-1 block w-full border-gray-300 rounded-md text-sm py-1.5 px-2 border" />
                  </label>
                </div>
              </section>

              {/* 3. Comercial / stock */}
              <section>
                <h3 className="text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase tracking-wide mb-2 flex items-center gap-1"><Euro className="w-3 h-3" /> Comercial y stock</h3>
                <div className="grid grid-cols-1 md:grid-cols-2 gap-3">
                  <label className="block">
                    <span className="text-xs text-gray-600">Proveedor</span>
                    {suppliers.length === 0 ? (
                      <EmptyDropdownNotice
                        entity="proveedores"
                        masterPath="/master-data"
                        hint="Añade proveedores en Master Data"
                      />
                    ) : (
                      <select value={editForm.supplier_id} onChange={e => setEditForm(f => ({ ...f, supplier_id: e.target.value }))}
                        className="mt-1 block w-full border-gray-300 rounded-md text-sm py-1.5 px-2 border">
                        <option value="">— sin cambios —</option>
                        {suppliers.map(s => <option key={s.id} value={s.id}>{s.name}</option>)}
                      </select>
                    )}
                  </label>
                  <label className="block">
                    <span className="text-xs text-gray-600">Ref. proveedor</span>
                    <input type="text" value={editForm.supplier_ref} onChange={e => setEditForm(f => ({ ...f, supplier_ref: e.target.value }))}
                      className="mt-1 block w-full border-gray-300 rounded-md text-sm py-1.5 px-2 border" />
                  </label>
                  <label className="block">
                    <span className="text-xs text-gray-600">Coste unitario (€)</span>
                    <input type="number" step="0.01" min="0" value={editForm.unit_cost_eur} onChange={e => setEditForm(f => ({ ...f, unit_cost_eur: e.target.value }))}
                      className="mt-1 block w-full border-gray-300 rounded-md text-sm py-1.5 px-2 border" />
                  </label>
                  <div className="grid grid-cols-2 gap-2">
                    <label className="block">
                      <span className="text-xs text-gray-600">Stock mínimo</span>
                      <input type="number" min="0" value={editForm.min_stock_level} onChange={e => setEditForm(f => ({ ...f, min_stock_level: e.target.value }))}
                        className="mt-1 block w-full border-gray-300 rounded-md text-sm py-1.5 px-2 border" />
                    </label>
                    <label className="block">
                      <span className="text-xs text-gray-600">Lote reposición</span>
                      <input type="number" min="0" value={editForm.reorder_quantity} onChange={e => setEditForm(f => ({ ...f, reorder_quantity: e.target.value }))}
                        className="mt-1 block w-full border-gray-300 rounded-md text-sm py-1.5 px-2 border" />
                    </label>
                  </div>
                  <label className="block">
                    <span className="text-xs text-gray-600">Tiempo fabricación estimado (min)</span>
                    <input type="number" step="0.01" min="0" value={editForm.estimated_fab_minutes} onChange={e => setEditForm(f => ({ ...f, estimated_fab_minutes: e.target.value }))}
                      className="mt-1 block w-full border-gray-300 rounded-md text-sm py-1.5 px-2 border" />
                  </label>
                  <label className="block md:col-span-2">
                    <span className="text-xs text-gray-600">Lote (IATF 3.2 - Trazabilidad)</span>
                    {lots.length === 0 ? (
                      <div className="mt-1 text-xs text-gray-500 italic">No hay lotes disponibles. Crear en Raw Materials primero.</div>
                    ) : (
                      <select value={editForm.lot_id} onChange={e => setEditForm(f => ({ ...f, lot_id: e.target.value }))}
                        className="mt-1 block w-full border-gray-300 rounded-md text-sm py-1.5 px-2 border">
                        <option value="">— sin lote —</option>
                        {lots.map(lot => (
                          <option key={lot.id} value={lot.id}>
                            {lot.lot_code || lot.lot_number || lot.name || lot.id}
                          </option>
                        ))}
                      </select>
                    )}
                  </label>
                </div>
              </section>

              {error && <div className="bg-red-50 border-l-4 border-red-500 p-3 text-sm text-red-700">{error}</div>}
            </div>

            <div className="sticky bottom-0 bg-white border-t border-gray-200 px-5 py-3 flex justify-end gap-2">
              <button onClick={() => setEditing(false)} disabled={saving} className="px-3 py-2 text-sm text-gray-600 hover:text-gray-900 disabled:opacity-50">
                Cancelar
              </button>
              <button onClick={handleSave} disabled={saving} className="inline-flex items-center gap-2 px-4 py-2 bg-paver-gold hover:bg-paver-gold/90 text-white rounded-md text-sm font-semibold disabled:opacity-60">
                <Save className="w-4 h-4" /> {saving ? 'Guardando…' : 'Guardar cambios'}
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Modal de desactivación */}
      {showDeactivateModal && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4">
          <div className="fixed inset-0 bg-black/50" onClick={() => !deactivating && setShowDeactivateModal(false)} />
          <div className="relative bg-white rounded-lg shadow-2xl max-w-md w-full">
            <div className="bg-red-50 border-b border-red-200 px-5 py-3 flex items-center gap-3">
              <AlertTriangle className="w-5 h-5 text-red-600" />
              <h2 className="text-lg font-semibold text-red-900">{t('components.deactivateTitle') || 'Desactivar Recambio'}</h2>
              <button onClick={() => setShowDeactivateModal(false)} disabled={deactivating} className="ml-auto text-red-600 hover:text-red-800 disabled:opacity-50">
                <X className="w-5 h-5" />
              </button>
            </div>

            <div className="p-5 space-y-4">
              <p className="text-sm text-gray-700">
                {t('components.deactivateWarning') || 'Desactivarás este componente. Si tiene instancias instaladas en troqueles, no se puede desactivar.'}
              </p>

              <label className="block">
                <span className="text-xs font-semibold text-gray-600 mb-1 block">
                  {t('components.deactivateReason') || 'Razón de desactivación'} <span className="text-red-600">*</span>
                </span>
                <textarea
                  value={deactivateReason}
                  onChange={e => setDeactivateReason(e.target.value)}
                  placeholder={t('components.deactivateReasonPlaceholder') || 'Ej: Obsoleto, reemplazado por otro modelo, fuera de stock...'}
                  className="w-full border border-gray-300 rounded-md text-sm py-2 px-3 focus:outline-none focus:ring-2 focus:ring-red-500 resize-none"
                  rows={3}
                  disabled={deactivating}
                />
              </label>

              {deactivateError && (
                <div className="bg-red-50 border border-red-200 rounded-md p-3 text-sm text-red-700">
                  {deactivateError}
                </div>
              )}
            </div>

            <div className="bg-gray-50 border-t border-gray-200 px-5 py-3 flex justify-end gap-2">
              <button
                onClick={() => setShowDeactivateModal(false)}
                disabled={deactivating}
                className="px-3 py-2 text-sm text-gray-600 hover:text-gray-900 disabled:opacity-50"
              >
                {t('common.cancel') || 'Cancelar'}
              </button>
              <button
                onClick={handleDeactivate}
                disabled={deactivating || !deactivateReason.trim()}
                className="inline-flex items-center gap-2 px-4 py-2 bg-red-600 hover:bg-red-700 text-white rounded-md text-sm font-semibold disabled:opacity-60 transition-colors"
              >
                <Trash2 className="w-4 h-4" />
                {deactivating ? (t('common.deactivating') || 'Desactivando...') : (t('components.deactivate') || 'Desactivar')}
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Imagen si existe */}
      {comp.component_image_path && (
        <Card>
          <div className="p-3">
            <img
              src={comp.component_image_path}
              alt={`Componente ${comp.position_code}`}
              className="max-w-md mx-auto rounded"
            />
          </div>
        </Card>
      )}

      {/* Grid de secciones */}
      <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">

        {/* 1. Identidad + Smart-Code */}
        <Section title="Identidad MDCT 4.3.35" icon={<Hash className="w-4 h-4" />}>
          <InfoRow label="ID" value={comp.id} mono />
          <InfoRow label="Posición" value={comp.position_code} mono />
          <InfoRow label="Revisión" value={comp.revision_code} mono />
          <InfoRow label="Smart Code Base" value={comp.smart_code_base} mono />
          <InfoRow label="Smart Code Canonical (MDCT 4.3.35)" value={comp.smart_code_canonical} mono />
          <InfoRow label="Util Nº (cache)" value={comp.die_number_cache} mono />
          <InfoRow label="Drawing Number" value={comp.drawing_number} mono />
        </Section>

        {/* 2. Clasificación MDCT */}
        <Section title="Clasificación MDCT 4.3.1 (auto)" icon={<Tag className="w-4 h-4" />}>
          <InfoRow label="Categoría legacy" value={comp.component_category} badge="blue" />
          <InfoRow label="Wear class" value={comp.wear_class} mono />
          <InfoRow label="MDCT layer" value={comp.mdct_layer} badge={comp.mdct_layer === 'UNKNOWN' ? 'yellow' : 'green'} />
          <InfoRow label="MDCT subcategory" value={comp.mdct_subcategory} />
          <InfoRow label="Drift flag" value={driftFlag.label} badge={driftFlag.badge} />
        </Section>

        {/* 3. Recambio */}
        <Section title="Recambio (V478)" icon={<Wrench className="w-4 h-4" />}>
          <InfoRow label="is_spare_part (override)" value={sparePart.label} badge={sparePart.badge} />
          <InfoRow label="is_spare_part_mdct (auto)" value={sparePartMdct.label} badge={sparePartMdct.badge} />
          <InfoRow label="is_spare_part_effective" value={sparePartEff.label} badge={sparePartEff.badge} />
        </Section>

        {/* 4. Descripción VISI */}
        <Section title="Descripción (Recanvis Field3)" icon={<FileText className="w-4 h-4" />}>
          <InfoRow label="VISI body name" value={comp.visi_body_name} />
          <InfoRow label="Description" value={comp.description} />
        </Section>

        {/* 5. Texto VISI raw V480 */}
        <Section title="Texto VISI raw (V480)" icon={<FileText className="w-4 h-4" />}>
          <InfoRow label="Material text" value={comp.material_text} mono />
          <InfoRow label="Coating text" value={comp.coating_text} mono />
          <InfoRow label="Medidas Brutas text" value={comp.medidas_brutas_text} mono />
        </Section>

        {/* 6. FK maestros */}
        <Section title="Normalizado (FK maestros)" icon={<Package className="w-4 h-4" />}>
          <InfoRow label="Material" value={comp.material_name ? `${comp.material_name} (${comp.material_code || '—'})` : null} />
          <InfoRow label="Coating" value={comp.coating_name} />
          <InfoRow label="Supplier" value={comp.supplier_name} />
          <InfoRow label="Supplier ref" value={comp.supplier_ref} mono />
          <InfoRow label="Normalized component id" value={comp.normalized_component_id} mono />
          {/* V609 ref interna Páver — Director 2026-05-31 */}
          {comp.paver_internal_code && (
            <InfoRow
              label="Ref interna Páver"
              value={comp.paver_internal_code}
              mono
              badge="blue"
            />
          )}
          {comp.normalized_internal_code && (
            <InfoRow
              label="Ref fabricante"
              value={comp.normalized_internal_code}
              mono
            />
          )}
        </Section>

        {/* 7. Calidad / Auditoría automotive (V613-V614, V616, V620) */}
        <Section title={t('components.audit.qualityAutomotive')} icon={<Shield className="w-4 h-4" />}>
          {comp.characteristic_class && (
            <InfoRow label={t('components.audit.characteristic')} value={comp.characteristic_class} badge={comp.characteristic_class === 'KPC' ? 'red' : 'gray'} mono />
          )}
          <InfoRow label={t('components.audit.nominalValue')} value={comp.nominal_value} mono />
          <InfoRow label={t('components.audit.toleranceUm')} value={
            comp.tolerance_plus_um != null && comp.tolerance_minus_um != null
              ? `+${comp.tolerance_plus_um} / -${comp.tolerance_minus_um}`
              : null
          } mono />
          <InfoRow label="Método tolerancia" value={comp.tolerance_method} mono />
          <InfoRow label={t('components.audit.gdtIso1101')} value={comp.gd_t_callout} mono />
          <InfoRow label={t('components.audit.surfaceFinishRa')} value={comp.surface_finish_ra_um != null ? `${comp.surface_finish_ra_um} μm` : null} mono />
          <InfoRow label={t('components.audit.safeLaunch')} value={comp.safe_launch_status} badge={comp.safe_launch_status === 'released' ? 'green' : comp.safe_launch_status ? 'yellow' : 'gray'} />
          <InfoRow label={t('components.audit.approvedBy')} value={comp.safe_launch_approved_at ? fmtDate(comp.safe_launch_approved_at) : null} />
          <InfoRow label="Safe launch hasta" value={comp.safe_launch_until_date ? fmtDate(comp.safe_launch_until_date) : null} />
          {comp.rpn_calculated != null && (
            <InfoRow
              label={t('components.audit.pfmeaRpn')}
              value={`${comp.rpn_calculated} (S=${comp.fmeca_severity ?? '—'} O=${comp.fmeca_occurrence ?? '—'} D=${comp.fmeca_detection ?? '—'})`}
              badge={comp.action_priority === 'H' ? 'red' : comp.action_priority === 'M' ? 'yellow' : 'gray'}
              mono
            />
          )}
          <InfoRow label="Action priority" value={comp.action_priority} badge={comp.action_priority === 'H' ? 'red' : comp.action_priority === 'M' ? 'yellow' : comp.action_priority ? 'gray' : undefined} mono />
          <InfoRow label="DFMEA row id" value={comp.dfmea_row_id} mono />
          <InfoRow label="PFMEA row id" value={comp.pfmea_row_id} mono />
          <InfoRow label={t('components.audit.mtbfStrokes')} value={comp.mtbf_strokes_nominal} mono />
          <InfoRow label={t('components.audit.mttrMinutes')} value={comp.mttr_minutes_nominal} mono />
          <InfoRow label="Reliability score target" value={comp.reliability_score_target} mono />
        </Section>

        {/* 8. Estrategia compras (V617) */}
        <Section title={t('components.kraljic.title')} icon={<Euro className="w-4 h-4" />}>
          <InfoRow label={t('components.kraljic.position')} value={comp.kraljic_position} badge={comp.kraljic_position === 'estrategico' ? 'red' : comp.kraljic_position === 'cuello_botella' ? 'yellow' : comp.kraljic_position ? 'gray' : undefined} />
          <InfoRow label={t('components.kraljic.dualSourced')} value={comp.is_dual_sourced != null ? (comp.is_dual_sourced ? 'Sí' : 'No') : null} badge={comp.is_dual_sourced ? 'green' : comp.kraljic_position === 'estrategico' ? 'red' : comp.is_dual_sourced != null ? 'gray' : undefined} />
          <InfoRow label={t('components.kraljic.supplyRisk')} value={comp.supply_risk_score != null ? `${comp.supply_risk_score}/100` : null} mono />
          <InfoRow label={t('components.kraljic.profitImpact')} value={comp.profit_impact_score != null ? `${comp.profit_impact_score}/100` : null} mono />
          <InfoRow label="Secondary supplier id" value={comp.secondary_supplier_id} mono />
          {comp.single_source_risk_flag && (
            <InfoRow label={t('components.kraljic.singleSourceRisk')} value={t('components.kraljic.attention')} badge="red" />
          )}
        </Section>

        {/* 9. Compliance UE (V622-V625) */}
        <Section title={t('components.compliance.title')} icon={<AlertTriangle className="w-4 h-4" />}>
          <InfoRow label={t('components.compliance.reachSvhc')} value={comp.reach_svhc_declared != null ? (comp.reach_svhc_declared ? 'Sí' : 'No') : null} badge={comp.reach_svhc_declared ? 'green' : comp.reach_svhc_declared != null ? 'yellow' : undefined} />
          <InfoRow label="REACH declarado en" value={comp.reach_declared_at ? fmtDate(comp.reach_declared_at) : null} />
          <InfoRow label={t('components.compliance.conflictMinerals')} value={comp.conflict_minerals_status} badge={comp.conflict_minerals_status === 'smelter_verified' ? 'green' : comp.conflict_minerals_status ? 'yellow' : undefined} />
          <InfoRow label="Última CMRT" value={comp.last_cmrt_update ? fmtDate(comp.last_cmrt_update) : null} />
          <InfoRow label={t('components.compliance.cbamApplicable')} value={comp.cbam_applicable != null ? (comp.cbam_applicable ? 'Sí' : 'No') : null} badge={comp.cbam_applicable ? 'yellow' : comp.cbam_applicable != null ? 'gray' : undefined} />
          {comp.cbam_embedded_carbon_kg != null && (
            <InfoRow label={t('components.compliance.embeddedCarbon')} value={comp.cbam_embedded_carbon_kg} mono />
          )}
          <InfoRow label="País origen CBAM" value={comp.cbam_country_origin} mono />
          <InfoRow label={t('components.compliance.countryOrigin')} value={comp.material_country_of_origin} mono />
        </Section>

        {/* 10. Sostenibilidad (V626-V630) */}
        <Section title={t('components.sustainability.title')} icon={<Layers className="w-4 h-4" />}>
          <InfoRow label={t('components.sustainability.pcfCradleToGate')} value={comp.pcf_carbon_kg_cradle_to_gate != null ? `${comp.pcf_carbon_kg_cradle_to_gate} kg CO₂eq` : null} mono />
          <InfoRow label={t('components.sustainability.pcfMethod')} value={comp.pcf_method} />
          <InfoRow label={t('components.sustainability.pcfDataSource')} value={comp.pcf_data_source} />
          <InfoRow label={t('components.sustainability.recycledContent')} value={comp.recycled_content_pct != null ? `${comp.recycled_content_pct}%` : null} mono />
          <InfoRow label={t('components.sustainability.recyclabilityEol')} value={comp.recyclability_pct_eol != null ? `${comp.recyclability_pct_eol}%` : null} mono />
        </Section>

        {/* 11. Customer Specific Requirements (IATF Annex B) */}
        <Section title={t('components.csr.title')} icon={<CheckSquare className="w-4 h-4" />}>
          {csrLoading && (
            <div className="flex items-center gap-2 py-2 text-xs text-gray-500">
              <div className="w-3 h-3 border-2 border-gray-300 border-t-paver-gold rounded-full animate-spin" />
              Cargando CSR…
            </div>
          )}
          {csrError && (
            <p className="text-xs text-red-600 py-1">{csrError}</p>
          )}
          {!csrLoading && !csrError && csrLinks.length === 0 && (
            <p className="text-xs text-gray-500 py-1 italic">{t('components.csr.empty')}</p>
          )}
          {!csrLoading && !csrError && csrLinks.length > 0 && (
            <div className="overflow-x-auto -mx-1">
              <table className="w-full text-xs">
                <thead>
                  <tr className="text-gray-500 border-b border-gray-100">
                    <th className="text-left py-1 px-1 font-medium">Cliente</th>
                    <th className="text-left py-1 px-1 font-medium">Código</th>
                    <th className="text-left py-1 px-1 font-medium">Título</th>
                    <th className="text-left py-1 px-1 font-medium">Severity</th>
                    <th className="text-left py-1 px-1 font-medium">Compliance</th>
                  </tr>
                </thead>
                <tbody>
                  {csrLinks.map((row: any, i: number) => {
                    const severityKeyMap: Record<string, string> = {
                      mandatory: t('components.csr.severityMandatory'),
                      strong: t('components.csr.severityStrong'),
                      recommended: t('components.csr.severityRecommended'),
                      optional: t('components.csr.severityOptional'),
                    }
                    const complianceKeyMap: Record<string, string> = {
                      compliant: t('components.csr.complianceCompliant'),
                      non_compliant: t('components.csr.complianceNonCompliant'),
                      pending_review: t('components.csr.compliancePending'),
                      exempt: t('components.csr.complianceExempt'),
                    }
                    const severityClass = clsx(
                      'inline-block px-1.5 py-0.5 rounded text-[10px] font-semibold',
                      row.severity === 'mandatory' && 'bg-red-100 text-red-700',
                      row.severity === 'strong' && 'bg-yellow-100 text-yellow-700',
                      row.severity === 'recommended' && 'bg-blue-100 text-blue-700',
                      row.severity === 'optional' && 'bg-gray-100 text-gray-600',
                    )
                    const complianceClass = clsx(
                      'inline-block px-1.5 py-0.5 rounded text-[10px] font-semibold',
                      row.compliance_status === 'compliant' && 'bg-green-100 text-green-700',
                      row.compliance_status === 'non_compliant' && 'bg-red-100 text-red-700',
                      row.compliance_status === 'pending_review' && 'bg-yellow-100 text-yellow-700',
                      row.compliance_status === 'exempt' && 'bg-gray-100 text-gray-600',
                    )
                    const isAlarm = row.severity === 'mandatory' && row.compliance_status === 'non_compliant'
                    return (
                      <tr key={i} className="border-b border-gray-50 last:border-b-0">
                        <td className="py-1 px-1 text-gray-700">{row.customer_name || '—'}</td>
                        <td className="py-1 px-1 font-mono text-gray-600">{row.requirement_code || '—'}</td>
                        <td className="py-1 px-1 text-gray-700 max-w-[120px] truncate" title={row.title}>{row.title || '—'}</td>
                        <td className="py-1 px-1"><span className={severityClass}>{severityKeyMap[row.severity] ?? row.severity ?? '—'}</span></td>
                        <td className="py-1 px-1">
                          <span className={complianceClass}>{complianceKeyMap[row.compliance_status] ?? row.compliance_status ?? '—'}</span>
                          {isAlarm && (
                            <span className="ml-1 inline-block px-1.5 py-0.5 rounded text-[10px] font-bold bg-red-600 text-white">
                              {t('components.csr.alarm')}
                            </span>
                          )}
                        </td>
                      </tr>
                    )
                  })}
                </tbody>
              </table>
            </div>
          )}
        </Section>

        {/* 12. Interchangeability Groups */}
        <Section title={t('components.interchange.title')} icon={<GitMerge className="w-4 h-4" />}>
          {interchangeLoading && (
            <div className="flex items-center gap-2 py-2 text-xs text-gray-500">
              <div className="w-3 h-3 border-2 border-gray-300 border-t-paver-gold rounded-full animate-spin" />
              Cargando grupos…
            </div>
          )}
          {interchangeError && (
            <p className="text-xs text-red-600 py-1">{interchangeError}</p>
          )}
          {!interchangeLoading && !interchangeError && interchangeGroups.length === 0 && (
            <p className="text-xs text-gray-500 py-1 italic">{t('components.interchange.empty')}</p>
          )}
          {!interchangeLoading && !interchangeError && interchangeGroups.length > 0 && (
            <div className="space-y-2 pt-1">
              {interchangeGroups.map((g: any, i: number) => {
                const score = g.compatibility_score ?? null
                const scoreBg = clsx(
                  'inline-block px-2 py-0.5 rounded text-xs font-bold',
                  score !== null && score >= 80 && 'bg-green-100 text-green-700',
                  score !== null && score >= 50 && score < 80 && 'bg-yellow-100 text-yellow-700',
                  score !== null && score < 50 && 'bg-red-100 text-red-700',
                  score === null && 'bg-gray-100 text-gray-500',
                )
                return (
                  <div key={i} className="flex items-center justify-between gap-2 py-1 border-b border-gray-100 last:border-b-0">
                    <div className="flex items-center gap-2 min-w-0">
                      <span className="inline-block px-1.5 py-0.5 rounded bg-blue-50 text-blue-700 text-[10px] font-mono font-semibold shrink-0">
                        {g.group_code || '—'}
                      </span>
                      <span className="text-xs text-gray-700 truncate" title={g.name_es}>{g.name_es || '—'}</span>
                    </div>
                    <div className="flex items-center gap-2 shrink-0">
                      <span className={scoreBg} title={t('components.interchange.compatibilityScore')}>
                        {score !== null ? `${score}/100` : '—'}
                      </span>
                      <Link
                        to={`/interchangeability/groups/${g.group_id}`}
                        className="text-[10px] text-paver-gold hover:underline whitespace-nowrap"
                      >
                        {t('components.interchange.viewGroup')}
                      </Link>
                    </div>
                  </div>
                )
              })}
            </div>
          )}
        </Section>

        {/* 15. Especificaciones técnicas */}
        <Section title="Especificaciones técnicas" icon={<Shield className="w-4 h-4" />}>
          <InfoRow label="Hardness spec (Tratamiento)" value={comp.hardness_spec} mono />
          <InfoRow label="Surface finish (Acabado)" value={comp.surface_finish_spec} mono />
        </Section>

        {/* 12. Geometría / Medidas Netas */}
        <Section title="Geometría (Medidas Netas)" icon={<Ruler className="w-4 h-4" />}>
          <InfoRow label="Bbox X (mm)" value={comp.bbox_x_mm} mono />
          <InfoRow label="Bbox Y (mm)" value={comp.bbox_y_mm} mono />
          <InfoRow label="Bbox Z (mm)" value={comp.bbox_z_mm} mono />
          <InfoRow label="Volume (mm³)" value={comp.volume_mm3} mono />
          <InfoRow label="Surface area (mm²)" value={comp.surface_area_mm2} mono />
          <InfoRow label="Cutting perimeter (mm)" value={comp.cutting_perimeter_mm} mono />
          <InfoRow label="Exterior perimeter (mm)" value={comp.exterior_perimeter_mm} mono />
          <InfoRow label="Tiempo fabricación estimado (min)" value={comp.effective_fab_minutes} mono />
          <InfoRow label="Origen tiempo fab." value={comp.fab_time_source} />
        </Section>

        {/* 13. Longitudes / Regrind */}
        <Section title="Longitudes / Regrind" icon={<Ruler className="w-4 h-4" />}>
          <InfoRow label="Nominal length (mm)" value={comp.nominal_length_mm} mono />
          <InfoRow label="Minimum safe length (mm)" value={comp.minimum_safe_length_mm} mono />
          <InfoRow label="Grinding allowance (mm)" value={comp.grinding_allowance_mm} mono />
          <InfoRow label="Max regrind cycles" value={comp.max_regrind_cycles} mono />
        </Section>

        {/* 14. Cantidad / Stock / Coste */}
        <Section title="Comercial / Stock" icon={<Euro className="w-4 h-4" />}>
          <InfoRow label="Cantidad" value={comp.quantity} mono />
          <InfoRow label="Unit cost (EUR)" value={comp.unit_cost_eur ? Number(comp.unit_cost_eur).toFixed(2) : null} mono />
          <InfoRow label="Min stock level" value={comp.min_stock_level} mono />
          <InfoRow label="Reorder quantity" value={comp.reorder_quantity} mono />
        </Section>

        {/* 15. Imagen / extracción */}
        <Section title="Imagen / Extracción" icon={<ImageIcon className="w-4 h-4" />}>
          <InfoRow label="Image path" value={comp.component_image_path} mono />
          <InfoRow label="Image extracted at" value={fmtDate(comp.image_extracted_at)} />
          <InfoRow label="Extraction method" value={comp.extraction_method} mono />
          <InfoRow label="Geometry source" value={comp.geometry_source} mono />
          <InfoRow label="Geometry updated at" value={fmtDate(comp.geometry_updated_at)} />
        </Section>

        {/* 16. Auditoría */}
        <Section title="Auditoría / Sistema" icon={<Clock className="w-4 h-4" />}>
          <InfoRow label="Is active" value={comp.is_active ? 'Sí' : 'No'} badge={comp.is_active ? 'green' : 'red'} />
          <InfoRow label="Created at" value={fmtDate(comp.created_at)} />
          <InfoRow label="Created by" value={comp.created_by} mono />
          <InfoRow label="Modified at" value={fmtDate(comp.modified_at)} />
          <InfoRow label="Modified by" value={comp.modified_by} mono />
          <InfoRow label="VISI last sync" value={fmtDate(comp.visi_last_sync_at)} />
          <InfoRow label="Company id" value={comp.company_id} mono />
          <InfoRow label="Die revision id" value={comp.die_revision_id} mono />
        </Section>

        {/* 17. System-versioning (temporal) */}
        <Section title="Temporal (system-versioning)" icon={<Layers className="w-4 h-4" />}>
          <InfoRow label="Sys start time" value={fmtDate(comp.SysStartTime)} />
          <InfoRow label="Sys end time" value={fmtDate(comp.SysEndTime)} />
        </Section>

      </div>
    </div>
  )
}
