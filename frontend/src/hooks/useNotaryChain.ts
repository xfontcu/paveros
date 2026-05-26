/**
 * useNotaryChain — React Query hooks para el notario RFC 3161
 * Sprint 3 ERS Fractal 4.0
 */
import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query'
import { notaryApi } from '../services/api'

// ── Dashboard ─────────────────────────────────────────────────────────────────

export function useNotaryDashboard(companyId?: string) {
  return useQuery({
    queryKey: ['notary', 'dashboard', companyId],
    queryFn: () => notaryApi.notaryDashboard(companyId),
    staleTime: 30_000,
    refetchInterval: 60_000,
  })
}

// ── Validaciones ──────────────────────────────────────────────────────────────

export function useNotaryValidations(params?: {
  entity_type?: string
  entity_id?: string
  limit?: number
}) {
  return useQuery({
    queryKey: ['notary', 'validations', params],
    queryFn: () => notaryApi.notaryGetValidations(params),
    staleTime: 15_000,
    refetchInterval: 30_000,
  })
}

export function useNotaryValidate() {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: notaryApi.notaryValidate,
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['notary', 'validations'] })
      qc.invalidateQueries({ queryKey: ['notary', 'dashboard'] })
    },
  })
}

// ── Sellos de tiempo ──────────────────────────────────────────────────────────

export function useNotaryTimestampSeal() {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: notaryApi.notaryTimestampSeal,
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['notary'] })
    },
  })
}

// ── Verificación de cadena ────────────────────────────────────────────────────

export function useNotaryVerifyChain() {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (data?: { limit?: number }) => notaryApi.notaryVerifyChain(data),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['notary', 'dashboard'] })
    },
  })
}

// ── Auditoría consolidada ─────────────────────────────────────────────────────

export function useNotaryAuditConsolidated(params?: { days?: number; company_id?: string }) {
  return useQuery({
    queryKey: ['notary', 'audit-consolidated', params],
    queryFn: () => notaryApi.notaryAuditConsolidated(params),
    staleTime: 5 * 60_000,
  })
}
