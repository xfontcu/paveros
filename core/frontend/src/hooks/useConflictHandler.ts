/**
 * useConflictHandler — Maneja conflictos de optimistic locking (409)
 *
 * ADR-010/ADR-014: Escucha evento global 'optimistic-locking-conflict',
 * muestra modal con opción de recargar, invalida cache de TanStack Query.
 */
import { useEffect, useCallback } from 'react'
import { useQueryClient } from '@tanstack/react-query'

export interface ConflictDetail {
  message: string
  currentToken?: string
  table?: string
  id?: string
}

export type ConflictCallback = (detail: ConflictDetail) => void

/**
 * Hook que escucha conflictos de locking global
 *
 * Uso:
 *   const { showConflict } = useConflictHandler()
 *   // showConflict se llamará automáticamente cuando hay 409
 */
export function useConflictHandler(onConflict?: ConflictCallback) {
  const queryClient = useQueryClient()

  const handleConflict = useCallback(
    (event: Event) => {
      const customEvent = event as CustomEvent<ConflictDetail>
      const detail = customEvent.detail

      // Invalidar el recurso afectado en TanStack Query
      if (detail.table && detail.id) {
        queryClient.invalidateQueries({
          queryKey: [detail.table, detail.id],
        })
      }

      // Callback personalizado si lo proporciona el componente
      if (onConflict) {
        onConflict(detail)
      }

      // Emitir evento global para que ConflictDialog lo muestre
      window.dispatchEvent(
        new CustomEvent('show-conflict-dialog', { detail })
      )
    },
    [queryClient, onConflict]
  )

  useEffect(() => {
    window.addEventListener('optimistic-locking-conflict', handleConflict)
    return () => {
      window.removeEventListener('optimistic-locking-conflict', handleConflict)
    }
  }, [handleConflict])

  return { handleConflict }
}
