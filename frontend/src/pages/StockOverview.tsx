import { useMemo, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useSearchParams } from 'react-router-dom'
import { AlertTriangle, X, Plus } from 'lucide-react'
import { Badge, Button } from '../components/ui'
import Table, { type Column } from '../components/ui/Table'
import { useStockLevels, useStockAlerts } from '../hooks/useApi'
import { useAuth } from '../contexts/AuthContext'
import AiContextButton from '../components/AiContextButton'
import type { StockLevel, StockAlert } from '../services/types'
import { stock } from '../services/api'

export default function StockOverview() {
  const { t } = useTranslation()
  const { user } = useAuth()
  const currentCompanyId = (user as { company_id?: number } | null)?.company_id
  const [searchParams, setSearchParams] = useSearchParams()
  const belowMin = searchParams.get('below_min') === '1'
  const [showMovementModal, setShowMovementModal] = useState(false)
  const { data: levels, isLoading } = useStockLevels({ below_minimum: belowMin || undefined })
  const { data: alerts } = useStockAlerts()

  const items = useMemo(
    () => ((levels as StockLevel[]) || []).filter(s => !s.company_id || s.company_id === currentCompanyId),
    [levels, currentCompanyId]
  )
  const alertList = (alerts as StockAlert[]) || []
  const criticalAlerts = alertList.filter(a => a.severity === 'critical')

  const columns: Column<StockLevel>[] = [
    { key: 'position_code', label: 'Componente', className: 'font-mono font-semibold' },
    { key: 'die_number', label: 'Troquel', className: 'font-mono' },
    { key: 'location_name', label: t('stockOverview.ubicacion') },
    { key: 'current_quantity', label: 'Stock Actual', render: (s) => String(s.current_quantity) },
    { key: 'available_quantity', label: 'Disponible', render: (s) => {
      const below = s.available_quantity < s.min_stock_level
      return <span className={below ? 'text-paver-red font-bold' : 'text-paver-green font-medium'}>{s.available_quantity}</span>
    }},
    { key: 'min_stock_level', label: 'Minimo', render: (s) => String(s.min_stock_level) },
    {
      key: 'status', label: t('stockOverview.estado'),
      render: (s) => {
        const sev = s.available_quantity <= 0 ? 'critical' : s.available_quantity < s.min_stock_level ? 'high' : 'ok'
        return <Badge value={sev} type="stock" />
      },
    },
  ]

  return (
    <div className="space-y-4">
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-3">
        <div className="flex items-center justify-between">
          <h1 className="text-2xl font-bold text-gray-800">{t('stockOverview.title')}</h1>
          <AiContextButton module="stock" action="recommend" label={t('stockOverview.aiAlerts')} />
        </div>
        <Button onClick={() => setShowMovementModal(true)}>{t('stockOverview.registerMovement')}</Button>
      </div>

      {/* Critical alerts banner */}
      {criticalAlerts.length > 0 && (
        <div className="bg-red-50 border border-red-200 rounded-xl p-4">
          <div className="flex items-center gap-2 text-paver-red font-semibold mb-2">
            <AlertTriangle size={18} /> {t('stockOverview.criticalAlerts', {count: criticalAlerts.length})}
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-2">
            {criticalAlerts.slice(0, 6).map((a, i) => (
              <div key={i} className="text-sm bg-white rounded-lg p-2 border border-red-100">
                <span className="font-mono font-medium">{a.component_name || a.component_def_id}</span>
                <span className="text-gray-600 dark:text-gray-300 ml-2">Stock: {a.current_quantity} / Min: {a.min_stock_level}</span>
              </div>
            ))}
          </div>
        </div>
      )}

      {/* Filter */}
      <div className="flex gap-2">
        <Button variant={belowMin ? 'danger' : 'ghost'} size="sm" onClick={() => {
          const next = new URLSearchParams(searchParams)
          if (belowMin) { next.delete('below_min') } else { next.set('below_min', '1') }
          setSearchParams(next, { replace: true })
        }}>
          {belowMin ? t('stockOverview.showingBelowMin') : t('stockOverview.filterBelowMin')}
        </Button>
      </div>

      <div className="bg-white rounded-xl shadow-sm border border-gray-100">
        <Table columns={columns} data={items} loading={isLoading} emptyMessage={t('stockOverview.noData')} />
      </div>

      {/* Movement Registration Modal */}
      {showMovementModal && (
        <StockMovementModal onClose={() => setShowMovementModal(false)} />
      )}
    </div>
  )
}

function StockMovementModal({ onClose }: { onClose: () => void }) {
  const { t } = useTranslation()
  const [form, setForm] = useState({
    component_instance_id: '',
    movement_type: 'entry',
    quantity: 1,
    notes: '',
  })
  const [submitting, setSubmitting] = useState(false)
  const [error, setError] = useState('')

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault()
    if (!form.component_instance_id) return
    setSubmitting(true)
    setError('')
    try {
      await stock.createMovement({
        component_instance_id: form.component_instance_id,
        movement_type: form.movement_type,
        quantity: form.quantity,
        notes: form.notes || undefined,
      })
      onClose()
    } catch {
      setError(t('stockOverview.movementError'))
    } finally {
      setSubmitting(false)
    }
  }

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center p-4">
      <div className="fixed inset-0 bg-black/50" onClick={onClose} />
      <div className="relative bg-white rounded-xl shadow-2xl w-full max-w-md" role="dialog" aria-modal="true">
        <div className="flex items-center justify-between px-6 py-4 border-b border-gray-100">
          <h2 className="text-lg font-semibold text-gray-800">{t('stockOverview.registerMovementTitle')}</h2>
          <button onClick={onClose} className="p-1 hover:bg-gray-100 rounded-lg transition-colors" aria-label={t('stockOverview.close')}>
            <X size={20} className="text-gray-600 dark:text-gray-300" />
          </button>
        </div>
        <form onSubmit={handleSubmit} className="px-6 py-4 space-y-4">
          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1">{t('stockOverview.instanceId')} *</label>
            <input
              type="text"
              required
              value={form.component_instance_id}
              onChange={e => setForm({ ...form, component_instance_id: e.target.value })}
              placeholder={t('stockOverview.instanceIdPlaceholder')}
              className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
            />
          </div>
          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1">{t('stockOverview.movementType')} *</label>
            <select
              value={form.movement_type}
              onChange={e => setForm({ ...form, movement_type: e.target.value })}
              className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
            >
              <option value="entry">{t('stockOverview.entry')}</option>
              <option value="exit">{t('stockOverview.exit')}</option>
              <option value="transfer">{t('stockOverview.transfer')}</option>
              <option value="adjustment">{t('stockOverview.adjustment')}</option>
            </select>
          </div>
          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1">{t('stockOverview.quantity')} *</label>
            <input
              type="number"
              min={1}
              required
              value={form.quantity}
              onChange={e => setForm({ ...form, quantity: parseInt(e.target.value) || 1 })}
              className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
            />
          </div>
          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1">{t('stockOverview.notes')}</label>
            <textarea
              value={form.notes}
              onChange={e => setForm({ ...form, notes: e.target.value })}
              rows={2}
              placeholder={t('stockOverview.notesPlaceholder')}
              className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue resize-none"
            />
          </div>
          {error && (
            <div className="flex items-center gap-2 text-red-600 bg-red-50 px-3 py-2 rounded-lg text-sm">
              <AlertTriangle size={15} />
              <span>{error}</span>
            </div>
          )}
          <div className="flex justify-end gap-3 pt-2">
            <Button variant="ghost" onClick={onClose} type="button">{t('stockOverview.cancel')}</Button>
            <Button type="submit" disabled={submitting || !form.component_instance_id} icon={<Plus size={16} />}>
              {submitting ? t('stockOverview.registering') : t('stockOverview.register')}
            </Button>
          </div>
        </form>
      </div>
    </div>
  )
}
