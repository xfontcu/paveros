/**
 * Stock API Hooks - useStockApi
 *
 * React Query wrappers para operaciones de almacén.
 * Maneja niveles, alertas y movimientos de stock.
 */
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { stockApi, QUERY_KEYS, getErrorMessage } from '../api'
import type { StockLevel, StockAlert, StockMovement } from '../api'
import { logger } from '../utils/logger'

/**
 * Hook para obtener niveles de stock
 */
export function useStockLevels(params?: Record<string, unknown>) {
  return useQuery<StockLevel[], Error>({
    queryKey: QUERY_KEYS.stock.levels(params),
    queryFn: () => stockApi.getLevels(params),
    staleTime: 5 * 60 * 1000,
  })
}

/**
 * Hook para obtener alertas de stock
 */
export function useStockAlerts(companyId?: number) {
  return useQuery<StockAlert[], Error>({
    queryKey: ['stock', 'alerts', companyId],
    queryFn: () => stockApi.getAlerts(companyId),
    staleTime: 5 * 60 * 1000,
    refetchInterval: 10 * 60 * 1000,
  })
}

/**
 * Hook para obtener movimientos de stock
 */
export function useStockMovements(params?: Record<string, unknown>) {
  return useQuery<StockMovement[], Error>({
    queryKey: ['stock', 'movements', params],
    queryFn: () => stockApi.getMovements(params),
    staleTime: 2 * 60 * 1000,
  })
}

/**
 * Hook para crear un movimiento de stock
 */
export function useCreateStockMovement() {
  const queryClient = useQueryClient()

  return useMutation<StockMovement, Error, Record<string, unknown>>({
    mutationFn: (data) => stockApi.createMovement(data),
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['stock', 'levels'] })
      queryClient.invalidateQueries({ queryKey: ['stock', 'movements'] })
      queryClient.invalidateQueries({ queryKey: ['stock', 'alerts'] })
    },
    onError: (error) => {
      logger.error('Stock movement creation failed:', getErrorMessage(error))
    },
  })
}
