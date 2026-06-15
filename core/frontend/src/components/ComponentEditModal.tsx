import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { X } from 'lucide-react'
import type { ComponentDef, ComponentCategory } from '../services/types'

interface ComponentEditModalProps {
  component: ComponentDef | null
  etag?: string
  onClose: () => void
  onSave: (component: ComponentDef, etag?: string) => Promise<void>
}

// Safe parse functions with NaN validation and negative value checking
const safeParseFloat = (val: string, fieldName: string): number => {
  if (val.trim() === '') return 0
  const num = parseFloat(val)
  if (isNaN(num)) throw new Error(`${fieldName} must be a valid number`)
  if (num < 0) throw new Error(`${fieldName} must be >= 0`)
  return num
}

const safeParseInt = (val: string, fieldName: string): number => {
  if (val.trim() === '') return 0
  const num = parseInt(val, 10)
  if (isNaN(num)) throw new Error(`${fieldName} must be a valid integer`)
  if (num < 0) throw new Error(`${fieldName} must be >= 0`)
  return num
}

export default function ComponentEditModal({ component, etag, onClose, onSave }: ComponentEditModalProps) {
  const { t } = useTranslation()
  const [formData, setFormData] = useState<Partial<ComponentDef>>(component || {})
  const [isSaving, setIsSaving] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [fieldErrors, setFieldErrors] = useState<Record<string, string>>({})

  if (!component) return null

  const validateForm = (): boolean => {
    const errors: Record<string, string> = {}

    // Validate required fields
    if (!formData.component_category) {
      errors.component_category = t('validation.categoryRequired') || 'Category is required'
    }

    // Validate unit cost
    const cost = formData.unit_cost_eur ?? 0
    if (isNaN(cost) || cost < 0) {
      errors.unit_cost_eur = t('validation.invalidCost') || 'Cost must be a valid positive number'
    }

    // Validate min stock level
    const stock = formData.min_stock_level ?? 0
    if (isNaN(stock) || !Number.isInteger(stock) || stock < 0) {
      errors.min_stock_level = t('validation.invalidStock') || 'Stock must be a valid non-negative integer'
    }

    setFieldErrors(errors)
    return Object.keys(errors).length === 0
  }

  const handleSave = async () => {
    // Validate form before attempting save
    if (!validateForm()) {
      setError(t('validation.formHasErrors') || 'Please fix the errors below')
      return
    }

    try {
      setIsSaving(true)
      setError(null)
      await onSave(formData as ComponentDef, etag)
      onClose()
    } catch (err: any) {
      // Handle conflict errors (409) from concurrent edits
      if (err.response?.status === 409) {
        setError(t('error.componentModified') || 'Component was modified by another user. Please reload and try again.')
      } else {
        setError(err.message || t('error.savingComponent') || 'Error saving component')
      }
    } finally {
      setIsSaving(false)
    }
  }

  const categoryOptions = [
    { value: 'punch', label: t('componentList.punch') },
    { value: 'die', label: t('componentList.dieMatrix') },
    { value: 'spring', label: t('componentList.spring') },
    { value: 'guide', label: t('componentList.guide') },
    { value: 'cutting_edge', label: t('componentList.cuttingEdge') },
    { value: 'ejector', label: t('componentList.ejector') },
    { value: 'stripper', label: t('componentList.stripper') },
    { value: 'other', label: t('componentList.other') },
  ]

  return (
    <div className="fixed inset-0 bg-black/50 flex items-center justify-center z-50">
      <div className="bg-white dark:bg-gray-800 rounded-lg shadow-xl max-w-2xl w-full mx-4 max-h-[90vh] overflow-y-auto">
        <div className="flex items-center justify-between sticky top-0 bg-gray-50 dark:bg-gray-700 p-6 border-b">
          <h2 className="text-xl font-bold text-gray-900 dark:text-white">
            {t('common.edit')} - {component?.position_code}
          </h2>
          <button
            onClick={onClose}
            className="p-1 hover:bg-gray-200 dark:hover:bg-gray-600 rounded transition-colors"
          >
            <X size={20} />
          </button>
        </div>

        <div className="p-6 space-y-4">
          {error && (
            <div className="p-4 bg-red-100 dark:bg-red-900/30 text-red-800 dark:text-red-200 rounded-lg">
              {error}
            </div>
          )}

          <div className="grid grid-cols-2 gap-4">
            <div>
              <label className="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
                {t('componentList.smartCode')}
              </label>
              <input
                type="text"
                value={formData.position_code || ''}
                disabled
                className="w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-lg bg-gray-100 dark:bg-gray-700 text-gray-500 dark:text-gray-400"
              />
            </div>

            <div>
              <label className="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
                {t('componentList.category')}
              </label>
              <select
                value={formData.component_category || ''}
                onChange={(e) => {
                  setFormData({ ...formData, component_category: e.target.value as ComponentCategory })
                  setFieldErrors({ ...fieldErrors, component_category: '' })
                }}
                className={`w-full px-3 py-2 border rounded-lg dark:bg-gray-700 dark:text-white ${
                  fieldErrors.component_category
                    ? 'border-red-500 dark:border-red-500'
                    : 'border-gray-300 dark:border-gray-600'
                }`}
              >
                <option value="">{t('common.select')}</option>
                {categoryOptions.map(opt => (
                  <option key={opt.value} value={opt.value}>{opt.label}</option>
                ))}
              </select>
              {fieldErrors.component_category && (
                <p className="mt-1 text-sm text-red-600 dark:text-red-400">{fieldErrors.component_category}</p>
              )}
            </div>

            <div>
              <label className="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
                {t('componentList.material')}
              </label>
              <input
                type="text"
                value={formData.material_name || ''}
                onChange={(e) => setFormData({ ...formData, material_name: e.target.value })}
                className="w-full px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-lg dark:bg-gray-700 dark:text-white"
              />
            </div>

            <div>
              <label className="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
                {t('componentList.cost')}
              </label>
              <input
                type="number"
                step="0.01"
                value={formData.unit_cost_eur || 0}
                onChange={(e) => {
                  try {
                    const value = safeParseFloat(e.target.value, t('componentList.cost'))
                    setFormData({ ...formData, unit_cost_eur: value })
                    setFieldErrors({ ...fieldErrors, unit_cost_eur: '' })
                  } catch (err: any) {
                    setFieldErrors({ ...fieldErrors, unit_cost_eur: err.message })
                  }
                }}
                className={`w-full px-3 py-2 border rounded-lg dark:bg-gray-700 dark:text-white ${
                  fieldErrors.unit_cost_eur
                    ? 'border-red-500 dark:border-red-500'
                    : 'border-gray-300 dark:border-gray-600'
                }`}
              />
              {fieldErrors.unit_cost_eur && (
                <p className="mt-1 text-sm text-red-600 dark:text-red-400">{fieldErrors.unit_cost_eur}</p>
              )}
            </div>

            <div className="col-span-2">
              <label className="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
                {t('componentList.stock')}
              </label>
              <input
                type="number"
                value={formData.min_stock_level || 0}
                onChange={(e) => {
                  try {
                    const value = safeParseInt(e.target.value, t('componentList.stock'))
                    setFormData({ ...formData, min_stock_level: value })
                    setFieldErrors({ ...fieldErrors, min_stock_level: '' })
                  } catch (err: any) {
                    setFieldErrors({ ...fieldErrors, min_stock_level: err.message })
                  }
                }}
                className={`w-full px-3 py-2 border rounded-lg dark:bg-gray-700 dark:text-white ${
                  fieldErrors.min_stock_level
                    ? 'border-red-500 dark:border-red-500'
                    : 'border-gray-300 dark:border-gray-600'
                }`}
              />
              {fieldErrors.min_stock_level && (
                <p className="mt-1 text-sm text-red-600 dark:text-red-400">{fieldErrors.min_stock_level}</p>
              )}
            </div>
          </div>
        </div>

        <div className="sticky bottom-0 bg-gray-50 dark:bg-gray-700 p-6 border-t flex gap-3 justify-end">
          <button
            onClick={onClose}
            className="px-4 py-2 border border-gray-300 dark:border-gray-600 rounded-lg text-gray-700 dark:text-gray-300 hover:bg-gray-100 dark:hover:bg-gray-600 transition-colors"
          >
            {t('common.cancel')}
          </button>
          <button
            onClick={handleSave}
            disabled={isSaving}
            className="px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700 disabled:opacity-50 transition-colors"
          >
            {isSaving ? t('common.saving') : t('common.save')}
          </button>
        </div>
      </div>
    </div>
  )
}
