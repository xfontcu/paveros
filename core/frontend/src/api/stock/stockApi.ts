/**
 * Stock API - Almacén Management
 */
import { api } from '../common/httpClient'
import type { StockLevel, StockAlert, StockMovement } from './types'

export const stockApi = {
  getLevels: (params?: Record<string, unknown>) =>
    api.get<StockLevel[]>('/stock/levels', { params }).then((r) => r.data),

  getAlerts: (companyId?: number) =>
    api.get<StockAlert[]>('/stock/alerts', { params: { company_id: companyId } })
      .then((r) => r.data),

  createMovement: (data: Record<string, unknown>) =>
    api.post<StockMovement>('/stock/movements', data).then((r) => r.data),

  getMovements: (params?: Record<string, unknown>) =>
    api.get<StockMovement[]>('/stock/movements', { params }).then((r) => r.data),
}
