/**
 * Dashboard API Types
 */

export interface DashboardSummary {
  total_work_orders: number
  active_work_orders: number
  overdue_count: number
  stock_alerts_count: number
  [key: string]: unknown
}

export interface DieStatus {
  status: string
  count: number
}

export interface KPIMetrics {
  mtbf_hours?: number
  mttr_minutes?: number
  cost_trends?: number[]
  [key: string]: unknown
}
