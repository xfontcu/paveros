import { useState, useEffect } from 'react'
import { useTranslation } from 'react-i18next'
import { useParams, useNavigate, Link } from 'react-router-dom'
import { ArrowLeft, Edit, Plus, Wrench, Package, ClipboardList, History, X, Save, Cog, ChevronDown, ChevronRight, Hammer, BarChart3, Calendar, User, Hash, Tag, Shield, GitBranch, Layers, Search, Trash2, Check, AlertTriangle, Link2, Image, Star } from 'lucide-react'
import { ProductThumb } from '../components/ProductThumb'
import { Button, Badge, Card } from '../components/ui'
import { GoToMaster } from '../components/ui/DropdownActions'
import CascadeTreeView from '../components/CascadeTreeView'
import ComponentImageGallery from '../components/ComponentImageGallery'
import StripStudyPanel from '../components/StripStudyPanel'
import DieAttachmentsPanel from '../components/DieAttachmentsPanel'
import EntityLink from '../components/ui/EntityLink'
import SectionErrorBoundary from '../components/ui/SectionErrorBoundary'
import Table, { type Column } from '../components/ui/Table'
import ComponentEditModal from '../components/ComponentEditModal'
import DeleteComponentDialog from '../components/DeleteComponentDialog'
import { useDie, useDieComponents, useDieWorkOrders, useDieLifecycle, useUpdateComponent, useDeleteComponent } from '../hooks/useApi'
import api, { engineeringWorkflowApi, dies as diesApi, masters, products as productsApi } from '../services/api'
import { useQueryClient } from '@tanstack/react-query'
import { DropdownWithAddButton } from '../components/ui/DropdownWithAddButton'
import { EmptyDropdownNotice } from '../components/ui/EmptyDropdownNotice'
import { EntityImageUpload, useEntityImageUploader } from '../components/ui/EntityImageUpload'
import { mastersApi, QUERY_KEYS } from '../api'
import { imagesApi } from '../services/api'

type Tab = 'general' | 'components' | 'bom' | 'orders' | 'history' | 'cascada' | 'strip_study' | 'attachments'
type Row = Record<string, unknown>
type Instance = {
  id: string
  barcode_id: string
  status: string
  current_length_mm: number | null
  regrind_count: number
  total_strokes: number
  installed_at: string | null
  manufacturing_batch: string | null
  serial_number: string | null
  installed_position: string | null
  smart_code_instance: string | null
  supplier_batch_number: string | null
  tuning_tolerance_mm: number | null
  certificate_number: string | null
  installed_by_name: string | null
}

/** Extrae items de respuesta páginada { items: [...] } o devuelve array directo */
function extractItems(data: unknown): Row[] {
  if (!data) return []
  if (Array.isArray(data)) return data as Row[]
  if (typeof data === 'object' && data !== null && 'items' in data) {
    return (data as { items: Row[] }).items || []
  }
  return []
}

const statusColors: Record<string, string> = {
  installed: 'bg-green-100 text-green-800',
  in_stock: 'bg-blue-100 text-blue-800',
  in_rework: 'bg-yellow-100 text-yellow-800',
  discarded: 'bg-red-100 text-red-800',
  quality_hold: 'bg-orange-100 text-orange-800',
}
const getStatusLabels = (t: any): Record<string, string> => ({
  installed: t('dieDetail.statusInstalled'),
  in_stock: t('dieDetail.statusInStock'),
  in_rework: t('dieDetail.statusInRework'),
  discarded: t('dieDetail.statusDiscarded'),
  quality_hold: t('dieDetail.statusQualityHold'),
})

function InstanceCard({ inst, isInstalled }: { inst: Instance; isInstalled: boolean }) {
  const { t } = useTranslation()
  const statusLabels = getStatusLabels(t)
  return (
    <div className={`rounded-lg border p-4 ${isInstalled ? 'border-green-300 bg-green-50/50' : 'border-gray-200 bg-gray-50/50'}`}>
      {/* Header */}
      <div className="flex items-center justify-between mb-3">
        <div className="flex items-center gap-2">
          <Link to={`/lot-sheet/${inst.id}`} className="font-mono font-bold text-sm text-blue-600 hover:text-blue-800 hover:underline" title={t('dieDetail.verHojaDeLote')}>{inst.barcode_id}</Link>
          {isInstalled && <Shield size={14} className="text-green-600" />}
        </div>
        <span className={`px-2 py-0.5 rounded-full text-xs font-medium ${statusColors[inst.status] || 'bg-gray-100 text-gray-700'}`}>
          {statusLabels[inst.status] || inst.status}
        </span>
      </div>

      {/* Grid de datos */}
      <div className="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-4 gap-3 text-xs">
        {inst.total_strokes != null && (
          <div className="flex items-center gap-1.5">
            <Hammer size={12} className="text-gray-500 dark:text-gray-400" />
            <div>
              <span className="text-gray-600 dark:text-gray-300">{t('dieDetail.strokes', 'Golpes')}</span>
              <p className="font-semibold text-gray-800">{Number(inst.total_strokes).toLocaleString()}</p>
            </div>
          </div>
        )}
        <div className="flex items-center gap-1.5">
          <BarChart3 size={12} className="text-gray-500 dark:text-gray-400" />
          <div>
            <span className="text-gray-600 dark:text-gray-300">{t('dieDetail.grinds', 'Afilados')}</span>
            <p className="font-semibold text-gray-800">{inst.regrind_count}</p>
          </div>
        </div>
        {inst.current_length_mm != null && (
          <div className="flex items-center gap-1.5">
            <Hash size={12} className="text-gray-500 dark:text-gray-400" />
            <div>
              <span className="text-gray-600 dark:text-gray-300">{t('dieDetail.currentLength', 'Longitud actual')}</span>
              <p className="font-semibold text-gray-800">{inst.current_length_mm} mm</p>
            </div>
          </div>
        )}
        {inst.tuning_tolerance_mm != null && (
          <div className="flex items-center gap-1.5">
            <Hash size={12} className="text-gray-500 dark:text-gray-400" />
            <div>
              <span className="text-gray-600 dark:text-gray-300">{t('dieDetail.tuningTolerance', 'Tolerancia ajuste')}</span>
              <p className="font-semibold text-gray-800">{inst.tuning_tolerance_mm} mm</p>
            </div>
          </div>
        )}
        {inst.manufacturing_batch && (
          <div className="flex items-center gap-1.5">
            <Tag size={12} className="text-gray-500 dark:text-gray-400" />
            <div>
              <span className="text-gray-600 dark:text-gray-300">{t('dieDetail.batch', 'Lote')}</span>
              <p className="font-semibold text-gray-800">{inst.manufacturing_batch}</p>
            </div>
          </div>
        )}
        {inst.supplier_batch_number && (
          <div className="flex items-center gap-1.5">
            <Tag size={12} className="text-gray-500 dark:text-gray-400" />
            <div>
              <span className="text-gray-600 dark:text-gray-300">{t('dieDetail.supplierBatch', 'Lote proveedor')}</span>
              <p className="font-semibold text-gray-800">{inst.supplier_batch_number}</p>
            </div>
          </div>
        )}
        {inst.serial_number && (
          <div className="flex items-center gap-1.5">
            <Hash size={12} className="text-gray-500 dark:text-gray-400" />
            <div>
              <span className="text-gray-600 dark:text-gray-300">{t('dieDetail.serialNumber', 'Nº serie')}</span>
              <p className="font-semibold text-gray-800">{inst.serial_number}</p>
            </div>
          </div>
        )}
        {inst.certificate_number && (
          <div className="flex items-center gap-1.5">
            <Shield size={12} className="text-gray-500 dark:text-gray-400" />
            <div>
              <span className="text-gray-600 dark:text-gray-300">{t('dieDetail.certificate', 'Certificado')}</span>
              <p className="font-semibold text-gray-800">{inst.certificate_number}</p>
            </div>
          </div>
        )}
        {inst.installed_at && (
          <div className="flex items-center gap-1.5">
            <Calendar size={12} className="text-gray-500 dark:text-gray-400" />
            <div>
              <span className="text-gray-600 dark:text-gray-300">{t('dieDetail.installed', 'Montado')}</span>
              <p className="font-semibold text-gray-800">{new Date(inst.installed_at).toLocaleDateString('es-ES')}</p>
            </div>
          </div>
        )}
        {inst.installed_by_name && (
          <div className="flex items-center gap-1.5">
            <User size={12} className="text-gray-500 dark:text-gray-400" />
            <div>
              <span className="text-gray-600 dark:text-gray-300">{t('dieDetail.installedBy', 'Montado por')}</span>
              <p className="font-semibold text-gray-800">{inst.installed_by_name}</p>
            </div>
          </div>
        )}
        {inst.smart_code_instance && (
          <div className="flex items-center gap-1.5">
            <Tag size={12} className="text-gray-500 dark:text-gray-400" />
            <div>
              <span className="text-gray-600 dark:text-gray-300">{t('dieDetail.smartCode', 'Smart Code')}</span>
              <p className="font-mono font-semibold text-gray-800">{inst.smart_code_instance}</p>
            </div>
          </div>
        )}
      </div>
    </div>
  )
}

type ProductItem = { id: string; part_number: string; description: string; customer_name?: string }
type LinkedProduct = { map_id: string; product_id: string; part_number: string; product_name: string; customer_name?: string; cavities: number; parts_per_stroke: number; is_primary: boolean }

function DieCreateForm() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const [creating, setCreating] = useState(false)
  const [error, setError] = useState('')
  const [prefix, setPrefix] = useState<'M' | 'C'>('M')
  const [digits, setDigits] = useState('')
  const [form, setForm] = useState({
    process_type_id: '',
    press_line_id: '',
    stamping_material_id: '',  // V599 Director 2026-05-30: material a estampar
    num_stages: 4,
    shut_height_mm: 0,
    strip_width_mm: 0,
    progression_mm: 0,
    notes: '',
  })
  const [processTypes, setProcessTypes] = useState<Array<{ id: string; name: string }>>([])
  const [pressLines, setPressLines] = useState<Array<{ id: string; name: string }>>([])
  // V599+V600 Director 2026-05-30: catálogo materiales a estampar
  const [stampingMaterials, setStampingMaterials] = useState<Array<{
    code: string; name: string; material_family: string
  }>>([])
  const [numberStatus, setNumberStatus] = useState<'idle' | 'checking' | 'available' | 'taken'>('idle')
  const [defaultDigits, setDefaultDigits] = useState('')

  const fullDieNumber = digits ? `${prefix}-${digits}` : ''

  // Product linking
  const [productSearch, setProductSearch] = useState('')
  const [productResults, setProductResults] = useState<ProductItem[]>([])
  const [searchingProducts, setSearchingProducts] = useState(false)
  const [linkedProducts, setLinkedProducts] = useState<LinkedProduct[]>([])

  // Imagen del troquel — Director 2026-05-29 solicitud
  const imageUploader = useEntityImageUploader((file, entityType, entityId, meta) =>
    imagesApi.upload(entityType, entityId, file, {
      image_type: meta.image_type,
      alt_text: meta.description,
      is_primary: meta.is_primary,
    })
  )

  // Load process types + press lines + default die number
  useEffect(() => {
    masters.getProcessTypes()
      .then((r: unknown) => {
        const items = Array.isArray(r) ? r : (r as Record<string, unknown>)?.items
        if (Array.isArray(items)) setProcessTypes(items as Array<{ id: string; name: string }>)
      })
      .catch(() => {})
    masters.getPressLines()
      .then((r: unknown) => {
        const items = Array.isArray(r) ? r : (r as Record<string, unknown>)?.items
        if (Array.isArray(items)) setPressLines(items as Array<{ id: string; name: string }>)
      })
      .catch(() => {})
    // V599 catálogo stamping materials (engineering.stamping_material_library)
    import('../services/api').then(({ default: api }) => api.get('/engineering/stamping-materials'))
      .then((r) => {
        const data = r.data
        const items = Array.isArray(data) ? data : (data?.items ?? [])
        if (Array.isArray(items)) {
          setStampingMaterials(items as Array<{ code: string; name: string; material_family: string }>)
        }
      })
      .catch(() => {})
  }, [])

  // Fetch next number when prefix changes
  useEffect(() => {
    diesApi.nextNumber(prefix)
      .then((r) => {
        const parts = r.die_number.split('-')
        const d = parts.slice(1).join('-')
        setDefaultDigits(d)
        setDigits(d)
      })
      .catch(() => {})
  }, [prefix])

  // Check die_number uniqueness (debounced)
  useEffect(() => {
    if (!digits) { setNumberStatus('idle'); return }
    if (digits === defaultDigits) { setNumberStatus('available'); return }
    setNumberStatus('checking')
    const full = `${prefix}-${digits}`
    const timer = setTimeout(() => {
      diesApi.checkNumber(full)
        .then(r => setNumberStatus(r.exists ? 'taken' : 'available'))
        .catch(() => setNumberStatus('idle'))
    }, 400)
    return () => clearTimeout(timer)
  }, [digits, prefix, defaultDigits])

  // Search products
  const handleProductSearch = async () => {
    if (productSearch.trim().length < 2) return
    setSearchingProducts(true)
    try {
      const r = await productsApi.list({ search: productSearch.trim(), page_size: 20 }) as { items?: ProductItem[] } | ProductItem[]
      const items = Array.isArray(r) ? r : (r as { items?: ProductItem[] }).items || []
      setProductResults(items as ProductItem[])
    } catch { setProductResults([]) }
    finally { setSearchingProducts(false) }
  }

  const addProduct = (p: ProductItem) => {
    if (linkedProducts.some(lp => lp.product_id === p.id)) return
    setLinkedProducts(prev => [...prev, {
      map_id: '', product_id: p.id, part_number: p.part_number,
      product_name: p.description, customer_name: p.customer_name,
      cavities: 1, parts_per_stroke: 1, is_primary: prev.length === 0,
    }])
    setProductResults([])
    setProductSearch('')
  }

  const removeLinkedProduct = (productId: string) => {
    setLinkedProducts(prev => prev.filter(p => p.product_id !== productId))
  }

  const handleCreate = async () => {
    if (!form.process_type_id && processTypes.length > 0) {
      setForm(f => ({ ...f, process_type_id: processTypes[0].id }))
      form.process_type_id = processTypes[0].id
    }
    if (!form.process_type_id) { setError(t('dieDetail.errorSelectProcessType')); return }
    if (!digits) { setError(t('dieDetail.errorEnterDieNumber')); return }
    if (numberStatus === 'taken') { setError(t('dieDetail.errorDieNumberExists')); return }
    if (numberStatus === 'checking') { setError(t('dieDetail.errorVerifyingNumber')); return }

    setCreating(true)
    setError('')
    try {
      // company_id NO se envía: backend lo resuelve desde el JWT del usuario
      // (current_user["company_id"]). Antes enviábamos 0 y violaba
      // CompanyMixin ge=1 → 422 Validation Error. Bug fix 2026-05-29.
      const result = await diesApi.create({
        process_type_id: form.process_type_id,
        press_line_id: form.press_line_id || undefined,
        stamping_material_id: form.stamping_material_id || undefined,
        die_number: fullDieNumber || undefined,
        num_stages: form.num_stages || undefined,
        shut_height_mm: form.shut_height_mm || undefined,
        strip_width_mm: form.strip_width_mm || undefined,
        progression_mm: form.progression_mm || undefined,
        notes: form.notes || undefined,
      }) as { id: string; die_number: string }

      // Link products
      for (const lp of linkedProducts) {
        try {
          await diesApi.addProduct(result.id, {
            product_id: lp.product_id,
            cavities: lp.cavities,
            parts_per_stroke: lp.parts_per_stroke,
            is_primary: lp.is_primary,
          })
        } catch { /* non-blocking */ }
      }

      // Subir imagen pendiente si la hay (post-creacion para conocer die.id)
      if (imageUploader.hasPendingFile) {
        try {
          await imageUploader.uploadAfterCreate('die', result.id)
        } catch (imgErr) {
          // Imagen no es bloqueante; el troquel ya fue creado
          // eslint-disable-next-line no-console
          console.warn('Imagen no subida (troquel creado):', imgErr)
        }
      }

      navigate(`/dies/${result.id}`)
    } catch (err: unknown) {
      const msg = (err as { response?: { data?: { detail?: string } } })?.response?.data?.detail
      setError(msg || String(err))
    } finally {
      setCreating(false)
    }
  }

  const inputClass = "w-full px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm"

  return (
    <div className="max-w-3xl mx-auto space-y-6">
      <div className="flex items-center gap-3">
        <Button variant="secondary" size="sm" icon={<ArrowLeft size={16} />} onClick={() => navigate(-1)}>
          {t('common.back')}
        </Button>
        <h1 className="text-2xl font-bold text-gray-100">{t('dieDetail.createNewDie')}</h1>
      </div>

      {/* Datos del troquel */}
      <Card>
        <div className="space-y-4 p-4">
          <h2 className="text-lg font-semibold text-gray-200 flex items-center gap-2"><Cog size={18} /> {t('dieDetail.dieDdata')}</h2>

          {/* Die number: prefix selector + digits input */}
          <div>
            <label className="block text-sm font-medium text-gray-300 mb-1">{t('dieDetail.dieNumber')}</label>
            <div className="flex items-center gap-2">
              <select
                value={prefix}
                onChange={e => setPrefix(e.target.value as 'M' | 'C')}
                className="px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm font-mono w-20"
              >
                <option value="M">M-</option>
                <option value="C">C-</option>
              </select>
              <input
                value={digits}
                onChange={e => {
                  const v = e.target.value.replace(/\D/g, '')
                  setDigits(v)
                }}
                placeholder="0001"
                maxLength={4}
                className={`px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm font-mono w-32 ${numberStatus === 'taken' ? 'border-red-500' : numberStatus === 'available' ? 'border-green-600' : ''}`}
              />
              <span className="text-gray-500 dark:text-gray-400 text-sm font-mono">{fullDieNumber || `${prefix}-????`}</span>
              {numberStatus === 'checking' && <span className="text-yellow-400 text-xs animate-pulse">{t('dieDetail.verifying')}</span>}
              {numberStatus === 'available' && <Check size={18} className="text-green-400" />}
              {numberStatus === 'taken' && (
                <span className="flex items-center gap-1 text-red-400 text-xs"><AlertTriangle size={14} /> {t('dieDetail.alreadyExists')}</span>
              )}
            </div>
            <p className="text-xs text-gray-600 dark:text-gray-300 mt-1">{t('dieDetail.prefixInfo')}</p>
          </div>

          <div className="grid grid-cols-2 gap-4">
            <div>
              <label className="block text-sm font-medium text-gray-300 mb-1">{t('dieDetail.stages')}</label>
              <input type="number" value={form.num_stages} onChange={e => setForm(f => ({ ...f, num_stages: Number(e.target.value) }))} className={inputClass} />
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-300 mb-1">{t('dieDetail.shutHeight')}</label>
              <input type="number" value={form.shut_height_mm} onChange={e => setForm(f => ({ ...f, shut_height_mm: Number(e.target.value) }))} className={inputClass} />
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-300 mb-1">{t('dieDetail.stripWidth')}</label>
              <input type="number" value={form.strip_width_mm} onChange={e => setForm(f => ({ ...f, strip_width_mm: Number(e.target.value) }))} className={inputClass} />
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-300 mb-1">{t('dieDetail.progression')}</label>
              <input type="number" value={form.progression_mm} onChange={e => setForm(f => ({ ...f, progression_mm: Number(e.target.value) }))} className={inputClass} />
            </div>
          </div>

          <div>
            <label className="block text-sm font-medium text-gray-300 mb-1">{t('common.notes')}</label>
            <textarea value={form.notes} onChange={e => setForm(f => ({ ...f, notes: e.target.value }))} rows={2} className={inputClass} />
          </div>

          {/* Imagen del troquel (subida diferida — se persiste tras crear el troquel) */}
          <div className="pt-2 border-t border-gray-700">
            <EntityImageUpload
              label="Imagen del troquel"
              uploadOnSelect={false}
              onFileSelected={imageUploader.setPendingFile}
              imageType="foto"
            />
          </div>
        </div>
      </Card>

      {/* Ingeniería — campos maestros y especificaciones técnicas */}
      <Card>
        <div className="space-y-4 p-4">
          <h2 className="text-lg font-semibold text-gray-200 flex items-center gap-2">
            <Wrench size={18} /> Ingeniería
          </h2>

          {/* Subsección: campos maestros (tipo de proceso, etc.) */}
          <div className="space-y-3 border-l-2 border-gray-700 pl-4">
            <h3 className="text-sm font-semibold text-gray-500 dark:text-gray-400 uppercase tracking-wide">
              Campos maestros
            </h3>

            <div>
              <div className="flex items-center gap-1 mb-1">
                <label className="block text-sm font-medium text-gray-300">{t('dieDetail.processType')}</label>
                <GoToMaster path="/master-data" title="Tipos de Proceso" />
              </div>
              <DropdownWithAddButton<{ id: string; name: string }>
                items={processTypes}
                value={form.process_type_id}
                onChange={(v) => setForm((f) => ({ ...f, process_type_id: v }))}
                getOptionId={(pt) => pt.id}
                getOptionLabel={(pt) => pt.name}
                placeholder={t('common.select')}
                addModalTitle="Nuevo tipo de proceso"
                backLabel="Volver al troquel"
                addFields={[
                  { key: 'code', label: 'Codigo', required: true, placeholder: 'Ej: PROGRESIVO' },
                  { key: 'name', label: 'Nombre', required: true, placeholder: 'Ej: Progresivo' },
                  { key: 'description', label: 'Descripcion', required: false, placeholder: 'Descripcion opcional' },
                ]}
                onAdd={(data) =>
                  mastersApi.createProcessType({
                    code: String(data.code),
                    name: String(data.name),
                    description: data.description ? String(data.description) : undefined,
                  }).then((newPt) => {
                    const pt = newPt as { id: string; name: string }
                    if (pt?.id) {
                      setProcessTypes((prev) => [...prev, pt])
                      setForm((f) => ({ ...f, process_type_id: pt.id }))
                    }
                    return newPt
                  })
                }
                queryKey={QUERY_KEYS.masters.processTypes()}
                selectClassName={inputClass}
              />
            </div>

            {/* Línea de prensa — entidad física, sin alta desde frontend */}
            <div>
              <div className="flex items-center gap-1 mb-1">
                <label className="block text-sm font-medium text-gray-300">Línea de prensa</label>
                <GoToMaster path="/master-data" title="Líneas de Prensa" />
              </div>
              <DropdownWithAddButton<{ id: string; name: string }>
                items={pressLines}
                value={form.press_line_id}
                onChange={(v) => setForm((f) => ({ ...f, press_line_id: v }))}
                getOptionId={(pl) => pl.id}
                getOptionLabel={(pl) => pl.name}
                placeholder={t('common.select')}
                selectClassName={inputClass}
              />
            </div>

            {/* V599+V600 Director 2026-05-30: Material a estampar — condiciona componentes */}
            <div>
              <div className="flex items-center gap-1 mb-1">
                <label className="block text-sm font-medium text-gray-300">
                  Material a estampar
                  <span className="ml-1 text-xs text-paver-gold" title="Director 2026-05-30: condiciona material y recubrimiento de los componentes">★</span>
                </label>
                <GoToMaster path="/master-data" title="Materiales a Estampar (engineering.stamping_material_library)" />
              </div>
              {stampingMaterials.length === 0 ? (
                <EmptyDropdownNotice
                  entity="materiales a estampar"
                  masterPath="/master-data"
                  hint="Da de alta el catálogo de materiales a estampar (engineering.stamping_material_library)"
                />
              ) : (
                <select
                  value={form.stamping_material_id}
                  onChange={(e) => setForm((f) => ({ ...f, stamping_material_id: e.target.value }))}
                  className={inputClass}
                >
                  <option value="">— sin declarar (no recomendado) —</option>
                  {stampingMaterials.map((m) => (
                    <option key={m.code} value={m.code}>
                      {m.name} ({m.material_family})
                    </option>
                  ))}
                </select>
              )}
              <p className="mt-1 text-xs text-gray-500 dark:text-gray-400">
                El material a estampar condiciona el steel grade y coating de los componentes del troquel.
                Cuando lo declares, ComponentNew sugerirá combinaciones compatibles automáticamente.
              </p>

              {/* Pàver Know-How panel (Director 2026-05-31) */}
              {form.stamping_material_id && (
                <PaverKnowHowPanel
                  stampingMaterialCode={form.stamping_material_id}
                  stampingMaterials={stampingMaterials}
                />
              )}
            </div>
          </div>
        </div>
      </Card>

      {/* Productos vinculados */}
      <Card>
        <div className="space-y-4 p-4">
          <h2 className="text-lg font-semibold text-gray-200 flex items-center gap-2"><Link2 size={18} /> {t('dieDetail.linkedProducts')}</h2>

          {/* Buscador de productos */}
          <div className="flex gap-2">
            <input
              value={productSearch}
              onChange={e => setProductSearch(e.target.value)}
              onKeyDown={e => e.key === 'Enter' && handleProductSearch()}
              placeholder={t('dieDetail.searchProductPlaceholder')}
              className={`${inputClass} flex-1`}
            />
            <Button variant="secondary" size="sm" icon={<Search size={16} />} loading={searchingProducts} onClick={handleProductSearch}>
              {t('common.search')}
            </Button>
          </div>

          {/* Resultados búsqueda */}
          {productResults.length > 0 && (
            <div className="border border-gray-700 rounded-lg max-h-48 overflow-y-auto">
              {productResults.map(p => (
                <div key={p.id}
                  className="flex items-center justify-between px-3 py-2 hover:bg-gray-800/50 cursor-pointer border-b border-gray-800 last:border-0"
                  onClick={() => addProduct(p)}
                >
                  <div>
                    <span className="font-mono text-sm text-blue-400">{p.part_number}</span>
                    <span className="text-gray-500 dark:text-gray-400 text-sm ml-2">{p.description}</span>
                    {p.customer_name && <span className="text-gray-600 dark:text-gray-300 text-xs ml-2">· {p.customer_name}</span>}
                  </div>
                  <Plus size={16} className="text-green-400" />
                </div>
              ))}
            </div>
          )}

          {/* Productos vinculados */}
          {linkedProducts.length > 0 ? (
            <div className="space-y-2">
              {linkedProducts.map(lp => (
                <div key={lp.product_id} className="flex items-center justify-between bg-gray-800/50 border border-gray-700 rounded-lg px-3 py-2">
                  <div className="flex-1">
                    <span className="font-mono text-sm text-blue-400">{lp.part_number}</span>
                    <span className="text-gray-300 text-sm ml-2">{lp.product_name}</span>
                    {lp.customer_name && <span className="text-gray-600 dark:text-gray-300 text-xs ml-2">· {lp.customer_name}</span>}
                    {lp.is_primary && <span className="ml-2 px-1.5 py-0.5 bg-green-900/50 text-green-400 text-xs rounded">{t('dieDetail.primary')}</span>}
                  </div>
                  <div className="flex items-center gap-3">
                    <div className="flex items-center gap-1">
                      <label className="text-xs text-gray-500 dark:text-gray-400">{t('dieDetail.cavities')}</label>
                      <input type="number" value={lp.cavities} min={1} max={20}
                        onChange={e => setLinkedProducts(prev => prev.map(p => p.product_id === lp.product_id ? { ...p, cavities: Number(e.target.value) } : p))}
                        className="w-14 px-1 py-0.5 bg-gray-900 border border-gray-700 rounded text-white text-xs text-center" />
                    </div>
                    <div className="flex items-center gap-1">
                      <label className="text-xs text-gray-500 dark:text-gray-400">{t('dieDetail.piecesPerStroke')}</label>
                      <input type="number" value={lp.parts_per_stroke} min={1} max={20}
                        onChange={e => setLinkedProducts(prev => prev.map(p => p.product_id === lp.product_id ? { ...p, parts_per_stroke: Number(e.target.value) } : p))}
                        className="w-14 px-1 py-0.5 bg-gray-900 border border-gray-700 rounded text-white text-xs text-center" />
                    </div>
                    <button onClick={() => removeLinkedProduct(lp.product_id)} className="text-red-400 hover:text-red-300 p-1">
                      <Trash2 size={14} />
                    </button>
                  </div>
                </div>
              ))}
            </div>
          ) : (
            <p className="text-sm text-gray-600 dark:text-gray-300 text-center py-4">{t('dieDetail.noLinkedProducts')}</p>
          )}
        </div>
      </Card>

      {/* Error + Acciones */}
      {error && <p className="text-red-400 text-sm">{error}</p>}
      <div className="flex justify-end gap-3">
        <Button variant="secondary" onClick={() => navigate(-1)}>{t('common.cancel')}</Button>
        <Button variant="primary" icon={<Save size={16} />} loading={creating} onClick={handleCreate}>
          {linkedProducts.length > 0
            ? t('dieDetail.createDieWithProducts', { count: linkedProducts.length })
            : t('dieDetail.createDie')}
        </Button>
      </div>
    </div>
  )
}

export default function DieDetail() {
  const { t } = useTranslation()
  const { id } = useParams<{ id: string }>()
  const navigate = useNavigate()
  const queryClient = useQueryClient()
  const isNew = id === 'new'

  const [tab, setTab] = useState<Tab>('general')
  const [expandedPos, setExpandedPos] = useState<string | null>(null)
  const [editingComponent, setEditingComponent] = useState<Row | null>(null)
  const [deleteTargetComponent, setDeleteTargetComponent] = useState<Row | null>(null)
  const [showEditModal, setShowEditModal] = useState(false)
  const [generatingWos, setGeneratingWos] = useState(false)
  const [editStatus, setEditStatus] = useState('')
  const [editNotes, setEditNotes] = useState('')
  const [savingEdit, setSavingEdit] = useState(false)
  const [editError, setEditError] = useState('')
  const [dieProducts, setDieProducts] = useState<Row[]>([])

  const { data: die, isLoading } = useDie(isNew ? '' : id!)
  const { data: comps } = useDieComponents(isNew ? '' : id!)
  const { data: wos } = useDieWorkOrders(isNew ? '' : id!)
  const { data: lifecycle } = useDieLifecycle(isNew ? '' : id!)

  const updateComponentMutation = useUpdateComponent()
  const deleteComponentMutation = useDeleteComponent()

  useEffect(() => {
    if (id && !isNew) {
      diesApi.getProducts(id).then((r: unknown) => {
        setDieProducts(Array.isArray(r) ? r as Row[] : [])
      }).catch(() => {})
    }
  }, [id, isNew])

  useEffect(() => {
    if (showEditModal && die) {
      const d = die as Row
      setEditStatus(String(d.status || 'active'))
      setEditNotes(String(d.notes || ''))
      setEditError('')
    }
  }, [showEditModal, die])

  // Mode: create new die
  if (isNew) return <DieCreateForm />

  if (isLoading) return <div className="animate-pulse space-y-4"><div className="h-12 bg-gray-100 rounded" /><div className="h-64 bg-gray-100 rounded" /></div>

  const d = die as Row | undefined
  if (!d) return <div className="text-center py-12 text-gray-500 dark:text-gray-400">{t('dieDetail.notFound')}</div>

  const compItems = extractItems(comps)
  const woItems = extractItems(wos)
  const lifecycleItems = extractItems(lifecycle)

  const tabs: { key: Tab; label: string; icon: typeof Wrench }[] = [
    { key: 'general', label: t('dieDetail.tabGeneral'), icon: Wrench },
    { key: 'components', label: `${t('dieDetail.tabComponents')} (${compItems.length})`, icon: Package },
    { key: 'bom', label: t('dieDetail.bom'), icon: Cog },
    { key: 'orders', label: `${t('dieDetail.tabOrders')} (${woItems.length})`, icon: ClipboardList },
    { key: 'attachments', label: t('dieDetail.tabAttachments'), icon: Image },
    { key: 'history', label: t('dieDetail.tabHistory'), icon: History },
    { key: 'cascada', label: t('dieDetail.tabCascade'), icon: GitBranch },
    { key: 'strip_study', label: t('dieDetail.stripStudy'), icon: Layers },
  ]

  const woColumns: Column<Row>[] = [
    { key: 'wo_number', label: t('dieDetail.woNumber'), className: 'font-mono' },
    { key: 'maintenance_type', label: t('common.type'), render: (w) => <Badge value={String(w.maintenance_type)} /> },
    { key: 'status', label: t('common.status'), render: (w) => <Badge value={String(w.status)} type="wo-status" /> },
    { key: 'priority', label: t('common.priority'), render: (w) => <Badge value={String(w.priority)} type="priority" /> },
    { key: 'completed_at', label: t('production.completed'), render: (w) => w.completed_at ? new Date(String(w.completed_at)).toLocaleDateString('es-ES') : '-' },
  ]

  return (
    <div className="space-y-6">
      {/* HEADER CON IMAGEN TROQUEL */}
      <div className="bg-white rounded-xl shadow-sm border border-gray-100 overflow-hidden">
        <div className="grid grid-cols-1 md:grid-cols-3 gap-6 p-6">
          {/* Columna 1: Imagen Troquel */}
          <div className="flex flex-col items-center">
            <h3 className="text-sm font-semibold text-gray-600 mb-3">{t('dieDetail.dieImage')}</h3>
            <div className="w-full aspect-square rounded-lg overflow-hidden bg-gray-100 border border-gray-200 flex items-center justify-center">
              <ProductThumb
                src={String(d.image_url || '')}
                alt={`${d.die_number}`}
              />
            </div>
            <p className="text-lg font-bold text-gray-800 mt-3">{String(d.die_number || '')}</p>
            <Badge value={String(d.status || 'active')} type="die-status" />
          </div>

          {/* Columna 2-3: Piezas que estampa */}
          <div className="md:col-span-2">
            <div className="flex items-center justify-between mb-3">
              <h3 className="text-sm font-semibold text-gray-600">{t('dieDetail.stampedPartsLabel', { count: dieProducts.length })}</h3>
              {!!d.press_line_id && (
                <span className="text-xs font-medium px-2 py-1 bg-blue-100 text-blue-800 rounded">
                  {t('dieDetail.pressLabel')}: {String(d.press_line_name || '-')}
                </span>
              )}
            </div>

            {dieProducts.length === 0 ? (
              <div className="text-center py-8 text-gray-500">
                <Image size={32} className="mx-auto mb-2 opacity-40" />
                <p className="text-sm">{t('dieDetail.noLinkedProducts')}</p>
                <Button variant="secondary" size="sm" className="mt-3" onClick={() => navigate(`/products/new?die_id=${id}`)}>
                  <Plus size={14} /> {t('dieDetail.createProductButton')}
                </Button>
              </div>
            ) : (
              <div className="space-y-3 max-h-96 overflow-y-auto">
                {dieProducts.map((prod) => (
                  <Link
                    key={String(prod.product_id)}
                    to={`/products/${prod.product_id}`}
                    className="group flex gap-3 p-3 rounded-lg border border-gray-200 hover:border-blue-300 hover:bg-blue-50 transition-all"
                  >
                    {/* Imagen pieza */}
                    <div className="flex-shrink-0 w-16 h-16 rounded-lg overflow-hidden bg-gray-100 border border-gray-200 flex items-center justify-center">
                      <ProductThumb
                        src={String(prod.image_url || prod.drawing_url || '')}
                        alt={String(prod.part_number || '')}
                      />
                    </div>
                    {/* Info pieza */}
                    <div className="flex-1 min-w-0">
                      <div className="flex items-center gap-2">
                        <span className="font-mono font-bold text-sm text-blue-700">{String(prod.part_number || prod.internal_code || '-')}</span>
                        {!!prod.is_primary && <span title={t('dieDetail.mainPart')}><Star size={12} className="text-amber-500" /></span>}
                      </div>
                      <p className="text-sm text-gray-700 font-medium truncate">{String(prod.product_name || '')}</p>
                      {!!prod.customer_name && (
                        <p className="text-xs text-gray-600 truncate">{String(prod.customer_name)}</p>
                      )}
                      {!!prod.customer_part_number && (
                        <p className="text-xs text-gray-600 font-mono">{t('dieDetail.customerReference')}: <span className="font-bold">{String(prod.customer_part_number)}</span></p>
                      )}
                      {!!(prod.cavities || prod.parts_per_stroke) && (
                        <div className="flex gap-2 mt-1 text-xs text-gray-600">
                          {!!prod.cavities && <span>• {String(prod.cavities)} {t('dieDetail.cavities')}</span>}
                          {!!prod.parts_per_stroke && <span>• {String(prod.parts_per_stroke)} {t('dieDetail.piecesPerStroke')}</span>}
                        </div>
                      )}
                    </div>
                  </Link>
                ))}
              </div>
            )}
          </div>
        </div>

        {/* Info troquel: proceso, dimensiones, etc */}
        <div className="border-t border-gray-100 px-6 py-4 bg-gray-50">
          <div className="grid grid-cols-2 sm:grid-cols-4 gap-4 text-sm">
            <div>
              <span className="text-gray-600">{t('dieDetail.processType')}</span>
              <p className="font-semibold text-gray-800">{String(d.process_type_name || '-')}</p>
            </div>
            <div>
              <span className="text-gray-600">{t('dieDetail.stages')}</span>
              <p className="font-semibold text-gray-800">{String(d.num_stages || '-')}</p>
            </div>
            <div>
              <span className="text-gray-600">{t('dieDetail.shutHeight')}</span>
              <p className="font-semibold text-gray-800">{d.shut_height_mm ? `${d.shut_height_mm} mm` : '-'}</p>
            </div>
            <div>
              <span className="text-gray-600">{t('dieDetail.stripWidth')}</span>
              <p className="font-semibold text-gray-800">{d.strip_width_mm ? `${d.strip_width_mm} mm` : '-'}</p>
            </div>
          </div>
        </div>

        {/* Acciones */}
        <div className="border-t border-gray-100 px-6 py-3 bg-white flex gap-2 justify-end">
          <Button variant="secondary" icon={<Edit size={16} />} size="sm" onClick={() => setShowEditModal(true)}>{t('common.edit')}</Button>
          <Button icon={<Plus size={16} />} size="sm" onClick={() => navigate(`/work-orders?new=true&die_id=${id}`)}>{t('dieDetail.createWO')}</Button>
          <Button variant="secondary" icon={<ArrowLeft size={16} />} size="sm" onClick={() => navigate('/dies')}>{t('common.back')}</Button>
        </div>
      </div>

      {/* Tabs */}
      <div className="flex gap-1 bg-gray-100 p-1 rounded-lg overflow-x-auto">
        {tabs.map(tabItem => (
          <button
            key={tabItem.key}
            onClick={() => setTab(tabItem.key)}
            className={`flex items-center gap-2 px-4 py-2 rounded-md text-sm font-medium transition-colors whitespace-nowrap ${
              tab === tabItem.key ? 'bg-white text-paver-blue shadow-sm' : 'text-gray-600 dark:text-gray-300 hover:text-gray-700'
            }`}
          >
            <tabItem.icon size={16} />
            {tabItem.label}
          </button>
        ))}
      </div>

      {/* Tab Content */}
      {tab === 'general' && (
        <SectionErrorBoundary fallbackTitle={t('dieDetail.errorLoadingGeneral')}>
        <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
          <Card title={t('dieDetail.dieInformation')}>
            <dl className="grid grid-cols-2 gap-3 text-sm">
              {[
                [t('dieDetail.dieNumber'), d.die_number], [t('dieDetail.stages'), d.num_stages],
                [t('dieDetail.shutHeight'), d.shut_height_mm ? `${d.shut_height_mm} mm` : '-'],
                [t('dieDetail.stripWidth'), d.strip_width_mm ? `${d.strip_width_mm} mm` : '-'],
                [t('dieDetail.progression'), d.progression_mm ? `${d.progression_mm} mm` : '-'],
                [t('dieDetail.currentStrokes'), (d.current_strokes as number || 0).toLocaleString()],
                [t('dieDetail.totalLifetimeStrokes'), (d.total_strokes_lifetime as number || 0).toLocaleString()],
              ].map(([k, v]) => (
                <div key={String(k)}>
                  <dt className="text-gray-600 dark:text-gray-300">{String(k)}</dt>
                  <dd className="font-medium text-gray-800">{String(v)}</dd>
                </div>
              ))}
            </dl>
            {/* V599 Director 2026-05-30: Material a estampar — visible + editor inline */}
            <StampingMaterialEditor dieId={String(d.id)}
              currentMaterialId={d.stamping_material_id as string | null | undefined}
              currentMaterialName={d.stamping_material_name as string | null | undefined}
              currentMaterialFamily={d.stamping_material_family as string | null | undefined}
            />
          </Card>
          <div className="space-y-4">
            <Card title={t('dieDetail.maintenanceSection')}>
              <dl className="grid grid-cols-1 gap-3 text-sm">
                <div>
                  <dt className="text-gray-600 dark:text-gray-300">{t('dieDetail.lastMaintenanceLabel')}</dt>
                  <dd className="font-medium">{d.last_maintenance_date ? new Date(String(d.last_maintenance_date)).toLocaleDateString('es-ES') : t('dieDetail.never')}</dd>
                </div>
                <div>
                  <dt className="text-gray-600 dark:text-gray-300">{t('dieDetail.nextMaintenanceLabel')}</dt>
                  <dd className="font-medium">{d.next_maintenance_due ? new Date(String(d.next_maintenance_due)).toLocaleDateString('es-ES') : t('dieDetail.notScheduled')}</dd>
                </div>
                <div>
                  <dt className="text-gray-600 dark:text-gray-300">{t('dieDetail.componentsLabel')}</dt>
                  <dd className="font-medium">{compItems.length || String(d.components_count ?? 0)}</dd>
                </div>
                <div>
                  <dt className="text-gray-600 dark:text-gray-300">{t('dieDetail.activeWorkOrdersLabel')}</dt>
                  <dd className="font-medium">{String(d.active_wos ?? 0)}</dd>
                </div>
              </dl>
            </Card>
            <Card title={t('dieDetail.relatedLinksLabel')}>
              <div className="flex flex-col gap-2 text-sm">
                {d.press_line_id ? <EntityLink type="machine" id={String(d.press_line_id)} label={`${t('dieDetail.pressLabel')}: ${String(d.press_line_name || '')}`} /> : null}
                <EntityLink type="spare-part" id={id} label={t('dieDetail.sparePartsOf', { die: String(d.die_number) })}
                  detailPrefix="" className="text-teal-600 hover:text-teal-800"
                />
                <button onClick={() => setTab('orders')} className="inline-flex items-center gap-1 text-indigo-600 hover:text-indigo-800 underline decoration-dotted underline-offset-2 text-left">
                  <ClipboardList size={12} /> {t('dieDetail.viewWorkOrders', { count: woItems.length })}
                </button>
                <button onClick={() => navigate(`/spare-parts?die_id=${id}`)} className="inline-flex items-center gap-1 text-teal-600 hover:text-teal-800 underline decoration-dotted underline-offset-2 text-left">
                  <Package size={12} /> {t('dieDetail.manageSparePartsLabel')}
                </button>
                <button onClick={() => navigate(`/products/new?die_id=${id}`)} className="inline-flex items-center gap-1 text-emerald-600 hover:text-emerald-800 underline decoration-dotted underline-offset-2 text-left">
                  <Plus size={12} /> {t('dieDetail.createProductLabel')}
                </button>
              </div>
            </Card>
          </div>
        </div>

        {/* Piezas que estampa */}
        <Card title={t('dieDetail.stampedPartsLabel', { count: dieProducts.length })}>
          {dieProducts.length === 0 ? (
            <div className="text-center py-8 text-gray-500 dark:text-gray-400">
              <Image size={32} className="mx-auto mb-2 opacity-40" />
              <p className="text-sm">{t('dieDetail.noLinkedProducts')}</p>
              <Button variant="secondary" size="sm" className="mt-3" onClick={() => navigate(`/products/new?die_id=${id}`)}>
                <Plus size={14} /> {t('dieDetail.createProductButton')}
              </Button>
            </div>
          ) : (
            <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4">
              {dieProducts.map((prod) => (
                <Link
                  key={String(prod.product_id)}
                  to={`/products/${prod.product_id}`}
                  className="group flex gap-3 p-3 rounded-lg border border-gray-200 hover:border-blue-300 hover:shadow-md transition-all"
                >
                  {/* Imagen / placeholder — ProductThumb maneja fallback sin innerHTML */}
                  <div className="flex-shrink-0 w-20 h-20 rounded-lg overflow-hidden bg-gray-100 border border-gray-200 flex items-center justify-center">
                    <ProductThumb
                      src={String(prod.image_url || prod.drawing_url || '')}
                      alt={String(prod.part_number || '')}
                    />
                  </div>
                  {/* Info */}
                  <div className="flex-1 min-w-0">
                    <div className="flex items-center gap-2">
                      <span className="font-mono font-bold text-sm text-gray-800 group-hover:text-blue-700 truncate">
                        {String(prod.part_number || prod.internal_code || '-')}
                      </span>
                      {!!prod.is_primary && <span title={t('dieDetail.mainPart')}><Star size={12} className="text-amber-500 flex-shrink-0" /></span>}
                    </div>
                    <p className="text-xs text-gray-600 truncate mt-0.5">{String(prod.product_name || '')}</p>
                    {!!prod.customer_name && (
                      <p className="text-xs text-gray-500 dark:text-gray-400 truncate mt-0.5">{String(prod.customer_name)}</p>
                    )}
                    {!!prod.customer_part_number && (
                      <p className="text-xs text-gray-500 dark:text-gray-400 font-mono truncate">{t('dieDetail.customerReference')}: {String(prod.customer_part_number)}</p>
                    )}
                    <div className="flex items-center gap-3 mt-1.5 text-xs text-gray-600 dark:text-gray-300">
                      {!!prod.cavities && <span>{String(prod.cavities)} {t('dieDetail.cavities')}</span>}
                      {!!prod.parts_per_stroke && <span>{String(prod.parts_per_stroke)} {t('dieDetail.piecesPerStroke')}</span>}
                      {!!prod.change_level && <span className="font-mono">{t('dieDetail.changeLevel')}: {String(prod.change_level)}</span>}
                    </div>
                  </div>
                </Link>
              ))}
            </div>
          )}
        </Card>
        </SectionErrorBoundary>
      )}

      {tab === 'components' && (
        <SectionErrorBoundary fallbackTitle={t('dieDetail.errorLoadingComponents')}>
        <div className="bg-white rounded-xl shadow-sm border border-gray-100 overflow-hidden">
          {/* Acciones tab Componentes */}
          <div className="flex items-center justify-between px-4 py-3 border-b bg-gray-50">
            <h3 className="text-sm font-semibold text-gray-700">
              {t('dieDetail.tabComponents')} ({compItems.length})
            </h3>
            <Button
              icon={<Plus size={16} />}
              size="sm"
              onClick={() => navigate(`/components/new?die_id=${id}`)}
            >
              Nuevo componente
            </Button>
          </div>
          {/* Header de la tabla */}
          <div className="grid grid-cols-12 gap-2 px-4 py-3 bg-gray-50 border-b text-xs font-medium text-gray-600 dark:text-gray-300 uppercase tracking-wider">
            <div className="col-span-1"></div>
            <div className="col-span-2">{t('dieDetail.columnPositionLabel')}</div>
            <div className="col-span-2">{t('dieDetail.columnCategoryLabel')}</div>
            <div className="col-span-2">{t('dieDetail.columnMaterialLabel')}</div>
            <div className="col-span-1">{t('dieDetail.columnCoatingLabel')}</div>
            <div className="col-span-1">{t('dieDetail.columnNomLengthLabel')}</div>
            <div className="col-span-1">{t('dieDetail.columnInstancesLabel')}</div>
            <div className="col-span-1">{t('dieDetail.columnStatusLabel')}</div>
            <div className="col-span-1 text-right">{t('common.actions')}</div>
          </div>
          {/* Filas */}
          {compItems.length === 0 && (
            <div className="text-center py-12 text-gray-500 dark:text-gray-400">
              {t('dieDetail.noComponentsRegistered')}
              <div className="mt-3">
                <Button size="sm" icon={<Plus size={14} />} onClick={() => navigate(`/components/new?die_id=${id}`)}>
                  Crear primer componente
                </Button>
              </div>
            </div>
          )}
          {compItems.map((comp) => {
            const posCode = String(comp.position_code)
            const isExpanded = expandedPos === posCode
            const instances = (comp.instances as Instance[]) || []
            const installed = (comp.installed_instance as Instance | null)
            const hasInstances = instances.length > 0

            return (
              <div key={posCode}>
                {/* Fila principal */}
                <div
                  className={`w-full grid grid-cols-12 gap-2 px-4 py-3 text-sm items-center transition-colors hover:bg-blue-50/50 ${
                    isExpanded ? 'bg-blue-50 border-b border-blue-100' : 'border-b border-gray-50'
                  }`}
                >
                  <button
                    onClick={() => setExpandedPos(isExpanded ? null : posCode)}
                    className={`col-span-1 flex items-center ${hasInstances ? 'cursor-pointer' : 'cursor-default'}`}
                  >
                    {hasInstances ? (
                      isExpanded ? <ChevronDown size={16} className="text-paver-blue" /> : <ChevronRight size={16} className="text-gray-500 dark:text-gray-400" />
                    ) : (
                      <span className="w-4" />
                    )}
                  </button>
                  <div className="col-span-2 font-mono font-bold text-gray-800">{posCode}</div>
                  <div className="col-span-2"><Badge value={String(comp.component_category)} /></div>
                  <div className="col-span-2 text-gray-600 truncate"><EntityLink type="raw-material" id={comp.material_id as string} label={comp.material_name as string} showIcon={false} fallback="-" /></div>
                  <div className="col-span-1 text-gray-600 truncate text-xs">{String(comp.coating_name || '-')}</div>
                  <div className="col-span-1 text-gray-600">{comp.nominal_length_mm ? `${comp.nominal_length_mm} mm` : '-'}</div>
                  <div className="col-span-1">
                    <span className={`font-semibold ${Number(comp.instances_count) === 0 ? 'text-red-500' : 'text-green-600'}`}>
                      {String(comp.instances_count || 0)}
                    </span>
                  </div>
                  <div className="col-span-1">
                    {installed ? (
                      <span className="inline-flex items-center gap-1 text-xs px-2 py-0.5 rounded-full bg-green-100 text-green-700">
                        <span className="w-1.5 h-1.5 rounded-full bg-green-500 animate-pulse" />
                        {t('dieDetail.statusInstalled')}
                      </span>
                    ) : (
                      <span className="text-xs text-gray-500 dark:text-gray-400">{t('dieDetail.statusNotInstalled')}</span>
                    )}
                  </div>
                  <div className="col-span-1 flex items-center justify-end gap-1">
                    <button
                      onClick={(e) => {
                        e.stopPropagation()
                        setEditingComponent(comp)
                      }}
                      className="p-1 text-gray-500 hover:text-blue-600 hover:bg-blue-50 rounded transition-colors"
                      title={t('common.edit')}
                    >
                      <Edit size={16} />
                    </button>
                    <button
                      onClick={(e) => {
                        e.stopPropagation()
                        setDeleteTargetComponent(comp)
                      }}
                      className="p-1 text-gray-500 hover:text-red-600 hover:bg-red-50 rounded transition-colors"
                      title={t('common.delete')}
                    >
                      <Trash2 size={16} />
                    </button>
                  </div>
                </div>

                {/* Panel expandido con instancias */}
                {isExpanded && hasInstances && (
                  <div className="px-6 py-4 bg-gradient-to-b from-blue-50/50 to-white border-b border-gray-100">
                    <div className="flex items-center gap-2 mb-3">
                      <Package size={14} className="text-paver-blue" />
                      <h4 className="text-sm font-semibold text-gray-700">
                        {t('dieDetail.instancesOfPositionLabel', { position: posCode })}
                        <span className="ml-2 text-xs font-normal text-gray-600 dark:text-gray-300">
                          ({instances.length} {instances.length === 1 ? t('dieDetail.unit') : t('dieDetail.units')})
                        </span>
                      </h4>
                    </div>
                    <div className="space-y-3">
                      {instances.map((inst: Instance) => (
                        <InstanceCard
                          key={inst.id}
                          inst={inst}
                          isInstalled={inst.status === 'installed'}
                        />
                      ))}
                    </div>
                    {comp.nominal_length_mm != null && comp.minimum_safe_length_mm != null ? (
                      <div className="mt-3 pt-3 border-t border-gray-200 text-xs text-gray-600 dark:text-gray-300 flex gap-4">
                        <span>{t('dieDetail.nominalLengthLabel')}: <strong>{String(comp.nominal_length_mm)} mm</strong></span>
                        <span>{t('dieDetail.minSafeLengthLabel')}: <strong>{String(comp.minimum_safe_length_mm)} mm</strong></span>
                        <span>{t('dieDetail.grindingMarginLabel')}: <strong>{(Number(comp.nominal_length_mm) - Number(comp.minimum_safe_length_mm)).toFixed(2)} mm</strong></span>
                      </div>
                    ) : null}
                    {/* Galeria de imagenes del componente */}
                    <div className="mt-3 pt-3 border-t border-gray-200">
                      <ComponentImageGallery
                        entityType="componente"
                        entityId={String(comp.id)}
                        entityLabel={`${posCode} - ${String(comp.component_category || '')}`}
                      />
                    </div>
                  </div>
                )}
              </div>
            )
          })}
        </div>
        </SectionErrorBoundary>
      )}

      {tab === 'bom' && (
        <SectionErrorBoundary fallbackTitle={t('dieDetail.errorLoadingBom')}>
        <Card title={t('dieDetail.bomTitle')}>
          <div className="p-4 space-y-4">
            <p className="text-sm text-gray-600 dark:text-gray-300">
              {t('dieDetail.bomDescription')}
            </p>
            <Button
              onClick={async () => {
                if (!id || !confirm(t('dieDetail.confirmGenerateWos'))) return
                setGeneratingWos(true)
                try {
                  const result = await engineeringWorkflowApi.bomGenerateWos({ die_id: id, priority: 3 })
                  alert(result.message || t('dieDetail.wosGeneratedSuccess'))
                } catch (err) {
                  const msg = (err as { response?: { data?: { detail?: string } } })?.response?.data?.detail || t('dieDetail.errorGeneratingWos')
                  alert(msg)
                } finally {
                  setGeneratingWos(false)
                }
              }}
              disabled={generatingWos}
            >
              <Cog size={16} className={generatingWos ? 'animate-spin' : ''} />
              {generatingWos ? t('dieDetail.generatingWos') : t('dieDetail.generateWosFromBom')}
            </Button>
          </div>
        </Card>
        </SectionErrorBoundary>
      )}

      {tab === 'orders' && (
        <SectionErrorBoundary fallbackTitle={t('dieDetail.errorLoadingWorkOrders')}>
        <div className="bg-white rounded-xl shadow-sm border border-gray-100">
          <Table columns={woColumns} data={woItems}
            onRowClick={(w) => navigate(`/work-orders/${w.id}`)}
            emptyMessage={t('dieDetail.noWorkOrders')} />
        </div>
        </SectionErrorBoundary>
      )}

      {tab === 'attachments' && (
        <SectionErrorBoundary fallbackTitle={t('dieDetail.errorLoadingAttachments')}>
          <DieAttachmentsPanel dieId={id as string} />
        </SectionErrorBoundary>
      )}

      {tab === 'history' && (
        <SectionErrorBoundary fallbackTitle={t('dieDetail.errorLoadingHistory')}>
        <Card title={t('dieDetail.historialDeEventos')}>
          <div className="space-y-3 max-h-96 overflow-y-auto">
            {lifecycleItems.map((ev, i) => (
              <div key={i} className="flex items-start gap-3 text-sm border-l-2 border-paver-blue/20 pl-4 py-1">
                <div>
                  <p><Badge value={String(ev.event_type)} /> <span className="text-gray-600 dark:text-gray-300">{ev.barcode_id ? `${t('dieDetail.pieceLabelHistory')}: ${ev.barcode_id}` : ''}</span></p>
                  {ev.event_notes ? <p className="text-xs text-gray-600 dark:text-gray-300 mt-1">{String(ev.event_notes)}</p> : null}
                  <p className="text-xs text-gray-500 dark:text-gray-400">{String(ev.performed_by_name || '')} - {new Date(String(ev.created_at)).toLocaleString('es-ES')}</p>
                </div>
              </div>
            ))}
            {lifecycleItems.length === 0 && <p className="text-gray-500 dark:text-gray-400 text-center py-6">{t('dieDetail.noEventsRegistered')}</p>}
          </div>
        </Card>
        </SectionErrorBoundary>
      )}

      {tab === 'cascada' && id && <SectionErrorBoundary fallbackTitle={t('dieDetail.errorLoadingCascade')}><CascadeTreeView entityType="die" entityId={id} /></SectionErrorBoundary>}

      {tab === 'strip_study' && id && (
        <SectionErrorBoundary fallbackTitle={t('dieDetail.errorLoadingStripStudy')}>
          <StripStudyPanel dieId={id} dieNumber={String(d.die_number || '')} />
        </SectionErrorBoundary>
      )}

      {/* Edit Modal */}
      {showEditModal && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4">
          <div className="fixed inset-0 bg-black/50" onClick={() => !savingEdit && setShowEditModal(false)} />
          <div className="relative bg-white rounded-xl shadow-2xl w-full max-w-lg" role="dialog" aria-modal="true">
            <div className="flex items-center justify-between px-6 py-4 border-b border-gray-100">
              <h2 className="text-lg font-semibold text-gray-800">{t('dieDetail.modalEditDie')} {String(d.die_number)}</h2>
              <button onClick={() => setShowEditModal(false)} disabled={savingEdit} className="p-1 hover:bg-gray-100 rounded-lg transition-colors disabled:opacity-50">
                <X size={20} className="text-gray-600 dark:text-gray-300" />
              </button>
            </div>
            <div className="px-6 py-4 space-y-4">
              {editError && (
                <div className="text-sm text-red-600 bg-red-50 border border-red-200 rounded-lg px-3 py-2">{editError}</div>
              )}
              <div>
                <label className="block text-sm font-medium text-gray-700 mb-1">{t('dieDetail.modalFieldStatus')}</label>
                <select
                  className="w-full border rounded-lg p-2 text-sm"
                  value={editStatus}
                  onChange={e => setEditStatus(e.target.value)}
                >
                  <option value="active">{t('dieDetail.statusActive')}</option>
                  <option value="maintenance">{t('dieDetail.statusMaintenance')}</option>
                  <option value="inactive">{t('dieDetail.statusInactive')}</option>
                  <option value="retired">{t('dieDetail.statusRetired')}</option>
                </select>
              </div>
              <div>
                <label className="block text-sm font-medium text-gray-700 mb-1">{t('dieDetail.modalFieldNotes')}</label>
                <textarea
                  className="w-full border rounded-lg p-2 text-sm"
                  rows={3}
                  placeholder={t('dieDetail.notasAdicionales')}
                  value={editNotes}
                  onChange={e => setEditNotes(e.target.value)}
                />
              </div>
            </div>
            <div className="flex justify-end gap-3 px-6 py-4 border-t border-gray-100 bg-gray-50 rounded-b-xl">
              <Button variant="ghost" onClick={() => setShowEditModal(false)} disabled={savingEdit}>{t('common.cancel')}</Button>
              <Button
                icon={<Save size={16} />}
                disabled={savingEdit}
                onClick={async () => {
                  if (!id) return
                  setSavingEdit(true)
                  setEditError('')
                  try {
                    await diesApi.update(id, { status: editStatus, notes: editNotes })
                    await queryClient.invalidateQueries({ queryKey: ['die', id] })
                    setShowEditModal(false)
                  } catch (err: unknown) {
                    const msg = (err as { response?: { data?: { detail?: string } } })?.response?.data?.detail
                    setEditError(msg || t('dieDetail.errorSavingTryAgain'))
                  } finally {
                    setSavingEdit(false)
                  }
                }}
              >
                {savingEdit ? t('dieDetail.saving') : t('common.save')}
              </Button>
            </div>
          </div>
        </div>
      )}

      {/* Component Edit Modal */}
      {editingComponent && (
        <ComponentEditModal
          component={editingComponent as any}
          onClose={() => setEditingComponent(null)}
          onSave={async (data) => {
            try {
              await updateComponentMutation.mutateAsync({
                id: editingComponent.id as string,
                data: data as Record<string, unknown>,
              })
              // Only close modal after mutation succeeds
              setEditingComponent(null)
            } catch (error) {
              // Rethrow to allow ComponentEditModal to display error
              console.error('Error updating component:', error)
              throw error
            }
          }}
        />
      )}

      {/* Component Delete Dialog */}
      <DeleteComponentDialog
        isOpen={!!deleteTargetComponent}
        onClose={() => setDeleteTargetComponent(null)}
        component={deleteTargetComponent as any}
        onConfirm={async () => {
          if (deleteTargetComponent?.id) {
            // Mutation will throw if it fails; dialog handles error display & closure
            await deleteComponentMutation.mutateAsync(deleteTargetComponent.id as string)
          }
        }}
        isLoading={deleteComponentMutation.isPending}
      />
    </div>
  )
}


// ── V599+V600 Director 2026-05-30: Editor inline material a estampar ─────────

interface StampingMaterialEditorProps {
  dieId: string
  currentMaterialId: string | null | undefined
  currentMaterialName: string | null | undefined
  currentMaterialFamily: string | null | undefined
}

function StampingMaterialEditor({
  dieId, currentMaterialId, currentMaterialName, currentMaterialFamily,
}: StampingMaterialEditorProps) {
  const queryClient = useQueryClient()
  const [editing, setEditing] = useState(false)
  const [selected, setSelected] = useState<string>(currentMaterialId || '')
  const [materials, setMaterials] = useState<Array<{
    code: string; name: string; material_family: string
  }>>([])
  const [saving, setSaving] = useState(false)
  const [error, setError] = useState<string | null>(null)

  useEffect(() => {
    if (!editing) return
    import('../services/api').then(({ default: api }) => api.get('/engineering/stamping-materials'))
      .then(r => {
        const data = r.data
        const items = Array.isArray(data) ? data : (data?.items ?? [])
        if (Array.isArray(items)) setMaterials(items)
      })
      .catch(() => {})
  }, [editing])

  const save = async () => {
    setSaving(true)
    setError(null)
    try {
      await diesApi.update(dieId, { stamping_material_id: selected || null } as Record<string, unknown>)
      await queryClient.invalidateQueries({ queryKey: ['die', dieId] })
      setEditing(false)
    } catch (e: any) {
      setError(e?.response?.data?.detail || 'Error guardando')
    } finally {
      setSaving(false)
    }
  }

  return (
    <div className="mt-3 pt-3 border-t border-gray-200">
      <div className="flex items-center justify-between mb-1">
        <span className="text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase tracking-wide">
          Material a estampar <span className="text-paver-gold" title="V599 Director 2026-05-30">★</span>
        </span>
        {!editing && (
          <button
            onClick={() => { setEditing(true); setSelected(currentMaterialId || '') }}
            className="text-xs text-paver-blue hover:underline"
          >
            {currentMaterialId ? 'Editar' : 'Declarar'}
          </button>
        )}
      </div>

      {!editing ? (
        currentMaterialId ? (
          <div className="text-sm">
            <span className="font-medium text-gray-800">{currentMaterialName || currentMaterialId}</span>
            {currentMaterialFamily && (
              <span className="ml-1 text-xs text-gray-500 dark:text-gray-400">({currentMaterialFamily})</span>
            )}
          </div>
        ) : (
          <div className="text-xs text-amber-700 italic">
            ⚠ Sin declarar — recomendaciones componentes inactivas hasta declarar
          </div>
        )
      ) : (
        <div className="space-y-2">
          {materials.length === 0 ? (
            <EmptyDropdownNotice
              entity="materiales a estampar"
              masterPath="/master-data"
              hint="Da de alta el catálogo (engineering.stamping_material_library) antes de declarar"
            />
          ) : (
            <select
              value={selected}
              onChange={e => setSelected(e.target.value)}
              disabled={saving}
              className="w-full text-sm border rounded-md py-1.5 px-2 border-gray-300"
            >
              <option value="">— sin declarar —</option>
              {materials.map(m => (
                <option key={m.code} value={m.code}>{m.name} ({m.material_family})</option>
              ))}
            </select>
          )}
          {error && <div className="text-xs text-red-600">{error}</div>}
          <div className="flex gap-2 justify-end">
            <button
              onClick={() => setEditing(false)}
              disabled={saving}
              className="text-xs px-3 py-1 text-gray-600 hover:bg-gray-100 rounded"
            >
              Cancelar
            </button>
            <button
              onClick={save}
              disabled={saving}
              className="text-xs px-3 py-1 bg-paver-blue text-white rounded hover:opacity-90"
            >
              {saving ? 'Guardando…' : 'Guardar'}
            </button>
          </div>
        </div>
      )}
    </div>
  )
}

// ─── Pàver Know-How panel (Director 2026-05-31) ─────────────────────────────
// Saber-hacer Pàver validado: BD recomienda activamente combinaciones
// material+coating constatadas empíricamente. Source: V600 + priority_rank=1.
// IATF §8.3 design control + ISO 9001 §7.1.6 organizational knowledge.
interface KnowHowRecommendation {
  component_steel_grade: string
  coating_code: string | null
  coating_name: string | null
  operation: string
  priority_rank: number
  rationale: string
  validated_by: string | null
  is_paver_validated: boolean
}

function PaverKnowHowPanel({
  stampingMaterialCode,
  stampingMaterials,
}: {
  stampingMaterialCode: string
  stampingMaterials: Array<{ code: string; name: string; material_family: string }>
}) {
  const [recs, setRecs] = useState<KnowHowRecommendation[]>([])
  const [loading, setLoading] = useState(false)
  const [error, setError] = useState<string | null>(null)

  const material = stampingMaterials.find((m) => m.code === stampingMaterialCode)

  useEffect(() => {
    if (!stampingMaterialCode || !material) return
    setLoading(true)
    setError(null)
    const params = new URLSearchParams({
      stamped_material_family: material.material_family,
      paver_validated_only: '1',
    })
    api
      .get(`/engineering/material-recommendations?${params}`)
      .then((r) => setRecs(r.data || []))
      .catch((e) => setError(e?.message || 'Error'))
      .finally(() => setLoading(false))
  }, [stampingMaterialCode, material])

  if (!material) return null

  return (
    <div className="mt-3 p-3 border-2 border-paver-gold rounded bg-yellow-50 dark:bg-yellow-900/20">
      <div className="flex items-center gap-2 mb-2">
        <span className="text-xl">🧠</span>
        <h4 className="font-bold text-sm text-paver-gold-dark dark:text-paver-gold">
          Pàver Know-How (saber-hacer constatado)
        </h4>
      </div>

      {loading && (
        <p className="text-xs text-gray-600 dark:text-gray-400">Consultando know-how Pàver…</p>
      )}

      {error && (
        <p className="text-xs text-red-600 dark:text-red-400">
          Error consultando recomendaciones: {error}
        </p>
      )}

      {!loading && !error && recs.length === 0 && (
        <div className="text-xs">
          <p className="text-amber-700 dark:text-amber-300 font-semibold">
            ⚠️ No hay combinaciones Pàver validadas para {material.name} ({material.material_family})
          </p>
          <p className="text-gray-600 dark:text-gray-400 mt-1">
            Cuando los componentes se definan, el sistema registrará la elección como{' '}
            <strong>"experimentación fuera del know-how"</strong> (audit_ledger). Tras producción
            estable, IATF §8.3 incorporará la combinación al know-how Pàver.
          </p>
        </div>
      )}

      {!loading && recs.length > 0 && (
        <div>
          <p className="text-xs text-gray-700 dark:text-gray-300 mb-2">
            Combinaciones <strong>{recs.length}</strong> que Pàver ha constatado funcionar para{' '}
            <strong>{material.name}</strong>. Acéptalas en componentes del troquel o documenta
            experimentación.
          </p>
          <table className="w-full text-xs">
            <thead className="bg-yellow-100 dark:bg-yellow-900/40">
              <tr>
                <th className="px-2 py-1 text-left">Steel grade</th>
                <th className="px-2 py-1 text-left">Coating</th>
                <th className="px-2 py-1 text-left">Operación</th>
                <th className="px-2 py-1 text-left">Rationale</th>
              </tr>
            </thead>
            <tbody>
              {recs.map((r, i) => (
                <tr
                  key={i}
                  className={
                    r.priority_rank === 1
                      ? 'bg-green-50 dark:bg-green-900/20 border-l-4 border-paver-gold'
                      : ''
                  }
                >
                  <td className="px-2 py-1 font-mono">{r.component_steel_grade}</td>
                  <td className="px-2 py-1">{r.coating_name || r.coating_code || '—'}</td>
                  <td className="px-2 py-1">{r.operation}</td>
                  <td className="px-2 py-1 text-gray-600 dark:text-gray-400">{r.rationale}</td>
                </tr>
              ))}
            </tbody>
          </table>
          <p className="text-xs text-gray-500 dark:text-gray-400 mt-2 italic">
            Los componentes que crees verán este know-how por defecto (priority_rank=1
            preseleccionado).
          </p>
        </div>
      )}
    </div>
  )
}
