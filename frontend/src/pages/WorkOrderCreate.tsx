/**
 * WorkOrderCreate - PaverBD
 * Formulario para crear nueva Orden de Trabajo (OT).
 * Campos obligatorios: tipo, troquel, Descripción.
 * Opcionales: componente, prioridad, fecha programada, plantilla de mecanizado.
 *
 * Enhanced: BOM component selection + phase preview + template selector.
 */
import { useState, useMemo, useCallback, useEffect } from 'react'
import { useTranslation } from 'react-i18next'
import { useNavigate, useSearchParams } from 'react-router-dom'
import {
  ArrowLeft, Plus, ClipboardList, AlertTriangle, Search,
  ChevronDown, ChevronRight, Clock, Wrench, User, Cpu,
  Check, RotateCcw, Zap, FileStack, X, ShieldCheck, FileSignature,
} from 'lucide-react'
import { useQuery } from '@tanstack/react-query'
import { Button, Modal } from '../components/ui'
import { EmptyDropdownNotice } from '../components/ui/EmptyDropdownNotice'
import EntityLink from '../components/ui/EntityLink'
import { useCreateWorkOrder, useDies, useDieBom, usePhasePreview } from '../hooks/useApi'
import { extractItems, machiningTemplatesApi, workOrders as workOrdersApi } from '../services/api'
import { normalizeApiList } from '../utils/normalizeApiList'
import { safeCast } from '../utils/typeAdapters'

// ---- Types ----
const getWoTypes = (t: (key: string) => string) => [
  { value: 'mecanizado', label: t('workOrderCreate.typeMachining') },
  { value: 'afilado', label: t('workOrderCreate.typeSharpening') },
  { value: 'reparacion', label: t('workOrderCreate.typeRepair') },
  { value: 'compra', label: t('workOrderCreate.typePurchase') },
  { value: 'subcontratacion', label: t('workOrderCreate.typeSubcontracting') },
  { value: 'montaje', label: t('workOrderCreate.typeAssembly') },
  { value: 'preventive', label: t('workOrderCreate.typePrevention') },
  { value: 'corrective', label: t('workOrderCreate.typeCorrective') },
  { value: 'predictive', label: t('workOrderCreate.typePredictive') },
  { value: 'inspection', label: t('workOrderCreate.typeInspection') },
]

interface DieOption {
  id: string
  die_number: string
  description?: string
  status?: string
}

interface BomItem {
  id: string
  component_def_id: string
  position: string
  category: string
  name?: string
  quantity_required: number
}

interface PhaseItem {
  phase_name: string
  estimated_minutes: number
  suggested_machine?: string
  suggested_operator?: string
}

interface SelectedComponent {
  component_def_id: string
  position: string
  category: string
  name?: string
  quantity: number
  original_quantity: number
  selected: boolean
}

interface VisiPhase {
  phase_type: string
  estimated_minutes: number
  machine_name: string
}

interface MachiningTemplate {
  id: string
  template_code: string
  template_name: string
  component_category: string
  total_phases: number
  total_minutes: number
}

interface TemplatePhase {
  phase_order: number
  phase_name: string
  phase_type: string
  estimated_minutes: number
  is_mandatory: boolean
  is_subcontracted: boolean
}

// ---- Phase Preview Row ----
function PhasePreviewRow({ dieId, componentDefId, componentName }: {
  dieId: string; componentDefId: string; componentName: string
}) {
  const { t } = useTranslation()
  const { data, isLoading } = usePhasePreview(dieId, componentDefId)
  const [expanded, setExpanded] = useState(true)
  const phases = extractItems<PhaseItem>(data, 'phases')
  const totalMinutes = phases.reduce((sum, p) => sum + (p.estimated_minutes || 0), 0)

  return (
    <div className="border border-white/10 rounded-lg overflow-hidden">
      <button
        type="button"
        onClick={() => setExpanded(!expanded)}
        className="w-full flex items-center justify-between px-3 py-2 bg-white/5 hover:bg-white/10 transition-colors"
      >
        <div className="flex items-center gap-2">
          {expanded ? <ChevronDown size={14} className="text-gray-500 dark:text-gray-400" /> : <ChevronRight size={14} className="text-gray-500 dark:text-gray-400" />}
          <span className="text-sm font-medium text-gray-200">{componentName}</span>
          <span className="text-xs text-gray-600 dark:text-gray-300">({phases.length} fases)</span>
        </div>
        {totalMinutes > 0 && (
          <span className="flex items-center gap-1 text-xs text-paver-gold">
            <Clock size={12} /> {totalMinutes} min
          </span>
        )}
      </button>
      {expanded && (
        <div className="divide-y divide-white/5">
          {isLoading ? (
            <div className="px-3 py-4 text-center">
              <div className="animate-spin h-5 w-5 border-2 border-paver-gold border-t-transparent rounded-full mx-auto" />
            </div>
          ) : phases.length === 0 ? (
            <p className="px-3 py-3 text-xs text-gray-600 dark:text-gray-300 text-center">{t('workOrderCreate.noPhasesAvailable')}</p>
          ) : (
            phases.map((phase, idx) => (
              <div key={idx} className="px-3 py-2 flex items-center gap-4 text-sm">
                <span className="text-gray-500 dark:text-gray-400 w-6 text-right font-mono text-xs">{idx + 1}</span>
                <span className="text-gray-200 flex-1">{phase.phase_name}</span>
                <span className="flex items-center gap-1 text-xs text-gray-500 dark:text-gray-400">
                  <Clock size={11} /> {phase.estimated_minutes} min
                </span>
                {phase.suggested_machine && (
                  <span className="flex items-center gap-1 text-xs text-gray-500 dark:text-gray-400">
                    <Cpu size={11} /> {phase.suggested_machine}
                  </span>
                )}
                {phase.suggested_operator && (
                  <span className="flex items-center gap-1 text-xs text-gray-500 dark:text-gray-400">
                    <User size={11} /> {phase.suggested_operator}
                  </span>
                )}
              </div>
            ))
          )}
        </div>
      )}
    </div>
  )
}

export default function WorkOrderCreate() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const [searchParams] = useSearchParams()
  const createWO = useCreateWorkOrder()
  const { data: diesData } = useDies()

  // ---- Parse VISI pre-fill params ----
  const paramDieId = searchParams.get('die_id') ?? ''
  const paramPhasesRaw = searchParams.get('phases') ?? ''
  const [visiPhases, setVisiPhases] = useState<VisiPhase[]>(() => {
    if (!paramPhasesRaw) return []
    try { return JSON.parse(decodeURIComponent(paramPhasesRaw)) as VisiPhase[] }
    catch { return [] }
  })

  const diesList = useMemo(() => {
    const raw = extractItems<DieOption>(diesData)
    return raw
  }, [diesData])

  // ---- Form state ----
  const [form, setForm] = useState({
    maintenance_type: '',
    die_id: paramDieId,
    description: '',
    priority: 3,
    scheduled_date: '',
  })
  const [dieSearch, setDieSearch] = useState('')

  // Auto-select die from param once diesList is loaded
  useEffect(() => {
    if (paramDieId && diesList.length > 0 && !form.die_id) {
      setForm(prev => ({ ...prev, die_id: paramDieId }))
    }
  }, [paramDieId, diesList]) // eslint-disable-line react-hooks/exhaustive-deps

  // ---- IATF check (Concilio Calidad+Auditor — norma IATF §8.5.2) ----
  interface IatfBlocker {
    code: string
    message: string
    action: string
    next_url: string
    pending_drawing_ids?: string[]
  }
  interface IatfStatus {
    die_id: string
    die_number: string
    can_create_wo: boolean
    drawings_count: number
    approved_drawings_count: number
    blockers: IatfBlocker[]
    approved_drawings: Array<{ id: string; drawing_code: string; revision: string; engineer_signed_at: string }>
  }
  const { data: iatf } = useQuery<IatfStatus>({
    queryKey: ['wo-iatf-check', form.die_id],
    queryFn: () => workOrdersApi.iatfCheck(form.die_id),
    enabled: Boolean(form.die_id),
    staleTime: 15000,
  })

  // ---- BOM / Component selection ----
  const { data: bomData, isLoading: bomLoading } = useDieBom(form.die_id)
  const bomItems = useMemo(() => {
    let raw = extractItems<BomItem>(bomData)
    if (raw.length === 0) raw = extractItems<BomItem>(bomData, 'components')
    return raw
  }, [bomData])

  const [selectedComponents, setSelectedComponents] = useState<SelectedComponent[]>([])

  // Sync components when BOM data changes
  useMemo(() => {
    if (bomItems.length > 0 && selectedComponents.length === 0) {
      setSelectedComponents(bomItems.map(b => ({
        component_def_id: b.component_def_id,
        position: b.position,
        category: b.category,
        name: b.name || b.category,
        quantity: b.quantity_required,
        original_quantity: b.quantity_required,
        selected: true,
      })))
    }
  }, [bomItems]) // eslint-disable-line react-hooks/exhaustive-deps

  // ---- Template selection ----
  const [templates, setTemplates] = useState<MachiningTemplate[]>([])
  const [templatesLoading, setTemplatesLoading] = useState(false)
  const [templatesLoaded, setTemplatesLoaded] = useState(false)
  const [selectedTemplateId, setSelectedTemplateId] = useState('')
  const [templatePhases, setTemplatePhases] = useState<TemplatePhase[]>([])
  const [templatePhasesExpanded, setTemplatePhasesExpanded] = useState(true)
  const [applyingTemplate, setApplyingTemplate] = useState(false)

  const loadTemplates = useCallback(async () => {
    if (templates.length > 0) return
    setTemplatesLoading(true)
    try {
      const res = await machiningTemplatesApi.list()
      const items = normalizeApiList<MachiningTemplate>(res)
      setTemplates(items)
      setTemplatesLoaded(true)
    } catch { /* silent */ } finally {
      setTemplatesLoading(false)
    }
  }, [templates.length])

  // Load template phases when template is selected
  useEffect(() => {
    if (!selectedTemplateId) {
      setTemplatePhases([])
      return
    }
    machiningTemplatesApi.get(selectedTemplateId)
      .then(res => {
        const phases = (res as Record<string, unknown>)?.phases as TemplatePhase[] || []
        setTemplatePhases(phases)
      })
      .catch(() => setTemplatePhases([]))
  }, [selectedTemplateId])

  // ---- Quantity confirmation modal ----
  const [qtyModal, setQtyModal] = useState<{
    index: number
    originalQty: number
    newQty: number
  } | null>(null)

  // ---- Filtered dies ----
  const filteredDies = useMemo(() => {
    if (!dieSearch) return diesList.slice(0, 50)
    const q = dieSearch.toLowerCase()
    return diesList.filter(d =>
      d.die_number?.toLowerCase().includes(q) ||
      d.description?.toLowerCase().includes(q)
    ).slice(0, 50)
  }, [diesList, dieSearch])

  const selectedDie = diesList.find(d => d.id === form.die_id)

  const handleChange = (e: React.ChangeEvent<HTMLInputElement | HTMLSelectElement | HTMLTextAreaElement>) => {
    const { name, value } = e.target
    setForm(prev => ({ ...prev, [name]: value }))
  }

  const handleDieSelect = useCallback((dieId: string) => {
    setForm(prev => ({ ...prev, die_id: dieId }))
    setSelectedComponents([]) // Reset so BOM re-sync triggers
  }, [])

  const handleDieClear = useCallback(() => {
    setForm(prev => ({ ...prev, die_id: '' }))
    setDieSearch('')
    setSelectedComponents([])
  }, [])

  const toggleComponent = useCallback((index: number) => {
    setSelectedComponents(prev =>
      prev.map((c, i) => i === index ? { ...c, selected: !c.selected } : c)
    )
  }, [])

  const handleQuantityChange = useCallback((index: number, newQty: number) => {
    const comp = selectedComponents[index]
    if (!comp) return
    if (newQty !== comp.original_quantity && newQty > 0) {
      setQtyModal({ index, originalQty: comp.original_quantity, newQty })
    } else {
      setSelectedComponents(prev =>
        prev.map((c, i) => i === index ? { ...c, quantity: Math.max(1, newQty) } : c)
      )
    }
  }, [selectedComponents])

  const confirmQuantity = useCallback(() => {
    if (!qtyModal) return
    setSelectedComponents(prev =>
      prev.map((c, i) => i === qtyModal.index ? { ...c, quantity: qtyModal.newQty } : c)
    )
    setQtyModal(null)
  }, [qtyModal])

  const restoreQuantity = useCallback(() => {
    if (!qtyModal) return
    setSelectedComponents(prev =>
      prev.map((c, i) => i === qtyModal.index ? { ...c, quantity: c.original_quantity } : c)
    )
    setQtyModal(null)
  }, [qtyModal])

  const activeComponents = selectedComponents.filter(c => c.selected)

  const handleSubmit = (e: React.FormEvent) => {
    e.preventDefault()
    if (!form.maintenance_type || !form.die_id || !form.description.trim()) return
    if (iatf && !iatf.can_create_wo) {
      alert(t('workOrderCreate.iatfBlockMessage', { defaultValue: 'No puede emitir la OT: faltan requisitos IATF (plano + firma ingeniero). Ver sección IATF abajo.' }))
      return
    }

    const payload: Record<string, unknown> = {
      die_id: form.die_id,
      maintenance_type: form.maintenance_type,
      description: form.description.trim(),
      priority: Number(form.priority),
      scheduled_date: form.scheduled_date || undefined,
    }

    // Include selected components if any
    if (activeComponents.length > 0) {
      payload.components = activeComponents.map(c => ({
        component_def_id: c.component_def_id,
        position: c.position,
        quantity: c.quantity,
      }))
    }

    // Include VISI pre-loaded phases if any
    if (visiPhases.length > 0) {
      payload.visi_phases = visiPhases.map(p => ({
        phase_type: p.phase_type,
        estimated_minutes: p.estimated_minutes,
        machine_name: p.machine_name,
      }))
    }

    createWO.mutate(
      safeCast<import('../services/types').WOCreate>(payload),
      {
        onSuccess: async (data: Record<string, unknown>) => {
          const newId = data?.id || data?.wo_id
          if (newId && selectedTemplateId) {
            // Apply selected template to the newly created WO
            setApplyingTemplate(true)
            try {
              await workOrdersApi.applyTemplate(String(newId), selectedTemplateId, true)
            } catch { /* non-blocking: OT created even if template fails */ } finally {
              setApplyingTemplate(false)
            }
          }
          if (newId) {
            navigate(`/work-orders/${newId}`)
          } else {
            navigate('/work-orders')
          }
        },
      }
    )
  }

  const canSubmit = Boolean(
    form.maintenance_type &&
    form.die_id &&
    form.description.trim().length > 0 &&
    (!iatf || iatf.can_create_wo)
  )

  return (
    <div className="max-w-4xl mx-auto space-y-6">
      {/* Header */}
      <div className="flex items-center gap-3">
        <Button variant="ghost" size="sm" onClick={() => navigate('/work-orders')}>
          <ArrowLeft size={16} /> {t('workOrderCreate.back')}
        </Button>
        <div className="flex items-center gap-2">
          <ClipboardList className="text-paver-gold" size={24} />
          <h1 className="text-2xl font-bold text-white">{t('workOrderCreate.title')}</h1>
        </div>
      </div>

      {/* Form */}
      <div className="bg-paver-dark border border-white/10 rounded-xl p-6">
        <form onSubmit={handleSubmit} className="space-y-5">
          {/* Type selector */}
          <div>
            <label className="block text-sm font-medium text-gray-300 mb-1">
              {t('workOrderCreate.typeLabel')} <span className="text-red-400">{t('workOrderCreate.required')}</span>
            </label>
            <select
              name="maintenance_type"
              value={form.maintenance_type}
              onChange={handleChange}
              required
              className="w-full px-3 py-2 bg-white/5 border border-white/10 rounded-lg text-sm text-white focus:outline-none focus:ring-2 focus:ring-paver-gold/30 focus:border-paver-gold"
            >
              <option value="" className="bg-slate-900">{t('workOrderCreate.selectType')}</option>
              {getWoTypes(t).map(type => (
                <option key={type.value} value={type.value} className="bg-slate-900">{type.label}</option>
              ))}
            </select>
          </div>

          {/* Die selector with search */}
          <div>
            <label className="block text-sm font-medium text-gray-300 mb-1">
              {t('workOrderCreate.dieLabel')} <span className="text-red-400">{t('workOrderCreate.required')}</span>
            </label>
            {selectedDie ? (
              <div className="flex items-center gap-2 p-2 border border-paver-gold/30 bg-paver-gold/5 rounded-lg">
                <Wrench size={14} className="text-paver-gold" />
                <span className="font-mono text-sm font-medium text-white">{selectedDie.die_number}</span>
                {selectedDie.description && (
                  <span className="text-xs text-gray-500 dark:text-gray-400">- {selectedDie.description}</span>
                )}
                <button
                  type="button"
                  onClick={handleDieClear}
                  className="ml-auto text-xs text-red-400 hover:text-red-300"
                >
                  {t('workOrderCreate.change')}
                </button>
              </div>
            ) : (
              <div className="space-y-2">
                <div className="relative">
                  <Search size={16} className="absolute left-3 top-1/2 -translate-y-1/2 text-gray-600 dark:text-gray-300" />
                  <input
                    type="text"
                    value={dieSearch}
                    onChange={e => setDieSearch(e.target.value)}
                    placeholder={t('workOrderCreate.buscarPorNumeroDeTroquel')}
                    className="w-full pl-9 pr-3 py-2 bg-white/5 border border-white/10 rounded-lg text-sm text-white placeholder-gray-500 focus:outline-none focus:ring-2 focus:ring-paver-gold/30 focus:border-paver-gold"
                  />
                </div>
                <div className="max-h-40 overflow-y-auto border border-white/10 rounded-lg divide-y divide-white/5">
                  {filteredDies.length === 0 ? (
                    <p className="text-xs text-gray-600 dark:text-gray-300 text-center py-3">{t('workOrderCreate.noResults')}</p>
                  ) : (
                    filteredDies.map(d => (
                      <button
                        key={d.id}
                        type="button"
                        onClick={() => handleDieSelect(d.id)}
                        className="w-full text-left px-3 py-2 hover:bg-white/5 transition-colors text-sm"
                      >
                        <span className="font-mono font-medium text-white">{d.die_number}</span>
                        {d.description && (
                          <span className="text-gray-500 dark:text-gray-400 ml-2 text-xs">{d.description}</span>
                        )}
                        {d.status && (
                          <span className="text-gray-600 dark:text-gray-300 ml-2 text-xs">({d.status})</span>
                        )}
                      </button>
                    ))
                  )}
                </div>
              </div>
            )}
          </div>

          {/* ═══ IATF 16949 §8.5.2 Compliance Check ═══ */}
          {form.die_id && iatf && (
            <div className={`space-y-2 p-4 rounded-lg border ${iatf.can_create_wo ? 'bg-green-900/20 border-green-700' : 'bg-red-900/20 border-red-700'}`}>
              <div className="flex items-center gap-2">
                {iatf.can_create_wo
                  ? <ShieldCheck size={18} className="text-green-400" />
                  : <AlertTriangle size={18} className="text-red-400" />}
                <h3 className="text-sm font-semibold text-gray-100">
                  {t('workOrderCreate.iatfTitle', { defaultValue: 'IATF 16949 §8.5.2 — Aprobación previa plano' })}
                </h3>
                <span className={`ml-auto text-xs font-mono px-2 py-0.5 rounded ${iatf.can_create_wo ? 'bg-green-700 text-green-100' : 'bg-red-700 text-red-100'}`}>
                  {iatf.can_create_wo ? 'OK' : 'BLOQUEADO'}
                </span>
              </div>
              {iatf.can_create_wo ? (
                <p className="text-xs text-green-300">
                  {iatf.approved_drawings_count} plano(s) aprobado(s) y firmado(s).
                  Trigger BD <code className="text-green-200">trg_require_engineer_signature_on_work_order</code> aprobará.
                </p>
              ) : (
                <div className="space-y-2">
                  {iatf.blockers.map((b, i) => (
                    <div key={i} className="flex items-start gap-2 text-xs text-red-200">
                      <FileSignature size={14} className="mt-0.5 flex-shrink-0" />
                      <div className="flex-1">
                        <div>{b.message}</div>
                        <a href={b.next_url} className="inline-block mt-1 text-red-300 underline hover:text-red-100">
                          {t('workOrderCreate.iatfGoToDie', { defaultValue: 'Ir a ficha troquel →' })}
                        </a>
                      </div>
                    </div>
                  ))}
                </div>
              )}
            </div>
          )}

          {/* ═══ BOM Component Selection ═══ */}
          {form.die_id && (
            <div className="space-y-3">
              <div className="flex items-center gap-2">
                <Wrench size={16} className="text-paver-gold" />
                <h3 className="text-sm font-semibold text-gray-200">{t('workOrderCreate.bomComponents')}</h3>
                {bomLoading && (
                  <div className="animate-spin h-4 w-4 border-2 border-paver-gold border-t-transparent rounded-full" />
                )}
              </div>

              {!bomLoading && bomItems.length === 0 ? (
                <p className="text-xs text-gray-600 dark:text-gray-300 py-2">{t('workOrderCreate.noBomDefined')}</p>
              ) : selectedComponents.length > 0 && (
                <div className="border border-white/10 rounded-lg overflow-hidden">
                  <table className="w-full text-sm">
                    <thead>
                      <tr className="bg-white/5 text-gray-500 dark:text-gray-400 text-xs uppercase">
                        <th className="px-3 py-2 text-left w-10">{t('workOrderCreate.columnSelection')}</th>
                        <th className="px-3 py-2 text-left">{t('workOrderCreate.columnPosition')}</th>
                        <th className="px-3 py-2 text-left">{t('workOrderCreate.columnCategory')}</th>
                        <th className="px-3 py-2 text-center w-28">{t('workOrderCreate.columnQuantity')}</th>
                      </tr>
                    </thead>
                    <tbody className="divide-y divide-white/5">
                      {selectedComponents.map((comp, idx) => (
                        <tr
                          key={comp.component_def_id}
                          className={comp.selected ? 'bg-paver-gold/5' : 'opacity-50'}
                        >
                          <td className="px-3 py-2">
                            <button
                              type="button"
                              onClick={() => toggleComponent(idx)}
                              className={`w-5 h-5 rounded border flex items-center justify-center transition-colors ${
                                comp.selected
                                  ? 'bg-paver-gold border-paver-gold text-black'
                                  : 'border-white/20 hover:border-white/40'
                              }`}
                            >
                              {comp.selected && <Check size={12} />}
                            </button>
                          </td>
                          <td className="px-3 py-2 font-mono text-gray-200">{comp.position}</td>
                          <td className="px-3 py-2 text-gray-300">{comp.name || comp.category}</td>
                          <td className="px-3 py-2 text-center">
                            <input
                              type="number"
                              min={1}
                              value={comp.quantity}
                              onChange={e => handleQuantityChange(idx, parseInt(e.target.value) || 1)}
                              disabled={!comp.selected}
                              className="w-20 px-2 py-1 bg-white/5 border border-white/10 rounded text-center text-sm text-white focus:outline-none focus:ring-1 focus:ring-paver-gold/30 disabled:opacity-30"
                            />
                          </td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </div>
              )}
            </div>
          )}

          {/* ═══ Phase Preview ═══ */}
          {form.die_id && activeComponents.length > 0 && (
            <div className="space-y-3">
              <div className="flex items-center gap-2">
                <Clock size={16} className="text-paver-gold" />
                <h3 className="text-sm font-semibold text-gray-200">{t('workOrderCreate.phasePreview')}</h3>
              </div>
              <div className="space-y-2">
                {activeComponents.map(comp => (
                  <PhasePreviewRow
                    key={comp.component_def_id}
                    dieId={form.die_id}
                    componentDefId={comp.component_def_id}
                    componentName={comp.name || comp.category}
                  />
                ))}
              </div>
            </div>
          )}

          {/* ═══ Fases pre-cargadas desde estimación VISI ═══ */}
          {visiPhases.length > 0 && (
            <div className="space-y-3">
              <div className="flex items-center justify-between">
                <div className="flex items-center gap-2">
                  <Zap size={16} className="text-[#c8a96e]" />
                  <h3 className="text-sm font-semibold text-gray-200">{t('workOrderCreate.visiPreloadedPhases')}</h3>
                  <span className="px-2 py-0.5 rounded-full bg-[#c8a96e]/10 text-[#c8a96e] text-xs font-medium">
                    {visiPhases.length} fases
                  </span>
                </div>
                <button
                  type="button"
                  onClick={() => setVisiPhases([])}
                  className="text-xs text-red-400 hover:text-red-300"
                >
                  Eliminar
                </button>
              </div>
              <div className="border border-[#c8a96e]/20 bg-[#c8a96e]/5 rounded-lg overflow-hidden">
                <table className="w-full text-sm">
                  <thead>
                    <tr className="bg-white/5 text-gray-500 dark:text-gray-400 text-xs uppercase">
                      <th className="px-3 py-2 text-left">{t('workOrderCreate.phaseTypeCol')}</th>
                      <th className="px-3 py-2 text-right w-32">{t('workOrderCreate.estimatedTimeCol')}</th>
                      <th className="px-3 py-2 text-left">{t('workOrderCreate.suggestedMachineCol')}</th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-white/5">
                    {visiPhases.map((phase, idx) => (
                      <tr key={idx} className="hover:bg-white/5 transition-colors">
                        <td className="px-3 py-2">
                          <span className="font-mono text-gray-200 text-xs">{phase.phase_type}</span>
                        </td>
                        <td className="px-3 py-2 text-right">
                          <div className="flex items-center justify-end gap-1">
                            <input
                              type="number"
                              min={1}
                              value={phase.estimated_minutes}
                              onChange={e => {
                                const val = parseInt(e.target.value) || 1
                                setVisiPhases(prev => prev.map((p, i) => i === idx ? { ...p, estimated_minutes: val } : p))
                              }}
                              className="w-20 px-2 py-1 bg-white/5 border border-white/10 rounded text-center text-xs text-white focus:outline-none focus:ring-1 focus:ring-[#c8a96e]/30"
                            />
                            <span className="text-xs text-gray-600 dark:text-gray-300">min</span>
                          </div>
                        </td>
                        <td className="px-3 py-2">
                          <span className="flex items-center gap-1 text-xs text-gray-300">
                            <Cpu size={11} className="text-gray-600 dark:text-gray-300" /> {phase.machine_name}
                          </span>
                        </td>
                      </tr>
                    ))}
                  </tbody>
                  <tfoot>
                    <tr className="border-t border-white/10 bg-white/5">
                      <td className="px-3 py-2 text-right text-gray-500 dark:text-gray-400 text-xs" colSpan={2}>
                        Total estimado:
                      </td>
                      <td className="px-3 py-2 text-right">
                        <span className="flex items-center gap-1 text-xs font-bold text-[#c8a96e]">
                          <Clock size={11} />
                          {visiPhases.reduce((s, p) => s + p.estimated_minutes, 0)} min
                          {' '}({(visiPhases.reduce((s, p) => s + p.estimated_minutes, 0) / 60).toFixed(1)}h)
                        </span>
                      </td>
                    </tr>
                  </tfoot>
                </table>
              </div>
            </div>
          )}

          {/* ═══ Plantilla de mecanizado ═══ */}
          <div className="space-y-3">
            <div className="flex items-center gap-2">
              <FileStack size={16} className="text-paver-gold" />
              <h3 className="text-sm font-semibold text-gray-200">{t('workOrderCreate.templateLabel')}</h3>
              <span className="text-xs text-gray-600 dark:text-gray-300">{t('workOrderCreate.templateHint')}</span>
            </div>
            <div className="flex gap-2">
              {templatesLoaded && templates.length === 0 ? (
                <div className="flex-1">
                  <EmptyDropdownNotice
                    entity="plantillas de mecanizado"
                    masterPath="/machining-templates"
                    hint="Crea plantillas para acelerar la planificación de OT"
                  />
                </div>
              ) : (
                <select
                  className="flex-1 px-3 py-2 bg-white/5 border border-white/10 rounded-lg text-sm text-white focus:outline-none focus:ring-2 focus:ring-paver-gold/30 focus:border-paver-gold"
                  value={selectedTemplateId}
                  onChange={e => setSelectedTemplateId(e.target.value)}
                  onFocus={loadTemplates}
                >
                  <option value="" className="bg-slate-900">{t('workOrderCreate.noTemplate')}</option>
                  {templatesLoading ? (
                    <option disabled className="bg-slate-900">{t('workOrderCreate.loadingTemplates')}</option>
                  ) : templates.map(tmpl => (
                    <option key={tmpl.id} value={tmpl.id} className="bg-slate-900">
                      {tmpl.template_name} — {tmpl.component_category} ({tmpl.total_phases} {t('workOrderCreate.phases')})
                    </option>
                  ))}
                </select>
              )}
              {selectedTemplateId && (
                <button
                  type="button"
                  onClick={() => setSelectedTemplateId('')}
                  className="px-2 py-1 text-red-400 hover:text-red-300 hover:bg-red-500/10 rounded-lg transition-colors"
                  title={t('workOrderCreate.removeTemplate')}
                >
                  <X size={16} />
                </button>
              )}
            </div>

            {/* Template phase preview */}
            {selectedTemplateId && templatePhases.length > 0 && (
              <div className="border border-paver-gold/20 bg-paver-gold/5 rounded-lg overflow-hidden">
                <button
                  type="button"
                  onClick={() => setTemplatePhasesExpanded(!templatePhasesExpanded)}
                  className="w-full flex items-center justify-between px-3 py-2 bg-white/5 hover:bg-white/10 transition-colors"
                >
                  <div className="flex items-center gap-2">
                    {templatePhasesExpanded ? <ChevronDown size={14} className="text-gray-500 dark:text-gray-400" /> : <ChevronRight size={14} className="text-gray-500 dark:text-gray-400" />}
                    <span className="text-sm font-medium text-gray-200">{t('workOrderCreate.templatePhases')}</span>
                    <span className="px-2 py-0.5 rounded-full bg-paver-gold/20 text-paver-gold text-xs font-medium">
                      {templatePhases.length} {t('workOrderCreate.phases')}
                    </span>
                  </div>
                  <span className="flex items-center gap-1 text-xs text-paver-gold">
                    <Clock size={12} />
                    {templatePhases.reduce((s, p) => s + (p.estimated_minutes || 0), 0)} min
                  </span>
                </button>
                {templatePhasesExpanded && (
                  <div className="divide-y divide-white/5">
                    {templatePhases.map((phase, idx) => (
                      <div key={idx} className="px-3 py-2 flex items-center gap-3 text-sm">
                        <span className="text-gray-600 dark:text-gray-300 w-6 text-right font-mono text-xs">{phase.phase_order}</span>
                        <span className="text-gray-200 flex-1">{phase.phase_name}</span>
                        {phase.is_mandatory && (
                          <span className="px-1.5 py-0.5 rounded text-[10px] bg-purple-500/20 text-purple-300 font-medium">
                            {t('workOrderCreate.mandatory')}
                          </span>
                        )}
                        {phase.is_subcontracted && (
                          <span className="px-1.5 py-0.5 rounded text-[10px] bg-blue-500/20 text-blue-300 font-medium">
                            {t('workOrderCreate.subcontracted')}
                          </span>
                        )}
                        <span className="flex items-center gap-1 text-xs text-gray-500 dark:text-gray-400">
                          <Clock size={11} /> {phase.estimated_minutes} min
                        </span>
                      </div>
                    ))}
                  </div>
                )}
              </div>
            )}

            {/* EntityLink to template */}
            {selectedTemplateId && (
              <div className="flex items-center gap-1.5 text-xs text-gray-500 dark:text-gray-400">
                <span>{t('workOrderCreate.selectedTemplate')}:</span>
                <EntityLink
                  type="machining-template"
                  id={selectedTemplateId}
                  label={templates.find(t => t.id === selectedTemplateId)?.template_name || selectedTemplateId}
                  className="text-xs"
                />
              </div>
            )}
          </div>

          {/* Description */}
          <div>
            <label className="block text-sm font-medium text-gray-300 mb-1">
              {t('workOrderCreate.descriptionLabel')} <span className="text-red-400">{t('workOrderCreate.required')}</span>
            </label>
            <textarea
              name="description"
              value={form.description}
              onChange={handleChange}
              required
              rows={4}
              placeholder={t('workOrderCreate.describePlaceholder')}
              className="w-full px-3 py-2 bg-white/5 border border-white/10 rounded-lg text-sm text-white placeholder-gray-500 focus:outline-none focus:ring-2 focus:ring-paver-gold/30 focus:border-paver-gold resize-none"
            />
          </div>

          {/* Priority + Date (optional) */}
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
            <div>
              <label className="block text-sm font-medium text-gray-300 mb-1">{t('workOrderCreate.priorityLabel')}</label>
              <select
                name="priority"
                value={form.priority}
                onChange={handleChange}
                className="w-full px-3 py-2 bg-white/5 border border-white/10 rounded-lg text-sm text-white focus:outline-none focus:ring-2 focus:ring-paver-gold/30 focus:border-paver-gold"
              >
                <option value={1} className="bg-slate-900">1 - Critica</option>
                <option value={2} className="bg-slate-900">2 - Alta</option>
                <option value={3} className="bg-slate-900">3 - Media</option>
                <option value={4} className="bg-slate-900">4 - Baja</option>
                <option value={5} className="bg-slate-900">5 - Minima</option>
              </select>
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-300 mb-1">{t('workOrderCreate.scheduledDateLabel')}</label>
              <input
                type="date"
                name="scheduled_date"
                value={form.scheduled_date}
                onChange={handleChange}
                className="w-full px-3 py-2 bg-white/5 border border-white/10 rounded-lg text-sm text-white focus:outline-none focus:ring-2 focus:ring-paver-gold/30 focus:border-paver-gold"
              />
              <p className="text-xs text-gray-600 dark:text-gray-300 mt-1">{t('workOrderCreate.scheduledDateHint')}</p>
            </div>
          </div>

          {/* Error */}
          {createWO.isError && (
            <div className="flex items-center gap-2 text-red-400 bg-red-500/10 border border-red-500/20 px-3 py-2 rounded-lg text-sm">
              <AlertTriangle size={15} />
              <span>{t('workOrderCreate.errorCreatingWorkOrder')}</span>
            </div>
          )}

          {/* Actions */}
          <div className="flex justify-end gap-3 pt-2 border-t border-white/10">
            <Button
              type="button"
              variant="ghost"
              onClick={() => navigate('/work-orders')}
            >
              {t('workOrderCreate.cancel')}
            </Button>
            <Button
              type="submit"
              variant="primary"
              icon={<Plus size={16} />}
              loading={createWO.isPending || applyingTemplate}
              disabled={!canSubmit}
            >
              {applyingTemplate ? t('workOrderCreate.applyingTemplate') : t('workOrderCreate.createOt')}
            </Button>
          </div>
        </form>
      </div>

      {/* ═══ Quantity Confirmation Modal ═══ */}
      <Modal
        isOpen={!!qtyModal}
        onClose={() => setQtyModal(null)}
        title={t('workOrderCreate.confirmarCantidad')}
        footer={
          <>
            <Button variant="ghost" onClick={restoreQuantity}>
              <RotateCcw size={14} className="mr-1" /> {t('workOrderCreate.restore')}
            </Button>
            <Button variant="primary" onClick={confirmQuantity}>
              <Check size={14} className="mr-1" /> {t('workOrderCreate.confirm')}
            </Button>
          </>
        }
      >
        {qtyModal && (
          <p className="text-sm text-gray-600">
            {t('workOrderCreate.dieHasQuantity')} <strong>{qtyModal.originalQty}</strong> {t('workOrderCreate.unitsInstalled')}
            {' '}{t('workOrderCreate.wantToManufacture')} <strong>{qtyModal.newQty}</strong> {t('workOrderCreate.insteadOf')}
          </p>
        )}
      </Modal>
    </div>
  )
}
