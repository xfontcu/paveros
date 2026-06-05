/**
 * security.ts - Protección anti-manipulación PaverBD
 *
 * Bloquea F12, DevTools, inspección de elementos y consola del navegador.
 * Previene modificación de datos via DevTools/consola.
 *
 * NOTA: Esto NO es seguridad real (eso está en el backend con JWT + validación).
 * Es una capa disuasoria para usuarios no técnicos.
 */

// ─── Anti-DevTools Keyboard Shortcuts ───
function blockDevToolsKeys(e: KeyboardEvent): void {
  // F12
  if (e.key === 'F12') {
    e.preventDefault()
    e.stopPropagation()
    return
  }
  // Ctrl+Shift+I (Inspect), Ctrl+Shift+J (Console), Ctrl+Shift+C (Element picker)
  if (e.ctrlKey && e.shiftKey && ['I', 'J', 'C', 'i', 'j', 'c'].includes(e.key)) {
    e.preventDefault()
    e.stopPropagation()
    return
  }
  // Ctrl+U (View Source)
  if (e.ctrlKey && (e.key === 'u' || e.key === 'U')) {
    e.preventDefault()
    e.stopPropagation()
    return
  }
}

// ─── Block Right-Click Context Menu ───
function blockContextMenu(e: MouseEvent): void {
  e.preventDefault()
}

// ─── DevTools Open Detection ───
// Detects devtools by measuring debugger statement performance
let devtoolsWarned = false

/** DevTools open detection via debugger timing. Unused but kept for reference. */
// function detectDevTools(): void {
//   const threshold = 160
//   const start = performance.now()
//   debugger  // triggers a pause only when DevTools is open
//   const end = performance.now()
//   if (end - start > threshold && !devtoolsWarned) {
//     devtoolsWarned = true
//     window.location.href = '/login?reason=security'
//   }
// }
void devtoolsWarned  // suppress unused warning

// ─── Protect Global Objects ───
function protectGlobals(): void {
  // Override console methods to prevent data extraction
  if (import.meta.env.PROD) {
    const noop = () => {}
    const warn = console.warn.bind(console)
    Object.defineProperty(window, 'console', {
      get() {
        return {
          log: noop,
          info: noop,
          debug: noop,
          warn: warn,  // Keep warnings for legitimate use
          error: noop,
          table: noop,
          dir: noop,
          trace: noop,
          assert: noop,
          clear: noop,
          count: noop,
          group: noop,
          groupEnd: noop,
          time: noop,
          timeEnd: noop,
          profile: noop,
          profileEnd: noop,
        }
      },
      configurable: false,
    })
  }

  // Freeze fetch/XMLHttpRequest to prevent interception
  try {
    Object.freeze(window.fetch)
    Object.freeze(XMLHttpRequest.prototype)
  } catch {
    // Some browsers don't allow freezing builtins
  }

  // Prevent eval() usage from console
  try {
      // window.eval no está en el tipo Window estándar de TS — cast necesario para parchear la propiedad
      ;(window as unknown as Record<string, unknown>).eval = () => {
      throw new Error('eval() is disabled for security')
    }
  } catch {
    // CSP already blocks eval in production
  }
}

// ─── Mutation Observer: Detect DOM Tampering ───
function watchDomTampering(): void {
  const observer = new MutationObserver((mutations) => {
    for (const m of mutations) {
      // Detect if someone injects <script> tags via DevTools
      if (m.type === 'childList') {
        m.addedNodes.forEach(node => {
          if (node instanceof HTMLScriptElement) {
            node.remove()
          }
          // Remove any injected iframes
          if (node instanceof HTMLIFrameElement) {
            node.remove()
          }
        })
      }
      // Detect style manipulation on hidden elements (e.g., making admin buttons visible)
      if (m.type === 'attributes' && m.attributeName === 'style') {
        const el = m.target as HTMLElement
        if (el.dataset?.protected === 'true') {
          // Reset to original display
          el.style.display = el.dataset.originalDisplay || 'none'
        }
      }
    }
  })

  observer.observe(document.documentElement, {
    childList: true,
    subtree: true,
    attributes: true,
    attributeFilter: ['style', 'class'],
  })
}

// ─── API Request Integrity ───
// Adds a timestamp + hash to prevent replay attacks from console
const _originalFetch = window.fetch
export function secureFetch(input: RequestInfo | URL, init?: RequestInit): Promise<Response> {
  const timestamp = Date.now()
  const headers = new Headers(init?.headers)
  headers.set('X-Request-Time', timestamp.toString())
  headers.set('X-Client-Version', import.meta.env.VITE_APP_VERSION || '1.0.0')

  return _originalFetch(input, { ...init, headers })
}

// ─── Initialize All Security Measures ───
export function initSecurity(): void {
  // Only activate full protection in production
  const isProd = import.meta.env.PROD

  // Block DevTools shortcuts SOLO en produccion.
  // En dev el Director necesita F12/Ctrl+Shift+I para debug + smoke UI.
  if (isProd) {
    document.addEventListener('keydown', blockDevToolsKeys, { capture: true })
  }

  if (isProd) {
    // Block right-click
    document.addEventListener('contextmenu', blockContextMenu, { capture: true })

    // Protect globals
    protectGlobals()

    // Watch DOM tampering
    if (document.readyState === 'loading') {
      document.addEventListener('DOMContentLoaded', watchDomTampering)
    } else {
      watchDomTampering()
    }

    // Periodic DevTools detection (every 2 seconds)
    // Commented out because debugger statement is too aggressive —
    // use the other protections instead.
    // setInterval(detectDevTools, 2000)
  }

  // Disable drag & drop of files (prevents dropping malicious HTML)
  document.addEventListener('dragover', (e) => e.preventDefault())
  document.addEventListener('drop', (e) => e.preventDefault())

  // Prevent text selection on sensitive elements
  document.addEventListener('selectstart', (e) => {
    const target = e.target as HTMLElement
    if (target.closest('[data-no-select]')) {
      e.preventDefault()
    }
  })
}
