/**
 * Machines API Hooks - useMachinesApi
 *
 * React Query wrappers para gestión de equipos y datos IoT.
 * Maneja máquinas, señales, latidos y OEE.
 */
import { useQuery } from '@tanstack/react-query'
import { machinesApi, QUERY_KEYS } from '../api'

/**
 * Hook para obtener lista de máquinas
 */
export function useMachines(params?: Record<string, unknown>) {
  return useQuery({
    queryKey: QUERY_KEYS.machines.list(params),
    queryFn: () => machinesApi.list(params),
    staleTime: 5 * 60 * 1000,
  })
}

/**
 * Hook para obtener una máquina específica
 */
export function useMachine(id: string) {
  return useQuery({
    queryKey: QUERY_KEYS.machines.detail(id),
    queryFn: () => machinesApi.get(id),
    staleTime: 5 * 60 * 1000,
  })
}

/**
 * Hook para obtener latidos de máquina
 */
export function useMachineHeartbeats(machineId: string, options?: { limit?: number; hours?: number }) {
  return useQuery({
    queryKey: ['machines', machineId, 'heartbeats', options],
    queryFn: () => machinesApi.getHeartbeats(machineId, options),
    staleTime: 1 * 60 * 1000,
    refetchInterval: 30 * 1000,
  })
}

/**
 * Hook para obtener el último latido de máquina
 */
export function useLatestMachineHeartbeat(machineId: string) {
  return useQuery({
    queryKey: ['machines', machineId, 'latest-heartbeat'],
    queryFn: () => machinesApi.getLatestHeartbeat(machineId),
    staleTime: 30 * 1000,
    refetchInterval: 10 * 1000,
  })
}

/**
 * Hook para obtener señales de máquina
 */
export function useMachineSignals(machineId: string, options?: { signal_type?: string; hours?: number }) {
  return useQuery({
    queryKey: ['machines', machineId, 'signals', options],
    queryFn: () => machinesApi.getSignals(machineId, options),
    staleTime: 5 * 60 * 1000,
  })
}

/**
 * Hook para obtener OEE (Overall Equipment Effectiveness)
 */
export function useMachineOEE(machineId: string, options?: { start_date?: string; end_date?: string }) {
  return useQuery({
    queryKey: ['machines', machineId, 'oee', options],
    queryFn: () => machinesApi.getOEE(machineId, options),
    staleTime: 15 * 60 * 1000,
  })
}
