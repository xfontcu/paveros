/**
 * Components API - Componentes Management
 */
import { api } from '../common/httpClient'

export const componentsApi = {
  // ── Component Definitions (CRUD)
  list: (params?: Record<string, unknown>) =>
    api.get<unknown>('/components/', { params }).then((r) => r.data),

  get: (id: string) =>
    api.get<unknown>(`/components/${id}`).then((r) => r.data),

  create: (data: Record<string, unknown>) =>
    api.post<unknown>('/components/', data).then((r) => r.data),

  update: (id: string, data: Record<string, unknown>) =>
    api.put<unknown>(`/components/${id}`, data).then((r) => r.data),

  delete: (id: string) =>
    api.delete<void>(`/components/${id}`).then((r) => r.data),

  // ── Component Instances (Physical Pieces)
  getInstances: (id: string) =>
    api.get<unknown>(`/components/${id}/instances`).then((r) => r.data),

  createInstance: (id: string, data: Record<string, unknown>) =>
    api.post<unknown>(`/components/${id}/instances`, data).then((r) => r.data),

  installInstance: (instanceId: string, dieId: string, position: string) =>
    api.post<unknown>(`/components/instances/${instanceId}/install`, null,
      { params: { die_id: dieId, position } }).then((r) => r.data),

  removeInstance: (instanceId: string) =>
    api.post<unknown>(`/components/instances/${instanceId}/remove`, {}).then((r) => r.data),

  grindInstance: (instanceId: string, data: Record<string, unknown>) =>
    api.post<unknown>(`/components/instances/${instanceId}/grind`, data).then((r) => r.data),

  discardInstance: (instanceId: string, data: Record<string, unknown>) =>
    api.post<unknown>(`/components/instances/${instanceId}/discard`, data).then((r) => r.data),

  // ── 3D Models
  list3dModels: (id: string) =>
    api.get<unknown>(`/components/${id}/3d-models`).then((r) => r.data),

  upload3dModel: (id: string, formData: FormData) =>
    api.post<unknown>(`/components/${id}/3d-models`, formData,
      { headers: { 'Content-Type': 'multipart/form-data' } }).then((r) => r.data),

  delete3dModel: (id: string, modelId: string) =>
    api.delete<void>(`/components/${id}/3d-models/${modelId}`)
      .then((r) => r.data),

  set3dModelPrimary: (id: string, modelId: string) =>
    api.put<unknown>(`/components/${id}/3d-models/${modelId}/set-primary`, {})
      .then((r) => r.data),
}
