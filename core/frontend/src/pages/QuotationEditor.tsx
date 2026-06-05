/**
 * QuotationEditor - PaverBD Migration 106
 * Create/edit offers with 3 sections: Die, Piece, Conditions.
 * Auto-fill from engineering data, send to client button.
 */
import { useState, useEffect, useRef } from 'react'
import { useTranslation } from 'react-i18next'
import { useNavigate, useParams, useSearchParams } from 'react-router-dom'
import {
  Save, Send, FileText, Settings, Package, Handshake, Download, AlertCircle,
} from 'lucide-react'
import { Card, Button } from '../components/ui'
import { PageHeader } from '../components/ui/PageHeader'
import { GoToMaster, AddNewButton } from '../components/ui/DropdownActions'
import { EmptyDropdownNotice } from '../components/ui/EmptyDropdownNotice'
import { useQuotationV2 } from '../hooks/useApi'
import { commercialV2, engineeringWorkflowApi, staffManagementApi, getErrorMessage, customers } from '../services/api'

interface FormData {
  customer_id: string
  opportunity_id: string
  product_version_id: string
  validity_days: number
  // Die section
  die_type: string
  die_stations: number | null
  die_price_eur: number | null
  die_lead_weeks: number | null
  die_ownership: string
  // Piece section
  material_spec: string
  material_cost_per_kg: number | null
  material_yield_pct: number | null
  material_cost_per_piece: number | null
  stamping_cost_per_piece: number | null
  unit_price_eur: number | null
  minimum_lot: number | null
  // Conditions section
  payment_terms: string
  delivery_weeks: number | null
  warranty_text: string
  notes: string
  engineering_data: string
}

const defaultForm: FormData = {
  customer_id: '', opportunity_id: '', product_version_id: '', validity_days: 30,
  die_type: '', die_stations: null, die_price_eur: null, die_lead_weeks: null, die_ownership: 'paver',
  material_spec: '', material_cost_per_kg: null, material_yield_pct: null,
  material_cost_per_piece: null, stamping_cost_per_piece: null, unit_price_eur: null, minimum_lot: null,
  payment_terms: '', delivery_weeks: null, warranty_text: '', notes: '', engineering_data: '',
}

const statusConfig: Record<string, { labelKey: string; css: string }> = {
  borrador: { labelKey: 'quotationEditor.draft', css: 'bg-gray-100 text-gray-800' },
  enviada: { labelKey: 'quotationEditor.sent', css: 'bg-yellow-100 text-yellow-800' },
  aceptada: { labelKey: 'quotationEditor.accepted', css: 'bg-green-100 text-green-800' },
  rechazada: { labelKey: 'quotationEditor.rejected', css: 'bg-red-100 text-red-800' },
  expirada: { labelKey: 'quotationEditor.expired', css: 'bg-red-100 text-red-800' },
}

export default function QuotationEditor() {
  const { t } = useTranslation()
  const { id } = useParams<{ id: string }>()
  const navigate = useNavigate()
  const [searchParams] = useSearchParams()
  const productVersionId = searchParams.get('product_version_id')
  const isEdit = !!id
  const { data: existing } = useQuotationV2(id || '')
  const [form, setForm] = useState<FormData>(defaultForm)
  const [customerList, setCustomerList] = useState<Array<{ id: string; customer_code: string; customer_name: string }>>([])
  const [saving, setSaving] = useState(false)
  const [sending, setSending] = useState(false)
  const [loadingBudget, setLoadingBudget] = useState(false)
  const [activeTab, setActiveTab] = useState<'die' | 'piece' | 'conditions'>('die')
  const [saveError, setSaveError] = useState('')
  const [sendError, setSendError] = useState('')
  const [isDirty, setIsDirty] = useState(false)
  const [importDieId, setImportDieId] = useState('')
  const [showImportModal, setShowImportModal] = useState(false)
  const initialFormRef = useRef<FormData | null>(null)

  useEffect(() => {
    if (existing && isEdit) {
      const loaded: FormData = {
        customer_id: existing.customer_id || '',
        opportunity_id: existing.opportunity_id || '',
        product_version_id: existing.product_version_id || '',
        validity_days: existing.validity_days || 30,
        die_type: existing.die_type || '',
        die_stations: existing.die_stations,
        die_price_eur: existing.die_price_eur,
        die_lead_weeks: existing.die_lead_weeks,
        die_ownership: existing.die_ownership || 'paver',
        material_spec: existing.material_spec || '',
        material_cost_per_kg: existing.material_cost_per_kg,
        material_yield_pct: existing.material_yield_pct,
        material_cost_per_piece: existing.material_cost_per_piece,
        stamping_cost_per_piece: existing.stamping_cost_per_piece,
        unit_price_eur: existing.unit_price_eur,
        minimum_lot: existing.minimum_lot,
        payment_terms: existing.payment_terms || '',
        delivery_weeks: existing.delivery_weeks,
        warranty_text: existing.warranty_text || '',
        notes: existing.notes || '',
        engineering_data: existing.engineering_data || '',
      }
      setForm(loaded)
      initialFormRef.current = loaded
      setIsDirty(false)
    }
  }, [existing, isEdit])

  useEffect(() => {
    customers.list({ page_size: 200 }).then((r: { items?: Array<{ id: string; customer_code: string; customer_name: string }> }) => {
      setCustomerList(r.items || [])
    }).catch(() => {})
  }, [])

  // Pre-fill product_version_id from URL query param (when creating from a product level)
  useEffect(() => {
    if (productVersionId && !isEdit) {
      setForm(prev => ({ ...prev, product_version_id: productVersionId }))
    }
  }, [productVersionId, isEdit])

  // Warn on browser close/refresh if dirty
  useEffect(() => {
    const handleBeforeUnload = (e: BeforeUnloadEvent) => {
      if (isDirty) {
        e.preventDefault()
        e.returnValue = ''
      }
    }
    window.addEventListener('beforeunload', handleBeforeUnload)
    return () => window.removeEventListener('beforeunload', handleBeforeUnload)
  }, [isDirty])

  const handleChange = (field: keyof FormData, value: string | number | null) => {
    setForm(prev => ({ ...prev, [field]: value }))
    setIsDirty(true)
  }

  const handleSave = async () => {
    setSaving(true)
    setSaveError('')
    try {
      const payload: Record<string, unknown> = { ...form }
      // Clean nulls for numbers
      for (const k of Object.keys(payload)) {
        if (payload[k] === '' || payload[k] === null) delete payload[k]
      }
      if (isEdit) {
        await commercialV2.updateQuotationV2(id!, payload)
        setIsDirty(false)
      } else {
        const result = await commercialV2.createQuotationV2(payload)
        setIsDirty(false)
        navigate(`/commercial/quotation-editor/${result.id}`)
      }
    } catch (err: unknown) {
      setSaveError(getErrorMessage(err, 'Error al guardar la cotización'))
    } finally {
      setSaving(false)
    }
  }

  const handleSend = async () => {
    if (!id) return
    setSending(true)
    setSendError('')
    try {
      await commercialV2.sendQuotationV2(id)
      setIsDirty(false)
      window.location.reload()
    } catch (err: unknown) {
      setSendError(getErrorMessage(err, 'Error al enviar la cotización'))
    } finally {
      setSending(false)
    }
  }

  const handleImportBudget = async () => {
    if (!importDieId.trim()) return
    setLoadingBudget(true)
    setShowImportModal(false)
    try {
      const budget = await engineeringWorkflowApi.budgetLatestByDie(importDieId.trim())
      if (budget) {
        const totalCost =
          (budget.material_cost_eur || 0) +
          (budget.machining_cost_eur || 0) +
          (budget.heat_treatment_cost_eur || 0) +
          (budget.coating_cost_eur || 0) +
          (budget.other_subcontract_eur || 0) +
          (budget.purchased_cost_eur || 0) +
          (budget.assembly_cost_eur || 0) +
          (budget.testing_cost_eur || 0)
        const marginMultiplier = budget.margin_pct ? (1 + budget.margin_pct / 100) : 1
        const finalPrice = Math.round(totalCost * marginMultiplier * 100) / 100
        setForm(prev => ({
          ...prev,
          die_price_eur: finalPrice || prev.die_price_eur,
          die_lead_weeks: budget.estimated_lead_weeks || prev.die_lead_weeks,
        }))
        setIsDirty(true)
        setSaveError(`✓ ${t('quotationEditor.budgetImported')} ${budget.die_number || importDieId} — ${finalPrice.toLocaleString('es-ES')} EUR`)
      } else {
        setSaveError(t('quotationEditor.budgetNotFound'))
      }
    } catch {
      setSaveError(t('quotationEditor.budgetNotFound'))
    } finally {
      setLoadingBudget(false)
      setImportDieId('')
    }
  }

  const numInput = (field: keyof FormData, label: string, placeholder?: string) => (
    <div>
      <label className="block text-sm font-medium text-gray-700 mb-1">{label}</label>
      <input
        type="number"
        step="any"
        className="w-full px-3 py-2 border border-gray-300 rounded-lg text-sm focus:ring-2 focus:ring-blue-500 focus:border-blue-500"
        placeholder={placeholder}
        value={form[field] ?? ''}
        onChange={e => handleChange(field, e.target.value ? Number(e.target.value) : null)}
      />
    </div>
  )

  const textInput = (field: keyof FormData, label: string, placeholder?: string) => (
    <div>
      <label className="block text-sm font-medium text-gray-700 mb-1">{label}</label>
      <input
        type="text"
        className="w-full px-3 py-2 border border-gray-300 rounded-lg text-sm focus:ring-2 focus:ring-blue-500 focus:border-blue-500"
        placeholder={placeholder}
        value={form[field] as string || ''}
        onChange={e => handleChange(field, e.target.value)}
      />
    </div>
  )

  const tabs = [
    { key: 'die' as const, labelKey: 'quotationEditor.die', icon: Settings },
    { key: 'piece' as const, labelKey: 'quotationEditor.piece', icon: Package },
    { key: 'conditions' as const, labelKey: 'quotationEditor.conditions', icon: Handshake },
  ]

  const currentStatus = existing?.status || 'borrador'
  const statusCfg = statusConfig[currentStatus] || statusConfig.borrador

  return (
    <div className="space-y-6">
      {/* Header */}
      <PageHeader
        onBack={() => {
          if (isDirty && !confirm(t('quotationEditor.unsavedChangesConfirm'))) return
          navigate(-1)
        }}
        title={isEdit ? `${t('quotationEditor.offer')} ${existing?.quotation_code || ''}` : t('quotationEditor.newOffer')}
        badges={<>
          {isDirty && (
            <span className="text-xs text-amber-600 font-medium bg-amber-50 border border-amber-200 rounded px-2 py-0.5">
              {t('quotationEditor.unsaved')}
            </span>
          )}
          {isEdit && (
            <span className={`inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium ${statusCfg.css}`}>
              {t(statusCfg.labelKey)} (Rev. {existing?.revision || existing?.revisión || 1})
            </span>
          )}
        </>}
        actions={<div className="flex items-center gap-2">
          {isEdit && currentStatus === 'borrador' && (
            <Button onClick={handleSend} disabled={sending}>
              <Send className="w-4 h-4 mr-1" />
              {sending ? t('common.sending') : t('quotationEditor.sendToClient')}
            </Button>
          )}
          <Button onClick={handleSave} disabled={saving}>
            <Save className="w-4 h-4 mr-1" />
            {saving ? t('common.saving') : t('common.save')}
          </Button>
        </div>}
      />

      {/* Error banners */}
      {saveError && (
        <div className={`flex items-center gap-2 rounded-lg px-4 py-3 text-sm ${saveError.startsWith('✓') ? 'bg-green-50 border border-green-200 text-green-700' : 'bg-red-50 border border-red-200 text-red-700'}`}>
          {!saveError.startsWith('✓') && <AlertCircle size={16} className="flex-shrink-0" />}
          <span>{saveError}</span>
          <button onClick={() => setSaveError('')} className="ml-auto text-current opacity-60 hover:opacity-100">✕</button>
        </div>
      )}
      {sendError && (
        <div className="flex items-center gap-2 rounded-lg px-4 py-3 text-sm bg-red-50 border border-red-200 text-red-700">
          <AlertCircle size={16} className="flex-shrink-0" />
          <span>{sendError}</span>
          <button onClick={() => setSendError('')} className="ml-auto text-current opacity-60 hover:opacity-100">✕</button>
        </div>
      )}

      {/* Customer & General */}
      <Card>
        <div className="p-4">
          <h3 className="text-sm font-semibold text-gray-600 mb-3">{t('quotationEditor.generalData')}</h3>
          <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
            <div>
              <div className="flex items-center gap-1 mb-1">
                <label className="text-sm font-medium text-gray-700">{t('quotationEditor.customer')} *</label>
                <GoToMaster path="/products" title={t('quotationEditor.customers')} />
                <AddNewButton path="/products?new_customer=true" title={t('quotationEditor.customer')} />
              </div>
              {customerList.length === 0 ? (
                <EmptyDropdownNotice
                  entity="clientes"
                  masterPath="/customers"
                  hint="Da de alta clientes antes de crear un presupuesto"
                />
              ) : (
                <select
                  className="w-full px-3 py-2 border border-gray-300 rounded-lg text-sm focus:ring-2 focus:ring-blue-500 focus:border-blue-500"
                  value={form.customer_id}
                  onChange={e => handleChange('customer_id', e.target.value)}
                >
                  <option value="">{t('quotationEditor.selectCustomer')}</option>
                  {customerList.map(c => (
                    <option key={c.id} value={c.id}>{c.customer_code} — {c.customer_name}</option>
                  ))}
                </select>
              )}
            </div>
            {textInput('opportunity_id', t('quotationEditor.opportunityId'), t('quotationEditor.opportunityIdPlaceholder'))}
            {numInput('validity_days', t('quotationEditor.validity'), '30')}
          </div>
        </div>
      </Card>

      {/* Tabs */}
      <div className="border-b border-gray-200">
        <nav className="flex gap-1">
          {tabs.map(tab => (
            <button
              key={tab.key}
              onClick={() => setActiveTab(tab.key)}
              className={`flex items-center gap-2 px-4 py-2.5 text-sm font-medium border-b-2 transition-colors ${
                activeTab === tab.key
                  ? 'border-blue-600 text-blue-600'
                  : 'border-transparent text-gray-600 dark:text-gray-300 hover:text-gray-700'
              }`}
            >
              <tab.icon className="w-4 h-4" />
              {t(tab.labelKey)}
            </button>
          ))}
        </nav>
      </div>

      {/* Tab Content */}
      <Card>
        <div className="p-4">
          {activeTab === 'die' && (
            <div className="space-y-4">
              <h3 className="text-sm font-semibold text-gray-600 flex items-center gap-2">
                <Settings className="w-4 h-4" /> {t('quotationEditor.section1Die')}
              </h3>
              <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-4">
                {textInput('die_type', t('quotationEditor.dieType'), t('quotationEditor.dieTypePlaceholder'))}
                {numInput('die_stations', t('quotationEditor.stations'), '12')}
                {numInput('die_price_eur', t('quotationEditor.diePrice'), '25000')}
                {numInput('die_lead_weeks', t('quotationEditor.leadTime'), '16')}
              </div>
              <div className="flex items-end gap-4">
                <div>
                  <label className="block text-sm font-medium text-gray-700 mb-1">{t('quotationEditor.ownership')}</label>
                  <select
                    className="w-full md:w-48 px-3 py-2 border border-gray-300 rounded-lg text-sm"
                    value={form.die_ownership}
                    onChange={e => handleChange('die_ownership', e.target.value)}
                  >
                    <option value="paver">{t('quotationEditor.paver')}</option>
                    <option value="cliente">{t('quotationEditor.client')}</option>
                  </select>
                </div>
                <button
                  onClick={() => setShowImportModal(true)}
                  disabled={loadingBudget}
                  className="flex items-center gap-2 px-4 py-2 bg-indigo-600 hover:bg-indigo-500 disabled:bg-gray-400 text-white rounded-lg text-sm font-medium transition-colors"
                >
                  <Download className="w-4 h-4" />
                  {loadingBudget ? t('common.importing') : t('quotationEditor.importBudget')}
                </button>
              </div>
            </div>
          )}

          {activeTab === 'piece' && (
            <div className="space-y-4">
              <h3 className="text-sm font-semibold text-gray-600 flex items-center gap-2">
                <Package className="w-4 h-4" /> {t('quotationEditor.section2Piece')}
              </h3>
              <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
                {textInput('material_spec', t('quotationEditor.materialSpec'), t('quotationEditor.materialSpecPlaceholder'))}
                {numInput('material_cost_per_kg', t('quotationEditor.materialCostPerKg'), '1.20')}
                {numInput('material_yield_pct', t('quotationEditor.materialYield'), '85')}
                {numInput('material_cost_per_piece', t('quotationEditor.materialCostPerPiece'), '0.05')}
                <div>
                  <label className="block text-sm font-medium text-gray-700 mb-1">{t('quotationEditor.stampingCostPerPiece')}</label>
                  <div className="flex gap-2">
                    <input
                      type="number"
                      step="any"
                      className="flex-1 px-3 py-2 border border-gray-300 rounded-lg text-sm focus:ring-2 focus:ring-blue-500 focus:border-blue-500"
                      placeholder="0.03"
                      value={form.stamping_cost_per_piece ?? ''}
                      onChange={e => handleChange('stamping_cost_per_piece', e.target.value ? Number(e.target.value) : null)}
                    />
                    <button
                      type="button"
                      onClick={async () => {
                        try {
                          const avg = await staffManagementApi.avgHourlyCost({ fiscal_year: new Date().getFullYear() })
                          if (avg?.avg_hourly_cost_eur) {
                            const secondsPerStroke = 0.5
                            const strokesPerPiece = form.die_stations || 1
                            const hoursPerPiece = (secondsPerStroke * strokesPerPiece) / 3600
                            const cost = Math.round(avg.avg_hourly_cost_eur * hoursPerPiece * 10000) / 10000
                            handleChange('stamping_cost_per_piece', cost)
                            alert(t('quotationEditor.chrCalculated', { chr: avg.avg_hourly_cost_eur.toFixed(2), employees: avg.num_employees, cost: cost.toFixed(4) }))
                          }
                        } catch {
                          alert(t('quotationEditor.noChrData'))
                        }
                      }}
                      className="px-2 py-2 bg-violet-50 text-violet-700 text-xs rounded-lg hover:bg-violet-100 whitespace-nowrap"
                      title={t('quotationEditor.calcularDesdeCosteHoraRealPromedioEmpres')}
                    >
                      CHR
                    </button>
                  </div>
                </div>
                {numInput('unit_price_eur', t('quotationEditor.unitPrice'), '0.12')}
                {numInput('minimum_lot', t('quotationEditor.minimumLot'), '10000')}
              </div>
              {/* Auto-calculated summary */}
              {form.unit_price_eur && form.minimum_lot && (
                <div className="mt-4 p-3 bg-green-50 rounded-lg">
                  <span className="text-sm font-medium text-green-700">
                    {t('quotationEditor.estimatedAnnual')}: {(form.unit_price_eur * form.minimum_lot).toLocaleString('es-ES', { style: 'currency', currency: 'EUR' })}
                  </span>
                </div>
              )}
            </div>
          )}

          {activeTab === 'conditions' && (
            <div className="space-y-4">
              <h3 className="text-sm font-semibold text-gray-600 flex items-center gap-2">
                <Handshake className="w-4 h-4" /> {t('quotationEditor.section3Conditions')}
              </h3>
              <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
                {textInput('payment_terms', t('quotationEditor.paymentTerms'), t('quotationEditor.paymentTermsPlaceholder'))}
                {numInput('delivery_weeks', t('quotationEditor.deliveryWeeks'), '4')}
              </div>
              <div>
                <label className="block text-sm font-medium text-gray-700 mb-1">{t('quotationEditor.warranty')}</label>
                <textarea
                  className="w-full px-3 py-2 border border-gray-300 rounded-lg text-sm focus:ring-2 focus:ring-blue-500"
                  rows={3}
                  placeholder={t('quotationEditor.condicionesDeGarantia')}
                  value={form.warranty_text}
                  onChange={e => handleChange('warranty_text', e.target.value)}
                />
              </div>
              <div>
                <label className="block text-sm font-medium text-gray-700 mb-1">{t('quotationEditor.notesLabel')}</label>
                <textarea
                  className="w-full px-3 py-2 border border-gray-300 rounded-lg text-sm focus:ring-2 focus:ring-blue-500"
                  rows={3}
                  placeholder={t('quotationEditor.observacionesAdicionales')}
                  value={form.notes}
                  onChange={e => handleChange('notes', e.target.value)}
                />
              </div>
            </div>
          )}
        </div>
      </Card>

      {/* Engineering Data (collapsible) */}
      {form.engineering_data && (
        <Card>
          <div className="p-4">
            <h3 className="text-sm font-semibold text-gray-600 mb-2 flex items-center gap-2">
              <FileText className="w-4 h-4" /> {t('quotationEditor.engineeringData')}
            </h3>
            <pre className="text-xs bg-gray-50 p-3 rounded-lg overflow-x-auto max-h-48">
              {form.engineering_data}
            </pre>
          </div>
        </Card>
      )}

      {/* Import Budget Modal */}
      {showImportModal && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4">
          <div className="fixed inset-0 bg-black/50" onClick={() => setShowImportModal(false)} />
          <div className="relative bg-white rounded-xl shadow-2xl w-full max-w-md p-6 space-y-4">
            <h2 className="text-lg font-semibold text-gray-800">{t('quotationEditor.importBudgetModal')}</h2>
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1">{t('quotationEditor.dieId')}</label>
              <input
                type="text"
                className="w-full px-3 py-2 border border-gray-300 rounded-lg text-sm focus:ring-2 focus:ring-blue-500"
                placeholder="xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"
                value={importDieId}
                onChange={e => setImportDieId(e.target.value)}
                autoFocus
                onKeyDown={e => { if (e.key === 'Enter') handleImportBudget() }}
              />
            </div>
            <div className="flex justify-end gap-3">
              <button onClick={() => setShowImportModal(false)} className="px-4 py-2 text-sm text-gray-600 hover:text-gray-800">
                {t('common.cancel')}
              </button>
              <button
                onClick={handleImportBudget}
                disabled={!importDieId.trim()}
                className="px-4 py-2 bg-indigo-600 hover:bg-indigo-500 disabled:bg-gray-300 text-white rounded-lg text-sm font-medium transition-colors"
              >
                {t('common.import')}
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  )
}
