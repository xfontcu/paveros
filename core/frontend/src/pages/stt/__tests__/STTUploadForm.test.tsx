/**
 * STTUploadForm.test.tsx — vitest + react-testing-library
 * Verifica contrato del formulario de upload STT V710.
 *
 * Mocks:
 *   - react-i18next: t() devuelve la propia key.
 *   - ../../api/stt: uploadAudio simulado (success / fail / reject).
 */
import { describe, it, expect, vi, beforeEach } from 'vitest'
import { render, screen, fireEvent, waitFor } from '@testing-library/react'

// Stub i18next: t() devuelve la propia key.
vi.mock('react-i18next', () => ({
  useTranslation: () => ({
    t: (k: string) => k,
    i18n: { changeLanguage: vi.fn() },
  }),
}))

// Mock antd message API (modal/message side-effects).
vi.mock('antd', async () => {
  const actual = await vi.importActual<typeof import('antd')>('antd')
  return {
    ...actual,
    message: {
      ...actual.message,
      success: vi.fn(),
      error: vi.fn(),
      info: vi.fn(),
    },
  }
})

// Mock STT API.
const mockUpload = vi.fn()
vi.mock('../../../api/stt', async () => {
  const actual = await vi.importActual<typeof import('../../../api/stt')>('../../../api/stt')
  return {
    ...actual,
    uploadAudio: (...args: unknown[]) => mockUpload(...args),
  }
})

import STTUploadForm from '../STTUploadForm'

// Helper: crear File con tipo+tamano configurable.
function makeFile(name: string, type: string, sizeBytes: number): File {
  const blob = new Blob([new Uint8Array(sizeBytes)], { type })
  return new File([blob], name, { type })
}

describe('STTUploadForm', () => {
  beforeEach(() => {
    mockUpload.mockReset()
  })

  it('renders form with dragger + button', () => {
    render(<STTUploadForm />)
    expect(screen.getByTestId('stt-upload-dragger')).toBeInTheDocument()
    expect(screen.getByTestId('stt-upload-button')).toBeInTheDocument()
  })

  it('disables button while uploading and shows progress', async () => {
    mockUpload.mockImplementation(
      () =>
        new Promise((resolve) =>
          setTimeout(
            () =>
              resolve({
                audio_id: 1,
                smart_code: 'STT-20260603-000001',
                processing_status: 'PENDING',
                recorded_at: '2026-06-03T10:00:00Z',
              }),
            50
          )
        )
    )

    const { container } = render(<STTUploadForm />)
    const fileInput = container.querySelector('input[type="file"]') as HTMLInputElement
    expect(fileInput).toBeTruthy()

    const validFile = makeFile('clip.wav', 'audio/wav', 1024)
    fireEvent.change(fileInput, { target: { files: [validFile] } })

    // Boton se disabled durante upload
    await waitFor(() => {
      const btn = screen.getByTestId('stt-upload-button')
      expect(btn).toBeDisabled()
    })

    // Tras success, alert se muestra
    await waitFor(
      () => {
        expect(screen.getByTestId('stt-upload-success')).toBeInTheDocument()
      },
      { timeout: 2000 }
    )
    expect(mockUpload).toHaveBeenCalledTimes(1)
  })

  it('shows error message when upload fails (server 500)', async () => {
    mockUpload.mockRejectedValue({
      response: { status: 500, data: { detail: 'server down' } },
      message: 'server down',
    })

    const { container } = render(<STTUploadForm />)
    const fileInput = container.querySelector('input[type="file"]') as HTMLInputElement
    const validFile = makeFile('clip.wav', 'audio/wav', 1024)
    fireEvent.change(fileInput, { target: { files: [validFile] } })

    await waitFor(() => {
      expect(screen.getByTestId('stt-upload-error')).toBeInTheDocument()
    })
    expect(screen.getByText('server down')).toBeInTheDocument()
  })

  it('rejects file > 5MB (client-side validation, no API call)', async () => {
    const { container } = render(<STTUploadForm />)
    const fileInput = container.querySelector('input[type="file"]') as HTMLInputElement

    // 6 MB
    const bigFile = makeFile('big.wav', 'audio/wav', 6 * 1024 * 1024)
    fireEvent.change(fileInput, { target: { files: [bigFile] } })

    await waitFor(() => {
      expect(screen.getByTestId('stt-upload-error')).toBeInTheDocument()
    })
    expect(screen.getByText('stt.errors.file_too_large')).toBeInTheDocument()
    expect(mockUpload).not.toHaveBeenCalled()
  })

  it('rejects unsupported content type (no API call)', async () => {
    const { container } = render(<STTUploadForm />)
    const fileInput = container.querySelector('input[type="file"]') as HTMLInputElement

    // PDF
    const badFile = makeFile('doc.pdf', 'application/pdf', 1024)
    fireEvent.change(fileInput, { target: { files: [badFile] } })

    await waitFor(() => {
      expect(screen.getByTestId('stt-upload-error')).toBeInTheDocument()
    })
    expect(screen.getByText('stt.errors.invalid_format')).toBeInTheDocument()
    expect(mockUpload).not.toHaveBeenCalled()
  })

  it('calls onUploaded callback after successful upload', async () => {
    const response = {
      audio_id: 42,
      smart_code: 'STT-20260603-000042',
      processing_status: 'PENDING' as const,
      recorded_at: '2026-06-03T10:00:00Z',
    }
    mockUpload.mockResolvedValue(response)
    const onUploaded = vi.fn()

    const { container } = render(<STTUploadForm onUploaded={onUploaded} />)
    const fileInput = container.querySelector('input[type="file"]') as HTMLInputElement
    const validFile = makeFile('clip.mp3', 'audio/mpeg', 2048)
    fireEvent.change(fileInput, { target: { files: [validFile] } })

    await waitFor(() => {
      expect(onUploaded).toHaveBeenCalledWith(response)
    })
  })
})
