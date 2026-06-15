import { useState, useEffect } from 'react'
import { useTranslation } from 'react-i18next'
import { X, Loader } from 'lucide-react'
import type { ComponentDef } from '../services/types'
import api from '../services/api'

interface ComponentFormModalProps {
  dieId: string
  component: ComponentDef | null
  onClose: () => void
  onSave: (component: any) => Promise<void>
}

type ComponentFlowType = 'grinding_capable' | 'direct_replacement'
type MDCTLayer = 'INFERIOR' | 'INTERMEDIA' | 'SUPERIOR'

interface MDCTRange {
  id: string
  layer: MDCTLayer
  sub_category: string
  range_min: number
  range_max: number
  manual_section: string
  material_canon: string
  hardness_canon: string
}

export default function ComponentFormModal({ dieId, component, onClose, onSave }: ComponentFormModalProps) {
  const { t } = useTranslation()
  const [isLoading, setIsLoading] = useState(false)
  const [isSaving, setIsSaving] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [mdctRanges, setMdctRanges] = useState<MDCTRange[]>([])

  // Form state
  const [mdctLayer, setMdctLayer] = useState<MDCTLayer>('INFERIOR')
  const [mdctSubCategory, setMdctSubCategory] = useState('')
  const [material, setMaterial] = useState('')
  const [unitCost, setUnitCost] = useState('')
  const [minStock, setMinStock] = useState('5')
  const [flowType, setFlowType] = useState<ComponentFlowType>('grinding_capable')
  const [nominalLength, setNominalLength] = useState('')
  const [minSafeLength, setMinSafeLength] = useState('')
  const [maxReindCycles, setMaxReindCycles] = useState('')
  const [manufacturingBatch, setManufacturingBatch] = useState('')
  const [initialInstanceCount, setInitialInstanceCount] = useState('1')
  const [supplierRef, setSupplierRef] = useState('')
  const [notes, setNotes] = useState('')

  // Load MDCT ranges on mount
  useEffect(() => {
    const loadMdctRanges = async () => {
      try {
        setIsLoading(true)
        const response = await api.get('/engineering/mdct/ranges')
        if (response.data?.items) {
          setMdctRanges(response.data.items)
        }
      } catch (err: any) {
        console.error('Error loading MDCT ranges:', err)
        setError('Error loading MDCT categories')
      } finally {
        setIsLoading(false)
      }
    }

    loadMdctRanges()
  }, [])

  // Filter subcategories by layer
  const filteredRanges = mdctRanges.filter(r => r.layer === mdctLayer)
  const uniqueSubcategories = Array.from(new Set(filteredRanges.map(r => r.sub_category)))

  const handleSave = async () => {
    try {
      setIsSaving(true)
      setError(null)

      if (!mdctSubCategory || !material || !unitCost) {
        setError(t('common.requiredFieldsMissing') || 'Missing required fields')
        setIsSaving(false)
        return
      }

      const payload = {
        die_id: dieId,
        mdct_layer: mdctLayer,
        mdct_sub_category: mdctSubCategory,
        material_name: material,
        unit_cost_eur: parseFloat(unitCost),
        min_stock_level: parseInt(minStock) || 5,
        flow_type: flowType,
        nominal_length_mm: nominalLength ? parseFloat(nominalLength) : null,
        minimum_safe_length_mm: minSafeLength ? parseFloat(minSafeLength) : null,
        max_regrind_cycles: maxReindCycles ? parseInt(maxReindCycles) : null,
        manufacturing_batch: manufacturingBatch || null,
        initial_instance_count: parseInt(initialInstanceCount) || 1,
        supplier_ref: supplierRef || null,
        notes: notes || null,
      }

      const response = await api.post('/engineering/dies/' + dieId + '/components', payload)

      if (response.data) {
        await onSave(response.data)
        onClose()
      }
    } catch (err: any) {
      setError(err.response?.data?.detail || err.message || 'Error saving component')
    } finally {
      setIsSaving(false)
    }
  }

  const isEditMode = !!component
  const isMdctMode = !isEditMode

  return (
    <div className="fixed inset-0 bg-black/50 flex items-center justify-center z-50">
      <div className="bg-white dark:bg-gray-800 rounded-lg shadow-xl max-w-3xl w-full mx-4 max-h-[90vh] overflow-y-auto">
        {/* Header */}
        <div className="flex items-center justify-between sticky top-0 bg-gray-50 dark:bg-gray-700 p-6 border-b">
          <h2 className="text-xl font-bold text-gray-900 dark:text-white">
            {isEditMode ? `${t('common.edit')} - ${component?.position_code}` : t('common.create')}
          </h2>
          <button onClick={onClose} className="p-1 hover:bg-gray-200 dark:hover:bg-gray-600 rounded transition-colors">
            <X size={20} />
          </button>
        </div>

        {/* Content */}
        <div className="p-6 space-y-4">
          {error && (
            <div className="p-4 bg-red-100 dark:bg-red-900/30 text-red-800 dark:text-red-200 rounded-lg">
              {error}
            </div>
          )}

          {isLoading ? (
            <div className="flex items-center justify-center py-12">
              <Loader className="animate-spin" size={32} />
            </div>
          ) : isMdctMode ? (
            <>
              {/* MDCT Creation Mode */}
              <div className="bg-blue-50 dark:bg-blue-900/20 border border-blue-200 dark:border-blue-700 p-4 rounded-lg">
                <h3 className="font-semibold text-blue-900 dark:text-blue-100 mb-2">
                  {t('componentList.category')} - Autocodificación MDCT v6.4
                </h3>
                <p className="text-sm text-blue-700 dark:text-blue-300">
                  La posición se asignará automáticamente según el tipo seleccionado.
                </p>
              </div>

              <div className="grid grid-cols-2 gap-4">
                {/* MDCT Layer */}
                <div>
                  <label className="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
                    Capa MDCT
                  </label>
                  <select
                    value={mdctLayer}
                    onChange={(e) => {
                      setMdctLayer(e.target.value as MDCTLayer)
                      setMdctSubCategory('')
                    }}
                    className="w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-lg dark:bg-gray-700 dark:text-white"
                  >
                    <option value="INFERIOR">INFERIOR</option>
                    <option value="INTERMEDIA">INTERMEDIA</option>
                    <option value="SUPERIOR">SUPERIOR</option>
                  </select>
                </div>

                {/* MDCT Sub-Category */}
                <div>
                  <label className="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
                    Tipo de Componente
                  </label>
                  <select
                    value={mdctSubCategory}
                    onChange={(e) => setMdctSubCategory(e.target.value)}
                    className="w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-lg dark:bg-gray-700 dark:text-white"
                  >
                    <option value="">- {t('common.select')} -</option>
                    {uniqueSubcategories.map(cat => (
                      <option key={cat} value={cat}>{cat}</option>
                    ))}
                  </select>
                </div>
              </div>

              {/* Material & Cost */}
              <div className="grid grid-cols-2 gap-4">
                <div>
                  <label className="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
                    Material *
                  </label>
                  <input
                    type="text"
                    value={material}
                    onChange={(e) => setMaterial(e.target.value)}
                    placeholder="ej: Acero AISI D2"
                    className="w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-lg dark:bg-gray-700 dark:text-white"
                  />
                </div>
                <div>
                  <label className="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
                    Costo (EUR) *
                  </label>
                  <input
                    type="number"
                    step="0.01"
                    value={unitCost}
                    onChange={(e) => setUnitCost(e.target.value)}
                    className="w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-lg dark:bg-gray-700 dark:text-white"
                  />
                </div>
              </div>

              {/* Flow Type */}
              <div>
                <label className="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                  Tipo de Flujo
                </label>
                <div className="flex gap-4">
                  <label className="flex items-center gap-2 cursor-pointer">
                    <input
                      type="radio"
                      value="grinding_capable"
                      checked={flowType === 'grinding_capable'}
                      onChange={(e) => setFlowType(e.target.value as ComponentFlowType)}
                    />
                    <span className="text-sm">Se puede afilar (Punzones, Matrices)</span>
                  </label>
                  <label className="flex items-center gap-2 cursor-pointer">
                    <input
                      type="radio"
                      value="direct_replacement"
                      checked={flowType === 'direct_replacement'}
                      onChange={(e) => setFlowType(e.target.value as ComponentFlowType)}
                    />
                    <span className="text-sm">Reemplazo directo (Muelles, Guías)</span>
                  </label>
                </div>
              </div>

              {/* Specifications - Grinding Mode */}
              {flowType === 'grinding_capable' && (
                <div className="grid grid-cols-3 gap-4 bg-amber-50 dark:bg-amber-900/10 p-4 rounded-lg">
                  <div>
                    <label className="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
                      Longitud nominal (mm)
                    </label>
                    <input
                      type="number"
                      step="0.01"
                      value={nominalLength}
                      onChange={(e) => setNominalLength(e.target.value)}
                      className="w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-lg dark:bg-gray-700 dark:text-white"
                    />
                  </div>
                  <div>
                    <label className="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
                      Longitud mínima segura (mm)
                    </label>
                    <input
                      type="number"
                      step="0.01"
                      value={minSafeLength}
                      onChange={(e) => setMinSafeLength(e.target.value)}
                      className="w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-lg dark:bg-gray-700 dark:text-white"
                    />
                  </div>
                  <div>
                    <label className="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
                      Ciclos máximos de afilado
                    </label>
                    <input
                      type="number"
                      value={maxReindCycles}
                      onChange={(e) => setMaxReindCycles(e.target.value)}
                      className="w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-lg dark:bg-gray-700 dark:text-white"
                    />
                  </div>
                </div>
              )}

              {/* Stock & Manufacturing */}
              <div className="grid grid-cols-3 gap-4">
                <div>
                  <label className="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
                    Stock Mínimo
                  </label>
                  <input
                    type="number"
                    value={minStock}
                    onChange={(e) => setMinStock(e.target.value)}
                    className="w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-lg dark:bg-gray-700 dark:text-white"
                  />
                </div>
                <div>
                  <label className="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
                    Lote de Manufactura
                  </label>
                  <input
                    type="text"
                    value={manufacturingBatch}
                    onChange={(e) => setManufacturingBatch(e.target.value)}
                    placeholder="Auto-generado si está vacío"
                    className="w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-lg dark:bg-gray-700 dark:text-white text-sm"
                  />
                </div>
                <div>
                  <label className="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
                    Instancias a crear
                  </label>
                  <input
                    type="number"
                    min="1"
                    max="100"
                    value={initialInstanceCount}
                    onChange={(e) => setInitialInstanceCount(e.target.value)}
                    className="w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-lg dark:bg-gray-700 dark:text-white"
                  />
                </div>
              </div>

              {/* Additional Fields */}
              <div className="grid grid-cols-2 gap-4">
                <div>
                  <label className="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
                    Referencia Proveedor
                  </label>
                  <input
                    type="text"
                    value={supplierRef}
                    onChange={(e) => setSupplierRef(e.target.value)}
                    className="w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-lg dark:bg-gray-700 dark:text-white"
                  />
                </div>
              </div>

              <div>
                <label className="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
                  Notas
                </label>
                <textarea
                  value={notes}
                  onChange={(e) => setNotes(e.target.value)}
                  rows={2}
                  className="w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-lg dark:bg-gray-700 dark:text-white"
                />
              </div>
            </>
          ) : (
            <p className="text-center text-gray-500">{t('common.loading')}</p>
          )}
        </div>

        {/* Footer */}
        <div className="sticky bottom-0 bg-gray-50 dark:bg-gray-700 p-6 border-t flex gap-3 justify-end">
          <button
            onClick={onClose}
            className="px-4 py-2 border border-gray-300 dark:border-gray-600 rounded-lg text-gray-700 dark:text-gray-300 hover:bg-gray-100 dark:hover:bg-gray-600 transition-colors"
          >
            {t('common.cancel')}
          </button>
          <button
            onClick={handleSave}
            disabled={isSaving || (isMdctMode && (!mdctSubCategory || !material || !unitCost))}
            className="px-6 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700 disabled:opacity-50 transition-colors flex items-center gap-2"
          >
            {isSaving && <Loader size={16} className="animate-spin" />}
            {isSaving ? t('common.saving') : t('common.save')}
          </button>
        </div>
      </div>
    </div>
  )
}
