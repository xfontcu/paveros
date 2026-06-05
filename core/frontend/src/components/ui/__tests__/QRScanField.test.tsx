/**
 * QRScanField.test.tsx — vitest + react-testing-library
 *
 * Cubre Zero-Typing Pilar 2:
 *  - render scan button
 *  - click opens modal
 *  - manual input fallback con allowManualInput=true
 */
import { describe, it, expect, vi, beforeEach } from 'vitest'
import { render, screen, fireEvent, waitFor } from '@testing-library/react'

vi.mock('react-i18next', () => ({
  useTranslation: () => ({
    t: (k: string) => k,
    i18n: { changeLanguage: vi.fn() },
  }),
}))

// Mock services/api con default export usado por QRScanField.
const mockPost = vi.fn()
vi.mock('../../../services/api', () => ({
  default: {
    post: (...args: unknown[]) => mockPost(...args),
  },
}))

import QRScanField from '../QRScanField'

describe('QRScanField', () => {
  beforeEach(() => {
    mockPost.mockReset()
  })

  it('renders scan button (Zero-Typing strict, no manual input by default)', () => {
    render(<QRScanField data-testid="qrf" placeholder="Escanea troquel" />)

    expect(screen.getByTestId('qrf-button')).toBeInTheDocument()
    // Default allowManualInput=false → no input visible, sí display readonly.
    expect(screen.getByTestId('qrf-display')).toBeInTheDocument()
    expect(screen.queryByTestId('qrf-input')).not.toBeInTheDocument()
    // El display muestra el placeholder cuando value está vacío.
    expect(screen.getByText('Escanea troquel')).toBeInTheDocument()
  })

  it('click opens scan modal', async () => {
    render(<QRScanField data-testid="qrf" />)
    fireEvent.click(screen.getByTestId('qrf-button'))

    await waitFor(() => {
      expect(screen.getByTestId('qrf-modal')).toBeInTheDocument()
    })
    expect(screen.getByText('qr.modal_title')).toBeInTheDocument()
  })

  it('manual input fallback shown when allowManualInput=true', () => {
    const onChange = vi.fn()
    render(<QRScanField data-testid="qrf" allowManualInput onChange={onChange} />)

    const input = screen.getByTestId('qrf-input') as HTMLInputElement
    expect(input).toBeInTheDocument()

    fireEvent.change(input, { target: { value: 'TRQ-001234' } })
    expect(onChange).toHaveBeenCalledWith('TRQ-001234')
    expect(input.value).toBe('TRQ-001234')
  })
})
