/**
 * AuditDashboard - PaverBD (Poblacion)
 * Panel de 7 normas: IATF, ISO9001, ISO27001, ISO45001, ISO14001, RGPD, RoHS/REACH.
 * Muestra conformidad %, estado PASS/FAIL, conteo NC y enlace al informe completo.
 */
import { useQuery } from '@tanstack/react-query'
import { axiosInstance as api } from '../services/api/core'
import { useNavigate } from 'react-router-dom'
import {
  Award, CheckCircle2, XCircle, AlertTriangle,
  Shield, ShieldAlert, Leaf, Lock, Factory, Globe, Beaker,
  FileCheck, ExternalLink,
} from 'lucide-react'
import clsx from 'clsx'

// ── Types ────────────────────────────────────────────────────────────────────

interface NormSummary {
  norm_code: string
  norm_name: string
  conformance_pct: number
  status: 'PASS' | 'FAIL' | 'PARTIAL' | string
  nc_count: number
  open_nc_count?: number
  certification_date?: string
  last_audit_date?: string
}

interface AuditSummaryResponse {
  overall_conformance_pct: number
  certification_date?: string
  norms: NormSummary[]
  total_nc: number
  open_nc: number
}

// ── Config for the 7 target norms ────────────────────────────────────────────

interface NormConfig {
  code: string
  name: string
  icon: React.ElementType
  color: string
  bgColor: string
  borderColor: string
}

const NORM_CONFIGS: NormConfig[] = [
  { code: 'IATF-16949', name: 'IATF 16949',  icon: Factory,    color: 'text-blue-700',    bgColor: 'bg-blue-50',    borderColor: 'border-blue-200' },
  { code: 'ISO-9001',   name: 'ISO 9001',     icon: Award,      color: 'text-indigo-700',  bgColor: 'bg-indigo-50',  borderColor: 'border-indigo-200' },
  { code: 'ISO-27001',  name: 'ISO 27001',    icon: Lock,       color: 'text-purple-700',  bgColor: 'bg-purple-50',  borderColor: 'border-purple-200' },
  { code: 'ISO-45001',  name: 'ISO 45001',    icon: ShieldAlert,color: 'text-orange-700',  bgColor: 'bg-orange-50',  borderColor: 'border-orange-200' },
  { code: 'ISO-14001',  name: 'ISO 14001',    icon: Leaf,       color: 'text-emerald-700', bgColor: 'bg-emerald-50', borderColor: 'border-emerald-200' },
  { code: 'RGPD',       name: 'RGPD',         icon: Globe,      color: 'text-cyan-700',    bgColor: 'bg-cyan-50',    borderColor: 'border-cyan-200' },
  { code: 'RoHS',       name: 'RoHS / REACH', icon: Beaker,     color: 'text-teal-700',    bgColor: 'bg-teal-50',    borderColor: 'border-teal-200' },
]

// ── Helpers ───────────────────────────────────────────────────────────────────

function statusVariant(status: string, pct: number) {
  const s = status?.toUpperCase()
  if (s === 'PASS') return 'pass'
  if (s === 'FAIL') return 'fail'
  if (pct >= 90) return 'pass'
  if (pct >= 70) return 'partial'
  return 'fail'
}

const VARIANT_STYLES = {
  pass:    { badge: 'bg-green-100 text-green-800 border border-green-200',  bar: 'bg-green-500',  icon: CheckCircle2, iconCls: 'text-green-600' },
  partial: { badge: 'bg-yellow-100 text-yellow-800 border border-yellow-200', bar: 'bg-yellow-400', icon: AlertTriangle, iconCls: 'text-yellow-500' },
  fail:    { badge: 'bg-red-100 text-red-800 border border-red-200',        bar: 'bg-red-500',    icon: XCircle,      iconCls: 'text-red-500' },
}

// ── Sub-components ────────────────────────────────────────────────────────────

function NormCard({ cfg, data, onReport }: { cfg: NormConfig; data?: NormSummary; onReport: () => void }) {
  const pct = data?.conformance_pct ?? 0
  const variant = statusVariant(data?.status ?? '', pct)
  const styles = VARIANT_STYLES[variant]
  const StatusIcon = styles.icon
  const NormIcon = cfg.icon

  return (
    <div className={clsx(
      'rounded-xl border p-4 flex flex-col gap-3 bg-white dark:bg-gray-800',
      cfg.borderColor,
    )}>
      {/* Header */}
      <div className="flex items-start justify-between gap-2">
        <div className="flex items-center gap-2">
          <div className={clsx('w-8 h-8 rounded-lg flex items-center justify-center', cfg.bgColor)}>
            <NormIcon size={16} className={cfg.color} />
          </div>
          <div>
            <p className="text-sm font-bold text-gray-800 dark:text-gray-100">{cfg.name}</p>
            <p className="text-[11px] text-gray-400">{data?.norm_name ?? cfg.code}</p>
          </div>
        </div>
        <span className={clsx('inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-xs font-semibold shrink-0', styles.badge)}>
          <StatusIcon size={11} />
          {variant.toUpperCase()}
        </span>
      </div>

      {/* Conformance % */}
      <div>
        <div className="flex items-center justify-between mb-1">
          <span className="text-xs text-gray-500 dark:text-gray-400">Conformidad</span>
          <span className={clsx('text-sm font-bold tabular-nums', styles.iconCls)}>{pct.toFixed(1)} %</span>
        </div>
        <div className="h-2 rounded-full bg-gray-100 dark:bg-gray-700 overflow-hidden">
          <div
            className={clsx('h-full rounded-full transition-all duration-500', styles.bar)}
            style={{ width: `${Math.min(100, pct)}%` }}
          />
        </div>
      </div>

      {/* NC count + link */}
      <div className="flex items-center justify-between">
        <span className="text-xs text-gray-500 dark:text-gray-400">
          NCs: <span className="font-semibold text-gray-700 dark:text-gray-200">{data?.nc_count ?? 0}</span>
          {data?.open_nc_count != null && (
            <span className="ml-1 text-orange-600">({data.open_nc_count} abiertas)</span>
          )}
        </span>
        <button
          onClick={onReport}
          className="inline-flex items-center gap-1 text-xs text-[#c8a96e] hover:text-[#b8954f] font-medium transition-colors"
        >
          <ExternalLink size={11} />
          Informe
        </button>
      </div>
    </div>
  )
}

function GaugeWidget({ pct }: { pct: number }) {
  // Simple circular SVG gauge
  const r = 44
  const cx = 56
  const cy = 56
  const circ = 2 * Math.PI * r
  const dashOffset = circ * (1 - Math.min(1, pct / 100))
  const color = pct >= 90 ? '#22c55e' : pct >= 70 ? '#f59e0b' : '#ef4444'

  return (
    <div className="flex flex-col items-center gap-1">
      <svg width={112} height={112} viewBox="0 0 112 112">
        <circle cx={cx} cy={cy} r={r} fill="none" stroke="#e5e7eb" strokeWidth={10} />
        <circle
          cx={cx} cy={cy} r={r}
          fill="none"
          stroke={color}
          strokeWidth={10}
          strokeDasharray={circ}
          strokeDashoffset={dashOffset}
          strokeLinecap="round"
          transform={`rotate(-90 ${cx} ${cy})`}
          style={{ transition: 'stroke-dashoffset 0.8s ease' }}
        />
        <text x={cx} y={cy + 6} textAnchor="middle" className="fill-gray-800 dark:fill-gray-100" fontSize={18} fontWeight="bold">
          {pct.toFixed(0)}%
        </text>
      </svg>
      <span className="text-xs text-gray-500 dark:text-gray-400 font-medium">Conformidad global</span>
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

// ── Mock fallback (when API returns no norms data yet) ────────────────────────

function buildFallback(): AuditSummaryResponse {
  const norms: NormSummary[] = NORM_CONFIGS.map(cfg => ({
    norm_code: cfg.code,
    norm_name: cfg.name,
    conformance_pct: 0,
    status: 'FAIL',
    nc_count: 0,
    open_nc_count: 0,
  }))
  return { overall_conformance_pct: 0, norms, total_nc: 0, open_nc: 0 }
}

// ── Main ──────────────────────────────────────────────────────────────────────

export default function AuditDashboard() {
  const navigate = useNavigate()

  const { data: rawData, isLoading, isError } = useQuery<AuditSummaryResponse>({
    queryKey: ['audit-summary'],
    queryFn: async () => {
      try {
        const r = await api.get('/audits/summary')
        return r.data?.data ?? r.data
      } catch {
        return buildFallback()
      }
    },
  })

  const summary: AuditSummaryResponse = rawData ?? buildFallback()

  // Map norms by code for quick lookup
  const normMap = new Map<string, NormSummary>(
    (summary.norms ?? []).map(n => [n.norm_code, n])
  )

  if (isLoading) return <Spinner />

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex items-center gap-3">
        <Shield className="text-[#c8a96e]" size={26} />
        <div>
          <h1 className="text-xl font-bold text-gray-800 dark:text-gray-100">Panel de Auditoria</h1>
          <p className="text-xs text-gray-500 dark:text-gray-400 mt-0.5">
            7 normas · Estado de certificacion
          </p>
        </div>
      </div>

      {isError && (
        <div className="bg-yellow-50 border border-yellow-200 rounded-xl px-4 py-3 text-yellow-700 text-sm">
          No se pudo conectar con el endpoint /audits/summary. Mostrando datos locales.
        </div>
      )}

      {/* Summary bar */}
      <div className="grid grid-cols-2 sm:grid-cols-4 gap-4">
        <div className="bg-white dark:bg-gray-800 rounded-xl border border-gray-200 dark:border-gray-700 p-4 flex flex-col items-center justify-center">
          <GaugeWidget pct={summary.overall_conformance_pct} />
        </div>
        <div className="bg-white dark:bg-gray-800 rounded-xl border border-gray-200 dark:border-gray-700 p-4">
          <p className="text-xs text-gray-500 dark:text-gray-400 uppercase tracking-wide mb-1">Total NCs</p>
          <p className="text-3xl font-bold text-gray-800 dark:text-gray-100 tabular-nums">{summary.total_nc}</p>
        </div>
        <div className="bg-white dark:bg-gray-800 rounded-xl border border-gray-200 dark:border-gray-700 p-4">
          <p className="text-xs text-gray-500 dark:text-gray-400 uppercase tracking-wide mb-1">NCs Abiertas</p>
          <p className={clsx('text-3xl font-bold tabular-nums', summary.open_nc > 0 ? 'text-red-600' : 'text-green-600')}>
            {summary.open_nc}
          </p>
        </div>
        <div className="bg-white dark:bg-gray-800 rounded-xl border border-gray-200 dark:border-gray-700 p-4">
          <p className="text-xs text-gray-500 dark:text-gray-400 uppercase tracking-wide mb-1">Fecha certificacion</p>
          <p className="text-base font-semibold text-gray-800 dark:text-gray-100">
            {summary.certification_date?.slice(0, 10) ?? '—'}
          </p>
          <button
            onClick={() => navigate('/poblacion/certification')}
            className="mt-2 inline-flex items-center gap-1 text-xs text-[#c8a96e] hover:text-[#b8954f] font-medium"
          >
            <FileCheck size={12} />
            Ver informe completo
          </button>
        </div>
      </div>

      {/* 7 norm cards */}
      <div>
        <h2 className="text-sm font-semibold text-gray-600 dark:text-gray-300 uppercase tracking-wide mb-3">
          Estado por norma
        </h2>
        <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4">
          {NORM_CONFIGS.map(cfg => (
            <NormCard
              key={cfg.code}
              cfg={cfg}
              data={normMap.get(cfg.code)}
              onReport={() => navigate(`/poblacion/nc-register?norm=${cfg.code}`)}
            />
          ))}
        </div>
      </div>
    </div>
  )
}
