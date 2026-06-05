/**
 * useTripleCheck — React Query hooks para Triple Check (V245/V251).
 */
import { useQuery, useMutation } from '@tanstack/react-query'
import { tripleCheck } from '../services/api'

export interface TripleCheckReason {
  check_name: string
  passed: boolean
  detail: string | null
}

export interface TripleCheckResult {
  entity_type: string
  entity_id: string
  passed: boolean
  score: number | null
  reasons: TripleCheckReason[]
  evaluated_at: string | null
}

export interface PlcArmResult {
  token: string | null
  arm_authorized: boolean
  reasons: TripleCheckReason[]
  expires_at: string | null
}

/**
 * Historial de triple checks para una máquina.
 * Se usa en panel de supervisión (no auto-refresca agresivamente).
 */
export function useTripleCheckHistory(machineId: string, days = 7) {
  return useQuery({
    queryKey: ['triple-check', 'history', machineId, days],
    queryFn: () => tripleCheck.history(machineId, days),
    enabled: !!machineId,
    staleTime: 60_000,
  })
}

/**
 * Mutation para evaluar triple check de una entidad.
 */
export function useTripleCheckEvaluate() {
  return useMutation<TripleCheckResult, Error, { entity_type: string; entity_id: string }>({
    mutationFn: tripleCheck.evaluate,
  })
}

/**
 * Mutation para solicitar autorización PLC-ARM.
 */
export function usePlcArmRequest() {
  return useMutation<PlcArmResult, Error, { machine_id: string; entity_type: string; entity_id: string }>({
    mutationFn: tripleCheck.plcArmRequest,
  })
}
