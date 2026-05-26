/**
 * Dashboard API - Analytics & KPIs
 */
import { api } from '../common/httpClient'
import type { DashboardSummary, KPIMetrics } from './types'

export const dashboardApi = {
  getSummary: () =>
    api.get<DashboardSummary>('/dashboard/gmao-summary').then((r) => r.data),

  getDieStatus: () =>
    api.get<unknown>('/dashboard/die-status-distribution').then((r) => r.data),

  getWoByPriority: () =>
    api.get<unknown>('/dashboard/wo-by-priority').then((r) => r.data),

  getRecentActivity: () =>
    api.get<unknown>('/dashboard/recent-activity').then((r) => r.data),

  getStockAlerts: () =>
    api.get<unknown>('/dashboard/stock-alerts-summary').then((r) => r.data),

  getMtbfMttr: (months?: number) =>
    api.get<KPIMetrics>('/dashboard/kpi/mtbf-mttr', { params: { months } })
      .then((r) => r.data),

  getCostTrends: (months?: number) =>
    api.get<KPIMetrics>('/dashboard/kpi/cost-trends', { params: { months } })
      .then((r) => r.data),

  getComponentWear: (dieId?: string) =>
    api.get<unknown>('/dashboard/kpi/component-wear', { params: { die_id: dieId } })
      .then((r) => r.data),

  getWoFlowStats: (months?: number) =>
    api.get<KPIMetrics>('/dashboard/kpi/wo-flow-stats', { params: { months } })
      .then((r) => r.data),

  getPredictiveAlerts: () =>
    api.get<unknown>('/dashboard/kpi/predictive-alerts').then((r) => r.data),

  getExecutiveSummary: () =>
    api.get<unknown>('/dashboard/executive-summary').then((r) => r.data),

  // ── V243 — Dashboards por rol ──────────────────────────────────────────
  getRoleOperator:   () => api.get<unknown>('/dashboard/role/operator').then((r) => r.data),
  getRoleSupervisor: () => api.get<unknown>('/dashboard/role/supervisor').then((r) => r.data),
  getRoleController: () => api.get<unknown>('/dashboard/role/controller').then((r) => r.data),
  getRoleAuditor:    () => api.get<unknown>('/dashboard/role/auditor').then((r) => r.data),
  getRoleDirector:   () => api.get<unknown>('/dashboard/role/director').then((r) => r.data),
  getRoleAdmin:      () => api.get<unknown>('/dashboard/role/admin').then((r) => r.data),
  getActiveAlerts:   () => api.get<unknown>('/dashboard/alerts/active').then((r) => r.data),
}
