/**
 * NCRegister - PaverBD (Poblacion)
 * Registro de No Conformidades con filtros: norma, severidad, estado.
 */
import { useState, useMemo } from 'react'
import { useNavigate, useSearchParams } from 'react-router-dom'
import { useQuery } from '@tanstack/react-query'
import { axiosInstance as api } from '../services/api/core'
import {
  ShieldAlert, Filter, Eye, AlertTriangle, CheckCircle2, XCircle, Clock,
  ChevronLeft, ChevronRight, Search,
} from 'lucide-react'
import { extractItems } from '../services/api'
import clsx from 'clsx'

// ── Types ────────────────────────────────────────────────────────────────────

interface NCRecord {
  nc_id: string
  nc_number?: string
  norm_code: string
  clause: string
  severity: string
  root_cause?: string
  status: string
  description?: string
  incident_id?: string
  created_at?: string
  closed_at?: string
}

// ── Constants ────────────────────────────────────────────────────────────────

const NORMS = ['IATF-16949', 'ISO-9001', 'ISO-27001', 'ISO-45001', 'ISO-14001', 'RGPD', 'RoHS']
const SEVERITIES = ['Critical', 'Major', 'Minor']
const STATUSES = ['OPEN', 'CLOSED']
const PAGE_SIZE = 20

const SEVERITY_STYLES: Record<string, string> = {
  Critical: 'bg-red-100 text-red-800 border border-red-200',
  Major:    'bg-orange-100 text-orange-800 border border-orange-200',
  Minor:    'bg-yellow-100 text-yellow-800 border border-yellow-200',
  critical: 'bg-red-100 text-red-800 border border-red-200',
  major:    'bg-orange-100 text-orange-800 border border-orange-200',
  minor:    'bg-yellow-100 text-yellow-800 border border-yellow-200',
}

const STATUS_STYLES: Record<string, string> = {
  OPEN:   'bg-yellow-100 text-yellow-800 border border-yellow-200',
  CLOSED: 'bg-green-100 text-green-800 border border-green-200',
  open:   'bg-yellow-100 text-yellow-800 border border-yellow-200',
  closed: 'bg-green-100 text-green-800 border border-green-200',
}

// ── Sub-components ────────────────────────────────────────────────────────────

function SevBadge({ severity }: { severity: string }) {
  const cls = SEVERITY_STYLES[severity] ?? 'bg-gray-100 text-gray-700 border border-gray-200'
  return (
    <span className={clsx('inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-xs font-semibold', cls)}>
      <AlertTriangle size={10} />
      {severity}
    </span>
  )
}

function StatusBadge({ status }: { status: string }) {
  const norm = status?.toUpperCase()
  const cls = STATUS_STYLES[norm] ?? STATUS_STYLES[status] ?? 'bg-gray-100 text-gray-700 border border-gray-200'
  const Icon = norm === 'CLOSED' ? CheckCircle2 : norm === 'OPEN' ? Clock : XCircle
  return (
    <span className={clsx('inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-xs font-semibold', cls)}>
      <Icon size={10} />
      {norm}
    </span>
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

export default function NCRegister() {
  const navigate = useNavigate()
  const [searchParams] = useSearchParams()

  // Initialise norm filter from URL query param (e.g. from AuditDashboard)
  const [normFilter, setNormFilter] = useState(searchParams.get('norm') ?? '')
  const [severityFilter, setSeverityFilter] = useState('')
  const [statusFilter, setStatusFilter] = useState('')
  const [searchQuery, setSearchQuery] = useState('')
  const [page, setPage] = useState(1)

  const params: Record<string, string> = {}
  if (normFilter) params.norm = normFilter
  if (severityFilter) params.severity = severityFilter
  if (statusFilter) params.status = statusFilter

  const { data: rawData, isLoading, isError } = useQuery({
    queryKey: ['nc-records', params],
    queryFn: async () => {
      try {
        const r = await api.get('/nc-records', { params })
        return r.data
      } catch {
        // Fallback: try quality/ncr endpoint
        try {
          const r2 = await api.get('/quality/ncr/', { params: { page_size: 200 } })
          return r2.data
        } catch {
          return []
        }
      }
    },
  })

  const allItems = useMemo<NCRecord[]>(() => {
    const list = extractItems<NCRecord>(rawData)
    if (!searchQuery.trim()) return list
    const q = searchQuery.trim().toLowerCase()
    return list.filter(n =>
      n.nc_id?.toLowerCase().includes(q) ||
      n.nc_number?.toLowerCase().includes(q) ||
      n.clause?.toLowerCase().includes(q) ||
      n.description?.toLowerCase().includes(q)
    )
  }, [rawData, searchQuery])

  const totalPages = Math.max(1, Math.ceil(allItems.length / PAGE_SIZE))
  const safePage = Math.min(page, totalPages)
  const pageItems = allItems.slice((safePage - 1) * PAGE_SIZE, safePage * PAGE_SIZE)

  function resetPage() { setPage(1) }

  return (
    <div className="space-y-5">
      {/* Header */}
      <div className="flex items-center gap-3">
        <ShieldAlert className="text-[#c8a96e]" size={26} />
        <div>
          <h1 className="text-xl font-bold text-gray-800 dark:text-gray-100">Registro de No Conformidades</h1>
          <p className="text-xs text-gray-500 dark:text-gray-400 mt-0.5">
            {allItems.length} registros · {PAGE_SIZE}/pagina
          </p>
        </div>
      </div>

      {/* Filters */}
      <div className="flex flex-wrap gap-3 items-center bg-white dark:bg-gray-800 rounded-xl border border-gray-200 dark:border-gray-700 p-3">
        <Filter size={14} className="text-gray-400 shrink-0" />

        {/* Norm filter */}
        <select
          value={normFilter}
          onChange={e => { setNormFilter(e.target.value); resetPage() }}
          className="text-sm border border-gray-200 dark:border-gray-700 bg-white dark:bg-gray-900 text-gray-700 dark:text-gray-200 rounded-lg px-3 py-1.5 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/50"
        >
          <option value="">Todas las normas</option>
          {NORMS.map(n => <option key={n} value={n}>{n}</option>)}
        </select>

        {/* Severity filter */}
        <select
          value={severityFilter}
          onChange={e => { setSeverityFilter(e.target.value); resetPage() }}
          className="text-sm border border-gray-200 dark:border-gray-700 bg-white dark:bg-gray-900 text-gray-700 dark:text-gray-200 rounded-lg px-3 py-1.5 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/50"
        >
          <option value="">Todas las severidades</option>
          {SEVERITIES.map(s => <option key={s} value={s}>{s}</option>)}
        </select>

        {/* Status filter */}
        <select
          value={statusFilter}
          onChange={e => { setStatusFilter(e.target.value); resetPage() }}
          className="text-sm border border-gray-200 dark:border-gray-700 bg-white dark:bg-gray-900 text-gray-700 dark:text-gray-200 rounded-lg px-3 py-1.5 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/50"
        >
          <option value="">Todos los estados</option>
          {STATUSES.map(s => <option key={s} value={s}>{s}</option>)}
        </select>

        {/* Text search */}
        <div className="flex items-center gap-2 flex-1 min-w-[180px]">
          <Search size={13} className="text-gray-400" />
          <input
            type="text"
            placeholder="Buscar ID / clausula..."
            value={searchQuery}
            onChange={e => { setSearchQuery(e.target.value); resetPage() }}
            className="text-sm w-full border border-gray-200 dark:border-gray-700 bg-white dark:bg-gray-900 text-gray-700 dark:text-gray-200 rounded-lg px-3 py-1.5 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/50"
          />
        </div>

        <span className="text-xs text-gray-400 ml-auto">
          Pag. {safePage}/{totalPages}
        </span>
      </div>

      {isError && (
        <div className="bg-yellow-50 border border-yellow-200 rounded-xl px-4 py-3 text-yellow-700 text-sm">
          El endpoint /nc-records no esta disponible. Intentando /quality/ncr/ como alternativa.
        </div>
      )}

      {/* Table */}
      <div className="bg-white dark:bg-gray-800 rounded-xl border border-gray-200 dark:border-gray-700 overflow-hidden">
        {isLoading ? (
          <Spinner />
        ) : pageItems.length === 0 ? (
          <div className="text-center py-20 text-gray-500 text-sm">
            <ShieldAlert className="mx-auto mb-3 text-gray-300" size={36} />
            No se encontraron NCs con los filtros aplicados.
          </div>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="bg-gray-50 dark:bg-gray-700/60 text-left">
                  <th className="px-4 py-3 text-xs font-semibold text-gray-500 dark:text-gray-400 uppercase tracking-wide">NC-ID</th>
                  <th className="px-4 py-3 text-xs font-semibold text-gray-500 dark:text-gray-400 uppercase tracking-wide">Norma</th>
                  <th className="px-4 py-3 text-xs font-semibold text-gray-500 dark:text-gray-400 uppercase tracking-wide">Clausula</th>
                  <th className="px-4 py-3 text-xs font-semibold text-gray-500 dark:text-gray-400 uppercase tracking-wide">Severidad</th>
                  <th className="px-4 py-3 text-xs font-semibold text-gray-500 dark:text-gray-400 uppercase tracking-wide max-w-xs">Causa Raiz</th>
                  <th className="px-4 py-3 text-xs font-semibold text-gray-500 dark:text-gray-400 uppercase tracking-wide">Estado</th>
                  <th className="px-4 py-3 text-xs font-semibold text-gray-500 dark:text-gray-400 uppercase tracking-wide">Fecha</th>
                  <th className="px-4 py-3 text-xs font-semibold text-gray-500 dark:text-gray-400 uppercase tracking-wide text-center">Incidente</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-gray-100 dark:divide-gray-700">
                {pageItems.map(nc => (
                  <tr
                    key={nc.nc_id}
                    className="hover:bg-gray-50 dark:hover:bg-gray-700/40 transition-colors"
                  >
                    <td className="px-4 py-3 font-mono text-xs text-gray-700 dark:text-gray-300">
                      {nc.nc_number ?? nc.nc_id.slice(0, 10)}
                    </td>
                    <td className="px-4 py-3">
                      <span className="inline-block px-2 py-0.5 rounded text-xs font-mono font-semibold bg-indigo-50 text-indigo-700 border border-indigo-200">
                        {nc.norm_code}
                      </span>
                    </td>
                    <td className="px-4 py-3 text-gray-600 dark:text-gray-300 font-mono text-xs">
                      {nc.clause ?? '—'}
                    </td>
                    <td className="px-4 py-3">
                      <SevBadge severity={nc.severity} />
                    </td>
                    <td className="px-4 py-3 text-gray-600 dark:text-gray-300 max-w-xs truncate" title={nc.root_cause}>
                      {nc.root_cause ?? nc.description ?? '—'}
                    </td>
                    <td className="px-4 py-3">
                      <StatusBadge status={nc.status} />
                    </td>
                    <td className="px-4 py-3 text-gray-500 dark:text-gray-400 text-xs whitespace-nowrap">
                      {nc.created_at?.slice(0, 10) ?? '—'}
                    </td>
                    <td className="px-4 py-3 text-center">
                      {nc.incident_id ? (
                        <button
                          onClick={() => navigate(`/poblacion/incidents/${nc.incident_id}`)}
                          className="inline-flex items-center gap-1 text-xs text-[#c8a96e] hover:text-[#b8954f] font-medium"
                        >
                          <Eye size={12} />
                          Ver
                        </button>
                      ) : (
                        <span className="text-gray-300 text-xs">—</span>
                      )}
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
            {(safePage - 1) * PAGE_SIZE + 1}–{Math.min(safePage * PAGE_SIZE, allItems.length)} de {allItems.length}
          </span>
          <div className="flex items-center gap-2">
            <button
              disabled={safePage <= 1}
              onClick={() => setPage(p => Math.max(1, p - 1))}
              className="p-1.5 rounded-lg border border-gray-200 dark:border-gray-700 disabled:opacity-40 hover:bg-gray-50 dark:hover:bg-gray-700"
            >
              <ChevronLeft size={15} />
            </button>
            {Array.from({ length: totalPages }, (_, i) => i + 1)
              .filter(n => n === 1 || n === totalPages || Math.abs(n - safePage) <= 2)
              .map((n, idx, arr) => (
                <span key={n} className="flex items-center gap-1">
                  {idx > 0 && arr[idx - 1] !== n - 1 && <span className="text-gray-400 text-xs">…</span>}
                  <button
                    onClick={() => setPage(n)}
                    className={clsx(
                      'w-8 h-8 rounded-lg text-sm font-medium',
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
              className="p-1.5 rounded-lg border border-gray-200 dark:border-gray-700 disabled:opacity-40 hover:bg-gray-50 dark:hover:bg-gray-700"
            >
              <ChevronRight size={15} />
            </button>
          </div>
        </div>
      )}
    </div>
  )
}
