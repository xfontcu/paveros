/**
 * PhaseTypeManagement — Gestión de Tipos de Fase de Fabricación.
 * CRUD completo sobre master.manufacturing_phase_types vinculado a la BD.
 * Campos: code (editable), name, description, default_sequence,
 *         is_subcontractable, can_overlap, machine_time_pct.
 * machine_rate_eur_hour no se gestiona aquí (cálculo interno de coste real).
 * Requiere security_level >= 3.
 */
import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import {
  Plus, Pencil, Trash2, Save, X, Factory, Truck,
  ArrowUpDown, Check, Layers, Gauge,
} from 'lucide-react'
import { Button, Card } from '../components/ui'
import {
  usePhaseTypes, useCreatePhaseType, useUpdatePhaseType, useDeletePhaseType,
} from '../hooks/useApi'

interface PhaseType {
  id: string
  code: string
  name: string
  description: string | null
  default_sequence: number
  is_subcontractable: boolean | number
  can_overlap: boolean | number
  machine_time_pct: number
}

const emptyForm = {
  code: '',
  name: '',
  description: '',
  default_sequence: '0',
  is_subcontractable: false,
  can_overlap: false,
  machine_time_pct: '100',
}

export default function PhaseTypeManagement() {
  const { t } = useTranslation()
  const { data: phaseTypes, isLoading } = usePhaseTypes()
  const createMut = useCreatePhaseType()
  const updateMut = useUpdatePhaseType()
  const deleteMut = useDeletePhaseType()

  const [showCreate, setShowCreate] = useState(false)
  const [createForm, setCreateForm] = useState(emptyForm)
  const [editingId, setEditingId] = useState<string | null>(null)
  const [editForm, setEditForm] = useState(emptyForm)
  const [deleteConfirm, setDeleteConfirm] = useState<string | null>(null)

  const types: PhaseType[] = (phaseTypes as PhaseType[]) || []

  const handleCreate = () => {
    if (!createForm.code.trim() || !createForm.name.trim()) return
    const pct = parseFloat(createForm.machine_time_pct)
    createMut.mutate({
      code: createForm.code.trim().toLowerCase().replace(/\s+/g, '_'),
      name: createForm.name.trim(),
      description: createForm.description.trim() || null,
      default_sequence: parseInt(createForm.default_sequence) || 0,
      is_subcontractable: createForm.is_subcontractable,
      machine_rate_eur_hour: 0,  // gestionado internamente, no editable aquí
      can_overlap: createForm.can_overlap,
      machine_time_pct: isNaN(pct) ? 100 : Math.min(100, Math.max(0, pct)),
    }, {
      onSuccess: () => { setShowCreate(false); setCreateForm(emptyForm) },
    })
  }

  const startEdit = (pt: PhaseType) => {
    setEditingId(pt.id)
    setEditForm({
      code: pt.code,
      name: pt.name,
      description: pt.description || '',
      default_sequence: String(pt.default_sequence),
      is_subcontractable: !!pt.is_subcontractable,
      can_overlap: !!pt.can_overlap,
      machine_time_pct: String(pt.machine_time_pct ?? 100),
    })
  }

  const handleUpdate = () => {
    if (!editingId || !editForm.code.trim() || !editForm.name.trim()) return
    const pct = parseFloat(editForm.machine_time_pct)
    updateMut.mutate({
      id: editingId,
      data: {
        code: editForm.code.trim().toLowerCase().replace(/\s+/g, '_'),
        name: editForm.name.trim(),
        description: editForm.description.trim() || null,
        default_sequence: parseInt(editForm.default_sequence) || 0,
        is_subcontractable: editForm.is_subcontractable,
        can_overlap: editForm.can_overlap,
        machine_time_pct: isNaN(pct) ? 100 : Math.min(100, Math.max(0, pct)),
      },
    }, {
      onSuccess: () => setEditingId(null),
    })
  }

  const handleDelete = (id: string) => {
    deleteMut.mutate(id, {
      onSuccess: () => setDeleteConfirm(null),
      onError: () => { /* error shown inline */ },
    })
  }

  return (
    <div className="space-y-4">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-2xl font-bold text-gray-800 flex items-center gap-2">
            <Factory size={24} className="text-paver-blue" />
            {t('phaseTypeManagement.title')}
          </h1>
          <p className="text-sm text-gray-600 dark:text-gray-300 mt-1">
            {t('phaseTypes.subtitle', 'Tipos de fase maestros · Las fases marcadas como solapables pueden iniciarse mientras la fase anterior sigue en produccion')}
          </p>
        </div>
        <Button onClick={() => { setShowCreate(true); setCreateForm(emptyForm) }} icon={<Plus size={16} />}>
          {t('phaseTypes.newPhase')}
        </Button>
      </div>

      {/* Create form */}
      {showCreate && (
        <Card title={t('phaseTypes.createTitle', 'Crear Tipo de Fase')}>
          <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-4">
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1">{t('phaseTypes.code', 'Código')} *</label>
              <input type="text" maxLength={30} className="w-full border rounded-lg p-2 text-sm"
                value={createForm.code} placeholder={t('phaseTypes.codePlaceholder', 'ej: prog_lathe')}
                onChange={e => setCreateForm({ ...createForm, code: e.target.value })}
              />
              <p className="text-xs text-gray-500 dark:text-gray-400 mt-0.5">{t('phaseTypes.codeHelp', 'Unico, sin espacios. Se convierte a minusculas.')}</p>
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1">{t('phaseTypes.name', 'Nombre')} *</label>
              <input type="text" maxLength={100} className="w-full border rounded-lg p-2 text-sm"
                value={createForm.name} placeholder={t('phaseTypes.namePlaceholder', 'ej: Programacion Torno CNC')}
                onChange={e => setCreateForm({ ...createForm, name: e.target.value })}
              />
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1">{t('phaseTypes.description', 'Descripción')}</label>
              <input type="text" className="w-full border rounded-lg p-2 text-sm"
                value={createForm.description} placeholder={t('phaseTypes.descriptionPlaceholder', 'Descripción opcional')}
                onChange={e => setCreateForm({ ...createForm, description: e.target.value })}
              />
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1">{t('phaseTypes.defaultSequence', 'Secuencia por defecto')}</label>
              <input type="number" min="0" className="w-full border rounded-lg p-2 text-sm"
                value={createForm.default_sequence}
                onChange={e => setCreateForm({ ...createForm, default_sequence: e.target.value })}
              />
              <p className="text-xs text-gray-500 dark:text-gray-400 mt-0.5">{t('phaseTypes.sequenceHelp', 'Orden en plantillas (10, 20, 30...)')}</p>
            </div>
          </div>

          {/* Segunda fila: % máquina + checkboxes */}
          <div className="mt-3 flex flex-wrap items-center gap-6">
            <div className="flex items-center gap-2">
              <Gauge size={14} className="text-gray-600 dark:text-gray-300" />
              <label className="text-sm font-medium text-gray-700">{t('phaseTypes.machineTimePct', '% Tiempo máquina')}</label>
              <input
                type="number" min="0" max="100" step="5"
                className="w-20 border rounded-lg p-1.5 text-sm text-center"
                value={createForm.machine_time_pct}
                onChange={e => setCreateForm({ ...createForm, machine_time_pct: e.target.value })}
              />
              <span className="text-xs text-gray-500 dark:text-gray-400">
                {t('phaseTypes.machineTimeHelp', '0 = sin máquina · 50 = preparacion · 100 = produccion')}
              </span>
            </div>
            <label className="flex items-center gap-2 cursor-pointer">
              <input type="checkbox" checked={createForm.can_overlap}
                onChange={e => setCreateForm({ ...createForm, can_overlap: e.target.checked })}
              />
              <span className="text-sm flex items-center gap-1">
                <Layers size={14} className="text-blue-500" /> {t('phaseTypes.canOverlap', 'Puede solapar con fase anterior')}
              </span>
            </label>
            <label className="flex items-center gap-2 cursor-pointer">
              <input type="checkbox" checked={createForm.is_subcontractable}
                onChange={e => setCreateForm({ ...createForm, is_subcontractable: e.target.checked })}
              />
              <span className="text-sm flex items-center gap-1">
                <Truck size={14} /> {t('phaseTypes.subcontractable', 'Subcontratable')}
              </span>
            </label>
          </div>

          <div className="flex gap-2 justify-end mt-4">
            <Button variant="ghost" onClick={() => setShowCreate(false)}>
              <X size={14} /> {t('phaseTypes.cancel', 'Cancelar')}
            </Button>
            <Button
              loading={createMut.isPending}
              disabled={!createForm.code.trim() || !createForm.name.trim()}
              onClick={handleCreate}
            >
              <Save size={14} /> {t('phaseTypes.create', 'Crear')}
            </Button>
          </div>
          {createMut.isError && (
            <p className="text-sm text-red-600 mt-2">
              {(createMut.error as { response?: { data?: { detail?: string } } })?.response?.data?.detail || t('phaseTypes.createError', 'Error al crear')}
            </p>
          )}
        </Card>
      )}

      {/* Table */}
      <Card title={`Tipos de Fase (${types.length})`}>
        {isLoading ? (
          <div className="animate-pulse h-32 bg-gray-50 rounded" />
        ) : types.length === 0 ? (
          <p className="text-sm text-gray-500 dark:text-gray-400 text-center py-8">
            {t('phaseTypes.noTypes', 'No hay tipos de fase definidos. Crea el primero con "Nueva Fase".')}
          </p>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="text-left text-gray-600 dark:text-gray-300 border-b">
                  <th className="py-2 pr-3 flex items-center gap-1"><ArrowUpDown size={12} /> Seq</th>
                  <th className="py-2 pr-3">{t('phaseTypeManagement.codeCol')}</th>
                  <th className="py-2 pr-3">{t('phaseTypeManagement.nameCol')}</th>
                  <th className="py-2 pr-3">{t('phaseTypeManagement.descriptionCol')}</th>
                  <th className="py-2 pr-3 text-center" title={t('phaseTypeManagement.tiempoMaquinaImputado')}>
                    <Gauge size={12} className="inline" /> % Máq.
                  </th>
                  <th className="py-2 pr-3 text-center" title={t('phaseTypeManagement.overlapTitle')}>
                    <Layers size={12} className="inline" /> Solap.
                  </th>
                  <th className="py-2 pr-3 text-center"><Truck size={12} className="inline" /> Subcont.</th>
                  <th className="py-2 w-24">{t('phaseTypeManagement.actionsCol')}</th>
                </tr>
              </thead>
              <tbody>
                {types.map(pt => (
                  editingId === pt.id ? (
                    /* ── Fila en modo edición ── */
                    <tr key={pt.id} className="border-b bg-blue-50/50">
                      <td className="py-2 pr-3">
                        <input type="number" min="0" className="w-16 border rounded p-1 text-sm text-center"
                          value={editForm.default_sequence}
                          onChange={e => setEditForm({ ...editForm, default_sequence: e.target.value })}
                        />
                      </td>
                      <td className="py-2 pr-3">
                        <input type="text" maxLength={30} className="w-32 border rounded p-1 text-sm font-mono"
                          value={editForm.code}
                          onChange={e => setEditForm({ ...editForm, code: e.target.value })}
                          placeholder="ej: prog_lathe"
                        />
                        <p className="text-xs text-gray-500 dark:text-gray-400 mt-0.5">{t('phaseTypeManagement.convertedToLowercase')}</p>
                      </td>
                      <td className="py-2 pr-3">
                        <input type="text" maxLength={100} className="w-full border rounded p-1 text-sm"
                          value={editForm.name}
                          onChange={e => setEditForm({ ...editForm, name: e.target.value })}
                        />
                      </td>
                      <td className="py-2 pr-3">
                        <input type="text" className="w-full border rounded p-1 text-sm"
                          value={editForm.description}
                          onChange={e => setEditForm({ ...editForm, description: e.target.value })}
                        />
                      </td>
                      <td className="py-2 pr-3 text-center">
                        <input
                          type="number" min="0" max="100" step="5"
                          className="w-16 border rounded p-1 text-sm text-center"
                          value={editForm.machine_time_pct}
                          onChange={e => setEditForm({ ...editForm, machine_time_pct: e.target.value })}
                        />
                      </td>
                      <td className="py-2 pr-3 text-center">
                        <input type="checkbox" checked={editForm.can_overlap}
                          onChange={e => setEditForm({ ...editForm, can_overlap: e.target.checked })}
                        />
                      </td>
                      <td className="py-2 pr-3 text-center">
                        <input type="checkbox" checked={editForm.is_subcontractable}
                          onChange={e => setEditForm({ ...editForm, is_subcontractable: e.target.checked })}
                        />
                      </td>
                      <td className="py-2">
                        <div className="flex gap-1">
                          <button onClick={handleUpdate} disabled={updateMut.isPending || !editForm.code.trim() || !editForm.name.trim()}
                            className="p-1 hover:bg-green-50 rounded text-green-600 disabled:opacity-40" title={t('phaseTypeManagement.guardar')} aria-label={t('phaseTypeManagement.guardar')}>
                            <Check size={16} />
                          </button>
                          <button onClick={() => setEditingId(null)}
                            className="p-1 hover:bg-gray-100 rounded text-gray-600 dark:text-gray-300" title={t('phaseTypeManagement.cancelar')} aria-label={t('phaseTypeManagement.cancelar')}>
                            <X size={16} />
                          </button>
                        </div>
                      </td>
                    </tr>
                  ) : (
                    /* ── Fila normal ── */
                    <tr key={pt.id} className="border-b last:border-0 hover:bg-gray-50">
                      <td className="py-2 pr-3 text-center text-gray-500 dark:text-gray-400 font-mono">{pt.default_sequence}</td>
                      <td className="py-2 pr-3">
                        <span className="font-mono font-medium bg-gray-100 px-2 py-0.5 rounded text-xs">
                          {pt.code}
                        </span>
                      </td>
                      <td className="py-2 pr-3 font-medium">{pt.name}</td>
                      <td className="py-2 pr-3 text-gray-600 dark:text-gray-300 text-xs max-w-[180px] truncate">
                        {pt.description || '—'}
                      </td>
                      <td className="py-2 pr-3 text-center">
                        {pt.machine_time_pct === 0 ? (
                          <span className="text-xs text-gray-300">0%</span>
                        ) : pt.machine_time_pct === 100 ? (
                          <span className="text-xs text-green-600 font-medium">100%</span>
                        ) : (
                          <span className="text-xs text-amber-600 font-medium">{pt.machine_time_pct}%</span>
                        )}
                      </td>
                      <td className="py-2 pr-3 text-center">
                        {pt.can_overlap ? (
                          <span className="inline-flex items-center px-1.5 py-0.5 rounded-full text-xs bg-blue-100 text-blue-700">
                            <Layers size={10} className="mr-0.5" /> Si
                          </span>
                        ) : (
                          <span className="text-xs text-gray-300">{t('phaseTypeManagement.noLabel')}</span>
                        )}
                      </td>
                      <td className="py-2 pr-3 text-center">
                        {pt.is_subcontractable ? (
                          <span className="inline-flex items-center px-2 py-0.5 rounded-full text-xs bg-purple-100 text-purple-700">
                            <Truck size={10} className="mr-1" /> Si
                          </span>
                        ) : (
                          <span className="text-xs text-gray-300">No</span>
                        )}
                      </td>
                      <td className="py-2">
                        <div className="flex gap-1">
                          <button onClick={() => startEdit(pt)}
                            className="p-1 hover:bg-blue-50 rounded text-blue-600" title={t('phaseTypeManagement.editar')}>
                            <Pencil size={14} />
                          </button>
                          {deleteConfirm === pt.id ? (
                            <>
                              <button onClick={() => handleDelete(pt.id)}
                                disabled={deleteMut.isPending}
                                className="p-1 hover:bg-red-50 rounded text-red-600 font-bold text-xs"
                                title={t('phaseTypeManagement.confirmarEliminacion')}>
                                <Check size={14} />
                              </button>
                              <button onClick={() => setDeleteConfirm(null)}
                                className="p-1 hover:bg-gray-100 rounded text-gray-600 dark:text-gray-300" title={t('phaseTypeManagement.cancelar')}>
                                <X size={14} />
                              </button>
                            </>
                          ) : (
                            <button onClick={() => setDeleteConfirm(pt.id)}
                              className="p-1 hover:bg-red-50 rounded text-red-400" title={t('phaseTypeManagement.eliminar')}>
                              <Trash2 size={14} />
                            </button>
                          )}
                        </div>
                        {deleteMut.isError && deleteConfirm === pt.id && (
                          <p className="text-xs text-red-500 mt-1 max-w-[200px]">
                            {(deleteMut.error as { response?: { data?: { detail?: string } } })?.response?.data?.detail || 'Error'}
                          </p>
                        )}
                      </td>
                    </tr>
                  )
                ))}
              </tbody>
            </table>
          </div>
        )}
        {updateMut.isError && (
          <p className="text-sm text-red-600 mt-2">
            {(updateMut.error as { response?: { data?: { detail?: string } } })?.response?.data?.detail || t('phaseTypes.updateError', 'Error al actualizar')}
          </p>
        )}
      </Card>
    </div>
  )
}
