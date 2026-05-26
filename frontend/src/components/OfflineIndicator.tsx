/**
 * OfflineIndicator v3 - Enhanced PWA offline banner
 * Shows connection status, queued mutation count, and sync results.
 * Listens to SW messages: MUTATION_QUEUED, OFFLINE_QUEUE_REPLAYED, QUEUE_STATUS
 */
import { useState, useEffect, useCallback } from 'react'
import { WifiOff, Wifi, Loader2, CloudOff, RefreshCw } from 'lucide-react'

interface QueueStatus {
  count: number
}

export default function OfflineIndicator() {
  const [online, setOnline] = useState(navigator.onLine)
  const [syncing, setSyncing] = useState(false)
  const [queueCount, setQueueCount] = useState(0)
  const [syncResult, setSyncResult] = useState<{ success: number; failed: number } | null>(null)
  const [showBanner, setShowBanner] = useState(!navigator.onLine)

  const requestQueueStatus = useCallback(() => {
    if (navigator.serviceWorker?.controller) {
      navigator.serviceWorker.controller.postMessage({ type: 'GET_QUEUE_STATUS' })
    }
  }, [])

  useEffect(() => {
    const goOnline = () => {
      setOnline(true)
      setSyncing(true)
      setSyncResult(null)
      // Tell service worker to replay queued mutations
      if (navigator.serviceWorker?.controller) {
        navigator.serviceWorker.controller.postMessage({ type: 'REPLAY_OFFLINE_QUEUE' })
      }
    }
    const goOffline = () => {
      setOnline(false)
      setShowBanner(true)
      requestQueueStatus()
    }

    window.addEventListener('online', goOnline)
    window.addEventListener('offline', goOffline)

    // Listen for SW messages
    const handleSWMessage = (event: MessageEvent) => {
      if (!event.data?.type) return

      switch (event.data.type) {
        case 'MUTATION_QUEUED':
          setQueueCount(event.data.count ?? 0)
          setShowBanner(true)
          break

        case 'OFFLINE_QUEUE_REPLAYED':
          setSyncing(false)
          setQueueCount(event.data.remaining ?? 0)
          setSyncResult({
            success: event.data.success ?? 0,
            failed: event.data.failed ?? 0,
          })
          // Show result for 5s then hide if all synced
          if ((event.data.remaining ?? 0) === 0) {
            setTimeout(() => {
              setShowBanner(false)
              setSyncResult(null)
            }, 5000)
          }
          break

        case 'QUEUE_STATUS':
          setQueueCount((event.data as QueueStatus).count ?? 0)
          break
      }
    }

    navigator.serviceWorker?.addEventListener('message', handleSWMessage)

    // Request initial queue status
    requestQueueStatus()

    return () => {
      window.removeEventListener('online', goOnline)
      window.removeEventListener('offline', goOffline)
      navigator.serviceWorker?.removeEventListener('message', handleSWMessage)
    }
  }, [requestQueueStatus])

  // Auto-hide "connected" banner after 4s
  useEffect(() => {
    if (online && !syncing && syncResult === null && queueCount === 0) {
      const timer = setTimeout(() => setShowBanner(false), 4000)
      return () => clearTimeout(timer)
    }
  }, [online, syncing, syncResult, queueCount])

  if (!showBanner && online && !syncing) return null

  const handleRetrySync = () => {
    if (navigator.serviceWorker?.controller) {
      setSyncing(true)
      setSyncResult(null)
      navigator.serviceWorker.controller.postMessage({ type: 'REPLAY_OFFLINE_QUEUE' })
    }
  }

  return (
    <div
      className={`fixed bottom-4 right-4 z-50 px-4 py-3 rounded-lg shadow-lg flex items-center gap-3 text-sm font-medium transition-all duration-300 max-w-sm ${
        !online
          ? 'bg-red-600 text-white'
          : syncing
            ? 'bg-amber-600 text-white'
            : syncResult?.failed
              ? 'bg-orange-600 text-white'
              : 'bg-green-600 text-white'
      }`}
    >
      {!online ? (
        <div className="flex items-center gap-2">
          <WifiOff className="w-4 h-4 flex-shrink-0" />
          <div>
            <div>Sin conexión</div>
            {queueCount > 0 && (
              <div className="text-xs opacity-90 flex items-center gap-1 mt-0.5">
                <CloudOff className="w-3 h-3" />
                {queueCount} {queueCount === 1 ? 'cambio pendiente' : 'cambios pendientes'}
              </div>
            )}
            <div className="text-xs opacity-75 mt-0.5">
              Los datos en cache siguen disponibles
            </div>
          </div>
        </div>
      ) : syncing ? (
        <div className="flex items-center gap-2">
          <Loader2 className="w-4 h-4 animate-spin flex-shrink-0" />
          <span>Sincronizando {queueCount > 0 ? `${queueCount} cambios` : ''}...</span>
        </div>
      ) : syncResult ? (
        <div className="flex items-center gap-2">
          {syncResult.failed > 0 ? (
            <>
              <CloudOff className="w-4 h-4 flex-shrink-0" />
              <div>
                <div>{syncResult.success} sincronizados, {syncResult.failed} fallidos</div>
                <button
                  onClick={handleRetrySync}
                  className="text-xs underline opacity-90 hover:opacity-100 flex items-center gap-1 mt-0.5"
                >
                  <RefreshCw className="w-3 h-3" />
                  Reintentar
                </button>
              </div>
            </>
          ) : (
            <>
              <Wifi className="w-4 h-4 flex-shrink-0" />
              <span>Conexión restaurada — {syncResult.success} cambios sincronizados</span>
            </>
          )}
        </div>
      ) : (
        <div className="flex items-center gap-2">
          <Wifi className="w-4 h-4 flex-shrink-0" />
          <span>Conexión restaurada</span>
        </div>
      )}
    </div>
  )
}
