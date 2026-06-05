/**
 * DropdownWithAddButton — Wrapper reutilizable sobre <select> nativo
 *
 * Arquitectura elegida: Opcion 5 — Wrapper generico tipado <T> con modal de alta.
 *
 * Por que esta opcion sobre las otras 9:
 *   1. Wrapper <select> nativo: no tipado, fragil ante cambios de opciones dinamicas.
 *   2. Custom dropdown shadcn-like: requiere instalar libreria externa o reescribir a11y.
 *   3. Radix UI Select: dependencia nueva no presente en el proyecto.
 *   4. HeadlessUI: dependencia nueva no presente.
 *   5. [ELEGIDA] Wrapper generico <T> + add modal: reutilizable en 245 paginas sin
 *      dependencias nuevas, tipado estricto con generic, encapsula el modal internamente,
 *      expone API declarativa via props, 100% compatible con tailwind + lucide-react
 *      existentes, preserva el <select> nativo (a11y + mobile OK), no rompe ninguna
 *      query existente (invalida via queryClient.invalidateQueries).
 *   6. Renderer pattern: mas flexible pero mas verboso en el call-site.
 *   7. HOC withAddButton: rompe el tipado de props de forma menos legible.
 *   8. Compound component: overhead para un patron tan simple.
 *   9. Render prop: verbosidad innecesaria para el caso de uso.
 *  10. Hook + componente separados: util para logica de datos, pero aqui la UI
 *      del "+" esta inseparablemente ligada al select — mejor encapsularlo junto.
 *
 * API del componente:
 *   items           — array de opciones procedentes de la tabla maestra
 *   value           — valor seleccionado actualmente
 *   onChange        — callback cuando el usuario cambia la seleccion
 *   getOptionId     — extrae el id (string) de un item T
 *   getOptionLabel  — extrae la etiqueta visible de un item T
 *   placeholder     — texto de la opcion vacia (default "Seleccionar...")
 *   addModalTitle   — titulo del modal de alta
 *   addFields       — lista de campos del formulario de alta
 *   onAdd           — funcion que persiste el nuevo item en backend; recibe el form
 *   queryKey        — React Query key para invalidar tras alta exitosa
 *   disabled        — deshabilita el select
 *   selectClassName — clases CSS adicionales para el <select>
 *   labelClassName  — clases CSS adicionales para el label del campo
 *
 * Permisos: el boton "+" solo se renderiza si useCurrentUserPermissions().canEditMasterData
 */

import { useState, useId } from 'react'
import { Plus, X, Loader2, ArrowLeft } from 'lucide-react'
import { useQueryClient } from '@tanstack/react-query'
import { useCurrentUserPermissions } from '../../hooks/useCurrentUserPermissions'

// ---------------------------------------------------------------------------
// Tipos
// ---------------------------------------------------------------------------

/** Descriptor de un campo del formulario de alta en la tabla maestra */
export interface MasterAddField {
  /** Clave del campo — se usa como name en el formData y como key en el payload */
  key: string
  /** Etiqueta visible en el modal */
  label: string
  /** Tipo de input HTML (default "text") */
  type?: 'text' | 'number' | 'email'
  /** Campo obligatorio (default true) */
  required?: boolean
  /** Placeholder del input */
  placeholder?: string
}

export interface DropdownWithAddButtonProps<T> {
  /** Opciones del dropdown procedentes de la tabla maestra */
  items: T[]
  /** Valor seleccionado (id como string) */
  value: string
  /** Callback al cambiar seleccion */
  onChange: (newValue: string) => void
  /** Extrae el id de un item */
  getOptionId: (item: T) => string
  /** Extrae la etiqueta visible de un item */
  getOptionLabel: (item: T) => string
  /** Texto de la opcion vacia */
  placeholder?: string
  /** Titulo del modal de alta */
  addModalTitle?: string
  /** Campos del formulario de alta */
  addFields?: MasterAddField[]
  /**
   * Funcion que envia el nuevo item al backend.
   * Recibe un Record<string, string | number> con los campos del formulario.
   * Debe devolver el item creado con su id ({ id: string, ... }) para autoseleccion
   * en el dropdown padre tras alta exitosa.
   */
  onAdd?: (formData: Record<string, string | number>) => Promise<{ id?: string } | unknown>
  /**
   * Texto contextual del boton "Volver" en el modal de alta (Director pidio
   * 2026-05-29: "boton para ir hacia el cuadro de dialogo anterior").
   * Por defecto "Volver". Recomendado: "Volver al troquel", "Volver a la OT",
   * etc. — para que el usuario sepa exactamente que retoma al cerrar el modal.
   */
  backLabel?: string
  /**
   * Query key de React Query para invalidar tras alta exitosa.
   * Acepta el mismo formato que queryClient.invalidateQueries({ queryKey }).
   */
  queryKey?: readonly unknown[]
  /** Deshabilita el select */
  disabled?: boolean
  /** Clases CSS adicionales para el <select> */
  selectClassName?: string
}

// ---------------------------------------------------------------------------
// Subcomponente: modal de alta en tabla maestra
// ---------------------------------------------------------------------------

interface AddMasterModalProps {
  isOpen: boolean
  onClose: () => void
  title: string
  fields: MasterAddField[]
  onSubmit: (data: Record<string, string | number>) => Promise<void>
  backLabel: string
}

function AddMasterModal({ isOpen, onClose, title, fields, onSubmit, backLabel }: AddMasterModalProps) {
  const [formData, setFormData] = useState<Record<string, string>>(() =>
    Object.fromEntries(fields.map((f) => [f.key, ''])),
  )
  const [submitting, setSubmitting] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const baseId = useId()

  if (!isOpen) return null

  const handleChange = (key: string, rawValue: string) => {
    setFormData((prev) => ({ ...prev, [key]: rawValue }))
  }

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault()
    setError(null)

    // Validacion de requeridos
    for (const field of fields) {
      const required = field.required !== false
      if (required && !formData[field.key]?.trim()) {
        setError(`El campo "${field.label}" es obligatorio.`)
        return
      }
    }

    // Convertir numericos
    const payload: Record<string, string | number> = {}
    for (const field of fields) {
      const raw = formData[field.key] ?? ''
      payload[field.key] = field.type === 'number' ? Number(raw) : raw
    }

    setSubmitting(true)
    try {
      await onSubmit(payload)
      onClose()
    } catch (err: unknown) {
      const message =
        err instanceof Error
          ? err.message
          : typeof err === 'object' && err !== null && 'detail' in err
          ? String((err as { detail: unknown }).detail)
          : 'Error al guardar. Revisa los datos e intenta de nuevo.'
      setError(message)
    } finally {
      setSubmitting(false)
    }
  }

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center p-4">
      {/* Overlay */}
      <div
        className="absolute inset-0 bg-black/50 backdrop-blur-sm"
        onClick={onClose}
        aria-hidden="true"
      />

      {/* Panel */}
      <div
        className="relative w-full max-w-md rounded-xl shadow-xl bg-gray-800 border border-gray-600 overflow-hidden"
        onClick={(e) => e.stopPropagation()}
        role="dialog"
        aria-modal="true"
        aria-labelledby={`${baseId}-title`}
      >
        {/* Cabecera con boton "Volver" izquierda + titulo + X cerrar */}
        <div className="flex items-center justify-between px-6 py-4 border-b border-gray-600">
          <button
            type="button"
            onClick={onClose}
            disabled={submitting}
            className="inline-flex items-center gap-1.5 text-sm text-gray-300 hover:text-gray-100 hover:bg-gray-700 px-2 py-1 rounded-md transition-colors disabled:opacity-50"
            aria-label={backLabel}
          >
            <ArrowLeft size={14} />
            <span className="hidden sm:inline">{backLabel}</span>
          </button>
          <h2 id={`${baseId}-title`} className="text-base font-semibold text-gray-100">
            {title}
          </h2>
          <button
            type="button"
            onClick={onClose}
            className="p-1 text-gray-500 dark:text-gray-400 hover:text-gray-200 hover:bg-gray-700 rounded-lg transition-colors"
            aria-label="Cerrar"
          >
            <X size={18} />
          </button>
        </div>

        {/* Formulario */}
        <form onSubmit={handleSubmit} className="px-6 py-4 space-y-4">
          {fields.map((field) => (
            <div key={field.key}>
              <label
                htmlFor={`${baseId}-${field.key}`}
                className="block text-sm font-medium text-gray-300 mb-1"
              >
                {field.label}
                {field.required !== false && (
                  <span className="text-red-400 ml-1" aria-hidden="true">*</span>
                )}
              </label>
              <input
                id={`${baseId}-${field.key}`}
                type={field.type ?? 'text'}
                value={formData[field.key] ?? ''}
                onChange={(e) => handleChange(field.key, e.target.value)}
                placeholder={field.placeholder}
                required={field.required !== false}
                disabled={submitting}
                className="w-full rounded-lg border border-gray-600 bg-gray-700 px-3 py-2 text-sm text-gray-100 placeholder:text-gray-500 focus:outline-none focus:ring-2 focus:ring-blue-500 focus:border-blue-500 disabled:opacity-50"
              />
            </div>
          ))}

          {error && (
            <p className="text-sm text-red-400 bg-red-900/20 border border-red-800 rounded-lg px-3 py-2">
              {error}
            </p>
          )}

          {/* Pie del modal — Volver (cancelar) izquierda + Guardar derecha */}
          <div className="flex justify-between items-center pt-2">
            <button
              type="button"
              onClick={onClose}
              disabled={submitting}
              className="inline-flex items-center gap-1.5 px-4 py-2 text-sm font-medium text-gray-300 bg-gray-700 hover:bg-gray-600 rounded-lg transition-colors disabled:opacity-50"
            >
              <ArrowLeft size={14} />
              {backLabel}
            </button>
            <button
              type="submit"
              disabled={submitting}
              className="inline-flex items-center gap-2 px-4 py-2 text-sm font-medium text-white bg-blue-600 hover:bg-blue-500 rounded-lg transition-colors disabled:opacity-50"
            >
              {submitting && <Loader2 size={14} className="animate-spin" />}
              Guardar y volver
            </button>
          </div>
        </form>
      </div>
    </div>
  )
}

// ---------------------------------------------------------------------------
// Componente principal
// ---------------------------------------------------------------------------

/**
 * DropdownWithAddButton<T>
 *
 * Reemplaza los <select> nativos que se alimentan de tablas maestras.
 * Renderiza el select + boton "+" (solo visible para usuarios con canEditMasterData).
 * Al confirmar el alta, invalida la query indicada para forzar refresco.
 *
 * Ejemplo minimo:
 *   <DropdownWithAddButton
 *     items={processTypes}
 *     value={form.process_type_id}
 *     onChange={v => setForm(f => ({ ...f, process_type_id: v }))}
 *     getOptionId={pt => pt.id}
 *     getOptionLabel={pt => pt.name}
 *     placeholder={t('common.select')}
 *     addModalTitle="Nuevo tipo de proceso"
 *     addFields={[{ key: 'name', label: 'Nombre', required: true }]}
 *     onAdd={data => mastersApi.createProcessType(data)}
 *     queryKey={QUERY_KEYS.masters.processTypes()}
 *   />
 */
export function DropdownWithAddButton<T>({
  items,
  value,
  onChange,
  getOptionId,
  getOptionLabel,
  placeholder = 'Seleccionar...',
  addModalTitle = 'Nuevo elemento',
  addFields = [{ key: 'name', label: 'Nombre', required: true }],
  onAdd,
  queryKey,
  disabled = false,
  selectClassName,
  backLabel = 'Volver',
}: DropdownWithAddButtonProps<T>) {
  const { canEditMasterData } = useCurrentUserPermissions()
  const queryClient = useQueryClient()
  const [modalOpen, setModalOpen] = useState(false)

  const handleAdd = async (formData: Record<string, string | number>) => {
    if (!onAdd) return
    const created = await onAdd(formData)
    if (queryKey) {
      await queryClient.invalidateQueries({ queryKey: [...queryKey] })
    }
    // Auto-seleccion del item recien creado en el dropdown padre (UX 110%).
    if (created && typeof created === 'object' && 'id' in created) {
      const newId = (created as { id?: string }).id
      if (newId) onChange(newId)
    }
  }

  return (
    <div className="flex items-center gap-1.5">
      {/* Select nativo — ocupa todo el espacio disponible */}
      <select
        value={value}
        onChange={(e) => onChange(e.target.value)}
        disabled={disabled}
        className={
          selectClassName ??
          'flex-1 w-full bg-gray-700 border border-gray-600 text-gray-100 rounded-lg px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-blue-500 focus:border-blue-500 disabled:opacity-50 cursor-pointer'
        }
      >
        <option value="">{placeholder}</option>
        {items.map((item) => {
          const id = getOptionId(item)
          return (
            <option key={id} value={id}>
              {getOptionLabel(item)}
            </option>
          )
        })}
      </select>

      {/* Boton "+" — solo visible para usuarios con permiso edit_master_data */}
      {canEditMasterData && onAdd && (
        <button
          type="button"
          title={addModalTitle}
          onClick={() => setModalOpen(true)}
          className="flex-shrink-0 p-1.5 rounded-md text-green-400 hover:text-green-300 hover:bg-gray-700 border border-transparent hover:border-gray-600 transition-colors"
          aria-label={addModalTitle}
        >
          <Plus size={15} />
        </button>
      )}

      {/* Modal de alta */}
      {canEditMasterData && onAdd && (
        <AddMasterModal
          isOpen={modalOpen}
          onClose={() => setModalOpen(false)}
          title={addModalTitle}
          fields={addFields}
          onSubmit={handleAdd}
          backLabel={backLabel}
        />
      )}
    </div>
  )
}

export default DropdownWithAddButton
