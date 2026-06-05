/**
 * Masters API - Reference Data Management
 */
import { api } from '../common/httpClient'

/** Payload de alta de un tipo de proceso en engineering.process_types */
export interface ProcessTypeCreate {
  code: string
  name: string
  description?: string
}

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

  /**
   * Alta de nuevo tipo de proceso.
   * Solo ejecutable por usuarios con permiso masters.write (ROL47 L7).
   * Backend genera el UUID; code debe ser unico en engineering.process_types.
   */
  createProcessType: (payload: ProcessTypeCreate) =>
    api.post<unknown>('/masters/process-types', payload).then((r) => r.data),
}
