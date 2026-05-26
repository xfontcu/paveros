/**
 * dashboardApi (services layer) — V243
 *
 * Adaptador sobre el módulo api/dashboard/dashboardApi que expone los nuevos
 * endpoints de dashboards por rol introducidos en la migración V243.
 *
 * Los componentes que usen este archivo obtienen una interfaz unificada
 * sin depender directamente de la capa api/.
 */
export { dashboardApi } from '../api/dashboard'

// Re-exportar también los roleDashboards del servicio api.ts mono-archivo
export { roleDashboards } from './api'
