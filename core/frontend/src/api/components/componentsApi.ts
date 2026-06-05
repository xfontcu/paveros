/**
 * Components API - Componentes Management
 */
import { api } from '../common/httpClient'

export const componentsApi = {
  list: (params?: Record<string, unknown>) =>
    api.get<unknown>('/components/', { params }).then((r) => r.data),

  get: (id: string) =>
    api.get<unknown>(`/components/${id}`).then((r) => r.data),

  create: (data: Record<string, unknown>) =>
    api.post<unknown>('/components/', data).then((r) => r.data),

  update: (id: string, data: Record<string, unknown>) =>
    api.put<unknown>(`/components/${id}`, data).then((r) => r.data),

  getInstances: (id: string) =>
    api.get<unknown>(`/components/${id}/instances`).then((r) => r.data),

  createInstance: (id: string, data: Record<string, unknown>) =>
    api.post<unknown>(`/components/${id}/instances`, data).then((r) => r.data),

  installInstance: (instanceId: string, dieId: string, position: string) =>
    api.post<unknown>(`/components/instances/${instanceId}/install`, null,
      { params: { die_id: dieId, position } }).then((r) => r.data),

  list3dModels: (id: string) =>
    api.get<unknown>(`/components/${id}/3d-models`).then((r) => r.data),

  upload3dModel: (id: string, formData: FormData) =>
    api.post<unknown>(`/components/${id}/3d-models`, formData,
      { headers: { 'Content-Type': 'multipart/form-data' } }).then((r) => r.data),

  delete3dModel: (id: string, modelId: string) =>
    api.delete<void>(`/components/${id}/3d-models/${modelId}`)
      .then((r) => r.data),
}
