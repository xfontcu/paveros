/**
 * API Hooks - Main Export Index
 *
 * Aggregates all domain-based hooks following React Query patterns.
 * Each domain hook file is independently importable.
 */

// RBAC hooks
export {
  useRoles,
  useRole,
  usePermissions,
  useMyPermissions,
  useUserRoles,
  useAssignRole,
  useSwitchContext,
  useContexts,
} from './useRbacApi'

// Common utilities
export {
  useLoading,
  useError,
  useRetry,
  useQueryInvalidation,
  useCombinedQueries,
  usePolling,
} from './useApiCommon'

// Sprint 3 — Nexus Fractal Queues
export {
  useNexusQueueHealth,
  useDepartmentQueue,
  useCompanyQueue,
  useHoldingQueue,
  useNexusEnqueue,
  useNexusGetNext,
  useNexusDetectBottleneck,
  useNexusConsolidate,
  useNexusOrchestrate,
} from './useNexusQueues'

// Sprint 3 — Notario RFC 3161
export {
  useNotaryDashboard,
  useNotaryValidations,
  useNotaryValidate,
  useNotaryTimestampSeal,
  useNotaryVerifyChain,
  useNotaryAuditConsolidated,
} from './useNotaryChain'

// Sprint 3 — Fractal Compliance & Dashboards V243
export {
  useFractalCompliance,
  useDashboardOperator,
  useDashboardSupervisorV243,
  useDashboardController,
  useDashboardAuditorIatf,
  useDashboardDirector,
  useDashboardAdmin,
  useDashboardAlertsActive,
} from './useFractalCompliance'

// Sprint 4 — WebAuthn FIDO2 Real + GDPR
export { useWebAuthnRegister } from './useWebAuthnRegister'
export { useWebAuthnAuth } from './useWebAuthnAuth'
export { useGDPRConsents } from './useGDPRConsents'
export type { GDPRConsent, ConsentType, GDPRConsentsData } from './useGDPRConsents'
