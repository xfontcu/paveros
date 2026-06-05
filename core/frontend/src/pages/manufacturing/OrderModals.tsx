/**
 * OrderModals - Checkout, Consumable, Add Component, Complete, and Pre-Production modals
 */
import { useState, useEffect } from 'react'
import { useTranslation } from 'react-i18next'
import { Factory, Truck, ExternalLink, LogOut, Wrench, CheckCircle, ShieldCheck, AlertCircle, X } from 'lucide-react'
import { Button } from '../../components/ui'
import { GoToMaster, AddNewButton } from '../../components/ui/DropdownActions'
import { EmptyDropdownNotice } from '../../components/ui/EmptyDropdownNotice'
import { suppliersApi } from '../../services/api'
import { methodLabels } from './shared'

// ── Checkout Modal ──
interface CheckoutModalProps {
  phaseName: string
  checkoutNotes: string
  setCheckoutNotes: (v: string) => void
  onClose: () => void
  onCheckoutOnly: () => void
  onCheckoutComplete: () => void
  isPending: boolean
}

export function CheckoutModal({ phaseName, checkoutNotes, setCheckoutNotes, onClose, onCheckoutOnly, onCheckoutComplete, isPending }: CheckoutModalProps) {
  const { t } = useTranslation()
  return (
    <div className="fixed inset-0 bg-black/50 z-50 flex items-center justify-center p-4">
      <div className="bg-white rounded-xl shadow-xl max-w-md w-full p-6 space-y-4">
        <h3 className="text-lg font-bold flex items-center gap-2">
          <LogOut size={18} className="text-paver-blue" />
          {t('manufacturingDetail.clockOutTitle')} — {phaseName}
        </h3>
        <div>
          <label className="block text-sm font-medium text-gray-700 mb-1">{t('manufacturingDetail.notesOptional')}</label>
          <textarea className="w-full border rounded-lg p-2 text-sm" rows={2}
            value={checkoutNotes} onChange={e => setCheckoutNotes(e.target.value)}
            placeholder={t('manufacturingDetail.sessionObservations')}
          />
        </div>
        <div className="bg-amber-50 rounded-lg p-3 text-sm text-amber-800">
          <strong>{t('manufacturingDetail.phaseCompleted')}</strong> {t('manufacturingDetail.phaseCompletedHint')}
        </div>
        <div className="flex gap-2 justify-end">
          <Button variant="ghost" onClick={onClose}>{t('common.cancel')}</Button>
          <Button variant="ghost" loading={isPending} onClick={onCheckoutOnly}>{t('manufacturingDetail.checkoutOnly')}</Button>
          <Button variant="success" loading={isPending} onClick={onCheckoutComplete}>
            <CheckCircle size={16} /> {t('manufacturingDetail.completePhase')}
          </Button>
        </div>
      </div>
    </div>
  )
}

// ── Consumable Modal ──
interface ConsumableModalProps {
  form: { description: string; quantity: string; unit_cost_eur: string }
  setForm: (v: { description: string; quantity: string; unit_cost_eur: string }) => void
  onClose: () => void
  onAdd: () => void
  isPending: boolean
}

export function ConsumableModal({ form, setForm, onClose, onAdd, isPending }: ConsumableModalProps) {
  const { t } = useTranslation()
  return (
    <div className="fixed inset-0 bg-black/50 z-50 flex items-center justify-center p-4">
      <div className="bg-white rounded-xl shadow-xl max-w-sm w-full p-6 space-y-4">
        <h3 className="text-lg font-bold flex items-center gap-2">
          <Wrench size={18} className="text-gray-600" />
          {t('manufacturingDetail.addConsumable')}
        </h3>
        <div>
          <label className="block text-sm font-medium text-gray-700 mb-1">{t('common.description')}</label>
          <input type="text" className="w-full border rounded-lg p-2 text-sm"
            value={form.description}
            onChange={e => setForm({ ...form, description: e.target.value })}
            placeholder={t('manufacturingDetail.consumablePlaceholder')}
          />
        </div>
        <div className="grid grid-cols-2 gap-3">
          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1">{t('manufacturingDetail.quantity')}</label>
            <input type="number" step="0.01" min="0.01" className="w-full border rounded-lg p-2 text-sm"
              value={form.quantity}
              onChange={e => setForm({ ...form, quantity: e.target.value })}
            />
          </div>
          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1">{t('manufacturingDetail.unitCostEur')}</label>
            <input type="number" step="0.01" min="0" className="w-full border rounded-lg p-2 text-sm"
              value={form.unit_cost_eur}
              onChange={e => setForm({ ...form, unit_cost_eur: e.target.value })}
              placeholder="0.00"
            />
          </div>
        </div>
        {form.description && form.unit_cost_eur && (
          <p className="text-sm text-gray-600 dark:text-gray-300">
            Total: <strong>{(parseFloat(form.quantity || '0') * parseFloat(form.unit_cost_eur || '0')).toFixed(2)} EUR</strong>
          </p>
        )}
        <div className="flex gap-2 justify-end">
          <Button variant="ghost" onClick={onClose}>{t('common.cancel')}</Button>
          <Button loading={isPending} disabled={!form.description || !form.unit_cost_eur} onClick={onAdd}>
            {t('manufacturingDetail.addBtn')}
          </Button>
        </div>
      </div>
    </div>
  )
}

// ── Add Component Modal ──
interface AddComponentModalProps {
  form: {
    component_def_id: string; quantity_planned: number; manufacturing_method: string;
    supplier_id: string; external_cost: string; external_po_number: string;
    delivery_date: string; estimated_unit_cost: string; notes: string;
  }
  setForm: (v: AddComponentModalProps['form']) => void
  dieComps: Array<Record<string, unknown>>
  onClose: () => void
  onAdd: () => void
  isPending: boolean
}

export function AddComponentModal({ form, setForm, dieComps, onClose, onAdd, isPending }: AddComponentModalProps) {
  const { t } = useTranslation()
  const [supplierList, setSupplierList] = useState<Array<{ id: string; supplier_code: string; name: string }>>([])

  useEffect(() => {
    suppliersApi.list({ page_size: 200 }).then((data: { items?: Array<{ id: string; supplier_code: string; name: string }> } | Array<{ id: string; supplier_code: string; name: string }>) => {
      setSupplierList(Array.isArray(data) ? data : data.items || [])
    }).catch(() => {})
  }, [])

  return (
    <div className="fixed inset-0 bg-black/50 z-50 flex items-center justify-center p-4">
      <div className="bg-white rounded-xl shadow-xl max-w-lg w-full p-6 space-y-4 max-h-[90vh] overflow-y-auto">
        <h3 className="text-lg font-bold">{t('manufacturingDetail.addComponentToOF')}</h3>
        <div>
          <label className="block text-sm font-medium text-gray-700 mb-1">{t('manufacturingDetail.component')}</label>
          {dieComps.length === 0 ? (
            <EmptyDropdownNotice
              entity="componentes del troquel"
              masterPath="/components/new"
              hint="Crea componentes para el troquel antes de añadirlos a la OF"
            />
          ) : (
            <select className="w-full border rounded-lg p-2 text-sm"
              value={form.component_def_id}
              onChange={e => setForm({ ...form, component_def_id: e.target.value })}
            >
              <option value="">{t('manufacturingDetail.selectComponent')}</option>
              {dieComps.map((dc) => (
                <option key={String(dc.id)} value={String(dc.id)}>
                  {String(dc.position_code).trim()}-{String(dc.revisión_code).trim()} · {String(dc.component_category)} · {String(dc.material_name || '')}
                </option>
              ))}
            </select>
          )}
        </div>
        <div className="grid grid-cols-2 gap-3">
          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1">{t('manufacturingDetail.quantity')}</label>
            <input type="number" min={1} className="w-full border rounded-lg p-2 text-sm"
              value={form.quantity_planned}
              onChange={e => setForm({ ...form, quantity_planned: parseInt(e.target.value) || 1 })}
            />
          </div>
          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1">{t('manufacturingDetail.estimatedUnitCost')}</label>
            <input type="number" step="0.01" className="w-full border rounded-lg p-2 text-sm"
              value={form.estimated_unit_cost}
              onChange={e => setForm({ ...form, estimated_unit_cost: e.target.value })}
              placeholder="EUR"
            />
          </div>
        </div>
        <div>
          <label className="block text-sm font-medium text-gray-700 mb-1">{t('manufacturingDetail.manufacturingMethod')}</label>
          <div className="flex gap-4">
            {(['internal', 'subcontract'] as const).map(m => (
              <label key={m} className="flex items-center gap-2 cursor-pointer">
                <input type="radio" name="method" value={m}
                  checked={form.manufacturing_method === m}
                  onChange={() => setForm({ ...form, manufacturing_method: m })}
                />
                <span className="text-sm flex items-center gap-1">
                  {m === 'internal' ? <Factory size={14} /> : <Truck size={14} />}
                  {methodLabels[m]}
                </span>
              </label>
            ))}
          </div>
        </div>
        {form.manufacturing_method === 'subcontract' && (
          <div className="space-y-3 bg-purple-50 p-3 rounded-lg">
            <div className="text-sm font-medium text-purple-800 flex items-center gap-1">
              <ExternalLink size={14} /> {t('manufacturingDetail.subcontractData')}
            </div>
            <div>
              <div className="flex items-center gap-1 mb-1">
                <label className="text-sm text-gray-700">{t('manufacturingDetail.supplier')}</label>
                <GoToMaster path="/suppliers" title="Proveedores" />
                <AddNewButton path="/suppliers/new" title="Proveedor" />
              </div>
              {supplierList.length === 0 ? (
                <EmptyDropdownNotice
                  entity="proveedores"
                  masterPath="/suppliers/new"
                  hint="Da de alta proveedores antes de subcontratar"
                />
              ) : (
                <select className="w-full border rounded-lg p-2 text-sm"
                  value={form.supplier_id}
                  onChange={e => setForm({ ...form, supplier_id: e.target.value })}
                >
                  <option value="">{t('manufacturingDetail.selectSupplier')}</option>
                  {supplierList.map(s => (
                    <option key={s.id} value={s.id}>{s.supplier_code} — {s.name}</option>
                  ))}
                </select>
              )}
            </div>
            <div>
              <label className="block text-sm text-gray-700 mb-1">{t('manufacturingDetail.externalCost')}</label>
              <input type="number" step="0.01" className="w-full border rounded-lg p-2 text-sm"
                value={form.external_cost} onChange={e => setForm({ ...form, external_cost: e.target.value })} placeholder="EUR"
              />
            </div>
            <div>
              <label className="block text-sm text-gray-700 mb-1">{t('manufacturingDetail.poNumber')}</label>
              <input type="text" className="w-full border rounded-lg p-2 text-sm"
                value={form.external_po_number} onChange={e => setForm({ ...form, external_po_number: e.target.value })} placeholder="PO-2026-XXX"
              />
            </div>
            <div>
              <label className="block text-sm text-gray-700 mb-1">{t('manufacturingDetail.deliveryDate')}</label>
              <input type="date" className="w-full border rounded-lg p-2 text-sm"
                value={form.delivery_date} onChange={e => setForm({ ...form, delivery_date: e.target.value })}
              />
            </div>
          </div>
        )}
        <div>
          <label className="block text-sm font-medium text-gray-700 mb-1">{t('common.notes')}</label>
          <textarea className="w-full border rounded-lg p-2 text-sm" rows={2}
            value={form.notes} onChange={e => setForm({ ...form, notes: e.target.value })}
          />
        </div>
        <div className="flex gap-2 justify-end">
          <Button variant="ghost" onClick={onClose}>{t('common.cancel')}</Button>
          <Button loading={isPending} disabled={!form.component_def_id} onClick={onAdd}>{t('manufacturingDetail.addBtn')}</Button>
        </div>
      </div>
    </div>
  )
}

// ── Complete Component Modal ──
interface CompleteModalProps {
  form: { quantity_completed: number; actual_unit_cost: string; internal_hours: string; create_instances: boolean }
  setForm: (v: CompleteModalProps['form']) => void
  onClose: () => void
  onComplete: () => void
  isPending: boolean
}

export function CompleteModal({ form, setForm, onClose, onComplete, isPending }: CompleteModalProps) {
  const { t } = useTranslation()
  return (
    <div className="fixed inset-0 bg-black/50 z-50 flex items-center justify-center p-4">
      <div className="bg-white rounded-xl shadow-xl max-w-md w-full p-6 space-y-4">
        <h3 className="text-lg font-bold">{t('manufacturingDetail.completeManufacturing')}</h3>
        <div>
          <label className="block text-sm font-medium text-gray-700 mb-1">{t('manufacturingDetail.quantityCompleted')}</label>
          <input type="number" min={1} className="w-full border rounded-lg p-2 text-sm"
            value={form.quantity_completed}
            onChange={e => setForm({ ...form, quantity_completed: parseInt(e.target.value) || 1 })}
          />
        </div>
        <div className="grid grid-cols-2 gap-3">
          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1">{t('manufacturingDetail.actualUnitCost')}</label>
            <input type="number" step="0.01" className="w-full border rounded-lg p-2 text-sm"
              value={form.actual_unit_cost}
              onChange={e => setForm({ ...form, actual_unit_cost: e.target.value })}
              placeholder="EUR"
            />
          </div>
          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1">{t('manufacturingDetail.internalHours')}</label>
            <input type="number" step="0.5" className="w-full border rounded-lg p-2 text-sm"
              value={form.internal_hours}
              onChange={e => setForm({ ...form, internal_hours: e.target.value })}
            />
          </div>
        </div>
        <label className="flex items-center gap-2 cursor-pointer">
          <input type="checkbox" checked={form.create_instances}
            onChange={e => setForm({ ...form, create_instances: e.target.checked })}
          />
          <span className="text-sm">{t('manufacturingDetail.createInstancesAuto')}</span>
        </label>
        <div className="flex gap-2 justify-end">
          <Button variant="ghost" onClick={onClose}>{t('common.cancel')}</Button>
          <Button variant="success" loading={isPending} onClick={onComplete}>
            <CheckCircle size={16} /> {t('manufacturingDetail.completeBtn')}
          </Button>
        </div>
      </div>
    </div>
  )
}

// ── Pre-Production Gate Modal ──
interface PreproductionModalProps {
  data: {
    result: string
    checks: Array<{ category: string; item: string; status: string; detail: string }>
    blockers: number; warnings: number; passes: number
  }
  onClose: () => void
}

export function PreproductionModal({ data: ppData, onClose }: PreproductionModalProps) {
  const { t } = useTranslation()
  const statusIcon = (s: string) =>
    s === 'pass' ? <CheckCircle size={14} className="text-green-500" /> :
    s === 'warning' ? <AlertCircle size={14} className="text-amber-500" /> :
    <X size={14} className="text-red-500 bg-red-100 rounded-full" />
  const catLabel: Record<string, string> = { machine: t('manufacturingDetail.catMachine'), die: t('manufacturingDetail.catDie'), traceability: t('manufacturingDetail.catTraceability') }

  return (
    <div className="fixed inset-0 bg-black/50 z-50 flex items-center justify-center p-4">
      <div className="bg-white rounded-xl shadow-xl max-w-lg w-full p-6 space-y-4">
        <div className="flex items-center justify-between">
          <h3 className="text-lg font-bold flex items-center gap-2">
            <ShieldCheck size={20} className={ppData.result === 'GO' ? 'text-green-600' : 'text-red-600'} />
            Pre-Production Gate
          </h3>
          <button onClick={onClose} className="p-1 hover:bg-gray-100 rounded" aria-label={t('common.close')}><X size={20} /></button>
        </div>
        <div className={`text-center py-3 rounded-lg text-2xl font-black ${
          ppData.result === 'GO' ? 'bg-green-50 text-green-700' : 'bg-red-50 text-red-700'
        }`}>
          {ppData.result}
        </div>
        <div className="flex gap-4 justify-center text-sm">
          <span className="text-green-600 font-medium">{ppData.passes} pass</span>
          <span className="text-amber-500 font-medium">{ppData.warnings} warnings</span>
          <span className="text-red-600 font-medium">{ppData.blockers} blockers</span>
        </div>
        {ppData.checks.length > 0 && (
          <table className="w-full text-sm">
            <thead>
              <tr className="text-left text-gray-600 dark:text-gray-300 border-b">
                <th className="py-2 pr-2">{t('manufacturingDetail.category')}</th>
                <th className="py-2 pr-2">{t('manufacturingDetail.check')}</th>
                <th className="py-2 pr-2">{t('common.status')}</th>
                <th className="py-2">{t('common.details')}</th>
              </tr>
            </thead>
            <tbody>
              {ppData.checks.map((ck, i) => (
                <tr key={i} className="border-b last:border-0">
                  <td className="py-1.5 pr-2 text-gray-600 dark:text-gray-300">{catLabel[ck.category] || ck.category}</td>
                  <td className="py-1.5 pr-2 font-medium">{ck.item}</td>
                  <td className="py-1.5 pr-2">{statusIcon(ck.status)}</td>
                  <td className="py-1.5 text-gray-600">{ck.detail}</td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
        <div className="flex justify-end">
          <Button variant="ghost" onClick={onClose}>{t('common.close')}</Button>
        </div>
      </div>
    </div>
  )
}
