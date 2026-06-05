/**
 * Request Configuration - PaverBD API Constants
 */

// API Base URL (configured in httpClient.ts, included here for reference)
export const API_BASE = import.meta.env.VITE_API_BASE || '/api/v1'

// Request Timeouts (milliseconds)
export const REQUEST_TIMEOUTS = {
  SHORT: 5000, // 5s - Quick operations (list, get, simple mutations)
  NORMAL: 15000, // 15s - Standard operations
  LONG: 30000, // 30s - Slow operations (uploads, heavy computations)
  EXTRA_LONG: 60000, // 60s - Very long operations (migrations, exports)
} as const

// Query Key Factories (for React Query caching)
export const QUERY_KEYS = {
  dies: {
    all: ['dies'] as const,
    lists: () => [...QUERY_KEYS.dies.all, 'list'] as const,
    list: (filters?: Record<string, unknown>) => [...QUERY_KEYS.dies.lists(), { filters }] as const,
    details: () => [...QUERY_KEYS.dies.all, 'detail'] as const,
    detail: (id: string) => [...QUERY_KEYS.dies.details(), id] as const,
  },
  components: {
    all: ['components'] as const,
    lists: () => [...QUERY_KEYS.components.all, 'list'] as const,
    list: (filters?: Record<string, unknown>) => [...QUERY_KEYS.components.lists(), { filters }] as const,
    details: () => [...QUERY_KEYS.components.all, 'detail'] as const,
    detail: (id: string) => [...QUERY_KEYS.components.details(), id] as const,
  },
  workOrders: {
    all: ['workOrders'] as const,
    lists: () => [...QUERY_KEYS.workOrders.all, 'list'] as const,
    list: (filters?: Record<string, unknown>) => [...QUERY_KEYS.workOrders.lists(), { filters }] as const,
    details: () => [...QUERY_KEYS.workOrders.all, 'detail'] as const,
    detail: (id: string) => [...QUERY_KEYS.workOrders.details(), id] as const,
  },
  stock: {
    all: ['stock'] as const,
    levels: (filters?: Record<string, unknown>) => [...QUERY_KEYS.stock.all, 'levels', { filters }] as const,
    alerts: () => [...QUERY_KEYS.stock.all, 'alerts'] as const,
  },
  dashboard: {
    all: ['dashboard'] as const,
    summary: () => [...QUERY_KEYS.dashboard.all, 'summary'] as const,
    kpis: () => [...QUERY_KEYS.dashboard.all, 'kpis'] as const,
  },
  auth: {
    all: ['auth'] as const,
    user: () => [...QUERY_KEYS.auth.all, 'user'] as const,
    permissions: () => [...QUERY_KEYS.auth.all, 'permissions'] as const,
  },
  rbac: {
    all: ['rbac'] as const,
    roles: () => [...QUERY_KEYS.rbac.all, 'roles'] as const,
    permissions: () => [...QUERY_KEYS.rbac.all, 'permissions'] as const,
  },
  masters: {
    all: ['masters'] as const,
    materials: () => [...QUERY_KEYS.masters.all, 'materials'] as const,
    coatings: () => [...QUERY_KEYS.masters.all, 'coatings'] as const,
    suppliers: () => [...QUERY_KEYS.masters.all, 'suppliers'] as const,
    locations: () => [...QUERY_KEYS.masters.all, 'locations'] as const,
    processTypes: () => [...QUERY_KEYS.masters.all, 'processTypes'] as const,
    pressLines: () => [...QUERY_KEYS.masters.all, 'pressLines'] as const,
  },
  dome: {
    all: ['dome'] as const,
    systemState: () => [...QUERY_KEYS.dome.all, 'systemState'] as const,
    simulations: () => [...QUERY_KEYS.dome.all, 'simulations'] as const,
  },
  audit: {
    all: ['audit'] as const,
    log: (filters?: Record<string, unknown>) => [...QUERY_KEYS.audit.all, 'log', { filters }] as const,
  },
  machines: {
    all: ['machines'] as const,
    lists: () => [...QUERY_KEYS.machines.all, 'list'] as const,
    list: (filters?: Record<string, unknown>) => [...QUERY_KEYS.machines.lists(), { filters }] as const,
    details: () => [...QUERY_KEYS.machines.all, 'detail'] as const,
    detail: (id: string) => [...QUERY_KEYS.machines.details(), id] as const,
  },
  quality: {
    all: ['quality'] as const,
    inspections: (filters?: Record<string, unknown>) => [...QUERY_KEYS.quality.all, 'inspections', { filters }] as const,
    details: () => [...QUERY_KEYS.quality.all, 'detail'] as const,
    detail: (id: string) => [...QUERY_KEYS.quality.details(), id] as const,
    lists: () => [...QUERY_KEYS.quality.all, 'list'] as const,
  },
  manufacturingOrders: {
    all: ['manufacturingOrders'] as const,
    lists: () => [...QUERY_KEYS.manufacturingOrders.all, 'list'] as const,
    list: (filters?: Record<string, unknown>) => [...QUERY_KEYS.manufacturingOrders.lists(), { filters }] as const,
    details: () => [...QUERY_KEYS.manufacturingOrders.all, 'detail'] as const,
    detail: (id: string) => [...QUERY_KEYS.manufacturingOrders.details(), id] as const,
  },
} as const

// HTTP Status Codes
export const HTTP_STATUS = {
  OK: 200,
  CREATED: 201,
  NO_CONTENT: 204,
  BAD_REQUEST: 400,
  UNAUTHORIZED: 401,
  FORBIDDEN: 403,
  NOT_FOUND: 404,
  CONFLICT: 409,
  INTERNAL_SERVER_ERROR: 500,
  SERVICE_UNAVAILABLE: 503,
} as const

// Default Headers
export const DEFAULT_HEADERS = {
  'Content-Type': 'application/json',
  Accept: 'application/json',
} as const

// Retry Configuration
export const RETRY_CONFIG = {
  maxRetries: 3,
  retryDelay: 1000, // Start at 1s
  retryDelayMultiplier: 2, // Exponential backoff: 1s → 2s → 4s
  retryableStatuses: [408, 429, 500, 502, 503, 504], // Timeout, rate limit, server errors
} as const
