/**
 * Audit API Hooks - useAuditApi
 *
 * React Query wrappers para auditoría y cumplimiento.
 * Maneja registros de auditoría, auditorías de cumplimiento y evidencia.
 */
import { useQuery } from '@tanstack/react-query'
import { auditApi, QUERY_KEYS } from '../api'

/**
 * Hook para obtener registro de auditoría
 */
export function useAuditLog(params?: Record<string, unknown>) {
  return useQuery({
    queryKey: QUERY_KEYS.audit.log(params),
    queryFn: () => auditApi.getAuditLog(params),
    staleTime: 5 * 60 * 1000,
  })
}

/**
 * Hook para obtener auditorías de cumplimiento
 */
export function useComplianceAudits(params?: Record<string, unknown>) {
  return useQuery({
    queryKey: ['audit', 'compliance', params],
    queryFn: () => auditApi.getComplianceAudits(params),
    staleTime: 10 * 60 * 1000,
  })
}

/**
 * Hook para obtener detalles de una auditoría
 */
export function useAuditDetails(auditId: string) {
  return useQuery({
    queryKey: ['audit', 'details', auditId],
    queryFn: () => auditApi.getAuditDetails(auditId),
    staleTime: 10 * 60 * 1000,
  })
}

/**
 * Hook para obtener hallazgos de una auditoría
 */
export function useAuditFindings(auditId: string) {
  return useQuery({
    queryKey: ['audit', 'findings', auditId],
    queryFn: () => auditApi.getAuditFindings(auditId),
    staleTime: 10 * 60 * 1000,
  })
}

/**
 * Hook para obtener evidencia de una auditoría
 */
export function useAuditEvidence(auditId: string) {
  return useQuery({
    queryKey: ['audit', 'evidence', auditId],
    queryFn: () => auditApi.getAuditEvidence(auditId),
    staleTime: 10 * 60 * 1000,
  })
}

/**
 * Hook para obtener resumen de una auditoría
 */
export function useAuditSummary(auditId: string) {
  return useQuery({
    queryKey: ['audit', 'summary', auditId],
    queryFn: () => auditApi.getAuditSummary(auditId),
    staleTime: 10 * 60 * 1000,
  })
}
