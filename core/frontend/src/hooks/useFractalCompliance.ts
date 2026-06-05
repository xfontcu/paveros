/**
 * useFractalCompliance — React Query hooks para compliance fractal y dashboards V243
 * Sprint 3 ERS Fractal 4.0
 */
import { useQuery } from '@tanstack/react-query'
import { dashboardsV243Api } from '../services/api'

// ── Compliance Fractal ────────────────────────────────────────────────────────

export function useFractalCompliance(params?: { company_id?: string }) {
  return useQuery({
    queryKey: ['dashboard', 'fractal-compliance', params],
    queryFn: () => dashboardsV243Api.fractalCompliance(params),
    staleTime: 2 * 60_000,
    refetchInterval: 5 * 60_000,
  })
}

// ── Dashboards por rol ────────────────────────────────────────────────────────

export function useDashboardOperator() {
  return useQuery({
    queryKey: ['dashboard', 'role', 'operator'],
    queryFn: () => dashboardsV243Api.operator(),
    staleTime: 30_000,
    refetchInterval: 60_000,
  })
}

export function useDashboardSupervisorV243(companyId?: string) {
  return useQuery({
    queryKey: ['dashboard', 'role', 'supervisor', companyId],
    queryFn: () => dashboardsV243Api.supervisor(companyId),
    staleTime: 30_000,
    refetchInterval: 60_000,
  })
}

export function useDashboardController() {
  return useQuery({
    queryKey: ['dashboard', 'role', 'controller'],
    queryFn: () => dashboardsV243Api.controller(),
    staleTime: 60_000,
  })
}

export function useDashboardAuditorIatf() {
  return useQuery({
    queryKey: ['dashboard', 'role', 'auditor'],
    queryFn: () => dashboardsV243Api.dashboardAuditor(),
    staleTime: 60_000,
  })
}

export function useDashboardDirector() {
  return useQuery({
    queryKey: ['dashboard', 'role', 'director'],
    queryFn: () => dashboardsV243Api.director(),
    staleTime: 60_000,
  })
}

export function useDashboardAdmin() {
  return useQuery({
    queryKey: ['dashboard', 'role', 'admin'],
    queryFn: () => dashboardsV243Api.admin(),
    staleTime: 30_000,
  })
}

export function useDashboardAlertsActive(params?: { severity?: string; limit?: number }) {
  return useQuery({
    queryKey: ['dashboard', 'alerts', 'active', params],
    queryFn: () => dashboardsV243Api.alertsActive(params),
    staleTime: 15_000,
    refetchInterval: 30_000,
  })
}
