/**
 * Normalizes API responses that may return an object with a results/data/items array
 * or directly an array. Ensures the result is always T[].
 */
export function normalizeApiList<T = Record<string, unknown>>(
  data: unknown
): T[] {
  if (Array.isArray(data)) return data as T[]
  if (data && typeof data === 'object') {
    const obj = data as Record<string, unknown>
    // Common paginated response shapes
    if (Array.isArray(obj.results)) return obj.results as T[]
    if (Array.isArray(obj.data)) return obj.data as T[]
    if (Array.isArray(obj.items)) return obj.items as T[]
  }
  return []
}
