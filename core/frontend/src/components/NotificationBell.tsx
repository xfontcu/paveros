/**
 * NotificationBell — Campana de notificaciónes en topbar
 * Combina alertas predictivas/stock (legacy) + notificaciónes in-app del backend.
 * Polling cada 60s cuando la tab es visible.
 * PaverBD
 */
import { useState, useRef, useEffect, useCallback, useMemo } from 'react'
import { useNavigate } from 'react-router-dom'
import {
  Bell, AlertTriangle, Wrench, Clock, TrendingUp, Package, X,
  CheckCircle, ShieldAlert, FileText, Users, MessageSquare, CalendarClock,
} from 'lucide-react'
import { useQuery, useQueryClient } from '@tanstack/react-query'
// Importar solo el cliente axios base para no arrastrar el barrel completo en app-layout
import api from '../services/api/core'
import type { StockAlert } from '../services/types'

type Alert = {
  type: string
  severity: string
  title: string
  detail: string
  entity: { die_number: string; barcode?: string }
}

interface BackendNotification {
  id: string
  notification_type: string
  title: string
  message: string
  severity: string
  entity_type: string | null
  route_path: string | null
  is_read: boolean
  created_at: string
}

type Notification = {
  id: string
  source: 'predictive' | 'stock' | 'backend'
  type: string
  severity: string
  title: string
  detail: string
  icon: string
  routePath?: string | null
  createdAt?: string
}

const ICON_MAP: Record<string, typeof Bell> = {
  wrench: Wrench,
  clock: Clock,
  trending: TrendingUp,
  package: Package,
  alert: AlertTriangle,
  shield: ShieldAlert,
  file: FileText,
  users: Users,
  message: MessageSquare,
  calendar: CalendarClock,
  check: CheckCircle,
}

const SEVERITY_STYLES: Record<string, string> = {
  critical: 'border-l-red-500 bg-red-50',
  high: 'border-l-orange-500 bg-orange-50',
  warning: 'border-l-yellow-500 bg-yellow-50',
  medium: 'border-l-yellow-500 bg-yellow-50',
  info: 'border-l-blue-500 bg-blue-50',
  low: 'border-l-green-500 bg-green-50',
}

function getNotifIcon(notifType: string): string {
  switch (notifType) {
    case 'maintenance_overdue': return 'wrench'
    case 'ot_assigned': return 'file'
    case 'him_pending': return 'wrench'
    case 'stock_low': return 'package'
    case 'approval_needed': return 'check'
    case 'quality_alert': return 'shield'
    case 'suggestion_response': return 'message'
    case 'meeting_reminder': return 'calendar'
    case 'smed_planned': return 'clock'
    default: return 'alert'
  }
}

function timeAgo(dateStr: string): string {
  const now = Date.now()
  const then = new Date(dateStr).getTime()
  const diffMs = now - then
  const mins = Math.floor(diffMs / 60000)
  if (mins < 1) return 'ahora'
  if (mins < 60) return `hace ${mins}m`
  const hours = Math.floor(mins / 60)
  if (hours < 24) return `hace ${hours}h`
  const days = Math.floor(hours / 24)
  return `hace ${days}d`
}

export default function NotificationBell() {
  const [open, setOpen] = useState(false)
  const [dismissed, setDismissed] = useState<Set<string>>(new Set())
  const [isPageVisible, setIsPageVisible] = useState(!document.hidden)
  const panelRef = useRef<HTMLDivElement>(null)
  const navigate = useNavigate()
  const queryClient = useQueryClient()

  // Pause polling when tab is in background
  useEffect(() => {
    const handleVisibility = () => setIsPageVisible(!document.hidden)
    document.addEventListener('visibilitychange', handleVisibility)
    return () => document.removeEventListener('visibilitychange', handleVisibility)
  }, [])

  // Polling alertas predictivas cada 60s
  const { data: alertsData } = useQuery({
    queryKey: ['predictive-alerts-notif'],
    queryFn: () => api.get('/dashboard/kpi/predictive-alerts').then(r => r.data),
    refetchInterval: isPageVisible ? 30_000 : false,
    staleTime: 15_000,
  })

  // Polling alertas stock cada 60s
  const { data: stockAlertsData } = useQuery<StockAlert[]>({
    queryKey: ['stock-alerts-notif'],
    queryFn: () => api.get<StockAlert[]>('/stock/alerts').then(r => r.data),
    refetchInterval: isPageVisible ? 30_000 : false,
    staleTime: 15_000,
  })

  // Polling backend notifications cada 60s
  const { data: backendData } = useQuery({
    queryKey: ['backend-notifications'],
    queryFn: async () => {
      const res = await api.get('/notifications', { params: { unread_only: true, limit: 50 } })
      return res.data
    },
    refetchInterval: isPageVisible ? 30_000 : false,
    staleTime: 15_000,
  })

  // Unread count from backend
  const { data: countData } = useQuery({
    queryKey: ['backend-notifications-count'],
    queryFn: async () => {
      const res = await api.get('/notifications/count')
      return res.data
    },
    refetchInterval: isPageVisible ? 30_000 : false,
    staleTime: 15_000,
  })

  // Click outside to close
  useEffect(() => {
    const handler = (e: MouseEvent) => {
      if (panelRef.current && !panelRef.current.contains(e.target as Node)) {
        setOpen(false)
      }
    }
    if (open) document.addEventListener('mousedown', handler)
    return () => document.removeEventListener('mousedown', handler)
  }, [open])

  // Build notifications list (memoized to keep stable reference across renders;
  // recomputed only when source data or dismissed set changes)
  const notifications = useMemo<Notification[]>(() => {
    const list: Notification[] = []

    // Backend notifications (in-app)
    const backendNotifs: BackendNotification[] = backendData?.notifications || []
    for (const n of backendNotifs) {
      if (dismissed.has(`be-${n.id}`)) continue
      list.push({
        id: `be-${n.id}`,
        source: 'backend',
        type: n.notification_type,
        severity: n.severity,
        title: n.title,
        detail: n.message,
        icon: getNotifIcon(n.notification_type),
        routePath: n.route_path,
        createdAt: n.created_at,
      })
    }

    // Predictive alerts (critical + high only)
    const predictiveAlerts = (alertsData as { alerts: Alert[] })?.alerts || []
    for (const a of predictiveAlerts) {
      if (a.severity !== 'critical' && a.severity !== 'high') continue
      const id = `pred-${a.type}-${a.entity.die_number}-${a.entity.barcode || ''}`
      if (dismissed.has(id)) continue
      list.push({
        id,
        source: 'predictive',
        type: a.type,
        severity: a.severity,
        title: a.title,
        detail: a.detail,
        icon: a.type === 'wear' ? 'wrench' :
              a.type === 'overdue' ? 'clock' :
              a.type === 'regrind_exhausted' ? 'trending' : 'alert',
      })
    }

    // Stock alerts
    const stockAlerts: StockAlert[] = stockAlertsData || []
    for (const s of stockAlerts) {
      if (s.severity !== 'critical' && s.severity !== 'low') continue
      const id = `stock-${s.component_name}`
      if (dismissed.has(id)) continue
      list.push({
        id,
        source: 'stock',
        type: 'stock',
        severity: s.severity === 'critical' ? 'critical' : 'high',
        title: `Stock bajo: ${s.component_name}`,
        detail: `Disponible: ${s.current_quantity} / Min: ${s.min_stock_level}`,
        icon: 'package',
      })
    }

    return list
  }, [backendData, alertsData, stockAlertsData, dismissed])

  const count = notifications.length
  const backendUnread = countData?.unread_count || 0
  const totalBadge = count > 0 ? count : backendUnread
  const hasCritical = notifications.some(n => n.severity === 'critical')

  const handleDismiss = useCallback(async (id: string) => {
    setDismissed(prev => new Set(prev).add(id))
    // If backend notification, mark as read
    if (id.startsWith('be-')) {
      const realId = id.slice(3)
      try {
        await api.put(`/notifications/${realId}/read`)
        queryClient.invalidateQueries({ queryKey: ['backend-notifications'] })
        queryClient.invalidateQueries({ queryKey: ['backend-notifications-count'] })
      } catch { /* ignore */ }
    }
  }, [queryClient])

  const handleClick = useCallback(async (notif: Notification) => {
    // Mark as read if backend
    if (notif.source === 'backend' && notif.id.startsWith('be-')) {
      const realId = notif.id.slice(3)
      try {
        await api.put(`/notifications/${realId}/read`)
        queryClient.invalidateQueries({ queryKey: ['backend-notifications'] })
        queryClient.invalidateQueries({ queryKey: ['backend-notifications-count'] })
      } catch { /* ignore */ }
    }
    setDismissed(prev => new Set(prev).add(notif.id))
    // Navigate if route_path
    if (notif.routePath) {
      navigate(notif.routePath)
      setOpen(false)
    }
  }, [navigate, queryClient])

  const handleDismissAll = useCallback(async () => {
    setDismissed(new Set(notifications.map(n => n.id)))
    // Mark all backend as read
    try {
      await api.put('/notifications/read-all')
      queryClient.invalidateQueries({ queryKey: ['backend-notifications'] })
      queryClient.invalidateQueries({ queryKey: ['backend-notifications-count'] })
    } catch { /* ignore */ }
    setOpen(false)
  }, [notifications, queryClient])

  return (
    <div className="relative" ref={panelRef} data-tutorial="notifications">
      {/* Bell button */}
      <button
        onClick={() => setOpen(!open)}
        className="relative p-2 rounded-lg hover:bg-gray-100 transition-colors"
        title={`${totalBadge} notificaciones`}
        aria-label="Notificaciones"
      >
        <Bell size={20} className={totalBadge > 0 ? 'text-gray-700' : 'text-gray-500 dark:text-gray-400'} />
        {totalBadge > 0 && (
          <span className={`absolute -top-0.5 -right-0.5 min-w-[18px] h-[18px] flex items-center justify-center rounded-full text-[10px] font-bold text-white ${
            hasCritical ? 'bg-red-500 animate-pulse' : 'bg-orange-500'
          }`}>
            {totalBadge > 99 ? '99+' : totalBadge}
          </span>
        )}
      </button>

      {/* Dropdown panel */}
      {open && (
        <div className="absolute right-0 top-full mt-2 w-80 sm:w-96 bg-white rounded-xl shadow-xl border border-gray-200 z-50 max-h-[70vh] flex flex-col">
          {/* Header */}
          <div className="flex items-center justify-between px-4 py-3 border-b border-gray-100">
            <h3 className="font-semibold text-sm text-gray-900">
              Notificaciones {totalBadge > 0 && <span className="text-gray-500 dark:text-gray-400">({totalBadge})</span>}
            </h3>
            {totalBadge > 0 && (
              <button
                onClick={handleDismissAll}
                className="text-xs text-paver-blue hover:underline"
              >
                Marcar todo como leido
              </button>
            )}
          </div>

          {/* List */}
          <div className="overflow-y-auto flex-1">
            {notifications.length === 0 ? (
              <div className="text-center py-8 text-gray-500 dark:text-gray-400">
                <Bell size={24} className="mx-auto mb-2 opacity-50" />
                <p className="text-sm">Sin alertas activas</p>
              </div>
            ) : (
              <div className="divide-y divide-gray-50">
                {notifications.map(n => {
                  const IconComp = ICON_MAP[n.icon] || AlertTriangle
                  return (
                    <div
                      key={n.id}
                      onClick={() => handleClick(n)}
                      className={`flex items-start gap-3 px-4 py-3 border-l-4 cursor-pointer ${SEVERITY_STYLES[n.severity] || SEVERITY_STYLES.info} hover:brightness-95 transition-colors`}
                    >
                      <IconComp size={16} className="mt-0.5 flex-shrink-0 text-gray-600" />
                      <div className="flex-1 min-w-0">
                        <p className="text-sm font-medium text-gray-900 truncate">{n.title}</p>
                        <p className="text-xs text-gray-600 dark:text-gray-300 mt-0.5 line-clamp-2">{n.detail}</p>
                        {n.createdAt && (
                          <p className="text-[10px] text-gray-500 dark:text-gray-400 mt-1">{timeAgo(n.createdAt)}</p>
                        )}
                      </div>
                      <button
                        onClick={(e) => { e.stopPropagation(); handleDismiss(n.id) }}
                        className="p-1 hover:bg-white/50 rounded flex-shrink-0"
                        title="Descartar"
                        aria-label="Descartar"
                      >
                        <X size={14} className="text-gray-500 dark:text-gray-400" />
                      </button>
                    </div>
                  )
                })}
              </div>
            )}
          </div>
        </div>
      )}
    </div>
  )
}
