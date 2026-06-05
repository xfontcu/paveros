import { describe, it, expect, beforeEach, afterEach, vi } from 'vitest'
import { render, screen, act } from '@testing-library/react'
import { ServiceWorkerUpdateBanner } from '../ServiceWorkerUpdateBanner'

describe('ServiceWorkerUpdateBanner', () => {
  let listeners: Array<(e: MessageEvent) => void> = []

  beforeEach(() => {
    listeners = []
    Object.defineProperty(window, 'navigator', {
      configurable: true,
      value: {
        ...window.navigator,
        serviceWorker: {
          addEventListener: vi.fn((_evt: string, cb: (e: MessageEvent) => void) => {
            listeners.push(cb)
          }),
          removeEventListener: vi.fn((_evt: string, cb: (e: MessageEvent) => void) => {
            listeners = listeners.filter(l => l !== cb)
          }),
        },
      },
    })
  })

  afterEach(() => {
    vi.restoreAllMocks()
  })

  it('does not render banner initially', () => {
    render(<ServiceWorkerUpdateBanner />)
    expect(screen.queryByText(/Nueva versión disponible/i)).toBeNull()
  })

  it('renders banner when SW_UPDATED message arrives', () => {
    render(<ServiceWorkerUpdateBanner />)
    act(() => {
      listeners.forEach(cb => cb({ data: { type: 'SW_UPDATED', version: 'paverbd-v4' } } as MessageEvent))
    })
    expect(screen.getByText(/Nueva versión disponible/i)).toBeInTheDocument()
    expect(screen.getByText(/paverbd-v4/)).toBeInTheDocument()
    expect(screen.getByRole('button', { name: /Recargar/i })).toBeInTheDocument()
  })

  it('ignores other message types', () => {
    render(<ServiceWorkerUpdateBanner />)
    act(() => {
      listeners.forEach(cb => cb({ data: { type: 'SOMETHING_ELSE' } } as MessageEvent))
    })
    expect(screen.queryByText(/Nueva versión disponible/i)).toBeNull()
  })
})
