/**
 * Dashboard API Hooks - useDashboardApi
 *
 * React Query wrappers para operaciones de dashboard y KPIs.
 */
import { useQuery } from '@tanstack/react-query'
import { dashboardApi, QUERY_KEYS } from '../api'
import type { DashboardSummary, KPIMetrics } from '../api'

/**
 * Hook para obtener resumen del dashboard
 */
export function useDashboardSummary() {
  return useQuery<DashboardSummary, Error>({
    queryKey: QUERY_KEYS.dashboard.summary(),
    queryFn: () => dashboardApi.getSummary(),
    staleTime: 2 * 60 * 1000,
    refetchInterval: 5 * 60 * 1000,
  })
}

/**
 * Hook para obtener estado de troqueles
 */
export function useDieStatus() {
  return useQuery({
    queryKey: ['dashboard', 'dieStatus'],
    queryFn: () => dashboardApi.getDieStatus(),
    staleTime: 5 * 60 * 1000,
  })
}

/**
 * Hook para obtener órdenes de trabajo por prioridad
 */
export function useWoByPriority() {
  return useQuery({
    queryKey: ['dashboard', 'woByPriority'],
    queryFn: () => dashboardApi.getWoByPriority(),
    staleTime: 5 * 60 * 1000,
  })
}

/**
 * Hook para obtener alertas de stock
 */
export function useStockAlertsSummary() {
  return useQuery({
    queryKey: ['dashboard', 'stockAlerts'],
    queryFn: () => dashboardApi.getStockAlerts(),
    staleTime: 5 * 60 * 1000,
    refetchInterval: 10 * 60 * 1000,
  })
}

/**
 * Hook para obtener métricas MTBF/MTTR
 */
export function useMtbfMttr(months?: number) {
  return useQuery<KPIMetrics, Error>({
    queryKey: ['dashboard', 'kpi', 'mtbfMttr', months],
    queryFn: () => dashboardApi.getMtbfMttr(months),
    staleTime: 30 * 60 * 1000,
  })
}

/**
 * Hook para obtener tendencias de costos
 */
export function useCostTrends(months?: number) {
  return useQuery<KPIMetrics, Error>({
    queryKey: ['dashboard', 'kpi', 'costTrends', months],
    queryFn: () => dashboardApi.getCostTrends(months),
    staleTime: 30 * 60 * 1000,
  })
}

/**
 * Hook para obtener desgaste de componentes
 */
export function useComponentWear(dieId?: string) {
  return useQuery({
    queryKey: ['dashboard', 'kpi', 'componentWear', dieId],
    queryFn: () => dashboardApi.getComponentWear(dieId),
    staleTime: 15 * 60 * 1000,
  })
}

/**
 * Hook para obtener estadísticas de flujo de OT
 */
export function useWoFlowStats(months?: number) {
  return useQuery<KPIMetrics, Error>({
    queryKey: ['dashboard', 'kpi', 'woFlowStats', months],
    queryFn: () => dashboardApi.getWoFlowStats(months),
    staleTime: 30 * 60 * 1000,
  })
}

/**
 * Hook para obtener alertas predictivas
 */
export function usePredictiveAlerts() {
  return useQuery({
    queryKey: ['dashboard', 'kpi', 'predictiveAlerts'],
    queryFn: () => dashboardApi.getPredictiveAlerts(),
    staleTime: 10 * 60 * 1000,
    refetchInterval: 15 * 60 * 1000,
  })
}

/**
 * Hook para obtener resumen ejecutivo
 */
export function useExecutiveSummary() {
  return useQuery({
    queryKey: ['dashboard', 'executiveSummary'],
    queryFn: () => dashboardApi.getExecutiveSummary(),
    staleTime: 30 * 60 * 1000,
  })
}
