/**
 * IncidentCreateForm - Modal for creating a new incident
 */
import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { AlertOctagon, AlertTriangle, Plus, X } from 'lucide-react'
import { useCreateIncident, useManufacturingOrders } from '../../hooks/useApi'
import { incidentTypeLabels, ManufacturingOrder } from './shared'

interface IncidentCreateFormProps {
  onClose: () => void
}

export default function IncidentCreateForm({ onClose }: IncidentCreateFormProps) {
  const { t } = useTranslation()
  const createIncident = useCreateIncident()
  const { data: ofsData } = useManufacturingOrders()
  const ofsList = (Array.isArray(ofsData) ? ofsData : (ofsData as { items?: ManufacturingOrder[] })?.items ?? []) as ManufacturingOrder[]

  const [form, setForm] = useState({
    of_id: '',
    incident_type: 'machine_stop',
    severity: 'medium' as string,
    description: '',
  })

  const handleChange = (e: React.ChangeEvent<HTMLInputElement | HTMLSelectElement | HTMLTextAreaElement>) => {
    setForm(prev => ({ ...prev, [e.target.name]: e.target.value }))
  }

  const handleSubmit = (e: React.FormEvent) => {
    e.preventDefault()
    createIncident.mutate(
      {
        of_id: form.of_id || undefined,
        incident_type: form.incident_type,
        severity: form.severity,
        description: form.description || undefined,
      },
      { onSuccess: () => onClose() }
    )
  }

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/50" onClick={onClose}>
      <div className="bg-white rounded-2xl shadow-xl w-full max-w-lg mx-4 max-h-[90vh] overflow-y-auto" onClick={e => e.stopPropagation()}>
        <div className="flex items-center justify-between px-6 py-4 border-b border-gray-100">
          <div className="flex items-center gap-2">
            <AlertOctagon size={20} className="text-paver-blue" />
            <h2 className="text-lg font-bold text-gray-800">{t('incidents.newIncident')}</h2>
          </div>
          <button onClick={onClose} className="p-1.5 hover:bg-gray-100 rounded-lg transition-colors" aria-label={t('common.close')}>
            <X size={18} className="text-gray-600 dark:text-gray-300" />
          </button>
        </div>

        <form onSubmit={handleSubmit} className="p-6 space-y-4">
          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1">{t('incidents.manufacturingOrder')}</label>
            <select name="of_id" value={form.of_id} onChange={handleChange}
              className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
            >
              <option value="">{t('incidents.noAssociatedOF')}</option>
              {ofsList.map(of => (<option key={of.id} value={of.id}>{of.of_number}</option>))}
            </select>
          </div>

          <div className="grid grid-cols-2 gap-4">
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1">{t('incidents.typeRequired')}</label>
              <select name="incident_type" value={form.incident_type} onChange={handleChange} required
                className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
              >
                {Object.entries(incidentTypeLabels).map(([value, label]) => (
                  <option key={value} value={value}>{label}</option>
                ))}
              </select>
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1">{t('incidents.severityRequired')}</label>
              <select name="severity" value={form.severity} onChange={handleChange} required
                className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
              >
                <option value="low">{t('incidents.severityLow')}</option>
                <option value="medium">{t('incidents.severityMedium')}</option>
                <option value="high">{t('incidents.severityHigh')}</option>
                <option value="critical">{t('incidents.severityCritical')}</option>
              </select>
            </div>
          </div>

          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1">{t('common.description')}</label>
            <textarea name="description" value={form.description} onChange={handleChange} rows={4}
              placeholder={t('incidents.descriptionPlaceholder')}
              className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue resize-none"
            />
          </div>

          {createIncident.isError && (
            <div className="flex items-center gap-2 text-red-600 bg-red-50 px-3 py-2 rounded-lg text-sm">
              <AlertTriangle size={15} />
              <span>{t('incidents.createError')}</span>
            </div>
          )}

          <div className="flex justify-end gap-3 pt-2">
            <button type="button" onClick={onClose} className="px-4 py-2 text-sm text-gray-600 hover:bg-gray-100 rounded-lg transition-colors">{t('common.cancel')}</button>
            <button type="submit" disabled={createIncident.isPending || !form.incident_type}
              className="flex items-center gap-2 px-4 py-2 bg-paver-blue text-white rounded-lg hover:bg-paver-blue/90 transition-colors text-sm font-medium disabled:opacity-50 disabled:cursor-not-allowed"
            >
              {createIncident.isPending ? (
                <svg className="animate-spin h-4 w-4" viewBox="0 0 24 24">
                  <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" fill="none" />
                  <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8v4a4 4 0 00-4 4H4z" />
                </svg>
              ) : (<Plus size={16} />)}
              {t('incidents.createIncident')}
            </button>
          </div>
        </form>
      </div>
    </div>
  )
}
