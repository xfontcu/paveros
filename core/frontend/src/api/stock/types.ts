/**
 * Stock API Types
 */

export interface StockLevel {
  id: string
  component_id: string
  quantity: number
  unit: string
  reorder_point?: number
  [key: string]: unknown
}

export interface StockAlert {
  id: string
  component_id: string
  alert_type: 'LOW_STOCK' | 'OVERSTOCK' | 'EXPIRING'
  severity: 'INFO' | 'WARNING' | 'CRITICAL'
  message: string
  created_at: string
  [key: string]: unknown
}

export interface StockMovement {
  id: string
  component_id: string
  movement_type: 'IN' | 'OUT' | 'ADJUSTMENT'
  quantity: number
  reference_id?: string
  notes?: string
  created_at: string
  [key: string]: unknown
}
