/**
 * ChatInput tests — verifica el contrato del input multilinea de chat dept.
 * Mocks react-i18next para no arrastrar i18next en el setup.
 */
import { describe, it, expect, vi } from 'vitest'
import { render, screen, fireEvent } from '@testing-library/react'

// Stub react-i18next: t() devuelve la propia key para asserts deterministicos.
vi.mock('react-i18next', () => ({
  useTranslation: () => ({
    t: (k: string) => k,
    i18n: { changeLanguage: vi.fn() },
  }),
}))

import ChatInput from '../ChatInput'

function setup(overrides: Partial<React.ComponentProps<typeof ChatInput>> = {}) {
  const props: React.ComponentProps<typeof ChatInput> = {
    value: '',
    onChange: vi.fn(),
    onSubmit: vi.fn(),
    loading: false,
    disabled: false,
    ...overrides,
  }
  const utils = render(<ChatInput {...props} />)
  return { ...utils, props }
}

describe('ChatInput', () => {
  it('renders textarea + send button', () => {
    setup()
    expect(screen.getByTestId('chat-input-textarea')).toBeInTheDocument()
    expect(screen.getByTestId('chat-input-send')).toBeInTheDocument()
  })

  it('calls onChange when typing', () => {
    const onChange = vi.fn()
    setup({ onChange })
    const textarea = screen.getByTestId('chat-input-textarea') as HTMLTextAreaElement
    fireEvent.change(textarea, { target: { value: 'hola' } })
    expect(onChange).toHaveBeenCalledWith('hola')
  })

  it('submits on Enter when value is not empty', () => {
    const onSubmit = vi.fn()
    setup({ value: 'hello', onSubmit })
    const textarea = screen.getByTestId('chat-input-textarea')
    fireEvent.keyDown(textarea, { key: 'Enter', shiftKey: false })
    expect(onSubmit).toHaveBeenCalledTimes(1)
  })

  it('does NOT submit on Shift+Enter (newline)', () => {
    const onSubmit = vi.fn()
    setup({ value: 'hello', onSubmit })
    const textarea = screen.getByTestId('chat-input-textarea')
    fireEvent.keyDown(textarea, { key: 'Enter', shiftKey: true })
    expect(onSubmit).not.toHaveBeenCalled()
  })

  it('does NOT submit when value is empty even on Enter', () => {
    const onSubmit = vi.fn()
    setup({ value: '   ', onSubmit })
    const textarea = screen.getByTestId('chat-input-textarea')
    fireEvent.keyDown(textarea, { key: 'Enter' })
    expect(onSubmit).not.toHaveBeenCalled()
  })

  it('disables input + send button when loading', () => {
    setup({ loading: true, value: 'hi' })
    expect(screen.getByTestId('chat-input-textarea')).toBeDisabled()
    expect(screen.getByTestId('chat-input-send')).toBeDisabled()
  })

  it('disables input + send button when disabled (offline)', () => {
    setup({ disabled: true, value: 'hi' })
    expect(screen.getByTestId('chat-input-textarea')).toBeDisabled()
    expect(screen.getByTestId('chat-input-send')).toBeDisabled()
  })

  it('shows the offline placeholder when disabled and not loading', () => {
    setup({ disabled: true })
    const textarea = screen.getByTestId('chat-input-textarea')
    expect(textarea.getAttribute('placeholder')).toBe('deptChat.input.offlinePlaceholder')
  })

  it('shows the regular placeholder otherwise', () => {
    setup()
    const textarea = screen.getByTestId('chat-input-textarea')
    expect(textarea.getAttribute('placeholder')).toBe('deptChat.input.placeholder')
  })

  it('triggers onSubmit when send button is clicked', () => {
    const onSubmit = vi.fn()
    setup({ value: 'hi', onSubmit })
    fireEvent.click(screen.getByTestId('chat-input-send'))
    expect(onSubmit).toHaveBeenCalledTimes(1)
  })

  it('respects maxLength on the textarea', () => {
    setup({ maxLength: 100 })
    const textarea = screen.getByTestId('chat-input-textarea') as HTMLTextAreaElement
    expect(textarea.maxLength).toBe(100)
  })
})
