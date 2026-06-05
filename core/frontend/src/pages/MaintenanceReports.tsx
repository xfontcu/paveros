/**
 * MaintenanceReports.tsx
 * Panel de Reportes de Mantenimiento de BD
 * Visualiza: estado actual, histórico semanal, incidencias críticas
 */

import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useQuery, useQueryClient } from '@tanstack/react-query'
import {
  BarChart, Bar, XAxis, YAxis, CartesianGrid, Tooltip,
  Legend, ResponsiveContainer, Area, AreaChart,
} from 'recharts'
import {
  AlertCircle, CheckCircle, Clock, Database, AlertTriangle,
  RefreshCw, Calendar, Activity, Zap, HardDrive,
} from 'lucide-react'
import { clsx } from 'clsx'
import SectionErrorBoundary from '../components/ui/SectionErrorBoundary'

// ── Types ──────────────────────────────────────────────────────────────────

interface MaintenanceStatus {
  lastUpdate: string
  weekStart: string
  weekEnd: string
  overallStatus: 'SUCCESS' | 'WARNING' | 'FAILED' | 'PENDING'
  totalTasks: number
  successTasks: number
  failedTasks: number
  warningTasks: number
  indexStatus: string
  statsStatus: string
  dbccStatus: string
  logStatus: string
  tempdbStatus: string
  tempdUse: number | null
  logUse: number | null
  criticalIncident: boolean
  hasErrors: boolean
  hasWarnings: boolean
  totalDuration: number
  avgDuration: number
  observations: string | null
  recommendations: string | null
}

interface WeeklyReport {
  date: string
  weekStart: string
  weekEnd: string
  status: string
  totalTasks: number
  successTasks: number
  failedTasks: number
  warningTasks: number
  successPct: string
  duration: number
  hasCritical: boolean
  observations: string | null
}

interface ActiveIncident {
  id: number
  date: string
  type: string
  severity: string
  taskName: string
  error: string
  status: string
  actionTaken: string | null
  daysOpen: number
}

// ── API Types & Fetchers ───────────────────────────────────────────────────

const API_BASE = '/api/maintenance'

async function fetchMaintenanceStatus(): Promise<MaintenanceStatus> {
  const res = await fetch(`${API_BASE}/reports/status`)
  if (!res.ok) throw new Error('Failed to fetch maintenance status')
  return res.json()
}

async function fetchWeeklyReports(): Promise<WeeklyReport[]> {
  const res = await fetch(`${API_BASE}/reports/weekly`)
  if (!res.ok) throw new Error('Failed to fetch weekly reports')
  return res.json()
}

async function fetchActiveIncidents(): Promise<ActiveIncident[]> {
  const res = await fetch(`${API_BASE}/reports/incidents`)
  if (!res.ok) throw new Error('Failed to fetch incidents')
  return res.json()
}

// ── Helper Functions ───────────────────────────────────────────────────────

function getStatusColor(status: string): string {
  switch (status) {
    case 'SUCCESS': return 'text-green-400 bg-green-500/10'
    case 'WARNING': return 'text-amber-400 bg-amber-500/10'
    case 'FAILED': return 'text-red-400 bg-red-500/10'
    case 'PENDING': return 'text-blue-400 bg-blue-500/10'
    default: return 'text-gray-500 dark:text-gray-400 bg-gray-500/10'
  }
}

function getStatusIcon(status: string) {
  switch (status) {
    case 'SUCCESS': return <CheckCircle className="w-5 h-5 text-green-400" />
    case 'WARNING': return <AlertTriangle className="w-5 h-5 text-amber-400" />
    case 'FAILED': return <AlertCircle className="w-5 h-5 text-red-400" />
    case 'PENDING': return <Clock className="w-5 h-5 text-blue-400" />
    default: return <Activity className="w-5 h-5 text-gray-500 dark:text-gray-400" />
  }
}

function getSeverityColor(severity: string): string {
  switch (severity) {
    case 'CRITICAL': return 'bg-red-500/20 text-red-400 border-red-500/30'
    case 'HIGH': return 'bg-orange-500/20 text-orange-400 border-orange-500/30'
    case 'MEDIUM': return 'bg-yellow-500/20 text-yellow-400 border-yellow-500/30'
    case 'LOW': return 'bg-blue-500/20 text-blue-400 border-blue-500/30'
    default: return 'bg-gray-500/20 text-gray-500 dark:text-gray-400 border-gray-500/30'
  }
}

function formatDate(dateStr: string | null): string {
  if (!dateStr) return '-'
  return new Date(dateStr).toLocaleString('es-ES', {
    day: '2-digit', month: '2-digit', year: 'numeric',
    hour: '2-digit', minute: '2-digit',
  })
}

function formatDuration(secs: number | null): string {
  if (!secs) return '-'
  if (secs < 60) return `${Math.round(secs)}s`
  if (secs < 3600) return `${Math.round(secs / 60)}m`
  return `${Math.round(secs / 3600)}h`
}

// ── Main Component ─────────────────────────────────────────────────────────

type TabId = 'status' | 'history' | 'incidents'

export default function MaintenanceReports() {
  const { t: _t } = useTranslation()
  const [activeTab, setActiveTab] = useState<TabId>('status')
  const queryClient = useQueryClient()

  const TABS = [
    { id: 'status' as TabId, icon: Activity, label: 'Estado Actual' },
    { id: 'history' as TabId, icon: Calendar, label: 'Histórico Semanal' },
    { id: 'incidents' as TabId, icon: AlertCircle, label: 'Incidencias Críticas' },
  ]

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div className="flex items-center gap-3">
          <Database className="w-7 h-7 text-[#c8a96e]" />
          <h1 className="text-2xl font-bold text-white">Reportes de Mantenimiento</h1>
        </div>
        <button
          onClick={() => queryClient.invalidateQueries({ queryKey: ['maintenance-reports'] })}
          className="flex items-center gap-2 px-3 py-1.5 bg-[#c8a96e]/20 text-[#c8a96e] rounded hover:bg-[#c8a96e]/30 transition"
        >
          <RefreshCw className="w-4 h-4" />
          Actualizar
        </button>
      </div>

      {/* Tabs */}
      <div className="flex gap-1 border-b border-gray-700/50">
        {TABS.map(tab => {
          const Icon = tab.icon
          const isActive = activeTab === tab.id
          return (
            <button
              key={tab.id}
              onClick={() => setActiveTab(tab.id)}
              className={clsx(
                'flex items-center gap-2 px-4 py-2.5 text-sm font-medium transition-colors border-b-2 -mb-px',
                isActive
                  ? 'border-[#c8a96e] text-[#c8a96e]'
                  : 'border-transparent text-gray-500 dark:text-gray-400 hover:text-gray-200 hover:border-gray-600'
              )}
            >
              <Icon className="w-4 h-4" />
              {tab.label}
            </button>
          )
        })}
      </div>

      {/* Tab Content */}
      <div className="space-y-4">
        {activeTab === 'status' && (
          <SectionErrorBoundary fallbackTitle="Error cargando estado">
            <StatusTab />
          </SectionErrorBoundary>
        )}
        {activeTab === 'history' && (
          <SectionErrorBoundary fallbackTitle="Error cargando histórico">
            <HistoryTab />
          </SectionErrorBoundary>
        )}
        {activeTab === 'incidents' && (
          <SectionErrorBoundary fallbackTitle="Error cargando incidencias">
            <IncidentsTab />
          </SectionErrorBoundary>
        )}
      </div>
    </div>
  )
}

// ═══════════════════════════════════════════════════════════════════════════
// TAB 1: ESTADO ACTUAL
// ═══════════════════════════════════════════════════════════════════════════

function StatusTab() {
  const { data, isLoading, error } = useQuery<MaintenanceStatus>({
    queryKey: ['maintenance-status'],
    queryFn: fetchMaintenanceStatus,
    refetchInterval: 5 * 60_000, // Cada 5 minutos
  })

  if (isLoading) {
    return (
      <div className="flex items-center justify-center h-64">
        <div className="text-gray-500 dark:text-gray-400">Cargando estado...</div>
      </div>
    )
  }

  if (error || !data) {
    return (
      <div className="bg-red-500/10 border border-red-500/30 rounded-lg p-4 text-red-400">
        Error cargando estado de mantenimiento
      </div>
    )
  }

  const successPct = data.totalTasks > 0
    ? Math.round((data.successTasks / data.totalTasks) * 100)
    : 0

  return (
    <div className="space-y-4">
      {/* Estado General */}
      <div className="grid grid-cols-1 lg:grid-cols-3 gap-4">
        {/* Card Principal */}
        <div className={`lg:col-span-2 rounded-lg border p-6 space-y-4 ${
          data.overallStatus === 'SUCCESS'
            ? 'bg-green-500/10 border-green-500/30'
            : data.overallStatus === 'WARNING'
              ? 'bg-amber-500/10 border-amber-500/30'
              : 'bg-red-500/10 border-red-500/30'
        }`}>
          <div className="flex items-center justify-between">
            <div className="space-y-2">
              <div className="text-sm text-gray-500 dark:text-gray-400">Estado General</div>
              <div className="flex items-center gap-3">
                {getStatusIcon(data.overallStatus)}
                <span className={`text-2xl font-bold ${getStatusColor(data.overallStatus)}`}>
                  {data.overallStatus === 'SUCCESS' ? '✓ OK' : data.overallStatus}
                </span>
              </div>
            </div>
            <div className="text-right text-xs text-gray-600 dark:text-gray-300">
              <div>Última actualización:</div>
              <div>{formatDate(data.lastUpdate)}</div>
            </div>
          </div>

          {/* Resumen de Tareas */}
          <div className="grid grid-cols-4 gap-2 pt-4 border-t border-gray-700/50">
            <div className="text-center">
              <div className="text-2xl font-bold text-white">{data.totalTasks}</div>
              <div className="text-xs text-gray-500 dark:text-gray-400">Total</div>
            </div>
            <div className="text-center">
              <div className="text-2xl font-bold text-green-400">{data.successTasks}</div>
              <div className="text-xs text-gray-500 dark:text-gray-400">Exitosas</div>
            </div>
            <div className="text-center">
              <div className="text-2xl font-bold text-amber-400">{data.warningTasks}</div>
              <div className="text-xs text-gray-500 dark:text-gray-400">Advertencias</div>
            </div>
            <div className="text-center">
              <div className="text-2xl font-bold text-red-400">{data.failedTasks}</div>
              <div className="text-xs text-gray-500 dark:text-gray-400">Fallos</div>
            </div>
          </div>
        </div>

        {/* KPIs */}
        <div className="space-y-3">
          <div className="bg-gray-800/50 border border-gray-700/50 rounded-lg p-4 space-y-2">
            <div className="flex items-center justify-between text-sm">
              <span className="text-gray-500 dark:text-gray-400">% Éxito</span>
              <span className={`font-bold ${successPct >= 90 ? 'text-green-400' : successPct >= 70 ? 'text-amber-400' : 'text-red-400'}`}>
                {successPct}%
              </span>
            </div>
            <div className="w-full bg-gray-700/50 rounded-full h-2">
              <div
                className={`h-full rounded-full transition-all ${
                  successPct >= 90 ? 'bg-green-500' : successPct >= 70 ? 'bg-amber-500' : 'bg-red-500'
                }`}
                style={{ width: `${successPct}%` }}
              />
            </div>
          </div>

          <div className="bg-gray-800/50 border border-gray-700/50 rounded-lg p-4 space-y-2">
            <div className="flex items-center justify-between text-sm">
              <span className="text-gray-500 dark:text-gray-400">Duración Prom.</span>
              <span className="font-bold text-white">{formatDuration(data.avgDuration)}</span>
            </div>
          </div>

          {(data.tempdUse || data.logUse) && (
            <div className="bg-gray-800/50 border border-gray-700/50 rounded-lg p-4 space-y-2">
              {data.tempdUse && (
                <div className="flex items-center justify-between text-sm">
                  <span className="text-gray-500 dark:text-gray-400 flex items-center gap-2"><HardDrive className="w-3 h-3" /> TempDB</span>
                  <span className={data.tempdUse > 80 ? 'text-red-400 font-bold' : 'text-white'}>
                    {Math.round(data.tempdUse)}%
                  </span>
                </div>
              )}
              {data.logUse && (
                <div className="flex items-center justify-between text-sm">
                  <span className="text-gray-500 dark:text-gray-400 flex items-center gap-2"><Zap className="w-3 h-3" /> Log</span>
                  <span className={data.logUse > 80 ? 'text-red-400 font-bold' : 'text-white'}>
                    {Math.round(data.logUse)}%
                  </span>
                </div>
              )}
            </div>
          )}
        </div>
      </div>

      {/* Estado por Tarea */}
      <div className="bg-gray-800/30 border border-gray-700/50 rounded-lg p-4 space-y-3">
        <h3 className="text-sm font-semibold text-gray-200">Estado por Tipo de Tarea</h3>
        <div className="space-y-2">
          {[
            { label: 'Índices', value: data.indexStatus },
            { label: 'Estadísticas', value: data.statsStatus },
            { label: 'Integridad DB', value: data.dbccStatus },
            { label: 'Limpieza Logs', value: data.logStatus },
            { label: 'TempDB', value: data.tempdbStatus },
          ].map(task => (
            <div key={task.label} className="flex items-center justify-between text-sm">
              <span className="text-gray-500 dark:text-gray-400">{task.label}</span>
              <div className="flex items-center gap-2">
                {getStatusIcon(task.value)}
                <span className={getStatusColor(task.value)}>{task.value}</span>
              </div>
            </div>
          ))}
        </div>
      </div>

      {/* Observaciones y Recomendaciones */}
      {(data.observations || data.recommendations) && (
        <div className="grid grid-cols-1 lg:grid-cols-2 gap-4">
          {data.observations && (
            <div className="bg-blue-500/10 border border-blue-500/30 rounded-lg p-4">
              <h4 className="text-sm font-semibold text-blue-400 mb-2">Observaciones</h4>
              <p className="text-sm text-blue-200">{data.observations}</p>
            </div>
          )}
          {data.recommendations && (
            <div className="bg-amber-500/10 border border-amber-500/30 rounded-lg p-4">
              <h4 className="text-sm font-semibold text-amber-400 mb-2">Recomendaciones</h4>
              <p className="text-sm text-amber-200">{data.recommendations}</p>
            </div>
          )}
        </div>
      )}
    </div>
  )
}

// ═══════════════════════════════════════════════════════════════════════════
// TAB 2: HISTÓRICO SEMANAL
// ═══════════════════════════════════════════════════════════════════════════

function HistoryTab() {
  const { data, isLoading, error } = useQuery<WeeklyReport[]>({
    queryKey: ['maintenance-weekly'],
    queryFn: fetchWeeklyReports,
    refetchInterval: 10 * 60_000,
  })

  if (isLoading) {
    return <div className="flex items-center justify-center h-64 text-gray-500 dark:text-gray-400">Cargando histórico...</div>
  }

  if (error || !data) {
    return (
      <div className="bg-red-500/10 border border-red-500/30 rounded-lg p-4 text-red-400">
        Error cargando histórico
      </div>
    )
  }

  // Preparar datos para gráficos
  const chartData = data.map(r => ({
    date: new Date(r.date).toLocaleDateString('es-ES', { day: '2-digit', month: '2-digit' }),
    success: r.successTasks,
    failed: r.failedTasks,
    warning: r.warningTasks,
    successPct: parseInt(r.successPct),
  }))

  return (
    <div className="space-y-4">
      {/* Gráfico de Tareas */}
      <div className="bg-gray-800/30 border border-gray-700/50 rounded-lg p-4">
        <h3 className="text-sm font-semibold text-gray-200 mb-4">Tareas por Día</h3>
        <ResponsiveContainer width="100%" height={300}>
          <BarChart data={chartData}>
            <CartesianGrid strokeDasharray="3 3" stroke="#374151" />
            <XAxis dataKey="date" stroke="#9CA3AF" />
            <YAxis stroke="#9CA3AF" />
            <Tooltip
              contentStyle={{ backgroundColor: '#1F2937', border: '1px solid #4B5563' }}
              labelStyle={{ color: '#F3F4F6' }}
            />
            <Legend />
            <Bar dataKey="success" stackId="a" fill="#10B981" name="Exitosas" />
            <Bar dataKey="warning" stackId="a" fill="#F59E0B" name="Advertencias" />
            <Bar dataKey="failed" stackId="a" fill="#EF4444" name="Fallos" />
          </BarChart>
        </ResponsiveContainer>
      </div>

      {/* Gráfico de % Éxito */}
      <div className="bg-gray-800/30 border border-gray-700/50 rounded-lg p-4">
        <h3 className="text-sm font-semibold text-gray-200 mb-4">% Éxito por Día</h3>
        <ResponsiveContainer width="100%" height={250}>
          <AreaChart data={chartData}>
            <CartesianGrid strokeDasharray="3 3" stroke="#374151" />
            <XAxis dataKey="date" stroke="#9CA3AF" />
            <YAxis stroke="#9CA3AF" domain={[0, 100]} />
            <Tooltip
              contentStyle={{ backgroundColor: '#1F2937', border: '1px solid #4B5563' }}
              labelStyle={{ color: '#F3F4F6' }}
            />
            <Area
              type="monotone"
              dataKey="successPct"
              fill="#c8a96e"
              stroke="#c8a96e"
              name="% Éxito"
            />
          </AreaChart>
        </ResponsiveContainer>
      </div>

      {/* Lista de Reportes */}
      <div className="bg-gray-800/30 border border-gray-700/50 rounded-lg p-4">
        <h3 className="text-sm font-semibold text-gray-200 mb-4">Reportes Detallados</h3>
        <div className="space-y-2 max-h-96 overflow-y-auto">
          {data.map((report, i) => (
            <div key={i} className="bg-gray-700/30 border border-gray-700/50 rounded p-3 space-y-2">
              <div className="flex items-center justify-between">
                <span className="text-sm font-mono text-gray-300">
                  {new Date(report.date).toLocaleDateString('es-ES')}
                </span>
                <div className="flex items-center gap-2">
                  {getStatusIcon(report.status)}
                  <span className={`text-xs font-bold ${getStatusColor(report.status)}`}>
                    {report.status}
                  </span>
                </div>
              </div>
              <div className="grid grid-cols-4 gap-2 text-xs text-gray-500 dark:text-gray-400">
                <div>Total: {report.totalTasks}</div>
                <div className="text-green-400">✓ {report.successTasks}</div>
                <div className="text-amber-400">⚠ {report.warningTasks}</div>
                <div className="text-red-400">✕ {report.failedTasks}</div>
              </div>
              {report.hasCritical && (
                <div className="text-xs text-red-400">🔴 Incidencia crítica</div>
              )}
            </div>
          ))}
        </div>
      </div>
    </div>
  )
}

// ═══════════════════════════════════════════════════════════════════════════
// TAB 3: INCIDENCIAS CRÍTICAS
// ═══════════════════════════════════════════════════════════════════════════

function IncidentsTab() {
  const { data, isLoading, error } = useQuery<ActiveIncident[]>({
    queryKey: ['maintenance-incidents'],
    queryFn: fetchActiveIncidents,
    refetchInterval: 5 * 60_000,
  })

  if (isLoading) {
    return <div className="flex items-center justify-center h-64 text-gray-500 dark:text-gray-400">Cargando incidencias...</div>
  }

  if (error || !data) {
    return (
      <div className="bg-red-500/10 border border-red-500/30 rounded-lg p-4 text-red-400">
        Error cargando incidencias
      </div>
    )
  }

  if (data.length === 0) {
    return (
      <div className="bg-green-500/10 border border-green-500/30 rounded-lg p-6 text-center">
        <CheckCircle className="w-8 h-8 text-green-400 mx-auto mb-2" />
        <p className="text-green-400 font-semibold">No hay incidencias abiertas</p>
        <p className="text-green-400/70 text-sm">Sistema operando correctamente</p>
      </div>
    )
  }

  return (
    <div className="space-y-3">
      {data.map(incident => (
        <div
          key={incident.id}
          className={`border rounded-lg p-4 space-y-2 ${getSeverityColor(incident.severity)}`}
        >
          <div className="flex items-start justify-between">
            <div className="space-y-1">
              <div className="flex items-center gap-2">
                <span className="text-xs font-mono font-bold">#{incident.id}</span>
                <span className="text-sm font-semibold">{incident.type}</span>
              </div>
              <div className="text-xs text-gray-300">Tarea: {incident.taskName}</div>
            </div>
            <div className="text-right text-xs">
              <div className="font-mono">{formatDate(incident.date)}</div>
              <div className="text-gray-500 dark:text-gray-400">{incident.daysOpen} días abierta</div>
            </div>
          </div>

          <div className="bg-black/20 rounded p-2 text-xs">
            <div className="text-gray-300 max-h-20 overflow-y-auto">{incident.error}</div>
          </div>

          {incident.actionTaken && (
            <div className="bg-black/20 rounded p-2 text-xs">
              <div className="text-gray-500 dark:text-gray-400 font-semibold mb-1">Acción tomada:</div>
              <div className="text-gray-300">{incident.actionTaken}</div>
            </div>
          )}

          <div className="flex items-center justify-between pt-2 border-t border-current/20">
            <span className="text-xs text-gray-300">Estado: {incident.status}</span>
            <button className="text-xs px-3 py-1 rounded bg-white/10 hover:bg-white/20 transition">
              Ver detalles
            </button>
          </div>
        </div>
      ))}
    </div>
  )
}
