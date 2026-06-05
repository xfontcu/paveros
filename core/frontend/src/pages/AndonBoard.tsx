/**
 * AndonBoard — TV de planta tiempo real: eventos Andon activos.
 *
 * Diseño dark fullscreen, refresco cada 5 s (React Query).
 * Cards con color según urgencia.
 */
import { useAndonActive, useAndonAcknowledge, useAndonResolve } from '../hooks/useAndonActive'
import type { AndonEvent } from '../hooks/useAndonActive'
import { useAuth } from '../contexts/AuthContext'
import { Clock, AlertTriangle, Loader2, RefreshCw } from 'lucide-react'

// ── Colores por urgencia ──────────────────────────────────────────────────────

const URGENCY_CARD: Record<string, string> = {
  info:     'bg-slate-700 border-slate-500',
  low:      'bg-green-900  border-green-500',
  medium:   'bg-yellow-900 border-yellow-400',
  high:     'bg-orange-900 border-orange-400',
  critical: 'bg-red-900    border-red-400 animate-pulse shadow-red-500/40 shadow-lg',
}

const URGENCY_BADGE: Record<string, string> = {
  info:     'bg-slate-600 text-slate-200',
  low:      'bg-green-700 text-green-100',
  medium:   'bg-yellow-600 text-yellow-100',
  high:     'bg-orange-600 text-white',
  critical: 'bg-red-600 text-white font-black',
}

const STATUS_BADGE: Record<string, string> = {
  open:          'bg-red-700 text-white',
  acknowledged:  'bg-yellow-600 text-slate-900',
  in_progress:   'bg-blue-600 text-white',
}

const URGENCY_LABEL: Record<string, string> = {
  info: 'INFORMATIVO', low: 'BAJO', medium: 'MEDIO', high: 'ALTO', critical: 'CRÍTICO',
}

const STATUS_LABEL: Record<string, string> = {
  open: 'ABIERTO', acknowledged: 'ACUSADO', in_progress: 'EN CURSO',
}

const CATEGORY_LABEL: Record<string, string> = {
  machine_breakdown: 'Avería Máquina',
  quality_issue:     'Problema Calidad',
  material_shortage: 'Falta Material',
  tooling_issue:     'Problema Útil',
  safety_concern:    'Seguridad',
  help_required:     'Necesito Ayuda',
}

// ── Tarjeta de evento ─────────────────────────────────────────────────────────

function AndonCard({ event }: { event: AndonEvent }) {
  const { user } = useAuth()
  const { mutate: ack, isPending: acking } = useAndonAcknowledge()
  const { mutate: res, isPending: resolving } = useAndonResolve()

  const cardClass = URGENCY_CARD[event.urgency] ?? URGENCY_CARD.medium

  return (
    <div className={`rounded-xl border-2 p-5 flex flex-col gap-3 ${cardClass}`}>
      {/* Cabecera */}
      <div className="flex items-center justify-between gap-2 flex-wrap">
        <span className="text-2xl font-black uppercase text-white tracking-wide">
          {CATEGORY_LABEL[event.event_category] ?? event.event_category}
        </span>
        <div className="flex gap-2">
          <span className={`px-3 py-1 rounded-full text-sm font-bold uppercase ${URGENCY_BADGE[event.urgency]}`}>
            {URGENCY_LABEL[event.urgency] ?? event.urgency}
          </span>
          <span className={`px-3 py-1 rounded-full text-sm font-bold uppercase ${STATUS_BADGE[event.status] ?? 'bg-slate-600 text-white'}`}>
            {STATUS_LABEL[event.status] ?? event.status}
          </span>
        </div>
      </div>

      {/* Info */}
      <div className="text-slate-300 text-base flex flex-col gap-1">
        {event.machine_name && (
          <span><span className="text-slate-500">Máquina:</span> {event.machine_name}</span>
        )}
        {event.message && (
          <span className="text-white/90 text-lg italic">"{event.message}"</span>
        )}
        <span className="flex items-center gap-1 text-slate-400">
          <Clock className="h-4 w-4" />
          {event.called_at}
          {event.called_by_name && ` — ${event.called_by_name}`}
        </span>
      </div>

      {/* Acciones (solo supervisores L3+ ven los botones, el panel tiene acceso total) */}
      <div className="flex gap-3 pt-1 flex-wrap">
        {event.status === 'open' && (
          <button
            type="button"
            disabled={acking}
            onClick={() => ack({ andonId: event.id, by: user?.staff_id ?? '' })}
            className="flex-1 min-w-[140px] py-3 rounded-lg bg-yellow-600 hover:bg-yellow-500
                       text-slate-900 font-bold uppercase tracking-wide text-base
                       disabled:opacity-50 transition-colors"
          >
            {acking ? <Loader2 className="h-5 w-5 animate-spin mx-auto" /> : 'Acusar Recibo'}
          </button>
        )}
        {event.status !== 'resolved' && (
          <button
            type="button"
            disabled={resolving}
            onClick={() => res({ andonId: event.id })}
            className="flex-1 min-w-[140px] py-3 rounded-lg bg-green-700 hover:bg-green-600
                       text-white font-bold uppercase tracking-wide text-base
                       disabled:opacity-50 transition-colors"
          >
            {resolving ? <Loader2 className="h-5 w-5 animate-spin mx-auto" /> : 'Resolver'}
          </button>
        )}
      </div>
    </div>
  )
}

// ── Board principal ───────────────────────────────────────────────────────────

export default function AndonBoard() {
  const { data: events, isLoading, isError, dataUpdatedAt, refetch } = useAndonActive()

  const lastUpdate = dataUpdatedAt
    ? new Date(dataUpdatedAt).toLocaleTimeString('es-ES')
    : '--:--'

  return (
    <div className="min-h-screen bg-slate-950 text-white flex flex-col">

      {/* Header */}
      <header className="flex items-center justify-between px-6 py-4 border-b border-slate-800 bg-slate-900">
        <div className="flex items-center gap-3">
          <AlertTriangle className="h-8 w-8 text-yellow-400" />
          <span className="text-3xl font-black uppercase tracking-widest">ANDON BOARD</span>
        </div>
        <div className="flex items-center gap-3 text-slate-400 text-sm">
          <span>Actualizado: {lastUpdate}</span>
          <button
            type="button"
            onClick={() => refetch()}
            className="p-2 rounded-lg hover:bg-slate-700 transition-colors"
            title="Refrescar"
          >
            <RefreshCw className="h-5 w-5" />
          </button>
        </div>
      </header>

      {/* Contenido */}
      <main className="flex-1 p-6">
        {isLoading && (
          <div className="flex items-center justify-center h-64">
            <Loader2 className="h-12 w-12 animate-spin text-blue-400" />
          </div>
        )}

        {isError && (
          <div className="text-center text-red-400 text-xl py-20">
            Error al cargar eventos Andon. Reintentando...
          </div>
        )}

        {!isLoading && !isError && (!events || events.length === 0) && (
          <div className="flex flex-col items-center justify-center h-64 text-slate-500 gap-4">
            <div className="w-16 h-16 rounded-full border-4 border-green-600 flex items-center justify-center">
              <span className="text-green-500 text-3xl font-black">OK</span>
            </div>
            <p className="text-2xl font-bold text-slate-400 uppercase tracking-wide">
              Sin incidencias activas
            </p>
          </div>
        )}

        {events && events.length > 0 && (
          <div className="grid gap-4 grid-cols-1 md:grid-cols-2 xl:grid-cols-3">
            {events.map(ev => (
              <AndonCard key={ev.id} event={ev} />
            ))}
          </div>
        )}
      </main>

      {/* Footer contador */}
      {events && events.length > 0 && (
        <footer className="px-6 py-3 border-t border-slate-800 bg-slate-900 text-slate-400 text-sm
                           flex justify-between items-center">
          <span>{events.length} incidencia{events.length !== 1 ? 's' : ''} activa{events.length !== 1 ? 's' : ''}</span>
          <span className="animate-pulse text-green-400">● EN VIVO</span>
        </footer>
      )}
    </div>
  )
}
