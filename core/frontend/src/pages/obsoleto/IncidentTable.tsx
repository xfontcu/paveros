/**
 * IncidentTable - PaverBD (Poblacion)
 * Vista tabular de los 120 incidentes con filtro depto, paginacion y busqueda.
 * Forma parte del conjunto de pantallas de Poblacion para la auditoria IATF.
 */
import { useState, useMemo } from 'react'
import { useNavigate } from 'react-router-dom'
import { useQuery } from '@tanstack/react-query'
import { axiosInstance as api } from '../services/api/core'
import {
  AlertOctagon, Search, Filter, ChevronLeft, ChevronRight, Eye,
  AlertTriangle, CheckCircle2, Clock,
} from 'lucide-react'
import { extractItems } from '../services/api'
import clsx from 'clsx'

// ── Types ────────────────────────────────────────────────────────────────────

interface AuditIncident {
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
}

// ── Constants ────────────────────────────────────────────────────────────────

const DEPTOS = ['COMERCIAL', 'QA', 'HR', 'SEC', 'ENV', 'MEC']
const PAGE_SIZE = 20

const STATUS_COLOR: Record<string, string> = {
  CLOSED:   'bg-green-100 text-green-800 border border-green-200',
  OPEN:     'bg-yellow-100 text-yellow-800 border border-yellow-200',
  RESOLVED: 'bg-blue-100 text-blue-800 border border-blue-200',
  resolved: 'bg-blue-100 text-blue-800 border border-blue-200',
  closed:   'bg-green-100 text-green-800 border border-green-200',
  open:     'bg-yellow-100 text-yellow-800 border border-yellow-200',
}

function normalizeStatus(s: string): string {
  return s?.toUpperCase() === 'CLOSED' ? 'CLOSED' : s?.toUpperCase() === 'OPEN' ? 'OPEN' : s?.toUpperCase() ?? s
}

// ── Sub-components ────────────────────────────────────────────────────────────

function StatusBadge({ status }: { status: string }) {
  const norm = normalizeStatus(status)
  const cls = STATUS_COLOR[norm] ?? STATUS_COLOR[status] ?? 'bg-gray-100 text-gray-700 border border-gray-200'
  const Icon = norm === 'CLOSED' ? CheckCircle2 : norm === 'OPEN' ? Clock : AlertTriangle
  return (
    <span className={clsx('inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-xs font-medium', cls)}>
      <Icon size={11} />
      {norm}
    </span>
  )
}

function DeptoBadge({ depto }: { depto: string }) {
  return (
    <span className="inline-block px-2 py-0.5 rounded text-xs font-mono font-semibold bg-indigo-50 text-indigo-700 border border-indigo-200">
      {depto}
    </span>
  )
}

function EmptyState() {
  return (
    <div className="text-center py-20 text-gray-500 dark:text-gray-400">
      <AlertOctagon className="mx-auto mb-3 text-gray-300" size={40} />
      <p className="text-sm">No se encontraron incidentes con los filtros aplicados.</p>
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

// ── Main component ────────────────────────────────────────────────────────────

export default function IncidentTable() {
  const navigate = useNavigate()

  const [deptoFilter, setDeptoFilter] = useState('')
  const [searchId, setSearchId] = useState('')
  const [page, setPage] = useState(1)

  // Fetch all incidents with optional depto filter
  const { data: rawData, isLoading, isError } = useQuery({
    queryKey: ['audit-incidents', deptoFilter],
    queryFn: () => api.get('/incidents/', {
      params: { page_size: 200, ...(deptoFilter ? { depto: deptoFilter } : {}) },
    }).then(r => r.data),
  })

  const allItems = useMemo<AuditIncident[]>(() => {
    const list = extractItems<AuditIncident>(rawData)
    if (!searchId.trim()) return list
    const q = searchId.trim().toLowerCase()
    return list.filter(i =>
      i.incident_id?.toLowerCase().includes(q) ||
      i.incident_number?.toLowerCase().includes(q)
    )
  }, [rawData, searchId])

  const totalPages = Math.max(1, Math.ceil(allItems.length / PAGE_SIZE))
  const safePage = Math.min(page, totalPages)
  const pageItems = allItems.slice((safePage - 1) * PAGE_SIZE, safePage * PAGE_SIZE)

  function handleDeptoChange(d: string) {
    setDeptoFilter(d)
    setPage(1)
  }

  function handleSearch(v: string) {
    setSearchId(v)
    setPage(1)
  }

  return (
    <div className="space-y-5">
      {/* Header */}
      <div className="flex items-center gap-3">
        <AlertOctagon className="text-[#c8a96e]" size={26} />
        <div>
          <h1 className="text-xl font-bold text-gray-800 dark:text-gray-100">
            Registro de Incidentes
          </h1>
          <p className="text-xs text-gray-500 dark:text-gray-400 mt-0.5">
            {allItems.length} incidentes · paginacion {PAGE_SIZE}/pagina
          </p>
        </div>
      </div>

      {/* Filters bar */}
      <div className="flex flex-wrap gap-3 items-center bg-white dark:bg-gray-800 rounded-xl border border-gray-200 dark:border-gray-700 p-3">
        {/* Depto filter */}
        <div className="flex items-center gap-2">
          <Filter size={14} className="text-gray-400" />
          <select
            value={deptoFilter}
            onChange={e => handleDeptoChange(e.target.value)}
            className="text-sm border border-gray-200 dark:border-gray-700 bg-white dark:bg-gray-900 text-gray-700 dark:text-gray-200 rounded-lg px-3 py-1.5 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/50"
          >
            <option value="">Todos los deptos</option>
            {DEPTOS.map(d => <option key={d} value={d}>{d}</option>)}
          </select>
        </div>

        {/* Search by ID */}
        <div className="flex items-center gap-2 flex-1 min-w-[200px]">
          <Search size={14} className="text-gray-400" />
          <input
            type="text"
            placeholder="Buscar por ID incidente..."
            value={searchId}
            onChange={e => handleSearch(e.target.value)}
            className="text-sm w-full border border-gray-200 dark:border-gray-700 bg-white dark:bg-gray-900 text-gray-700 dark:text-gray-200 rounded-lg px-3 py-1.5 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/50"
          />
        </div>

        <span className="text-xs text-gray-400 ml-auto">
          Pagina {safePage} / {totalPages}
        </span>
      </div>

      {/* Table */}
      <div className="bg-white dark:bg-gray-800 rounded-xl border border-gray-200 dark:border-gray-700 overflow-hidden">
        {isLoading ? (
          <Spinner />
        ) : isError ? (
          <div className="text-center py-10 text-red-500 text-sm">
            Error al cargar incidentes. Verifique conexion con el backend.
          </div>
        ) : pageItems.length === 0 ? (
          <EmptyState />
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="bg-gray-50 dark:bg-gray-700/60 text-left">
                  <th className="px-4 py-3 text-xs font-semibold text-gray-500 dark:text-gray-400 uppercase tracking-wide w-32">ID</th>
                  <th className="px-4 py-3 text-xs font-semibold text-gray-500 dark:text-gray-400 uppercase tracking-wide">Depto</th>
                  <th className="px-4 py-3 text-xs font-semibold text-gray-500 dark:text-gray-400 uppercase tracking-wide">Fecha</th>
                  <th className="px-4 py-3 text-xs font-semibold text-gray-500 dark:text-gray-400 uppercase tracking-wide">Tipo</th>
                  <th className="px-4 py-3 text-xs font-semibold text-gray-500 dark:text-gray-400 uppercase tracking-wide max-w-xs">Causa Raiz</th>
                  <th className="px-4 py-3 text-xs font-semibold text-gray-500 dark:text-gray-400 uppercase tracking-wide text-right">Duracion (d)</th>
                  <th className="px-4 py-3 text-xs font-semibold text-gray-500 dark:text-gray-400 uppercase tracking-wide text-right">Impacto (€)</th>
                  <th className="px-4 py-3 text-xs font-semibold text-gray-500 dark:text-gray-400 uppercase tracking-wide">Estado</th>
                  <th className="px-4 py-3 text-xs font-semibold text-gray-500 dark:text-gray-400 uppercase tracking-wide text-center">Ver</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-gray-100 dark:divide-gray-700">
                {pageItems.map(inc => (
                  <tr
                    key={inc.incident_id}
                    className="hover:bg-gray-50 dark:hover:bg-gray-700/40 transition-colors cursor-pointer"
                    onClick={() => navigate(`/poblacion/incidents/${inc.incident_id}`)}
                  >
                    <td className="px-4 py-3 font-mono text-xs text-gray-700 dark:text-gray-300">
                      {inc.incident_number ?? inc.incident_id.slice(0, 8)}
                    </td>
                    <td className="px-4 py-3">
                      <DeptoBadge depto={inc.depto} />
                    </td>
                    <td className="px-4 py-3 text-gray-600 dark:text-gray-300 whitespace-nowrap">
                      {inc.fecha ? inc.fecha.slice(0, 10) : '—'}
                    </td>
                    <td className="px-4 py-3 text-gray-700 dark:text-gray-200 max-w-[120px] truncate" title={inc.tipo}>
                      {inc.tipo ?? '—'}
                    </td>
                    <td className="px-4 py-3 text-gray-600 dark:text-gray-300 max-w-xs truncate" title={inc.causa_raiz}>
                      {inc.causa_raiz ?? '—'}
                    </td>
                    <td className="px-4 py-3 text-right text-gray-700 dark:text-gray-200 tabular-nums">
                      {inc.duracion_dias ?? '—'}
                    </td>
                    <td className="px-4 py-3 text-right text-gray-700 dark:text-gray-200 tabular-nums">
                      {inc.impacto_financiero != null
                        ? `${inc.impacto_financiero.toLocaleString('es-ES', { minimumFractionDigits: 0 })} €`
                        : '—'}
                    </td>
                    <td className="px-4 py-3">
                      <StatusBadge status={inc.status} />
                    </td>
                    <td className="px-4 py-3 text-center">
                      <button
                        onClick={e => { e.stopPropagation(); navigate(`/poblacion/incidents/${inc.incident_id}`) }}
                        className="inline-flex items-center gap-1 text-xs text-[#c8a96e] hover:text-[#b8954f] font-medium"
                      >
                        <Eye size={13} />
                        Ver
                      </button>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </div>

      {/* Pagination */}
      {!isLoading && pageItems.length > 0 && (
        <div className="flex items-center justify-between">
          <span className="text-xs text-gray-500 dark:text-gray-400">
            Mostrando {(safePage - 1) * PAGE_SIZE + 1}–{Math.min(safePage * PAGE_SIZE, allItems.length)} de {allItems.length} incidentes
          </span>
          <div className="flex items-center gap-2">
            <button
              disabled={safePage <= 1}
              onClick={() => setPage(p => Math.max(1, p - 1))}
              className="p-1.5 rounded-lg border border-gray-200 dark:border-gray-700 disabled:opacity-40 hover:bg-gray-50 dark:hover:bg-gray-700 transition-colors"
            >
              <ChevronLeft size={16} />
            </button>
            {Array.from({ length: totalPages }, (_, i) => i + 1).filter(n =>
              n === 1 || n === totalPages || Math.abs(n - safePage) <= 2
            ).map((n, idx, arr) => (
              <span key={n}>
                {idx > 0 && arr[idx - 1] !== n - 1 && (
                  <span className="px-1 text-gray-400">…</span>
                )}
                <button
                  onClick={() => setPage(n)}
                  className={clsx(
                    'w-8 h-8 rounded-lg text-sm font-medium transition-colors',
                    n === safePage
                      ? 'bg-[#c8a96e] text-white'
                      : 'border border-gray-200 dark:border-gray-700 hover:bg-gray-50 dark:hover:bg-gray-700 text-gray-700 dark:text-gray-200',
                  )}
                >
                  {n}
                </button>
              </span>
            ))}
            <button
              disabled={safePage >= totalPages}
              onClick={() => setPage(p => Math.min(totalPages, p + 1))}
              className="p-1.5 rounded-lg border border-gray-200 dark:border-gray-700 disabled:opacity-40 hover:bg-gray-50 dark:hover:bg-gray-700 transition-colors"
            >
              <ChevronRight size={16} />
            </button>
          </div>
        </div>
      )}
    </div>
  )
}
