import { describe, it, expect } from 'vitest'
import { normalizeApiList } from '../normalizeApiList'

describe('normalizeApiList', () => {
  it('returns empty array for null', () => {
    expect(normalizeApiList(null)).toEqual([])
  })

  it('returns empty array for undefined', () => {
    expect(normalizeApiList(undefined)).toEqual([])
  })

  it('returns the array as-is when given an array', () => {
    const input = [{ id: 1 }, { id: 2 }]
    expect(normalizeApiList(input)).toBe(input)
  })

  it('returns empty array for an empty array', () => {
    expect(normalizeApiList([])).toEqual([])
  })

  it('extracts .results from a paginated response', () => {
    const items = [{ id: 'a' }, { id: 'b' }]
    expect(normalizeApiList({ results: items, count: 2 })).toBe(items)
  })

  it('extracts .data from a response envelope', () => {
    const items = [{ name: 'x' }]
    expect(normalizeApiList({ data: items })).toBe(items)
  })

  it('extracts .items from an items-based response', () => {
    const items = [{ code: 'P1' }, { code: 'P2' }]
    expect(normalizeApiList({ items, total: 2 })).toBe(items)
  })

  it('prefers .results over .data and .items', () => {
    const results = [{ id: 1 }]
    const data = [{ id: 2 }]
    const items = [{ id: 3 }]
    expect(normalizeApiList({ results, data, items })).toBe(results)
  })

  it('returns empty array for a non-array, non-object value (string)', () => {
    expect(normalizeApiList('hello')).toEqual([])
  })

  it('returns empty array for a number', () => {
    expect(normalizeApiList(42)).toEqual([])
  })

  it('returns empty array for a boolean', () => {
    expect(normalizeApiList(true)).toEqual([])
  })

  it('returns empty array for an object without results/data/items', () => {
    expect(normalizeApiList({ total: 5, page: 1 })).toEqual([])
  })

  it('returns empty array when results/data/items exist but are not arrays', () => {
    expect(normalizeApiList({ results: 'not-an-array' })).toEqual([])
    expect(normalizeApiList({ data: 42 })).toEqual([])
    expect(normalizeApiList({ items: {} })).toEqual([])
  })
})
