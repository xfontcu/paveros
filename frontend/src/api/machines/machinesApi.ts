/**
 * Machines API - Equipment & IoT Data
 */
import { api } from '../common/httpClient'

export const machinesApi = {
  list: (params?: Record<string, unknown>) =>
    api.get<unknown>('/machines/', { params }).then((r) => r.data),

  get: (id: string) =>
    api.get<unknown>(`/machines/${id}`).then((r) => r.data),

  getHeartbeats: (machineId: string, params?: { limit?: number; hours?: number }) =>
    api.get<unknown>(`/machines/${machineId}/heartbeats`, { params })
      .then((r) => r.data),

  getLatestHeartbeat: (machineId: string) =>
    api.get<unknown>(`/machines/${machineId}/latest-heartbeat`)
      .then((r) => r.data),

  getSignals: (machineId: string, params?: { signal_type?: string; hours?: number }) =>
    api.get<unknown>(`/machines/${machineId}/signals`, { params })
      .then((r) => r.data),

  getOEE: (machineId: string, params?: { start_date?: string; end_date?: string }) =>
    api.get<unknown>(`/machines/${machineId}/oee`, { params })
      .then((r) => r.data),
}
