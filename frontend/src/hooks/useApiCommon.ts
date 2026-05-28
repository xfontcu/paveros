/**
 * API Common Hooks - useApiCommon
 *
 * Utilidades compartidas reutilizables para todas las operaciones API.
 * Incluye hooks para estado de carga, manejo de errores, reintentos y caché.
 */
import { useCallback, useState } from 'react'
import { useQueryClient, UseQueryResult } from '@tanstack/react-query'

/**
 * Hook para usar estado de carga manual durante operaciones asincrónicas
 * Útil para operaciones que no usan React Query (ej: file uploads, custom fetches)
 */
export function useLoading(initialState = false) {
  const [isLoading, setIsLoading] = useState(initialState)

  const withLoading = useCallback(async <T,>(fn: () => Promise<T>): Promise<T> => {
    try {
      setIsLoading(true)
      return await fn()
    } finally {
      setIsLoading(false)
    }
  }, [])

  return { isLoading, setIsLoading, withLoading }
}

/**
 * Hook para manejo centralizado de errores con reintentos
 * Proporciona una forma consistente de manejar y reintentar fallos
 */
export function useError() {
  const [error, setError] = useState<Error | null>(null)

  const clearError = useCallback(() => {
    setError(null)
  }, [])

  const handleError = useCallback((err: unknown) => {
    const error = err instanceof Error ? err : new Error(String(err))
    setError(error)
  }, [])

  return { error, setError, clearError, handleError }
}

/**
 * Hook para lógica de reintentos exponencial backoff
 * Ejecuta una función con reintentos automáticos y delay creciente
 */
export function useRetry(maxRetries = 3, baseDelayMs = 1000) {
  const [retryCount, setRetryCount] = useState(0)

  const executeWithRetry = useCallback(
    async <T,>(fn: () => Promise<T>): Promise<T> => {
      let lastError: Error | null = null

      for (let i = 0; i <= maxRetries; i++) {
        try {
          setRetryCount(i)
          return await fn()
        } catch (err) {
          lastError = err instanceof Error ? err : new Error(String(err))

          if (i < maxRetries) {
            const delayMs = baseDelayMs * Math.pow(2, i)
            await new Promise((resolve) => setTimeout(resolve, delayMs))
          }
        }
      }

      throw lastError || new Error('Max retries exceeded')
    },
    [maxRetries, baseDelayMs],
  )

  return { retryCount, executeWithRetry }
}

/**
 * Hook para invalidación manual de caché de React Query
 * Útil cuando necesitas actualizar caché después de operaciones externas
 */
export function useQueryInvalidation() {
  const queryClient = useQueryClient()

  const invalidateQueryKey = useCallback(
    (queryKey: string | string[]) => {
      if (typeof queryKey === 'string') {
        queryClient.invalidateQueries({ queryKey: [queryKey] })
      } else {
        queryClient.invalidateQueries({ queryKey })
      }
    },
    [queryClient],
  )

  const refetchQueries = useCallback(async (queryKey: string | string[]) => {
    if (typeof queryKey === 'string') {
      await queryClient.refetchQueries({ queryKey: [queryKey] })
    } else {
      await queryClient.refetchQueries({ queryKey })
    }
  }, [queryClient])

  const resetQueries = useCallback((queryKey: string | string[]) => {
    if (typeof queryKey === 'string') {
      queryClient.resetQueries({ queryKey: [queryKey] })
    } else {
      queryClient.resetQueries({ queryKey })
    }
  }, [queryClient])

  return { invalidateQueryKey, refetchQueries, resetQueries }
}

/**
 * Hook para combinar estado de múltiples queries
 * Devuelve estado consolidado: loading, error, data, hasError
 */
export function useCombinedQueries<T extends Record<string, UseQueryResult<any, Error>>>(
  queries: T,
): {
  isLoading: boolean
  isError: boolean
  errors: (Error | null)[]
  data: { [K in keyof T]: T[K]['data'] } | null
  status: 'loading' | 'error' | 'success'
} {
  const isLoading = Object.values(queries).some((q) => q.isLoading)
  const isError = Object.values(queries).some((q) => q.isError)
  const errors = Object.values(queries)
    .map((q) => q.error)
    .filter((e) => e !== null)

  const allSuccess = Object.values(queries).every((q) => q.isSuccess)
  const data = allSuccess
    ? (Object.entries(queries).reduce(
        (acc, [key, query]) => {
          acc[key] = query.data
          return acc
        },
        {} as { [K in keyof T]: T[K]['data'] },
      ) as { [K in keyof T]: T[K]['data'] })
    : null

  return {
    isLoading,
    isError,
    errors,
    data,
    status: isLoading ? 'loading' : isError ? 'error' : 'success',
  }
}

/**
 * Hook para polling simplificado con intervalo dinámico
 * Permite controlar cuándo hacer polling sin necesidad de refetchInterval manual
 */
export function usePolling(enabled = true) {
  const [isPolling, setIsPolling] = useState(enabled)

  const startPolling = useCallback(() => {
    setIsPolling(true)
  }, [])

  const stopPolling = useCallback(() => {
    setIsPolling(false)
  }, [])

  return { isPolling, startPolling, stopPolling }
}
