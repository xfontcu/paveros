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

/** Color del semáforo de desgaste devuelto por el backend. */
export type WearSemaforoColor = 'VERDE' | 'AMARILLO' | 'ROJO' | 'SIN_DATO'

/** Respuesta de GET /dies/{dieId}/wear-semaphore (consumida por WearSemaphoreDisplay). */
export interface DieWearSemaphore {
  semaforo: WearSemaforoColor
  semaforo_mensaje?: string
  life_index_pct?: number | null
  life_remaining_pct?: number | null
  total_sharpens?: number | null
  max_sharpens?: number | null
  components_installed?: number | null
  cmm_alert_count?: number | null
  total_hits?: number | null
  hits_since_sharpen?: number | null
  ultimo_afilado?: string | null
  avg_component_health?: number | null
  [key: string]: unknown
}

export interface DieCheckNumberResponse {
  exists: boolean
  die_number: string
}

export interface DieNextNumberResponse {
  die_number: string
}
