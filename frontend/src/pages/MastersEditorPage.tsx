/**
 * MastersEditorPage.tsx
 * Pagina centralizada para editar tablas master (Suppliers, Components, Raw Materials, Customers).
 * Acceso seguro con RLS por company_id y audit trail automatico.
 *
 * Stack: React + Tailwind + lucide-react (consistente con el resto del proyecto).
 */
import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { Info } from 'lucide-react'
import CrudTable from '../components/CrudTable'

type TabKey = 'suppliers' | 'components' | 'raw_materials' | 'customers'

export default function MastersEditorPage() {
  const { t } = useTranslation()
  const [activeTab, setActiveTab] = useState<TabKey>('suppliers')

  const TABS: { key: TabKey; label: string }[] = [
    { key: 'suppliers', label: t('mastersEditor.suppliers') },
    { key: 'components', label: t('mastersEditor.components') },
    { key: 'raw_materials', label: t('mastersEditor.materials') },
    { key: 'customers', label: t('mastersEditor.customers') },
  ]

  return (
    <div className="max-w-6xl mx-auto px-4 py-6">
      <div className="mb-6">
        <h1 className="text-2xl font-bold mb-2">{t('mastersEditor.title')}</h1>
        <div className="flex items-start gap-2 px-3 py-2 bg-blue-50 border border-blue-200 text-blue-800 rounded text-sm">
          <Info size={16} className="mt-0.5 flex-shrink-0" />
          <span>{t('mastersEditor.infoText')}</span>
        </div>
      </div>

      <div className="bg-white border border-gray-200 rounded-lg shadow-sm">
        {/* Tabs */}
        <div className="border-b border-gray-200 overflow-x-auto">
          <nav className="flex" aria-label="Tabs">
            {TABS.map((tab) => (
              <button
                key={tab.key}
                onClick={() => setActiveTab(tab.key)}
                className={`px-4 py-2.5 text-sm font-medium whitespace-nowrap border-b-2 transition-colors ${
                  activeTab === tab.key
                    ? 'border-blue-600 text-blue-600'
                    : 'border-transparent text-gray-600 dark:text-gray-300 hover:text-gray-700 hover:border-gray-300'
                }`}
              >
                {tab.label}
              </button>
            ))}
          </nav>
        </div>

        {/* Panel */}
        <div className="p-4">
          {activeTab === 'suppliers' && (
            <CrudTable
              entity="suppliers"
              title={t('mastersEditor.suppliers')}
              columns={[
                { key: 'name', label: t('mastersEditor.supplierName'), type: 'text' },
                { key: 'code', label: t('mastersEditor.supplierCode'), type: 'text' },
                {
                  key: 'supplier_type',
                  label: t('mastersEditor.supplierType'),
                  type: 'select',
                  options: [
                    { value: 'manufacturer', label: t('mastersEditor.manufacturer') },
                    { value: 'distributor', label: t('mastersEditor.distributor') },
                    { value: 'subcontractor', label: t('mastersEditor.subcontractor') },
                    { value: 'service', label: t('mastersEditor.service') },
                  ],
                },
                { key: 'country_code', label: t('mastersEditor.supplierCountry'), type: 'text' },
                { key: 'payment_terms_days', label: t('mastersEditor.supplierPaymentDays'), type: 'number' },
                { key: 'contact_name', label: t('mastersEditor.supplierContact'), type: 'text' },
                { key: 'contact_email', label: t('mastersEditor.supplierEmail'), type: 'text' },
              ]}
            />
          )}

          {activeTab === 'components' && (
            <CrudTable
              entity="components"
              title={t('mastersEditor.normalizedComponents')}
              columns={[
                { key: 'name', label: t('mastersEditor.componentName'), type: 'text' },
                { key: 'part_number', label: t('mastersEditor.componentPartNumber'), type: 'text' },
                { key: 'material', label: t('mastersEditor.componentMaterial'), type: 'text' },
                { key: 'category', label: t('mastersEditor.componentCategory'), type: 'text' },
                { key: 'manufacturer', label: t('mastersEditor.componentManufacturer'), type: 'text' },
                { key: 'weight_kg', label: t('mastersEditor.componentWeight'), type: 'number' },
                { key: 'unit_cost_eur', label: t('mastersEditor.componentUnitCost'), type: 'number' },
              ]}
            />
          )}

          {activeTab === 'raw_materials' && (
            <CrudTable
              entity="raw_materials"
              title={t('mastersEditor.rawMaterials')}
              columns={[
                { key: 'material_norm', label: t('mastersEditor.rawMaterialNorm'), type: 'text' },
                { key: 'material_grade', label: t('mastersEditor.rawMaterialGrade'), type: 'text' },
                { key: 'thickness_mm', label: t('mastersEditor.rawMaterialThickness'), type: 'number' },
                { key: 'cost_per_kg', label: t('mastersEditor.rawMaterialCostKg'), type: 'number' },
              ]}
            />
          )}

          {activeTab === 'customers' && (
            <CrudTable
              entity="customers"
              title={t('mastersEditor.customers')}
              columns={[
                { key: 'name', label: t('mastersEditor.customerName'), type: 'text' },
                { key: 'tax_id', label: t('mastersEditor.customerTaxId'), type: 'text' },
                { key: 'country_code', label: t('mastersEditor.customerCountry'), type: 'text' },
                { key: 'contact_name', label: t('mastersEditor.customerContact'), type: 'text' },
                { key: 'contact_email', label: t('mastersEditor.customerEmail'), type: 'text' },
                { key: 'contact_phone', label: t('mastersEditor.customerPhone'), type: 'text' },
                { key: 'website', label: t('mastersEditor.customerWebsite'), type: 'text' },
              ]}
            />
          )}
        </div>
      </div>
    </div>
  )
}
