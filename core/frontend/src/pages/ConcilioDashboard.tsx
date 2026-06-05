/**
 * ConcilioDashboard.tsx -- Pilar 6 Concilio 47 Expertos (V721 2026-06-04)
 * Dashboard operativo del Concilio IA: reviews de migraciones, scores por
 * experto, progreso de quorum, backlog pendiente.
 *
 * Ruta: /concilio-ia (minLevel=3, requiere permiso concilio:view_dashboard)
 * Endpoints consumidos:
 *   GET /concilio/reviews         -- resumen + scores + recientes
 *   GET /concilio/experts         -- 47 expertos activos
 *   GET /concilio/quorum          -- configuracion quorum
 *   GET /concilio/reviews/:ver    -- detalle por migration_version (drill-down)
 */
import { useState, useEffect, useCallback } from 'react'
import api, { getErrorMessage } from '../services/api'
import {
  Brain, CheckCircle, XCircle, AlertTriangle, Clock,
  RefreshCw, ChevronDown, ChevronRight, Users, Shield,
  BarChart2, FileText, Loader,
} from 'lucide-react'

// -- Types -------------------------------------------------------------------

interface ReviewSummary {
  total: number
  queued: number
  reviewing: number
  approved: number
  rejected: number
  partial_conditional: number
  avg_score_global: number | null
  last_completed_at: string | null
  oldest_pending_at: string | null
}

interface ExpertScore {
  expert_domain: string
  total_opinions: number
  approvals: number
  rejections: number
  concerns: number
  avg_score: number | null
  pending: number
}

interface RecentReview {
  id: string
  migration_version: string
  status: string
  aggregate_verdict: string | null
  aggregate_score: number | null
  requested_at: string | null
  completed_at: string | null
  total_opinions: number
  completed_opinions: number
}

interface ReviewsData {
  summary: ReviewSummary
  expert_scores: ExpertScore[]
  recent_reviews: RecentReview[]
  total_experts_active: number
  quorum_migration: number | null
  quorum_experts_total: number | null
}

interface ReviewOpinion {
  expert_domain: string
  verdict: string
  score: number | null
  reasoning: string | null
  specific_concerns: string | null
  reviewed_at: string | null
  duration_ms: number | null
}

interface ReviewDetail {
  id: string
  migration_version: string
  status: string
  aggregate_verdict: string | null
  aggregate_score: number | null
  requested_at: string | null
  completed_at: string | null
  opinions: ReviewOpinion[]
}

// -- Helpers -----------------------------------------------------------------

function verdictColor(verdict: string | null): string {
  switch (verdict) {
    case 'approved':
    case 'approve':
    case 'PASS':
      return 'text-green-600'
    case 'rejected':
    case 'reject':
    case 'FAIL':
      return 'text-red-600'
    case 'partial':
    case 'partial_conditional':
    case 'concern':
    case 'CONDITIONAL':
      return 'text-yellow-600'
    case 'reviewing':
      return 'text-blue-600'
    case 'queued':
      return 'text-gray-500'
    default:
      return 'text-gray-400'
  }
}

function verdictIcon(verdict: string | null) {
  switch (verdict) {
    case 'approved':
    case 'approve':
    case 'PASS':
      return <CheckCircle className="w-4 h-4 text-green-600" />
    case 'rejected':
    case 'reject':
    case 'FAIL':
      return <XCircle className="w-4 h-4 text-red-600" />
    case 'partial':
    case 'concern':
    case 'CONDITIONAL':
      return <AlertTriangle className="w-4 h-4 text-yellow-600" />
    case 'reviewing':
      return <Loader className="w-4 h-4 text-blue-600 animate-spin" />
    default:
      return <Clock className="w-4 h-4 text-gray-400" />
  }
}

function formatDate(iso: string | null): string {
  if (!iso) return '--'
  try {
    return new Date(iso).toLocaleString('es-ES', {
      day: '2-digit', month: '2-digit', year: '2-digit',
      hour: '2-digit', minute: '2-digit',
    })
  } catch {
    return iso
  }
}

function progressPct(done: number, total: number): number {
  if (!total || total === 0) return 0
  return Math.min(100, Math.round((done / total) * 100))
}

// -- Sub-components ----------------------------------------------------------

function SummaryCard({ label, value, color }: { label: string; value: number | string; color?: string }) {
  return (
    <div className="bg-white rounded-lg shadow p-4 flex flex-col items-center gap-1">
      <span className={`text-2xl font-bold ${color || 'text-gray-800'}`}>{value}</span>
      <span className="text-xs text-gray-500 text-center">{label}</span>
    </div>
  )
}

function QuorumBar({ done, total, quorum }: { done: number; total: number; quorum: number }) {
  const pct = progressPct(done, total)
  const quorumPct = progressPct(quorum, total)
  const reached = done >= quorum
  return (
    <div className="space-y-1">
      <div className="flex justify-between text-xs text-gray-500">
        <span>{done}/{total} expertos</span>
        <span className={reached ? 'text-green-600 font-medium' : 'text-yellow-600'}>
          {reached ? 'Quorum alcanzado' : `Quorum en ${quorum}/${total}`}
        </span>
      </div>
      <div className="w-full bg-gray-200 rounded-full h-2 relative">
        <div
          className={`h-2 rounded-full transition-all ${reached ? 'bg-green-500' : 'bg-blue-500'}`}
          style={{ width: `${pct}%` }}
        />
        {/* Marca quorum */}
        <div
          className="absolute top-0 h-2 border-r-2 border-red-400"
          style={{ left: `${quorumPct}%` }}
          title={`Quorum: ${quorum}`}
        />
      </div>
    </div>
  )
}

function ReviewRow({
  review,
  quorum,
  onExpand,
  expanded,
}: {
  review: RecentReview
  quorum: number
  onExpand: (id: string) => void
  expanded: boolean
}) {
  const pct = progressPct(review.completed_opinions, review.total_opinions)
  return (
    <tr
      className="hover:bg-gray-50 cursor-pointer"
      onClick={() => onExpand(review.migration_version)}
    >
      <td className="px-3 py-2 text-xs font-mono text-gray-700">
        V{review.migration_version}
        {expanded ? <ChevronDown className="inline w-3 h-3 ml-1" /> : <ChevronRight className="inline w-3 h-3 ml-1" />}
      </td>
      <td className="px-3 py-2">
        <span className={`flex items-center gap-1 text-xs ${verdictColor(review.status)}`}>
          {verdictIcon(review.status)}
          {review.status}
        </span>
      </td>
      <td className="px-3 py-2">
        {review.aggregate_verdict ? (
          <span className={`text-xs font-medium ${verdictColor(review.aggregate_verdict)}`}>
            {review.aggregate_verdict}
          </span>
        ) : (
          <span className="text-xs text-gray-400">--</span>
        )}
      </td>
      <td className="px-3 py-2 text-xs text-right text-gray-600">
        {review.aggregate_score != null ? `${review.aggregate_score.toFixed(1)}` : '--'}
      </td>
      <td className="px-3 py-2 min-w-[100px]">
        <div className="flex items-center gap-2">
          <div className="flex-1 bg-gray-200 rounded-full h-1.5">
            <div
              className={`h-1.5 rounded-full ${review.completed_opinions >= quorum ? 'bg-green-500' : 'bg-blue-400'}`}
              style={{ width: `${pct}%` }}
            />
          </div>
          <span className="text-xs text-gray-500 whitespace-nowrap">
            {review.completed_opinions}/{review.total_opinions}
          </span>
        </div>
      </td>
      <td className="px-3 py-2 text-xs text-gray-400">
        {formatDate(review.requested_at)}
      </td>
    </tr>
  )
}

function ReviewDetailPanel({ detail }: { detail: ReviewDetail }) {
  return (
    <tr>
      <td colSpan={6} className="px-4 py-3 bg-gray-50 border-b">
        <div className="grid grid-cols-2 gap-2 md:grid-cols-3 lg:grid-cols-4">
          {detail.opinions.map((op) => (
            <div key={op.expert_domain} className="bg-white rounded border p-2 text-xs">
              <div className="flex items-center gap-1 font-medium text-gray-700 mb-1">
                {verdictIcon(op.verdict)}
                <span className="font-mono">{op.expert_domain}</span>
              </div>
              <div className={`text-xs ${verdictColor(op.verdict)}`}>{op.verdict}</div>
              {op.score != null && (
                <div className="text-gray-500">Score: {op.score.toFixed(1)}</div>
              )}
              {op.specific_concerns && (
                <div className="text-gray-400 mt-1 line-clamp-2" title={op.specific_concerns}>
                  {op.specific_concerns.slice(0, 80)}...
                </div>
              )}
            </div>
          ))}
        </div>
      </td>
    </tr>
  )
}

// -- Main Component ----------------------------------------------------------

export default function ConcilioDashboard() {
  const [data, setData] = useState<ReviewsData | null>(null)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [expandedVersion, setExpandedVersion] = useState<string | null>(null)
  const [detailMap, setDetailMap] = useState<Record<string, ReviewDetail>>({})
  const [loadingDetail, setLoadingDetail] = useState<string | null>(null)
  const [statusFilter, setStatusFilter] = useState<string>('all')
  const [searchVersion, setSearchVersion] = useState('')

  const fetchData = useCallback(async () => {
    setLoading(true)
    setError(null)
    try {
      const resp = await api.get('/concilio/reviews?limit=50')
      setData(resp.data)
    } catch (err) {
      setError(getErrorMessage(err))
    } finally {
      setLoading(false)
    }
  }, [])

  useEffect(() => {
    fetchData()
  }, [fetchData])

  const handleExpand = useCallback(async (version: string) => {
    if (expandedVersion === version) {
      setExpandedVersion(null)
      return
    }
    setExpandedVersion(version)
    if (detailMap[version]) return

    setLoadingDetail(version)
    try {
      const resp = await api.get(`/concilio/reviews/${version}`)
      setDetailMap((prev) => ({ ...prev, [version]: resp.data }))
    } catch (err) {
      // Ignore: just wont show detail
    } finally {
      setLoadingDetail(null)
    }
  }, [expandedVersion, detailMap])

  const filteredReviews = (data?.recent_reviews || []).filter((r) => {
    const statusOk = statusFilter === 'all' || r.status === statusFilter
    const versionOk = !searchVersion || r.migration_version.includes(searchVersion)
    return statusOk && versionOk
  })

  const quorum = data?.quorum_migration || 9
  const quorumTotal = data?.quorum_experts_total || 47

  if (loading) {
    return (
      <div className="flex items-center justify-center h-64">
        <Loader className="w-8 h-8 animate-spin text-blue-500" />
        <span className="ml-3 text-gray-600">Cargando Concilio IA...</span>
      </div>
    )
  }

  if (error) {
    return (
      <div className="p-6 bg-red-50 border border-red-200 rounded-lg">
        <div className="flex items-center gap-2 text-red-700">
          <AlertTriangle className="w-5 h-5" />
          <span className="font-medium">Error cargando Concilio</span>
        </div>
        <p className="text-sm text-red-600 mt-2">{error}</p>
        <button
          onClick={fetchData}
          className="mt-3 px-4 py-2 bg-red-600 text-white rounded text-sm hover:bg-red-700"
        >
          Reintentar
        </button>
      </div>
    )
  }

  const s = data?.summary

  return (
    <div className="space-y-6 p-6">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div className="flex items-center gap-3">
          <Brain className="w-7 h-7 text-purple-600" />
          <div>
            <h1 className="text-xl font-bold text-gray-900">Concilio 47 Expertos</h1>
            <p className="text-sm text-gray-500">
              Pilar 6 — Reviews IA de migraciones SQL
            </p>
          </div>
        </div>
        <button
          onClick={fetchData}
          className="flex items-center gap-2 px-3 py-2 bg-gray-100 hover:bg-gray-200 rounded text-sm text-gray-700"
        >
          <RefreshCw className="w-4 h-4" />
          Actualizar
        </button>
      </div>

      {/* Summary cards */}
      {s && (
        <div className="grid grid-cols-2 md:grid-cols-4 lg:grid-cols-7 gap-3">
          <SummaryCard label="Total reviews" value={s.total} />
          <SummaryCard label="Aprobadas" value={s.approved} color="text-green-600" />
          <SummaryCard label="Rechazadas" value={s.rejected} color="text-red-600" />
          <SummaryCard label="Condicionales" value={s.partial_conditional} color="text-yellow-600" />
          <SummaryCard label="En revision" value={s.reviewing} color="text-blue-600" />
          <SummaryCard label="En cola" value={s.queued} color="text-gray-500" />
          <SummaryCard
            label="Score medio"
            value={s.avg_score_global != null ? `${s.avg_score_global.toFixed(1)}` : '--'}
            color="text-purple-600"
          />
        </div>
      )}

      {/* Quorum + expertos */}
      <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
        <div className="bg-white rounded-lg shadow p-4">
          <div className="flex items-center gap-2 mb-3">
            <Users className="w-5 h-5 text-blue-500" />
            <h2 className="font-semibold text-gray-800">Expertos activos</h2>
          </div>
          <div className="flex items-baseline gap-2">
            <span className="text-4xl font-bold text-blue-600">
              {data?.total_experts_active ?? '--'}
            </span>
            <span className="text-gray-500">/ 47 objetivo</span>
          </div>
          <div className="mt-3">
            <QuorumBar
              done={data?.total_experts_active || 0}
              total={47}
              quorum={47}
            />
          </div>
        </div>

        <div className="bg-white rounded-lg shadow p-4">
          <div className="flex items-center gap-2 mb-3">
            <Shield className="w-5 h-5 text-green-500" />
            <h2 className="font-semibold text-gray-800">Configuracion quorum</h2>
          </div>
          <div className="flex items-baseline gap-2">
            <span className="text-4xl font-bold text-green-600">{quorum}</span>
            <span className="text-gray-500">/ {quorumTotal} (migraciones)</span>
          </div>
          <p className="text-xs text-gray-400 mt-2">
            Tipo de decision: migration — votos minimos para PASS/FAIL
          </p>
        </div>
      </div>

      {/* Scores por experto/dominio */}
      {data && data.expert_scores.length > 0 && (
        <div className="bg-white rounded-lg shadow p-4">
          <div className="flex items-center gap-2 mb-3">
            <BarChart2 className="w-5 h-5 text-purple-500" />
            <h2 className="font-semibold text-gray-800">
              Score promedio por dominio ({data.expert_scores.length} dominios)
            </h2>
          </div>
          <div className="overflow-x-auto">
            <table className="min-w-full text-xs">
              <thead>
                <tr className="text-left text-gray-500 border-b">
                  <th className="pb-2 pr-4">Dominio</th>
                  <th className="pb-2 pr-4 text-right">Score</th>
                  <th className="pb-2 pr-4 text-right">Aprobados</th>
                  <th className="pb-2 pr-4 text-right">Rechazados</th>
                  <th className="pb-2 pr-4 text-right">Concerns</th>
                  <th className="pb-2 pr-4 text-right">Pendientes</th>
                  <th className="pb-2">Progreso</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-gray-100">
                {data.expert_scores.map((es) => {
                  const completed = es.total_opinions - es.pending
                  const pct = progressPct(completed, es.total_opinions)
                  return (
                    <tr key={es.expert_domain} className="hover:bg-gray-50">
                      <td className="py-1.5 pr-4 font-mono text-gray-700">{es.expert_domain}</td>
                      <td className="py-1.5 pr-4 text-right font-medium text-purple-600">
                        {es.avg_score != null ? es.avg_score.toFixed(1) : '--'}
                      </td>
                      <td className="py-1.5 pr-4 text-right text-green-600">{es.approvals}</td>
                      <td className="py-1.5 pr-4 text-right text-red-600">{es.rejections}</td>
                      <td className="py-1.5 pr-4 text-right text-yellow-600">{es.concerns}</td>
                      <td className="py-1.5 pr-4 text-right text-gray-400">{es.pending}</td>
                      <td className="py-1.5 min-w-[80px]">
                        <div className="flex items-center gap-1">
                          <div className="flex-1 bg-gray-200 rounded-full h-1.5">
                            <div
                              className="h-1.5 rounded-full bg-purple-400"
                              style={{ width: `${pct}%` }}
                            />
                          </div>
                          <span className="text-gray-400 text-xs">{pct}%</span>
                        </div>
                      </td>
                    </tr>
                  )
                })}
              </tbody>
            </table>
          </div>
        </div>
      )}

      {/* Tabla de reviews recientes */}
      <div className="bg-white rounded-lg shadow p-4">
        <div className="flex items-center justify-between mb-3">
          <div className="flex items-center gap-2">
            <FileText className="w-5 h-5 text-blue-500" />
            <h2 className="font-semibold text-gray-800">
              Reviews recientes ({filteredReviews.length})
            </h2>
          </div>
          <div className="flex items-center gap-2">
            <input
              type="text"
              placeholder="Buscar version..."
              value={searchVersion}
              onChange={(e) => setSearchVersion(e.target.value)}
              className="border rounded px-2 py-1 text-xs w-32"
            />
            <select
              value={statusFilter}
              onChange={(e) => setStatusFilter(e.target.value)}
              className="border rounded px-2 py-1 text-xs"
            >
              <option value="all">Todos</option>
              <option value="queued">queued</option>
              <option value="reviewing">reviewing</option>
              <option value="approved">approved</option>
              <option value="rejected">rejected</option>
              <option value="partial">partial</option>
            </select>
          </div>
        </div>

        <div className="overflow-x-auto">
          <table className="min-w-full text-xs">
            <thead>
              <tr className="text-left text-gray-500 border-b">
                <th className="pb-2 pr-3">Version</th>
                <th className="pb-2 pr-3">Estado</th>
                <th className="pb-2 pr-3">Veredicto</th>
                <th className="pb-2 pr-3 text-right">Score</th>
                <th className="pb-2 pr-3">Quorum</th>
                <th className="pb-2 pr-3">Solicitada</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-gray-100">
              {filteredReviews.map((review) => (
                <>
                  <ReviewRow
                    key={review.id}
                    review={review}
                    quorum={quorum}
                    onExpand={handleExpand}
                    expanded={expandedVersion === review.migration_version}
                  />
                  {expandedVersion === review.migration_version && (
                    loadingDetail === review.migration_version ? (
                      <tr key={`${review.id}-loading`}>
                        <td colSpan={6} className="px-4 py-2 text-xs text-gray-400 bg-gray-50">
                          <Loader className="inline w-3 h-3 animate-spin mr-2" />
                          Cargando detalle...
                        </td>
                      </tr>
                    ) : detailMap[review.migration_version] ? (
                      <ReviewDetailPanel
                        key={`${review.id}-detail`}
                        detail={detailMap[review.migration_version]}
                      />
                    ) : null
                  )}
                </>
              ))}
              {filteredReviews.length === 0 && (
                <tr>
                  <td colSpan={6} className="px-3 py-4 text-center text-gray-400">
                    No hay reviews que coincidan con los filtros
                  </td>
                </tr>
              )}
            </tbody>
          </table>
        </div>
      </div>

      {/* Footer */}
      <div className="text-xs text-gray-400 text-right">
        Pilar 6 Concilio 47 Expertos -- PaverOS V721 2026-06-04
        {s?.last_completed_at && (
          <span className="ml-2">
            Ultima completada: {formatDate(s.last_completed_at)}
          </span>
        )}
      </div>
    </div>
  )
}
