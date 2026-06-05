/**
 * ExternalProjectCreate - PaverBD
 * Formulario de creación de proyecto externo.
 */
import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { normalizeApiList } from '../utils/normalizeApiList'
import { useNavigate } from 'react-router-dom'
import { ArrowLeft, Globe, Save } from 'lucide-react'
import { Button, Card } from '../components/ui'
import { useCreateExternalProject, useDies, useMasterSuppliers } from '../hooks/useApi'
import { DropdownWithAddButton } from '../components/ui/DropdownWithAddButton'
import { suppliersApi } from '../services/api'

// ---- ISO 3166-1 paises frecuentes ----
interface CountryOption {
  code: string
  name: string
}

interface ProjectTypeOption {
  value: string
  label: string
}

interface FormState {
  project_name: string
  die_id: string
  supplier_id: string
  country_code: string
  project_type: string
  relationship_type: string
  delivery_date: string
  budget_eur: string
}

export default function ExternalProjectCreate() {
  const { t } = useTranslation('externalProjectCreate')
  const navigate = useNavigate()
  const createMut = useCreateExternalProject()

  const { data: diesRaw } = useDies({ page_size: 500 })
  const { data: suppliersRaw } = useMasterSuppliers()

  const diesList = normalizeApiList<Record<string, unknown>>(diesRaw)
  const suppliersList = normalizeApiList<Record<string, unknown>>(suppliersRaw)

  // Localized project types
  const projectTypes: ProjectTypeOption[] = [
    { value: 'Fabricación_troquel', label: t('projectTypes.dieManufacturing') },
    { value: 'mecanizado', label: t('projectTypes.machining') },
    { value: 'tratamiento_termico', label: t('projectTypes.heatTreatment') },
    { value: 'recubrimiento', label: t('projectTypes.coating') },
    { value: 'reparacion', label: t('projectTypes.repair') },
    { value: 'prototipado', label: t('projectTypes.prototyping') },
    { value: 'otro', label: t('projectTypes.other') },
  ]

  // Localized countries with translated names
  const countriesData: CountryOption[] = [
    { code: 'ES', name: t('countries.spain') },
    { code: 'PT', name: t('countries.portugal') },
    { code: 'FR', name: t('countries.france') },
    { code: 'DE', name: t('countries.germany') },
    { code: 'IT', name: t('countries.italy') },
    { code: 'GB', name: t('countries.unitedKingdom') },
    { code: 'NL', name: t('countries.netherlands') },
    { code: 'BE', name: t('countries.belgium') },
    { code: 'AT', name: t('countries.austria') },
    { code: 'CH', name: t('countries.switzerland') },
    { code: 'PL', name: t('countries.poland') },
    { code: 'CZ', name: t('countries.czechRepublic') },
    { code: 'TR', name: t('countries.turkey') },
    { code: 'CN', name: t('countries.china') },
    { code: 'JP', name: t('countries.japan') },
    { code: 'KR', name: t('countries.southKorea') },
    { code: 'IN', name: t('countries.india') },
    { code: 'US', name: t('countries.unitedStates') },
    { code: 'MX', name: t('countries.mexico') },
    { code: 'BR', name: t('countries.brazil') },
  ]

  const [form, setForm] = useState<FormState>({
    project_name: '',
    die_id: '',
    supplier_id: '',
    country_code: '',
    project_type: '',
    relationship_type: 'proveedor',
    delivery_date: '',
    budget_eur: '',
  })

  const [dieSearch, setDieSearch] = useState('')
  const [showDieDropdown, setShowDieDropdown] = useState(false)

  const filteredDies = diesList.filter(d => {
    const num = String(d.die_number || '').toLowerCase()
    return num.includes(dieSearch.toLowerCase())
  }).slice(0, 20)

  const selectedDie = diesList.find(d => String(d.id) === form.die_id)

  const update = (field: keyof FormState, value: string) => setForm(prev => ({ ...prev, [field]: value }))

  const isValid = form.project_name.trim().length > 0

  const handleSubmit = (e: React.FormEvent) => {
    e.preventDefault()
    if (!isValid) return

    const payload: Record<string, unknown> = {
      project_name: form.project_name.trim(),
      relationship_type: form.relationship_type,
    }
    if (form.die_id) payload.die_id = form.die_id
    if (form.supplier_id) payload.supplier_id = form.supplier_id
    if (form.country_code) payload.country_code = form.country_code
    if (form.project_type) payload.project_type = form.project_type
    if (form.delivery_date) payload.delivery_date = form.delivery_date
    if (form.budget_eur) payload.budget_eur = parseFloat(form.budget_eur)

    createMut.mutate(payload, {
      onSuccess: (data: Record<string, unknown>) => {
        navigate(data?.id ? `/external-projects/${data.id}` : '/external-projects')
      },
    })
  }

  return (
    <div className="space-y-4 max-w-3xl mx-auto">
      {/* Header */}
      <div className="flex items-center gap-3">
        <Button variant="ghost" size="sm" onClick={() => navigate('/external-projects')}>
          <ArrowLeft size={16} /> {t('common.back')}
        </Button>
        <div className="flex items-center gap-2">
          <Globe className="text-[#c8a96e]" size={24} />
          <h1 className="text-2xl font-bold text-gray-100">{t('title')}</h1>
        </div>
      </div>

      <form onSubmit={handleSubmit}>
        <Card title={t('projectData')} icon={<Globe size={18} />}>
          <div className="space-y-4">
            {/* Nombre proyecto */}
            <div>
              <label className="block text-sm font-medium text-gray-300 mb-1">
                {t('projectName')} <span className="text-red-400">*</span>
              </label>
              <input
                type="text"
                value={form.project_name}
                onChange={e => update('project_name', e.target.value)}
                placeholder={t('projectNamePlaceholder')}
                className="w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]"
                required
              />
            </div>

            {/* Troquel (search selector) */}
            <div className="relative">
              <label className="block text-sm font-medium text-gray-300 mb-1">{t('die')}</label>
              <input
                type="text"
                value={selectedDie ? String(selectedDie.die_number) : dieSearch}
                onChange={e => {
                  setDieSearch(e.target.value)
                  setShowDieDropdown(true)
                  if (form.die_id) update('die_id', '')
                }}
                onFocus={() => setShowDieDropdown(true)}
                onBlur={() => setTimeout(() => setShowDieDropdown(false), 200)}
                placeholder={t('searchDie')}
                className="w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]"
              />
              {showDieDropdown && filteredDies.length > 0 && (
                <div className="absolute z-20 mt-1 w-full bg-gray-800 border border-gray-700 rounded-lg shadow-xl max-h-48 overflow-auto">
                  {filteredDies.map(d => (
                    <button
                      key={String(d.id)}
                      type="button"
                      onMouseDown={() => {
                        update('die_id', String(d.id))
                        setDieSearch(String(d.die_number))
                        setShowDieDropdown(false)
                      }}
                      className="w-full text-left px-3 py-2 text-sm text-gray-200 hover:bg-gray-700 transition-colors"
                    >
                      <span className="font-mono">{String(d.die_number)}</span>
                      {Boolean(d.description) && <span className="text-gray-600 dark:text-gray-300 ml-2">{String(d.description)}</span>}
                    </button>
                  ))}
                </div>
              )}
            </div>

            {/* Proveedor */}
            <div>
              <label className="block text-sm font-medium text-gray-300 mb-1">{t('supplier')}</label>
              <DropdownWithAddButton<Record<string, unknown>>
                items={suppliersList}
                value={form.supplier_id}
                onChange={v => update('supplier_id', v)}
                getOptionId={s => String(s.id)}
                getOptionLabel={s => String(s.name || s.supplier_name || s.id)}
                placeholder={t('selectSupplier')}
                addModalTitle="Nuevo proveedor"
                backLabel="Volver al proyecto"
                addFields={[
                  { key: 'code', label: 'Código', required: true, placeholder: 'SUP-XXX' },
                  { key: 'name', label: 'Nombre', required: true, placeholder: 'Nombre del proveedor' },
                  { key: 'supplier_type', label: 'Tipo (manufacturer/subcontractor/distributor)', required: false, placeholder: 'manufacturer' },
                  { key: 'country_code', label: 'País (2 letras)', required: false, placeholder: 'ES' },
                ]}
                onAdd={(data) =>
                  suppliersApi.create({
                    code: String(data.code),
                    name: String(data.name),
                    supplier_type: data.supplier_type ? String(data.supplier_type) : 'manufacturer',
                    country_code: data.country_code ? String(data.country_code) : 'ES',
                  })
                }
                queryKey={['master-suppliers']}
                selectClassName="w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]"
              />
            </div>

            {/* Pais */}
            <div>
              <label className="block text-sm font-medium text-gray-300 mb-1">{t('country')}</label>
              <select
                value={form.country_code}
                onChange={e => update('country_code', e.target.value)}
                className="w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]"
              >
                <option value="">{t('selectCountry')}</option>
                {countriesData.map(c => (
                  <option key={c.code} value={c.code}>{c.code} - {c.name}</option>
                ))}
              </select>
            </div>

            {/* Tipo proyecto */}
            <div>
              <label className="block text-sm font-medium text-gray-300 mb-1">{t('projectType')}</label>
              <select
                value={form.project_type}
                onChange={e => update('project_type', e.target.value)}
                className="w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]"
              >
                <option value="">{t('selectType')}</option>
                {projectTypes.map(pt => (
                  <option key={pt.value} value={pt.value}>{pt.label}</option>
                ))}
              </select>
            </div>

            {/* Relacion */}
            <div>
              <label className="block text-sm font-medium text-gray-300 mb-1">{t('relationshipType')}</label>
              <div className="grid grid-cols-2 gap-3">
                <button
                  type="button"
                  onClick={() => update('relationship_type', 'proveedor')}
                  className={`p-3 rounded-lg border text-left transition-colors ${
                    form.relationship_type === 'proveedor'
                      ? 'border-[#c8a96e] bg-[#c8a96e]/10'
                      : 'border-gray-700 bg-gray-900 hover:border-gray-600'
                  }`}
                >
                  <p className="font-medium text-sm text-gray-200">{t('relationshipTypes.supplier')}</p>
                  <p className="text-xs text-gray-600 dark:text-gray-300 mt-1">{t('relationshipTypes.supplierDesc')}</p>
                </button>
                <button
                  type="button"
                  onClick={() => update('relationship_type', 'subcontratista')}
                  className={`p-3 rounded-lg border text-left transition-colors ${
                    form.relationship_type === 'subcontratista'
                      ? 'border-[#c8a96e] bg-[#c8a96e]/10'
                      : 'border-gray-700 bg-gray-900 hover:border-gray-600'
                  }`}
                >
                  <p className="font-medium text-sm text-gray-200">{t('relationshipTypes.subcontractor')}</p>
                  <p className="text-xs text-gray-600 dark:text-gray-300 mt-1">{t('relationshipTypes.subcontractorDesc')}</p>
                </button>
              </div>
            </div>

            {/* Fecha entrega */}
            <div>
              <label className="block text-sm font-medium text-gray-300 mb-1">{t('deliveryDate')}</label>
              <input
                type="date"
                value={form.delivery_date}
                onChange={e => update('delivery_date', e.target.value)}
                className="w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]"
              />
            </div>

            {/* Presupuesto */}
            <div>
              <label className="block text-sm font-medium text-gray-300 mb-1">{t('budget')}</label>
              <input
                type="number"
                step="0.01"
                min="0"
                value={form.budget_eur}
                onChange={e => update('budget_eur', e.target.value)}
                placeholder="0.00"
                className="w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/30 focus:border-[#c8a96e]"
              />
            </div>

            {/* Submit */}
            <div className="flex justify-end gap-3 pt-4 border-t border-gray-700">
              <Button variant="ghost" onClick={() => navigate('/external-projects')}>
                {t('common.cancel')}
              </Button>
              <Button
                variant="primary"
                icon={<Save size={16} />}
                loading={createMut.isPending}
                disabled={!isValid}
                onClick={handleSubmit}
              >
                {t('createProject')}
              </Button>
            </div>
          </div>
        </Card>
      </form>
    </div>
  )
}
