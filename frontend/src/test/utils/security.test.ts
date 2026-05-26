import { describe, it, expect, vi, beforeEach } from 'vitest'

// We need to mock import.meta.env before importing the module
// The security module reads import.meta.env.PROD at load time

describe('security module', () => {
  describe('secureFetch', () => {
    it('adds X-Request-Time and X-Client-Version headers', async () => {
      // Mock window.fetch to capture calls
      const originalFetch = window.fetch
      const mockFetch = vi.fn().mockResolvedValue(new Response('ok'))
      window.fetch = mockFetch

      // Dynamic import to get the secureFetch after our mock is in place
      // We need to reset the module to pick up our mock
      const { secureFetch } = await import('../../security')

      await secureFetch('https://example.com/api/test', {
        method: 'GET',
      })

      expect(mockFetch).toHaveBeenCalledTimes(1)
      const callArgs = mockFetch.mock.calls[0]
      expect(callArgs[0]).toBe('https://example.com/api/test')

      const headers = callArgs[1].headers as Headers
      expect(headers.get('X-Request-Time')).toBeTruthy()
      expect(headers.get('X-Client-Version')).toBeTruthy()

      // X-Request-Time should be a valid timestamp
      const timestamp = Number(headers.get('X-Request-Time'))
      expect(timestamp).toBeGreaterThan(0)
      expect(timestamp).toBeLessThanOrEqual(Date.now())

      // Restore
      window.fetch = originalFetch
    })
  })

  describe('initSecurity', () => {
    beforeEach(() => {
      vi.restoreAllMocks()
    })

    it('is a function that can be called without errors', async () => {
      const { initSecurity } = await import('../../security')
      expect(typeof initSecurity).toBe('function')
      // Should not throw
      expect(() => initSecurity()).not.toThrow()
    })

    it('registers keydown event listener for DevTools blocking', async () => {
      const addEventSpy = vi.spyOn(document, 'addEventListener')

      // Reset module to re-run initSecurity with fresh state
      vi.resetModules()
      const { initSecurity } = await import('../../security')
      initSecurity()

      // Should have registered a keydown listener
      const keydownCalls = addEventSpy.mock.calls.filter(
        (call) => call[0] === 'keydown'
      )
      expect(keydownCalls.length).toBeGreaterThan(0)

      addEventSpy.mockRestore()
    })

    it('registers dragover and drop prevention', async () => {
      const addEventSpy = vi.spyOn(document, 'addEventListener')

      vi.resetModules()
      const { initSecurity } = await import('../../security')
      initSecurity()

      const dragoverCalls = addEventSpy.mock.calls.filter(
        (call) => call[0] === 'dragover'
      )
      const dropCalls = addEventSpy.mock.calls.filter(
        (call) => call[0] === 'drop'
      )
      expect(dragoverCalls.length).toBeGreaterThan(0)
      expect(dropCalls.length).toBeGreaterThan(0)

      addEventSpy.mockRestore()
    })
  })
})
