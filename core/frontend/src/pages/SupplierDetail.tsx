/**
 * SupplierDetail — PaverBD
 * Detalle completo de proveedor con 6 tabs:
 * Info General | Servicios | Materiales | Valoraciones | Incidencias | ESG
 */
import { useState } from 'react'
import { useParams, useNavigate } from 'react-router-dom'
import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query'
import { useTranslation } from 'react-i18next'
import { suppliersApi, getErrorMessage } from '../services/api'
import {
  Building2, ArrowLeft, Star, Shield, Package, Leaf,
  AlertTriangle, Save, Plus, X, Wrench,
} from 'lucide-react'

type Tab = 'info' | 'services' | 'materials' | 'ratings' | 'incidents' | 'esg'

const SERVICE_CATEGORIES = [
  'tratamiento_termico', 'recubrimiento', 'mecanizado_fresa', 'mecanizado_torno',
  'edm_hilo', 'edm_penetracion', 'rectificado', 'metrologia', 'ensayos',
]

const SEVERITY_OPTIONS = ['low', 'medium', 'high', 'critical']

const typeBadge: Record<string, string> = {
  manufacturer: 'bg-blue-100 text-blue-700',
  subcontractor: 'bg-purple-100 text-purple-700',
  distributor: 'bg-amber-100 text-amber-700',
}

function RatingStars({ score }: { score: number | null }) {
  if (!score) return <span className="text-gray-500 dark:text-gray-400 text-xs">-</span>
  const full = Math.floor(score)
  const half = score - full >= 0.5
  return (
    <span className="flex items-center gap-0.5" title={`${score.toFixed(1)}/5`}>
      {Array.from({ length: 5 }).map((_, i) => (
        <Star
          key={i}
          size={14}
          className={
            i < full ? 'text-yellow-500 fill-yellow-500' :
            i === full && half ? 'text-yellow-500 fill-yellow-200' :
            'text-gray-300'
          }
        />
      ))}
      <span className="ml-1 text-xs text-gray-600">{score.toFixed(1)}</span>
    </span>
  )
}

function ScoreBar({ label, value }: { label: string; value: number | null }) {
  const v = value != null ? Number(value) : 0
  const pct = Math.min(100, (v / 5) * 100)
  const color = v >= 4 ? 'bg-green-500' : v >= 3 ? 'bg-yellow-500' : v >= 2 ? 'bg-orange-500' : 'bg-red-500'
  return (
    <div className="flex items-center gap-2 text-xs">
      <span className="w-28 text-gray-600">{label}</span>
      <div className="flex-1 bg-gray-200 rounded-full h-2">
        <div className={`h-2 rounded-full ${color}`} style={{ width: `${pct}%` }} />
      </div>
      <span className="w-8 text-right font-semibold">{v > 0 ? v.toFixed(1) : '-'}</span>
    </div>
  )
}

export default function SupplierDetail() {
  const { t } = useTranslation()
  const { id } = useParams<{ id: string }>()
  const navigate = useNavigate()
  const qc = useQueryClient()
  const [tab, setTab] = useState<Tab>('info')

  const { data: supplier, isLoading } = useQuery({
    queryKey: ['supplier', id],
    queryFn: () => suppliersApi.get(id!),
    enabled: !!id && id !== 'new',
  })

  // ── New supplier mode ──
  const isNew = id === 'new'
  const [newForm, setNewForm] = useState({
    code: '', name: '', supplier_type: 'manufacturer', tax_id: '',
    country_code: 'ES', contact_name: '', contact_email: '', contact_phone: '',
    address_line1: '', city: '', postal_code: '', payment_terms_days: 30,
    lead_time_days: 0, website: '', notes: '', is_homologated: false,
  })

  const createMut = useMutation({
    mutationFn: (data: Record<string, unknown>) => suppliersApi.create(data),
    onSuccess: (res) => {
      qc.invalidateQueries({ queryKey: ['suppliers'] })
      navigate(res?.id ? `/suppliers/${res.id}` : '/suppliers')
    },
    onError: (err) => alert(getErrorMessage(err)),
  })

  if (isNew) {
    return (
      <div className="space-y-4 max-w-2xl">
        <div className="flex items-center gap-3">
          <button onClick={() => navigate('/suppliers')} className="p-1 hover:bg-gray-100 rounded">
            <ArrowLeft size={20} />
          </button>
          <Building2 className="text-blue-600" size={24} />
          <h1 className="text-xl font-bold">{t('suppliers.new')}</h1>
        </div>
        <div className="bg-white rounded-lg border p-4 space-y-3">
          <div className="grid grid-cols-2 gap-3">
            <div>
              <label className="text-xs text-gray-600 dark:text-gray-300 block mb-1">{t('suppliers.code')} *</label>
              <input value={newForm.code} onChange={e => setNewForm(p => ({ ...p, code: e.target.value }))}
                className="w-full border rounded px-3 py-1.5 text-sm" placeholder="SUP-028" />
            </div>
            <div>
              <label className="text-xs text-gray-600 dark:text-gray-300 block mb-1">{t('suppliers.name')} *</label>
              <input value={newForm.name} onChange={e => setNewForm(p => ({ ...p, name: e.target.value }))}
                className="w-full border rounded px-3 py-1.5 text-sm" />
            </div>
            <div>
              <label className="text-xs text-gray-600 dark:text-gray-300 block mb-1">{t('suppliers.type')}</label>
              <select value={newForm.supplier_type} onChange={e => setNewForm(p => ({ ...p, supplier_type: e.target.value }))}
                className="w-full border rounded px-3 py-1.5 text-sm">
                <option value="manufacturer">{t('supplierDetail.manufacturer', 'Fabricante')}</option>
                <option value="subcontractor">{t('supplierDetail.subcontractor', 'Subcontratista')}</option>
                <option value="distributor">{t('supplierDetail.distributor', 'Distribuidor')}</option>
              </select>
            </div>
            <div>
              <label className="text-xs text-gray-600 dark:text-gray-300 block mb-1">{t('supplierDetail.taxId', 'NIF/CIF')}</label>
              <input value={newForm.tax_id} onChange={e => setNewForm(p => ({ ...p, tax_id: e.target.value }))}
                className="w-full border rounded px-3 py-1.5 text-sm" />
            </div>
            <div>
              <label className="text-xs text-gray-600 dark:text-gray-300 block mb-1">{t('suppliers.country')}</label>
              <input value={newForm.country_code} onChange={e => setNewForm(p => ({ ...p, country_code: e.target.value }))}
                className="w-full border rounded px-3 py-1.5 text-sm" placeholder="ES" maxLength={2} />
            </div>
            <div>
              <label className="text-xs text-gray-600 dark:text-gray-300 block mb-1">{t('suppliers.contact')}</label>
              <input value={newForm.contact_name} onChange={e => setNewForm(p => ({ ...p, contact_name: e.target.value }))}
                className="w-full border rounded px-3 py-1.5 text-sm" />
            </div>
            <div>
              <label className="text-xs text-gray-600 dark:text-gray-300 block mb-1">{t('common.email', 'Email')}</label>
              <input value={newForm.contact_email} onChange={e => setNewForm(p => ({ ...p, contact_email: e.target.value }))}
                className="w-full border rounded px-3 py-1.5 text-sm" type="email" />
            </div>
            <div>
              <label className="text-xs text-gray-600 dark:text-gray-300 block mb-1">{t('suppliers.phone')}</label>
              <input value={newForm.contact_phone} onChange={e => setNewForm(p => ({ ...p, contact_phone: e.target.value }))}
                className="w-full border rounded px-3 py-1.5 text-sm" />
            </div>
            <div className="col-span-2">
              <label className="text-xs text-gray-600 dark:text-gray-300 block mb-1">{t('suppliers.address')}</label>
              <input value={newForm.address_line1} onChange={e => setNewForm(p => ({ ...p, address_line1: e.target.value }))}
                className="w-full border rounded px-3 py-1.5 text-sm" />
            </div>
            <div>
              <label className="text-xs text-gray-600 dark:text-gray-300 block mb-1">{t('suppliers.city')}</label>
              <input value={newForm.city} onChange={e => setNewForm(p => ({ ...p, city: e.target.value }))}
                className="w-full border rounded px-3 py-1.5 text-sm" />
            </div>
            <div>
              <label className="text-xs text-gray-600 dark:text-gray-300 block mb-1">{t('suppliers.postalCode')}</label>
              <input value={newForm.postal_code} onChange={e => setNewForm(p => ({ ...p, postal_code: e.target.value }))}
                className="w-full border rounded px-3 py-1.5 text-sm" />
            </div>
            <div>
              <label className="text-xs text-gray-600 dark:text-gray-300 block mb-1">{t('supplierDetail.leadTimeDays', 'Lead time (días)')}</label>
              <input type="number" value={newForm.lead_time_days} onChange={e => setNewForm(p => ({ ...p, lead_time_days: +e.target.value }))}
                className="w-full border rounded px-3 py-1.5 text-sm" />
            </div>
            <div>
              <label className="text-xs text-gray-600 dark:text-gray-300 block mb-1">{t('supplierDetail.paymentTerms', 'Plazo pago (días)')}</label>
              <input type="number" value={newForm.payment_terms_days} onChange={e => setNewForm(p => ({ ...p, payment_terms_days: +e.target.value }))}
                className="w-full border rounded px-3 py-1.5 text-sm" />
            </div>
            <div className="col-span-2">
              <label className="text-xs text-gray-600 dark:text-gray-300 block mb-1">{t('suppliers.notes')}</label>
              <textarea value={newForm.notes} onChange={e => setNewForm(p => ({ ...p, notes: e.target.value }))}
                className="w-full border rounded px-3 py-1.5 text-sm" rows={2} />
            </div>
          </div>
          <div className="flex justify-end gap-2 pt-2">
            <button onClick={() => navigate('/suppliers')} className="px-4 py-2 border rounded-lg text-sm">
              {t('common.cancel')}
            </button>
            <button
              onClick={() => {
                if (!newForm.code || !newForm.name) return alert(t('supplierDetail.codeNameRequired', 'Código y nombre son obligatorios'))
                createMut.mutate(newForm)
              }}
              disabled={createMut.isPending}
              className="flex items-center gap-2 px-4 py-2 bg-blue-600 text-white rounded-lg text-sm hover:bg-blue-700 disabled:opacity-50"
            >
              <Save size={16} /> {t('common.save')}
            </button>
          </div>
        </div>
      </div>
    )
  }

  if (isLoading) return <div className="p-8 text-center text-gray-500 dark:text-gray-400">{t('common.loading', 'Cargando...')}</div>
  if (!supplier) return <div className="p-8 text-center text-red-500">{t('supplierDetail.notFound', 'Proveedor no encontrado')}</div>

  const tabs: { key: Tab; label: string; icon: React.ReactNode }[] = [
    { key: 'info', label: t('suppliers.tabInfo'), icon: <Building2 size={14} /> },
    { key: 'services', label: t('suppliers.tabServices'), icon: <Wrench size={14} /> },
    { key: 'materials', label: t('suppliers.tabMaterials'), icon: <Package size={14} /> },
    { key: 'ratings', label: t('suppliers.tabRatings'), icon: <Star size={14} /> },
    { key: 'incidents', label: t('suppliers.tabIncidents'), icon: <AlertTriangle size={14} /> },
    { key: 'esg', label: t('suppliers.tabEsg'), icon: <Leaf size={14} /> },
  ]

  return (
    <div className="space-y-4">
      {/* Header */}
      <div className="flex items-center gap-3">
        <button onClick={() => navigate('/suppliers')} className="p-1 hover:bg-gray-100 rounded">
          <ArrowLeft size={20} />
        </button>
        <Building2 className="text-blue-600" size={24} />
        <div className="flex-1">
          <div className="flex items-center gap-3">
            <h1 className="text-xl font-bold text-gray-900">{supplier.name}</h1>
            <span className="font-mono text-xs bg-gray-100 px-2 py-0.5 rounded">{supplier.code}</span>
            <span className={`px-2 py-0.5 rounded-full text-xs font-medium ${typeBadge[supplier.supplier_type] || 'bg-gray-100'}`}>
              {supplier.supplier_type}
            </span>
            {supplier.is_homologated && (
              <span className="flex items-center gap-1 text-xs text-green-700 bg-green-50 px-2 py-0.5 rounded-full">
                <Shield size={12} /> {t('supplierDetail.homologated', 'Homologado')}
              </span>
            )}
          </div>
          <div className="flex items-center gap-4 text-xs text-gray-600 dark:text-gray-300 mt-1">
            {supplier.contact_name && <span>{supplier.contact_name}</span>}
            {supplier.contact_email && <span>{supplier.contact_email}</span>}
            {supplier.contact_phone && <span>{supplier.contact_phone}</span>}
            {supplier.city && <span>{supplier.city}, {supplier.country_code}</span>}
          </div>
        </div>
        <RatingStars score={supplier.overall_score} />
      </div>

      {/* Score bars */}
      <div className="bg-white rounded-lg border p-3 grid grid-cols-2 md:grid-cols-4 gap-3">
        <ScoreBar label={t('supplierDetail.quality', 'Calidad')} value={supplier.quality_score} />
        <ScoreBar label={t('supplierDetail.delivery', 'Entrega')} value={supplier.delivery_score} />
        <ScoreBar label={t('supplierDetail.precio')} value={supplier.price_score} />
        <ScoreBar label={t('supplierDetail.global', 'Global')} value={supplier.overall_score} />
      </div>

      {/* Tabs */}
      <div className="flex flex-wrap gap-1 border-b">
        {tabs.map(tabItem => (
          <button key={tabItem.key} onClick={() => setTab(tabItem.key)}
            className={`flex items-center gap-1.5 px-4 py-2 text-sm font-medium rounded-t-lg transition-colors ${
              tab === tabItem.key ? 'bg-blue-50 text-blue-700 border-b-2 border-blue-600' : 'text-gray-600 dark:text-gray-300 hover:text-gray-700'
            }`}>
            {tabItem.icon} {tabItem.label}
          </button>
        ))}
      </div>

      {/* Tab Content */}
      {tab === 'info' && <InfoTab supplier={supplier} />}
      {tab === 'services' && <ServicesTab supplierId={id!} services={supplier.services || []} />}
      {tab === 'materials' && <MaterialsTab supplierId={id!} />}
      {tab === 'ratings' && <RatingsTab supplierId={id!} ratings={supplier.ratings || []} />}
      {tab === 'incidents' && <IncidentsTab supplierId={id!} incidents={supplier.incidents || []} />}
      {tab === 'esg' && <EsgTab esgScores={supplier.esg_scores || []} />}
    </div>
  )
}

// ── Tab: Info General ───────────────────────────────────────────────────────

function InfoTab({ supplier }: { supplier: Record<string, unknown> }) {
  const { t } = useTranslation()
  const qc = useQueryClient()
  const [editing, setEditing] = useState(false)
  const [form, setForm] = useState(supplier)

  const updateMut = useMutation({
    mutationFn: (data: Record<string, unknown>) => suppliersApi.update(supplier.id as string, data),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['supplier', supplier.id] })
      setEditing(false)
    },
    onError: (err) => alert(getErrorMessage(err)),
  })

  const Field = ({ label, field, type = 'text', span2 = false }: { label: string; field: string; type?: string; span2?: boolean }) => (
    <div className={span2 ? 'col-span-2' : ''}>
      <label className="text-xs text-gray-600 dark:text-gray-300 block mb-1">{label}</label>
      {editing ? (
        <input type={type} value={(form[field] as string) || ''}
          onChange={e => setForm(p => ({ ...p, [field]: type === 'number' ? +e.target.value : e.target.value }))}
          className="w-full border rounded px-3 py-1.5 text-sm" />
      ) : (
        <div className="text-sm text-gray-900">{(supplier[field] as string) || '-'}</div>
      )}
    </div>
  )

  return (
    <div className="bg-white rounded-lg border p-4 space-y-4">
      <div className="flex justify-between items-center">
        <h3 className="font-semibold text-gray-800">{t('suppliers.tabInfo')}</h3>
        {!editing ? (
          <button onClick={() => { setForm(supplier); setEditing(true) }}
            className="text-sm text-blue-600 hover:underline">{t('supplierDetail.edit', 'Editar')}</button>
        ) : (
          <div className="flex gap-2">
            <button onClick={() => setEditing(false)} className="text-sm text-gray-600 dark:text-gray-300 hover:underline">{t('common.cancel')}</button>
            <button onClick={() => {
              const diff: Record<string, unknown> = {}
              for (const k of Object.keys(form)) {
                if (form[k] !== supplier[k]) diff[k] = form[k]
              }
              if (Object.keys(diff).length > 0) updateMut.mutate(diff)
              else setEditing(false)
            }} className="flex items-center gap-1 text-sm text-blue-600 hover:underline">
              <Save size={14} /> {t('common.save')}
            </button>
          </div>
        )}
      </div>

      <div className="grid grid-cols-2 md:grid-cols-3 gap-3">
        <Field label={t('suppliers.code')} field="code" />
        <Field label={t('suppliers.name')} field="name" />
        <Field label={t('supplierDetail.taxId', 'NIF/CIF')} field="tax_id" />
        <Field label={t('suppliers.country')} field="country_code" />
        <Field label={t('suppliers.city')} field="city" />
        <Field label={t('supplierDetail.province', 'Provincia')} field="province" />
        <Field label={t('suppliers.postalCode')} field="postal_code" />
        <Field label={t('suppliers.address')} field="address_line1" span2 />
        <Field label={t('suppliers.contact')} field="contact_name" />
        <Field label={t('common.email', 'Email')} field="contact_email" />
        <Field label={t('suppliers.phone')} field="contact_phone" />
        <Field label={t('supplierDetail.website', 'Web')} field="website" />
        <Field label={t('supplierDetail.leadTimeDays', 'Lead Time (días)')} field="lead_time_days" type="number" />
        <Field label={t('supplierDetail.paymentTerms', 'Plazo Pago (días)')} field="payment_terms_days" type="number" />
        <Field label={t('supplierDetail.currency', 'Moneda')} field="currency_code" />
        <Field label={t('supplierDetail.incoterm', 'Incoterm')} field="incoterm" />
        <Field label={t('supplierDetail.iban', 'IBAN')} field="iban" />
        <Field label={t('supplierDetail.swiftBic', 'SWIFT/BIC')} field="swift_bic" />
        <Field label={t('supplierDetail.discountPct', 'Descuento %')} field="discount_pct" type="number" />
        <Field label={t('supplierDetail.deliveryTerms', 'Condiciones entrega')} field="delivery_terms" />
      </div>

      {/* Certifications */}
      <div>
        <h4 className="text-sm font-semibold text-gray-700 mb-2">{t('supplierDetail.certifications', 'Certificaciones')}</h4>
        <div className="flex flex-wrap gap-2">
          {Boolean(supplier.cert_iso_9001) && <span className="bg-green-50 text-green-700 text-xs px-2 py-1 rounded">ISO 9001</span>}
          {Boolean(supplier.cert_iso_14001) && <span className="bg-green-50 text-green-700 text-xs px-2 py-1 rounded">ISO 14001</span>}
          {Boolean(supplier.cert_iatf_16949) && <span className="bg-green-50 text-green-700 text-xs px-2 py-1 rounded">IATF 16949</span>}
          {Boolean(supplier.cert_nadcap) && <span className="bg-green-50 text-green-700 text-xs px-2 py-1 rounded">NADCAP</span>}
          {Boolean(supplier.cert_other) && <span className="bg-blue-50 text-blue-700 text-xs px-2 py-1 rounded">{String(supplier.cert_other)}</span>}
          {!supplier.cert_iso_9001 && !supplier.cert_iso_14001 && !supplier.cert_iatf_16949 && !supplier.cert_nadcap && !supplier.cert_other &&
            <span className="text-xs text-gray-500 dark:text-gray-400">{t('supplierDetail.noCertifications', 'Sin certificaciones registradas')}</span>
          }
        </div>
      </div>

      <div>
        <label className="text-xs text-gray-600 dark:text-gray-300 block mb-1">{t('suppliers.notes')}</label>
        {editing ? (
          <textarea value={(form.notes as string) || ''}
            onChange={e => setForm(p => ({ ...p, notes: e.target.value }))}
            className="w-full border rounded px-3 py-1.5 text-sm" rows={3} />
        ) : (
          <p className="text-sm text-gray-700 whitespace-pre-wrap">{(supplier.notes as string) || '-'}</p>
        )}
      </div>
    </div>
  )
}

// ── Tab: Servicios ──────────────────────────────────────────────────────────

function ServicesTab({ supplierId, services }: { supplierId: string; services: Record<string, unknown>[] }) {
  const { t } = useTranslation()
  const qc = useQueryClient()
  const [showAdd, setShowAdd] = useState(false)
  const [newSvc, setNewSvc] = useState({
    service_code: '', service_name: '', service_category: SERVICE_CATEGORIES[0],
    price_eur: 0, price_unit: 'pieza', min_order_qty: 1, lead_time_days: 5,
    capacity_notes: '', is_preferred: false,
  })

  const addMut = useMutation({
    mutationFn: (data: Record<string, unknown>) => suppliersApi.addService(supplierId, data),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['supplier', supplierId] })
      setShowAdd(false)
    },
    onError: (err) => alert(getErrorMessage(err)),
  })

  return (
    <div className="bg-white rounded-lg border p-4 space-y-3">
      <div className="flex justify-between items-center">
        <h3 className="font-semibold text-gray-800">{t('suppliers.tabServices')} ({services.length})</h3>
        <button onClick={() => setShowAdd(!showAdd)}
          className="flex items-center gap-1 text-sm text-blue-600 hover:underline">
          {showAdd ? <X size={14} /> : <Plus size={14} />}
          {showAdd ? t('common.cancel') : t('supplierDetail.newService', 'Nuevo Servicio')}
        </button>
      </div>

      {showAdd && (
        <div className="border rounded-lg p-3 bg-blue-50 space-y-2">
          <div className="grid grid-cols-2 md:grid-cols-3 gap-2">
            <input placeholder={t('supplierDetail.codigo')} value={newSvc.service_code}
              onChange={e => setNewSvc(p => ({ ...p, service_code: e.target.value }))}
              className="border rounded px-2 py-1 text-sm" />
            <input placeholder={t('supplierDetail.nombre')} value={newSvc.service_name}
              onChange={e => setNewSvc(p => ({ ...p, service_name: e.target.value }))}
              className="border rounded px-2 py-1 text-sm" />
            <select value={newSvc.service_category}
              onChange={e => setNewSvc(p => ({ ...p, service_category: e.target.value }))}
              className="border rounded px-2 py-1 text-sm">
              {SERVICE_CATEGORIES.map(c => <option key={c} value={c}>{c.replace(/_/g, ' ')}</option>)}
            </select>
            <input type="number" placeholder={t('supplierDetail.precioEur')} value={newSvc.price_eur || ''}
              onChange={e => setNewSvc(p => ({ ...p, price_eur: +e.target.value }))}
              className="border rounded px-2 py-1 text-sm" />
            <input placeholder={t('supplierDetail.unidadPrecio')} value={newSvc.price_unit}
              onChange={e => setNewSvc(p => ({ ...p, price_unit: e.target.value }))}
              className="border rounded px-2 py-1 text-sm" />
            <input type="number" placeholder={t('supplierDetail.leadTimeDays', 'Lead time días')} value={newSvc.lead_time_days || ''}
              onChange={e => setNewSvc(p => ({ ...p, lead_time_days: +e.target.value }))}
              className="border rounded px-2 py-1 text-sm" />
            <input placeholder={t('supplierDetail.notasCapacidad')} value={newSvc.capacity_notes}
              onChange={e => setNewSvc(p => ({ ...p, capacity_notes: e.target.value }))}
              className="border rounded px-2 py-1 text-sm col-span-2" />
            <label className="flex items-center gap-2 text-sm">
              <input type="checkbox" checked={newSvc.is_preferred}
                onChange={e => setNewSvc(p => ({ ...p, is_preferred: e.target.checked }))} />
              {t('supplierDetail.preferred', 'Preferido')}
            </label>
          </div>
          <button onClick={() => {
            if (!newSvc.service_code || !newSvc.service_name) return alert(t('supplierDetail.codeNameRequired', 'Código y nombre obligatorios'))
            addMut.mutate(newSvc)
          }} disabled={addMut.isPending}
            className="px-3 py-1 bg-blue-600 text-white text-sm rounded hover:bg-blue-700 disabled:opacity-50">
            {t('common.save')}
          </button>
        </div>
      )}

      {services.length === 0 ? (
        <p className="text-sm text-gray-500 dark:text-gray-400 text-center py-4">{t('supplierDetail.noServices', 'Sin servicios registrados')}</p>
      ) : (
        <table className="w-full text-sm">
          <thead className="bg-gray-50 text-xs text-gray-600 uppercase">
            <tr>
              <th className="px-3 py-2 text-left">{t('supplierDetail.code', 'Código')}</th>
              <th className="px-3 py-2 text-left">{t('supplierDetail.service', 'Servicio')}</th>
              <th className="px-3 py-2 text-left">{t('supplierDetail.category', 'Categoria')}</th>
              <th className="px-3 py-2 text-right">{t('supplierDetail.price', 'Precio')}</th>
              <th className="px-3 py-2 text-right">{t('supplierDetail.leadTime', 'Lead Time')}</th>
              <th className="px-3 py-2 text-center">{t('supplierDetail.preferred', 'Preferido')}</th>
              <th className="px-3 py-2 text-center">{t('supplierDetail.active', 'Activo')}</th>
            </tr>
          </thead>
          <tbody className="divide-y">
            {services.map((s: Record<string, unknown>) => (
              <tr key={s.id as string} className="hover:bg-gray-50">
                <td className="px-3 py-2 font-mono text-xs">{s.service_code as string}</td>
                <td className="px-3 py-2 font-medium">{s.service_name as string}</td>
                <td className="px-3 py-2">
                  <span className="bg-gray-100 px-2 py-0.5 rounded text-xs">
                    {(s.service_category as string || '').replace(/_/g, ' ')}
                  </span>
                </td>
                <td className="px-3 py-2 text-right">
                  {s.price_eur != null ? `${Number(s.price_eur).toFixed(2)} EUR/${s.price_unit}` : '-'}
                </td>
                <td className="px-3 py-2 text-right">{s.lead_time_days != null ? `${s.lead_time_days}d` : '-'}</td>
                <td className="px-3 py-2 text-center">
                  {s.is_preferred ? <Star size={14} className="text-yellow-500 fill-yellow-500 inline" /> : '-'}
                </td>
                <td className="px-3 py-2 text-center">
                  {s.is_active ? <span className="text-green-600 text-xs">{t('common.yes', 'Si')}</span> : <span className="text-red-500 text-xs">{t('common.no', 'No')}</span>}
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      )}
    </div>
  )
}

// ── Tab: Materiales ─────────────────────────────────────────────────────────

function MaterialsTab({ supplierId }: { supplierId: string }) {
  const { t } = useTranslation()
  const { data: materials = [], isLoading } = useQuery({
    queryKey: ['supplier-materials', supplierId],
    queryFn: () => suppliersApi.materials(supplierId),
  })

  return (
    <div className="bg-white rounded-lg border p-4">
      <h3 className="font-semibold text-gray-800 mb-3">{t('suppliers.tabMaterials')} ({materials.length})</h3>
      {isLoading ? (
        <p className="text-gray-500 dark:text-gray-400 text-sm text-center py-4">{t('common.loading', 'Cargando...')}</p>
      ) : materials.length === 0 ? (
        <p className="text-sm text-gray-500 dark:text-gray-400 text-center py-4">{t('supplierDetail.noMaterials', 'Sin materiales registrados')}</p>
      ) : (
        <table className="w-full text-sm">
          <thead className="bg-gray-50 text-xs text-gray-600 uppercase">
            <tr>
              <th className="px-3 py-2 text-left">{t('supplierDetail.material', 'Material')}</th>
              <th className="px-3 py-2 text-left">{t('supplierDetail.code', 'Código')}</th>
              <th className="px-3 py-2 text-left">{t('supplierDetail.category', 'Categoria')}</th>
              <th className="px-3 py-2 text-right">{t('supplierDetail.price', 'Precio')}</th>
              <th className="px-3 py-2 text-right">{t('supplierDetail.moq', 'MOQ')}</th>
              <th className="px-3 py-2 text-right">{t('supplierDetail.leadTime', 'Lead Time')}</th>
              <th className="px-3 py-2 text-center">{t('supplierDetail.criticality', 'Criticidad')}</th>
            </tr>
          </thead>
          <tbody className="divide-y">
            {materials.map((m: Record<string, unknown>, i: number) => (
              <tr key={`${m.sm_id || i}`} className="hover:bg-gray-50">
                <td className="px-3 py-2 font-medium">{m.material_name as string}</td>
                <td className="px-3 py-2 font-mono text-xs">{(m.material_code as string) || '-'}</td>
                <td className="px-3 py-2 text-xs">{(m.material_category as string) || '-'}</td>
                <td className="px-3 py-2 text-right">
                  {m.unit_price != null ? `${Number(m.unit_price).toFixed(2)} ${m.currency || 'EUR'}` : '-'}
                </td>
                <td className="px-3 py-2 text-right">{m.moq != null ? m.moq as number : '-'}</td>
                <td className="px-3 py-2 text-right">{m.lead_time_days != null ? `${m.lead_time_days}d` : '-'}</td>
                <td className="px-3 py-2 text-center">
                  <span className={`px-2 py-0.5 rounded text-xs ${
                    m.criticality === 'critical' ? 'bg-red-100 text-red-700' :
                    m.criticality === 'strategic' ? 'bg-orange-100 text-orange-700' :
                    'bg-gray-100 text-gray-700'
                  }`}>{m.criticality as string || 'standard'}</span>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      )}
    </div>
  )
}

// ── Tab: Valoraciones ───────────────────────────────────────────────────────

function RatingsTab({ supplierId, ratings }: { supplierId: string; ratings: Record<string, unknown>[] }) {
  const { t } = useTranslation()
  const qc = useQueryClient()
  const [showAdd, setShowAdd] = useState(false)
  const [newRating, setNewRating] = useState({
    quality_score: 3, delivery_score: 3, price_score: 3, communication_score: 3,
  })

  const addMut = useMutation({
    mutationFn: (data: Record<string, unknown>) => suppliersApi.addRating(supplierId, data),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['supplier', supplierId] })
      setShowAdd(false)
    },
    onError: (err) => alert(getErrorMessage(err)),
  })

  return (
    <div className="bg-white rounded-lg border p-4 space-y-3">
      <div className="flex justify-between items-center">
        <h3 className="font-semibold text-gray-800">{t('suppliers.tabRatings')} ({ratings.length})</h3>
        <button onClick={() => setShowAdd(!showAdd)}
          className="flex items-center gap-1 text-sm text-blue-600 hover:underline">
          {showAdd ? <X size={14} /> : <Plus size={14} />}
          {showAdd ? t('common.cancel') : t('supplierDetail.newRating', 'Nueva Valoracion')}
        </button>
      </div>

      {showAdd && (
        <div className="border rounded-lg p-3 bg-yellow-50 space-y-2">
          <div className="grid grid-cols-2 md:grid-cols-4 gap-3">
            {(['quality_score', 'delivery_score', 'price_score', 'communication_score'] as const).map(field => (
              <div key={field}>
                <label className="text-xs text-gray-600 block mb-1">
                  {field === 'quality_score' ? t('supplierDetail.quality', 'Calidad') : field === 'delivery_score' ? t('supplierDetail.delivery', 'Entrega') :
                   field === 'price_score' ? t('supplierDetail.price', 'Precio') : t('supplierDetail.communication', 'Comunicación')} (1-5)
                </label>
                <input type="number" min={1} max={5} step={0.5}
                  value={newRating[field]}
                  onChange={e => setNewRating(p => ({ ...p, [field]: +e.target.value }))}
                  className="w-full border rounded px-2 py-1 text-sm" />
              </div>
            ))}
          </div>
          <button onClick={() => addMut.mutate(newRating)} disabled={addMut.isPending}
            className="px-3 py-1 bg-yellow-600 text-white text-sm rounded hover:bg-yellow-700 disabled:opacity-50">
            {t('supplierDetail.saveRating', 'Guardar Valoracion')}
          </button>
        </div>
      )}

      {ratings.length === 0 ? (
        <p className="text-sm text-gray-500 dark:text-gray-400 text-center py-4">{t('supplierDetail.noRatings', 'Sin valoraciones')}</p>
      ) : (
        <>
          {/* Chart-like visualization */}
          <div className="space-y-2">
            {ratings.slice(0, 10).map((r: Record<string, unknown>, i: number) => (
              <div key={`${r.id || i}`} className="flex items-center gap-3 text-sm border-b pb-2">
                <span className="w-24 text-xs text-gray-600 dark:text-gray-300 shrink-0">
                  {r.evaluation_date ? new Date(r.evaluation_date as string).toLocaleDateString('es-ES') : '-'}
                </span>
                <div className="flex-1 grid grid-cols-4 gap-2">
                  <ScoreBar label={t('supplierDetail.qualityShort', 'Cal')} value={r.quality_score as number} />
                  <ScoreBar label={t('supplierDetail.deliveryShort', 'Ent')} value={r.delivery_score as number} />
                  <ScoreBar label={t('supplierDetail.priceShort', 'Pre')} value={r.price_score as number} />
                  <ScoreBar label={t('supplierDetail.communicationShort', 'Com')} value={r.communication_score as number} />
                </div>
                <span className="font-bold text-sm w-10 text-right">
                  {r.overall_score != null ? Number(r.overall_score).toFixed(1) : '-'}
                </span>
              </div>
            ))}
          </div>
        </>
      )}
    </div>
  )
}

// ── Tab: Incidencias ────────────────────────────────────────────────────────

function IncidentsTab({ supplierId, incidents }: { supplierId: string; incidents: Record<string, unknown>[] }) {
  const { t } = useTranslation()
  const qc = useQueryClient()
  const [showAdd, setShowAdd] = useState(false)
  const [newInc, setNewInc] = useState({
    incident_type: 'quality', severity: 'medium', description: '',
    financial_impact_eur: 0, production_impact_hours: 0,
  })

  const addMut = useMutation({
    mutationFn: (data: Record<string, unknown>) => suppliersApi.addIncident(supplierId, data),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['supplier', supplierId] })
      setShowAdd(false)
    },
    onError: (err) => alert(getErrorMessage(err)),
  })

  const severityColor: Record<string, string> = {
    low: 'bg-gray-100 text-gray-700',
    medium: 'bg-yellow-100 text-yellow-700',
    high: 'bg-orange-100 text-orange-700',
    critical: 'bg-red-100 text-red-700',
  }

  const statusColor: Record<string, string> = {
    open: 'bg-red-100 text-red-700',
    in_progress: 'bg-yellow-100 text-yellow-700',
    resolved: 'bg-green-100 text-green-700',
    closed: 'bg-gray-100 text-gray-700',
  }

  return (
    <div className="bg-white rounded-lg border p-4 space-y-3">
      <div className="flex justify-between items-center">
        <h3 className="font-semibold text-gray-800">{t('suppliers.tabIncidents')} ({incidents.length})</h3>
        <button onClick={() => setShowAdd(!showAdd)}
          className="flex items-center gap-1 text-sm text-red-600 hover:underline">
          {showAdd ? <X size={14} /> : <AlertTriangle size={14} />}
          {showAdd ? t('common.cancel') : t('supplierDetail.reportIncident', 'Reportar Incidencia')}
        </button>
      </div>

      {showAdd && (
        <div className="border rounded-lg p-3 bg-red-50 space-y-2">
          <div className="grid grid-cols-2 gap-2">
            <select value={newInc.incident_type}
              onChange={e => setNewInc(p => ({ ...p, incident_type: e.target.value }))}
              className="border rounded px-2 py-1 text-sm">
              <option value="quality">{t('supplierDetail.quality', 'Calidad')}</option>
              <option value="delivery">{t('supplierDetail.delivery', 'Entrega')}</option>
              <option value="price">{t('supplierDetail.price', 'Precio')}</option>
              <option value="documentation">{t('supplierDetail.documentation', 'Documentación')}</option>
              <option value="communication">{t('supplierDetail.communication', 'Comunicación')}</option>
            </select>
            <select value={newInc.severity}
              onChange={e => setNewInc(p => ({ ...p, severity: e.target.value }))}
              className="border rounded px-2 py-1 text-sm">
              {SEVERITY_OPTIONS.map(s => <option key={s} value={s}>{t(`supplierDetail.severity_${s}`, s)}</option>)}
            </select>
            <textarea placeholder={t('supplierDetail.descripcion')} value={newInc.description}
              onChange={e => setNewInc(p => ({ ...p, description: e.target.value }))}
              className="border rounded px-2 py-1 text-sm col-span-2" rows={2} />
            <input type="number" placeholder={t('supplierDetail.financialImpact', 'Impacto EUR')} value={newInc.financial_impact_eur || ''}
              onChange={e => setNewInc(p => ({ ...p, financial_impact_eur: +e.target.value }))}
              className="border rounded px-2 py-1 text-sm" />
            <input type="number" placeholder={t('supplierDetail.productionImpact', 'Impacto horas producción')} value={newInc.production_impact_hours || ''}
              onChange={e => setNewInc(p => ({ ...p, production_impact_hours: +e.target.value }))}
              className="border rounded px-2 py-1 text-sm" />
          </div>
          <button onClick={() => addMut.mutate(newInc)} disabled={addMut.isPending}
            className="px-3 py-1 bg-red-600 text-white text-sm rounded hover:bg-red-700 disabled:opacity-50">
            {t('supplierDetail.registerIncident', 'Registrar Incidencia')}
          </button>
        </div>
      )}

      {incidents.length === 0 ? (
        <p className="text-sm text-gray-500 dark:text-gray-400 text-center py-4">{t('supplierDetail.noIncidents', 'Sin incidencias registradas')}</p>
      ) : (
        <div className="space-y-2">
          {incidents.map((inc: Record<string, unknown>, i: number) => (
            <div key={`${inc.id || i}`} className="border rounded-lg p-3 hover:bg-gray-50">
              <div className="flex items-center gap-2 mb-1">
                <span className={`px-2 py-0.5 rounded text-xs font-medium ${severityColor[inc.severity as string] || 'bg-gray-100'}`}>
                  {t(`supplierDetail.severity_${inc.severity}`, inc.severity as string)}
                </span>
                <span className={`px-2 py-0.5 rounded text-xs font-medium ${statusColor[inc.status as string] || 'bg-gray-100'}`}>
                  {t(`supplierDetail.status_${inc.status}`, inc.status as string)}
                </span>
                <span className="text-xs text-gray-600 dark:text-gray-300 capitalize">{t(`supplierDetail.incidentType_${inc.incident_type}`, inc.incident_type as string)}</span>
                <span className="ml-auto text-xs text-gray-500 dark:text-gray-400">
                  {inc.created_at ? new Date(inc.created_at as string).toLocaleDateString('es-ES') : ''}
                </span>
              </div>
              <p className="text-sm text-gray-700">{(inc.description as string) || t('supplierDetail.noDescription', 'Sin descripción')}</p>
              <div className="flex gap-4 text-xs text-gray-600 dark:text-gray-300 mt-1">
                {inc.financial_impact_eur != null && Number(inc.financial_impact_eur) > 0 &&
                  <span>{t('supplierDetail.impact', 'Impacto')}: {Number(inc.financial_impact_eur).toFixed(0)} EUR</span>}
                {inc.production_impact_hours != null && Number(inc.production_impact_hours) > 0 &&
                  <span>{t('supplierDetail.production', 'Producción')}: {Number(inc.production_impact_hours).toFixed(1)}h</span>}
                {Boolean(inc.corrective_action) && <span>{t('supplierDetail.action', 'Acción')}: {String(inc.corrective_action)}</span>}
              </div>
            </div>
          ))}
        </div>
      )}
    </div>
  )
}

// ── Tab: ESG ────────────────────────────────────────────────────────────────

function EsgTab({ esgScores }: { esgScores: Record<string, unknown>[] }) {
  const { t } = useTranslation()

  const riskColor: Record<string, string> = {
    low: 'bg-green-100 text-green-700',
    medium: 'bg-yellow-100 text-yellow-700',
    high: 'bg-red-100 text-red-700',
  }

  return (
    <div className="bg-white rounded-lg border p-4 space-y-3">
      <h3 className="font-semibold text-gray-800">{t('suppliers.tabEsg')}</h3>

      {esgScores.length === 0 ? (
        <p className="text-sm text-gray-500 dark:text-gray-400 text-center py-4">{t('supplierDetail.noEsgAssessments', 'Sin Evaluaciónes ESG registradas')}</p>
      ) : (
        <div className="space-y-3">
          {esgScores.map((e: Record<string, unknown>, i: number) => (
            <div key={`${e.esg_id || i}`} className="border rounded-lg p-3">
              <div className="flex items-center gap-3 mb-2">
                <Leaf size={16} className="text-green-600" />
                <span className="font-semibold">{t('supplierDetail.assessment', 'Evaluación')} {e.assessment_year as number}</span>
                <span className={`px-2 py-0.5 rounded text-xs font-medium ${riskColor[e.risk_level as string] || 'bg-gray-100'}`}>
                  {t('supplierDetail.risk', 'Riesgo')}: {t(`supplierDetail.riskLevel_${e.risk_level}`, e.risk_level as string)}
                </span>
                <span className="ml-auto text-lg font-bold text-green-700">
                  {e.overall_esg != null ? Number(e.overall_esg).toFixed(1) : '-'}/100
                </span>
              </div>
              <div className="grid grid-cols-3 gap-3">
                <ScoreBar label={t('supplierDetail.environmental', 'Ambiental')} value={e.environmental_score != null ? Number(e.environmental_score) / 20 : null} />
                <ScoreBar label={t('supplierDetail.social', 'Social')} value={e.social_score != null ? Number(e.social_score) / 20 : null} />
                <ScoreBar label={t('supplierDetail.governance', 'Gobierno')} value={e.governance_score != null ? Number(e.governance_score) / 20 : null} />
              </div>
              <div className="flex gap-3 mt-2">
                {Boolean(e.has_iso14001) && <span className="bg-green-50 text-green-700 text-xs px-2 py-0.5 rounded">ISO 14001</span>}
                {Boolean(e.has_iso50001) && <span className="bg-green-50 text-green-700 text-xs px-2 py-0.5 rounded">ISO 50001</span>}
                {Boolean(e.has_ecodesign) && <span className="bg-green-50 text-green-700 text-xs px-2 py-0.5 rounded">{t('supplierDetail.ecodesign', 'Ecodiseno')}</span>}
                {Boolean(e.carbon_disclosure) && <span className="bg-blue-50 text-blue-700 text-xs px-2 py-0.5 rounded">Carbon Disclosure</span>}
              </div>
              {Boolean(e.notes) && <p className="text-xs text-gray-600 dark:text-gray-300 mt-1">{String(e.notes)}</p>}
            </div>
          ))}
        </div>
      )}
    </div>
  )
}
