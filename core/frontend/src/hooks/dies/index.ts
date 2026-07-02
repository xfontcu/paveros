/**
 * Dies Hooks - Barrel Export
 *
 * Central export point for all dies/spare-parts custom hooks.
 * Location: F:\PaverOS\GrupoPaver\core\frontend\src\hooks\dies\index.ts
 */

export { useSparePartsData } from './useSparePartsData'
export type { UseSparePartsDataReturn as UseSparePartsDataReturn, DieListItem, DieResponse } from './useSparePartsData'

export { useAuditTrail } from './useAuditTrail'
export type { AuditTrailEntry, AuditTrailFilters, UseAuditTrailReturn } from './useAuditTrail'

export { useDieForm } from './useDieForm'
export type { UseDieFormReturn } from './useDieForm'

export { useDieNumber } from './useDieNumber'
export type { UseDieNumberReturn } from './useDieNumber'
