/**
 * Work Orders API Types
 */

export interface WOCreate {
  die_id: string
  work_type: string
  priority?: string
  scheduled_date?: string
  [key: string]: unknown
}

export interface WOUpdate {
  work_type?: string
  priority?: string
  scheduled_date?: string
  [key: string]: unknown
}

export interface WorkOrder {
  id: string
  die_id: string
  work_type: string
  priority: string
  status: string
  created_at: string
  updated_at: string
  [key: string]: unknown
}

export interface WOComponent {
  id: string
  component_id: string
  action_type: string
  [key: string]: unknown
}

export interface WOOperation {
  id: string
  operation_id: string
  sequence_order: number
  [key: string]: unknown
}

export interface MaintenanceSheet {
  work_order_id: string
  components: WOComponent[]
  [key: string]: unknown
}

export interface AvailableReplacement {
  instance_id: string
  component_id: string
  stock_available: number
  [key: string]: unknown
}
