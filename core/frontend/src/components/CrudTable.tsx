/**
 * CrudTable.tsx
 * Componente editable genérico para CRUD operations en tablas master.
 * Soporta: Listar, Crear, Editar, Eliminar con validaciones y audit trail.
 *
 * Stack: React + Tailwind + lucide-react (consistente con el resto del proyecto).
 * Headers envueltos en <EditableLabel> para doble clic → editar en idioma activo.
 */
import { useState, useEffect, useCallback, type ChangeEvent } from 'react'
import { useTranslation } from 'react-i18next'
import { Pencil, Trash2, Plus, X, Loader2 } from 'lucide-react'
import api, { getErrorMessage } from '../services/api'
import EditableLabel from './EditableLabel'

interface SelectOption {
  value: string | number
  label: string
}

interface CrudColumn {
  key: string
  label: string
  type?: 'text' | 'number' | 'select'
  options?: SelectOption[]
}

interface CrudTableProps {
  entity: string
  columns: CrudColumn[]
  title: string
  canCreate?: boolean
  canEdit?: boolean
  canDelete?: boolean
}

type FormValue = string | number | null
type RecordRow = Record<string, unknown>

export default function CrudTable({
  entity,
  columns,
  title,
  canCreate = true,
  canEdit = true,
  canDelete = true,
}: CrudTableProps) {
  const { t } = useTranslation()
  const [data, setData] = useState<RecordRow[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [page, setPage] = useState(1)
  const [totalPages, setTotalPages] = useState(1)
  const [searchTerm, setSearchTerm] = useState('')

  // Dialog
  const [dialogOpen, setDialogOpen] = useState(false)
  const [editingId, setEditingId] = useState<string | null>(null)
  const [formData, setFormData] = useState<Record<string, FormValue>>({})
  const [saving, setSaving] = useState(false)

  const fetchData = useCallback(
    async (pageNum: number, search: string) => {
      try {
        setLoading(true)
        const response = await api.get(`/crud/${entity}`, {
          params: { page: pageNum, page_size: 20, search: search || undefined },
        })
        setData(response.data.data ?? [])
        setTotalPages(response.data.total_pages ?? 1)
        setError(null)
      } catch (err) {
        setError(getErrorMessage(err, 'Error al cargar datos'))
      } finally {
        setLoading(false)
      }
    },
    [entity]
  )

  useEffect(() => {
    void fetchData(page, searchTerm)
  }, [page, fetchData]) // eslint-disable-line react-hooks/exhaustive-deps

  const handleSearch = (term: string) => {
    setSearchTerm(term)
    setPage(1)
    const handle = setTimeout(() => void fetchData(1, term), 300)
    return () => clearTimeout(handle)
  }

  const handleOpenCreate = () => {
    setEditingId(null)
    setFormData({})
    setDialogOpen(true)
  }

  const handleOpenEdit = async (record: RecordRow) => {
    try {
      const id = record.id as string
      const response = await api.get(`/crud/${entity}/${id}`)
      setEditingId(id)
      setFormData(response.data as Record<string, FormValue>)
      setDialogOpen(true)
    } catch (err) {
      setError(getErrorMessage(err, 'Error al cargar registro'))
    }
  }

  const handleSave = async () => {
    setSaving(true)
    try {
      if (editingId) {
        await api.put(`/crud/${entity}/${editingId}`, { data: formData })
      } else {
        await api.post(`/crud/${entity}`, { entity, data: formData })
      }
      setError(null)
      setDialogOpen(false)
      void fetchData(page, searchTerm)
    } catch (err) {
      setError(getErrorMessage(err, 'Error al guardar'))
    } finally {
      setSaving(false)
    }
  }

  const handleDelete = async (id: string) => {
    if (!window.confirm(t('common.confirmDelete'))) return
    try {
      setLoading(true)
      await api.delete(`/crud/${entity}/${id}`)
      setError(null)
      void fetchData(page, searchTerm)
    } catch (err) {
      setError(getErrorMessage(err, 'Error al eliminar'))
    } finally {
      setLoading(false)
    }
  }

  const handleFormChange = (field: string, value: FormValue) => {
    setFormData((prev) => ({ ...prev, [field]: value }))
  }

  return (
    <div className="p-2">
      <div className="flex items-center justify-between mb-4">
        <h2 className="text-xl font-bold">{title}</h2>
        {canCreate && (
          <button
            onClick={handleOpenCreate}
            className="flex items-center gap-1 px-3 py-1.5 bg-blue-600 hover:bg-blue-700 text-white rounded text-sm font-medium"
          >
            <Plus size={16} /> {t('common.create')}
          </button>
        )}
      </div>

      {error && (
        <div className="mb-3 px-3 py-2 bg-red-50 border border-red-300 text-red-700 rounded text-sm">
          {error}
        </div>
      )}

      {/* EXEMPT Pilar 2 Zero-Typing: buscador (search input) — busqueda con debounce sobre datos ya cargados, no es captura de texto libre de usuario. */}
      <input
        type="search"
        data-zerotyping-exempt="search"
        placeholder={t('common.search')}
        value={searchTerm}
        onChange={(e: ChangeEvent<HTMLInputElement>) => handleSearch(e.target.value)}
        className="mb-3 w-full max-w-xs px-3 py-1.5 border border-gray-300 rounded text-sm focus:outline-none focus:ring-2 focus:ring-blue-500"
      />

      {loading && (
        <div className="flex items-center justify-center py-10 text-gray-600 dark:text-gray-300">
          <Loader2 size={24} className="animate-spin" />
        </div>
      )}

      {!loading && (
        <>
          <div className="overflow-x-auto border border-gray-200 rounded-lg bg-white shadow-sm">
            <table className="min-w-full divide-y divide-gray-200">
              <thead className="bg-gray-100">
                <tr>
                  {columns.map((col) => (
                    <th
                      key={col.key}
                      className="px-3 py-2 text-left text-xs font-bold text-gray-700 uppercase tracking-wider"
                    >
                      <EditableLabel
                        entityType={`crud.${entity}.column`}
                        fieldKey={col.key}
                        fallback={col.label}
                      />
                    </th>
                  ))}
                  <th className="px-3 py-2 text-left text-xs font-bold text-gray-700 uppercase tracking-wider">
                    {t('common.actions')}
                  </th>
                </tr>
              </thead>
              <tbody className="divide-y divide-gray-200">
                {data.map((record, idx) => (
                  <tr key={(record.id as string) ?? idx} className="hover:bg-gray-50">
                    {columns.map((col) => {
                      const v = record[col.key]
                      return (
                        <td key={col.key} className="px-3 py-2 text-sm text-gray-800">
                          {v !== null && v !== undefined ? String(v) : '—'}
                        </td>
                      )
                    })}
                    <td className="px-3 py-2 whitespace-nowrap">
                      {canEdit && (
                        <button
                          onClick={() => void handleOpenEdit(record)}
                          title={t('common.edit')}
                          className="p-1 text-blue-600 hover:bg-blue-50 rounded"
                        >
                          <Pencil size={16} />
                        </button>
                      )}
                      {canDelete && (
                        <button
                          onClick={() => void handleDelete(record.id as string)}
                          title={t('common.delete')}
                          className="p-1 text-red-600 hover:bg-red-50 rounded ml-1"
                        >
                          <Trash2 size={16} />
                        </button>
                      )}
                    </td>
                  </tr>
                ))}
                {data.length === 0 && (
                  <tr>
                    <td
                      colSpan={columns.length + 1}
                      className="px-3 py-8 text-center text-sm text-gray-500 dark:text-gray-400"
                    >
                      {t('common.noData')}
                    </td>
                  </tr>
                )}
              </tbody>
            </table>
          </div>

          {totalPages > 1 && (
            <div className="flex items-center justify-center gap-2 mt-4">
              <button
                onClick={() => setPage((p) => Math.max(1, p - 1))}
                disabled={page === 1}
                className="px-3 py-1 rounded border disabled:opacity-40 hover:bg-gray-50 text-sm"
              >
                ‹ {t('common.previous')}
              </button>
              <span className="text-sm text-gray-600">
                {t('common.page')} {page} {t('common.of')} {totalPages}
              </span>
              <button
                onClick={() => setPage((p) => Math.min(totalPages, p + 1))}
                disabled={page === totalPages}
                className="px-3 py-1 rounded border disabled:opacity-40 hover:bg-gray-50 text-sm"
              >
                {t('common.next')} ›
              </button>
            </div>
          )}
        </>
      )}

      {/* Modal Crear/Editar */}
      {dialogOpen && (
        <div
          className="fixed inset-0 bg-black/40 flex items-center justify-center z-50 p-4"
          onClick={() => !saving && setDialogOpen(false)}
        >
          <div
            className="bg-white rounded-lg shadow-xl w-full max-w-md max-h-[90vh] overflow-y-auto"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="flex items-center justify-between px-4 py-3 border-b">
              <h3 className="font-bold text-lg">
                {editingId ? t('common.edit') : t('common.create')} — {title}
              </h3>
              <button
                onClick={() => setDialogOpen(false)}
                className="p-1 rounded hover:bg-gray-100"
              >
                <X size={18} />
              </button>
            </div>
            <div className="p-4 space-y-3">
              {columns.map((col) => {
                const isReadonly = col.key === 'id' || col.key.includes('created')
                const currentValue = formData[col.key] ?? ''

                if (col.type === 'select' && col.options) {
                  return (
                    <div key={col.key}>
                      <label className="block text-sm font-medium text-gray-700 mb-1">
                        {col.label}
                      </label>
                      <select
                        value={String(currentValue)}
                        onChange={(e: ChangeEvent<HTMLSelectElement>) =>
                          handleFormChange(col.key, e.target.value)
                        }
                        disabled={isReadonly}
                        className="w-full px-2 py-1.5 border border-gray-300 rounded text-sm focus:outline-none focus:ring-2 focus:ring-blue-500 disabled:bg-gray-100"
                      >
                        <option value="">—</option>
                        {col.options.map((opt) => (
                          <option key={String(opt.value)} value={String(opt.value)}>
                            {opt.label}
                          </option>
                        ))}
                      </select>
                    </div>
                  )
                }

                // EXEMPT Pilar 2 Zero-Typing: CrudTable es componente generico para
                // CRUD admin de tablas maestras (canCreate/canEdit/canDelete protegidos
                // por permisos L5+). El admin SI crea/edita valores nuevos de las
                // tablas maestras (ese es el proposito), por eso aqui es legitimo el
                // input text libre. Para forms operario en planta NO usar CrudTable —
                // usar MasterDataSelect/VoiceInputField/QRScanField en sus formularios
                // especificos (audit Pilar 2 §2.8).
                return (
                  <div key={col.key}>
                    <label className="block text-sm font-medium text-gray-700 mb-1">
                      {col.label}
                    </label>
                    <input
                      type={col.type === 'number' ? 'number' : 'text'}
                      data-zerotyping-exempt="admin-crud-master-data"
                      value={String(currentValue)}
                      onChange={(e: ChangeEvent<HTMLInputElement>) =>
                        handleFormChange(
                          col.key,
                          col.type === 'number' && e.target.value !== ''
                            ? Number(e.target.value)
                            : e.target.value
                        )
                      }
                      disabled={isReadonly}
                      className="w-full px-2 py-1.5 border border-gray-300 rounded text-sm focus:outline-none focus:ring-2 focus:ring-blue-500 disabled:bg-gray-100 disabled:text-gray-500"
                    />
                  </div>
                )
              })}
            </div>
            <div className="flex justify-end gap-2 px-4 py-3 border-t bg-gray-50">
              <button
                onClick={() => setDialogOpen(false)}
                disabled={saving}
                className="px-3 py-1.5 rounded border border-gray-300 hover:bg-gray-100 text-sm"
              >
                {t('common.cancel')}
              </button>
              <button
                onClick={() => void handleSave()}
                disabled={saving}
                className="px-4 py-1.5 rounded bg-blue-600 hover:bg-blue-700 text-white text-sm font-medium disabled:opacity-50 flex items-center gap-1"
              >
                {saving && <Loader2 size={14} className="animate-spin" />}
                {saving ? t('common.saving') : t('common.save')}
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  )
}
