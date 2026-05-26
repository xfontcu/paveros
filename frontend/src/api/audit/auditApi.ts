/**
 * Audit API - Compliance & Audit Trail
 */
import { api } from '../common/httpClient'

export const auditApi = {
  getAuditLog: (params?: Record<string, unknown>) =>
    api.get<unknown>('/audit/log', { params }).then((r) => r.data),

  getComplianceAudits: (params?: Record<string, unknown>) =>
    api.get<unknown>('/compliance/audits', { params }).then((r) => r.data),

  getAuditDetails: (auditId: string) =>
    api.get<unknown>(`/compliance/audits/${auditId}`).then((r) => r.data),

  getAuditFindings: (auditId: string) =>
    api.get<unknown>(`/compliance/audits/${auditId}/findings`)
      .then((r) => r.data),

  getAuditEvidence: (auditId: string) =>
    api.get<unknown>(`/compliance/audits/${auditId}/evidence`)
      .then((r) => r.data),

  getAuditSummary: (auditId: string) =>
    api.get<unknown>(`/compliance/audits/${auditId}/summary`)
      .then((r) => r.data),
}
