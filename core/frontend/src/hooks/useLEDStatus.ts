/**
 * useLEDStatus — Hook para estado de balizas LED en tiempo real
 * Sprint 2 — PaverBD
 *
 * Utiliza React Query v5 con refetch automático cada 3 segundos.
 */
import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query'
import { visualManagement } from '../services/api'

export interface LEDDevice {
  id: string
  device_code: string
  device_name: string
  machine_id: string | null
  company_id: string | null
  mqtt_topic: string | null
  current_color: string | null
  current_pattern: string | null
  last_command_at: string | null
  is_active: boolean
  machine_name: string | null
}

export interface LEDCommandParams {
  device_id: string
  color: string
  pattern?: string
  duration_ms?: number
}

const REFETCH_INTERVAL_MS = 3_000

/**
 * Lista todas las balizas LED con refresco cada 3s.
 */
export function useLEDDevices(filter?: { machine_id?: string; company_id?: string }) {
  return useQuery<LEDDevice[], Error>({
    queryKey: ['visual', 'led-devices', filter],
    queryFn: () => visualManagement.getLEDDevices(filter),
    refetchInterval: REFETCH_INTERVAL_MS,
    staleTime: 1_000,
  })
}

/**
 * Estado actual de una baliza concreta con refresco cada 3s.
 */
export function useLEDState(deviceId: string) {
  return useQuery<LEDDevice, Error>({
    queryKey: ['visual', 'led-state', deviceId],
    queryFn: () => visualManagement.getLEDStates(deviceId),
    refetchInterval: REFETCH_INTERVAL_MS,
    staleTime: 1_000,
    enabled: !!deviceId,
  })
}

/**
 * Mutation para publicar un comando LED.
 * Invalida automáticamente la lista de balizas al completarse.
 */
export function usePublishLEDCommand() {
  const queryClient = useQueryClient()
  return useMutation<unknown, Error, LEDCommandParams>({
    mutationFn: (params) => visualManagement.publishLEDCommand(params),
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['visual', 'led-devices'] })
      queryClient.invalidateQueries({ queryKey: ['visual', 'led-state'] })
    },
  })
}

/**
 * Estado visual consolidado (v_visual_status).
 */
export function useVisualStatus(companyId?: string) {
  return useQuery<unknown[], Error>({
    queryKey: ['visual', 'visual-status', companyId],
    queryFn: () => visualManagement.getVisualStatus(companyId),
    refetchInterval: REFETCH_INTERVAL_MS,
    staleTime: 1_000,
  })
}
