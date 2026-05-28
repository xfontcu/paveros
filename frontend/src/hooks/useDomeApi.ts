/**
 * DOME API Hooks - useDomeApi
 *
 * React Query wrappers para operaciones de la cúpula (DOME).
 * Maneja estado del sistema, simulaciones y escenarios.
 */
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { domeApi, QUERY_KEYS, getErrorMessage } from '../api'
import type { DomeSystemState, Simulation, SimulationTemplate } from '../api'
import { logger } from '../utils/logger'

/**
 * Hook para obtener estado del sistema
 */
export function useDomeSystemState() {
  return useQuery<DomeSystemState, Error>({
    queryKey: QUERY_KEYS.dome.systemState(),
    queryFn: () => domeApi.getSystemState(),
    staleTime: 2 * 60 * 1000,
  })
}

/**
 * Hook para actualizar estado del sistema
 */
export function useUpdateDomeSystemState() {
  const queryClient = useQueryClient()

  return useMutation<DomeSystemState, Error, { state_mode: string; reason: string }>({
    mutationFn: (data) => domeApi.updateSystemState(data),
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: QUERY_KEYS.dome.systemState() })
    },
    onError: (error) => {
      logger.error('System state update failed:', getErrorMessage(error))
    },
  })
}

/**
 * Hook para obtener lista de simulaciones
 */
export function useSimulations(params?: Record<string, unknown>) {
  return useQuery<Simulation[], Error>({
    queryKey: ['dome', 'simulations', params],
    queryFn: () => domeApi.getSimulations(params),
    staleTime: 5 * 60 * 1000,
  })
}

/**
 * Hook para obtener una simulación específica
 */
export function useSimulation(id: string) {
  return useQuery<Simulation, Error>({
    queryKey: ['dome', 'simulations', id],
    queryFn: () => domeApi.getSimulation(id),
    staleTime: 5 * 60 * 1000,
  })
}

/**
 * Hook para crear una simulación
 */
export function useCreateSimulation() {
  const queryClient = useQueryClient()

  return useMutation<Simulation, Error, { scenario_name: string; description?: string }>({
    mutationFn: (data) => domeApi.createSimulation(data),
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['dome', 'simulations'] })
    },
    onError: (error) => {
      logger.error('Simulation creation failed:', getErrorMessage(error))
    },
  })
}

/**
 * Hook para actualizar una simulación
 */
export function useUpdateSimulation() {
  const queryClient = useQueryClient()

  return useMutation<Simulation, Error, { id: string; data: Record<string, unknown> }>({
    mutationFn: ({ id, data }) => domeApi.updateSimulation(id, data),
    onSuccess: (_, { id }) => {
      queryClient.invalidateQueries({ queryKey: ['dome', 'simulations', id] })
      queryClient.invalidateQueries({ queryKey: ['dome', 'simulations'] })
    },
    onError: (error) => {
      logger.error('Simulation update failed:', getErrorMessage(error))
    },
  })
}

/**
 * Hook para eliminar una simulación
 */
export function useDeleteSimulation() {
  const queryClient = useQueryClient()

  return useMutation<void, Error, string>({
    mutationFn: (id) => domeApi.deleteSimulation(id),
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['dome', 'simulations'] })
    },
    onError: (error) => {
      logger.error('Simulation deletion failed:', getErrorMessage(error))
    },
  })
}

/**
 * Hook para comparar una simulación
 */
export function useCompareSimulation() {
  return useMutation({
    mutationFn: (id: string) => domeApi.compareSimulation(id),
    onError: (error) => {
      logger.error('Simulation comparison failed:', getErrorMessage(error))
    },
  })
}

/**
 * Hook para cerrar una simulación
 */
export function useCloseSimulation() {
  const queryClient = useQueryClient()

  return useMutation<Simulation, Error, string>({
    mutationFn: (id) => domeApi.closeSimulation(id),
    onSuccess: (_, id) => {
      queryClient.invalidateQueries({ queryKey: ['dome', 'simulations', id] })
      queryClient.invalidateQueries({ queryKey: ['dome', 'simulations'] })
    },
    onError: (error) => {
      logger.error('Simulation close failed:', getErrorMessage(error))
    },
  })
}

/**
 * Hook para obtener plantillas de simulación
 */
export function useSimulationTemplates() {
  return useQuery<SimulationTemplate[], Error>({
    queryKey: ['dome', 'simulation-templates'],
    queryFn: () => domeApi.getSimulationTemplates(),
    staleTime: 24 * 60 * 60 * 1000,
  })
}

/**
 * Hook para clonar una simulación
 */
export function useCloneSimulation() {
  const queryClient = useQueryClient()

  return useMutation<Simulation, Error, { id: string; new_name: string; description?: string }>({
    mutationFn: ({ id, new_name, description }) =>
      domeApi.cloneSimulation(id, { new_name, description }),
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['dome', 'simulations'] })
    },
    onError: (error) => {
      logger.error('Simulation clone failed:', getErrorMessage(error))
    },
  })
}
