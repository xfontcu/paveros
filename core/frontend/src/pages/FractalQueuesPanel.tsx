/**
 * FractalQueuesPanel — Panel de gestión de colas Nexus 3 niveles
 * Supervisor ve y gestiona las 3 colas fractal (Departamento | Empresa | Holding).
 * Refresh automático cada 10s.
 * Sprint 3 ERS Fractal 4.0
 */
import { useState } from 'react'
import { RefreshCw, AlertTriangle, GitMerge, Layers, Building2, Globe } from 'lucide-react'
import { useAuth, type AuthUser } from '../contexts/AuthContext'
import {
  useNexusQueueHealth,
  useDepartmentQueue,
  useCompanyQueue,
  useHoldingQueue,
  useNexusDetectBottleneck,
  useNexusConsolidate,
  useNexusOrchestrate,
} from '../hooks/useNexusQueues'
import FractalQueueCard, { type NexusTask } from '../components/FractalQueueCard'

interface QueueHealthRow {
  total_pending: number
  total_assigned: number
  total_overdue: number
  [key: string]: unknown
}

function HealthBadge({ value, label }: { value: unknown; label: string }) {
  return (
    <div className="bg-white border border-gray-200 rounded-lg px-3 py-2 text-center">
      <div className="text-xl font-bold text-gray-800">{String(value ?? '-')}</div>
      <div className="text-xs text-gray-600 dark:text-gray-300 mt-0.5">{label}</div>
    </div>
  )
}

function ColumnHeader({
  icon: Icon,
  title,
  count,
  color,
}: {
  icon: typeof Building2
  title: string
  count: number
  color: string
}) {
  return (
    <div className={`flex items-center gap-2 px-4 py-3 rounded-xl ${color} mb-3`}>
      <Icon size={18} className="text-white shrink-0" />
      <span className="font-bold text-white flex-1">{title}</span>
      <span className="bg-white/20 text-white text-xs font-bold rounded-full px-2 py-0.5">
        {count}
      </span>
    </div>
  )
}

export default function FractalQueuesPanel() {
  const { user } = useAuth()
  const typedUser = user as AuthUser | null
  const companyId: string = String(typedUser?.company_id ?? '')
  const departmentId: string = typedUser?.department_id ?? ''
  const [selectedTask, setSelectedTask] = useState<NexusTask | null>(null)

  // ── Datos ────────────────────────────────────────────────────────────────────
  const { data: health, isLoading: loadingHealth } = useNexusQueueHealth()
  const { data: deptQueue = [], isLoading: loadingDept } = useDepartmentQueue(departmentId || null)
  const { data: companyQueue = [], isLoading: loadingCompany } = useCompanyQueue(companyId || null)
  const { data: holdingQueue = [], isLoading: loadingHolding } = useHoldingQueue()

  // ── Acciones ─────────────────────────────────────────────────────────────────
  const detectBottleneck = useNexusDetectBottleneck()
  const consolidate = useNexusConsolidate()
  const orchestrate = useNexusOrchestrate()

  function handleDetect() {
    if (!companyId) return
    detectBottleneck.mutate({ companyId, threshold: 20 })
  }

  function handleConsolidate() {
    consolidate.mutate({ company_id: companyId || undefined })
  }

  function handleOrchestrate() {
    orchestrate.mutate()
  }

  const healthRow: QueueHealthRow | null = Array.isArray(health)
    ? (health[0] as QueueHealthRow) ?? null
    : (health as QueueHealthRow | null)

  return (
    <div className="p-6 space-y-6">
      {/* Título */}
      <div className="flex items-center gap-3">
        <Layers size={24} className="text-blue-600" />
        <h1 className="text-2xl font-bold text-gray-900">Colas Nexus Fractal</h1>
        <span className="text-sm text-gray-500 dark:text-gray-400 ml-2">— actualización automática cada 10s</span>
      </div>

      {/* ── Cabecera v_queue_health ── */}
      {loadingHealth ? (
        <div className="h-16 bg-gray-100 rounded-xl animate-pulse" />
      ) : healthRow ? (
        <div className="grid grid-cols-2 sm:grid-cols-4 lg:grid-cols-6 gap-3 bg-gray-50 border border-gray-200 rounded-xl p-4">
          <HealthBadge value={healthRow.total_pending} label="Pendientes" />
          <HealthBadge value={healthRow.total_assigned} label="Asignadas" />
          <HealthBadge value={healthRow.total_overdue} label="Vencidas" />
          <HealthBadge value={healthRow.avg_queue_age_minutes} label="Edad media (min)" />
          <HealthBadge value={healthRow.bottleneck_depts} label="Cuellos botella" />
          <HealthBadge value={healthRow.holding_pending} label="Holding pend." />
        </div>
      ) : null}

      {/* ── 3 columnas fractal ── */}
      <div className="grid grid-cols-1 lg:grid-cols-3 gap-6">

        {/* Nivel 1 — Departamento */}
        <div>
          <ColumnHeader
            icon={Building2}
            title="Departamento (N1)"
            count={(deptQueue as NexusTask[]).length}
            color="bg-gradient-to-r from-blue-600 to-blue-700"
          />
          {loadingDept ? (
            <div className="space-y-2">
              {[1, 2, 3].map(i => (
                <div key={i} className="h-16 bg-gray-100 rounded-lg animate-pulse" />
              ))}
            </div>
          ) : (deptQueue as NexusTask[]).length === 0 ? (
            <p className="text-sm text-gray-500 dark:text-gray-400 text-center py-8">Cola vacía</p>
          ) : (
            <div className="space-y-2 max-h-[500px] overflow-y-auto pr-1">
              {(deptQueue as NexusTask[]).map(t => (
                <FractalQueueCard key={t.id} task={t} onClick={setSelectedTask} />
              ))}
            </div>
          )}
        </div>

        {/* Nivel 2 — Empresa */}
        <div>
          <ColumnHeader
            icon={GitMerge}
            title="Empresa (N2)"
            count={Array.isArray(companyQueue) ? companyQueue.length : 0}
            color="bg-gradient-to-r from-orange-500 to-orange-600"
          />

          {/* Acción: detectar cuellos de botella */}
          <button
            onClick={handleDetect}
            disabled={detectBottleneck.isPending || !companyId}
            className="w-full mb-3 flex items-center justify-center gap-2 px-3 py-2 bg-orange-50 border border-orange-200 text-orange-700 rounded-lg text-sm font-medium hover:bg-orange-100 disabled:opacity-50 transition-colors"
          >
            {detectBottleneck.isPending ? (
              <RefreshCw size={14} className="animate-spin" />
            ) : (
              <AlertTriangle size={14} />
            )}
            Detectar bottleneck
          </button>

          {loadingCompany ? (
            <div className="space-y-2">
              {[1, 2, 3].map(i => (
                <div key={i} className="h-16 bg-gray-100 rounded-lg animate-pulse" />
              ))}
            </div>
          ) : !Array.isArray(companyQueue) || companyQueue.length === 0 ? (
            <p className="text-sm text-gray-500 dark:text-gray-400 text-center py-8">Sin datos de empresa</p>
          ) : (
            <div className="space-y-2 max-h-[480px] overflow-y-auto pr-1">
              {(companyQueue as Array<Record<string, unknown>>).map((dept, i) => (
                <div key={i} className="border border-orange-200 bg-orange-50 rounded-lg px-3 py-2.5 text-sm">
                  <div className="flex items-center justify-between">
                    <span className="font-medium text-gray-800 truncate">{dept.department_name as string}</span>
                    <span className="text-orange-600 font-bold">{dept.pending_tasks as number}</span>
                  </div>
                  <div className="flex gap-3 text-xs text-gray-600 dark:text-gray-300 mt-0.5">
                    <span>Vencidas: {dept.overdue_count as number}</span>
                    <span>Prioridad media: {Number(dept.avg_priority ?? 0).toFixed(0)}</span>
                    <span>Edad max: {dept.max_age_minutes as number}m</span>
                  </div>
                </div>
              ))}
            </div>
          )}

          {/* Acción: consolidar a Holding */}
          <button
            onClick={handleConsolidate}
            disabled={consolidate.isPending}
            className="w-full mt-3 flex items-center justify-center gap-2 px-3 py-2 bg-purple-50 border border-purple-200 text-purple-700 rounded-lg text-sm font-medium hover:bg-purple-100 disabled:opacity-50 transition-colors"
          >
            {consolidate.isPending ? (
              <RefreshCw size={14} className="animate-spin" />
            ) : (
              <Layers size={14} />
            )}
            Consolidar a Holding (N2→N3)
          </button>
        </div>

        {/* Nivel 3 — Holding */}
        <div>
          <ColumnHeader
            icon={Globe}
            title="Holding (N3)"
            count={(holdingQueue as NexusTask[]).length}
            color="bg-gradient-to-r from-purple-600 to-purple-700"
          />

          {/* Acción: orquestar global */}
          <button
            onClick={handleOrchestrate}
            disabled={orchestrate.isPending}
            className="w-full mb-3 flex items-center justify-center gap-2 px-3 py-2 bg-purple-50 border border-purple-200 text-purple-700 rounded-lg text-sm font-medium hover:bg-purple-100 disabled:opacity-50 transition-colors"
          >
            {orchestrate.isPending ? (
              <RefreshCw size={14} className="animate-spin" />
            ) : (
              <Globe size={14} />
            )}
            Orquestar Global (N3)
          </button>

          {loadingHolding ? (
            <div className="space-y-2">
              {[1, 2, 3].map(i => (
                <div key={i} className="h-16 bg-gray-100 rounded-lg animate-pulse" />
              ))}
            </div>
          ) : (holdingQueue as NexusTask[]).length === 0 ? (
            <p className="text-sm text-gray-500 dark:text-gray-400 text-center py-8">Cola holding vacía</p>
          ) : (
            <div className="space-y-2 max-h-[460px] overflow-y-auto pr-1">
              {(holdingQueue as NexusTask[]).map(t => (
                <FractalQueueCard key={t.id} task={t} onClick={setSelectedTask} />
              ))}
            </div>
          )}
        </div>
      </div>

      {/* Modal tarea seleccionada */}
      {selectedTask && (
        <div
          className="fixed inset-0 bg-black/30 flex items-center justify-center z-50 p-4"
          onClick={() => setSelectedTask(null)}
        >
          <div
            className="bg-white rounded-xl shadow-xl w-full max-w-md p-5"
            onClick={e => e.stopPropagation()}
          >
            <h3 className="font-bold text-gray-900 text-lg mb-3">{selectedTask.task_type}</h3>
            <dl className="text-sm space-y-1.5">
              <div className="flex gap-2">
                <dt className="text-gray-600 dark:text-gray-300 w-28">ID</dt>
                <dd className="font-mono text-xs text-gray-700">{selectedTask.id}</dd>
              </div>
              <div className="flex gap-2">
                <dt className="text-gray-600 dark:text-gray-300 w-28">Prioridad</dt>
                <dd className="font-bold">{selectedTask.priority}</dd>
              </div>
              <div className="flex gap-2">
                <dt className="text-gray-600 dark:text-gray-300 w-28">Estado</dt>
                <dd className="capitalize">{selectedTask.status}</dd>
              </div>
              <div className="flex gap-2">
                <dt className="text-gray-600 dark:text-gray-300 w-28">Edad</dt>
                <dd>{selectedTask.age_minutes != null ? `${selectedTask.age_minutes} min` : '-'}</dd>
              </div>
              {selectedTask.assigned_to && (
                <div className="flex gap-2">
                  <dt className="text-gray-600 dark:text-gray-300 w-28">Asignado a</dt>
                  <dd>{selectedTask.assigned_to}</dd>
                </div>
              )}
              {selectedTask.machine_id && (
                <div className="flex gap-2">
                  <dt className="text-gray-600 dark:text-gray-300 w-28">Máquina</dt>
                  <dd>{selectedTask.machine_id}</dd>
                </div>
              )}
            </dl>
            <button
              onClick={() => setSelectedTask(null)}
              className="mt-4 w-full py-2 bg-gray-100 hover:bg-gray-200 rounded-lg text-sm font-medium text-gray-700 transition-colors"
            >
              Cerrar
            </button>
          </div>
        </div>
      )}
    </div>
  )
}
