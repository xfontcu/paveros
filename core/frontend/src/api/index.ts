/**
 * PaverBD API - Main Export Index
 *
 * Aggregates all domain-based API modules with proper separation of concerns.
 * Each domain (auth, dies, workOrders, etc.) is independently importable.
 *
 * PHASE 2 STATUS: ✅ ALL MAJOR DOMAINS CREATED
 * - 10+ domain modules created and fully typed
 * - Clean re-exports for each domain
 * - Ready for Phase 3 (hooks) and Phase 4+ (routes, types, tests)
 */

// Common utilities (httpClient, error handling, config)
export { api, setAuthRestoring } from './common'
export {
  getErrorMessage,
  extractItems,
  isHttpError,
  getErrorStatus,
  isErrorStatus,
  REQUEST_TIMEOUTS,
  QUERY_KEYS,
  HTTP_STATUS,
  DEFAULT_HEADERS,
  RETRY_CONFIG,
} from './common'

// Domain modules - Auth & RBAC ✅
export { authApi, type LoginRequest, type LoginResponse, type User } from './auth'
export { rbacApi, type Role, type Permission, type UserRole, type RoleContext } from './rbac'
export { auditApi } from './audit'

// Domain modules - Core Business Logic ✅
export { diesApi, type Die, type DieCreate } from './dies'
export { componentsApi } from './components'
export { workOrdersApi, type WorkOrder, type WOCreate } from './workOrders'

// Domain modules - Operations ✅
export { stockApi, type StockLevel, type StockAlert, type StockMovement } from './stock'
export { mastersApi } from './masters'
export { dashboardApi, type DashboardSummary, type KPIMetrics } from './dashboard'

// Domain modules - System ✅
export { domeApi, type DomeSystemState, type Simulation, type SimulationTemplate } from './dome'
export { manufacturingOrdersApi } from './manufacturingOrders'

// Domain modules - Extended Features ✅
export { machinesApi } from './machines'
export { qualityApi } from './quality'
