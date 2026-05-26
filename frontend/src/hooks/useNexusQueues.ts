/**
 * useNexusQueues — React Query hooks para colas Nexus fractal 3 niveles
 * Sprint 3 ERS Fractal 4.0
 */
import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query'
import { nexusApi } from '../services/api'

// ── Salud global ─────────────────────────────────────────────────────────────

export function useNexusQueueHealth(options?: { refetchInterval?: number }) {
  return useQuery({
    queryKey: ['nexus', 'queue-health'],
    queryFn: () => nexusApi.nexusQueueHealth(),
    staleTime: 10_000,
    refetchInterval: options?.refetchInterval ?? 10_000,
  })
}

// ── Nivel 1: Departamento ────────────────────────────────────────────────────

export function useDepartmentQueue(
  departmentId: string | null,
  params?: { limit?: number; status?: string },
) {
  return useQuery({
    queryKey: ['nexus', 'department', departmentId, 'queue', params],
    queryFn: () => nexusApi.departmentQueue(departmentId!, params),
    enabled: Boolean(departmentId),
    staleTime: 10_000,
    refetchInterval: 10_000,
  })
}

export function useNexusEnqueue() {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: nexusApi.enqueue,
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['nexus'] })
    },
  })
}

export function useNexusGetNext(departmentId: string | null) {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: () => nexusApi.nexusGetNext(departmentId!),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['nexus', 'department', departmentId] })
    },
  })
}

// ── Nivel 2: Empresa ─────────────────────────────────────────────────────────

export function useCompanyQueue(companyId: string | null, params?: { limit?: number }) {
  return useQuery({
    queryKey: ['nexus', 'company', companyId, 'queue', params],
    queryFn: () => nexusApi.companyQueue(companyId!, params),
    enabled: Boolean(companyId),
    staleTime: 10_000,
    refetchInterval: 10_000,
  })
}

export function useNexusDetectBottleneck() {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ companyId, threshold }: { companyId: string; threshold?: number }) =>
      nexusApi.nexusDetectBottleneck(companyId, threshold),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['nexus'] })
    },
  })
}

// ── Nivel 3: Holding ─────────────────────────────────────────────────────────

export function useHoldingQueue(params?: { limit?: number }) {
  return useQuery({
    queryKey: ['nexus', 'holding', 'queue', params],
    queryFn: () => nexusApi.holdingQueue(params),
    staleTime: 10_000,
    refetchInterval: 10_000,
  })
}

export function useNexusConsolidate() {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (data?: { company_id?: string }) => nexusApi.nexusConsolidate(data),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['nexus'] })
    },
  })
}

export function useNexusOrchestrate() {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: () => nexusApi.nexusOrchestrate(),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['nexus'] })
    },
  })
}
