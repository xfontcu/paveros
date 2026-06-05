/**
 * M365ConnectButton - PaverBD
 * Button to connect/disconnect Microsoft 365 per-user OAuth2.
 * Shows "Conectar M365" if not connected, green badge + email if connected.
 * Opens Microsoft login in a popup window, auto-refreshes on close.
 */
import { useState, useCallback, useRef, useEffect } from 'react'
import { Cloud, CloudOff, Loader2, CheckCircle2 } from 'lucide-react'
import { useM365Status, useM365Disconnect } from '../../hooks/useAiApi'

export default function M365ConnectButton() {
  const { data: status, isLoading, refetch } = useM365Status()
  const disconnectMutation = useM365Disconnect()
  const [connecting, setConnecting] = useState(false)
  const pollTimerRef = useRef<ReturnType<typeof setInterval> | null>(null)

  // Cleanup poll timer on unmount to prevent memory leaks
  useEffect(() => {
    return () => {
      if (pollTimerRef.current) {
        clearInterval(pollTimerRef.current)
        pollTimerRef.current = null
      }
    }
  }, [])

  // ALL hooks must be ABOVE any conditional return (React rules of hooks)

  const handleConnect = useCallback(async () => {
    setConnecting(true)
    try {
      const resp = await fetch('/api/v1/ai/m365/connect', {
        credentials: 'include',
      })
      const data = await resp.json()

      if (data.auth_url) {
        // Open Microsoft login in popup
        const popup = window.open(
          data.auth_url,
          'M365Login',
          'width=600,height=700,scrollbars=yes,resizable=yes'
        )

        // Poll for popup close (timer ref ensures cleanup on unmount)
        pollTimerRef.current = setInterval(() => {
          if (!popup || popup.closed) {
            if (pollTimerRef.current) {
              clearInterval(pollTimerRef.current)
              pollTimerRef.current = null
            }
            setConnecting(false)
            // Refresh status after popup closes
            setTimeout(() => refetch(), 500)
          }
        }, 500)
      } else {
        setConnecting(false)
      }
    } catch {
      setConnecting(false)
    }
  }, [refetch])

  const handleDisconnect = useCallback(async () => {
    await disconnectMutation.mutateAsync()
    refetch()
  }, [disconnectMutation, refetch])

  // If M365 is not configured at all, render nothing (AFTER all hooks)
  if (!isLoading && status && !status.configured) {
    return null
  }

  if (isLoading) {
    return (
      <div className="flex items-center gap-1.5 px-2 py-1 text-xs text-gray-600 dark:text-gray-300">
        <Loader2 size={12} className="animate-spin" />
      </div>
    )
  }

  // Connected state
  if (status?.user_connected) {
    return (
      <div className="flex items-center gap-2">
        <div className="flex items-center gap-1.5 px-2.5 py-1 bg-green-900/30 border border-green-800/50 rounded-lg">
          <CheckCircle2 size={12} className="text-green-400" />
          <span className="text-[11px] text-green-300 font-medium">M365</span>
          {status.m365_email && (
            <span className="text-[10px] text-gray-500 dark:text-gray-400 max-w-[120px] truncate">
              {status.m365_email}
            </span>
          )}
        </div>
        <button
          onClick={handleDisconnect}
          disabled={disconnectMutation.isPending}
          className="p-1 text-gray-600 dark:text-gray-300 hover:text-red-400 transition-colors rounded"
          title="Desconectar M365"
        >
          {disconnectMutation.isPending ? (
            <Loader2 size={12} className="animate-spin" />
          ) : (
            <CloudOff size={12} />
          )}
        </button>
      </div>
    )
  }

  // Disconnected state
  return (
    <button
      onClick={handleConnect}
      disabled={connecting}
      className="flex items-center gap-1.5 px-2.5 py-1 bg-blue-900/30 border border-blue-800/50 hover:bg-blue-800/40 text-blue-300 hover:text-blue-200 rounded-lg text-[11px] font-medium transition-colors disabled:opacity-50"
      title="Conectar Microsoft 365 (email, calendario, Teams, archivos)"
    >
      {connecting ? (
        <Loader2 size={12} className="animate-spin" />
      ) : (
        <Cloud size={12} />
      )}
      Conectar M365
    </button>
  )
}
