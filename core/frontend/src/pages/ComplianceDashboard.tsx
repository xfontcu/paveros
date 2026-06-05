/**
 * ComplianceDashboard — PaverBD (M143)
 * Panel de Cumplimiento Normativo: 26 normas agrupadas, % global, detalle por norma.
 *
 * PGO: Obsesión por cumplimiento normativo total — 0 gaps.
 */
import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useQuery } from '@tanstack/react-query'
import { complianceApi } from '../services/api'
import type { ComplianceStandard, ComplianceClause, ComplianceSummary, TisaxControl } from '../services/types'
import {
  Shield, ShieldCheck, ShieldAlert, ShieldX, Leaf, Factory, Lock,
  ChevronDown, ChevronRight, CheckCircle, AlertTriangle, XCircle, Info,
  BarChart3, FileCheck, Zap, Globe, Beaker, Gauge, Award,
} from 'lucide-react'
import type { LucideIcon } from 'lucide-react'
import { PageHeader } from '../components/ui/PageHeader'

// ── Standard grouping config ────────────────────────────────────────────────

interface StandardGroupConfig {
  title: string
  titleEs: string
  icon: LucideIcon
  color: string
  bgColor: string
  borderColor: string
  codes: string[]
}

const STANDARD_GROUPS: StandardGroupConfig[] = [
  {
    title: 'Information Security',
    titleEs: 'Seguridad Información',
    icon: Lock,
    color: 'text-indigo-700',
    bgColor: 'bg-indigo-50',
    borderColor: 'border-indigo-200',
    codes: ['TISAX-L4', 'TISAX-L2', 'ISO-27001', 'RGPD'],
  },
  {
    title: 'Quality',
    titleEs: 'Calidad',
    icon: Award,
    color: 'text-blue-700',
    bgColor: 'bg-blue-50',
    borderColor: 'border-blue-200',
    codes: ['ISO-9001', 'IATF-16949', 'VDA-6.3', 'VDA-6.5', 'ISO-10012', 'ISO-17025', 'ISO-25010'],
  },
  {
    title: 'Environment / ESG',
    titleEs: 'Medio Ambiente / ESG',
    icon: Leaf,
    color: 'text-emerald-700',
    bgColor: 'bg-emerald-50',
    borderColor: 'border-emerald-200',
    codes: ['ISO-14001', 'ISO-14067', 'ISO-50001', 'REACH', 'RoHS', 'GRI', 'GADSL', 'IMDS'],
  },
  {
    title: 'Occupational Safety',
    titleEs: 'Seguridad Laboral',
    icon: ShieldAlert,
    color: 'text-orange-700',
    bgColor: 'bg-orange-50',
    borderColor: 'border-orange-200',
    codes: ['ISO-45001'],
  },
  {
    title: 'Management',
    titleEs: 'Gestión',
    icon: BarChart3,
    color: 'text-purple-700',
    bgColor: 'bg-purple-50',
    borderColor: 'border-purple-200',
    codes: ['ISO-22301', 'ISO-55001', 'ISO-19011', 'ISO-30401', 'ISO-30186', 'IND-5.0'],
  },
]

function getStandardIcon(code: string): LucideIcon {
  if (code.startsWith('TISAX')) return Lock
  if (code === 'ISO-27001' || code === 'RGPD') return Lock
  if (code === 'ISO-9001' || code === 'IATF-16949') return Award
  if (code.startsWith('VDA')) return FileCheck
  if (code === 'ISO-10012' || code === 'ISO-17025') return Beaker
  if (code === 'ISO-14001' || code === 'ISO-14067') return Leaf
  if (code === 'ISO-50001') return Zap
  if (code === 'REACH' || code === 'RoHS' || code === 'GADSL' || code === 'IMDS') return Globe
  if (code === 'GRI') return Leaf
  if (code === 'ISO-45001') return ShieldAlert
  if (code === 'ISO-22301') return Shield
  if (code === 'ISO-55001') return Factory
  if (code === 'ISO-19011') return FileCheck
  return Gauge
}

// ── Main Component ──────────────────────────────────────────────────────────

export default function ComplianceDashboard() {
  const { t } = useTranslation()
  const [selectedStandard, setSelectedStandard] = useState<string | null>(null)
  const [expandedGroup, setExpandedGroup] = useState<number | null>(0)

  const { data, isLoading } = useQuery({
    queryKey: ['compliance-dashboard'],
    queryFn: complianceApi.dashboard,
  })

  const standards: ComplianceStandard[] = data?.standards || []
  const summary: ComplianceSummary = data?.summary || {
    total_standards: 0, global_pct: 0, total_clausulas: 0,
    total_conformes: 0, cumple: 0, parcial: 0, no_cumple: 0,
  }

  const standardsByCode = Object.fromEntries(standards.map(s => [s.standard_code, s]))

  if (isLoading) return <LoadingSkeleton />

  return (
    <div className="space-y-6">
      {/* Header */}
      <PageHeader
        title={t('compliance.title')}
        subtitle={`${summary.total_standards} normas | ${summary.total_clausulas} cláusulas | ${summary.total_conformes} conformes`}
      />

      {/* Global Score Card */}
      <GlobalScoreCard summary={summary} />

      {/* Two-column layout: groups + detail */}
      <div className="grid grid-cols-1 xl:grid-cols-3 gap-6">
        {/* Left: Standard groups */}
        <div className="xl:col-span-2 space-y-4">
          {STANDARD_GROUPS.map((group, gi) => (
            <StandardGroup
              key={gi}
              group={group}
              standards={group.codes.map(c => standardsByCode[c]).filter(Boolean)}
              isExpanded={expandedGroup === gi}
              onToggle={() => setExpandedGroup(expandedGroup === gi ? null : gi)}
              selectedStandard={selectedStandard}
              onSelectStandard={setSelectedStandard}
            />
          ))}
        </div>

        {/* Right: Detail panel */}
        <div className="xl:col-span-1">
          {selectedStandard ? (
            <StandardDetailPanel code={selectedStandard} onClose={() => setSelectedStandard(null)} t={t} />
          ) : (
            <div className="bg-white rounded-xl border border-gray-200 p-8 text-center">
              <Info size={40} className="mx-auto text-gray-300 mb-3" />
              <p className="text-sm text-gray-500 dark:text-gray-400">
                {t('complianceDashboard.selectNormToSee')}
              </p>
            </div>
          )}
        </div>
      </div>
    </div>
  )
}

// ── Global Score Card ───────────────────────────────────────────────────────

function GlobalScoreCard({ summary }: { summary: ComplianceSummary }) {
  const { t } = useTranslation()
  const pct = summary.global_pct
  const color = pct >= 90 ? 'text-green-600' : pct >= 70 ? 'text-amber-600' : 'text-red-600'
  const bgColor = pct >= 90 ? 'bg-green-50' : pct >= 70 ? 'bg-amber-50' : 'bg-red-50'
  const barColor = pct >= 90 ? 'bg-green-500' : pct >= 70 ? 'bg-amber-500' : 'bg-red-500'
  const ringColor = pct >= 90 ? 'from-green-500 to-emerald-400' : pct >= 70 ? 'from-amber-500 to-yellow-400' : 'from-red-500 to-rose-400'

  return (
    <div className={`${bgColor} rounded-2xl border border-gray-200 p-6`}>
      <div className="flex flex-col md:flex-row items-center gap-6">
        {/* Circular score */}
        <div className="relative flex-shrink-0">
          <svg className="w-32 h-32 -rotate-90" viewBox="0 0 120 120">
            <circle cx="60" cy="60" r="52" fill="none" stroke="#e5e7eb" strokeWidth="10" />
            <circle
              cx="60" cy="60" r="52" fill="none"
              className={`${barColor.replace('bg-', 'stroke-')}`}
              strokeWidth="10"
              strokeLinecap="round"
              strokeDasharray={`${(pct / 100) * 327} 327`}
            />
          </svg>
          <div className="absolute inset-0 flex flex-col items-center justify-center">
            <span className={`text-3xl font-black ${color}`}>{pct}%</span>
            <span className="text-[10px] uppercase text-gray-600 dark:text-gray-300 font-semibold tracking-wider">{t('complianceDashboard.globalLabel')}</span>
          </div>
        </div>

        {/* Stats grid */}
        <div className="flex-1 grid grid-cols-2 md:grid-cols-4 gap-4">
          <StatCard
            icon={ShieldCheck}
            label={t('complianceDashboard.compliant')}
            value={summary.cumple}
            color="text-green-600"
            bg="bg-green-100"
          />
          <StatCard
            icon={AlertTriangle}
            label={t('complianceDashboard.partial')}
            value={summary.parcial}
            color="text-amber-600"
            bg="bg-amber-100"
          />
          <StatCard
            icon={XCircle}
            label={t('complianceDashboard.nonCompliant')}
            value={summary.no_cumple}
            color="text-red-600"
            bg="bg-red-100"
          />
          <StatCard
            icon={BarChart3}
            label={t('complianceDashboard.totalNormas')}
            value={summary.total_standards}
            color="text-blue-600"
            bg="bg-blue-100"
          />
        </div>

        {/* Progress bar */}
        <div className="flex-shrink-0 w-full md:w-48">
          <div className="text-xs text-gray-600 dark:text-gray-300 mb-1 text-center">{t('complianceDashboard.globalProgress')}</div>
          <div className="h-3 bg-white/50 rounded-full overflow-hidden">
            <div
              className={`h-full rounded-full bg-gradient-to-r ${ringColor} transition-all duration-1000`}
              style={{ width: `${pct}%` }}
            />
          </div>
          <div className="flex justify-between text-[10px] text-gray-600 dark:text-gray-300 mt-0.5">
            <span>{summary.total_conformes} {t('complianceDashboard.compliant')}</span>
            <span>{summary.total_clausulas} {t('complianceDashboard.total')}</span>
          </div>
        </div>
      </div>
    </div>
  )
}

function StatCard({ icon: Icon, label, value, color, bg }: {
  icon: LucideIcon; label: string; value: number; color: string; bg: string
}) {
  return (
    <div className="bg-white rounded-xl p-4 text-center shadow-sm">
      <div className={`inline-flex p-2 ${bg} rounded-lg mb-2`}>
        <Icon size={18} className={color} />
      </div>
      <div className={`text-2xl font-black ${color}`}>{value}</div>
      <div className="text-[10px] uppercase text-gray-600 dark:text-gray-300 font-semibold tracking-wider">{label}</div>
    </div>
  )
}

// ── Standard Group ──────────────────────────────────────────────────────────

function StandardGroup({ group, standards, isExpanded, onToggle, selectedStandard, onSelectStandard }: {
  group: StandardGroupConfig
  standards: ComplianceStandard[]
  isExpanded: boolean
  onToggle: () => void
  selectedStandard: string | null
  onSelectStandard: (code: string) => void
}) {
  const groupPct = standards.length > 0
    ? Math.round(standards.reduce((sum, s) => sum + (s.compliance_pct || 0), 0) / standards.length)
    : 0
  const allCumple = standards.every(s => s.compliance_status === 'cumple')

  return (
    <div className={`rounded-xl border ${group.borderColor} overflow-hidden`}>
      {/* Group header */}
      <button
        onClick={onToggle}
        className={`w-full flex items-center justify-between px-5 py-4 ${group.bgColor} hover:brightness-95 transition-all`}
      >
        <div className="flex items-center gap-3">
          <group.icon size={22} className={group.color} />
          <div className="text-left">
            <h3 className={`font-bold ${group.color}`}>{group.titleEs}</h3>
            <p className="text-xs text-gray-600 dark:text-gray-300">{standards.length} normas</p>
          </div>
        </div>
        <div className="flex items-center gap-3">
          {allCumple ? (
            <span className="flex items-center gap-1 px-2.5 py-1 bg-green-100 text-green-700 rounded-full text-xs font-semibold">
              <CheckCircle size={12} /> 100%
            </span>
          ) : (
            <span className={`px-2.5 py-1 rounded-full text-xs font-bold ${
              groupPct >= 90 ? 'bg-green-100 text-green-700' :
              groupPct >= 70 ? 'bg-amber-100 text-amber-700' :
              'bg-red-100 text-red-700'
            }`}>{groupPct}%</span>
          )}
          {isExpanded ? <ChevronDown size={18} className="text-gray-500 dark:text-gray-400" /> : <ChevronRight size={18} className="text-gray-500 dark:text-gray-400" />}
        </div>
      </button>

      {/* Expanded standards */}
      {isExpanded && (
        <div className="bg-white divide-y divide-gray-100">
          {standards.map(s => (
            <StandardRow
              key={s.standard_code}
              standard={s}
              isSelected={selectedStandard === s.standard_code}
              onSelect={() => onSelectStandard(s.standard_code)}
            />
          ))}
        </div>
      )}
    </div>
  )
}

// ── Standard Row ────────────────────────────────────────────────────────────

function StandardRow({ standard: s, isSelected, onSelect }: {
  standard: ComplianceStandard; isSelected: boolean; onSelect: () => void
}) {
  const Icon = getStandardIcon(s.standard_code)
  const pct = s.compliance_pct
  const status = s.compliance_status

  return (
    <button
      onClick={onSelect}
      className={`w-full flex items-center gap-4 px-5 py-3.5 text-left transition-all hover:bg-gray-50 ${
        isSelected ? 'bg-blue-50 ring-1 ring-inset ring-blue-200' : ''
      }`}
    >
      {/* Icon */}
      <div className={`flex-shrink-0 p-2 rounded-lg ${
        status === 'cumple' ? 'bg-green-100' :
        status === 'parcial' ? 'bg-amber-100' :
        'bg-red-100'
      }`}>
        <Icon size={18} className={
          status === 'cumple' ? 'text-green-600' :
          status === 'parcial' ? 'text-amber-600' :
          'text-red-600'
        } />
      </div>

      {/* Name + version */}
      <div className="flex-1 min-w-0">
        <div className="flex items-center gap-2">
          <span className="font-semibold text-sm text-gray-800 truncate">
            {s.standard_code.replace('-', ' ')}
          </span>
          <span className="text-[10px] px-1.5 py-0.5 bg-gray-100 text-gray-600 dark:text-gray-300 rounded font-mono">
            v{s.version}
          </span>
        </div>
        <div className="text-xs text-gray-600 dark:text-gray-300 truncate">{s.standard_name}</div>
      </div>

      {/* Compliance bar */}
      <div className="flex-shrink-0 w-28">
        <div className="flex items-center justify-between mb-1">
          <span className={`text-xs font-bold ${
            pct === 100 ? 'text-green-600' :
            pct >= 90 ? 'text-green-600' :
            pct >= 70 ? 'text-amber-600' :
            'text-red-600'
          }`}>{pct}%</span>
          <span className="text-[10px] text-gray-500 dark:text-gray-400">{s.conformes}/{s.total_clausulas}</span>
        </div>
        <div className="h-2 bg-gray-100 rounded-full overflow-hidden">
          <div
            className={`h-full rounded-full transition-all duration-500 ${
              pct === 100 ? 'bg-green-500' :
              pct >= 90 ? 'bg-green-400' :
              pct >= 70 ? 'bg-amber-400' :
              'bg-red-400'
            }`}
            style={{ width: `${pct}%` }}
          />
        </div>
      </div>

      {/* Status badge */}
      <div className="flex-shrink-0">
        {status === 'cumple' && (
          <span className="flex items-center gap-1 px-2 py-1 bg-green-100 text-green-700 rounded-full text-xs font-semibold">
            <CheckCircle size={12} /> Cumple
          </span>
        )}
        {status === 'parcial' && (
          <span className="flex items-center gap-1 px-2 py-1 bg-amber-100 text-amber-700 rounded-full text-xs font-semibold">
            <AlertTriangle size={12} /> Parcial
          </span>
        )}
        {status === 'no_cumple' && (
          <span className="flex items-center gap-1 px-2 py-1 bg-red-100 text-red-700 rounded-full text-xs font-semibold">
            <XCircle size={12} /> No Cumple
          </span>
        )}
      </div>
    </button>
  )
}

// ── Standard Detail Panel ───────────────────────────────────────────────────

function StandardDetailPanel({ code, onClose, t }: { code: string; onClose: () => void; t: (key: string) => string }) {
  const { data, isLoading } = useQuery({
    queryKey: ['compliance-standard', code],
    queryFn: () => complianceApi.standardDetail(code),
    enabled: !!code,
  })

  const standard = data?.standard as ComplianceStandard | undefined
  const clauses: ComplianceClause[] = data?.clauses || []
  const tisaxControls: TisaxControl[] = data?.tisax_controls || []

  if (isLoading) return (
    <div className="bg-white rounded-xl border border-gray-200 p-6 animate-pulse">
      <div className="h-5 bg-gray-200 rounded w-2/3 mb-3" />
      <div className="h-3 bg-gray-100 rounded w-1/2 mb-6" />
      {[1, 2, 3].map(i => <div key={i} className="h-12 bg-gray-50 rounded mb-2" />)}
    </div>
  )

  if (!standard) return null

  const pct = standard.compliance_pct

  return (
    <div className="bg-white rounded-xl border border-gray-200 overflow-hidden sticky top-4">
      {/* Header */}
      <div className={`px-5 py-4 border-b ${
        pct === 100 ? 'bg-green-50 border-green-200' :
        pct >= 90 ? 'bg-green-50 border-green-200' :
        pct >= 70 ? 'bg-amber-50 border-amber-200' :
        'bg-red-50 border-red-200'
      }`}>
        <div className="flex items-center justify-between mb-2">
          <h3 className="font-bold text-gray-800">
            {standard.standard_code.replace('-', ' ')}
            <span className="ml-2 text-xs font-mono text-gray-600 dark:text-gray-300">v{standard.version}</span>
          </h3>
          <button onClick={onClose} className="text-gray-500 dark:text-gray-400 hover:text-gray-600">
            <ShieldX size={18} />
          </button>
        </div>
        <p className="text-xs text-gray-600 mb-3">{standard.standard_name}</p>

        {/* Score */}
        <div className="flex items-center gap-3">
          <div className={`text-2xl font-black ${
            pct === 100 ? 'text-green-600' :
            pct >= 90 ? 'text-green-600' :
            pct >= 70 ? 'text-amber-600' :
            'text-red-600'
          }`}>{pct}%</div>
          <div className="flex-1">
            <div className="h-2.5 bg-white/50 rounded-full overflow-hidden">
              <div
                className={`h-full rounded-full ${
                  pct === 100 ? 'bg-green-500' :
                  pct >= 90 ? 'bg-green-400' :
                  pct >= 70 ? 'bg-amber-400' :
                  'bg-red-400'
                }`}
                style={{ width: `${pct}%` }}
              />
            </div>
            <div className="flex justify-between text-[10px] text-gray-600 dark:text-gray-300 mt-0.5">
              <span>{standard.conformes} {t('complianceDashboard.compliant')}</span>
              <span>{standard.parciales || 0} {t('complianceDashboard.partial')}</span>
              <span>{standard.no_conformes} {t('complianceDashboard.nonCompliant')}</span>
            </div>
          </div>
        </div>

        {/* Metadata */}
        <div className="grid grid-cols-2 gap-2 mt-3 text-[11px] text-gray-600">
          <div><span className="text-gray-500 dark:text-gray-400">{t('complianceDashboard.issuer')}:</span> {standard.issuing_body}</div>
          <div><span className="text-gray-500 dark:text-gray-400">{t('complianceDashboard.frequency')}:</span> {standard.audit_frequency_months}m</div>
          {standard.certification_body && (
            <div className="col-span-2"><span className="text-gray-500 dark:text-gray-400">{t('complianceDashboard.certificationBody')}:</span> {standard.certification_body}</div>
          )}
        </div>
      </div>

      {/* Clauses list */}
      <div className="max-h-[60vh] overflow-y-auto">
        <div className="px-4 py-2 bg-gray-50 border-b sticky top-0 z-10">
          <span className="text-xs font-semibold text-gray-600 uppercase tracking-wider">
            {t('complianceDashboard.clauses')} ({clauses.length})
          </span>
        </div>
        {clauses.map(c => (
          <div key={c.id} className="px-4 py-3 border-b border-gray-50 hover:bg-gray-50">
            <div className="flex items-start gap-2">
              {c.compliance_level === 'conforme' ? (
                <CheckCircle size={14} className="text-green-500 mt-0.5 flex-shrink-0" />
              ) : c.compliance_level === 'no_conforme' ? (
                <XCircle size={14} className="text-red-500 mt-0.5 flex-shrink-0" />
              ) : (
                <AlertTriangle size={14} className="text-amber-500 mt-0.5 flex-shrink-0" />
              )}
              <div className="flex-1 min-w-0">
                <div className="flex items-center gap-2">
                  <span className="text-xs font-mono font-bold text-gray-700">{c.clause_number}</span>
                  <span className="text-xs text-gray-800">{c.clause_title}</span>
                </div>
                <div className="text-[10px] text-gray-600 dark:text-gray-300 mt-0.5">{c.evidence_description}</div>
                <div className="text-[10px] text-gray-500 dark:text-gray-400 mt-0.5">
                  {c.responsible_role} {c.last_review_date ? `| ${c.last_review_date}` : ''}
                </div>
              </div>
            </div>
          </div>
        ))}
      </div>

      {/* TISAX controls if applicable */}
      {tisaxControls.length > 0 && (
        <>
          <div className="px-4 py-2 bg-indigo-50 border-t border-b sticky top-0 z-10">
            <span className="text-xs font-semibold text-indigo-700 uppercase tracking-wider">
              Controles TISAX ISA ({tisaxControls.length})
            </span>
          </div>
          <div className="max-h-[40vh] overflow-y-auto">
            {tisaxControls.map(tc => (
              <div key={tc.control_id} className="px-4 py-2.5 border-b border-gray-50 hover:bg-gray-50">
                <div className="flex items-center gap-2 mb-1">
                  <span className="text-[10px] font-mono font-bold text-indigo-600">{tc.control_id}</span>
                  <span className={`px-1.5 py-0.5 rounded text-[9px] font-semibold ${
                    tc.implementation_status === 'implemented' ? 'bg-green-100 text-green-700' :
                    tc.implementation_status === 'in_progress' ? 'bg-amber-100 text-amber-700' :
                    'bg-gray-100 text-gray-600'
                  }`}>
                    {tc.implementation_status === 'implemented' ? t('complianceDashboard.ok') :
                     tc.implementation_status === 'in_progress' ? t('complianceDashboard.wip') : tc.implementation_status}
                  </span>
                  <div className="flex gap-0.5 ml-auto">
                    {Array.from({ length: 3 }, (_, i) => (
                      <div key={i} className={`w-2.5 h-2.5 rounded-full ${
                        i < tc.maturity_current ? 'bg-indigo-500' : 'bg-gray-200'
                      }`} />
                    ))}
                  </div>
                </div>
                <p className="text-[11px] text-gray-700">{tc.requirement}</p>
                <p className="text-[10px] text-gray-500 dark:text-gray-400">{tc.chapter} | {tc.responsible_role}</p>
              </div>
            ))}
          </div>
        </>
      )}
    </div>
  )
}

// ── Loading Skeleton ────────────────────────────────────────────────────────

function LoadingSkeleton() {
  return (
    <div className="space-y-6">
      <div className="flex items-center gap-3">
        <div className="w-12 h-12 bg-gray-200 rounded-xl animate-pulse" />
        <div>
          <div className="h-6 bg-gray-200 rounded w-64 mb-2 animate-pulse" />
          <div className="h-3 bg-gray-100 rounded w-48 animate-pulse" />
        </div>
      </div>
      <div className="bg-gray-100 rounded-2xl h-40 animate-pulse" />
      <div className="grid grid-cols-1 xl:grid-cols-3 gap-6">
        <div className="xl:col-span-2 space-y-4">
          {[1, 2, 3, 4, 5].map(i => (
            <div key={i} className="bg-gray-100 rounded-xl h-16 animate-pulse" />
          ))}
        </div>
        <div className="bg-gray-100 rounded-xl h-96 animate-pulse" />
      </div>
    </div>
  )
}
