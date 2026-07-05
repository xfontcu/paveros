/**
 * Sync Service — PaverBD Offline/Online Sync
 *
 * Handles schema version compatibility checks, retry logic (exponential backoff),
 * and delegated sync operations for department-scoped data.
 *
 * Retry strategy: 1s → 2s → 4s = 7s total (3 attempts)
 * Success criteria: status === 'SUCCESS' or tables_synced.length > 0
 */

export interface SyncPayload {
  depto_id: string
  tables: string[]
  force_full_sync?: boolean
}

export interface SyncResult {
  status: 'SUCCESS' | 'FAILED' | 'RETRY'
  tables_synced?: string[]
  error?: string
  retry_count?: number
  timestamp?: string
}

export interface SchemaVersionCheck {
  current_version: number
  latest_version: number
  compatible: boolean
  gap: number
}

/**
 * SyncService — Orchestrates offline/online sync with retry and validation
 */
export class SyncService {
  private maxRetries = 3
  private baseDelay = 1000 // milliseconds
  private apiBaseURL = '/api/v1'

  /**
   * Primary sync entry point
   * @param payload Sync request (depto_id, table list, force_full flag)
   * @returns Sync result with status and synced table list
   */
  async sync(payload: SyncPayload): Promise<SyncResult> {
    return this.retryWithBackoff(async () => {
      // Step 1: Validate schema version compatibility
      await this.validateSchemaVersion(payload.depto_id)

      // Step 2: Sync each table in order
      const synced: string[] = []
      for (const table of payload.tables) {
        try {
          await this.syncTable(payload.depto_id, table, payload.force_full_sync || false)
          synced.push(table)
        } catch (error) {
          // Log but continue syncing remaining tables (best-effort)
          console.warn(`Sync failed for table ${table}:`, error)
        }
      }

      // Step 3: Return success if at least one table synced
      if (synced.length > 0) {
        return {
          status: 'SUCCESS',
          tables_synced: synced,
          timestamp: new Date().toISOString(),
        }
      } else {
        throw new Error('No tables synced successfully')
      }
    })
  }

  /**
   * Retry logic with exponential backoff
   * @param fn Async operation to retry
   * @param attempt Current attempt number (0-indexed)
   * @returns Operation result or failure SyncResult
   */
  private async retryWithBackoff<T>(
    fn: () => Promise<T>,
    attempt: number = 0
  ): Promise<T | SyncResult> {
    try {
      return await fn()
    } catch (error) {
      if (attempt < this.maxRetries - 1) {
        // Calculate exponential backoff: 1s, 2s, 4s
        const delay = this.baseDelay * Math.pow(2, attempt)
        console.warn(
          `Sync attempt ${attempt + 1} failed, retrying in ${delay}ms:`,
          error
        )
        await this.sleep(delay)
        return this.retryWithBackoff(fn, attempt + 1)
      } else {
        // All retries exhausted
        return {
          status: 'FAILED',
          error: String(error),
          retry_count: attempt,
          timestamp: new Date().toISOString(),
        }
      }
    }
  }

  /**
   * Validate schema version compatibility
   * Throws if gap > 50 versions (incompatible)
   * @param depto_id Department ID
   */
  private async validateSchemaVersion(depto_id: string): Promise<void> {
    try {
      const response = await fetch(
        `${this.apiBaseURL}/sync/schema-version-check?depto_id=${encodeURIComponent(depto_id)}`,
        {
          method: 'GET',
          headers: { 'Content-Type': 'application/json' },
        }
      )

      if (!response.ok) {
        throw new Error(`Schema check HTTP ${response.status}`)
      }

      const check: SchemaVersionCheck = await response.json()

      if (!check.compatible) {
        throw new Error(
          `Schema incompatible: local v${check.current_version}, server v${check.latest_version}, gap=${check.gap}`
        )
      }

      if (check.gap > 50) {
        throw new Error(
          `Schema gap too large (${check.gap} versions). Manual migration required.`
        )
      }
    } catch (error) {
      throw new Error(`Schema validation failed: ${error}`)
    }
  }

  /**
   * Sync a single table (delegated to backend sync-table endpoint)
   * Routes to appropriate pattern: append-only, merge, replay, or validate
   *
   * @param depto_id Department ID
   * @param table Table name
   * @param force_full Whether to force full sync (vs. incremental)
   */
  private async syncTable(
    depto_id: string,
    table: string,
    force_full: boolean
  ): Promise<void> {
    const response = await fetch(`${this.apiBaseURL}/sync/table`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        depto_id,
        table,
        force_full,
      }),
    })

    if (!response.ok) {
      throw new Error(
        `Sync table ${table} failed: HTTP ${response.status} ${response.statusText}`
      )
    }

    const result = await response.json()
    if (result.status !== 'success') {
      throw new Error(`Table sync returned non-success: ${result.status}`)
    }
  }

  /**
   * Helper: Sleep for N milliseconds
   */
  private sleep(ms: number): Promise<void> {
    return new Promise((resolve) => setTimeout(resolve, ms))
  }

  /**
   * Get current sync status
   * @returns Status info (useful for UI progress indication)
   */
  async getStatus(): Promise<{ synced: boolean; last_sync: string | null }> {
    try {
      const response = await fetch(`${this.apiBaseURL}/sync/status`, {
        method: 'GET',
        headers: { 'Content-Type': 'application/json' },
      })

      if (!response.ok) {
        return { synced: false, last_sync: null }
      }

      const data = await response.json()
      return {
        synced: data.is_synced === true,
        last_sync: data.last_sync_at || null,
      }
    } catch {
      return { synced: false, last_sync: null }
    }
  }

  /**
   * Abort ongoing sync operation
   */
  async abort(): Promise<void> {
    try {
      await fetch(`${this.apiBaseURL}/sync/abort`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
      })
    } catch (error) {
      console.warn('Failed to abort sync:', error)
    }
  }
}

/**
 * Singleton instance for global access
 */
export const syncService = new SyncService()
