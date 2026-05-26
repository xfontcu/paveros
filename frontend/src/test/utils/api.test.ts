import { describe, it, expect, vi } from 'vitest'

// Mock axios before importing api
vi.mock('axios', () => {
  const mockInterceptors = {
    request: { use: vi.fn() },
    response: { use: vi.fn() },
  }
  const mockInstance = {
    get: vi.fn(),
    post: vi.fn(),
    put: vi.fn(),
    delete: vi.fn(),
    patch: vi.fn(),
    interceptors: mockInterceptors,
    defaults: { baseURL: '/api/v1', headers: { common: {} } },
  }
  return {
    default: {
      create: vi.fn(() => mockInstance),
    },
  }
})

// Import after mock
import { getErrorMessage, extractItems } from '../../services/api'

describe('getErrorMessage', () => {
  it('returns fallback for null/undefined errors', () => {
    expect(getErrorMessage(null)).toBe('Error inesperado')
    expect(getErrorMessage(undefined)).toBe('Error inesperado')
  })

  it('returns custom fallback when provided', () => {
    expect(getErrorMessage(null, 'Custom error')).toBe('Custom error')
  })

  it('extracts detail string from axios error response', () => {
    const err = {
      response: {
        data: { detail: 'User not found' },
        status: 404,
      },
    }
    expect(getErrorMessage(err)).toBe('User not found')
  })

  it('handles Pydantic v2 validation errors array', () => {
    const err = {
      response: {
        data: {
          detail: [
            { msg: 'field required', loc: ['body', 'email'] },
            { msg: 'invalid format', loc: ['body', 'name'] },
          ],
        },
      },
    }
    const result = getErrorMessage(err)
    expect(result).toContain('email: field required')
    expect(result).toContain('name: invalid format')
  })

  it('falls back to error.message', () => {
    const err = { message: 'Network Error' }
    expect(getErrorMessage(err)).toBe('Network Error')
  })

  it('returns fallback for non-object errors', () => {
    expect(getErrorMessage('string error')).toBe('Error inesperado')
    expect(getErrorMessage(42)).toBe('Error inesperado')
  })
})

describe('extractItems', () => {
  it('returns the array directly if data is an array', () => {
    const data = [1, 2, 3]
    expect(extractItems(data)).toEqual([1, 2, 3])
  })

  it('extracts items key from object', () => {
    const data = { items: [{ id: 1 }, { id: 2 }], total: 2 }
    expect(extractItems(data)).toEqual([{ id: 1 }, { id: 2 }])
  })

  it('extracts custom key from object', () => {
    const data = { results: ['a', 'b'] }
    expect(extractItems(data, 'results')).toEqual(['a', 'b'])
  })

  it('returns empty array when key not found', () => {
    const data = { other: [1, 2] }
    expect(extractItems(data)).toEqual([])
  })

  it('returns empty array for null/undefined', () => {
    expect(extractItems(null)).toEqual([])
    expect(extractItems(undefined)).toEqual([])
  })
})
