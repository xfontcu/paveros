/**
 * MasterData - Datos Maestros
 * PaverBD
 *
 * Página centralizada de CRUD para todas las tablas maestras.
 * Acceso restringido a L4+.
 * Panel izquierdo: categorias y tablas. Panel derecho: listado + CRUD modal.
 */
import { useState, useEffect, useMemo, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import { clsx } from 'clsx'
import {
  Building2, Users, Wrench, Cog, Truck, Ruler, FileText, Settings,
  Search, Plus, Edit2, XCircle, CheckCircle, ChevronRight, Database,
  Loader2, AlertTriangle,
} from 'lucide-react'
import type { LucideIcon } from 'lucide-react'
import { Modal, Button } from '../components/ui'
import api from '../services/api'

// ---------------------------------------------------------------------------
// Types
// ---------------------------------------------------------------------------

interface MasterItem {
  key: string
  label: string
  endpoint: string
}

interface MasterSection {
  title: string
  icon: LucideIcon
  items: MasterItem[]
}

interface ColumnInfo {
  name: string
  type: string
  nullable: string
  max_length: number | null
  default_value: string | null
}

// ---------------------------------------------------------------------------
// Master Data Sections Config
// ---------------------------------------------------------------------------

const MASTER_DATA_SECTIONS: MasterSection[] = [
  {
    title: 'Empresa',
    icon: Building2,
    items: [
      { key: 'companies', label: 'Empresas del Grupo', endpoint: 'companies' },
      { key: 'departments', label: 'Departamentos', endpoint: 'departments' },
      { key: 'locations', label: 'Ubicaciónes', endpoint: 'locations' },
      { key: 'calendars', label: 'Calendarios Laborales', endpoint: 'calendars' },
      { key: 'calendar_days', label: 'Dias Calendario', endpoint: 'calendar_days' },
    ],
  },
  {
    title: 'Personal',
    icon: Users,
    items: [
      { key: 'iluo_qualifications', label: 'Matrix ILUO', endpoint: 'iluo_qualifications' },
    ],
  },
  {
    title: 'Ingeniería',
    icon: Wrench,
    items: [
      { key: 'materials', label: 'Materiales', endpoint: 'materials' },
      { key: 'material_norms', label: 'Normas Materiales', endpoint: 'material_norms' },
      { key: 'stamping_materials', label: 'Materiales Estampacion', endpoint: 'stamping_materials' },
      { key: 'coatings', label: 'Recubrimientos', endpoint: 'coatings' },
      { key: 'phase_types', label: 'Tipos de Fase', endpoint: 'phase_types' },
    ],
  },
  {
    title: 'Maquinaria',
    icon: Cog,
    items: [
      { key: 'machines', label: 'Maquinas', endpoint: 'machines' },
      { key: 'press_lines', label: 'Lineas de Prensa', endpoint: 'press_lines' },
      { key: 'workcenters', label: 'Centros de Trabajo', endpoint: 'workcenters' },
    ],
  },
  {
    title: 'Proveedores',
    icon: Truck,
    items: [
      { key: 'suppliers', label: 'Proveedores', endpoint: 'suppliers' },
      { key: 'supplier_services', label: 'Servicios Proveedor', endpoint: 'supplier_services' },
      { key: 'normalized_components', label: 'Componentes Normalizados', endpoint: 'normalized_components' },
    ],
  },
  {
    title: 'Unidades',
    icon: Ruler,
    items: [
      { key: 'units', label: 'Unidades de Medida', endpoint: 'units' },
      { key: 'currencies', label: 'Monedas', endpoint: 'currencies' },
    ],
  },
  {
    title: 'Plantillas',
    icon: FileText,
    items: [
      { key: 'doc_templates', label: 'Plantillas Documento', endpoint: 'doc_templates' },
      { key: 'checklist_templates', label: 'Checklists Mantenimiento', endpoint: 'checklist_templates' },
    ],
  },
  {
    title: 'Configuración',
    icon: Settings,
    items: [
      { key: 'standards', label: 'Standards Compliance', endpoint: 'standards' },
      { key: 'emission_factors', label: 'Factores Emision CO2', endpoint: 'emission_factors' },
    ],
  },
]

// Columns to hide from the table view (system/audit columns)
const HIDDEN_COLUMNS = new Set([
  'created_by', 'updated_by', 'created_at', 'updated_at',
  'deleted_at', 'deleted_by', 'row_version',
])

// Columns that should not be editable
const READONLY_COLUMNS = new Set([
  'id', 'created_at', 'updated_at', 'created_by', 'updated_by',
])

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

function formatCellValue(value: unknown, t: (key: string) => string): string {
  if (value === null || value === undefined) return '-'
  if (typeof value === 'boolean') return value ? t('common.yes') : t('common.no')
  if (typeof value === 'number') return value.toLocaleString('es-ES')
  const s = String(value)
  // ISO date detection
  if (/^\d{4}-\d{2}-\d{2}T/.test(s)) {
    try {
      return new Date(s).toLocaleDateString('es-ES', {
        year: 'numeric', month: '2-digit', day: '2-digit',
        hour: '2-digit', minute: '2-digit',
      })
    } catch { return s }
  }
  return s.length > 60 ? s.slice(0, 57) + '...' : s
}

function getInputType(colType: string): string {
  switch (colType.toLowerCase()) {
    case 'int': case 'bigint': case 'smallint': case 'tinyint':
    case 'decimal': case 'numeric': case 'float': case 'real': case 'money':
      return 'number'
    case 'bit':
      return 'checkbox'
    case 'date':
      return 'date'
    case 'datetime': case 'datetime2': case 'smalldatetime':
      return 'datetime-local'
    default:
      return 'text'
  }
}

// ---------------------------------------------------------------------------
// Component
// ---------------------------------------------------------------------------

export default function MasterData() {
  const { t } = useTranslation()

  // State
  const [selectedItem, setSelectedItem] = useState<MasterItem | null>(null)
  const [records, setRecords] = useState<Record<string, unknown>[]>([])
  const [columns, setColumns] = useState<ColumnInfo[]>([])
  const [loading, setLoading] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [searchTerm, setSearchTerm] = useState('')
  const [showInactive, setShowInactive] = useState(false)
  const [expandedSections, setExpandedSections] = useState<Set<string>>(
    () => new Set(MASTER_DATA_SECTIONS.map(s => s.title))
  )

  // Modal state
  const [modalOpen, setModalOpen] = useState(false)
  const [modalMode, setModalMode] = useState<'create' | 'edit'>('create')
  const [editingRecord, setEditingRecord] = useState<Record<string, unknown> | null>(null)
  const [formData, setFormData] = useState<Record<string, unknown>>({})
  const [saving, setSaving] = useState(false)
  const [saveError, setSaveError] = useState<string | null>(null)

  // Fetch data when selectedItem changes
  const fetchData = useCallback(async (item: MasterItem) => {
    setLoading(true)
    setError(null)
    try {
      const [dataRes, colsRes] = await Promise.all([
        api.get(`/master-data/${item.endpoint}`, {
          params: { search: searchTerm, show_inactive: showInactive },
        }),
        api.get(`/master-data/${item.endpoint}/columns/info`),
      ])
      setRecords(dataRes.data)
      setColumns(colsRes.data)
    } catch (err: unknown) {
      const msg = err instanceof Error ? err.message : t('masterData.errorLoadingData')
      setError(msg)
      setRecords([])
      setColumns([])
    } finally {
      setLoading(false)
    }
  }, [searchTerm, showInactive, t])

  useEffect(() => {
    if (selectedItem) {
      fetchData(selectedItem)
    }
  }, [selectedItem, fetchData])

  // Visible columns (filter out hidden ones)
  const visibleColumns = useMemo(() => {
    if (records.length === 0) return []
    const allKeys = Object.keys(records[0])
    return allKeys.filter(k => !HIDDEN_COLUMNS.has(k))
  }, [records])

  // Editable columns for the form
  const editableColumns = useMemo(() => {
    return columns.filter(c => !READONLY_COLUMNS.has(c.name) && !HIDDEN_COLUMNS.has(c.name))
  }, [columns])

  // Toggle section
  const toggleSection = (title: string) => {
    setExpandedSections(prev => {
      const next = new Set(prev)
      if (next.has(title)) next.delete(title)
      else next.add(title)
      return next
    })
  }

  // Open create modal
  const handleCreate = () => {
    setModalMode('create')
    setEditingRecord(null)
    const initial: Record<string, unknown> = {}
    editableColumns.forEach(c => {
      if (c.type === 'bit') initial[c.name] = true
      else initial[c.name] = ''
    })
    setFormData(initial)
    setSaveError(null)
    setModalOpen(true)
  }

  // Open edit modal
  const handleEdit = (record: Record<string, unknown>) => {
    setModalMode('edit')
    setEditingRecord(record)
    const initial: Record<string, unknown> = {}
    editableColumns.forEach(c => {
      initial[c.name] = record[c.name] ?? ''
    })
    setFormData(initial)
    setSaveError(null)
    setModalOpen(true)
  }

  // Save (create or update)
  const handleSave = async () => {
    if (!selectedItem) return
    setSaving(true)
    setSaveError(null)
    try {
      if (modalMode === 'create') {
        await api.post(`/master-data/${selectedItem.endpoint}`, formData)
      } else if (editingRecord) {
        const id = editingRecord.id
        await api.put(`/master-data/${selectedItem.endpoint}/${id}`, formData)
      }
      setModalOpen(false)
      fetchData(selectedItem)
    } catch (err: unknown) {
      const msg = err instanceof Error ? err.message : t('masterData.errorSaving')
      setSaveError(msg)
    } finally {
      setSaving(false)
    }
  }

  // Deactivate
  const handleDeactivate = async (record: Record<string, unknown>) => {
    if (!selectedItem) return
    if (!confirm(t('masterData.deactivate') + '?')) return
    try {
      await api.patch(`/master-data/${selectedItem.endpoint}/${record.id}/deactivate`)
      fetchData(selectedItem)
    } catch (err: unknown) {
      const msg = err instanceof Error ? err.message : 'Error'
      alert(msg)
    }
  }

  // Activate
  const handleActivate = async (record: Record<string, unknown>) => {
    if (!selectedItem) return
    try {
      await api.patch(`/master-data/${selectedItem.endpoint}/${record.id}/activate`)
      fetchData(selectedItem)
    } catch (err: unknown) {
      const msg = err instanceof Error ? err.message : 'Error'
      alert(msg)
    }
  }

  return (
    <div className="h-[calc(100vh-8rem)]">
      {/* Header */}
      <div className="flex items-center justify-between mb-4">
        <div className="flex items-center gap-3">
          <div className="w-10 h-10 bg-indigo-100 rounded-xl flex items-center justify-center">
            <Database size={20} className="text-indigo-600" />
          </div>
          <div>
            <h1 className="text-xl font-bold text-gray-800">{t('nav.masterData')}</h1>
            <p className="text-xs text-gray-600 dark:text-gray-300">
              {t('masterData.subtitle')}
            </p>
          </div>
        </div>
        {selectedItem && (
          <div className="flex items-center gap-2">
            <span className="text-xs text-gray-500 dark:text-gray-400">
              {records.length} {t('masterData.records')}
            </span>
          </div>
        )}
      </div>

      {/* Main layout: sidebar + content */}
      <div className="flex gap-4 h-[calc(100%-4rem)]">
        {/* Left sidebar - categories */}
        <div className="w-64 flex-shrink-0 bg-white rounded-xl border border-gray-200 overflow-y-auto">
          <div className="p-3 border-b border-gray-100">
            <h2 className="text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase tracking-wider">{t('masterData.categories')}</h2>
          </div>
          <div className="p-1.5">
            {MASTER_DATA_SECTIONS.map(section => {
              const SectionIcon = section.icon
              const isExpanded = expandedSections.has(section.title)
              return (
                <div key={section.title} className="mb-0.5">
                  <button
                    onClick={() => toggleSection(section.title)}
                    className="w-full flex items-center gap-2 px-2.5 py-2 rounded-lg hover:bg-gray-50 transition-colors"
                  >
                    <SectionIcon size={14} className="text-gray-500 dark:text-gray-400 flex-shrink-0" />
                    <span className="text-xs font-semibold text-gray-700 flex-1 text-left">{section.title}</span>
                    <ChevronRight size={12} className={clsx(
                      'text-gray-500 dark:text-gray-400 transition-transform',
                      isExpanded && 'rotate-90'
                    )} />
                  </button>
                  {isExpanded && (
                    <div className="ml-5 space-y-px">
                      {section.items.map(item => (
                        <button
                          key={item.key}
                          onClick={() => {
                            setSelectedItem(item)
                            setSearchTerm('')
                          }}
                          className={clsx(
                            'w-full text-left px-2.5 py-1.5 rounded-lg text-xs transition-colors',
                            selectedItem?.key === item.key
                              ? 'bg-indigo-50 text-indigo-700 font-medium'
                              : 'text-gray-600 hover:bg-gray-50 hover:text-gray-800'
                          )}
                        >
                          {item.label}
                        </button>
                      ))}
                    </div>
                  )}
                </div>
              )
            })}
          </div>
        </div>

        {/* Right panel - data table */}
        <div className="flex-1 bg-white rounded-xl border border-gray-200 flex flex-col min-w-0 overflow-hidden">
          {!selectedItem ? (
            <div className="flex-1 flex items-center justify-center text-gray-500 dark:text-gray-400">
              <div className="text-center">
                <Database size={48} className="mx-auto mb-3 opacity-30" />
                <p className="text-sm">{t('masterData.selectTable')}</p>
              </div>
            </div>
          ) : (
            <>
              {/* Toolbar */}
              <div className="flex items-center justify-between px-4 py-3 border-b border-gray-100">
                <div className="flex items-center gap-3">
                  <h3 className="text-sm font-bold text-gray-800">{selectedItem.label}</h3>
                  <span className="text-[10px] text-gray-500 dark:text-gray-400 font-mono bg-gray-50 px-1.5 py-0.5 rounded">
                    {selectedItem.endpoint}
                  </span>
                </div>
                <div className="flex items-center gap-2">
                  {/* Search */}
                  <div className="relative">
                    <Search size={14} className="absolute left-2.5 top-1/2 -translate-y-1/2 text-gray-500 dark:text-gray-400" />
                    <input
                      type="text"
                      placeholder={t('masterData.buscar')}
                      value={searchTerm}
                      onChange={(e) => setSearchTerm(e.target.value)}
                      onKeyDown={(e) => { if (e.key === 'Enter' && selectedItem) fetchData(selectedItem) }}
                      className="pl-8 pr-3 py-1.5 text-xs border border-gray-200 rounded-lg focus:outline-none focus:ring-1 focus:ring-indigo-300 w-48"
                    />
                  </div>
                  {/* Show inactive toggle */}
                  <label className="flex items-center gap-1.5 text-xs text-gray-600 dark:text-gray-300 cursor-pointer">
                    <input
                      type="checkbox"
                      checked={showInactive}
                      onChange={(e) => setShowInactive(e.target.checked)}
                      className="rounded border-gray-300 text-indigo-600 focus:ring-indigo-500"
                    />
                    {t('masterData.showInactive')}
                  </label>
                  {/* Create button */}
                  <button
                    onClick={handleCreate}
                    className="flex items-center gap-1.5 px-3 py-1.5 bg-indigo-600 text-white rounded-lg hover:bg-indigo-700 transition-colors text-xs font-medium"
                  >
                    <Plus size={14} />
                    {t('common.new')}
                  </button>
                </div>
              </div>

              {/* Table content */}
              <div className="flex-1 overflow-auto">
                {loading ? (
                  <div className="flex items-center justify-center py-20">
                    <Loader2 size={24} className="animate-spin text-indigo-400" />
                    <span className="ml-2 text-sm text-gray-600 dark:text-gray-300">{t('common.loading')}</span>
                  </div>
                ) : error ? (
                  <div className="flex items-center justify-center py-20">
                    <AlertTriangle size={20} className="text-amber-500 mr-2" />
                    <span className="text-sm text-red-600">{error}</span>
                  </div>
                ) : records.length === 0 ? (
                  <div className="flex items-center justify-center py-20 text-gray-500 dark:text-gray-400">
                    <p className="text-sm">{t('masterData.noRecords')}</p>
                  </div>
                ) : (
                  <table className="w-full text-xs">
                    <thead>
                      <tr className="bg-gray-50 border-b border-gray-100">
                        {visibleColumns.map(col => (
                          <th key={col} className="px-3 py-2 text-left font-semibold text-gray-600 whitespace-nowrap">
                            {col}
                          </th>
                        ))}
                        <th className="px-3 py-2 text-right font-semibold text-gray-600 w-24">{t('common.actions')}</th>
                      </tr>
                    </thead>
                    <tbody>
                      {records.map((record, idx) => {
                        const isActive = record.is_active !== 0 && record.is_active !== false
                        return (
                          <tr
                            key={String(record.id ?? idx)}
                            className={clsx(
                              'border-b border-gray-50 hover:bg-gray-50/50 transition-colors',
                              !isActive && 'opacity-50 bg-red-50/30'
                            )}
                          >
                            {visibleColumns.map(col => (
                              <td key={col} className="px-3 py-2 whitespace-nowrap text-gray-700 max-w-xs truncate">
                                {col === 'is_active' ? (
                                  record[col] ? (
                                    <span className="inline-flex items-center gap-1 text-green-600">
                                      <CheckCircle size={12} /> {t('common.active')}
                                    </span>
                                  ) : (
                                    <span className="inline-flex items-center gap-1 text-red-500">
                                      <XCircle size={12} /> {t('common.inactive')}
                                    </span>
                                  )
                                ) : (
                                  formatCellValue(record[col], t)
                                )}
                              </td>
                            ))}
                            <td className="px-3 py-2 text-right whitespace-nowrap">
                              <div className="flex items-center justify-end gap-1">
                                <button
                                  onClick={() => handleEdit(record)}
                                  className="p-1 hover:bg-indigo-50 rounded text-indigo-600"
                                  title={t('masterData.editar')}
                                >
                                  <Edit2 size={13} />
                                </button>
                                {isActive ? (
                                  <button
                                    onClick={() => handleDeactivate(record)}
                                    className="p-1 hover:bg-red-50 rounded text-red-500"
                                    title={t('masterData.deactivate')}
                                  >
                                    <XCircle size={13} />
                                  </button>
                                ) : (
                                  <button
                                    onClick={() => handleActivate(record)}
                                    className="p-1 hover:bg-green-50 rounded text-green-600"
                                    title={t('masterData.reactivate')}
                                  >
                                    <CheckCircle size={13} />
                                  </button>
                                )}
                              </div>
                            </td>
                          </tr>
                        )
                      })}
                    </tbody>
                  </table>
                )}
              </div>
            </>
          )}
        </div>
      </div>

      {/* Edit/Create Modal */}
      <Modal
        isOpen={modalOpen}
        onClose={() => setModalOpen(false)}
        title={modalMode === 'create' ? `${t('masterData.newRecord')} - ${selectedItem?.label ?? ''}` : `${t('common.edit')} - ${selectedItem?.label ?? ''}`}
        size="lg"
        footer={
          <div className="flex items-center justify-between w-full">
            <div>
              {saveError && (
                <span className="text-xs text-red-600">{saveError}</span>
              )}
            </div>
            <div className="flex items-center gap-2">
              <Button onClick={() => setModalOpen(false)}>
                {t('common.cancel')}
              </Button>
              <button
                onClick={handleSave}
                disabled={saving}
                className="flex items-center gap-1.5 px-4 py-2 bg-indigo-600 text-white rounded-lg hover:bg-indigo-700 disabled:opacity-50 transition-colors text-sm font-medium"
              >
                {saving && <Loader2 size={14} className="animate-spin" />}
                {modalMode === 'create' ? t('common.create') : t('common.save')}
              </button>
            </div>
          </div>
        }
      >
        <div className="space-y-3 max-h-[60vh] overflow-y-auto pr-1">
          {editableColumns.length === 0 ? (
            <p className="text-sm text-gray-600 dark:text-gray-300">{t('masterData.loadingFields')}</p>
          ) : (
            editableColumns.map(col => {
              const inputType = getInputType(col.type)
              const isCheckbox = inputType === 'checkbox'
              return (
                <div key={col.name} className={clsx('flex', isCheckbox ? 'items-center gap-3' : 'flex-col gap-1')}>
                  <label className={clsx(
                    'text-xs font-medium text-gray-700',
                    isCheckbox && 'order-2'
                  )}>
                    {col.name}
                    {col.nullable === 'NO' && <span className="text-red-500 ml-0.5">*</span>}
                    <span className="text-[10px] text-gray-500 dark:text-gray-400 ml-1.5 font-normal">{col.type}</span>
                  </label>
                  {isCheckbox ? (
                    <input
                      type="checkbox"
                      checked={Boolean(formData[col.name])}
                      onChange={(e) => setFormData(prev => ({ ...prev, [col.name]: e.target.checked ? 1 : 0 }))}
                      className="rounded border-gray-300 text-indigo-600 focus:ring-indigo-500"
                    />
                  ) : (
                    <input
                      type={inputType}
                      value={String(formData[col.name] ?? '')}
                      onChange={(e) => setFormData(prev => ({
                        ...prev,
                        [col.name]: inputType === 'number' ? (e.target.value === '' ? '' : Number(e.target.value)) : e.target.value
                      }))}
                      maxLength={col.max_length ?? undefined}
                      className="px-3 py-1.5 text-xs border border-gray-200 rounded-lg focus:outline-none focus:ring-1 focus:ring-indigo-300"
                      placeholder={col.name}
                    />
                  )}
                </div>
              )
            })
          )}
        </div>
      </Modal>
    </div>
  )
}
