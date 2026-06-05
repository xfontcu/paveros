/**
 * useAndonActive — React Query hook para eventos Andon activos.
 * Refresca cada 5 segundos para TV de planta.
 */
import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query'
import { andon } from '../services/api'

export interface AndonEvent {
  id: string
  event_category: string
  urgency: 'info' | 'low' | 'medium' | 'high' | 'critical'
  status: 'open' | 'acknowledged' | 'in_progress' | 'resolved'
  message: string | null
  machine_id: string | null
  machine_name: string | null
  called_at: string
  called_by_name: string | null
  acknowledged_at: string | null
  resolved_at: string | null
}

const QUERY_KEY = (companyId?: string) => ['andon', 'active', companyId]

/**
 * Devuelve la lista de eventos Andon activos con auto-refresco cada 5 s.
 */
export function useAndonActive(companyId?: string) {
  return useQuery<AndonEvent[]>({
    queryKey: QUERY_KEY(companyId),
    queryFn: () => andon.getActive(companyId),
    refetchInterval: 5_000,
    staleTime: 0,
    retry: 2,
  })
}

/**
 * Mutation para acusar recibo de un evento Andon.
 */
export function useAndonAcknowledge() {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ andonId, by }: { andonId: string; by: string }) =>
      andon.acknowledge(andonId, by),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['andon', 'active'] }),
  })
}

/**
 * Mutation para resolver un evento Andon.
 */
export function useAndonResolve() {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ andonId, notes }: { andonId: string; notes?: string }) =>
      andon.resolve(andonId, notes),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['andon', 'active'] }),
  })
}

/**
 * Mutation para llamar Andon (operario → supervisor).
 */
export function useAndonCall() {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: andon.call,
    onSuccess: () => qc.invalidateQueries({ queryKey: ['andon', 'active'] }),
  })
}
