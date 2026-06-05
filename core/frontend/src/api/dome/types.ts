/**
 * DOME API Types - System State & Simulations
 */

export interface DomeSystemState {
  state_mode: string
  current_context?: string
  last_updated: string
  [key: string]: unknown
}

export interface Simulation {
  id: string
  scenario_name: string
  description?: string
  status: 'DRAFT' | 'ACTIVE' | 'COMPLETED'
  created_at: string
  [key: string]: unknown
}

export interface SimulationTemplate {
  id: string
  name: string
  description?: string
  [key: string]: unknown
}
