/**
 * Masters API - Reference Data Management
 */
import { api } from '../common/httpClient'

export const mastersApi = {
  getMaterials: () =>
    api.get<unknown>('/masters/materials').then((r) => r.data),

  getCoatings: () =>
    api.get<unknown>('/masters/coatings').then((r) => r.data),

  getSuppliers: () =>
    api.get<unknown>('/masters/suppliers').then((r) => r.data),

  getLocations: () =>
    api.get<unknown>('/masters/locations').then((r) => r.data),

  getProcessTypes: () =>
    api.get<unknown>('/masters/process-types').then((r) => r.data),

  getPressLines: () =>
    api.get<unknown>('/masters/press-lines').then((r) => r.data),
}
