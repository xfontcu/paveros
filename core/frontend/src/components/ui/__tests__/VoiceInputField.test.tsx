/**
 * VoiceInputField.test.tsx — vitest + react-testing-library
 *
 * Cubre el contrato Zero-Typing Pilar 2:
 *  - render mic + textarea
 *  - click mic → recording state (MediaRecorder mock)
 *  - stop → POST /stt/upload (uploadAudio mock)
 *  - onChange con transcript tras polling DONE
 */
import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest'
import { render, screen, fireEvent, waitFor, act } from '@testing-library/react'

vi.mock('react-i18next', () => ({
  useTranslation: () => ({
    t: (k: string) => k,
    i18n: { changeLanguage: vi.fn() },
  }),
}))

const mockUpload = vi.fn()
const mockGetAudio = vi.fn()

vi.mock('../../../api/stt', async () => {
  const actual = await vi.importActual<typeof import('../../../api/stt')>('../../../api/stt')
  return {
    ...actual,
    uploadAudio: (...args: unknown[]) => mockUpload(...args),
    getAudio: (...args: unknown[]) => mockGetAudio(...args),
  }
})

import VoiceInputField from '../VoiceInputField'

// ────────────────────────────────────────────────────────────────────────────
// MediaRecorder + getUserMedia mocks (jsdom no los provee).
// ────────────────────────────────────────────────────────────────────────────

interface MockMediaRecorder {
  state: string
  mimeType: string
  start: ReturnType<typeof vi.fn>
  stop: ReturnType<typeof vi.fn>
  addEventListener: (ev: string, cb: (e?: unknown) => void) => void
  removeEventListener: (ev: string, cb: (e?: unknown) => void) => void
  _listeners: Record<string, Array<(e?: unknown) => void>>
  _fire: (ev: string, payload?: unknown) => void
}

function installMediaRecorderMock(): { instances: MockMediaRecorder[] } {
  const instances: MockMediaRecorder[] = []
  class FakeMR implements MockMediaRecorder {
    state = 'inactive'
    mimeType = 'audio/webm'
    _listeners: Record<string, Array<(e?: unknown) => void>> = {}
    start = vi.fn(() => {
      this.state = 'recording'
    })
    stop = vi.fn(() => {
      this.state = 'inactive'
      // Simular chunk emitido + evento stop.
      this._fire('dataavailable', { data: new Blob(['fake-audio'], { type: 'audio/webm' }) })
      this._fire('stop')
    })
    addEventListener(ev: string, cb: (e?: unknown) => void) {
      ;(this._listeners[ev] ||= []).push(cb)
    }
    removeEventListener(ev: string, cb: (e?: unknown) => void) {
      this._listeners[ev] = (this._listeners[ev] || []).filter((c) => c !== cb)
    }
    _fire(ev: string, payload?: unknown) {
      ;(this._listeners[ev] || []).forEach((cb) => cb(payload))
    }
    constructor() {
      instances.push(this)
    }
    static isTypeSupported() {
      return true
    }
  }
  ;(globalThis as unknown as { MediaRecorder: unknown }).MediaRecorder = FakeMR
  return { instances }
}

function installGetUserMediaMock(success = true) {
  const mockStream = {
    getTracks: () => [{ stop: vi.fn() }],
  } as unknown as MediaStream
  Object.defineProperty(globalThis.navigator, 'mediaDevices', {
    value: {
      getUserMedia: vi.fn(() =>
        success ? Promise.resolve(mockStream) : Promise.reject(new Error('denied'))
      ),
    },
    configurable: true,
  })
}

// ────────────────────────────────────────────────────────────────────────────

describe('VoiceInputField', () => {
  beforeEach(() => {
    mockUpload.mockReset()
    mockGetAudio.mockReset()
    vi.useFakeTimers({ shouldAdvanceTime: true })
  })

  afterEach(() => {
    vi.useRealTimers()
  })

  it('renders mic button + textarea', () => {
    installMediaRecorderMock()
    installGetUserMediaMock(true)
    render(<VoiceInputField data-testid="vif" placeholder="Describe el problema" />)

    expect(screen.getByTestId('vif-mic')).toBeInTheDocument()
    expect(screen.getByTestId('vif-textarea')).toBeInTheDocument()
    expect(screen.getByPlaceholderText('Describe el problema')).toBeInTheDocument()
  })

  it('click mic enters recording state (MediaRecorder mock)', async () => {
    const { instances } = installMediaRecorderMock()
    installGetUserMediaMock(true)
    render(<VoiceInputField data-testid="vif" />)

    const mic = screen.getByTestId('vif-mic')
    fireEvent.click(mic)

    await waitFor(() => {
      expect(instances.length).toBe(1)
      expect(instances[0].start).toHaveBeenCalled()
    })

    // aria-pressed=true tras entrar a recording
    await waitFor(() => {
      expect(mic).toHaveAttribute('aria-pressed', 'true')
    })
  })

  it('stop sends audio to /stt/upload', async () => {
    installMediaRecorderMock()
    installGetUserMediaMock(true)
    mockUpload.mockResolvedValue({
      audio_id: 42,
      smart_code: 'STT-20260603-000042',
      processing_status: 'PENDING',
      recorded_at: '2026-06-03T10:00:00Z',
    })
    // El polling no debe ser fundamental para este test (status PENDING infinito).
    mockGetAudio.mockResolvedValue({
      audio_id: 42,
      smart_code: 'STT-20260603-000042',
      processing_status: 'PENDING',
      recorded_at: '2026-06-03T10:00:00Z',
      retry_count: 0,
    })

    render(<VoiceInputField data-testid="vif" />)
    const mic = screen.getByTestId('vif-mic')

    // start
    fireEvent.click(mic)
    await waitFor(() => expect(mic).toHaveAttribute('aria-pressed', 'true'))

    // stop → upload
    fireEvent.click(mic)
    await waitFor(() => {
      expect(mockUpload).toHaveBeenCalledTimes(1)
    })
    const sentFile = mockUpload.mock.calls[0][0] as File
    expect(sentFile).toBeInstanceOf(File)
    expect(sentFile.type).toBe('audio/wav')
  })

  it('calls onChange with transcript when STT polling completes DONE', async () => {
    installMediaRecorderMock()
    installGetUserMediaMock(true)
    mockUpload.mockResolvedValue({
      audio_id: 7,
      smart_code: 'STT-20260603-000007',
      processing_status: 'PENDING',
      recorded_at: '2026-06-03T10:00:00Z',
    })
    mockGetAudio.mockResolvedValue({
      audio_id: 7,
      smart_code: 'STT-20260603-000007',
      processing_status: 'DONE',
      recorded_at: '2026-06-03T10:00:00Z',
      transcript: 'Pieza con grieta en zona 3',
      retry_count: 0,
    })

    const onChange = vi.fn()
    render(<VoiceInputField data-testid="vif" onChange={onChange} />)

    fireEvent.click(screen.getByTestId('vif-mic'))
    await waitFor(() => expect(screen.getByTestId('vif-mic')).toHaveAttribute('aria-pressed', 'true'))
    fireEvent.click(screen.getByTestId('vif-mic'))

    await waitFor(() => expect(mockUpload).toHaveBeenCalled())

    // Avanzar timers para forzar el polling (POLL_INITIAL_DELAY_MS = 1000ms).
    await act(async () => {
      await vi.advanceTimersByTimeAsync(1500)
    })

    await waitFor(() => {
      expect(mockGetAudio).toHaveBeenCalledWith(7)
      expect(onChange).toHaveBeenCalledWith('Pieza con grieta en zona 3')
    })
  })
})
