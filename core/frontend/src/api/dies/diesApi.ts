/**
 * Dies API - Troqueles Management
 */
import { api } from '../common/httpClient'
import type {
  Die,
  DieCreate,
  DieUpdate,
  Product,
  Component,
  DieLifecycleEvent,
  DieCheckNumberResponse,
  DieNextNumberResponse,
} from './types'

export const diesApi = {
  /**
   * List all dies with optional filtering
   */
  list: (params?: Record<string, unknown>) =>
    api.get<Die[]>('/dies/', { params }).then((r) => r.data),

  /**
   * Get a specific die by ID
   */
  get: (id: string) =>
    api.get<Die>(`/dies/${id}`).then((r) => r.data),

  /**
   * Create a new die
   */
  create: (data: DieCreate) =>
    api.post<Die>('/dies/', data).then((r) => r.data),

  /**
   * Update a die
   */
  update: (id: string, data: DieUpdate) =>
    api.put<Die>(`/dies/${id}`, data).then((r) => r.data),

  /**
   * Check if die number exists
   */
  checkNumber: (die_number: string) =>
    api.get<DieCheckNumberResponse>('/dies/check-number', {
      params: { die_number },
    })
    .then((r) => r.data),

  /**
   * Get next die number (auto-increment)
   */
  nextNumber: (prefix?: string) =>
    api.get<DieNextNumberResponse>('/dies/next-number', {
      params: { prefix: prefix || 'M' },
    })
    .then((r) => r.data),

  /**
   * Get products associated with a die
   */
  getProducts: (id: string) =>
    api.get<Product[]>(`/dies/${id}/products`).then((r) => r.data),

  /**
   * Add a product to a die
   */
  addProduct: (
    id: string,
    params: {
      product_id: string
      cavities?: number
      parts_per_stroke?: number
      is_primary?: boolean
    }
  ) =>
    api.post<Product>(`/dies/${id}/products`, null, { params }).then((r) => r.data),

  /**
   * Remove a product from a die
   */
  removeProduct: (id: string, mapId: string) =>
    api.delete<void>(`/dies/${id}/products/${mapId}`).then((r) => r.data),

  /**
   * Get components of a die
   */
  getComponents: (id: string) =>
    api.get<Component[]>(`/dies/${id}/components`).then((r) => r.data),

  /**
   * Get Bill of Materials for a die
   */
  getBom: (id: string) =>
    api.get<unknown>(`/dies/${id}/bom`).then((r) => r.data),

  /**
   * Get work orders for a die
   */
  getWorkOrders: (id: string) =>
    api.get<unknown>(`/dies/${id}/work-orders`).then((r) => r.data),

  /**
   * Get lifecycle history for a die
   */
  getLifecycle: (id: string) =>
    api.get<DieLifecycleEvent[]>(`/dies/${id}/lifecycle`).then((r) => r.data),
}
