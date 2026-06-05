/**
 * ConflictDialog — Modal de conflicto de edición (ADR-010/ADR-014)
 *
 * Muestra cuando dos usuarios editan el mismo registro simultáneamente.
 * Ofrece opción de recargar datos actualizados.
 */
import { useEffect, useState, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import { useQueryClient } from '@tanstack/react-query'
import Modal from '../ui/Modal'
import type { ConflictDetail } from '../../hooks/useConflictHandler'

interface ConflictDialogProps {
  onClose?: () => void
}

export default function ConflictDialog({ onClose }: ConflictDialogProps) {
  const { t } = useTranslation()
  const queryClient = useQueryClient()
  const [isOpen, setIsOpen] = useState(false)
  const [conflictDetail, setConflictDetail] = useState<ConflictDetail | null>(null)

  // Escucha evento global de conflicto
  const handleShowDialog = useCallback((event: Event) => {
    const customEvent = event as CustomEvent<ConflictDetail>
    setConflictDetail(customEvent.detail)
    setIsOpen(true)
  }, [])

  useEffect(() => {
    window.addEventListener('show-conflict-dialog', handleShowDialog)
    return () => {
      window.removeEventListener('show-conflict-dialog', handleShowDialog)
    }
  }, [handleShowDialog])

  const handleReload = async () => {
    // Invalidar todas las queries para refrescar todo
    await queryClient.invalidateQueries()

    // Si hay tabla/id específico, refrescar solo eso
    if (conflictDetail?.table && conflictDetail?.id) {
      await queryClient.refetchQueries({
        queryKey: [conflictDetail.table, conflictDetail.id],
      })
    }

    setIsOpen(false)
    setConflictDetail(null)

    if (onClose) {
      onClose()
    }
  }

  const handleClose = () => {
    setIsOpen(false)
    setConflictDetail(null)

    if (onClose) {
      onClose()
    }
  }

  return (
    <Modal
      isOpen={isOpen}
      onClose={handleClose}
      title={t('conflict.title', 'Conflicto de edición')}
      size="md"
      closeButton={true}
    >
      <div className="space-y-4">
        {/* Mensaje principal */}
        <p className="text-sm text-gray-700 dark:text-dark-text">
          {t(
            'conflict.message',
            'Otro usuario modificó este registro mientras lo editabas. Se recargará la información actualizada.'
          )}
        </p>

        {/* Detalles si disponibles */}
        {(conflictDetail?.table || conflictDetail?.id) && (
          <div className="bg-gray-50 dark:bg-dark-elevated rounded-lg p-3 space-y-1 text-xs">
            {conflictDetail?.table && (
              <div>
                <span className="text-gray-500 dark:text-dark-muted">
                  {t('conflict.detail_table', 'Tabla afectada:')}
                </span>
                <p className="font-mono text-gray-700 dark:text-dark-text">
                  {conflictDetail.table}
                </p>
              </div>
            )}
            {conflictDetail?.id && (
              <div>
                <span className="text-gray-500 dark:text-dark-muted">
                  {t('conflict.detail_id', 'ID:')}
                </span>
                <p className="font-mono text-gray-700 dark:text-dark-text">
                  {conflictDetail.id}
                </p>
              </div>
            )}
          </div>
        )}

        {/* Backend message si disponible */}
        {conflictDetail?.message && conflictDetail.message !== 'Conflict' && (
          <div className="bg-yellow-50 dark:bg-yellow-950/20 border border-yellow-200 dark:border-yellow-900 rounded-lg p-2 text-xs text-yellow-800 dark:text-yellow-200">
            {conflictDetail.message}
          </div>
        )}
      </div>

      {/* Footer con botones */}
      <div className="mt-6 flex justify-end gap-2">
        <button
          onClick={handleClose}
          className="px-4 py-2 text-sm font-medium text-gray-700 dark:text-dark-text bg-gray-100 dark:bg-dark-elevated hover:bg-gray-200 dark:hover:bg-dark-border rounded-lg transition-colors"
        >
          {t('conflict.cancel_button', 'Cancelar')}
        </button>
        <button
          onClick={handleReload}
          className="px-4 py-2 text-sm font-medium text-white bg-blue-600 hover:bg-blue-700 rounded-lg transition-colors"
        >
          {t('conflict.reload_button', 'Recargar')}
        </button>
      </div>
    </Modal>
  )
}
