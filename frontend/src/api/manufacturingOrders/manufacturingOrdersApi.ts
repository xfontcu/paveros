/**
 * Manufacturing Orders API - Órdenes de Fabricación (Concilio)
 */
import { api } from '../common/httpClient'

export const manufacturingOrdersApi = {
  list: (params?: Record<string, unknown>) =>
    api.get<unknown>('/manufacturing-orders/', { params }).then((r) => r.data),

  get: (id: string) =>
    api.get<unknown>(`/manufacturing-orders/${id}`).then((r) => r.data),

  create: (data: Record<string, unknown>) =>
    api.post<unknown>('/manufacturing-orders/', data).then((r) => r.data),

  update: (id: string, data: Record<string, unknown>) =>
    api.put<unknown>(`/manufacturing-orders/${id}`, data).then((r) => r.data),

  activate: (id: string) =>
    api.post<unknown>(`/manufacturing-orders/${id}/activate`, {})
      .then((r) => r.data),

  pause: (id: string) =>
    api.post<unknown>(`/manufacturing-orders/${id}/pause`, {})
      .then((r) => r.data),

  resume: (id: string) =>
    api.post<unknown>(`/manufacturing-orders/${id}/resume`, {})
      .then((r) => r.data),

  complete: (id: string) =>
    api.post<unknown>(`/manufacturing-orders/${id}/complete`, {})
      .then((r) => r.data),
}
