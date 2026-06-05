/**
 * Dies (Troqueles) API Types
 */

export interface DieCreate {
  die_number: string
  die_type: string
  material?: string
  die_condition?: string
  [key: string]: unknown
}

export interface DieUpdate {
  die_number?: string
  die_type?: string
  material?: string
  die_condition?: string
  [key: string]: unknown
}

export interface Die {
  id: string
  die_number: string
  die_type: string
  material: string
  die_condition: string
  created_at: string
  updated_at: string
  [key: string]: unknown
}

export interface Product {
  id: string
  product_id: string
  cavities?: number
  parts_per_stroke?: number
  is_primary?: boolean
  [key: string]: unknown
}

export interface Component {
  id: string
  component_id: string
  position: string
  [key: string]: unknown
}

export interface DieLifecycleEvent {
  id: string
  event_type: string
  description: string
  created_at: string
  [key: string]: unknown
}

export interface DieCheckNumberResponse {
  exists: boolean
  die_number: string
}

export interface DieNextNumberResponse {
  die_number: string
}
