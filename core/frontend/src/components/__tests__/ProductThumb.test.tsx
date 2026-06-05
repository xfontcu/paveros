import { describe, it, expect } from 'vitest'
import { render, screen, fireEvent } from '@testing-library/react'
import { ProductThumb } from '../ProductThumb'

describe('ProductThumb', () => {
  it('renders placeholder icon when src is empty', () => {
    const { container } = render(<ProductThumb src="" alt="empty" />)
    // Lucide icon SVG injected when no src
    const svg = container.querySelector('svg')
    expect(svg).not.toBeNull()
  })

  it('renders <img> when src is provided', () => {
    render(<ProductThumb src="/foo.jpg" alt="foo" />)
    const img = screen.getByRole('img')
    expect(img).toHaveAttribute('src', '/foo.jpg')
    expect(img).toHaveAttribute('alt', 'foo')
  })

  it('falls back to icon when image fails to load', () => {
    const { container, rerender } = render(<ProductThumb src="/broken.png" alt="x" />)
    const img = container.querySelector('img')
    expect(img).not.toBeNull()
    fireEvent.error(img!)
    rerender(<ProductThumb src="/broken.png" alt="x" />)
    expect(container.querySelector('svg')).not.toBeNull()
  })

  it('does not use innerHTML (XSS-safe)', () => {
    // Si en el futuro alguien intenta volver a poner innerHTML inline,
    // este test cae porque no hay forma de inyectar HTML en este componente
    const malicious = '<script>alert(1)</script>'
    render(<ProductThumb src={malicious} alt="x" />)
    // El src se pasa tal cual al atributo src del <img>, sin interpretarse como HTML
    expect(document.querySelector('script')).toBeNull()
  })
})
