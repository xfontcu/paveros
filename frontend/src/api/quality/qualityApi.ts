/**
 * Quality API - Vision Inspection & QC
 */
import { api } from '../common/httpClient'

export const qualityApi = {
  list: (params?: Record<string, unknown>) =>
    api.get<unknown>('/quality/inspections', { params }).then((r) => r.data),

  get: (id: string) =>
    api.get<unknown>(`/quality/inspections/${id}`).then((r) => r.data),

  create: (data: Record<string, unknown>) =>
    api.post<unknown>('/quality/inspections', data).then((r) => r.data),

  uploadVision: (inspectionId: string, formData: FormData) =>
    api.post<unknown>(`/quality/inspections/${inspectionId}/vision`, formData,
      { headers: { 'Content-Type': 'multipart/form-data' } }).then((r) => r.data),

  getDefects: (inspectionId: string) =>
    api.get<unknown>(`/quality/inspections/${inspectionId}/defects`)
      .then((r) => r.data),

  recordDefect: (inspectionId: string, data: Record<string, unknown>) =>
    api.post<unknown>(`/quality/inspections/${inspectionId}/defects`, data)
      .then((r) => r.data),
}
