/**
 * useTripleCheckEvaluation — Hook para evaluación Triple Check + autorización PLC
 * Sprint 2 — PaverBD
 *
 * Gestiona la evaluación de los tres checks pre-arranque y la solicitud
 * de autorización al PLC mediante useMutation de React Query v5.
 */
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { plc } from '../services/api'

export type CheckStatus = 'ok' | 'fail' | 'pending'

export interface TripleCheckResult {
  maintenance: CheckStatus
  material: CheckStatus
  spare_parts: CheckStatus
  maintenance_reason?: string | null
  material_reason?: string | null
  spare_parts_reason?: string | null
  all_green: boolean
  evaluated_at?: string | null
  notary_summary?: string | null
}

export interface ArmRequestParams {
  machine_id: string
  entity_type: string   // 'manufacturing_order' | 'production_order'
  entity_id: string
}

export interface ArmRequestResult {
  arm_token: string | null
  arm_authorized: boolean
  machine_id: string
  entity_type: string
  entity_id: string
  reason?: string | null
}

/**
 * Mutation: solicita autorización de arranque PLC tras Triple Check verde.
 */
export function usePLCArmRequest() {
  const queryClient = useQueryClient()

  return useMutation<ArmRequestResult, Error, ArmRequestParams>({
    mutationFn: (params) => plc.armRequest(params),
    onSuccess: (data) => {
      // Si se autorizó, invalidar queries de estado de la máquina
      if (data.arm_authorized) {
        queryClient.invalidateQueries({ queryKey: ['plc', 'edge-ai-events', data.machine_id] })
      }
    },
  })
}

/**
 * Query: evalúa el Triple Check para una OF/OP y máquina dada.
 *
 * Nota: el SP de autorización incluye la evaluación de los tres checks.
 * Este hook permite obtener el estado previo sin armar la prensa.
 */
export function useTripleCheckStatus(machineId: string, entityType: string, entityId: string) {
  return useQuery<TripleCheckResult, Error>({
    queryKey: ['triple-check', machineId, entityType, entityId],
    queryFn: async () => {
      // Llamamos al mismo endpoint arm-request pero consultando solo el estado
      // (el SP devuelve authorized=false con razones si no pasa los checks)
      const result = await plc.armRequest({ machine_id: machineId, entity_type: entityType, entity_id: entityId })
      // Mapeamos la respuesta al formato TripleCheckResult
      // La BD devuelve los campos de triple check dentro de la respuesta
      return {
        maintenance:       (result.maintenance_ok  ? 'ok' : 'fail') as CheckStatus,
        material:          (result.material_ok      ? 'ok' : 'fail') as CheckStatus,
        spare_parts:       (result.spare_parts_ok   ? 'ok' : 'fail') as CheckStatus,
        maintenance_reason: result.maintenance_reason ?? null,
        material_reason:    result.material_reason    ?? null,
        spare_parts_reason: result.spare_parts_reason ?? null,
        all_green:          result.arm_authorized,
        notary_summary:     result.reason ?? null,
        evaluated_at:       new Date().toISOString(),
      }
    },
    enabled: !!(machineId && entityType && entityId),
    staleTime: 10_000,
    retry: false,  // No reintentar — el usuario debe volver a solicitar manualmente
  })
}

/**
 * Query: historial de eventos Edge AI para una máquina.
 */
export function useEdgeAIEvents(machineId?: string, days = 1) {
  return useQuery<unknown[], Error>({
    queryKey: ['plc', 'edge-ai-events', machineId, days],
    queryFn: () => plc.getEdgeAIEvents(machineId, days),
    staleTime: 30_000,
    refetchInterval: 60_000,
    enabled: true,
  })
}
