/**
 * Manufacturing Orders API Hooks - useManufacturingOrdersApi
 *
 * React Query wrappers para órdenes de fabricación (Concilio).
 * Maneja CRUD y máquina de estados (activate, pause, resume, complete).
 */
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { manufacturingOrdersApi, QUERY_KEYS, getErrorMessage } from '../api'
import { logger } from '../utils/logger'

/**
 * Hook para obtener lista de órdenes de fabricación
 */
export function useManufacturingOrders(params?: Record<string, unknown>) {
  return useQuery({
    queryKey: QUERY_KEYS.manufacturingOrders.list(params),
    queryFn: () => manufacturingOrdersApi.list(params),
    staleTime: 2 * 60 * 1000,
  })
}

/**
 * Hook para obtener una orden de fabricación específica
 */
export function useManufacturingOrder(id: string) {
  return useQuery({
    queryKey: QUERY_KEYS.manufacturingOrders.detail(id),
    queryFn: () => manufacturingOrdersApi.get(id),
    staleTime: 2 * 60 * 1000,
  })
}

/**
 * Hook para crear una orden de fabricación
 */
export function useCreateManufacturingOrder() {
  const queryClient = useQueryClient()

  return useMutation({
    mutationFn: (data: Record<string, unknown>) => manufacturingOrdersApi.create(data),
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: QUERY_KEYS.manufacturingOrders.lists() })
    },
    onError: (error) => {
      logger.error('Manufacturing order creation failed:', getErrorMessage(error))
    },
  })
}

/**
 * Hook para actualizar una orden de fabricación
 */
export function useUpdateManufacturingOrder() {
  const queryClient = useQueryClient()

  return useMutation({
    mutationFn: ({ id, data }: { id: string; data: Record<string, unknown> }) =>
      manufacturingOrdersApi.update(id, data),
    onSuccess: (_, { id }) => {
      queryClient.invalidateQueries({ queryKey: QUERY_KEYS.manufacturingOrders.detail(id) })
      queryClient.invalidateQueries({ queryKey: QUERY_KEYS.manufacturingOrders.lists() })
    },
    onError: (error) => {
      logger.error('Manufacturing order update failed:', getErrorMessage(error))
    },
  })
}

/**
 * Hook para máquina de estados de orden de fabricación
 */
function useManufacturingOrderStateMutation(endpoint: string) {
  const queryClient = useQueryClient()

  return useMutation({
    mutationFn: (id: string) => {
      type StateAction = (id: string) => Promise<unknown>
      const action = manufacturingOrdersApi[endpoint as keyof typeof manufacturingOrdersApi] as StateAction
      return action(id)
    },
    onSuccess: (_, id) => {
      queryClient.invalidateQueries({ queryKey: QUERY_KEYS.manufacturingOrders.detail(id) })
      queryClient.invalidateQueries({ queryKey: QUERY_KEYS.manufacturingOrders.lists() })
    },
    onError: (error) => {
      logger.error(`Manufacturing order ${endpoint} failed:`, getErrorMessage(error))
    },
  })
}

export function useActivateManufacturingOrder() {
  return useManufacturingOrderStateMutation('activate')
}

export function usePauseManufacturingOrder() {
  return useManufacturingOrderStateMutation('pause')
}

export function useResumeManufacturingOrder() {
  return useManufacturingOrderStateMutation('resume')
}

export function useCompleteManufacturingOrder() {
  return useManufacturingOrderStateMutation('complete')
}
