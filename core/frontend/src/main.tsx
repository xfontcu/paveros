/**
 * main.tsx - Punto de entrada PaverBD
 *
 * Providers: React Query + Router + Auth
 */
import React from 'react'
import ReactDOM from 'react-dom/client'
import { BrowserRouter } from 'react-router-dom'
import { QueryClient, QueryClientProvider } from '@tanstack/react-query'
import { AuthProvider } from './contexts/AuthContext'
import { CompanyProvider } from './contexts/CompanyContext'
import { AppProvider } from './contexts/AppContext'
import { EditModeProvider } from './contexts/EditModeContext'
import { DeviceProfileProvider } from './hooks/useDeviceProfile'
import { ErrorBoundary } from './components/ErrorBoundary'
import App from './App'
import { initSecurity } from './security'
import './i18n'  // i18n multiidioma (ca/es/en)
import './index.css'

// ── Protección anti-manipulación (F12, DevTools, consola) ──
initSecurity()

// PWA: Service Worker desregistrado tras Big Bang ADR-002 (2026-05-18)
// El SW viejo cacheaba bundles apuntando a backends muertos (8012/8090) → pantalla blanca.
// Se fuerza unregister de cualquier SW previo + limpia todos los caches para que el navegador
// del Director cargue siempre el bundle fresco. Reactivar SW solo tras decidir estrategia PWA limpia.
if ('serviceWorker' in navigator) {
  navigator.serviceWorker.getRegistrations().then(regs => {
    regs.forEach(reg => reg.unregister())
  }).catch(() => {})
  if ('caches' in window) {
    caches.keys().then(keys => keys.forEach(k => caches.delete(k))).catch(() => {})
  }
}

const queryClient = new QueryClient({
  defaultOptions: {
    queries: {
      staleTime: 30_000,
      // Keep cached data for 24h so it's available offline
      gcTime: 24 * 60 * 60 * 1000,
      // In offline mode, serve from cache without refetching
      networkMode: 'offlineFirst',
      retry: (failureCount, error) => {
        // No reintentar en 401 (token expirado)
        if ((error as { response?: { status?: number } })?.response?.status === 401) return false
        // No reintentar si estamos offline
        if (!navigator.onLine) return false
        return failureCount < 1
      },
    },
    mutations: {
      // Mutations pause when offline and retry when back online
      networkMode: 'offlineFirst',
    },
  },
})

ReactDOM.createRoot(document.getElementById('root')!).render(
  <React.StrictMode>
    <QueryClientProvider client={queryClient}>
      <BrowserRouter future={{ v7_startTransition: true, v7_relativeSplatPath: true }}>
        <AuthProvider>
          <CompanyProvider>
            <AppProvider>
              <EditModeProvider>
                <DeviceProfileProvider>
                  <ErrorBoundary>
                    <App />
                  </ErrorBoundary>
                </DeviceProfileProvider>
              </EditModeProvider>
            </AppProvider>
          </CompanyProvider>
        </AuthProvider>
      </BrowserRouter>
    </QueryClientProvider>
  </React.StrictMode>
)
