/**
 * ChatMessage tests — verifica render seguro de markdown + roles + metadata.
 */
import { describe, it, expect, vi } from 'vitest'
import { render, screen, fireEvent } from '@testing-library/react'

vi.mock('react-i18next', () => ({
  useTranslation: () => ({
    t: (k: string, params?: Record<string, unknown>) =>
      params ? `${k}:${JSON.stringify(params)}` : k,
    i18n: { changeLanguage: vi.fn() },
  }),
}))

import ChatMessage from '../ChatMessage'
import type { DeptChatMessage } from '../../hooks/useDeptChat'

function makeMsg(overrides: Partial<DeptChatMessage>): DeptChatMessage {
  return {
    id: overrides.id ?? 'm1',
    role: overrides.role ?? 'assistant',
    content: overrides.content ?? 'Hola',
    createdAt: overrides.createdAt ?? Date.now(),
    ...overrides,
  }
}

describe('ChatMessage', () => {
  it('renders user bubble with user testid', () => {
    render(<ChatMessage message={makeMsg({ role: 'user', content: 'hola IA' })} />)
    expect(screen.getByTestId('chat-message-user')).toBeInTheDocument()
    expect(screen.getByText('hola IA')).toBeInTheDocument()
  })

  it('renders assistant bubble with assistant testid', () => {
    render(<ChatMessage message={makeMsg({ role: 'assistant', content: 'respuesta' })} />)
    expect(screen.getByTestId('chat-message-assistant')).toBeInTheDocument()
    expect(screen.getByText('respuesta')).toBeInTheDocument()
  })

  it('renders system/error bubble with error icon and i18n key', () => {
    const msg = makeMsg({
      role: 'system',
      content: 'detalle bruto del error',
      errorI18nKey: 'deptChat.errors.timeout',
    })
    render(<ChatMessage message={msg} />)
    expect(screen.getByTestId('chat-message-system')).toBeInTheDocument()
    expect(screen.getByText('deptChat.errors.timeout')).toBeInTheDocument()
    expect(screen.getByText('detalle bruto del error')).toBeInTheDocument()
  })

  it('escapes raw HTML to prevent XSS', () => {
    const xss = '<img src=x onerror=alert(1)/>'
    render(<ChatMessage message={makeMsg({ role: 'assistant', content: xss })} />)
    // The malicious tag should be rendered as text, not as a real DOM element
    expect(document.querySelector('img[src="x"]')).toBeNull()
    expect(screen.getByTestId('chat-message-assistant').textContent).toContain('<img')
  })

  it('renders bold + code markdown safely', () => {
    const md = 'Hola **mundo** con `codigo` aqui'
    const { container } = render(
      <ChatMessage message={makeMsg({ role: 'assistant', content: md })} />,
    )
    // bold rendered as <strong>
    expect(container.querySelector('strong')?.textContent).toBe('mundo')
    // inline code rendered as <code>
    expect(container.querySelector('code')?.textContent).toBe('codigo')
  })

  it('renders fenced code blocks as <pre><code>', () => {
    const md = '```sql\nSELECT 1;\n```'
    const { container } = render(
      <ChatMessage message={makeMsg({ role: 'assistant', content: md })} />,
    )
    const pre = container.querySelector('pre code')
    expect(pre).not.toBeNull()
    expect(pre?.textContent).toContain('SELECT 1;')
  })

  it('shows sources panel toggleable on assistant message', () => {
    const msg = makeMsg({
      role: 'assistant',
      content: 'respuesta',
      sources: [
        { sourcePath: 'norms/mdct.md', chunkIdx: 0, similarity: 0.9 },
        { sourcePath: 'norms/iatf.md', chunkIdx: 2, similarity: 0.81 },
      ],
    })
    render(<ChatMessage message={msg} />)
    // Sources hidden by default — toggle button visible (i18n key with params)
    const toggle = screen.getByRole('button', { name: /deptChat\.sources\.label/ })
    expect(toggle).toHaveAttribute('aria-expanded', 'false')

    fireEvent.click(toggle)
    expect(toggle).toHaveAttribute('aria-expanded', 'true')
    expect(screen.getByText(/norms\/mdct\.md/)).toBeInTheDocument()
    expect(screen.getByText(/norms\/iatf\.md/)).toBeInTheDocument()
  })

  it('shows security metadata (classification + ADR refs) on assistant message', () => {
    const msg = makeMsg({
      role: 'assistant',
      content: 'analisis',
      safetyChecked: true,
      classification: 'HIGH',
      adrReferences: ['ADR-025', 'ADR-036'],
    })
    render(<ChatMessage message={msg} />)
    expect(screen.getByText('deptChat.security.safetyChecked')).toBeInTheDocument()
    expect(screen.getByText('HIGH')).toBeInTheDocument()
    // adrReferences i18n key carries the joined list as a param
    expect(screen.getByText(/ADR-025, ADR-036/)).toBeInTheDocument()
  })

  it('shows model + latency footer when present', () => {
    const msg = makeMsg({
      role: 'assistant',
      content: 'resp',
      model: 'qwen2.5:7b',
      msTotal: 3400,
    })
    render(<ChatMessage message={msg} />)
    expect(screen.getByText('qwen2.5:7b')).toBeInTheDocument()
    expect(screen.getByText('3.4s')).toBeInTheDocument()
  })
})
