/**
 * Banner que aparece cuando el Service Worker activa una nueva versión.
 * Ofrece al usuario un botón "Recargar" para aplicar la actualización sin perder trabajo.
 *
 * Uso: incluir <ServiceWorkerUpdateBanner /> en App.tsx una vez.
 */
import { useEffect, useState } from 'react'

export function ServiceWorkerUpdateBanner() {
  const [updateReady, setUpdateReady] = useState(false)
  const [newVersion, setNewVersion] = useState<string>('')

  useEffect(() => {
    if (!('serviceWorker' in navigator)) return
    const onMessage = (event: MessageEvent) => {
      if (event.data?.type === 'SW_UPDATED') {
        setUpdateReady(true)
        setNewVersion(event.data.version || '')
      }
    }
    navigator.serviceWorker.addEventListener('message', onMessage)
    return () => navigator.serviceWorker.removeEventListener('message', onMessage)
  }, [])

  if (!updateReady) return null

  return (
    <div
      role="status"
      aria-live="polite"
      className="fixed bottom-4 right-4 z-50 bg-blue-600 text-white px-4 py-3 rounded-lg shadow-lg flex items-center gap-3"
    >
      <div className="text-sm">
        <div className="font-semibold">Nueva versión disponible</div>
        {newVersion && <div className="text-xs opacity-80">{newVersion}</div>}
      </div>
      <button
        onClick={() => window.location.reload()}
        className="bg-white text-blue-700 px-3 py-1.5 rounded text-sm font-medium hover:bg-blue-50"
      >
        Recargar
      </button>
      <button
        onClick={() => setUpdateReady(false)}
        className="text-white/80 hover:text-white px-2"
        aria-label="Descartar notificación de actualización"
      >
        ×
      </button>
    </div>
  )
}

export default ServiceWorkerUpdateBanner
