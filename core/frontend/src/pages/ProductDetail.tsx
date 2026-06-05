import { useState, useEffect } from 'react'
import { useTranslation } from 'react-i18next'
import { useEnumValues } from '../hooks/useEnumValues'
import { useParams, useNavigate } from 'react-router-dom'
import { ArrowLeft, Edit, Plus, Box, Layers, Package, Wrench, Clock, FileText, X, Save, Search, Upload, Loader2, ExternalLink, Sparkles, ChevronDown, ChevronRight, DollarSign, AlertTriangle } from 'lucide-react'
import { Button, Badge, Card } from '../components/ui'
import { EmptyDropdownNotice } from '../components/ui/EmptyDropdownNotice'
import { PageHeader } from '../components/ui/PageHeader'
import Table, { type Column } from '../components/ui/Table'
import {
  useProduct, useProductVersions, useProductPackaging, useProductDieMap,
  useProductFichaVida, useProductTimeline, useUpdateProduct, useCreateProductVersion,
} from '../hooks/useApi'
import { products as productsApi, customers as customersApi } from '../services/api'
import EntityLink from '../components/ui/EntityLink'
import { getErrorMessage } from '../services/api'

type Tab = 'general' | 'engineering' | 'material' | 'packaging' | 'dies' | 'timeline'
type Customer = { id: string; customer_code: string; customer_name: string }
type Project = { id: string; project_code: string; description: string }

/** Icon button that opens entity master table in new tab */
function GoToMaster({ path, title }: { path: string; title: string }) {
  return (
    <button
      type="button"
      title={`Ir a ${title}`}
      onClick={() => window.open(path, '_blank')}
      className="p-1 text-gray-500 dark:text-gray-400 hover:text-blue-400 transition-colors"
    >
      <ExternalLink size={14} />
    </button>
  )
}

/** "+" button that opens a creation form in new tab */
function AddNewButton({ path, title }: { path: string; title: string }) {
  return (
    <button
      type="button"
      title={`Crear nuevo: ${title}`}
      onClick={() => window.open(path, '_blank')}
      className="p-1 text-green-400 hover:text-green-300 transition-colors"
    >
      <Plus size={14} />
    </button>
  )
}

function ProductCreateForm() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const [creating, setCreating] = useState(false)
  const [extracting, setExtracting] = useState(false)
  const [drawingFile, setDrawingFile] = useState<File | null>(null)
  const [extractedHints, setExtractedHints] = useState<Record<string, string>>({})
  const [error, setError] = useState('')
  const [customerList, setCustomerList] = useState<Customer[]>([])
  const [customerSearch, setCustomerSearch] = useState('')
  const [loadingCustomers, setLoadingCustomers] = useState(false)
  const [families, setFamilies] = useState<string[]>([])
  const [projects, setProjects] = useState<Project[]>([])
  const [form, setForm] = useState({
    internal_code: '',
    customer_part_number: '',
    name: '',
    description: '',
    customer_id: '',
    product_family: '',
    product_type: 'stamped_part',
    project_code: '',
  })

  const searchCustomers = async (search?: string) => {
    setLoadingCustomers(true)
    try {
      const r = await customersApi.list({ search: search || '', page_size: 50 }) as { items?: Customer[] }
      setCustomerList((r.items || []) as Customer[])
    } catch { setCustomerList([]) }
    finally { setLoadingCustomers(false) }
  }

  useEffect(() => {
    searchCustomers()
    productsApi.families().then(f => setFamilies(f || [])).catch(() => {})
    productsApi.projects().then(p => setProjects((p || []) as Project[])).catch(() => {})
  }, [])

  const handleFileSelect = (file: File) => {
    setDrawingFile(file)
    setExtractedHints({})
  }

  const handleAnalyze = async () => {
    if (!drawingFile) return
    setExtracting(true)
    setError('')
    try {
      const result = await productsApi.extractFromDrawing(drawingFile) as {
        fields: Record<string, string>
      }
      const f = result.fields || {}
      setExtractedHints(f)

      // Auto-fill empty fields with extracted data
      setForm(prev => ({
        ...prev,
        internal_code: prev.internal_code || f.internal_code || '',
        customer_part_number: prev.customer_part_number || f.customer_part_number || '',
        name: prev.name || f.name || '',
        project_code: prev.project_code || f.project_code || '',
        customer_id: prev.customer_id || f.customer_id || '',
        product_family: prev.product_family || f.product_family || '',
        product_type: prev.product_type || f.product_type || 'stamped_part',
      }))
    } catch (err) {
      setError(`${t('productDetail.errorExtractingData')}: ${getErrorMessage(err)}`)
    } finally {
      setExtracting(false)
    }
  }

  const handleCreate = async () => {
    if (!form.internal_code.trim()) { setError(t('productDetail.errorInternalCodeRequired')); return }
    if (!form.customer_part_number.trim()) { setError(t('productDetail.errorCustomerRefRequired')); return }
    if (!form.name.trim()) { setError(t('productDetail.errorNameRequired')); return }
    if (!form.customer_id) { setError(t('productDetail.errorSelectCustomer')); return }

    setCreating(true)
    setError('')
    try {
      const result = await productsApi.create({
        internal_code: form.internal_code.trim(),
        customer_part_number: form.customer_part_number.trim(),
        name: form.name.trim(),
        description: form.description.trim() || undefined,
        customer_id: form.customer_id,
        product_family: form.product_family || undefined,
        product_type: form.product_type,
        project_code: form.project_code || undefined,
        // company_id: backend resuelve desde JWT (no enviar 0 que viola ge=1)
      }) as { id: string }
      navigate(`/products/${result.id}`)
    } catch (err: unknown) {
      const msg = (err as { response?: { data?: { detail?: string } } })?.response?.data?.detail
      setError(msg || String(err))
    } finally {
      setCreating(false)
    }
  }

  const inputClass = "w-full px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm"
  const hintBadge = (field: string) =>
    extractedHints[field] ? (
      <span className="ml-2 text-xs text-green-400 bg-green-500/10 px-1.5 py-0.5 rounded">auto</span>
    ) : null

  return (
    <div className="max-w-3xl mx-auto space-y-6">
      <div className="flex items-center gap-3">
        <Button variant="secondary" size="sm" icon={<ArrowLeft size={16} />} onClick={() => navigate(-1)}>
          {t('common.back')}
        </Button>
        <h1 className="text-2xl font-bold text-gray-100">{t('productDetail.createNewProduct')}</h1>
      </div>

      {/* Drawing upload — select file, then analyze */}
      <Card>
        <div className="p-4">
          <h2 className="text-lg font-semibold text-gray-200 flex items-center gap-2 mb-3">
            <Upload size={18} /> {t('productDetail.importFromDrawing')}
          </h2>
          <p className="text-sm text-gray-500 dark:text-gray-400 mb-3">
            {t('productDetail.importFromDrawingHelp')}
          </p>
          <div className="flex items-center gap-3">
            {/* 1. Select file */}
            <label className="cursor-pointer px-4 py-2 bg-gray-700 hover:bg-gray-600 text-white rounded-lg text-sm font-medium flex items-center gap-2 transition-colors">
              <Upload size={16} />
              {t('productDetail.selectDrawing')}
              <input
                type="file"
                accept=".pdf,.dxf,.dwg,.step,.stp,.jpg,.jpeg,.png,.tiff,.bmp"
                className="hidden"
                onChange={e => {
                  const f = e.target.files?.[0]
                  if (f) handleFileSelect(f)
                }}
              />
            </label>
            {drawingFile && (
              <>
                <span className="text-sm text-green-400">{drawingFile.name}</span>
                <button onClick={() => { setDrawingFile(null); setExtractedHints({}) }}
                  className="text-gray-600 dark:text-gray-300 hover:text-red-400"><X size={14} /></button>
                {/* 2. Analyze button */}
                <button
                  onClick={handleAnalyze}
                  disabled={extracting}
                  className="px-4 py-2 bg-purple-600 hover:bg-purple-500 disabled:bg-purple-800 text-white rounded-lg text-sm font-medium flex items-center gap-2 transition-colors"
                >
                  {extracting ? <Loader2 size={16} className="animate-spin" /> : <Sparkles size={16} />}
                  {extracting ? t('productDetail.analyzingAI') : t('productDetail.analyzeWithAI')}
                </button>
              </>
            )}
          </div>
          {Object.keys(extractedHints).length > 0 && (
            <div className="mt-3 p-2 bg-green-500/5 border border-green-500/20 rounded-lg">
              <p className="text-xs text-green-400 mb-1">{t('productDetail.detectedFields')}</p>
              <div className="flex flex-wrap gap-2">
                {Object.entries(extractedHints).filter(([k]) => !k.endsWith('_hint')).map(([k, v]) => (
                  <span key={k} className="text-xs bg-green-500/10 text-green-300 px-2 py-0.5 rounded">
                    {k}: {String(v).slice(0, 30)}
                  </span>
                ))}
              </div>
            </div>
          )}
        </div>
      </Card>

      <Card>
        <div className="space-y-4 p-4">
          <h2 className="text-lg font-semibold text-gray-200 flex items-center gap-2"><Box size={18} /> {t('productDetail.productData')}</h2>

          <div className="grid grid-cols-2 gap-4">
            <div>
              <label className="block text-sm font-medium text-gray-300 mb-1">
                {t('productDetail.internalCode')} * {hintBadge('internal_code')}
              </label>
              <input value={form.internal_code} onChange={e => setForm(f => ({ ...f, internal_code: e.target.value }))}
                placeholder="REF-001" className={inputClass} />
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-300 mb-1">
                {t('productDetail.customerRef')} * {hintBadge('customer_part_number')}
              </label>
              <input value={form.customer_part_number} onChange={e => setForm(f => ({ ...f, customer_part_number: e.target.value }))}
                placeholder="PART-12345" className={inputClass} />
            </div>
          </div>

          <div>
            <label className="block text-sm font-medium text-gray-300 mb-1">
              {t('productDetail.nameDescription')} * {hintBadge('name')}
            </label>
            <input value={form.name} onChange={e => setForm(f => ({ ...f, name: e.target.value }))}
              placeholder={t('productDetail.nameDescriptionPlaceholder')} className={inputClass} />
          </div>

          <div>
            <label className="block text-sm font-medium text-gray-300 mb-1">{t('productDetail.detailedDescription')}</label>
            <textarea value={form.description} onChange={e => setForm(f => ({ ...f, description: e.target.value }))}
              rows={2} className={inputClass} />
          </div>

          {/* Material hint from drawing */}
          {extractedHints.material_hint && (
            <div className="p-2 bg-amber-500/10 border border-amber-500/20 rounded-lg text-sm text-amber-300">
              {t('productDetail.materialDetected')}: <strong>{extractedHints.material_hint}</strong>
              <span className="text-xs text-gray-500 dark:text-gray-400 ml-2">{t('productDetail.materialAssignedInVersion')}</span>
            </div>
          )}

          {/* Die hint from drawing */}
          {extractedHints.die_number && (
            <div className="p-2 bg-blue-500/10 border border-blue-500/20 rounded-lg text-sm text-blue-300">
              {t('productDetail.dieDetected')}: <strong>{extractedHints.die_number}</strong>
              {extractedHints.die_title && <span className="text-gray-500 dark:text-gray-400 ml-2">({extractedHints.die_title})</span>}
            </div>
          )}

          {/* Cliente — dropdown + enlace */}
          <div>
            <div className="flex items-center gap-1 mb-1">
              <label className="text-sm font-medium text-gray-300">
                {t('productDetail.customer')} * {hintBadge('customer_id')}
              </label>
              <GoToMaster path="/products" title={t('productDetail.customers')} />
              <AddNewButton path="/products?new_customer=true" title={t('productDetail.customer')} />
            </div>
            {extractedHints.customer_name && (
              <p className="text-xs text-green-400 mb-1">{t('productDetail.detected')}: {extractedHints.customer_name}</p>
            )}
            <div className="flex gap-2 mb-2">
              <input value={customerSearch} onChange={e => setCustomerSearch(e.target.value)}
                onKeyDown={e => e.key === 'Enter' && searchCustomers(customerSearch)}
                placeholder={t('productDetail.searchCustomer')} className={`${inputClass} flex-1`} />
              <Button variant="secondary" size="sm" icon={<Search size={14} />} loading={loadingCustomers}
                onClick={() => searchCustomers(customerSearch)}>{t('common.search')}</Button>
            </div>
            {customerList.length === 0 ? (
              <EmptyDropdownNotice
                entity="clientes"
                masterPath="/customers"
                hint="Da de alta clientes antes de crear el producto"
              />
            ) : (
              <select value={form.customer_id} onChange={e => setForm(f => ({ ...f, customer_id: e.target.value }))} className={inputClass}>
                <option value="">{t('productDetail.selectCustomer')}</option>
                {customerList.map(c => (
                  <option key={c.id} value={c.id}>{c.customer_code} — {c.customer_name}</option>
                ))}
              </select>
            )}
          </div>

          <div className="grid grid-cols-3 gap-4">
            {/* Product type — dropdown */}
            <div>
              <label className="block text-sm font-medium text-gray-300 mb-1">{t('productDetail.productType')}</label>
              <ProductTypeSelect value={form.product_type} onChange={v => setForm(f => ({ ...f, product_type: v }))} className={inputClass} />
            </div>

            {/* Family — dropdown from DB + link to master */}
            <div>
              <div className="flex items-center gap-1 mb-1">
                <label className="text-sm font-medium text-gray-300">
                  {t('productDetail.family')} {hintBadge('product_family')}
                </label>
                <GoToMaster path="/master-data" title={t('productDetail.families')} />
                <AddNewButton path="/master-data?new_family=true" title={t('productDetail.family')} />
              </div>
              <select value={form.product_family} onChange={e => setForm(f => ({ ...f, product_family: e.target.value }))} className={inputClass}>
                <option value="">{t('productDetail.noFamily')}</option>
                {families.map(f => (
                  <option key={f} value={f}>{f.charAt(0).toUpperCase() + f.slice(1)}</option>
                ))}
              </select>
            </div>

            {/* Project — dropdown from DB + link to master */}
            <div>
              <div className="flex items-center gap-1 mb-1">
                <label className="text-sm font-medium text-gray-300">
                  {t('productDetail.project')} {hintBadge('project_code')}
                </label>
                <GoToMaster path="/projects" title={t('productDetail.projects')} />
                <AddNewButton path="/projects?new=true" title={t('productDetail.project')} />
              </div>
              <select value={form.project_code} onChange={e => setForm(f => ({ ...f, project_code: e.target.value }))} className={inputClass}>
                <option value="">{t('productDetail.noProject')}</option>
                {projects.map(p => (
                  <option key={p.id} value={p.project_code}>{p.project_code}{p.description ? ` — ${p.description}` : ''}</option>
                ))}
              </select>
            </div>
          </div>

          {error && <p className="text-red-400 text-sm">{error}</p>}

          <div className="flex justify-end gap-3">
            <Button variant="secondary" onClick={() => navigate(-1)}>{t('common.cancel')}</Button>
            <Button variant="primary" icon={<Save size={16} />} loading={creating} onClick={handleCreate}>
              {t('productDetail.createProduct')}
            </Button>
          </div>
        </div>
      </Card>
    </div>
  )
}

function ProductTypeSelect({ value, onChange, className }: { value: string; onChange: (v: string) => void; className: string }) {
  const { values, isLoading } = useEnumValues('engineering.products', 'product_type')
  const { t } = useTranslation()
  if (isLoading) return <select disabled className={className}><option>...</option></select>
  return (
    <select value={value} onChange={e => onChange(e.target.value)} className={className}>
      {values.map(v => (
        <option key={v} value={v}>{t(`productDetail.type_${v}`, { defaultValue: v })}</option>
      ))}
    </select>
  )
}

export default function ProductDetail() {
  const { t } = useTranslation()
  const { id } = useParams<{ id: string }>()
  const navigate = useNavigate()
  const isNew = id === 'new'
  const [tab, setTab] = useState<Tab>('general')
  const [showEditModal, setShowEditModal] = useState(false)
  const [showVersionModal, setShowVersionModal] = useState(false)
  const [expandedLevel, setExpandedLevel] = useState<string | null>(null)
  const [levelsData, setLevelsData] = useState<Record<string, unknown>[]>([])

  const { data: product, isLoading } = useProduct(isNew ? '' : id!)
  const { data: versions } = useProductVersions(isNew ? '' : id!)
  const { data: packaging } = useProductPackaging(isNew ? '' : id!)
  const { data: dieMap } = useProductDieMap(isNew ? '' : id!)
  const { data: fichaVida } = useProductFichaVida(isNew ? '' : id!)

  const updateProduct = useUpdateProduct()
  const createVersion = useCreateProductVersion()

  // Cargar niveles completos
  useEffect(() => {
    if (!isNew && id) {
      productsApi.levelsComplete(id).then((r: { items?: Record<string, unknown>[] }) => {
        setLevelsData(r.items || [])
      }).catch(() => {})
    }
  }, [id, isNew, versions])

  if (isNew) return <ProductCreateForm />

  if (isLoading) return <div className="animate-pulse space-y-4"><div className="h-12 bg-gray-100 rounded" /><div className="h-64 bg-gray-100 rounded" /></div>

  const p = product as Record<string, unknown> | undefined
  if (!p) return <div className="text-center py-12 text-gray-500 dark:text-gray-400">{t('productDetail.notFound')}</div>

  const tabs: { key: Tab; label: string; icon: typeof Box }[] = [
    { key: 'general', label: t('productDetail.tabGeneral'), icon: FileText },
    { key: 'engineering', label: t('productDetail.tabVersions'), icon: Layers },
    { key: 'material', label: t('productDetail.tabRawMaterial'), icon: Box },
    { key: 'packaging', label: t('productDetail.tabPackaging'), icon: Package },
    { key: 'dies', label: t('productDetail.tabDies'), icon: Wrench },
    { key: 'timeline', label: t('productDetail.tabTimeline'), icon: Clock },
  ]

  const packColumns: Column<Record<string, unknown>>[] = [
    { key: 'packaging_type', label: t('productDetail.type'), render: (pk) => <Badge value={String(pk.packaging_type || '')} /> },
    { key: 'container_code', label: t('productDetail.container'), className: 'font-mono' },
    { key: 'pieces_per_container', label: t('productDetail.piecesPerContainer') },
    { key: 'containers_per_pallet', label: t('productDetail.containersPerPallet') },
    { key: 'pieces_per_pallet', label: t('productDetail.piecesPerPallet') },
    { key: 'customer_name', label: t('productDetail.customer') },
  ]

  const dieMapColumns: Column<Record<string, unknown>>[] = [
    { key: 'die_number', label: t('productDetail.die'), className: 'font-mono font-semibold' },
    { key: 'cavities', label: t('productDetail.cavities') },
    { key: 'pieces_per_stroke', label: t('productDetail.piecesPerStroke') },
    { key: 'target_spm', label: t('productDetail.targetSpm') },
    { key: 'is_primary', label: t('productDetail.primary'), render: (dm) => dm.is_primary ? '✅' : '' },
  ]

  const fichaData = fichaVida as Record<string, unknown> | undefined

  return (
    <div className="space-y-4">
      {/* Header */}
      <PageHeader
        backTo="/products"
        entityType="pieza"
        entityId={p.id as string}
        imageAlt={String(p.internal_code || '')}
        imageSize="sm"
        title={<span className="font-mono">{String(p.internal_code || '')}</span>}
        subtitle={<>{String(p.name || '')} {p.customer_part_number ? `| ${t('productDetail.customerRef')}: ${p.customer_part_number}` : ''}</>}
        badges={<>
          <Badge value={String(p.status || '')} />
          {p.product_family ? <span className="text-sm text-gray-600 dark:text-gray-300 bg-gray-100 px-2 py-0.5 rounded">{String(p.product_family)}</span> : null}
        </>}
        actions={<Button variant="secondary" icon={<Edit size={16} />} size="sm" onClick={() => setShowEditModal(true)}>{t('common.edit')}</Button>}
      />

      {/* Tabs */}
      <div className="flex gap-1 bg-gray-100 p-1 rounded-lg overflow-x-auto">
        {tabs.map(tb => (
          <button
            key={tb.key}
            onClick={() => setTab(tb.key)}
            className={`flex items-center gap-2 px-4 py-2 rounded-md text-sm font-medium transition-colors whitespace-nowrap ${
              tab === tb.key ? 'bg-white text-paver-blue shadow-sm' : 'text-gray-600 dark:text-gray-300 hover:text-gray-700'
            }`}
          >
            <tb.icon size={16} />
            {tb.label}
          </button>
        ))}
      </div>

      {/* Tab Content */}
      {tab === 'general' && (
        <div className="grid grid-cols-1 lg:grid-cols-2 gap-4">
          <Card>
            <h3 className="font-semibold text-gray-700 mb-3">{t('productDetail.productData')}</h3>
            <dl className="grid grid-cols-2 gap-x-4 gap-y-2 text-sm">
              <dt className="text-gray-600 dark:text-gray-300">{t('productDetail.internalCode')}</dt>
              <dd className="font-mono font-semibold">{String(p.internal_code || '-')}</dd>
              <dt className="text-gray-600 dark:text-gray-300">{t('productDetail.name')}</dt>
              <dd>{String(p.name || '-')}</dd>
              <dt className="text-gray-600 dark:text-gray-300">{t('productDetail.family')}</dt>
              <dd>{String(p.product_family || '-')}</dd>
              <dt className="text-gray-600 dark:text-gray-300">{t('productDetail.status')}</dt>
              <dd><Badge value={String(p.status || '')} /></dd>
              <dt className="text-gray-600 dark:text-gray-300">{t('productDetail.company')}</dt>
              <dd>{String(p.company_name || `C${p.company_id}`)}</dd>
              <dt className="text-gray-600 dark:text-gray-300">{t('productDetail.customerRef')}</dt>
              <dd className="font-mono">{String(p.customer_part_number || '-')}</dd>
              <dt className="text-gray-600 dark:text-gray-300">{t('productDetail.project')}</dt>
              <dd>{String(p.project_reference || '-')}</dd>
            </dl>
          </Card>

          {fichaData && (
            <Card>
              <h3 className="font-semibold text-gray-700 mb-3">{t('productDetail.lifeFile')}</h3>
              <dl className="grid grid-cols-2 gap-x-4 gap-y-2 text-sm">
                <dt className="text-gray-600 dark:text-gray-300">{t('productDetail.activeVersion')}</dt>
                <dd className="font-mono">{String((fichaData as Record<string, unknown>).active_version || '-')}</dd>
                <dt className="text-gray-600 dark:text-gray-300">{t('productDetail.changeLevel')}</dt>
                <dd>{String((fichaData as Record<string, unknown>).change_level || '-')}</dd>
                <dt className="text-gray-600 dark:text-gray-300">{t('productDetail.grossWeight')}</dt>
                <dd>{(fichaData as Record<string, unknown>).weight_gross_kg ? `${(fichaData as Record<string, unknown>).weight_gross_kg} kg` : '-'}</dd>
                <dt className="text-gray-600 dark:text-gray-300">{t('productDetail.netWeight')}</dt>
                <dd>{(fichaData as Record<string, unknown>).weight_net_kg ? `${(fichaData as Record<string, unknown>).weight_net_kg} kg` : '-'}</dd>
                <dt className="text-gray-600 dark:text-gray-300">{t('productDetail.piecesPerStroke')}</dt>
                <dd>{String((fichaData as Record<string, unknown>).pieces_per_stroke || '-')}</dd>
                <dt className="text-gray-600 dark:text-gray-300">{t('productDetail.primaryDie')}</dt>
                <dd className="font-mono">{String((fichaData as Record<string, unknown>).primary_die || '-')}</dd>
              </dl>
            </Card>
          )}

          {p.notes ? (
            <Card className="lg:col-span-2">
              <h3 className="font-semibold text-gray-700 mb-2">{t('productDetail.notes')}</h3>
              <p className="text-sm text-gray-600 whitespace-pre-wrap">{String(p.notes)}</p>
            </Card>
          ) : null}
        </div>
      )}

      {tab === 'engineering' && (
        <div className="space-y-3">
          <div className="flex items-center justify-between">
            <h3 className="font-semibold text-gray-700">{t('productDetail.levels', 'Niveles de la pieza')}</h3>
            <Button size="sm" icon={<Plus size={14} />} onClick={() => setShowVersionModal(true)}>{t('productDetail.newLevel', 'Nuevo nivel')}</Button>
          </div>
          {levelsData.length === 0 && (
            <Card><p className="text-sm text-gray-500 dark:text-gray-400 text-center py-8">{t('productDetail.noLevels', 'No hay niveles definidos. Crea el primer nivel para empezar.')}</p></Card>
          )}
          {levelsData.map((lv) => {
            const vid = String(lv.version_id)
            const isExpanded = expandedLevel === vid
            const isCurrent = !!lv.is_current
            const hasQuotation = !!lv.quotation_id
            const originColors: Record<string, string> = {
              paver: 'bg-blue-100 text-blue-700',
              customer: 'bg-amber-100 text-amber-700',
              regulatory: 'bg-red-100 text-red-700',
              cost_optimization: 'bg-green-100 text-green-700',
            }
            return (
              <Card key={vid} className={isCurrent ? 'ring-2 ring-blue-400' : ''}>
                {/* Header row — clickable */}
                <button
                  type="button"
                  onClick={() => setExpandedLevel(isExpanded ? null : vid)}
                  className="w-full flex items-center gap-3 text-left"
                >
                  {isExpanded ? <ChevronDown size={16} className="text-gray-500 dark:text-gray-400 flex-shrink-0" /> : <ChevronRight size={16} className="text-gray-500 dark:text-gray-400 flex-shrink-0" />}
                  <span className="font-mono font-bold text-lg">{String(lv.change_level || `v${lv.version_number}`)}</span>
                  {isCurrent && <span className="text-xs bg-blue-500 text-white px-2 py-0.5 rounded-full">{t('productDetail.current', 'Actual')}</span>}
                  <Badge value={String(lv.approval_status || '')} />
                  {!!lv.change_origin && (
                    <span className={`text-xs px-2 py-0.5 rounded ${originColors[String(lv.change_origin)] || 'bg-gray-100 text-gray-600'}`}>
                      {String(lv.change_origin) === 'paver' ? 'Paver' : String(lv.change_origin) === 'customer' ? 'Cliente' : String(lv.change_origin)}
                    </span>
                  )}
                  {hasQuotation && <span className="text-xs bg-green-100 text-green-700 px-2 py-0.5 rounded flex items-center gap-1"><DollarSign size={10} />{t('productDetail.quoted', 'Cotizado')}</span>}
                  {!!(lv.die_cost_delta_eur || lv.piece_price_delta_eur) && (
                    <span className="text-xs text-orange-600 flex items-center gap-1"><AlertTriangle size={10} />{t('productDetail.priceImpact', 'Impacto precio')}</span>
                  )}
                  <span className="ml-auto text-xs text-gray-500 dark:text-gray-400">{lv.version_created_at ? new Date(String(lv.version_created_at)).toLocaleDateString('es-ES') : ''}</span>
                </button>

                {/* Expanded detail */}
                {isExpanded && (
                  <div className="mt-4 border-t pt-4 space-y-4">
                    {/* Row 1: Cambio */}
                    {!!(lv.change_reason || lv.ecn_number) && (
                      <div className="bg-gray-50 rounded-lg p-3">
                        <h4 className="text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase mb-1">{t('productDetail.changeReason', 'Motivo del cambio')}</h4>
                        <p className="text-sm text-gray-700">{String(lv.change_reason || '-')}</p>
                        {!!lv.ecn_number && <p className="text-xs text-gray-600 dark:text-gray-300 mt-1">ECN: <span className="font-mono">{String(lv.ecn_number)}</span></p>}
                      </div>
                    )}

                    {/* Row 2: Datos técnicos + Material */}
                    <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
                      <div>
                        <h4 className="text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase mb-2">{t('productDetail.technicalData', 'Datos técnicos')}</h4>
                        <dl className="grid grid-cols-2 gap-x-3 gap-y-1 text-sm">
                          <dt className="text-gray-600 dark:text-gray-300">{t('productDetail.grossWeight', 'Peso bruto')}</dt>
                          <dd>{lv.weight_gross_gr ? `${(Number(lv.weight_gross_gr) / 1000).toFixed(3)} kg` : '-'}</dd>
                          <dt className="text-gray-600 dark:text-gray-300">{t('productDetail.netWeight', 'Peso neto')}</dt>
                          <dd>{lv.weight_net_gr ? `${(Number(lv.weight_net_gr) / 1000).toFixed(3)} kg` : '-'}</dd>
                          <dt className="text-gray-600 dark:text-gray-300">{t('productDetail.validFrom', 'Válido desde')}</dt>
                          <dd>{lv.valid_from ? new Date(String(lv.valid_from)).toLocaleDateString('es-ES') : '-'}</dd>
                          {!!lv.drawing_url && <>
                            <dt className="text-gray-600 dark:text-gray-300">{t('productDetail.drawing', 'Plano')}</dt>
                            <dd><a href={String(lv.drawing_url)} target="_blank" rel="noreferrer" className="text-blue-600 hover:underline text-xs">{t('productDetail.viewDrawing')}</a></dd>
                          </>}
                          {!!lv.cad_file_url && <>
                            <dt className="text-gray-600 dark:text-gray-300">CAD</dt>
                            <dd><a href={String(lv.cad_file_url)} target="_blank" rel="noreferrer" className="text-blue-600 hover:underline text-xs">Ver CAD</a></dd>
                          </>}
                        </dl>
                      </div>
                      <div>
                        <h4 className="text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase mb-2">{t('productDetail.rawMaterial', 'Materia prima')}</h4>
                        {lv.material_norm ? (
                          <dl className="grid grid-cols-2 gap-x-3 gap-y-1 text-sm">
                            <dt className="text-gray-600 dark:text-gray-300">{t('productDetail.material', 'Material')}</dt>
                            <dd>{String(lv.material_grade || lv.material_norm)}</dd>
                            <dt className="text-gray-600 dark:text-gray-300">{t('productDetail.thickness', 'Espesor')}</dt>
                            <dd>{lv.thickness_mm ? `${String(lv.thickness_mm)} mm` : '-'}</dd>
                            <dt className="text-gray-600 dark:text-gray-300">{t('productDetail.width', 'Ancho')}</dt>
                            <dd>{lv.width_mm ? `${String(lv.width_mm)} mm` : '-'}</dd>
                            {!!lv.coating && <>
                              <dt className="text-gray-600 dark:text-gray-300">{t('productDetail.coating', 'Recubrimiento')}</dt>
                              <dd>{String(lv.coating)}</dd>
                            </>}
                            {!!lv.cost_eur_per_kg && <>
                              <dt className="text-gray-600 dark:text-gray-300">{t('productDetail.costPerKg', 'Coste/kg')}</dt>
                              <dd>{Number(lv.cost_eur_per_kg).toFixed(4)} €</dd>
                            </>}
                          </dl>
                        ) : (
                          <p className="text-sm text-gray-500 dark:text-gray-400 italic">{t('productDetail.noMaterialDefined', 'Sin material definido')}</p>
                        )}
                      </div>
                    </div>

                    {/* Row 3: Cotización + Troquel */}
                    <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
                      <div>
                        <h4 className="text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase mb-2">{t('productDetail.quotation', 'Cotización')}</h4>
                        {hasQuotation ? (
                          <dl className="grid grid-cols-2 gap-x-3 gap-y-1 text-sm">
                            <dt className="text-gray-600 dark:text-gray-300">{t('productDetail.quotationNumber', 'Nº Oferta')}</dt>
                            <dd>
                              <EntityLink type="quotation" id={String(lv.quotation_id)} label={String(lv.quotation_number || '-')} />
                            </dd>
                            <dt className="text-gray-600 dark:text-gray-300">{t('common.status', 'Estado')}</dt>
                            <dd><Badge value={String(lv.quotation_status || '')} /></dd>
                            <dt className="text-gray-600 dark:text-gray-300">{t('productDetail.diePrice', 'Precio troquel')}</dt>
                            <dd className="font-semibold">{lv.die_price_eur ? `${Number(lv.die_price_eur).toLocaleString('es-ES')} €` : '-'}</dd>
                            <dt className="text-gray-600 dark:text-gray-300">{t('productDetail.unitPrice', 'Precio/pieza')}</dt>
                            <dd className="font-semibold">{lv.unit_price_eur ? `${Number(lv.unit_price_eur).toFixed(4)} €` : '-'}</dd>
                            <dt className="text-gray-600 dark:text-gray-300">{t('productDetail.minimumLot', 'Lote mínimo')}</dt>
                            <dd>{lv.minimum_lot ? Number(lv.minimum_lot).toLocaleString('es-ES') : '-'}</dd>
                          </dl>
                        ) : (
                          <div className="text-sm text-gray-500 dark:text-gray-400 italic">
                            <p>{t('productDetail.noQuotation', 'Sin oferta vinculada')}</p>
                            <button
                              onClick={() => window.open(`/commercial/quotation-editor?product_version_id=${vid}`, '_blank')}
                              className="mt-2 text-blue-600 hover:underline flex items-center gap-1"
                            >
                              <Plus size={12} /> {t('productDetail.createQuotation', 'Crear oferta para este nivel')}
                            </button>
                          </div>
                        )}
                      </div>
                      <div>
                        <h4 className="text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase mb-2">{t('productDetail.die', 'Troquel')}</h4>
                        {lv.die_id ? (
                          <dl className="grid grid-cols-2 gap-x-3 gap-y-1 text-sm">
                            <dt className="text-gray-600 dark:text-gray-300">{t('productDetail.dieNumber', 'Nº Troquel')}</dt>
                            <dd>
                              <EntityLink type="die" id={String(lv.die_id)} label={String(lv.die_number || '-')} />
                            </dd>
                            {!!lv.die_title && <>
                              <dt className="text-gray-600 dark:text-gray-300">{t('productDetail.dieTitle', 'Título')}</dt>
                              <dd>{String(lv.die_title)}</dd>
                            </>}
                            <dt className="text-gray-600 dark:text-gray-300">{t('productDetail.cavities', 'Cavidades')}</dt>
                            <dd>{String(lv.cavities || '-')}</dd>
                            <dt className="text-gray-600 dark:text-gray-300">{t('productDetail.piecesPerStroke', 'Pz/golpe')}</dt>
                            <dd>{String(lv.pieces_per_stroke || '-')}</dd>
                            <dt className="text-gray-600 dark:text-gray-300">SPM</dt>
                            <dd>{String(lv.target_spm || '-')}</dd>
                          </dl>
                        ) : (
                          <p className="text-sm text-gray-500 dark:text-gray-400 italic">{t('productDetail.noDieAssigned', 'Sin troquel asignado')}</p>
                        )}
                      </div>
                    </div>

                    {/* Row 4: Impacto económico (si hay deltas) */}
                    {(!!lv.die_impact_notes || !!lv.price_impact_notes || !!lv.die_cost_delta_eur || !!lv.piece_price_delta_eur) && (
                      <div className="bg-orange-50 border border-orange-200 rounded-lg p-3">
                        <h4 className="text-xs font-semibold text-orange-700 uppercase mb-2">{t('productDetail.economicImpact', 'Impacto económico del cambio')}</h4>
                        <div className="grid grid-cols-2 md:grid-cols-4 gap-3 text-sm">
                          {!!lv.die_cost_delta_eur && (
                            <div>
                              <span className="text-gray-600 dark:text-gray-300 text-xs">{t('productDetail.dieCostDelta', 'Delta troquel')}</span>
                              <p className={`font-semibold ${Number(lv.die_cost_delta_eur) > 0 ? 'text-red-600' : 'text-green-600'}`}>
                                {Number(lv.die_cost_delta_eur) > 0 ? '+' : ''}{Number(lv.die_cost_delta_eur).toLocaleString('es-ES')} €
                              </p>
                            </div>
                          )}
                          {!!lv.piece_price_delta_eur && (
                            <div>
                              <span className="text-gray-600 dark:text-gray-300 text-xs">{t('productDetail.piecePriceDelta', 'Delta pieza')}</span>
                              <p className={`font-semibold ${Number(lv.piece_price_delta_eur) > 0 ? 'text-red-600' : 'text-green-600'}`}>
                                {Number(lv.piece_price_delta_eur) > 0 ? '+' : ''}{Number(lv.piece_price_delta_eur).toFixed(4)} €/pz
                              </p>
                            </div>
                          )}
                        </div>
                        {!!lv.die_impact_notes && <p className="text-sm text-gray-700 mt-2"><strong>{t('productDetail.dieImpact', 'Troquel')}:</strong> {String(lv.die_impact_notes)}</p>}
                        {!!lv.price_impact_notes && <p className="text-sm text-gray-700 mt-1"><strong>{t('productDetail.priceImpactDetail', 'Precio')}:</strong> {String(lv.price_impact_notes)}</p>}
                      </div>
                    )}
                  </div>
                )}
              </Card>
            )
          })}
        </div>
      )}

      {tab === 'material' && (
        <Card>
          <h3 className="font-semibold text-gray-700 mb-3">{t('productDetail.rawMaterialByVersion')}</h3>
          {((versions as Record<string, unknown>[] | undefined) || []).map((v: Record<string, unknown>) => (
            <div key={String(v.id)} className="mb-4 p-3 bg-gray-50 rounded-lg">
              <h4 className="font-mono font-semibold text-sm mb-2">
                {t('productDetail.version')} {String(v.version_code)} — {String(v.change_level || '')}
              </h4>
              {v.raw_material ? (
                <dl className="grid grid-cols-3 gap-x-4 gap-y-1 text-sm">
                  <dt className="text-gray-600 dark:text-gray-300">{t('productDetail.material')}</dt>
                  <dd className="col-span-2">{String((v.raw_material as Record<string, unknown>).material_grade || '-')}</dd>
                  <dt className="text-gray-600 dark:text-gray-300">{t('productDetail.format')}</dt>
                  <dd className="col-span-2">{String((v.raw_material as Record<string, unknown>).format_type || '-')} {(v.raw_material as Record<string, unknown>).diameter_mm ? `Ø${(v.raw_material as Record<string, unknown>).diameter_mm}mm` : ''}</dd>
                  <dt className="text-gray-600 dark:text-gray-300">{t('productDetail.slugWeight')}</dt>
                  <dd className="col-span-2">{(v.raw_material as Record<string, unknown>).slug_weight_kg ? `${(v.raw_material as Record<string, unknown>).slug_weight_kg} kg` : '-'}</dd>
                </dl>
              ) : (
                <p className="text-sm text-gray-500 dark:text-gray-400 italic">{t('productDetail.noRawMaterialDefined')}</p>
              )}
            </div>
          ))}
          {((versions as Record<string, unknown>[] | undefined) || []).length === 0 && (
            <p className="text-sm text-gray-500 dark:text-gray-400 italic text-center py-4">{t('productDetail.createVersionFirst')}</p>
          )}
        </Card>
      )}

      {tab === 'packaging' && (
        <Card>
          <div className="flex items-center justify-between mb-3">
            <h3 className="font-semibold text-gray-700">{t('productDetail.packagingSpecs')}</h3>
          </div>
          <Table
            columns={packColumns}
            data={(packaging as Record<string, unknown>[] | undefined) || []}
            emptyMessage={t('productDetail.noPackagingSpecs')}
          />
        </Card>
      )}

      {tab === 'dies' && (
        <Card>
          <div className="flex items-center justify-between mb-3">
            <h3 className="font-semibold text-gray-700">{t('productDetail.dieMap')}</h3>
          </div>
          <Table
            columns={dieMapColumns}
            data={(dieMap as Record<string, unknown>[] | undefined) || []}
            emptyMessage={t('productDetail.noDiesAssigned')}
            onRowClick={(row) => row.die_id ? navigate(`/dies/${row.die_id}`) : undefined}
          />
        </Card>
      )}

      {tab === 'timeline' && (
        <Card>
          <h3 className="font-semibold text-gray-700 mb-3">{t('productDetail.timeline')}</h3>
          <p className="text-sm text-gray-600 dark:text-gray-300 mb-4">
            {t('productDetail.timelineHelp')}
          </p>
          <TimelineViewer productId={id!} />
        </Card>
      )}

      {/* Edit Modal */}
      {showEditModal && (
        <EditProductModal
          product={p}
          onClose={() => setShowEditModal(false)}
          onSave={(data) => {
            updateProduct.mutate({ id: id!, data }, { onSuccess: () => setShowEditModal(false) })
          }}
          isLoading={updateProduct.isPending}
        />
      )}

      {/* New Version Modal */}
      {showVersionModal && (
        <NewVersionModal
          onClose={() => setShowVersionModal(false)}
          onSave={(data) => {
            createVersion.mutate({ productId: id!, data }, { onSuccess: () => setShowVersionModal(false) })
          }}
          isLoading={createVersion.isPending}
        />
      )}
    </div>
  )
}


// ── Sub-components ──

function TimelineViewer({ productId }: { productId: string }) {
  const { t } = useTranslation()
  const [dateStr, setDateStr] = useState('')
  const { data: snapshot, isLoading } = useProductTimeline(dateStr ? productId : '', dateStr)

  return (
    <div className="space-y-3">
      <div className="flex items-center gap-3">
        <input
          type="date"
          value={dateStr}
          onChange={e => setDateStr(e.target.value)}
          className="border rounded px-3 py-1.5 text-sm"
          max={new Date().toISOString().split('T')[0]}
        />
        {dateStr && <span className="text-xs text-gray-600 dark:text-gray-300">{t('productDetail.showingStatusAtDate', { date: new Date(dateStr).toLocaleDateString('es-ES') })}</span>}
      </div>
      {isLoading && <div className="animate-pulse h-32 bg-gray-100 rounded" />}
      {snapshot && (
        <div className="bg-amber-50 border border-amber-200 rounded-lg p-4">
          <h4 className="font-semibold text-amber-800 mb-2">{t('productDetail.statusAtDate', { date: new Date(dateStr).toLocaleDateString('es-ES') })}</h4>
          <pre className="text-xs text-gray-700 overflow-x-auto">{JSON.stringify(snapshot, null, 2)}</pre>
        </div>
      )}
    </div>
  )
}


function EditProductModal({ product, onClose, onSave, isLoading }: {
  product: Record<string, unknown>
  onClose: () => void
  onSave: (data: Record<string, unknown>) => void
  isLoading: boolean
}) {
  const { t } = useTranslation()
  const [name, setName] = useState(String(product.name || ''))
  const [family, setFamily] = useState(String(product.product_family || ''))
  const [status, setStatus] = useState(String(product.status || 'development'))
  const [custPart, setCustPart] = useState(String(product.customer_part_number || ''))
  const [project, setProject] = useState(String(product.project_reference || ''))
  const [notes, setNotes] = useState(String(product.notes || ''))

  return (
    <div className="fixed inset-0 z-50 bg-black/50 flex items-center justify-center p-4">
      <div className="bg-white rounded-xl shadow-xl max-w-lg w-full p-6 space-y-4">
        <div className="flex items-center justify-between">
          <h2 className="text-lg font-bold text-gray-800">{t('productDetail.editProduct')}</h2>
          <button onClick={onClose} className="text-gray-500 dark:text-gray-400 hover:text-gray-600" aria-label={t('common.close')}><X size={20} /></button>
        </div>
        <div className="grid grid-cols-2 gap-3">
          <label className="col-span-2">
            <span className="text-sm text-gray-600">{t('productDetail.name')}</span>
            <input className="w-full border rounded px-3 py-1.5 text-sm mt-1" value={name} onChange={e => setName(e.target.value)} />
          </label>
          <label>
            <span className="text-sm text-gray-600">{t('productDetail.family')}</span>
            <input className="w-full border rounded px-3 py-1.5 text-sm mt-1" value={family} onChange={e => setFamily(e.target.value)} />
          </label>
          <label>
            <span className="text-sm text-gray-600">{t('productDetail.status')}</span>
            <select className="w-full border rounded px-3 py-1.5 text-sm mt-1" value={status} onChange={e => setStatus(e.target.value)}>
              <option value="development">{t('productDetail.statusDevelopment')}</option>
              <option value="prototype">{t('productDetail.statusPrototype')}</option>
              <option value="pre_series">{t('productDetail.statusPreSeries')}</option>
              <option value="active">{t('productDetail.statusActive')}</option>
              <option value="obsolete">{t('productDetail.statusObsolete')}</option>
            </select>
          </label>
          <label>
            <span className="text-sm text-gray-600">{t('productDetail.customerRef')}</span>
            <input className="w-full border rounded px-3 py-1.5 text-sm mt-1" value={custPart} onChange={e => setCustPart(e.target.value)} />
          </label>
          <label>
            <span className="text-sm text-gray-600">{t('productDetail.project')}</span>
            <input className="w-full border rounded px-3 py-1.5 text-sm mt-1" value={project} onChange={e => setProject(e.target.value)} />
          </label>
          <label className="col-span-2">
            <span className="text-sm text-gray-600">{t('productDetail.notes')}</span>
            <textarea className="w-full border rounded px-3 py-1.5 text-sm mt-1" rows={3} value={notes} onChange={e => setNotes(e.target.value)} />
          </label>
        </div>
        <div className="flex justify-end gap-2">
          <Button variant="secondary" size="sm" onClick={onClose}>{t('common.cancel')}</Button>
          <Button size="sm" icon={<Save size={14} />} onClick={() => onSave({
            name, product_family: family || null, status, customer_part_number: custPart || null,
            project_reference: project || null, notes: notes || null,
          })} disabled={isLoading}>
            {isLoading ? t('productDetail.saving') : t('common.save')}
          </Button>
        </div>
      </div>
    </div>
  )
}


function NewVersionModal({ onClose, onSave, isLoading }: {
  onClose: () => void
  onSave: (data: Record<string, unknown>) => void
  isLoading: boolean
}) {
  const { t } = useTranslation()
  const [changeLevel, setChangeLevel] = useState('')
  const [changeOrigin, setChangeOrigin] = useState('paver')
  const [changeReason, setChangeReason] = useState('')
  const [ecnNumber, setEcnNumber] = useState('')
  const [weightGross, setWeightGross] = useState('')
  const [weightNet, setWeightNet] = useState('')
  const [dieImpact, setDieImpact] = useState('')
  const [priceImpact, setPriceImpact] = useState('')
  const [dieCostDelta, setDieCostDelta] = useState('')
  const [piecePriceDelta, setPiecePriceDelta] = useState('')

  const inputClass = "w-full border rounded px-3 py-1.5 text-sm mt-1"

  return (
    <div className="fixed inset-0 z-50 bg-black/50 flex items-center justify-center p-4">
      <div className="bg-white rounded-xl shadow-xl max-w-2xl w-full p-6 space-y-4 max-h-[90vh] overflow-y-auto">
        <div className="flex items-center justify-between">
          <h2 className="text-lg font-bold text-gray-800">{t('productDetail.newLevel', 'Nuevo nivel')}</h2>
          <button onClick={onClose} className="text-gray-500 dark:text-gray-400 hover:text-gray-600" aria-label={t('common.close')}><X size={20} /></button>
        </div>

        {/* Identificación */}
        <div className="grid grid-cols-3 gap-3">
          <label>
            <span className="text-sm text-gray-600">{t('productDetail.changeLevel', 'Nivel')}</span>
            <input className={inputClass} value={changeLevel} onChange={e => setChangeLevel(e.target.value)} placeholder="A, B, C..." />
          </label>
          <label>
            <span className="text-sm text-gray-600">{t('productDetail.changeOrigin', 'Origen')}</span>
            <select className={inputClass} value={changeOrigin} onChange={e => setChangeOrigin(e.target.value)}>
              <option value="paver">Paver</option>
              <option value="customer">{t('productDetail.originCustomer', 'Cliente')}</option>
              <option value="regulatory">{t('productDetail.originRegulatory', 'Normativa')}</option>
              <option value="cost_optimization">{t('productDetail.originCost', 'Optimización coste')}</option>
            </select>
          </label>
          <label>
            <span className="text-sm text-gray-600">ECN</span>
            <input className={inputClass} value={ecnNumber} onChange={e => setEcnNumber(e.target.value)} placeholder="ECN-2026-001" />
          </label>
        </div>

        {/* Motivo del cambio */}
        <label>
          <span className="text-sm text-gray-600">{t('productDetail.changeReason', 'Motivo del cambio')}</span>
          <textarea className={`${inputClass} resize-none`} rows={2} value={changeReason} onChange={e => setChangeReason(e.target.value)}
            placeholder={t('productDetail.changeReasonPlaceholder', 'Describir qué cambió y por qué...')} />
        </label>

        {/* Datos técnicos */}
        <div className="grid grid-cols-2 gap-3">
          <label>
            <span className="text-sm text-gray-600">{t('productDetail.grossWeightKg', 'Peso bruto (kg)')}</span>
            <input type="number" step="0.001" className={inputClass} value={weightGross} onChange={e => setWeightGross(e.target.value)} />
          </label>
          <label>
            <span className="text-sm text-gray-600">{t('productDetail.netWeightKg', 'Peso neto (kg)')}</span>
            <input type="number" step="0.001" className={inputClass} value={weightNet} onChange={e => setWeightNet(e.target.value)} />
          </label>
        </div>

        {/* Impacto económico */}
        <div className="border-t pt-3">
          <h3 className="text-sm font-semibold text-gray-600 mb-2">{t('productDetail.economicImpact', 'Impacto económico')}</h3>
          <div className="grid grid-cols-2 gap-3">
            <label>
              <span className="text-sm text-gray-600">{t('productDetail.dieCostDelta', 'Delta coste troquel (€)')}</span>
              <input type="number" step="0.01" className={inputClass} value={dieCostDelta} onChange={e => setDieCostDelta(e.target.value)} placeholder="+5000 o -2000" />
            </label>
            <label>
              <span className="text-sm text-gray-600">{t('productDetail.piecePriceDelta', 'Delta precio pieza (€/pz)')}</span>
              <input type="number" step="0.0001" className={inputClass} value={piecePriceDelta} onChange={e => setPiecePriceDelta(e.target.value)} placeholder="+0.02 o -0.005" />
            </label>
          </div>
          <label className="mt-2 block">
            <span className="text-sm text-gray-600">{t('productDetail.dieImpact', 'Impacto en troquel')}</span>
            <input className={inputClass} value={dieImpact} onChange={e => setDieImpact(e.target.value)} placeholder={t('productDetail.dieImpactPlaceholder', 'Ej: Modificar punzón estación 5')} />
          </label>
          <label className="mt-2 block">
            <span className="text-sm text-gray-600">{t('productDetail.priceImpactDetail', 'Impacto en precio')}</span>
            <input className={inputClass} value={priceImpact} onChange={e => setPriceImpact(e.target.value)} placeholder={t('productDetail.priceImpactPlaceholder', 'Ej: +0.02€/pz por tolerancia más estricta')} />
          </label>
        </div>

        <div className="flex justify-end gap-2 pt-2">
          <Button variant="secondary" size="sm" onClick={onClose}>{t('common.cancel')}</Button>
          <Button size="sm" icon={<Save size={14} />} onClick={() => onSave({
            change_level: changeLevel || null,
            valid_from: new Date().toISOString().split('T')[0],
            change_origin: changeOrigin,
            change_reason: changeReason || null,
            ecn_number: ecnNumber || null,
            weight_gross_gr: weightGross ? parseFloat(weightGross) * 1000 : null,
            weight_net_gr: weightNet ? parseFloat(weightNet) * 1000 : null,
            die_impact_notes: dieImpact || null,
            price_impact_notes: priceImpact || null,
            die_cost_delta_eur: dieCostDelta ? parseFloat(dieCostDelta) : null,
            piece_price_delta_eur: piecePriceDelta ? parseFloat(piecePriceDelta) : null,
          })} disabled={isLoading || !changeLevel}>
            {isLoading ? t('productDetail.creating') : t('productDetail.createLevel', 'Crear nivel')}
          </Button>
        </div>
      </div>
    </div>
  )
}
