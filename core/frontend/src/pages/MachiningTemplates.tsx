/**
 * MachiningTemplates.tsx - Plantillas de Mecanizado REDESIGN
 * PaverBD - Migration 104
 *
 * 2-table structure: header (machining_templates) + phases (machining_template_phases).
 * 17 plantillas: 12 Fabricación + 5 reparación/afilado.
 * Grouped by type (Fabricación / Reparación-Afilado).
 * Inline phase editing, add/remove (except metrologia), duplicate, apply to WO.
 */
import { useState, useEffect, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import { clsx } from 'clsx'
import { machiningTemplatesApi, workOrders } from '../services/api'
import { getErrorMessage } from '../services/api'
import { useAuth } from '../contexts/AuthContext'
import EntityLink from '../components/ui/EntityLink'
import { GoToMaster, AddNewButton } from '../components/ui/DropdownActions'
import { EmptyDropdownNotice } from '../components/ui/EmptyDropdownNotice'
import {
  Factory, X, Save, Trash2, ChevronDown, ChevronRight,
  Shield, Settings, Copy, Plus, Wrench, Clock, PlayCircle,
  GripVertical, ChevronUp,
} from 'lucide-react'

interface TemplateSummary {
  id: string
  template_code: string
  template_name: string
  component_category: string
  description: string | null
  is_active: boolean
  total_phases: number
  total_minutes: number
  mandatory_phases: number
  subcontracted_phases: number
}

interface Phase {
  id: string
  phase_order: number
  phase_name: string
  phase_type: string
  machine_category: string | null
  estimated_minutes: number
  is_subcontracted: boolean
  is_mandatory: boolean
  is_non_deletable: boolean
  notes: string | null
  is_active: boolean
}

interface PhaseTypeOption {
  code: string
  name: string
}

const CATEGORY_LABELS: Record<string, string> = {
  punzon_corte: 'Punzón de corte',
  matriz_corte: 'Matriz de corte',
  punzon_forma: 'Punzón de forma',
  matriz_forma: 'Matriz de forma',
  placa_base: 'Placa base',
  placa_guia: 'Placa guía',
  placa_pisadora: 'Placa pisadora / sufridera',
  columna_guia: 'Columna / Casquillo guía',
  inserto: 'Inserto / Postizo',
  cuchilla: 'Cuchilla / Útil de corte',
  pieza_generica: 'Pieza genérica CNC',
  comprado_modificado: 'Componente comprado/modificado',
  afilado_punzon: 'Afilado punzones',
  afilado_matriz: 'Afilado matrices',
  reparacion: 'Reparación componente',
  recambio_urgente: 'Recambio urgente',
  ajuste_troquel: 'Ajuste de troquel',
}

const MACHINE_CATEGORIES: Record<string, string> = {
  saw: 'Sierra',
  cnc_mill: 'CNC Fresadora',
  cnc_lathe: 'CNC Torno',
  grinder: 'Rectificadora',
  edm_wire: 'EDM Hilo',
  edm_sink: 'EDM Penetración',
  cmm: 'CMM / Metrología',
  bench: 'Banco de Ajuste',
  welder: 'Soldadora',
}

const REPAIR_CATEGORIES = [
  'afilado_punzon', 'afilado_matriz', 'reparacion', 'recambio_urgente', 'ajuste_troquel',
]

function formatMinutes(mins: number): string {
  if (mins === 0) return '0 min'
  const h = Math.floor(mins / 60)
  const m = mins % 60
  if (h === 0) return `${m} min`
  if (m === 0) return `${h}h`
  return `${h}h ${m}min`
}

export default function MachiningTemplates() {
  const { t } = useTranslation()
  const { user } = useAuth()
  const userLevel = user?.security_level ?? 1

  const [templates, setTemplates] = useState<TemplateSummary[]>([])
  const [loading, setLoading] = useState(true)
  const [expandedId, setExpandedId] = useState<string | null>(null)
  const [expandedPhases, setExpandedPhases] = useState<Phase[]>([])
  const [loadingPhases, setLoadingPhases] = useState(false)
  const [phaseTypes, setPhaseTypes] = useState<PhaseTypeOption[]>([])
  const [filterGroup, setFilterGroup] = useState<'all' | 'Fabricación' | 'reparacion'>('all')
  const [workOrdersList, setWorkOrdersList] = useState<Array<{id: string, work_order_code: string}>>([])
  const [loadingWoList, setLoadingWoList] = useState(false)

  // Editing state
  const [editingId, setEditingId] = useState<string | null>(null)
  const [editMinutes, setEditMinutes] = useState(0)
  const [editNotes, setEditNotes] = useState('')
  const [editMachineCategory, setEditMachineCategory] = useState('')
  const [editPhaseName, setEditPhaseName] = useState('')

  // Adding phase state
  const [addingToId, setAddingToId] = useState<string | null>(null)
  const [newPhase, setNewPhase] = useState({
    phase_name: '',
    phase_type: 'fresado',
    phase_order: 1,
    machine_category: '',
    estimated_minutes: 30,
    is_subcontracted: false,
    notes: '',
  })

  // Apply to WO modal
  const [applyModalId, setApplyModalId] = useState<string | null>(null)
  const [woId, setWoId] = useState('')
  const [applyLoading, setApplyLoading] = useState(false)

  const loadTemplates = useCallback(async () => {
    setLoading(true)
    try {
      const data = await machiningTemplatesApi.list()
      setTemplates(data)
    } catch {
      // handled by empty state
    } finally {
      setLoading(false)
    }
  }, [])

  useEffect(() => { loadTemplates() }, [loadTemplates])

  useEffect(() => {
    machiningTemplatesApi.phaseTypes().then(setPhaseTypes).catch(() => { /* handled by empty state */ })
  }, [])

  // Efecto guard: dispara la carga de work orders solo cuando se abre el modal
  // y no hay datos previos. `loadingWoList` y `workOrdersList.length` son guards
  // internos modificados DENTRO del propio efecto; anadirlos provocaria un bucle
  // de re-disparo durante la carga. Por diseno solo reacciona a applyModalId.
  useEffect(() => {
    if (applyModalId && !loadingWoList && workOrdersList.length === 0) {
      setLoadingWoList(true)
      workOrders.list({ page_size: 200 }).then((r: any) => {
        const items = Array.isArray(r) ? r : r?.items ?? r?.data ?? []
        setWorkOrdersList(items.map((wo: any) => ({
          id: wo.id,
          work_order_code: wo.work_order_code || wo.code || `WO-${wo.id.substring(0, 8)}`
        })))
      }).catch(() => {
        setWorkOrdersList([])
      }).finally(() => {
        setLoadingWoList(false)
      })
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [applyModalId])

  async function toggleExpand(templateId: string) {
    if (expandedId === templateId) {
      setExpandedId(null)
      setExpandedPhases([])
      return
    }
    setExpandedId(templateId)
    setLoadingPhases(true)
    try {
      const data = await machiningTemplatesApi.get(templateId)
      setExpandedPhases(data.phases || [])
    } catch {
      setExpandedPhases([])
    } finally {
      setLoadingPhases(false)
    }
  }

  async function handleSavePhase(phaseId: string) {
    try {
      await machiningTemplatesApi.updatePhase(phaseId, {
        estimated_minutes: editMinutes,
        notes: editNotes || null,
        machine_category: editMachineCategory || null,
        phase_name: editPhaseName || undefined,
      })
      setEditingId(null)
      if (expandedId) {
        const data = await machiningTemplatesApi.get(expandedId)
        setExpandedPhases(data.phases || [])
      }
      loadTemplates()
    } catch (err) {
      alert(getErrorMessage(err, 'Error al guardar'))
    }
  }

  async function handleDeletePhase(phaseId: string) {
    if (!confirm(t('machiningTemplates.confirmDeletePhase'))) return
    try {
      await machiningTemplatesApi.deletePhase(phaseId)
      if (expandedId) {
        const data = await machiningTemplatesApi.get(expandedId)
        setExpandedPhases(data.phases || [])
      }
      loadTemplates()
    } catch (err) {
      alert(getErrorMessage(err, 'Error al eliminar'))
    }
  }

  async function handleDuplicate(templateId: string) {
    try {
      const result = await machiningTemplatesApi.duplicate(templateId)
      alert(`Plantilla duplicada: ${result.template_code} (${result.phases} fases)`)
      loadTemplates()
    } catch (err) {
      alert(getErrorMessage(err, 'Error al duplicar'))
    }
  }

  async function handleAddPhase() {
    if (!addingToId || !newPhase.phase_name) return
    try {
      await machiningTemplatesApi.addPhase(addingToId, {
        ...newPhase,
        machine_category: newPhase.machine_category || null,
        notes: newPhase.notes || null,
      })
      setAddingToId(null)
      if (expandedId) {
        const data = await machiningTemplatesApi.get(expandedId)
        setExpandedPhases(data.phases || [])
      }
      loadTemplates()
    } catch (err) {
      alert(getErrorMessage(err, 'Error al crear fase'))
    }
  }

  async function handleApplyToWo() {
    if (!woId || !applyModalId) return
    setApplyLoading(true)
    try {
      const result = await machiningTemplatesApi.applyToWo(woId, applyModalId)
      alert(`Aplicado: ${result.operations_created} Operaciones creadas en la OT`)
      setApplyModalId(null)
      setWoId('')
    } catch (err) {
      alert(getErrorMessage(err, 'Error al aplicar plantilla'))
    } finally {
      setApplyLoading(false)
    }
  }

  async function handleMovePhase(phase: Phase, direction: 'up' | 'down') {
    const idx = expandedPhases.findIndex(p => p.id === phase.id)
    const targetIdx = direction === 'up' ? idx - 1 : idx + 1
    if (targetIdx < 0 || targetIdx >= expandedPhases.length) return
    const targetPhase = expandedPhases[targetIdx]
    try {
      // Swap phase_order values between the two phases
      await machiningTemplatesApi.updatePhase(phase.id, { phase_order: targetPhase.phase_order })
      await machiningTemplatesApi.updatePhase(targetPhase.id, { phase_order: phase.phase_order })
      if (expandedId) {
        const data = await machiningTemplatesApi.get(expandedId)
        setExpandedPhases(data.phases || [])
      }
    } catch (err) {
      alert(getErrorMessage(err, 'Error al reordenar'))
    }
  }

  function startEdit(phase: Phase) {
    setEditingId(phase.id)
    setEditMinutes(phase.estimated_minutes)
    setEditNotes(phase.notes || '')
    setEditMachineCategory(phase.machine_category || '')
    setEditPhaseName(phase.phase_name)
  }

  function getFilteredTemplates(): { Fabricación: TemplateSummary[]; reparacion: TemplateSummary[] } {
    const fab: TemplateSummary[] = []
    const rep: TemplateSummary[] = []
    for (const t of templates) {
      if (REPAIR_CATEGORIES.includes(t.component_category)) {
        rep.push(t)
      } else {
        fab.push(t)
      }
    }
    return { Fabricación: fab, reparacion: rep }
  }

  const { Fabricación, reparacion } = getFilteredTemplates()

  function renderTemplateCard(tmpl: TemplateSummary) {
    const isExpanded = expandedId === tmpl.id
    const isRepair = REPAIR_CATEGORIES.includes(tmpl.component_category)

    return (
      <div key={tmpl.id} className="bg-white rounded-xl border border-gray-100 overflow-hidden shadow-sm">
        {/* Template header */}
        <div
          onClick={() => toggleExpand(tmpl.id)}
          className={clsx(
            'flex items-center gap-4 px-5 py-3.5 cursor-pointer transition-colors',
            isExpanded ? 'bg-blue-50/50' : 'hover:bg-gray-50/50'
          )}
        >
          {isExpanded
            ? <ChevronDown size={16} className="text-gray-500 dark:text-gray-400 flex-shrink-0" />
            : <ChevronRight size={16} className="text-gray-500 dark:text-gray-400 flex-shrink-0" />}

          <div className="flex-1 min-w-0">
            <div className="flex items-center gap-2">
              <span className="font-semibold text-gray-800">{tmpl.template_name}</span>
              <span className={clsx(
                'px-2 py-0.5 rounded-full text-[11px] font-medium',
                isRepair ? 'bg-orange-100 text-orange-700' : 'bg-blue-100 text-blue-700'
              )}>
                {isRepair ? t('machiningTemplates.repairSharpening') : t('machiningTemplates.manufacturing')}
              </span>
            </div>
            <p className="text-xs text-gray-500 dark:text-gray-400 mt-0.5">
              {CATEGORY_LABELS[tmpl.component_category] || tmpl.component_category}
              {tmpl.description ? ` — ${tmpl.description}` : ''}
            </p>
          </div>

          <div className="flex items-center gap-6 text-sm flex-shrink-0">
            <div className="text-center">
              <div className="font-semibold text-gray-700">{tmpl.total_phases}</div>
              <div className="text-[10px] text-gray-500 dark:text-gray-400 uppercase">{t('machiningTemplates.fases', 'Fases')}</div>
            </div>
            <div className="text-center">
              <div className="font-semibold text-gray-700">{formatMinutes(tmpl.total_minutes)}</div>
              <div className="text-[10px] text-gray-500 dark:text-gray-400 uppercase">{t('machiningTemplates.tiempoEst', 'Tiempo est.')}</div>
            </div>
            <div className="text-center">
              <div className="flex items-center gap-1 justify-center">
                <Shield size={12} className="text-red-500" />
                <span className="font-semibold text-gray-700">{tmpl.mandatory_phases}</span>
              </div>
              <div className="text-[10px] text-gray-500 dark:text-gray-400 uppercase">{t('machiningTemplates.obligat', 'Obligat.')}</div>
            </div>
            {tmpl.subcontracted_phases > 0 && (
              <div className="text-center">
                <div className="font-semibold text-amber-600">{tmpl.subcontracted_phases}</div>
                <div className="text-[10px] text-gray-500 dark:text-gray-400 uppercase">{t('machiningTemplates.ext', 'Ext.')}</div>
              </div>
            )}
          </div>
        </div>

        {/* Expanded phases */}
        {isExpanded && (
          <div className="border-t border-gray-100">
            {/* Action buttons */}
            {userLevel >= 3 && (
              <div className="flex items-center gap-2 px-5 py-2 bg-gray-50/50 border-b border-gray-100">
                <button
                  onClick={(e) => { e.stopPropagation(); handleDuplicate(tmpl.id) }}
                  className="flex items-center gap-1.5 px-3 py-1.5 text-xs text-gray-600 hover:bg-gray-100 rounded-lg transition-colors"
                >
                  <Copy size={13} /> {t('machiningTemplates.duplicate')}
                </button>
                <button
                  onClick={(e) => {
                    e.stopPropagation()
                    setAddingToId(addingToId === tmpl.id ? null : tmpl.id)
                    const maxOrder = expandedPhases.reduce((m, p) => Math.max(m, p.phase_order), 0)
                    setNewPhase(prev => ({ ...prev, phase_order: maxOrder + 1, phase_name: '' }))
                  }}
                  className="flex items-center gap-1.5 px-3 py-1.5 text-xs text-blue-600 hover:bg-blue-50 rounded-lg transition-colors"
                >
                  <Plus size={13} /> {t('machiningTemplates.phase')}
                </button>
                <button
                  onClick={(e) => { e.stopPropagation(); setApplyModalId(tmpl.id) }}
                  className="flex items-center gap-1.5 px-3 py-1.5 text-xs text-green-600 hover:bg-green-50 rounded-lg transition-colors"
                >
                  <PlayCircle size={13} /> {t('machiningTemplates.applyToWo')}
                </button>
              </div>
            )}

            {/* Add phase form */}
            {addingToId === tmpl.id && (
              <div className="px-5 py-3 bg-blue-50/30 border-b border-gray-100">
                <div className="flex items-end gap-3 flex-wrap">
                  <div>
                    <label className="text-[10px] text-gray-600 dark:text-gray-300 uppercase block mb-1">{t('machiningTemplates.nombre', 'Nombre')}</label>
                    <input
                      type="text"
                      value={newPhase.phase_name}
                      onChange={e => setNewPhase(prev => ({ ...prev, phase_name: e.target.value }))}
                      className="px-2 py-1.5 border border-gray-200 rounded text-xs w-40"
                      placeholder={t('machiningTemplates.nombreFase')}
                    />
                  </div>
                  <div>
                    <label className="text-[10px] text-gray-600 dark:text-gray-300 uppercase block mb-1">{t('machiningTemplates.tipo', 'Tipo')}</label>
                    <select
                      value={newPhase.phase_type}
                      onChange={e => setNewPhase(prev => ({ ...prev, phase_type: e.target.value }))}
                      className="px-2 py-1.5 border border-gray-200 rounded text-xs"
                    >
                      {phaseTypes.map(pt => (
                        <option key={pt.code} value={pt.code}>{pt.name}</option>
                      ))}
                    </select>
                  </div>
                  <div>
                    <label className="text-[10px] text-gray-600 dark:text-gray-300 uppercase block mb-1">{t('machiningTemplates.orden', 'Orden')}</label>
                    <input
                      type="number"
                      value={newPhase.phase_order}
                      onChange={e => setNewPhase(prev => ({ ...prev, phase_order: parseInt(e.target.value) || 1 }))}
                      className="px-2 py-1.5 border border-gray-200 rounded text-xs w-16"
                      min={1}
                    />
                  </div>
                  <div>
                    <label className="text-[10px] text-gray-600 dark:text-gray-300 uppercase block mb-1">{t('machiningTemplates.maquina', 'Maquina')}</label>
                    <select
                      value={newPhase.machine_category}
                      onChange={e => setNewPhase(prev => ({ ...prev, machine_category: e.target.value }))}
                      className="px-2 py-1.5 border border-gray-200 rounded text-xs"
                    >
                      <option value="">{t('machiningTemplates.sinMaquina', 'Sin máquina')}</option>
                      {Object.entries(MACHINE_CATEGORIES).map(([k, v]) => (
                        <option key={k} value={k}>{v}</option>
                      ))}
                    </select>
                  </div>
                  <div>
                    <label className="text-[10px] text-gray-600 dark:text-gray-300 uppercase block mb-1">{t('machiningTemplates.min', 'Min.')}</label>
                    <input
                      type="number"
                      value={newPhase.estimated_minutes}
                      onChange={e => setNewPhase(prev => ({ ...prev, estimated_minutes: parseInt(e.target.value) || 0 }))}
                      className="px-2 py-1.5 border border-gray-200 rounded text-xs w-16"
                      min={0}
                    />
                  </div>
                  <div className="flex items-center gap-2">
                    <button
                      onClick={handleAddPhase}
                      disabled={!newPhase.phase_name}
                      className="px-3 py-1.5 bg-blue-500 text-white rounded text-xs hover:bg-blue-600 disabled:opacity-40"
                    >
                      {t('machiningTemplates.create')}
                    </button>
                    <button
                      onClick={() => setAddingToId(null)}
                      className="px-3 py-1.5 bg-gray-200 text-gray-600 rounded text-xs hover:bg-gray-300"
                    >
                      {t('machiningTemplates.cancel')}
                    </button>
                  </div>
                </div>
              </div>
            )}

            {loadingPhases ? (
              <div className="flex justify-center py-8">
                <div className="animate-spin h-6 w-6 border-3 border-blue-400 border-t-transparent rounded-full" />
              </div>
            ) : (
              <table className="w-full">
                <thead>
                  <tr className="bg-gray-50/80">
                    <th className="text-left px-4 py-2 text-[10px] font-semibold text-gray-600 dark:text-gray-300 uppercase w-8"></th>
                    <th className="text-left px-2 py-2 text-[10px] font-semibold text-gray-600 dark:text-gray-300 uppercase w-10">#</th>
                    <th className="text-left px-4 py-2 text-[10px] font-semibold text-gray-600 dark:text-gray-300 uppercase">{t('machiningTemplates.fase', 'Fase')}</th>
                    <th className="text-left px-4 py-2 text-[10px] font-semibold text-gray-600 dark:text-gray-300 uppercase w-24">{t('machiningTemplates.tipo', 'Tipo')}</th>
                    <th className="text-left px-4 py-2 text-[10px] font-semibold text-gray-600 dark:text-gray-300 uppercase w-28">{t('machiningTemplates.maquina', 'Maquina')}</th>
                    <th className="text-right px-4 py-2 text-[10px] font-semibold text-gray-600 dark:text-gray-300 uppercase w-20">{t('machiningTemplates.min', 'Min.')}</th>
                    <th className="text-center px-4 py-2 text-[10px] font-semibold text-gray-600 dark:text-gray-300 uppercase w-16">{t('machiningTemplates.flags', 'Flags')}</th>
                    <th className="text-left px-4 py-2 text-[10px] font-semibold text-gray-600 dark:text-gray-300 uppercase">{t('machiningTemplates.notas', 'Notas')}</th>
                    {userLevel >= 3 && (
                      <th className="text-center px-4 py-2 text-[10px] font-semibold text-gray-600 dark:text-gray-300 uppercase w-24">{t('machiningTemplates.actions')}</th>
                    )}
                  </tr>
                </thead>
                <tbody>
                  {expandedPhases.map((p) => (
                    <tr key={p.id} className={clsx(
                      'border-t border-gray-50',
                      p.is_mandatory && 'bg-red-50/30',
                      p.is_subcontracted && 'bg-amber-50/20',
                      editingId === p.id && 'bg-yellow-50/50'
                    )}>
                      <td className="px-4 py-2.5 text-gray-300">
                        <GripVertical size={12} />
                      </td>
                      <td className="px-2 py-2.5 text-xs text-gray-500 dark:text-gray-400 font-mono">{p.phase_order}</td>
                      <td className="px-4 py-2.5">
                        {editingId === p.id ? (
                          <input
                            type="text"
                            value={editPhaseName}
                            onChange={e => setEditPhaseName(e.target.value)}
                            className="w-full px-2 py-1 border border-gray-200 rounded text-xs"
                          />
                        ) : (
                          <div className="text-sm font-medium text-gray-800">{p.phase_name}</div>
                        )}
                      </td>
                      <td className="px-4 py-2.5">
                        <span className="text-[10px] text-gray-500 dark:text-gray-400 bg-gray-100 px-1.5 py-0.5 rounded">
                          {p.phase_type}
                        </span>
                      </td>
                      <td className="px-4 py-2.5">
                        {editingId === p.id ? (
                          <select
                            value={editMachineCategory}
                            onChange={e => setEditMachineCategory(e.target.value)}
                            className="w-full px-2 py-1 border border-gray-200 rounded text-xs"
                          >
                            <option value="">{t('machiningTemplates.sinMaquina', 'Sin máquina')}</option>
                            {Object.entries(MACHINE_CATEGORIES).map(([k, v]) => (
                              <option key={k} value={k}>{v}</option>
                            ))}
                          </select>
                        ) : (
                          <span className="text-xs text-gray-600">
                            {p.machine_category
                              ? (MACHINE_CATEGORIES[p.machine_category] || p.machine_category)
                              : <span className="text-gray-300">--</span>}
                          </span>
                        )}
                      </td>
                      <td className="px-4 py-2.5 text-right">
                        {editingId === p.id ? (
                          <input
                            type="number"
                            value={editMinutes}
                            onChange={e => setEditMinutes(parseInt(e.target.value) || 0)}
                            className="w-16 px-2 py-1 border border-gray-200 rounded text-xs text-right"
                            min={0}
                          />
                        ) : (
                          <span className={clsx(
                            'text-sm font-medium',
                            p.estimated_minutes === 0 ? 'text-gray-300' : 'text-gray-700'
                          )}>
                            {p.estimated_minutes}
                          </span>
                        )}
                      </td>
                      <td className="px-4 py-2.5 text-center">
                        <div className="flex items-center justify-center gap-1">
                          {p.is_mandatory && <span title={t('machiningTemplates.mandatoryTitle')}><Shield size={13} className="text-red-500" /></span>}
                          {p.is_subcontracted && <span title={t('machiningTemplates.subcontractedTitle')}><Wrench size={13} className="text-amber-500" /></span>}
                          {p.is_non_deletable && <span className="text-[10px] text-red-400" title={t('machiningTemplates.nonDeletableTitle')}>ND</span>}
                        </div>
                      </td>
                      <td className="px-4 py-2.5">
                        {editingId === p.id ? (
                          <input
                            type="text"
                            value={editNotes}
                            onChange={e => setEditNotes(e.target.value)}
                            className="w-full px-2 py-1 border border-gray-200 rounded text-xs"
                            placeholder={t('machiningTemplates.notas')}
                          />
                        ) : (
                          <span className="text-xs text-gray-600 dark:text-gray-300">{p.notes || ''}</span>
                        )}
                      </td>
                      {userLevel >= 3 && (
                        <td className="px-4 py-2.5 text-center">
                          {editingId === p.id ? (
                            <div className="flex items-center justify-center gap-1">
                              <button
                                onClick={() => handleSavePhase(p.id)}
                                className="p-1 hover:bg-green-100 rounded text-green-600"
                                title={t('machiningTemplates.guardar')}
                              >
                                <Save size={14} />
                              </button>
                              <button
                                onClick={() => setEditingId(null)}
                                className="p-1 hover:bg-gray-100 rounded text-gray-500 dark:text-gray-400"
                                title={t('machiningTemplates.cancelar')}
                              >
                                <X size={14} />
                              </button>
                            </div>
                          ) : (
                            <div className="flex items-center justify-center gap-1">
                              <button
                                onClick={() => handleMovePhase(p, 'up')}
                                disabled={expandedPhases.indexOf(p) === 0}
                                className="p-1 hover:bg-gray-100 rounded text-gray-500 dark:text-gray-400 disabled:opacity-25"
                                title={t('machiningTemplates.moveUp')}
                              >
                                <ChevronUp size={13} />
                              </button>
                              <button
                                onClick={() => handleMovePhase(p, 'down')}
                                disabled={expandedPhases.indexOf(p) === expandedPhases.length - 1}
                                className="p-1 hover:bg-gray-100 rounded text-gray-500 dark:text-gray-400 disabled:opacity-25"
                                title={t('machiningTemplates.moveDown')}
                              >
                                <ChevronDown size={13} />
                              </button>
                              <button
                                onClick={() => startEdit(p)}
                                className="p-1 hover:bg-blue-100 rounded text-blue-500"
                                title={t('machiningTemplates.editar')}
                              >
                                <Settings size={14} />
                              </button>
                              {!p.is_non_deletable && (
                                <button
                                  onClick={() => handleDeletePhase(p.id)}
                                  className="p-1 hover:bg-red-100 rounded text-red-400"
                                  title={t('machiningTemplates.eliminar')}
                                >
                                  <Trash2 size={14} />
                                </button>
                              )}
                            </div>
                          )}
                        </td>
                      )}
                    </tr>
                  ))}
                </tbody>
              </table>
            )}
          </div>
        )}
      </div>
    )
  }

  return (
    <div className="max-w-6xl mx-auto">
      {/* Header */}
      <div className="flex items-center justify-between mb-6">
        <div className="flex items-center gap-3">
          <div className="w-10 h-10 bg-blue-100 rounded-xl flex items-center justify-center">
            <Factory size={22} className="text-blue-600" />
          </div>
          <div>
            <h1 className="text-xl font-bold text-gray-800">{t('machiningTemplates.title')}</h1>
            <p className="text-sm text-gray-600 dark:text-gray-300">
              {t('machiningTemplates.subtitle')}
            </p>
          </div>
        </div>
        <div className="flex items-center gap-4 text-sm text-gray-500 dark:text-gray-400">
          <div className="flex items-center gap-1">
            <Clock size={14} />
            <span>{templates.reduce((s, tmp) => s + tmp.total_minutes, 0)} min {t('machiningTemplates.total', 'total')}</span>
          </div>
          <span>{templates.length} {t('machiningTemplates.plantillas', 'plantillas')}</span>
        </div>
      </div>

      {/* Filters */}
      <div className="flex items-center gap-2 mb-4">
        {(['all', 'Fabricación', 'reparacion'] as const).map(f => (
          <button
            key={f}
            onClick={() => setFilterGroup(f)}
            className={clsx(
              'px-3 py-1.5 rounded-lg text-sm font-medium transition-colors',
              filterGroup === f
                ? 'bg-blue-500 text-white'
                : 'bg-gray-100 text-gray-600 hover:bg-gray-200'
            )}
          >
            {f === 'all' ? t('machiningTemplates.todas', 'Todas') : f === 'Fabricación' ? `${t('machiningTemplates.manufacturing')} (${Fabricación.length})` : `${t('machiningTemplates.repairSharpening')} (${reparacion.length})`}
          </button>
        ))}
      </div>

      {/* Templates List */}
      {loading ? (
        <div className="flex items-center justify-center py-16">
          <div className="animate-spin h-8 w-8 border-4 border-blue-400 border-t-transparent rounded-full" />
        </div>
      ) : templates.length === 0 ? (
        <div className="text-center py-16 bg-white rounded-xl border border-gray-100">
          <Factory size={40} className="mx-auto text-gray-300 mb-3" />
          <p className="text-gray-600 dark:text-gray-300">{t('machiningTemplates.noTemplates', 'Sin plantillas de mecanizado')}</p>
        </div>
      ) : (
        <div className="space-y-6">
          {/* Fabricación group */}
          {(filterGroup === 'all' || filterGroup === 'Fabricación') && Fabricación.length > 0 && (
            <div>
              <h2 className="text-sm font-bold text-blue-700 uppercase tracking-wider mb-3 flex items-center gap-2">
                <Factory size={14} />
                {t('machiningTemplates.manufacturing')} ({Fabricación.length})
              </h2>
              <div className="space-y-2">
                {Fabricación.map(tpl => renderTemplateCard(tpl))}
              </div>
            </div>
          )}

          {/* Reparación/Afilado group */}
          {(filterGroup === 'all' || filterGroup === 'reparacion') && reparacion.length > 0 && (
            <div>
              <h2 className="text-sm font-bold text-orange-700 uppercase tracking-wider mb-3 flex items-center gap-2">
                <Wrench size={14} />
                {t('machiningTemplates.repairSharpening')} ({reparacion.length})
              </h2>
              <div className="space-y-2">
                {reparacion.map(tpl => renderTemplateCard(tpl))}
              </div>
            </div>
          )}
        </div>
      )}

      {/* Apply to WO Modal */}
      {applyModalId && (
        <div className="fixed inset-0 bg-black/40 z-50 flex items-center justify-center">
          <div className="bg-white rounded-2xl shadow-xl p-6 w-full max-w-md">
            <h3 className="text-lg font-bold text-gray-800 mb-4">{t('machiningTemplates.applyToWo')}</h3>
            <p className="text-sm text-gray-600 dark:text-gray-300 mb-4">
              {t('machiningTemplates.applyInstructions')}
            </p>
            <div className="mb-4">
              <div className="flex items-center gap-1 mb-1">
                <label className="text-sm font-medium text-gray-700">{t('machiningTemplates.ot', 'OT')}</label>
                <GoToMaster path="/work-orders" title={t('machiningTemplates.ordenesDeTrabajoMaster', 'Órdenes de Trabajo')} />
                <AddNewButton path="/work-orders?new=true" title={t('machiningTemplates.ot', 'OT')} />
              </div>
              <div className="flex gap-2 items-center">
                {workOrdersList.length === 0 && !loadingWoList ? (
                  <EmptyDropdownNotice
                    entity="órdenes de trabajo"
                    masterPath="/work-orders/new"
                    hint="Crea una OT antes de aplicar la plantilla"
                  />
                ) : (
                  <select
                    value={woId}
                    onChange={e => setWoId(e.target.value)}
                    className="flex-1 px-3 py-2 border border-gray-200 rounded-lg text-sm"
                  >
                    <option value="">-- {t('machiningTemplates.seleccionar', 'Seleccionar')} OT --</option>
                    {workOrdersList.map(wo => (
                      <option key={wo.id} value={wo.id}>{wo.work_order_code}</option>
                    ))}
                  </select>
                )}
                {woId && (
                  <EntityLink type="work-order" id={woId} label={workOrdersList.find(w => w.id === woId)?.work_order_code || 'Ver'} showIcon={true} />
                )}
              </div>
            </div>
            <div className="flex justify-end gap-2">
              <button
                onClick={() => { setApplyModalId(null); setWoId('') }}
                className="px-4 py-2 text-sm text-gray-600 hover:bg-gray-100 rounded-lg"
              >
                {t('machiningTemplates.cancel')}
              </button>
              <button
                onClick={handleApplyToWo}
                disabled={!woId || applyLoading}
                className="px-4 py-2 text-sm bg-green-500 text-white rounded-lg hover:bg-green-600 disabled:opacity-40"
              >
                {applyLoading ? t('machiningTemplates.applying') : t('machiningTemplates.apply')}
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  )
}
