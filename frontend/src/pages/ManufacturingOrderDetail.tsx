/**
 * ManufacturingOrderDetail - Thin orchestrator
 * Manages state, mutations and delegates rendering to sub-components.
 */
import { useState, useEffect, useCallback, Fragment } from 'react'
import { useTranslation } from 'react-i18next'
import { useParams, useNavigate } from 'react-router-dom'
import {
  ArrowLeft, Plus, CheckCircle, Factory, Package, Truck,
  Trash2, Hash, ChevronDown, ChevronRight, ShieldCheck,
} from 'lucide-react'
import EntityLink from '../components/ui/EntityLink'
import { Button, Badge, Card } from '../components/ui'
import {
  useManufacturingOrder, useOFComponents, useAddOFComponent,
  useCompleteOFComponent, useDeleteOFComponent,
  useHermesCost, useCostBreakdown, useCheckin, useCheckout,
  useAddConsumable,
  useOFQualityFlags, useAcknowledgeFlag,
  usePreproductionCheck,
} from '../hooks/useApi'
import { usePermissions } from '../hooks/usePermissions'
import OFPhaseTracker from '../components/OFPhaseTracker'
import CascadeTreeView from '../components/CascadeTreeView'
import DocumentPanel from '../components/DocumentPanel'
import { components as componentsApi } from '../services/api'
import { useQuery } from '@tanstack/react-query'
import { methodLabels, lineStatusColors, lineStatusLabels, sessionLabels, CostBreakdownData } from './manufacturing/shared'
import OrderQualitySection from './manufacturing/OrderQualitySection'
import OrderCostBreakdown from './manufacturing/OrderCostBreakdown'
import OrderInspectionModal from './manufacturing/OrderInspectionModal'
import { CheckoutModal, ConsumableModal, AddComponentModal, CompleteModal, PreproductionModal } from './manufacturing/OrderModals'

export default function ManufacturingOrderDetail() {
  const { t } = useTranslation()
  const { id } = useParams<{ id: string }>()
  const navigate = useNavigate()
  const { canWrite } = usePermissions()

  // Data queries
  const { data: ofData, isLoading } = useManufacturingOrder(id!)
  const { data: ofComponents, isLoading: loadingComps } = useOFComponents(id!)
  const { data: hermes } = useHermesCost(id!)
  const { data: costData } = useCostBreakdown(id!)
  const { data: qfData } = useOFQualityFlags(id!)

  // Mutations
  const addMut = useAddOFComponent()
  const completeMut = useCompleteOFComponent()
  const deleteMut = useDeleteOFComponent()
  const checkinMut = useCheckin()
  const checkoutMut = useCheckout()
  const addConsumableMut = useAddConsumable()

  const ackFlagMut = useAcknowledgeFlag()
  const preproductionMut = usePreproductionCheck()

  // Modal state
  const [showPreproductionModal, setShowPreproductionModal] = useState(false)
  const [checkoutModal, setCheckoutModal] = useState<{ phaseId: string; lineId: string; phaseName: string } | null>(null)
  const [checkoutNotes, setCheckoutNotes] = useState('')
  const [consumableModal, setConsumableModal] = useState<{ phaseId: string; lineId: string } | null>(null)
  const [consumableForm, setConsumableForm] = useState({ description: '', quantity: '1', unit_cost_eur: '' })
  const [showAddModal, setShowAddModal] = useState(false)
  const [showCompleteModal, setShowCompleteModal] = useState<string | null>(null)
  const [showInspectionModal, setShowInspectionModal] = useState<string | null>(null)
  const [expandedRow, setExpandedRow] = useState<string | null>(null)

  // Form state
  const [addForm, setAddForm] = useState({
    component_def_id: '', quantity_planned: 1, manufacturing_method: 'internal',
    supplier_id: '', external_cost: '', external_po_number: '', delivery_date: '',
    estimated_unit_cost: '', notes: '',
  })
  const [completeForm, setCompleteForm] = useState({
    quantity_completed: 1, actual_unit_cost: '', internal_hours: '', create_instances: true,
  })

  // Unsaved changes warning
  const hasUnsavedChanges = showAddModal && addForm.component_def_id !== '' ||
    showCompleteModal !== null && (completeForm.actual_unit_cost !== '' || completeForm.internal_hours !== '')

  const handleBeforeUnload = useCallback((e: BeforeUnloadEvent) => {
    if (hasUnsavedChanges) e.preventDefault()
  }, [hasUnsavedChanges])

  useEffect(() => {
    window.addEventListener('beforeunload', handleBeforeUnload)
    return () => window.removeEventListener('beforeunload', handleBeforeUnload)
  }, [handleBeforeUnload])

  // Die components for add modal
  const dieId = (ofData as Record<string, unknown>)?.die_id as string
  const { data: dieComponents } = useQuery({
    queryKey: ['die-components-for-of', dieId],
    queryFn: () => componentsApi.list({ die_id: dieId, page_size: 100 }),
    enabled: !!dieId && showAddModal,
  })

  if (isLoading) return <div className="animate-pulse"><div className="h-64 bg-gray-100 rounded-xl" /></div>
  const of = ofData as Record<string, unknown> | undefined
  if (!of) return <div className="text-center py-12 text-gray-400">{t('mfgOrder.notFound')}</div>

  const status = String(of.status)
   
  const comps: Array<Record<string, any>> = (Array.isArray(ofComponents) ? ofComponents : []) as Array<Record<string, any>>
  const hermesData = hermes as Record<string, unknown> | undefined
  const dieComps = ((dieComponents as { items: Array<Record<string, unknown>> })?.items ||
    (dieComponents as Array<Record<string, unknown>>)) || []

  // Handlers
  const handleAddComponent = () => {
    if (!addForm.component_def_id) return
    const payload: Record<string, unknown> = {
      component_def_id: addForm.component_def_id,
      quantity_planned: addForm.quantity_planned,
      manufacturing_method: addForm.manufacturing_method,
    }
    if (addForm.manufacturing_method === 'subcontract') {
      if (addForm.supplier_id) payload.supplier_id = addForm.supplier_id
      if (addForm.external_cost) payload.external_cost = parseFloat(addForm.external_cost)
      if (addForm.external_po_number) payload.external_po_number = addForm.external_po_number
      if (addForm.delivery_date) payload.delivery_date = addForm.delivery_date
    }
    if (addForm.estimated_unit_cost) payload.estimated_unit_cost = parseFloat(addForm.estimated_unit_cost)
    if (addForm.notes) payload.notes = addForm.notes
    addMut.mutate({ ofId: id!, data: payload }, {
      onSuccess: () => {
        setShowAddModal(false)
        setAddForm({ component_def_id: '', quantity_planned: 1, manufacturing_method: 'internal', supplier_id: '', external_cost: '', external_po_number: '', delivery_date: '', estimated_unit_cost: '', notes: '' })
      }
    })
  }

  const handleComplete = (lineId: string) => {
    const payload: Record<string, unknown> = {
      quantity_completed: completeForm.quantity_completed,
      create_instances: completeForm.create_instances,
    }
    if (completeForm.actual_unit_cost) payload.actual_unit_cost = parseFloat(completeForm.actual_unit_cost)
    if (completeForm.internal_hours) payload.internal_hours = parseFloat(completeForm.internal_hours)
    completeMut.mutate({ ofId: id!, lineId, data: payload }, {
      onSuccess: () => {
        setShowCompleteModal(null)
        setCompleteForm({ quantity_completed: 1, actual_unit_cost: '', internal_hours: '', create_instances: true })
      }
    })
  }

  // Totals
  const totalEstimated = comps.reduce((s, c) => s + (Number(c.estimated_unit_cost) || 0) * (Number(c.quantity_planned) || 0), 0)
  const totalActual = comps.reduce((s, c) => {
    if (c.manufacturing_method === 'subcontract') return s + (Number(c.external_cost) || 0) * (Number(c.quantity_completed) || 0)
    return s + (Number(c.actual_unit_cost) || 0) * (Number(c.quantity_completed) || 0)
  }, 0)
  const totalSubcontract = comps.filter(c => c.manufacturing_method === 'subcontract')
    .reduce((s, c) => s + (Number(c.external_cost) || 0) * (Number(c.quantity_planned) || 0), 0)

  return (
    <div className="space-y-4">
      {/* Header */}
      <div className="flex flex-col sm:flex-row sm:items-center gap-3">
        <Button variant="ghost" size="sm" onClick={() => navigate('/manufacturing-orders')}>
          <ArrowLeft size={16} /> {t('common.back')}
        </Button>
        <div className="flex-1">
          <div className="flex items-center gap-3">
            <Factory size={24} className="text-paver-blue" />
            <h1 className="text-2xl font-bold text-gray-800 font-mono">{String(of.of_number)}</h1>
            <Badge value={status} type="wo-status" />
            <Badge value={String(of.priority)} type="priority" />
          </div>
          <p className="text-sm text-gray-500 mt-1 flex items-center gap-2 flex-wrap">
            <span>{t('mfgOrder.die')}:</span>
            <EntityLink type="die" id={dieId} label={String(of.die_number || '')} fallback={t('mfgOrder.noDie')} className="text-sm" />
            {of.assigned_to_name ? <><span>·</span> {t('mfgOrder.operator')}: <EntityLink type="staff" id={of.assigned_to as string} label={String(of.assigned_to_name)} showIcon={false} className="text-sm" /></> : null}
          </p>
        </div>
        {(status === 'draft' || status === 'active') && (
          <Button
            size="sm"
            variant={preproductionMut.data?.result === 'GO' ? 'success' : 'secondary'}
            loading={preproductionMut.isPending}
            onClick={() => preproductionMut.mutate(id!, { onSuccess: () => setShowPreproductionModal(true) })}
          >
            <ShieldCheck size={16} /> {t('manufacturingOrderDetail.preProduction')}
          </Button>
        )}
      </div>

      {/* Info + Costs */}
      <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
        <Card title={t('mfgOrder.info')}>
          <dl className="grid grid-cols-2 gap-2 text-sm">
            {[
              ['OF', String(of.of_number)], [t('common.status'), status], [t('common.priority'), String(of.priority)],
              [t('mfgOrder.batch'), String(of.batch_size || '-')],
              [t('mfgOrder.start'), of.actual_start ? new Date(String(of.actual_start)).toLocaleDateString('es-ES') : '-'],
              [t('mfgOrder.end'), of.actual_end ? new Date(String(of.actual_end)).toLocaleDateString('es-ES') : '-'],
            ].map(([k, v]) => (
              <div key={String(k)}><dt className="text-gray-500">{String(k)}</dt><dd className="font-medium">{String(v ?? '-')}</dd></div>
            ))}
          </dl>
        </Card>
        <Card title={t('mfgOrder.hermesCosts')}>
          <dl className="space-y-2 text-sm">
            <div className="flex justify-between"><dt className="text-gray-500">{t('mfgOrder.estimatedComponents')}</dt><dd className="font-medium">{totalEstimated.toFixed(2)} EUR</dd></div>
            <div className="flex justify-between"><dt className="text-gray-500">{t('mfgOrder.subcontracting')}</dt><dd className="font-medium">{totalSubcontract.toFixed(2)} EUR</dd></div>
            <div className="flex justify-between"><dt className="text-gray-500">{t('mfgOrder.labor')}</dt><dd className="font-medium">{Number(of.hermes_labor_cost || hermesData?.labor_cost || 0).toFixed(2)} EUR</dd></div>
            <div className="flex justify-between border-t pt-2 mt-2"><dt className="text-gray-700 font-semibold">{t('mfgOrder.actualComponents')}</dt><dd className="font-bold text-lg text-paver-blue">{totalActual.toFixed(2)} EUR</dd></div>
          </dl>
        </Card>
        <Card title={t('mfgOrder.timeSessions')}>
          {(of.time_sessions_summary as Array<Record<string, unknown>>)?.length > 0 ? (
            <dl className="space-y-1 text-sm">
              {(of.time_sessions_summary as Array<Record<string, unknown>>).map((s) => (
                <div key={String(s.session_type)} className="flex justify-between">
                  <dt className="text-gray-500">{sessionLabels[String(s.session_type)] || String(s.session_type)}</dt>
                  <dd className="font-medium">{Number(s.total_minutes)} min ({Number(s.session_count)}x)</dd>
                </div>
              ))}
            </dl>
          ) : (<p className="text-sm text-gray-400">{t('mfgOrder.noSessions')}</p>)}
        </Card>
      </div>

      {/* Components Table */}
      <Card title={
        <div className="flex items-center justify-between w-full">
          <span className="flex items-center gap-2"><Package size={18} /> {t('mfgOrder.componentsToManufacture')} ({comps.length})</span>
          {canWrite('gmao') && (status === 'draft' || status === 'active') && (
            <Button size="sm" icon={<Plus size={14} />} onClick={() => setShowAddModal(true)}>{t('mfgOrder.addComponent')}</Button>
          )}
        </div>
      }>
        {loadingComps ? (<div className="animate-pulse h-20 bg-gray-50 rounded" />)
        : comps.length === 0 ? (<p className="text-sm text-gray-400 py-4 text-center">{t('mfgOrder.noComponents')}</p>)
        : (
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="text-left text-gray-500 border-b">
                  <th className="py-2 pr-1 w-6"></th><th className="py-2 pr-3">{t('mfgOrder.columnPosition')}</th><th className="py-2 pr-3">{t('mfgOrder.columnCategory')}</th>
                  <th className="py-2 pr-3">{t('mfgOrder.columnMaterial')}</th><th className="py-2 pr-3">{t('mfgOrder.columnMethod')}</th><th className="py-2 pr-3">{t('mfgOrder.columnSupplier')}</th>
                  <th className="py-2 pr-3">{t('mfgOrder.columnQty')}</th><th className="py-2 pr-3">{t('mfgOrder.columnBatch')}</th><th className="py-2 pr-3">{t('mfgOrder.columnEstimatedCost')}</th>
                  <th className="py-2 pr-3">{t('mfgOrder.columnStatus')}</th><th className="py-2 pr-3">{t('mfgOrder.columnInspection')}</th><th className="py-2">{t('mfgOrder.columnActions')}</th>
                </tr>
              </thead>
              <tbody>
                {comps.map((c) => (<Fragment key={String(c.id)}>
                  <tr className="border-b last:border-0 hover:bg-gray-50">
                    <td className="py-2 pr-1">
                      <button onClick={() => setExpandedRow(expandedRow === String(c.id) ? null : String(c.id))} className="text-gray-400 hover:text-gray-600">
                        {expandedRow === String(c.id) ? <ChevronDown size={14} /> : <ChevronRight size={14} />}
                      </button>
                    </td>
                    <td className="py-2 pr-3 font-mono font-medium">{String(c.position_code).trim()}-{String(c.revisión_code).trim()}</td>
                    <td className="py-2 pr-3"><Badge value={String(c.component_category)} type="custom" /></td>
                    <td className="py-2 pr-3 text-xs text-gray-600"><EntityLink type="raw-material" id={c.material_id} label={c.material_name} showIcon={false} fallback="-" /></td>
                    <td className="py-2 pr-3">
                      <span className={`inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-xs font-medium ${c.manufacturing_method === 'subcontract' ? 'bg-purple-100 text-purple-800' : 'bg-blue-100 text-blue-800'}`}>
                        {c.manufacturing_method === 'subcontract' ? <Truck size={12} /> : <Factory size={12} />}
                        {methodLabels[String(c.manufacturing_method)] || String(c.manufacturing_method)}
                      </span>
                    </td>
                    <td className="py-2 pr-3 text-xs"><EntityLink type="supplier" id={c.supplier_id} label={c.supplier_name} showIcon={false} fallback="-" /></td>
                    <td className="py-2 pr-3 font-medium">
                      <span className={Number(c.quantity_completed) >= Number(c.quantity_planned) ? 'text-green-600' : ''}>{Number(c.quantity_completed)}/{Number(c.quantity_planned)}</span>
                    </td>
                    <td className="py-2 pr-3"><span className="flex items-center gap-1 text-xs font-mono text-gray-500"><Hash size={12} />{String(c.batch_number || '-')}</span></td>
                    <td className="py-2 pr-3 text-xs">{c.manufacturing_method === 'subcontract' ? `${Number(c.external_cost || 0).toFixed(2)} EUR` : `${Number(c.estimated_unit_cost || 0).toFixed(2)} EUR`}</td>
                    <td className="py-2 pr-3"><span className={`inline-flex items-center px-2 py-0.5 rounded-full text-xs font-medium ${lineStatusColors[String(c.line_status)] || 'bg-gray-100 text-gray-600'}`}>{lineStatusLabels[String(c.line_status)] || String(c.line_status)}</span></td>
                    <td className="py-2 pr-3"><button onClick={() => setShowInspectionModal(String(c.id))} className="p-1 hover:bg-amber-50 rounded text-amber-600" title={t('manufacturingOrderDetail.informeDimensional')}><svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round"><path d="M21.3 15.3a2.4 2.4 0 0 1 0 3.4l-2.6 2.6a2.4 2.4 0 0 1-3.4 0L2.7 8.7a2.41 2.41 0 0 1 0-3.4l2.6-2.6a2.41 2.41 0 0 1 3.4 0Z"/><path d="m14.5 12.5 2-2"/><path d="m11.5 9.5 2-2"/><path d="m8.5 6.5 2-2"/><path d="m17.5 15.5 2-2"/></svg></button></td>
                    <td className="py-2">
                      <div className="flex gap-1">
                        {String(c.line_status) !== 'completed' && String(c.line_status) !== 'cancelled' && canWrite('gmao') && (
                          <button onClick={() => { setShowCompleteModal(String(c.id)); setCompleteForm({ ...completeForm, quantity_completed: Number(c.quantity_planned) - Number(c.quantity_completed) }) }} className="p-1 hover:bg-green-50 rounded text-green-600" title={t('manufacturingOrderDetail.completeTitle')}><CheckCircle size={16} /></button>
                        )}
                        {String(c.line_status) === 'pending' && canWrite('gmao') && (
                          <button
                            onClick={() => {
                              if (confirm(t('mfgOrder.confirmDeleteLine'))) {
                                deleteMut.mutate({ ofId: id!, lineId: String(c.id) })
                              }
                            }}
                            className="p-1 hover:bg-red-50 rounded text-red-500"
                            title={t('manufacturingOrderDetail.eliminar')}
                          >
                            <Trash2 size={16} />
                          </button>
                        )}
                      </div>
                    </td>
                  </tr>
                  {expandedRow === String(c.id) && (
                    <tr key={`${String(c.id)}-exp`} className="bg-gray-50/50">
                      <td colSpan={12} className="px-4 py-3">
                        <div className="grid grid-cols-1 lg:grid-cols-2 gap-4">
                          <OFPhaseTracker ofId={id!} lineId={String(c.id)} />
                          <DocumentPanel entityType="of_component" entityId={String(c.id)} />
                        </div>
                      </td>
                    </tr>
                  )}
                </Fragment>))}
              </tbody>
            </table>
          </div>
        )}
      </Card>

      {/* Cost Breakdown */}
      {costData && (
        <OrderCostBreakdown
          ofId={id!}
          costData={costData as CostBreakdownData}
          canWrite={canWrite('gmao')}
          checkinMut={checkinMut}
          onCheckout={(phaseId, lineId, phaseName) => { setCheckoutModal({ phaseId, lineId, phaseName }); setCheckoutNotes('') }}
          onAddConsumable={(phaseId, lineId) => { setConsumableModal({ phaseId, lineId }); setConsumableForm({ description: '', quantity: '1', unit_cost_eur: '' }) }}
        />
      )}

      {/* Quality Flags */}
      <OrderQualitySection qfData={qfData} ackFlagMut={ackFlagMut} />

      {/* Cascade Documental */}
      {id && <CascadeTreeView entityType="of" entityId={id} />}

      {/* Modals */}
      {checkoutModal && (
        <CheckoutModal
          phaseName={checkoutModal.phaseName} checkoutNotes={checkoutNotes} setCheckoutNotes={setCheckoutNotes}
          onClose={() => setCheckoutModal(null)} isPending={checkoutMut.isPending}
          onCheckoutOnly={() => checkoutMut.mutate({ ofId: id!, lineId: checkoutModal.lineId, phaseId: checkoutModal.phaseId, data: { phase_completed: false, notes: checkoutNotes || undefined } }, { onSuccess: () => setCheckoutModal(null) })}
          onCheckoutComplete={() => checkoutMut.mutate({ ofId: id!, lineId: checkoutModal.lineId, phaseId: checkoutModal.phaseId, data: { phase_completed: true, notes: checkoutNotes || undefined } }, { onSuccess: () => setCheckoutModal(null) })}
        />
      )}
      {consumableModal && (
        <ConsumableModal form={consumableForm} setForm={setConsumableForm} onClose={() => setConsumableModal(null)} isPending={addConsumableMut.isPending}
          onAdd={() => addConsumableMut.mutate({ ofId: id!, lineId: consumableModal.lineId, phaseId: consumableModal.phaseId, data: { description: consumableForm.description, quantity: parseFloat(consumableForm.quantity) || 1, unit_cost_eur: parseFloat(consumableForm.unit_cost_eur) || 0 } }, { onSuccess: () => setConsumableModal(null) })}
        />
      )}
      {showAddModal && (
        <AddComponentModal form={addForm} setForm={setAddForm} dieComps={dieComps} onClose={() => setShowAddModal(false)} onAdd={handleAddComponent} isPending={addMut.isPending} />
      )}
      {showCompleteModal && (
        <CompleteModal form={completeForm} setForm={setCompleteForm} onClose={() => setShowCompleteModal(null)} onComplete={() => handleComplete(showCompleteModal)} isPending={completeMut.isPending} />
      )}
      {showInspectionModal && (
        <OrderInspectionModal ofId={id!} lineId={showInspectionModal} onClose={() => setShowInspectionModal(null)} />
      )}
      {showPreproductionModal && preproductionMut.data && (
        <PreproductionModal data={preproductionMut.data as { result: string; checks: Array<{ category: string; item: string; status: string; detail: string }>; blockers: number; warnings: number; passes: number }} onClose={() => setShowPreproductionModal(false)} />
      )}

      {/* Notes */}
      {!!of.notes && (<Card title={t('common.notes')}><p className="text-sm text-gray-700 whitespace-pre-wrap">{String(of.notes)}</p></Card>)}
    </div>
  )
}
