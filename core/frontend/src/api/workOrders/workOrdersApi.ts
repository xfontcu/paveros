/**
 * Work Orders API - Órdenes de Trabajo Management
 */
import { api } from '../common/httpClient'
import type {
  WorkOrder,
  WOCreate,
  WOUpdate,
  WOComponent,
  WOOperation,
  MaintenanceSheet,
  AvailableReplacement,
} from './types'

export const workOrdersApi = {
  list: (params?: Record<string, unknown>) =>
    api.get<WorkOrder[]>('/work-orders/', { params }).then((r) => r.data),

  get: (id: string) =>
    api.get<WorkOrder>(`/work-orders/${id}`).then((r) => r.data),

  create: (data: WOCreate) =>
    api.post<WorkOrder>('/work-orders/', data).then((r) => r.data),

  update: (id: string, data: WOUpdate) =>
    api.put<WorkOrder>(`/work-orders/${id}`, data).then((r) => r.data),

  // State transitions
  assign: (id: string, data: { assigned_to: string; scheduled_date?: string }) =>
    api.post<WorkOrder>(`/work-orders/${id}/assign`, data).then((r) => r.data),

  start: (id: string) =>
    api.post<WorkOrder>(`/work-orders/${id}/start`, {}).then((r) => r.data),

  hold: (id: string) =>
    api.post<WorkOrder>(`/work-orders/${id}/hold`, {}).then((r) => r.data),

  resume: (id: string) =>
    api.post<WorkOrder>(`/work-orders/${id}/resume`, {}).then((r) => r.data),

  cancel: (id: string, reason: string) =>
    api.post<WorkOrder>(`/work-orders/${id}/cancel`, { reason }).then((r) => r.data),

  complete: (id: string) =>
    api.post<WorkOrder>(`/work-orders/${id}/complete`, {}).then((r) => r.data),

  // Components
  listComponents: (woId: string) =>
    api.get<WOComponent[]>(`/work-orders/${woId}/components`).then((r) => r.data),

  addComponent: (woId: string, data: Record<string, unknown>) =>
    api.post<WOComponent>(`/work-orders/${woId}/components`, data).then((r) => r.data),

  // Operations
  listOperations: (woId: string) =>
    api.get<WOOperation[]>(`/work-orders/${woId}/operations`).then((r) => r.data),

  createOperation: (woId: string, data: Record<string, unknown>) =>
    api.post<WOOperation>(`/work-orders/${woId}/operations`, data).then((r) => r.data),

  updateOperation: (woId: string, opId: string, data: Record<string, unknown>) =>
    api.put<WOOperation>(`/work-orders/${woId}/operations/${opId}`, data).then((r) => r.data),

  deleteOperation: (woId: string, opId: string) =>
    api.delete<void>(`/work-orders/${woId}/operations/${opId}`).then((r) => r.data),

  reorderOperations: (woId: string, operations: Array<{ operation_id: string; sequence_order: number }>) =>
    api.put<void>(`/work-orders/${woId}/operations-reorder`, { operations }).then((r) => r.data),

  // Maintenance
  maintenanceSheet: (id: string) =>
    api.get<MaintenanceSheet>(`/work-orders/${id}/maintenance-sheet`).then((r) => r.data),

  availableReplacements: (woId: string, compDefId: string) =>
    api.get<AvailableReplacement[]>(`/work-orders/${woId}/available-replacements/${compDefId}`)
      .then((r) => r.data),
}
