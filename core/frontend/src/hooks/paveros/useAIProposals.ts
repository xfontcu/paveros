/**
 * useAIProposals.ts
 * Hook TanStack Query para gestión de propuestas de IA en PaverOS Recambios.
 * ADR-004 Decisión 19: IA propone, humano decide (HITL).
 * Mutations con invalidación optimista para UX fluida.
 */

import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query'
import { listProposals, decideProposal } from '../../api/paveros/aiProposalsApi'
import type {
  ListProposalsParams,
  DecisionPayload,
} from '../../api/paveros/aiProposalsApi'
import type { CategoriaRecambio } from '../../mocks/paverosDashboardMocks'

/** Clave base para invalidación de queries relacionadas */
export const AI_PROPOSALS_KEY = 'ai-proposals'

/**
 * Hook de lectura: lista de propuestas IA con filtros opcionales.
 * @param categoria - Filtrar por categoría recambio, o undefined para todas
 * @param extraParams - Filtros adicionales (estado, tipo)
 */
export function useAIProposals(
  categoria?: CategoriaRecambio,
  extraParams?: Omit<ListProposalsParams, 'categoria'>
) {
  const params: ListProposalsParams = {
    categoria,
    estado: 'pending',   // por defecto solo pendientes
    ...extraParams,
  }

  return useQuery({
    queryKey: [AI_PROPOSALS_KEY, categoria, extraParams],
    queryFn: () => listProposals(params),
    staleTime: 30_000,  // 30 segundos antes de refetch
    refetchOnWindowFocus: true,
  })
}

/**
 * Hook de mutación: registrar decisión humana (aprobar/rechazar/diferir).
 * Invalida la query correspondiente al resolver.
 */
export function useDecideProposal(categoria?: CategoriaRecambio) {
  const queryClient = useQueryClient()

  return useMutation({
    mutationFn: ({ id, payload }: { id: string; payload: DecisionPayload }) =>
      decideProposal(id, payload),
    onSuccess: () => {
      // Invalida todas las queries de propuestas para refetch limpio
      queryClient.invalidateQueries({ queryKey: [AI_PROPOSALS_KEY] })
      // Si tenemos categoría, también invalida la específica
      if (categoria) {
        queryClient.invalidateQueries({
          queryKey: [AI_PROPOSALS_KEY, categoria],
        })
      }
    },
  })
}

/**
 * Hook combinado: propuestas + mutación de decisión, para uso directo en AIProposalsInbox.
 */
export function useAIProposalsWithDecision(categoria?: CategoriaRecambio) {
  const query = useAIProposals(categoria)
  const mutation = useDecideProposal(categoria)

  return {
    ...query,
    decidir: mutation.mutate,
    decidirAsync: mutation.mutateAsync,
    isDeciding: mutation.isPending,
    decisionError: mutation.error,
  }
}
