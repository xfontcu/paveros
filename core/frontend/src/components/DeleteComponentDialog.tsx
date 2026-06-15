import { useState } from 'react'
import { AlertTriangle, Loader, AlertCircle } from 'lucide-react'
import Modal from './ui/Modal'

interface Component {
  id: string
  position_code: string
  component_category?: string
  material_name?: string
}

interface Props {
  isOpen: boolean
  onClose: () => void
  component: Component | null
  onConfirm: () => Promise<void>
  isLoading: boolean
}

export default function DeleteComponentDialog({
  isOpen,
  onClose,
  component,
  onConfirm,
  isLoading,
}: Props) {
  const [error, setError] = useState<string | null>(null)
  const [isDeleting, setIsDeleting] = useState(false)

  if (!component) return null

  const handleConfirm = async () => {
    try {
      setIsDeleting(true)
      setError(null)
      await onConfirm()
      // Only close dialog on SUCCESS
      onClose()
    } catch (err: any) {
      // Show error message and keep dialog open
      setError(err.message || 'Error al eliminar el componente')
    } finally {
      setIsDeleting(false)
    }
  }

  return (
    <Modal isOpen={isOpen} onClose={onClose} size="md">
      <div className="flex flex-col items-center gap-4">
        {/* Warning Icon */}
        <div className="flex h-12 w-12 items-center justify-center rounded-full bg-red-100 dark:bg-red-900/30">
          <AlertTriangle className="h-6 w-6 text-red-600 dark:text-red-400" />
        </div>

        {/* Title */}
        <h3 className="text-lg font-semibold text-corp-charcoal dark:text-dark-text">
          Eliminar Componente
        </h3>

        {/* Message */}
        <div className="text-center text-sm text-corp-light dark:text-dark-muted space-y-2">
          <p>
            ¿Estás seguro de que deseas eliminar el componente{' '}
            <span className="font-mono font-semibold text-corp-charcoal dark:text-dark-text">
              {component.position_code}
            </span>
            ?
          </p>
          <p className="text-xs">
            Esta acción no se puede deshacer. Las instancias (piezas físicas) se conservarán en el almacén.
          </p>
        </div>

        {/* Error Message */}
        {error && (
          <div className="w-full flex items-start gap-2 p-3 rounded-lg bg-red-50 dark:bg-red-900/20 border border-red-200 dark:border-red-800">
            <AlertCircle className="h-5 w-5 text-red-600 dark:text-red-400 flex-shrink-0 mt-0.5" />
            <p className="text-sm text-red-600 dark:text-red-400">{error}</p>
          </div>
        )}

        {/* Buttons */}
        <div className="flex gap-3 justify-end w-full pt-4">
          <button
            onClick={onClose}
            disabled={isDeleting || isLoading}
            className="px-4 py-2 rounded-lg border border-corp-pale dark:border-dark-border
              text-corp-charcoal dark:text-dark-text
              hover:bg-corp-pale dark:hover:bg-dark-elevated
              disabled:opacity-50 disabled:cursor-not-allowed
              transition-colors"
          >
            Cancelar
          </button>
          <button
            onClick={handleConfirm}
            disabled={isDeleting || isLoading}
            className="px-4 py-2 rounded-lg bg-red-600 dark:bg-red-700
              text-white
              hover:bg-red-700 dark:hover:bg-red-600
              disabled:opacity-50 disabled:cursor-not-allowed
              flex items-center gap-2 transition-colors"
          >
            {(isDeleting || isLoading) && <Loader size={16} className="animate-spin" />}
            Eliminar
          </button>
        </div>
      </div>
    </Modal>
  )
}
