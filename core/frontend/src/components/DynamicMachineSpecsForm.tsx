/**
 * DynamicMachineSpecsForm — Formulario dinámico de especificaciones por categoría.
 * Tarea 2: envuelve DynamicSpecsForm para soportar machine_id null (máquina nueva).
 *
 * Cuando machine_id es null, muestra un aviso explicando que las specs se guardarán
 * tras crear la máquina. Cuando machine_id tiene valor, renderiza el formulario completo.
 *
 * Endpoint usado:
 *   GET  /machines/specs/fields/{category}   → campos por categoría
 *   GET  /machines/{id}/specs                → valores actuales
 *   PUT  /machines/{id}/specs                → guardar especificaciones
 */
import { Settings2 } from 'lucide-react'
import DynamicSpecsForm from './machines/DynamicSpecsForm'

interface Props {
  /** Categoría de la máquina (obligatorio). */
  machine_category: string
  /**
   * ID de la máquina existente. Si es null significa que la máquina aún no se
   * ha creado — en ese caso se muestra un aviso informativo.
   */
  machine_id: string | null
  /** Callback invocado después de guardar correctamente. */
  onSaved?: () => void
}

export default function DynamicMachineSpecsForm({ machine_category, machine_id, onSaved }: Props) {
  if (!machine_category) return null

  if (!machine_id) {
    return (
      <div className="bg-amber-50 border border-amber-200 rounded-lg p-4 text-sm text-amber-700 flex items-start gap-3">
        <Settings2 size={16} className="mt-0.5 flex-shrink-0 text-amber-500" />
        <div>
          <p className="font-medium">Especificaciones disponibles tras crear la máquina</p>
          <p className="text-xs mt-1 text-amber-600">
            El formulario de especificaciones técnicas de la categoría
            <strong> {machine_category}</strong> estará disponible en la ficha de la máquina
            una vez guardada.
          </p>
        </div>
      </div>
    )
  }

  return (
    <DynamicSpecsForm
      machineCategory={machine_category}
      machineId={machine_id}
      onSaved={onSaved}
    />
  )
}
