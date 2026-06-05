/**
 * Shared types and constants for ManufacturingOrderDetail sub-components.
 */

export const methodLabels: Record<string, string> = {
  internal: 'Interno',
  subcontract: 'Subcontratación',
}

export const lineStatusColors: Record<string, string> = {
  pending: 'bg-gray-100 text-gray-600',
  in_progress: 'bg-blue-100 text-blue-800',
  completed: 'bg-green-100 text-green-800',
  cancelled: 'bg-red-100 text-red-800',
}

export const lineStatusLabels: Record<string, string> = {
  pending: 'Pendiente',
  in_progress: 'En Curso',
  completed: 'Completado',
  cancelled: 'Cancelado',
}

export const sessionLabels: Record<string, string> = {
  setup: 'Preparación', production: 'Producción', idle: 'Espera',
  breakdown: 'Avería', quality_check: 'Control Calidad', changeover: 'Cambio',
}

export interface PhaseRow {
  phase_id: string
  line_id: string
  of_id: string
  position_code: string
  revisión_code: string
  phase_code: string
  phase_name: string
  machine_rate_eur_hour: number
  phase_status: string
  estimated_minutes: number | null
  actual_minutes: number | null
  operadores: string | null
  sesiones_activas: number
  labor_cost_eur: number
  machine_cost_eur: number
  consumables_cost_eur: number
  total_cost_eur: number
  estimated_cost_eur: number | null
  labor_cost_logged_eur: number
  consumables_logged_eur: number
  is_subcontracted: boolean
  subcontract_cost: number
}

export interface CostBreakdownData {
  of_id: string
  of_number: string
  phases: PhaseRow[]
  totals: {
    labor_cost_eur: number
    machine_cost_eur: number
    consumables_cost_eur: number
    subcontract_cost_eur: number
    total_cost_eur: number
    labor_in_progress_eur: number
    consumables_in_progress_eur: number
  }
}

export interface MeasRow {
  dimension_name: string
  nominal_value: string
  tolerance_plus: string
  tolerance_minus: string
}

export const inspStatusColors: Record<string, string> = {
  pending: 'bg-gray-100 text-gray-600',
  in_progress: 'bg-blue-100 text-blue-800',
  passed: 'bg-green-100 text-green-800',
  failed: 'bg-red-100 text-red-800',
  conditional: 'bg-yellow-100 text-yellow-800',
}

export const inspStatusLabels: Record<string, string> = {
  pending: 'Pendiente',
  in_progress: 'En Curso',
  passed: 'Aprobado',
  failed: 'Rechazado',
  conditional: 'Condiciónal',
}

export const phaseStatusColors: Record<string, string> = {
  pending: 'bg-gray-100 text-gray-600 dark:text-gray-300',
  in_progress: 'bg-blue-100 text-blue-700',
  completed: 'bg-green-100 text-green-700',
  skipped: 'bg-gray-100 text-gray-500 dark:text-gray-400',
  on_hold: 'bg-yellow-100 text-yellow-700',
}
