/**
 * DieTimeline - PaverBD
 * Timeline visual de vida completa de un troquel.
 * Muestra historial cronológico: golpes acumulados, OTs, afilados,
 * cambios de componentes e incidencias en una línea temporal visual.
 */
import { useState, useEffect, useMemo } from 'react'
import { useTranslation } from 'react-i18next'
import { useParams, useNavigate } from 'react-router-dom'
import {
  ArrowLeft, Wrench, RotateCcw, AlertTriangle, Package, Factory,
  Loader2, RefreshCw, Calendar, Clock, DollarSign, Hammer,
  TrendingUp, Info, ChevronDown, ChevronUp,
} from 'lucide-react'
import api, { getErrorMessage } from '../services/api'
import EntityLink from '../components/ui/EntityLink'
import SectionErrorBoundary from '../components/ui/SectionErrorBoundary'

// ── Tipos ───────────────────────────────────────────────────────────────────

type EventType = 'work_order' | 'grind' | 'incident' | 'component_change' | 'production'

interface TimelineEvent {
  id: string
  event_type: EventType
  event_date: string
  description: string
  duration_hours?: number | null
  cost_eur?: number | null
  entity_id?: string | null
  entity_label?: string | null
  technician_name?: string | null
  extra?: Record<string, unknown>
}

interface DieBasic {
  die_id: string
  die_number: string
  status: string
  total_strokes: number | null
  created_at: string | null
  description: string | null
  press_tonnage: number | null
  company_id: number | null
}

interface DieComponent {
  component_id?: string
  position?: string | null
  component_name?: string
  material?: string | null
  regrind_count?: number
  max_regrind_cycles?: number | null
  status?: string
  current_length_mm?: number | null
  [key: string]: unknown
}

// ── Helpers ─────────────────────────────────────────────────────────────────

function fmtDate(iso: string | null | undefined): string {
  if (!iso) return '-'
  try {
    return new Date(iso).toLocaleDateString('es-ES', {
      day: '2-digit', month: '2-digit', year: 'numeric',
    })
  } catch {
    return iso
  }
}

function fmtDateTime(iso: string | null | undefined): string {
  if (!iso) return '-'
  try {
    return new Date(iso).toLocaleString('es-ES', {
      day: '2-digit', month: '2-digit', year: 'numeric',
      hour: '2-digit', minute: '2-digit',
    })
  } catch {
    return iso
  }
}

function fmtEur(v: number | null | undefined): string {
  if (v == null) return '-'
  return new Intl.NumberFormat('es-ES', { style: 'currency', currency: 'EUR', maximumFractionDigits: 2 }).format(v)
}

function fmtNum(v: number | null | undefined): string {
  if (v == null) return '-'
  return new Intl.NumberFormat('es-ES').format(v)
}

// ── Configuración de eventos ─────────────────────────────────────────────────

const getEventConfig = (t: ReturnType<typeof useTranslation>['t']) => ({
  work_order: {
    icon: Wrench,
    color: 'text-blue-700',
    bg: 'bg-blue-50',
    border: 'border-blue-200',
    dot: 'bg-blue-500',
    label: t('dieTimeline.eventWorkOrder', 'OT Mantenimiento'),
  },
  grind: {
    icon: RotateCcw,
    color: 'text-yellow-700',
    bg: 'bg-yellow-50',
    border: 'border-yellow-200',
    dot: 'bg-yellow-500',
    label: t('dieTimeline.eventGrind', 'Afilado'),
  },
  incident: {
    icon: AlertTriangle,
    color: 'text-red-700',
    bg: 'bg-red-50',
    border: 'border-red-200',
    dot: 'bg-red-500',
    label: t('dieTimeline.eventIncident', 'Incidencia'),
  },
  component_change: {
    icon: Package,
    color: 'text-purple-700',
    bg: 'bg-purple-50',
    border: 'border-purple-200',
    dot: 'bg-purple-500',
    label: t('dieTimeline.eventComponentChange', 'Cambio componente'),
  },
  production: {
    icon: Factory,
    color: 'text-green-700',
    bg: 'bg-green-50',
    border: 'border-green-200',
    dot: 'bg-green-500',
    label: t('dieTimeline.eventProduction', 'Producción'),
  },
} as const)

const STATUS_COLORS: Record<string, string> = {
  active:      'bg-green-100 text-green-800',
  inactive:    'bg-gray-100 text-gray-700',
  in_rework:   'bg-yellow-100 text-yellow-800',
  scrapped:    'bg-red-100 text-red-800',
  maintenance: 'bg-orange-100 text-orange-800',
}

// ── Función: construir timeline desde work orders ────────────────────────────

function buildTimelineFromWorkOrders(workOrders: Record<string, unknown>[]): TimelineEvent[] {
  const events: TimelineEvent[] = []

  for (const wo of workOrders) {
    const woId = String(wo.id || wo.wo_id || '')
    const woNumber = String(wo.wo_number || wo.code || woId.slice(0, 8))
    const createdAt = String(wo.created_at || wo.date || '')
    const closedAt = String(wo.closed_at || wo.completed_at || '')
    const eventDate = closedAt || createdAt

    if (!eventDate) continue

    // Detectar tipo por description / type
    const desc = String(wo.description || wo.notes || '').toLowerCase()
    const woType = String(wo.wo_type || wo.type || '').toLowerCase()

    let eventType: EventType = 'work_order'
    if (woType.includes('grind') || desc.includes('afilado') || desc.includes('rectif')) {
      eventType = 'grind'
    } else if (desc.includes('component') || desc.includes('sustitución') || desc.includes('cambio pieza')) {
      eventType = 'component_change'
    }

    // Calcular duración
    let durationHours: number | null = null
    if (createdAt && closedAt) {
      try {
        const diff = new Date(closedAt).getTime() - new Date(createdAt).getTime()
        durationHours = Math.round(diff / 36e5 * 10) / 10
      } catch { /* ignorar */ }
    }

    const cost = (wo.total_cost_eur ?? wo.cost_eur ?? null) as number | null

    events.push({
      id: `wo-${woId}`,
      event_type: eventType,
      event_date: eventDate,
      description: `${woNumber}: ${wo.description || wo.title || 'Orden de trabajo'}`,
      duration_hours: durationHours,
      cost_eur: cost,
      entity_id: woId,
      entity_label: woNumber,
      technician_name: (wo.assigned_to_name ?? wo.technician_name ?? null) as string | null,
    })

    // Sub-eventos: acciones de afilado dentro de la OT
    const actions = (wo.actions ?? wo.components ?? []) as Record<string, unknown>[]
    for (const action of actions) {
      const actionType = String(action.action_type || '').toLowerCase()
      if (actionType === 'ground' || actionType === 'grind') {
        events.push({
          id: `grind-${woId}-${action.id || Math.random()}`,
          event_type: 'grind',
          event_date: String(action.performed_at || eventDate),
          description: `Afilado ${action.position || ''} ${action.component_name || ''}`.trim(),
          entity_id: woId,
          entity_label: woNumber,
        })
      } else if (actionType === 'replaced' || actionType === 'installed') {
        events.push({
          id: `comp-${woId}-${action.id || Math.random()}`,
          event_type: 'component_change',
          event_date: String(action.performed_at || eventDate),
          description: `Cambio componente ${action.position || ''}: ${action.component_name || ''}`.trim(),
          entity_id: woId,
          entity_label: woNumber,
        })
      }
    }
  }

  // Ordenar desc
  return events.sort((a, b) => new Date(b.event_date).getTime() - new Date(a.event_date).getTime())
}

// ── KPI Card ────────────────────────────────────────────────────────────────

function KpiCard({ label, value, icon: Icon, colorClass }: {
  label: string
  value: string
  icon: typeof Wrench
  colorClass: string
}) {
  return (
    <div className="bg-white rounded-xl border border-gray-200 p-4 flex items-center gap-3 shadow-sm">
      <div className={`p-2.5 rounded-lg ${colorClass}`}>
        <Icon size={20} className="text-white" />
      </div>
      <div>
        <p className="text-xs text-gray-600 dark:text-gray-300 font-medium">{label}</p>
        <p className="text-lg font-bold text-gray-800 leading-tight">{value}</p>
      </div>
    </div>
  )
}

// ── Timeline Event Card ──────────────────────────────────────────────────────

// ── Component Life Bar ───────────────────────────────────────────────────────

function ComponentLifeBar({ regrind_count, max_regrind_cycles }: {
  regrind_count: number
  max_regrind_cycles: number | null
}) {
  if (!max_regrind_cycles || max_regrind_cycles <= 0) {
    return (
      <div className="flex items-center gap-2">
        <div className="flex-1 bg-gray-100 rounded-full h-2">
          <div className="bg-gray-300 h-2 rounded-full" style={{ width: '0%' }} />
        </div>
        <span className="text-xs text-gray-500 dark:text-gray-400">{regrind_count} / -</span>
      </div>
    )
  }
  const pct = Math.min((regrind_count / max_regrind_cycles) * 100, 100)
  const barColor = pct >= 90 ? 'bg-red-500' : pct >= 70 ? 'bg-yellow-400' : 'bg-green-500'
  return (
    <div className="flex items-center gap-2">
      <div className="flex-1 bg-gray-100 rounded-full h-2 overflow-hidden">
        <div className={`${barColor} h-2 rounded-full transition-all`} style={{ width: `${pct}%` }} />
      </div>
      <span className="text-xs text-gray-600 whitespace-nowrap">
        {regrind_count}/{max_regrind_cycles}
      </span>
    </div>
  )
}

// ── Panel de componentes ─────────────────────────────────────────────────────

function ComponentsPanel({ dieId }: { dieId: string }) {
  const { t } = useTranslation()
  const [components, setComponents] = useState<DieComponent[]>([])
  const [loading, setLoading] = useState(true)

  useEffect(() => {
    if (!dieId) return
    setLoading(true)
    api.get(`/dies/${dieId}/components`)
      .then(r => {
        const data = r.data
        if (Array.isArray(data)) setComponents(data)
        else if (data?.items) setComponents(data.items)
        else if (data?.components) setComponents(data.components)
        else setComponents([])
      })
      .catch(() => setComponents([]))
      .finally(() => setLoading(false))
  }, [dieId])

  if (loading) return (
    <div className="flex items-center justify-center py-8">
      <Loader2 size={20} className="animate-spin text-gray-500 dark:text-gray-400" />
    </div>
  )

  if (!components.length) return (
    <p className="text-sm text-gray-500 dark:text-gray-400 italic py-4 text-center">
      {t('dieTimeline.noComponents', 'Sin componentes registrados')}
    </p>
  )

  return (
    <div className="space-y-2">
      {components.map((comp, idx) => {
        const pos = String(comp.position || comp.smart_code || `POS${String(idx + 1).padStart(2, '0')}`)
        const name = String(comp.component_name || comp.name || comp.category || 'Componente')
        const material = comp.material ? String(comp.material) : null
        const regrind = Number(comp.regrind_count ?? 0)
        const maxRegrind = comp.max_regrind_cycles != null ? Number(comp.max_regrind_cycles) : null
        const status = String(comp.status || 'installed')
        const statusColor = STATUS_COLORS[status] || 'bg-gray-100 text-gray-700'

        return (
          <div key={comp.component_id || idx} className="bg-white border border-gray-100 rounded-lg p-3">
            <div className="flex items-center justify-between mb-1.5">
              <div className="flex items-center gap-2">
                <span className="font-mono text-xs font-bold text-blue-700 bg-blue-50 rounded px-1.5 py-0.5">
                  {pos}
                </span>
                <span className="text-sm font-medium text-gray-800 truncate max-w-[180px]">{name}</span>
              </div>
              <span className={`text-xs rounded-full px-2 py-0.5 font-medium ${statusColor}`}>
                {status}
              </span>
            </div>
            {material && (
              <p className="text-xs text-gray-600 dark:text-gray-300 mb-1.5">{material}</p>
            )}
            <div className="flex items-center gap-2">
              <span className="text-xs text-gray-600 dark:text-gray-300 whitespace-nowrap">
                {t('dieTimeline.lifeUsage', 'Vida útil')}:
              </span>
              <div className="flex-1">
                <ComponentLifeBar regrind_count={regrind} max_regrind_cycles={maxRegrind} />
              </div>
            </div>
          </div>
        )
      })}
    </div>
  )
}

// ── Página principal ─────────────────────────────────────────────────────────

function TimelineEventCardWrapper({ event, isLast, eventConfig, t }: { event: TimelineEvent; isLast: boolean; eventConfig: ReturnType<typeof getEventConfig>; t: ReturnType<typeof useTranslation>['t'] }) {
  const [expanded, setExpanded] = useState(false)
  const cfg = eventConfig[event.event_type] || eventConfig.work_order
  const Icon = cfg.icon
  const hasDetails = !!(event.duration_hours || event.cost_eur || event.technician_name)

  return (
    <div className="relative flex gap-4">
      {/* Línea vertical */}
      <div className="flex flex-col items-center">
        <div className={`w-3 h-3 rounded-full border-2 border-white ring-2 ring-offset-1 mt-1 z-10 flex-shrink-0 ${cfg.dot} ring-${cfg.dot.replace('bg-', '')}`} />
        {!isLast && <div className="w-0.5 bg-gray-200 flex-1 mt-1" />}
      </div>

      {/* Card */}
      <div className={`mb-4 flex-1 rounded-xl border ${cfg.border} ${cfg.bg} shadow-sm overflow-hidden`}>
        <div className="p-3">
          <div className="flex items-start justify-between gap-2">
            <div className="flex items-center gap-2 min-w-0">
              <Icon size={15} className={`flex-shrink-0 ${cfg.color}`} />
              <div className="min-w-0">
                <span className={`text-xs font-semibold uppercase tracking-wide ${cfg.color}`}>
                  {cfg.label}
                </span>
                <p className="text-sm text-gray-800 font-medium leading-snug mt-0.5 break-words">
                  {event.description}
                </p>
              </div>
            </div>
            <div className="flex-shrink-0 text-right">
              <p className="text-xs text-gray-600 dark:text-gray-300 whitespace-nowrap">
                {fmtDateTime(event.event_date)}
              </p>
              {event.entity_id && (
                <EntityLink
                  type="work-order"
                  id={event.entity_id}
                  label={event.entity_label || event.entity_id.slice(0, 8)}
                  className="text-xs mt-0.5"
                />
              )}
            </div>
          </div>

          {/* Chips rápidos */}
          <div className="flex flex-wrap gap-2 mt-2">
            {event.duration_hours != null && (
              <span className="inline-flex items-center gap-1 text-xs bg-white/70 rounded-full px-2 py-0.5 text-gray-600">
                <Clock size={11} />
                {event.duration_hours}h
              </span>
            )}
            {event.cost_eur != null && (
              <span className="inline-flex items-center gap-1 text-xs bg-white/70 rounded-full px-2 py-0.5 text-gray-600">
                <DollarSign size={11} />
                {fmtEur(event.cost_eur)}
              </span>
            )}
            {event.technician_name && (
              <span className="inline-flex items-center gap-1 text-xs bg-white/70 rounded-full px-2 py-0.5 text-gray-600 truncate max-w-[160px]">
                {event.technician_name}
              </span>
            )}
          </div>
        </div>

        {/* Expandir detalles extra */}
        {(hasDetails || event.extra) && (
          <button
            onClick={() => setExpanded(v => !v)}
            className={`w-full flex items-center justify-center gap-1 text-xs py-1.5 border-t ${cfg.border} ${cfg.color} opacity-70 hover:opacity-100 transition-opacity`}
          >
            {expanded ? <ChevronUp size={12} /> : <ChevronDown size={12} />}
            {expanded ? t('dieTimeline.hideDetails', 'Ocultar') : t('dieTimeline.showDetails', 'Ver detalle')}
          </button>
        )}

        {expanded && event.extra && (
          <div className="px-3 pb-3 pt-2 border-t border-white/60">
            {Object.entries(event.extra).filter(([, v]) => v != null).map(([k, v]) => (
              <div key={k} className="flex justify-between text-xs py-0.5">
                <span className="text-gray-600 dark:text-gray-300 capitalize">{k.replace(/_/g, ' ')}</span>
                <span className="font-medium text-gray-700">{String(v)}</span>
              </div>
            ))}
          </div>
        )}
      </div>
    </div>
  )
}

export default function DieTimeline() {
  const { t } = useTranslation()
  const { dieId } = useParams<{ dieId: string }>()
  const navigate = useNavigate()

  const [die, setDie] = useState<DieBasic | null>(null)
  const [events, setEvents] = useState<TimelineEvent[]>([])
  const [loadingDie, setLoadingDie] = useState(true)
  const [loadingEvents, setLoadingEvents] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [showComponents, setShowComponents] = useState(false)
  const [filterType, setFilterType] = useState<EventType | 'all'>('all')

  // Cargar datos del troquel
  useEffect(() => {
    if (!dieId) return
    setLoadingDie(true)
    api.get(`/dies/${dieId}`)
      .then(r => {
        const d = r.data
        setDie({
          die_id: String(d.die_id || d.id || dieId),
          die_number: String(d.die_number || d.code || d.name || dieId),
          status: String(d.status || 'active'),
          total_strokes: d.total_strokes != null ? Number(d.total_strokes) : null,
          created_at: d.created_at ?? null,
          description: d.description ?? null,
          press_tonnage: d.press_tonnage != null ? Number(d.press_tonnage) : null,
          company_id: d.company_id != null ? Number(d.company_id) : null,
        })
      })
      .catch(err => setError(getErrorMessage(err)))
      .finally(() => setLoadingDie(false))
  }, [dieId])

  // Cargar eventos de timeline (primero intenta endpoint dedicado, si falla usa work-orders)
  useEffect(() => {
    if (!dieId) return
    setLoadingEvents(true)

    // Intenta endpoint dedicado
    api.get(`/dies/${dieId}/timeline`)
      .then(r => {
        const data = r.data
        const items: TimelineEvent[] = Array.isArray(data)
          ? data
          : (data?.items || data?.events || [])
        setEvents(items.sort((a: TimelineEvent, b: TimelineEvent) =>
          new Date(b.event_date).getTime() - new Date(a.event_date).getTime()
        ))
        setLoadingEvents(false)
      })
      .catch(() => {
        // Fallback: construir desde work-orders
        api.get(`/dies/${dieId}/work-orders`)
          .then(r => {
            const data = r.data
            const wos: Record<string, unknown>[] = Array.isArray(data)
              ? data
              : (data?.items || data?.work_orders || [])
            setEvents(buildTimelineFromWorkOrders(wos))
          })
          .catch(err2 => setError(getErrorMessage(err2)))
          .finally(() => setLoadingEvents(false))
      })
  }, [dieId])

  // KPIs calculados
  const kpis = useMemo(() => {
    const totalStrokes = die?.total_strokes ?? 0
    const totalWOs = events.filter(e => e.event_type === 'work_order').length
    const totalGrinds = events.filter(e => e.event_type === 'grind').length
    const totalCost = events.reduce((acc, e) => acc + (e.cost_eur || 0), 0)
    return { totalStrokes, totalWOs, totalGrinds, totalCost }
  }, [die, events])

  // Filtrar eventos
  const filteredEvents = useMemo(() => {
    if (filterType === 'all') return events
    return events.filter(e => e.event_type === filterType)
  }, [events, filterType])

  const statusColor = die ? (STATUS_COLORS[die.status] || 'bg-gray-100 text-gray-700') : ''

  // ── Loading inicial ──────────────────────────────────────────────────────
  if (loadingDie) {
    return (
      <div className="min-h-screen bg-gray-50 flex items-center justify-center">
        <div className="text-center">
          <Loader2 size={32} className="animate-spin text-blue-500 mx-auto mb-3" />
          <p className="text-gray-600 dark:text-gray-300">{t('dieTimeline.loadingDie', 'Cargando troquel...')}</p>
        </div>
      </div>
    )
  }

  if (error) {
    return (
      <div className="min-h-screen bg-gray-50 flex items-center justify-center p-4">
        <div className="bg-white rounded-xl border border-red-200 p-6 max-w-md text-center shadow">
          <AlertTriangle size={32} className="text-red-500 mx-auto mb-3" />
          <p className="text-red-700 font-medium mb-4">{error}</p>
          <button
            onClick={() => navigate(-1)}
            className="px-4 py-2 bg-gray-100 rounded-lg text-gray-700 text-sm hover:bg-gray-200 transition"
          >
            {t('common.goBack', 'Volver')}
          </button>
        </div>
      </div>
    )
  }

  return (
    <div className="min-h-screen bg-gray-50">
      {/* ── Header ─────────────────────────────────────────────────── */}
      <div className="bg-white border-b border-gray-200 px-4 py-3 sm:px-6">
        <div className="max-w-5xl mx-auto">
          <button
            onClick={() => navigate(-1)}
            className="flex items-center gap-1.5 text-sm text-gray-600 dark:text-gray-300 hover:text-gray-800 transition mb-3"
          >
            <ArrowLeft size={15} />
            {t('common.goBack', 'Volver')}
          </button>

          <div className="flex flex-wrap items-center gap-3">
            <div>
              <div className="flex items-center gap-2">
                {die ? (
                  <EntityLink
                    type="die"
                    id={die.die_id}
                    label={die.die_number}
                    className="text-xl font-bold text-gray-900"
                  />
                ) : (
                  <span className="text-xl font-bold text-gray-900">{dieId}</span>
                )}
                {die && (
                  <span className={`text-xs font-semibold rounded-full px-2.5 py-0.5 ${statusColor}`}>
                    {die.status}
                  </span>
                )}
              </div>
              {die?.description && (
                <p className="text-sm text-gray-600 dark:text-gray-300 mt-0.5">{die.description}</p>
              )}
            </div>

            <div className="ml-auto flex items-center gap-3 flex-wrap">
              {die?.created_at && (
                <div className="flex items-center gap-1.5 text-sm text-gray-600 dark:text-gray-300">
                  <Calendar size={14} />
                  <span>
                    {t('dieTimeline.created', 'Alta')}: {fmtDate(die.created_at)}
                  </span>
                </div>
              )}
              {die?.total_strokes != null && (
                <div className="flex items-center gap-1.5 text-sm text-gray-700 font-semibold">
                  <Hammer size={14} className="text-gray-500 dark:text-gray-400" />
                  {fmtNum(die.total_strokes)} {t('dieTimeline.strokes', 'golpes')}
                </div>
              )}
            </div>
          </div>
        </div>
      </div>

      <div className="max-w-5xl mx-auto px-4 sm:px-6 py-6 space-y-6">

        {/* ── KPI Row ──────────────────────────────────────────────── */}
        <div className="grid grid-cols-2 lg:grid-cols-4 gap-3">
          <KpiCard
            label={t('dieTimeline.kpiStrokes', 'Golpes totales')}
            value={fmtNum(kpis.totalStrokes)}
            icon={Hammer}
            colorClass="bg-blue-500"
          />
          <KpiCard
            label={t('dieTimeline.kpiWorkOrders', 'Total OTs')}
            value={String(kpis.totalWOs)}
            icon={Wrench}
            colorClass="bg-indigo-500"
          />
          <KpiCard
            label={t('dieTimeline.kpiGrinds', 'Total afilados')}
            value={String(kpis.totalGrinds)}
            icon={RotateCcw}
            colorClass="bg-yellow-500"
          />
          <KpiCard
            label={t('dieTimeline.kpiCost', 'Coste acumulado Mto')}
            value={fmtEur(kpis.totalCost)}
            icon={TrendingUp}
            colorClass="bg-green-500"
          />
        </div>

        {/* ── Layout principal: timeline + panel componentes ────────── */}
        <div className="flex gap-6 flex-col lg:flex-row">

          {/* ── Timeline ───────────────────────────────────────── */}
          <div className="flex-1 min-w-0">
            {/* Filtros por tipo */}
            <div className="flex flex-wrap gap-2 mb-4">
              <button
                onClick={() => setFilterType('all')}
                className={`px-3 py-1.5 rounded-full text-xs font-medium transition border ${
                  filterType === 'all'
                    ? 'bg-gray-800 text-white border-gray-800'
                    : 'bg-white text-gray-600 border-gray-200 hover:border-gray-400'
                }`}
              >
                {t('dieTimeline.filterAll', 'Todos')}
                <span className="ml-1 opacity-70">({events.length})</span>
              </button>
              {(Object.entries(getEventConfig(t)) as [EventType, ReturnType<typeof getEventConfig>[EventType]][]).map(([type, cfg]) => {
                const count = events.filter(e => e.event_type === type).length
                if (!count) return null
                return (
                  <button
                    key={type}
                    onClick={() => setFilterType(type)}
                    className={`px-3 py-1.5 rounded-full text-xs font-medium transition border ${
                      filterType === type
                        ? `${cfg.bg} ${cfg.color} ${cfg.border}`
                        : 'bg-white text-gray-600 border-gray-200 hover:border-gray-400'
                    }`}
                  >
                    {cfg.label}
                    <span className="ml-1 opacity-70">({count})</span>
                  </button>
                )
              })}
            </div>

            {/* Timeline */}
            <div className="bg-white rounded-xl border border-gray-200 p-4 shadow-sm">
              <div className="flex items-center justify-between mb-4">
                <h2 className="text-sm font-semibold text-gray-700 flex items-center gap-2">
                  <Clock size={15} className="text-gray-500 dark:text-gray-400" />
                  {t('dieTimeline.historyTitle', 'Historial cronológico')}
                </h2>
                {loadingEvents && (
                  <RefreshCw size={14} className="animate-spin text-gray-500 dark:text-gray-400" />
                )}
              </div>

              {loadingEvents ? (
                <div className="flex items-center justify-center py-10">
                  <Loader2 size={24} className="animate-spin text-blue-400" />
                </div>
              ) : filteredEvents.length === 0 ? (
                <div className="text-center py-10">
                  <Info size={28} className="text-gray-300 mx-auto mb-2" />
                  <p className="text-sm text-gray-500 dark:text-gray-400">
                    {filterType !== 'all'
                      ? t('dieTimeline.noEventsFilter', 'Sin eventos de este tipo')
                      : t('dieTimeline.noEvents', 'Sin eventos registrados para este troquel')}
                  </p>
                </div>
              ) : (
                <div className="pl-1">
                  {filteredEvents.map((event, idx) => (
                    <SectionErrorBoundary key={event.id}>
                      <TimelineEventCardWrapper
                        event={event}
                        isLast={idx === filteredEvents.length - 1}
                        eventConfig={getEventConfig(t)}
                        t={t}
                      />
                    </SectionErrorBoundary>
                  ))}
                </div>
              )}
            </div>
          </div>

          {/* ── Panel lateral: Componentes ─────────────────────── */}
          <div className="lg:w-80 flex-shrink-0">
            <div className="bg-white rounded-xl border border-gray-200 shadow-sm overflow-hidden">
              <button
                onClick={() => setShowComponents(v => !v)}
                className="w-full flex items-center justify-between px-4 py-3 border-b border-gray-100 hover:bg-gray-50 transition"
              >
                <span className="text-sm font-semibold text-gray-700 flex items-center gap-2">
                  <Package size={15} className="text-gray-500 dark:text-gray-400" />
                  {t('dieTimeline.componentsTitle', 'Componentes del troquel')}
                </span>
                {showComponents ? <ChevronUp size={15} className="text-gray-500 dark:text-gray-400" /> : <ChevronDown size={15} className="text-gray-500 dark:text-gray-400" />}
              </button>

              {showComponents && dieId && (
                <div className="p-3">
                  <SectionErrorBoundary>
                    <ComponentsPanel dieId={dieId} />
                  </SectionErrorBoundary>
                </div>
              )}

              {!showComponents && (
                <div className="px-4 py-3 text-xs text-gray-500 dark:text-gray-400 italic">
                  {t('dieTimeline.componentsHint', 'Haz clic para ver estado de componentes y vida útil')}
                </div>
              )}
            </div>
          </div>
        </div>
      </div>
    </div>
  )
}
