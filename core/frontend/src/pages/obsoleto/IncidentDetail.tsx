/**
 * IncidentDetail - PaverBD (Poblacion)
 * Vista completa de un incidente: campos, cascadas, analisis causa raiz y evidencias cierre.
 */
import { useParams, useNavigate } from 'react-router-dom'
import { useQuery } from '@tanstack/react-query'
import { axiosInstance as api } from '../services/api/core'
import {
  AlertOctagon, ArrowLeft, CheckCircle2, Clock, GitBranch,
  FileText, ShieldAlert, BookOpen, Trash2, Users, Zap, AlertTriangle,
  ChevronRight,
} from 'lucide-react'
import clsx from 'clsx'

// ── Types ────────────────────────────────────────────────────────────────────

interface IncidentFull {
  incident_id: string
  incident_number?: string
  depto: string
  fecha: string
  tipo: string
  causa_raiz: string
  duracion_dias: number | null
  impacto_financiero: number | null
  status: string
  description?: string
  resolution_notes?: string
  created_at?: string
  resolved_at?: string
  closed_at?: string
  severity?: string
  of_number?: string
  machine_id?: string
}

interface CascadeItem {
  cascade_id?: string
  type: string
  label: string
  entity_type?: string
  entity_id?: string
  created_at?: string
  status?: string
}

// ── Helpers ───────────────────────────────────────────────────────────────────

const STATUS_COLOR: Record<string, string> = {
  CLOSED:   'bg-green-100 text-green-800',
  OPEN:     'bg-yellow-100 text-yellow-800',
  RESOLVED: 'bg-blue-100 text-blue-800',
}

function normStatus(s: string) {
  return s?.toUpperCase() ?? s
}

function StatusBadge({ status }: { status: string }) {
  const norm = normStatus(status)
  const cls = STATUS_COLOR[norm] ?? 'bg-gray-100 text-gray-700'
  const Icon = norm === 'CLOSED' ? CheckCircle2 : norm === 'OPEN' ? Clock : AlertTriangle
  return (
    <span className={clsx('inline-flex items-center gap-1 px-2.5 py-1 rounded-full text-xs font-semibold', cls)}>
      <Icon size={12} />
      {norm}
    </span>
  )
}

function FieldRow({ label, value }: { label: string; value: React.ReactNode }) {
  return (
    <div className="flex gap-2 py-2 border-b border-gray-100 dark:border-gray-700 last:border-0">
      <span className="w-44 shrink-0 text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wide">
        {label}
      </span>
      <span className="text-sm text-gray-800 dark:text-gray-100 flex-1">
        {value ?? <span className="text-gray-400 italic">—</span>}
      </span>
    </div>
  )
}

const CASCADE_ICONS: Record<string, React.ElementType> = {
  nc:           ShieldAlert,
  training:     BookOpen,
  waste:        Trash2,
  notification: Zap,
  staff:        Users,
  document:     FileText,
}

function CascadeCard({ item }: { item: CascadeItem }) {
  const Icon = CASCADE_ICONS[item.type?.toLowerCase()] ?? GitBranch
  return (
    <div className="flex items-start gap-3 p-3 rounded-lg border border-gray-100 dark:border-gray-700 bg-gray-50 dark:bg-gray-700/40">
      <div className="mt-0.5 w-7 h-7 rounded-full bg-[#c8a96e]/10 flex items-center justify-center shrink-0">
        <Icon size={14} className="text-[#c8a96e]" />
      </div>
      <div className="flex-1 min-w-0">
        <p className="text-sm font-medium text-gray-700 dark:text-gray-200 truncate">{item.label}</p>
        <p className="text-xs text-gray-400 mt-0.5">
          {item.type?.toUpperCase()}
          {item.created_at && ` · ${item.created_at.slice(0, 10)}`}
          {item.status && ` · ${item.status}`}
        </p>
      </div>
    </div>
  )
}

/** Simple visual flow of cascade types */
function ImpactDiagram({ items }: { items: CascadeItem[] }) {
  const types = [...new Set(items.map(i => i.type?.toLowerCase()).filter(Boolean))]
  if (types.length === 0) return null

  return (
    <div className="flex flex-wrap items-center gap-2 py-2">
      <div className="flex items-center justify-center px-3 py-1.5 rounded-lg bg-red-50 border border-red-200 text-xs font-semibold text-red-700">
        INCIDENTE
      </div>
      {types.map((type) => {
        const Icon = CASCADE_ICONS[type!] ?? GitBranch
        const count = items.filter(i => i.type?.toLowerCase() === type).length
        return (
          <div key={type} className="flex items-center gap-1">
            <ChevronRight size={14} className="text-gray-300" />
            <div className="flex items-center gap-1.5 px-3 py-1.5 rounded-lg bg-amber-50 border border-amber-200 text-xs font-semibold text-amber-700">
              <Icon size={12} />
              {type!.toUpperCase()} ({count})
            </div>
          </div>
        )
      })}
    </div>
  )
}

function Spinner() {
  return (
    <div className="flex items-center justify-center py-20">
      <div className="animate-spin h-8 w-8 border-4 border-[#c8a96e] border-t-transparent rounded-full" />
    </div>
  )
}

// ── Main ──────────────────────────────────────────────────────────────────────

export default function IncidentDetail() {
  const { id } = useParams<{ id: string }>()
  const navigate = useNavigate()

  const { data: incident, isLoading: loadInc, isError: errInc } = useQuery<IncidentFull>({
    queryKey: ['audit-incident', id],
    queryFn: () => api.get(`/incidents/${id}`).then(r => r.data?.data ?? r.data),
    enabled: !!id,
  })

  const { data: cascadesRaw, isLoading: loadCasc } = useQuery<CascadeItem[]>({
    queryKey: ['audit-incident-cascades', id],
    queryFn: async () => {
      try {
        const r = await api.get(`/incidents/${id}/cascades`)
        const d = r.data
        if (Array.isArray(d)) return d
        if (Array.isArray(d?.items)) return d.items
        if (Array.isArray(d?.data)) return d.data
        return []
      } catch {
        return []
      }
    },
    enabled: !!id,
  })

  const cascades: CascadeItem[] = cascadesRaw ?? []

  if (loadInc) return <Spinner />
  if (errInc || !incident) {
    return (
      <div className="space-y-4">
        <button onClick={() => navigate(-1)} className="flex items-center gap-1 text-sm text-gray-500 hover:text-gray-700">
          <ArrowLeft size={16} /> Volver
        </button>
        <div className="bg-red-50 border border-red-200 rounded-xl p-6 text-red-700 text-sm">
          No se pudo cargar el incidente. Comprueba que el ID es correcto y el backend esta activo.
        </div>
      </div>
    )
  }

  return (
    <div className="space-y-6 max-w-4xl">
      {/* Header */}
      <div className="flex items-start gap-3">
        <button
          onClick={() => navigate(-1)}
          className="mt-1 flex items-center gap-1 text-sm text-gray-500 hover:text-gray-700 dark:hover:text-gray-300 transition-colors"
        >
          <ArrowLeft size={15} />
          <span className="hidden sm:inline">Volver</span>
        </button>
        <div className="flex-1 min-w-0">
          <div className="flex items-center gap-2 flex-wrap">
            <AlertOctagon className="text-[#c8a96e]" size={22} />
            <h1 className="text-xl font-bold text-gray-800 dark:text-gray-100 font-mono">
              {incident.incident_number ?? incident.incident_id.slice(0, 12)}
            </h1>
            <StatusBadge status={incident.status} />
          </div>
          <p className="text-sm text-gray-500 dark:text-gray-400 mt-0.5">
            {incident.depto} · {incident.fecha?.slice(0, 10)}
          </p>
        </div>
      </div>

      {/* Incident details card */}
      <div className="bg-white dark:bg-gray-800 rounded-xl border border-gray-200 dark:border-gray-700 p-5">
        <h2 className="text-sm font-semibold text-gray-700 dark:text-gray-200 mb-3 uppercase tracking-wide">
          Datos del Incidente
        </h2>
        <FieldRow label="ID" value={<span className="font-mono">{incident.incident_id}</span>} />
        <FieldRow label="Numero" value={incident.incident_number} />
        <FieldRow label="Departamento" value={incident.depto} />
        <FieldRow label="Fecha" value={incident.fecha?.slice(0, 10)} />
        <FieldRow label="Tipo" value={incident.tipo} />
        <FieldRow label="Severidad" value={incident.severity} />
        <FieldRow label="OF numero" value={incident.of_number} />
        <FieldRow label="Maquina" value={incident.machine_id} />
        <FieldRow label="Duracion (dias)" value={incident.duracion_dias?.toString()} />
        <FieldRow
          label="Impacto financiero"
          value={
            incident.impacto_financiero != null
              ? `${incident.impacto_financiero.toLocaleString('es-ES')} €`
              : undefined
          }
        />
        <FieldRow label="Descripcion" value={incident.description} />
        <FieldRow label="Creado" value={incident.created_at?.slice(0, 19).replace('T', ' ')} />
        <FieldRow label="Resuelto" value={incident.resolved_at?.slice(0, 10)} />
        <FieldRow label="Cerrado" value={incident.closed_at?.slice(0, 10)} />
      </div>

      {/* Root cause analysis */}
      <div className="bg-white dark:bg-gray-800 rounded-xl border border-gray-200 dark:border-gray-700 p-5">
        <h2 className="text-sm font-semibold text-gray-700 dark:text-gray-200 mb-3 uppercase tracking-wide">
          Analisis Causa Raiz (ACR)
        </h2>
        {incident.causa_raiz ? (
          <p className="text-sm text-gray-700 dark:text-gray-200 bg-gray-50 dark:bg-gray-700/40 rounded-lg p-4 leading-relaxed whitespace-pre-wrap">
            {incident.causa_raiz}
          </p>
        ) : (
          <p className="text-sm text-gray-400 italic">Sin analisis registrado.</p>
        )}
      </div>

      {/* Cascades impact diagram */}
      {cascades.length > 0 && (
        <div className="bg-white dark:bg-gray-800 rounded-xl border border-gray-200 dark:border-gray-700 p-5">
          <h2 className="text-sm font-semibold text-gray-700 dark:text-gray-200 mb-3 uppercase tracking-wide">
            Diagrama de Impacto (Cascadas)
          </h2>
          <ImpactDiagram items={cascades} />
        </div>
      )}

      {/* Cascades list */}
      <div className="bg-white dark:bg-gray-800 rounded-xl border border-gray-200 dark:border-gray-700 p-5">
        <h2 className="text-sm font-semibold text-gray-700 dark:text-gray-200 mb-3 uppercase tracking-wide flex items-center gap-2">
          <GitBranch size={14} className="text-[#c8a96e]" />
          Cascadas Generadas
          <span className="ml-1 text-xs font-normal text-gray-400">
            ({loadCasc ? '…' : cascades.length} registros)
          </span>
        </h2>
        {loadCasc ? (
          <div className="flex items-center gap-2 py-4 text-sm text-gray-400">
            <div className="animate-spin h-4 w-4 border-2 border-[#c8a96e] border-t-transparent rounded-full" />
            Cargando cascadas...
          </div>
        ) : cascades.length === 0 ? (
          <p className="text-sm text-gray-400 italic">Sin cascadas registradas para este incidente.</p>
        ) : (
          <div className="grid gap-2 sm:grid-cols-2">
            {cascades.map((c, i) => (
              <CascadeCard key={c.cascade_id ?? i} item={c} />
            ))}
          </div>
        )}
      </div>

      {/* Closure evidence */}
      <div className="bg-white dark:bg-gray-800 rounded-xl border border-gray-200 dark:border-gray-700 p-5">
        <h2 className="text-sm font-semibold text-gray-700 dark:text-gray-200 mb-3 uppercase tracking-wide flex items-center gap-2">
          <CheckCircle2 size={14} className="text-green-500" />
          Evidencia de Cierre
        </h2>
        {incident.resolution_notes ? (
          <p className="text-sm text-gray-700 dark:text-gray-200 bg-gray-50 dark:bg-gray-700/40 rounded-lg p-4 leading-relaxed whitespace-pre-wrap">
            {incident.resolution_notes}
          </p>
        ) : (
          <p className="text-sm text-gray-400 italic">Sin notas de resolucion.</p>
        )}
      </div>
    </div>
  )
}
