/**
 * QuotationCreate - PaverBD
 * Formulario de creación de oferta comercial.
 * Campos mínimos: cliente, tipo, descripción pieza, material.
 */
import { useState, useMemo } from 'react'
import { useTranslation } from 'react-i18next'
import { useNavigate } from 'react-router-dom'
import { normalizeApiList } from '../utils/normalizeApiList'
import { ArrowLeft, FileText, Search } from 'lucide-react'
import { Button } from '../components/ui'
import { useCreateQuotation, useCustomers } from '../hooks/useApi'

// Define typeOptions inside component to use translation
function getTypeOptions(t: (key: string) => string) {
  return [
    { value: 'troquel_nuevo', label: t('quotationCreate.troquelNuevo') },
    { value: 'modificación', label: t('quotationCreate.modificacion') },
    { value: 'reparacion', label: t('quotationCreate.reparacion') },
    { value: 'recambios', label: t('quotationCreate.recambios') },
    { value: 'Producción_piezas', label: t('quotationCreate.produccionPiezas') },
    { value: 'otro', label: t('quotationCreate.otro') },
  ]
}

export default function QuotationCreate() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const createMut = useCreateQuotation()
  const typeOptions = getTypeOptions(t)

  // Form state
  const [form, setForm] = useState({
    customer_id: '',
    quotation_type: 'troquel_nuevo',
    part_description: '',
    material_spec: '',
    annual_volume: '',
    customer_contact_name: '',
    validity_days: '30',
    notes: '',
  })
  const [customerSearch, setCustomerSearch] = useState('')

  // Customer search
  const { data: customersRaw } = useCustomers({ page_size: 100 })
  const customers = useMemo(() => {
    const list = normalizeApiList<Record<string, unknown>>(customersRaw)
    if (!customerSearch) return list
    const q = customerSearch.toLowerCase()
    return list.filter(c =>
      String(c.customer_name || '').toLowerCase().includes(q) ||
      String(c.customer_code || '').toLowerCase().includes(q)
    )
  }, [customersRaw, customerSearch])

  const [showCustomerDropdown, setShowCustomerDropdown] = useState(false)
  const selectedCustomer = useMemo(() => {
    if (!form.customer_id) return null
    const all = normalizeApiList<Record<string, unknown>>(customersRaw)
    return all.find(c => String(c.id) === form.customer_id)
  }, [customersRaw, form.customer_id])

  const handleSubmit = () => {
    if (!form.customer_id || !form.part_description.trim()) return

    createMut.mutate({
      company_id: 1,
      customer_id: form.customer_id,
      quotation_type: form.quotation_type,
      part_description: form.part_description,
      material_spec: form.material_spec || undefined,
      annual_volume: form.annual_volume ? parseInt(form.annual_volume) : undefined,
      customer_contact_name: form.customer_contact_name || undefined,
      validity_days: parseInt(form.validity_days) || 30,
      notes: form.notes || undefined,
    }, {
      onSuccess: (data: Record<string, unknown>) => {
        navigate(`/quotations/${data.id}`)
      },
    })
  }

  const isValid = form.customer_id && form.part_description.trim().length >= 3

  return (
    <div className="max-w-2xl mx-auto space-y-6">
      {/* Header */}
      <div className="flex items-center gap-3">
        <Button variant="ghost" size="sm" onClick={() => navigate('/quotations')}>
          <ArrowLeft size={16} /> {t('common.back')}
        </Button>
        <div className="flex items-center gap-2">
          <FileText className="text-[#c8a96e]" size={24} />
          <h1 className="text-2xl font-bold text-gray-100">{t('quotationCreate.title')}</h1>
        </div>
      </div>

      {/* Form */}
      <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-6 space-y-5">
        {/* Customer selector */}
        <div>
          <label className="text-sm text-gray-400 block mb-1">{t('quotationCreate.customer')} *</label>
          {selectedCustomer ? (
            <div className="flex items-center justify-between px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg">
              <span className="text-sm text-gray-200">
                {String(selectedCustomer.customer_name)} ({String(selectedCustomer.customer_code)})
              </span>
              <button
                onClick={() => { setForm(p => ({ ...p, customer_id: '' })); setShowCustomerDropdown(false) }}
                className="text-xs text-gray-500 hover:text-gray-300"
              >
                {t('quotationCreate.change')}
              </button>
            </div>
          ) : (
            <div className="relative">
              <Search size={16} className="absolute left-3 top-1/2 -translate-y-1/2 text-gray-500" />
              <input
                type="text"
                value={customerSearch}
                onChange={e => { setCustomerSearch(e.target.value); setShowCustomerDropdown(true) }}
                onFocus={() => setShowCustomerDropdown(true)}
                placeholder={t('quotationCreate.buscarClientePorNombreOCodigo')}
                className="w-full pl-9 pr-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]"
              />
              {showCustomerDropdown && customers.length > 0 && (
                <div className="absolute z-10 mt-1 w-full bg-gray-900 border border-gray-700 rounded-lg max-h-48 overflow-y-auto shadow-xl">
                  {customers.slice(0, 20).map((c, idx) => (
                    <button
                      key={idx}
                      onClick={() => {
                        setForm(p => ({ ...p, customer_id: String(c.id) }))
                        setCustomerSearch('')
                        setShowCustomerDropdown(false)
                      }}
                      className="w-full text-left px-3 py-2 text-sm text-gray-200 hover:bg-gray-700/50 transition-colors"
                    >
                      <span className="font-medium">{String(c.customer_name)}</span>
                      <span className="ml-2 text-xs text-gray-500">{String(c.customer_code)}</span>
                    </button>
                  ))}
                </div>
              )}
            </div>
          )}
        </div>

        {/* Type */}
        <div>
          <label className="text-sm text-gray-400 block mb-1">{t('quotationCreate.quotationType')} *</label>
          <select
            value={form.quotation_type}
            onChange={e => setForm(p => ({ ...p, quotation_type: e.target.value }))}
            className="w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]"
          >
            {typeOptions.map(o => (
              <option key={o.value} value={o.value}>{o.label}</option>
            ))}
          </select>
        </div>

        {/* Part description */}
        <div>
          <label className="text-sm text-gray-400 block mb-1">{t('quotationCreate.partDescription')} *</label>
          <textarea
            value={form.part_description}
            onChange={e => setForm(p => ({ ...p, part_description: e.target.value }))}
            rows={3}
            placeholder={t('quotationCreate.describeLaPiezaDelCliente')}
            className="w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]"
          />
        </div>

        {/* Material + Volume */}
        <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
          <div>
            <label className="text-sm text-gray-400 block mb-1">{t('quotationCreate.material')}</label>
            <input
              type="text"
              value={form.material_spec}
              onChange={e => setForm(p => ({ ...p, material_spec: e.target.value }))}
              placeholder="DC01, 1.0338, AISI 304..."
              className="w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]"
            />
          </div>
          <div>
            <label className="text-sm text-gray-400 block mb-1">{t('quotationCreate.annualVolume')}</label>
            <input
              type="number"
              value={form.annual_volume}
              onChange={e => setForm(p => ({ ...p, annual_volume: e.target.value }))}
              placeholder={t('quotationCreate.unidadesano')}
              className="w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]"
            />
          </div>
        </div>

        {/* Contact + Validity */}
        <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
          <div>
            <label className="text-sm text-gray-400 block mb-1">{t('quotationCreate.customerContact')}</label>
            <input
              type="text"
              value={form.customer_contact_name}
              onChange={e => setForm(p => ({ ...p, customer_contact_name: e.target.value }))}
              placeholder={t('quotationCreate.nombreDelContacto')}
              className="w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]"
            />
          </div>
          <div>
            <label className="text-sm text-gray-400 block mb-1">{t('quotationCreate.validity')}</label>
            <input
              type="number"
              value={form.validity_days}
              onChange={e => setForm(p => ({ ...p, validity_days: e.target.value }))}
              className="w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]"
            />
          </div>
        </div>

        {/* Notes */}
        <div>
          <label className="text-sm text-gray-400 block mb-1">{t('quotationCreate.notes')}</label>
          <textarea
            value={form.notes}
            onChange={e => setForm(p => ({ ...p, notes: e.target.value }))}
            rows={2}
            className="w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]"
          />
        </div>

        {/* Submit */}
        <div className="flex justify-end gap-3 pt-2">
          <Button variant="ghost" size="sm" onClick={() => navigate('/quotations')}>
            {t('common.cancel')}
          </Button>
          <Button
            variant="primary"
            size="sm"
            loading={createMut.isPending}
            onClick={handleSubmit}
            disabled={!isValid}
          >
            {t('quotationCreate.createQuotation')}
          </Button>
        </div>
      </div>
    </div>
  )
}
