/**
 * useAuditTrail Hook
 *
 * Fetches and manages audit trail entries for a specific die with filtering
 * and polling support. Handles RLS access control.
 *
 * Location: F:\PaverOS\GrupoPaver\core\frontend\src\hooks\dies\useAuditTrail.ts
 */

import { useCallback, useEffect, useRef, useState } from 'react'

export interface AuditTrailEntry {
  id: string
  die_id: string
  action_type: 'CREATE' | 'UPDATE' | 'DELETE'
  user_id: string
  timestamp: string
  changes?: Record<string, unknown>
  description?: string
  [key: string]: unknown
}

export interface AuditTrailFilters {
  action_type?: 'CREATE' | 'UPDATE' | 'DELETE'
  [key: string]: unknown
}

export interface UseAuditTrailReturn {
  entries: AuditTrailEntry[]
  loading: boolean
  error: string | null
  filters: AuditTrailFilters
  setFilters(filter: AuditTrailFilters): void
}

/**
 * useAuditTrail Hook
 * Manages audit trail for a die with filtering and polling
 *
 * @param dieId - Die ID to fetch audit trail for
 * @param companyId - Company ID for RLS validation
 * @param pollInterval - Polling interval in ms (default: 60000ms)
 * @returns Object with audit entries, loading state, error state, and filter controls
 */
export function useAuditTrail(
  dieId: string,
  companyId: string,
  pollInterval = 60000
): UseAuditTrailReturn {
  // State
  const [entries, setEntries] = useState<AuditTrailEntry[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [filters, setFilters] = useState<AuditTrailFilters>({})
  const pollIntervalRef = useRef<ReturnType<typeof setInterval> | null>(null)

  /**
   * Fetch audit trail entries with optional filtering
   */
  const fetchAuditTrail = useCallback(async () => {
    if (!dieId || !companyId) {
      setError('Die ID and Company ID are required')
      setLoading(false)
      return
    }

    setLoading(true)
    setError(null)

    try {
      // Build query params from filters
      const params = new URLSearchParams()
      if (filters.action_type) {
        params.append('action_type', filters.action_type)
      }

      const queryString = params.toString()
      const url =
        `/api/v1/dies/${dieId}/audit-trail` + (queryString ? `?${queryString}` : '')

      const response = await fetch(url, {
        method: 'GET',
        headers: {
          'Content-Type': 'application/json',
          'X-Company-ID': companyId,
        },
      })

      if (!response.ok) {
        if (response.status === 403) {
          throw new Error('RLS: Access denied. Your company does not match this die.')
        } else if (response.status === 404) {
          throw new Error('Die not found or audit trail is empty.')
        } else {
          throw new Error(`HTTP ${response.status}: ${response.statusText}`)
        }
      }

      const data = await response.json()
      const auditEntries = Array.isArray(data) ? data : data.entries || []

      setEntries(auditEntries as AuditTrailEntry[])
      setError(null)
    } catch (err) {
      const errorMsg = err instanceof Error ? err.message : String(err)
      setError(errorMsg)
      setEntries([])
    } finally {
      setLoading(false)
    }
  }, [dieId, companyId, filters])

  /**
   * Update filters and refetch
   */
  const handleSetFilters = useCallback(
    (newFilters: AuditTrailFilters) => {
      setFilters(newFilters)
      // Refetch with new filters
      setLoading(true)
      setError(null)
    },
    []
  )

  /**
   * Refetch when dieId, companyId, or filters change
   */
  useEffect(() => {
    fetchAuditTrail()
  }, [fetchAuditTrail])

  /**
   * Set up polling interval on mount
   */
  useEffect(() => {
    if (pollInterval > 0) {
      pollIntervalRef.current = setInterval(() => {
        fetchAuditTrail()
      }, pollInterval)
    }

    return () => {
      if (pollIntervalRef.current) {
        clearInterval(pollIntervalRef.current)
      }
    }
  }, [pollInterval, fetchAuditTrail])

  return {
    entries,
    loading,
    error,
    filters,
    setFilters: handleSetFilters,
  }
}
