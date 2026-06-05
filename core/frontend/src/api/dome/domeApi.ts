/**
 * DOME API - Cúpula System State & Simulations
 */
import { api } from '../common/httpClient'
import type { DomeSystemState, Simulation, SimulationTemplate } from './types'

export const domeApi = {
  getSystemState: () =>
    api.get<DomeSystemState>('/dome/system-state').then((r) => r.data),

  updateSystemState: (data: { state_mode: string; reason: string }) =>
    api.put<DomeSystemState>('/dome/system-state', data).then((r) => r.data),

  getSimulations: (params?: Record<string, unknown>) =>
    api.get<Simulation[]>('/dome/simulations', { params }).then((r) => r.data),

  getSimulation: (id: string) =>
    api.get<Simulation>(`/dome/simulations/${id}`).then((r) => r.data),

  createSimulation: (data: { scenario_name: string; description?: string }) =>
    api.post<Simulation>('/dome/simulations', data).then((r) => r.data),

  updateSimulation: (id: string, data: Record<string, unknown>) =>
    api.put<Simulation>(`/dome/simulations/${id}`, data).then((r) => r.data),

  deleteSimulation: (id: string) =>
    api.delete<void>(`/dome/simulations/${id}`).then((r) => r.data),

  compareSimulation: (id: string) =>
    api.post<unknown>(`/dome/simulations/${id}/compare`, {})
      .then((r) => r.data),

  closeSimulation: (id: string) =>
    api.put<Simulation>(`/dome/simulations/${id}/close`, {})
      .then((r) => r.data),

  getSimulationTemplates: () =>
    api.get<SimulationTemplate[]>('/simulations/templates').then((r) => r.data),

  cloneSimulation: (id: string, data: { new_name: string; description?: string }) =>
    api.post<Simulation>(`/dome/simulations/${id}/clone`, data)
      .then((r) => r.data),
}
