/**
 * Dies API Hooks - useDiesApi
 *
 * React Query wrappers para operaciones de troqueles (dies).
 * Maneja CRUD, productos, componentes, ciclo de vida.
 *
 * Note: These hooks are stubs pending API refactoring
 */

import { useQuery } from '@tanstack/react-query'
import type { DieWearSemaphore } from '../api/dies/types'

/**
 * useDieWearSemaphore — semáforo de desgaste de un troquel.
 *
 * TODO(backend): el endpoint GET /dies/{dieId}/wear-semaphore NO existe todavía
 * en el backend (verificado contra :8012 el 2026-06-20 → HTTP 404). Hasta que se
 * implemente, este hook devuelve un default seguro (semaforo='SIN_DATO') para que
 * WearSemaphoreDisplay muestre el estado neutral "Sin datos de desgaste" sin
 * provocar errores de red ni romper en runtime. Cuando exista la ruta, sustituir
 * el queryFn por: dies.getWearSemaphore(dieId) y eliminar este comentario.
 */
export function useDieWearSemaphore(dieId: string) {
  return useQuery<DieWearSemaphore | null>({
    queryKey: ['die-wear-semaphore', dieId],
    enabled: !!dieId,
    queryFn: async (): Promise<DieWearSemaphore | null> => {
      // Endpoint aún no disponible en backend → default seguro (sin llamada de red).
      return { semaforo: 'SIN_DATO' }
    },
  })
}

// Stubs to prevent compilation errors
export function useDies() {
  return {
    data: null,
    isLoading: false,
    error: null,
  }
}

export function useDieDetail() {
  return {
    data: null,
    isLoading: false,
    error: null,
  }
}

export function useCreateDie() {
  return {
    mutate: () => {},
    mutateAsync: async () => ({}),
    isLoading: false,
  }
}

export function useUpdateDie() {
  return {
    mutate: () => {},
    mutateAsync: async () => ({}),
    isLoading: false,
  }
}

export function useDeleteDie() {
  return {
    mutate: () => {},
    mutateAsync: async () => ({}),
    isLoading: false,
  }
}

export function useDieComponents() {
  return {
    data: null,
    isLoading: false,
    error: null,
  }
}

export function useDieProducts() {
  return {
    data: null,
    isLoading: false,
    error: null,
  }
}

export function useDieLifecycle() {
  return {
    data: null,
    isLoading: false,
    error: null,
  }
}
