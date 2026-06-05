/**
 * PhaseTemplateEditor — Editor de plantilla de fases para una definición de componente.
 * Permite añadir, editar, reordenar y eliminar fases con tiempos estimados.
 */
import { useState } from 'react'
import {
  Plus, Trash2, GripVertical, Clock, Truck, ChevronUp, ChevronDown, Factory
} from 'lucide-react'
import {
  usePhaseTypes, useComponentPhaseTemplates,
  useAddPhaseTemplate, useDeletePhaseTemplate, useUpdatePhaseTemplate,
  usePhaseAverages, useSuppliers,
} from '../hooks/useApi'

interface PhaseTemplate {
  id: string
  phase_type_id: string
  phase_name: string
  sequence_order: number
  estimated_minutes: number | null
  is_subcontracted: boolean
  supplier_name: string | null
}

interface PhaseType {
  id: string
  name: string
}

interface PhaseAverage {
  phase_type_id: string
  avg_minutes: number
  completed_count: number
}

interface SupplierOption {
  id: string
  name: string
}

interface Props {
  componentId: string
}

export default function PhaseTemplateEditor({ componentId }: Props) {
  const { data: phaseTypes } = usePhaseTypes()
  const { data: templates, isLoading } = useComponentPhaseTemplates(componentId)
  const { data: averages } = usePhaseAverages(componentId)
  const { data: suppliers } = useSuppliers()
  const addMut = useAddPhaseTemplate()
  const deleteMut = useDeletePhaseTemplate()
  const updateMut = useUpdatePhaseTemplate()

  const [showAdd, setShowAdd] = useState(false)
  const [newPhaseTypeId, setNewPhaseTypeId] = useState('')
  const [newEstMinutes, setNewEstMinutes] = useState('')
  const [newSubcontracted, setNewSubcontracted] = useState(false)
  const [newSupplierId, setNewSupplierId] = useState('')
  const [editingId, setEditingId] = useState<string | null>(null)
  const [editMinutes, setEditMinutes] = useState('')

  const templateList = (templates || []) as PhaseTemplate[]
  const avgMap = new Map<string, PhaseAverage>(((averages || []) as PhaseAverage[]).map((a) => [a.phase_type_id, a]))

  const usedPhaseTypeIds = new Set(templateList.map((t: { phase_type_id: string }) => t.phase_type_id))
  const availableTypes = ((phaseTypes || []) as PhaseType[]).filter((pt) => !usedPhaseTypeIds.has(pt.id))

  const nextSeq = templateList.length > 0
    ? Math.max(...templateList.map((t: { sequence_order: number }) => t.sequence_order)) + 10
    : 10

  const handleAdd = () => {
    if (!newPhaseTypeId) return
    addMut.mutate({
      componentId,
      data: {
        phase_type_id: newPhaseTypeId,
        sequence_order: nextSeq,
        estimated_minutes: newEstMinutes ? parseInt(newEstMinutes) : null,
        is_subcontracted: newSubcontracted,
        default_supplier_id: newSupplierId || null,
      },
    }, {
      onSuccess: () => {
        setShowAdd(false)
        setNewPhaseTypeId('')
        setNewEstMinutes('')
        setNewSubcontracted(false)
        setNewSupplierId('')
      }
    })
  }

  const handleDelete = (templateId: string) => {
    if (confirm('¿Eliminar esta fase de la plantilla?')) {
      deleteMut.mutate({ componentId, templateId })
    }
  }

  const handleMove = (template: PhaseTemplate, direction: 'up' | 'down') => {
    const idx = templateList.indexOf(template)
    const swapIdx = direction === 'up' ? idx - 1 : idx + 1
    if (swapIdx < 0 || swapIdx >= templateList.length) return
    const swap = templateList[swapIdx]
    // Swap sequence_order values
    updateMut.mutate({ componentId, templateId: template.id, data: { sequence_order: swap.sequence_order } })
    updateMut.mutate({ componentId, templateId: swap.id, data: { sequence_order: template.sequence_order } })
  }

  const handleSaveMinutes = (templateId: string) => {
    updateMut.mutate({
      componentId,
      templateId,
      data: { estimated_minutes: editMinutes ? parseInt(editMinutes) : null },
    }, { onSuccess: () => setEditingId(null) })
  }

  if (isLoading) return <div className="text-sm text-gray-500 dark:text-gray-400">Cargando fases...</div>

  return (
    <div className="space-y-3">
      <div className="flex items-center justify-between">
        <h4 className="font-semibold text-sm text-gray-700 flex items-center gap-1.5">
          <Factory className="w-4 h-4" />
          Fases de Fabricación ({templateList.length})
        </h4>
        <button
          onClick={() => setShowAdd(!showAdd)}
          className="text-xs bg-blue-600 text-white px-2 py-1 rounded flex items-center gap-1 hover:bg-blue-700"
        >
          <Plus className="w-3 h-3" /> Añadir Fase
        </button>
      </div>

      {/* Add form */}
      {showAdd && (
        <div className="bg-blue-50 rounded-lg p-3 space-y-2 border border-blue-200">
          <div className="grid grid-cols-2 gap-2">
            <select
              value={newPhaseTypeId}
              onChange={e => setNewPhaseTypeId(e.target.value)}
              className="text-sm border rounded px-2 py-1"
            >
              <option value="">Selecciónar fase...</option>
              {availableTypes.map((pt) => (
                <option key={pt.id} value={pt.id}>{pt.name}</option>
              ))}
            </select>
            <input
              type="number"
              placeholder="Tiempo est. (min)"
              value={newEstMinutes}
              onChange={e => setNewEstMinutes(e.target.value)}
              className="text-sm border rounded px-2 py-1"
            />
          </div>
          <div className="flex items-center gap-3">
            <label className="flex items-center gap-1 text-xs">
              <input
                type="checkbox"
                checked={newSubcontracted}
                onChange={e => setNewSubcontracted(e.target.checked)}
              />
              <Truck className="w-3 h-3" /> Subcontratada
            </label>
            {newSubcontracted && (
              <select
                value={newSupplierId}
                onChange={e => setNewSupplierId(e.target.value)}
                className="text-xs border rounded px-2 py-1 flex-1"
              >
                <option value="">Proveedor...</option>
                {((suppliers || []) as SupplierOption[]).map((s) => (
                  <option key={s.id} value={s.id}>{s.name}</option>
                ))}
              </select>
            )}
          </div>
          <div className="flex gap-2">
            <button
              onClick={handleAdd}
              disabled={!newPhaseTypeId || addMut.isPending}
              className="text-xs bg-blue-600 text-white px-3 py-1 rounded disabled:opacity-50"
            >
              {addMut.isPending ? 'Guardando...' : 'Guardar'}
            </button>
            <button onClick={() => setShowAdd(false)} className="text-xs text-gray-600 dark:text-gray-300 px-3 py-1">
              Cancelar
            </button>
          </div>
        </div>
      )}

      {/* Phase list */}
      {templateList.length === 0 ? (
        <p className="text-xs text-gray-500 dark:text-gray-400 italic">Sin fases definidas. Añade fases para crear la ruta de Fabricación.</p>
      ) : (
        <div className="space-y-1">
          {templateList.map((tpl, idx) => {
            const avg = avgMap.get(tpl.phase_type_id)
            return (
              <div
                key={tpl.id}
                className="flex items-center gap-2 bg-white border rounded-lg px-3 py-2 text-sm hover:bg-gray-50"
              >
                {/* Reorder controls */}
                <div className="flex flex-col gap-0.5">
                  <button
                    onClick={() => handleMove(tpl, 'up')}
                    disabled={idx === 0}
                    className="text-gray-500 dark:text-gray-400 hover:text-gray-600 disabled:opacity-30"
                  >
                    <ChevronUp className="w-3 h-3" />
                  </button>
                  <GripVertical className="w-3 h-3 text-gray-300" />
                  <button
                    onClick={() => handleMove(tpl, 'down')}
                    disabled={idx === templateList.length - 1}
                    className="text-gray-500 dark:text-gray-400 hover:text-gray-600 disabled:opacity-30"
                  >
                    <ChevronDown className="w-3 h-3" />
                  </button>
                </div>

                {/* Sequence number */}
                <span className="w-6 text-center text-xs font-mono text-gray-500 dark:text-gray-400">{tpl.sequence_order}</span>

                {/* Phase name */}
                <span className="flex-1 font-medium">{String(tpl.phase_name)}</span>

                {/* Subcontracted badge */}
                {tpl.is_subcontracted ? (
                  <span className="text-xs bg-purple-100 text-purple-700 px-1.5 py-0.5 rounded flex items-center gap-0.5">
                    <Truck className="w-3 h-3" />
                    {tpl.supplier_name || 'Subcontratada'}
                  </span>
                ) : null}

                {/* Estimated time */}
                <div className="flex items-center gap-1 text-xs text-gray-600 dark:text-gray-300">
                  <Clock className="w-3 h-3" />
                  {editingId === tpl.id ? (
                    <div className="flex items-center gap-1">
                      <input
                        type="number"
                        value={editMinutes}
                        onChange={e => setEditMinutes(e.target.value)}
                        className="w-16 border rounded px-1 py-0.5 text-xs"
                        autoFocus
                        onKeyDown={e => e.key === 'Enter' && handleSaveMinutes(tpl.id)}
                      />
                      <button onClick={() => handleSaveMinutes(tpl.id)} className="text-green-600 text-xs">✓</button>
                      <button onClick={() => setEditingId(null)} className="text-gray-500 dark:text-gray-400 text-xs">✗</button>
                    </div>
                  ) : (
                    <button
                      onClick={() => { setEditingId(tpl.id); setEditMinutes(tpl.estimated_minutes?.toString() || '') }}
                      className="hover:text-blue-600"
                    >
                      {tpl.estimated_minutes ? `${tpl.estimated_minutes} min` : '— min'}
                    </button>
                  )}
                </div>

                {/* Historical average */}
                {avg && (
                  <span className="text-xs text-green-600" title={`${avg.completed_count} Producciónes`}>
                    (avg: {Math.round(avg.avg_minutes)}m)
                  </span>
                )}

                {/* Delete */}
                <button
                  onClick={() => handleDelete(tpl.id)}
                  className="text-gray-300 hover:text-red-500"
                >
                  <Trash2 className="w-3.5 h-3.5" />
                </button>
              </div>
            )
          })}
        </div>
      )}
    </div>
  )
}
