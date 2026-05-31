/**
 * AuditPortal — PaverBD
 * Portal de Auditorías: 4 tabs (Mis Auditorías, Calendario, Hallazgos, Auditores).
 * Auditores internos y externos pueden ver sus Auditorías asignadas,
 * consultar hallazgos, ver calendario y gestionar el registro de auditores.
 */
import { useState, useEffect } from 'react'
import { useTranslation } from 'react-i18next'
import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query'
import { auditPortalApi, complianceApi, staffManagementApi } from '../services/api'
import { useAuth } from '../contexts/AuthContext'
import { safeCast } from '../utils/typeAdapters'
import EntityLink from '../components/ui/EntityLink'
import { GoToMaster, AddNewButton } from '../components/ui/DropdownActions'

// ---------- Interfaces ----------

/** Auditoría base - campos comunes en listados y detalle */
interface AuditRow {
  id: string
  audit_number: string
  standard_code: string
  audit_scope: string
  audit_type: string
  planned_date: string
  actual_date: string | null
  status: string
  overall_result: string | null
  overall_score: number | null
  total_findings: number
  major_findings: number
  duration_days: number | null
  departments_audited: string | null
  my_role?: string
}

/** Miembro del equipo auditor */
interface AuditTeamMember {
  staff_id: string | null
  external_name: string | null
  role: string
}

/** Desglose de hallazgos por tipo/estado */
interface FindingBreakdown {
  finding_type: string
  status: string
  cnt: number
}

/** Hallazgo individual */
interface FindingRow {
  id: string
  finding_number: number
  finding_type: string
  status: string
  description: string
  clause_reference: string | null
  process_area: string | null
  evidence: string | null
  root_cause: string | null
  corrective_action: string | null
  preventive_action: string | null
  deadline: string | null
  ncr_id: string | null
}

/** Auditor registrado */
interface AuditorRow {
  id: string
  auditor_type: string
  staff_id: string | null
  external_name: string | null
  external_company: string | null
  external_email: string | null
  certification_number: string | null
  certified_standards: string | null
  certification_expiry: string | null
  is_lead_auditor: boolean
}

/** Formulario de creación de auditor */
interface AuditorCreateData {
  auditor_type: string
  staff_id: string
  external_name: string
  external_company: string
  external_email: string
  certification_number: string
  certified_standards: string
  certification_expiry: string
  is_lead_auditor: boolean
}

import {
  ClipboardCheck, Calendar, AlertTriangle, Users,
  ChevronDown, ChevronRight, Plus, Download,
  CheckCircle, Clock, XCircle, Search, Filter,
} from 'lucide-react'
import { PageHeader } from '../components/ui/PageHeader'
import { EmptyDropdownNotice } from '../components/ui/EmptyDropdownNotice'

type Tab = 'my-audits' | 'calendar' | 'findings' | 'auditors'

// ── Status & Type badges ────────────────────────────────────────────────────

const statusColors: Record<string, string> = {
  planificada: 'bg-blue-100 text-blue-800',
  en_curso: 'bg-yellow-100 text-yellow-800',
  completada: 'bg-green-100 text-green-800',
  cancelada: 'bg-gray-100 text-gray-600',
  pospuesta: 'bg-orange-100 text-orange-800',
}

const findingTypeColors: Record<string, string> = {
  mayor: 'bg-red-100 text-red-800',
  menor: 'bg-orange-100 text-orange-800',
  observación: 'bg-yellow-100 text-yellow-800',
  oportunidad_mejora: 'bg-blue-100 text-blue-800',
  buena_practica: 'bg-green-100 text-green-800',
}

const findingStatusColors: Record<string, string> = {
  abierto: 'bg-red-100 text-red-800',
  en_correccion: 'bg-yellow-100 text-yellow-800',
  pendiente_verificación: 'bg-blue-100 text-blue-800',
  cerrado: 'bg-green-100 text-green-800',
  vencido: 'bg-gray-800 text-white',
}

const resultColors: Record<string, string> = {
  conforme: 'bg-green-100 text-green-800',
  menor: 'bg-yellow-100 text-yellow-800',
  mayor: 'bg-orange-100 text-orange-800',
  crítico: 'bg-red-100 text-red-800',
  suspendido: 'bg-gray-100 text-gray-600',
}

function Badge({ text, colorMap }: { text: string; colorMap: Record<string, string> }) {
  const cls = colorMap[text] || 'bg-gray-100 text-gray-700'
  return (
    <span className={`inline-flex items-center px-2 py-0.5 rounded-full text-xs font-medium ${cls}`}>
      {text.replace(/_/g, ' ')}
    </span>
  )
}

// ── Main Component ──────────────────────────────────────────────────────────

export default function AuditPortal() {
  const { t } = useTranslation()
  const [tab, setTab] = useState<Tab>('my-audits')
  const { user } = useAuth()
  const userLevel = user?.security_level ?? 1

  const tabs: { key: Tab; label: string; icon: typeof ClipboardCheck; minLevel: number }[] = [
    { key: 'my-audits', label: t('auditPortal.misAuditorias'), icon: ClipboardCheck, minLevel: 2 },
    { key: 'calendar', label: t('auditPortal.calendario'), icon: Calendar, minLevel: 2 },
    { key: 'findings', label: t('auditPortal.hallazgos'), icon: AlertTriangle, minLevel: 2 },
    { key: 'auditors', label: t('auditPortal.auditores'), icon: Users, minLevel: 4 },
  ]

  return (
    <div className="space-y-6">
      {/* Header */}
      <PageHeader
        backTo={null}
        title={t('auditPortal.title')}
        subtitle={<>{t('auditPortal.subtitle')}</>}
      />

      {/* Tabs */}
      <div className="border-b border-gray-200">
        <nav className="flex gap-6">
          {tabs.filter(tb => userLevel >= tb.minLevel).map(tb => (
            <button
              key={tb.key}
              onClick={() => setTab(tb.key)}
              className={`flex items-center gap-2 pb-3 border-b-2 text-sm font-medium transition-colors ${
                tab === tb.key
                  ? 'border-paver-blue text-paver-blue'
                  : 'border-transparent text-gray-600 dark:text-gray-300 hover:text-gray-700'
              }`}
            >
              <tb.icon size={16} />
              {tb.label}
            </button>
          ))}
        </nav>
      </div>

      {/* Tab content */}
      {tab === 'my-audits' && <MyAuditsTab />}
      {tab === 'calendar' && <CalendarTab />}
      {tab === 'findings' && <FindingsTab />}
      {tab === 'auditors' && userLevel >= 4 && <AuditorsTab />}
    </div>
  )
}

// ── Tab 1: Mis Auditorías ───────────────────────────────────────────────────

function MyAuditsTab() {
  const { t } = useTranslation()
  const [statusFilter, setStatusFilter] = useState<string>('')
  const [expandedId, setExpandedId] = useState<string | null>(null)

  const { data, isLoading } = useQuery({
    queryKey: ['audit-portal', 'my-audits', statusFilter],
    queryFn: () => auditPortalApi.myAudits(statusFilter ? { status: statusFilter } : undefined),
  })

  const { data: summaryData } = useQuery({
    queryKey: ['audit-portal', 'summary', expandedId],
    queryFn: () => expandedId ? auditPortalApi.auditSummary(expandedId) : null,
    enabled: !!expandedId,
  })

  const audits = data?.audits ?? []

  return (
    <div className="space-y-4">
      {/* Filter */}
      <div className="flex items-center gap-3">
        <Filter size={16} className="text-gray-500 dark:text-gray-400" />
        <select
          value={statusFilter}
          onChange={e => setStatusFilter(e.target.value)}
          className="text-sm border rounded-lg px-3 py-1.5 bg-white"
        >
          <option value="">{t('auditPortal.todosLosEstados')}</option>
          <option value="planificada">{t('auditPortal.planificada')}</option>
          <option value="en_curso">{t('auditPortal.enCurso')}</option>
          <option value="completada">{t('auditPortal.completada')}</option>
        </select>
        <span className="text-sm text-gray-600 dark:text-gray-300">{audits.length} {t('auditPortal.auditorias')}</span>
      </div>

      {isLoading ? (
        <div className="text-center py-8 text-gray-500 dark:text-gray-400">{t('auditPortal.cargandoAuditorias')}</div>
      ) : audits.length === 0 ? (
        <div className="text-center py-12 text-gray-500 dark:text-gray-400">
          <ClipboardCheck size={48} className="mx-auto mb-3 opacity-40" />
          <p>{t('auditPortal.sinAuditorias')}</p>
        </div>
      ) : (
        <div className="space-y-3">
          {audits.map((a: AuditRow) => {
            const isExpanded = expandedId === a.id
            return (
              <div key={a.id as string} className="bg-white rounded-lg border shadow-sm">
                <button
                  onClick={() => setExpandedId(isExpanded ? null : a.id)}
                  className="w-full flex items-center justify-between p-4 text-left hover:bg-gray-50 transition-colors"
                >
                  <div className="flex items-center gap-4 flex-1 min-w-0">
                    <div className="flex-shrink-0 w-20 font-mono text-sm font-bold text-paver-blue">
                      {a.audit_number}
                    </div>
                    <div className="flex-1 min-w-0">
                      <div className="font-medium text-gray-900 truncate">
                        {a.standard_code} — {a.audit_scope}
                      </div>
                      <div className="text-xs text-gray-600 dark:text-gray-300 mt-0.5">
                        {a.audit_type} | {a.planned_date}
                        {a.my_role && <span className="ml-2 text-paver-blue font-medium">({a.my_role})</span>}
                      </div>
                    </div>
                    <div className="flex items-center gap-2 flex-shrink-0">
                      <Badge text={a.status} colorMap={statusColors} />
                      {a.overall_result && <Badge text={a.overall_result} colorMap={resultColors} />}
                      <div className="text-right text-xs">
                        <span className="font-medium">{a.total_findings}</span>
                        <span className="text-gray-500 dark:text-gray-400"> {t('auditPortal.hallazgosAbr')}</span>
                        {a.major_findings > 0 && (
                          <span className="text-red-600 ml-1">({a.major_findings} {t('auditPortal.mayorAbr')})</span>
                        )}
                      </div>
                    </div>
                  </div>
                  {isExpanded ? <ChevronDown size={16} className="text-gray-500 dark:text-gray-400 ml-2" /> : <ChevronRight size={16} className="text-gray-500 dark:text-gray-400 ml-2" />}
                </button>

                {isExpanded && summaryData && (
                  <AuditExpandedDetail
                    audit={summaryData.audit}
                    team={summaryData.team ?? []}
                    findingBreakdown={summaryData.finding_breakdown ?? []}
                  />
                )}
              </div>
            )
          })}
        </div>
      )}
    </div>
  )
}

function AuditExpandedDetail({
  audit,
  team,
  findingBreakdown,
}: {
  audit: AuditRow
  team: AuditTeamMember[]
  findingBreakdown: FindingBreakdown[]
}) {
  const reportMut = useMutation({
    mutationFn: () => auditPortalApi.generateReport(audit.id),
  })

  const { t } = useTranslation()

  return (
    <div className="border-t px-4 pb-4 pt-3 space-y-4 bg-gray-50">
      {/* Datos básicos */}
      <div className="grid grid-cols-2 md:grid-cols-4 gap-3 text-sm">
        <div><span className="text-gray-600 dark:text-gray-300">{t('auditPortal.fechaPlanificada')}:</span> <strong>{audit.planned_date}</strong></div>
        <div><span className="text-gray-600 dark:text-gray-300">{t('auditPortal.fechaReal')}:</span> <strong>{audit.actual_date ?? '—'}</strong></div>
        <div><span className="text-gray-600 dark:text-gray-300">{t('auditPortal.duracion')}:</span> <strong>{audit.duration_days ? `${audit.duration_days} ${t('auditPortal.dias')}` : '—'}</strong></div>
        <div><span className="text-gray-600 dark:text-gray-300">{t('auditPortal.puntuacion')}:</span> <strong>{audit.overall_score ? `${audit.overall_score}%` : '—'}</strong></div>
      </div>

      {audit.departments_audited && (
        <div className="text-sm">
          <span className="text-gray-600 dark:text-gray-300">{t('auditPortal.departamentos')}:</span> {audit.departments_audited}
        </div>
      )}

      {/* Equipo */}
      {team.length > 0 && (
        <div>
          <h4 className="text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase mb-2">{t('auditPortal.equipoAuditor')}</h4>
          <div className="flex flex-wrap gap-2">
            {team.map((m, i) => (
              <span key={i} className="inline-flex items-center gap-1 px-2 py-1 rounded bg-white border text-xs">
                <Users size={12} className="text-gray-500 dark:text-gray-400" />
                {m.external_name || m.staff_id || t('auditPortal.interno')}
                <span className="text-gray-500 dark:text-gray-400">({m.role})</span>
              </span>
            ))}
          </div>
        </div>
      )}

      {/* Desglose hallazgos */}
      {findingBreakdown.length > 0 && (
        <div>
          <h4 className="text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase mb-2">{t('auditPortal.desgloseHallazgos')}</h4>
          <div className="grid grid-cols-2 md:grid-cols-4 gap-2">
            {findingBreakdown.map((fb, i) => (
              <div key={i} className="bg-white rounded border p-2 text-center">
                <Badge text={fb.finding_type} colorMap={findingTypeColors} />
                <div className="text-lg font-bold mt-1">{fb.cnt}</div>
                <div className="text-xs text-gray-500 dark:text-gray-400">{fb.status}</div>
              </div>
            ))}
          </div>
        </div>
      )}

      {/* Acciones */}
      <div className="flex gap-2">
        <button
          onClick={() => reportMut.mutate()}
          disabled={reportMut.isPending}
          className="flex items-center gap-1 px-3 py-1.5 text-xs bg-paver-blue text-white rounded hover:bg-blue-700 disabled:opacity-50"
        >
          <Download size={14} />
          {reportMut.isPending ? t('auditPortal.generando') : t('auditPortal.generarInforme')}
        </button>
        {reportMut.isSuccess && (
          <span className="flex items-center text-xs text-green-600">
            <CheckCircle size={14} className="mr-1" /> {t('auditPortal.informeGenerado')}
          </span>
        )}
      </div>
    </div>
  )
}

// ── Tab 2: Calendario ───────────────────────────────────────────────────────

function CalendarTab() {
  const { t } = useTranslation()
  const { data, isLoading } = useQuery({
    queryKey: ['compliance', 'audits'],
    queryFn: () => complianceApi.audits(),
  })

  const audits = (data?.audits ?? []) as AuditRow[]
  const upcoming = [...audits]
    .filter(a => a.status === 'planificada' || a.status === 'en_curso')
    .sort((a, b) => a.planned_date.localeCompare(b.planned_date))
  const past = [...audits]
    .filter(a => a.status === 'completada' || a.status === 'cancelada' || a.status === 'pospuesta')
    .sort((a, b) => b.planned_date.localeCompare(a.planned_date))

  if (isLoading) return <div className="text-center py-8 text-gray-500 dark:text-gray-400">{t('auditPortal.cargandoCalendario')}</div>

  return (
    <div className="space-y-6">
      {/* Proximas */}
      <div>
        <h3 className="text-sm font-semibold text-gray-700 mb-3 flex items-center gap-2">
          <Clock size={16} className="text-paver-blue" />
          {t('auditPortal.proximasEnCurso')} ({upcoming.length})
        </h3>
        {upcoming.length === 0 ? (
          <p className="text-sm text-gray-500 dark:text-gray-400 pl-6">{t('auditPortal.sinAuditoriasPaproximas')}</p>
        ) : (
          <div className="space-y-2">
            {upcoming.map(a => (
              <div key={a.id} className="flex items-center gap-4 bg-white rounded-lg border p-3">
                <div className="w-24 text-center">
                  <div className="text-lg font-bold text-paver-blue">
                    {new Date(a.planned_date).toLocaleDateString('es-ES', { day: '2-digit', month: 'short' })}
                  </div>
                  <div className="text-xs text-gray-500 dark:text-gray-400">
                    {new Date(a.planned_date).getFullYear()}
                  </div>
                </div>
                <div className="flex-1 min-w-0">
                  <div className="font-medium text-sm truncate">
                    {a.audit_number} — {a.audit_scope}
                  </div>
                  <div className="text-xs text-gray-600 dark:text-gray-300">{a.audit_type}</div>
                </div>
                <Badge text={a.status} colorMap={statusColors} />
              </div>
            ))}
          </div>
        )}
      </div>

      {/* Historico */}
      <div>
        <h3 className="text-sm font-semibold text-gray-700 mb-3 flex items-center gap-2">
          <CheckCircle size={16} className="text-green-500" />
          {t('auditPortal.historico')} ({past.length})
        </h3>
        {past.length === 0 ? (
          <p className="text-sm text-gray-500 dark:text-gray-400 pl-6">{t('auditPortal.sinAuditoríasCompletadas')}</p>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="bg-gray-50 text-gray-600 dark:text-gray-300 text-xs uppercase">
                  <th className="text-left px-3 py-2">{t('auditPortal.numero')}</th>
                  <th className="text-left px-3 py-2">{t('auditPortal.tipo')}</th>
                  <th className="text-left px-3 py-2">{t('auditPortal.alcance')}</th>
                  <th className="text-center px-3 py-2">{t('auditPortal.fecha')}</th>
                  <th className="text-center px-3 py-2">{t('auditPortal.resultado')}</th>
                  <th className="text-center px-3 py-2">{t('auditPortal.hallazgos')}</th>
                  <th className="text-center px-3 py-2">{t('auditPortal.estado')}</th>
                </tr>
              </thead>
              <tbody className="divide-y">
                {past.map(a => (
                  <tr key={a.id} className="hover:bg-gray-50">
                    <td className="px-3 py-2 font-mono font-medium text-paver-blue">{a.audit_number}</td>
                    <td className="px-3 py-2">{a.audit_type}</td>
                    <td className="px-3 py-2 max-w-xs truncate">{a.audit_scope}</td>
                    <td className="px-3 py-2 text-center">{a.planned_date}</td>
                    <td className="px-3 py-2 text-center">
                      {a.overall_result ? <Badge text={a.overall_result} colorMap={resultColors} /> : '—'}
                    </td>
                    <td className="px-3 py-2 text-center">
                      <span className="font-medium">{a.total_findings}</span>
                      {a.major_findings > 0 && (
                        <span className="text-red-500 text-xs ml-1">({a.major_findings}M)</span>
                      )}
                    </td>
                    <td className="px-3 py-2 text-center"><Badge text={a.status} colorMap={statusColors} /></td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </div>
    </div>
  )
}

// ── Tab 3: Hallazgos ────────────────────────────────────────────────────────

function FindingsTab() {
  const { t } = useTranslation()
  const [typeFilter, setTypeFilter] = useState('')
  const [statusFilter, setStatusFilter] = useState('')
  const [selectedAuditId, setSelectedAuditId] = useState<string>('')

  // NM2-4 ISO 27001 A.8.15: RangePicker para filtrar findings por fecha
  const [dateFrom, setDateFrom] = useState<string>('')
  const [dateTo, setDateTo] = useState<string>('')

  // NM2-4: Export firmado SHA-256
  const [signedReport, setSignedReport] = useState<null | {
    content_sha256: string
    signature: string
    generated_at: string
    findings_count: number
  }>(null)
  const [exporting, setExporting] = useState(false)

  // Get all audits first to let user pick one
  const { data: auditsData } = useQuery({
    queryKey: ['compliance', 'audits'],
    queryFn: () => complianceApi.audits(),
  })

  const auditsList = (auditsData?.audits ?? []) as AuditRow[]

  // Get findings for selected audit
  const { data: findingsData, isLoading } = useQuery({
    queryKey: ['audit-portal', 'findings', selectedAuditId, typeFilter, statusFilter],
    queryFn: () => {
      const params: Record<string, string> = {}
      if (typeFilter) params.finding_type = typeFilter
      if (statusFilter) params.status = statusFilter
      return auditPortalApi.auditFindings(selectedAuditId, params)
    },
    enabled: !!selectedAuditId,
  })

  const findings = (findingsData?.findings ?? []) as FindingRow[]

  const exportSignedReport = async () => {
    if (!selectedAuditId) return
    setExporting(true)
    setSignedReport(null)
    try {
      const params: { date_from?: string; date_to?: string } = {}
      if (dateFrom) params.date_from = dateFrom
      if (dateTo) params.date_to = dateTo
      const resp: any = await auditPortalApi.generateReport(selectedAuditId, params)
      if (resp?.integrity?.content_sha256) {
        setSignedReport({
          content_sha256: resp.integrity.content_sha256,
          signature: resp.integrity.signature,
          generated_at: resp.report?.generated_at || '',
          findings_count: (resp.report?.findings || []).length,
        })
        // Download como JSON con headers cabecera
        const blob = new Blob([JSON.stringify(resp, null, 2)], { type: 'application/json' })
        const url = URL.createObjectURL(blob)
        const a = document.createElement('a')
        a.href = url
        a.download = `audit-report-${selectedAuditId.slice(0, 8)}-${(resp.report?.generated_at || '').slice(0, 10)}.json`
        document.body.appendChild(a)
        a.click()
        document.body.removeChild(a)
        URL.revokeObjectURL(url)
      }
    } catch (e: any) {
      console.error('Export signed report failed', e)
    } finally {
      setExporting(false)
    }
  }

  return (
    <div className="space-y-4">
      {/* Filters */}
      <div className="flex flex-wrap items-center gap-3">
        <div className="flex items-center gap-2">
          <Search size={16} className="text-gray-500 dark:text-gray-400" />
          {auditsList.length === 0 ? (
            <EmptyDropdownNotice
              entity="auditorías"
              masterPath="/compliance"
              hint="Programa la primera auditoría desde Compliance"
            />
          ) : (
            <select
              value={selectedAuditId}
              onChange={e => setSelectedAuditId(e.target.value)}
              className="text-sm border rounded-lg px-3 py-1.5 bg-white min-w-[200px]"
            >
              <option value="">{t('auditPortal.seleccionarAuditoria')}</option>
              {auditsList.map(a => (
                <option key={a.id} value={a.id}>
                  {a.audit_number} — {a.audit_scope}
                </option>
              ))}
            </select>
          )}
        </div>
        <select
          value={typeFilter}
          onChange={e => setTypeFilter(e.target.value)}
          className="text-sm border rounded-lg px-3 py-1.5 bg-white"
        >
          <option value="">{t('auditPortal.todosLosTipos')}</option>
          <option value="mayor">{t('auditPortal.mayor')}</option>
          <option value="menor">{t('auditPortal.menor')}</option>
          <option value="observación">{t('auditPortal.observacion')}</option>
          <option value="oportunidad_mejora">{t('auditPortal.oportunidadMejora')}</option>
          <option value="buena_practica">{t('auditPortal.buenaPractica')}</option>
        </select>
        <select
          value={statusFilter}
          onChange={e => setStatusFilter(e.target.value)}
          className="text-sm border rounded-lg px-3 py-1.5 bg-white"
        >
          <option value="">{t('auditPortal.todosLosEstados')}</option>
          <option value="abierto">{t('auditPortal.abierto')}</option>
          <option value="en_correccion">{t('auditPortal.enCorreccion')}</option>
          <option value="pendiente_verificación">{t('auditPortal.pendienteVerificacion')}</option>
          <option value="cerrado">{t('auditPortal.cerrado')}</option>
          <option value="vencido">{t('auditPortal.vencido')}</option>
        </select>
        {selectedAuditId && (
          <span className="text-sm text-gray-600 dark:text-gray-300">{findings.length} {t('auditPortal.hallazgos')}</span>
        )}
      </div>

      {/* NM2-4 ISO 27001 A.8.15: RangePicker + Export firmado SHA-256 */}
      {selectedAuditId && (
        <div className="flex flex-wrap items-end gap-3 p-3 bg-gray-50 dark:bg-gray-800/50 rounded-lg border border-gray-200 dark:border-gray-700">
          <div className="flex flex-col">
            <label className="text-xs font-medium text-gray-600 dark:text-gray-300 mb-1">Desde</label>
            <input
              type="date"
              value={dateFrom}
              onChange={e => setDateFrom(e.target.value)}
              className="text-sm border rounded-lg px-3 py-1.5 bg-white dark:bg-gray-700"
            />
          </div>
          <div className="flex flex-col">
            <label className="text-xs font-medium text-gray-600 dark:text-gray-300 mb-1">Hasta</label>
            <input
              type="date"
              value={dateTo}
              onChange={e => setDateTo(e.target.value)}
              className="text-sm border rounded-lg px-3 py-1.5 bg-white dark:bg-gray-700"
            />
          </div>
          {(dateFrom || dateTo) && (
            <button
              onClick={() => { setDateFrom(''); setDateTo('') }}
              className="text-xs text-gray-600 dark:text-gray-300 hover:text-gray-900 dark:hover:text-white underline"
            >
              Limpiar fechas
            </button>
          )}
          <button
            onClick={exportSignedReport}
            disabled={exporting}
            className="inline-flex items-center gap-2 px-4 py-2 bg-paver-blue dark:bg-paver-gold text-white rounded-md text-sm font-semibold hover:opacity-90 disabled:opacity-50"
          >
            {exporting ? 'Generando…' : 'Exportar informe firmado SHA-256'}
          </button>
          <span className="text-xs text-gray-500 dark:text-gray-400 ml-2">
            ISO 27001 A.8.15 · trazabilidad criptográfica
          </span>
        </div>
      )}

      {/* Resultado export firmado */}
      {signedReport && (
        <div className="p-3 bg-emerald-50 dark:bg-emerald-900/20 border border-emerald-200 dark:border-emerald-700 rounded-lg">
          <div className="text-sm font-semibold text-emerald-800 dark:text-emerald-200 mb-2">
            ✓ Informe exportado firmado · {signedReport.findings_count} hallazgos
          </div>
          <div className="text-xs space-y-1 font-mono text-gray-700 dark:text-gray-200">
            <div><strong>Generated:</strong> {signedReport.generated_at}</div>
            <div className="break-all"><strong>Content SHA-256:</strong> {signedReport.content_sha256}</div>
            <div className="break-all"><strong>Signature:</strong> {signedReport.signature}</div>
          </div>
          <div className="text-xs text-gray-600 dark:text-gray-300 mt-2">
            Verifica integridad recalculando SHA256 del payload report con sort_keys=True.
            Si el contenido fue modificado, el hash diferirá → tamper-evident.
          </div>
        </div>
      )}

      {!selectedAuditId ? (
        <div className="text-center py-12 text-gray-500 dark:text-gray-400">
          <AlertTriangle size={48} className="mx-auto mb-3 opacity-40" />
          <p>{t('auditPortal.seleccionaParaVer')}</p>
        </div>
      ) : isLoading ? (
        <div className="text-center py-8 text-gray-500 dark:text-gray-400">{t('auditPortal.cargandoHallazgos')}</div>
      ) : findings.length === 0 ? (
        <div className="text-center py-8 text-gray-500 dark:text-gray-400">{t('auditPortal.sinHallazgosConFiltros')}</div>
      ) : (
        <div className="space-y-3">
          {findings.map(f => (
            <FindingCard key={f.id} finding={f} />
          ))}
        </div>
      )}
    </div>
  )
}

function FindingCard({ finding: f }: { finding: FindingRow }) {
  const { t } = useTranslation()
  const [open, setOpen] = useState(false)

  return (
    <div className="bg-white rounded-lg border shadow-sm">
      <button
        onClick={() => setOpen(!open)}
        className="w-full flex items-center justify-between p-4 text-left hover:bg-gray-50"
      >
        <div className="flex items-center gap-3 flex-1 min-w-0">
          <span className="text-sm font-mono font-bold text-gray-600 dark:text-gray-300">#{f.finding_number}</span>
          <Badge text={f.finding_type} colorMap={findingTypeColors} />
          <Badge text={f.status} colorMap={findingStatusColors} />
          <span className="text-sm text-gray-700 truncate flex-1">{f.description}</span>
        </div>
        {open ? <ChevronDown size={16} className="text-gray-500 dark:text-gray-400" /> : <ChevronRight size={16} className="text-gray-500 dark:text-gray-400" />}
      </button>
      {open && (
        <div className="border-t px-4 pb-4 pt-3 space-y-2 bg-gray-50 text-sm">
          {f.clause_reference && <div><span className="text-gray-600 dark:text-gray-300">{t('auditPortal.clausula')}:</span> {String(f.clause_reference)}</div>}
          {f.process_area && <div><span className="text-gray-600 dark:text-gray-300">{t('auditPortal.area')}:</span> {String(f.process_area)}</div>}
          {f.evidence && <div><span className="text-gray-600 dark:text-gray-300">{t('auditPortal.evidencia')}:</span> {String(f.evidence)}</div>}
          {f.root_cause && <div><span className="text-gray-600 dark:text-gray-300">{t('auditPortal.causaRaiz')}:</span> {String(f.root_cause)}</div>}
          {f.corrective_action && <div><span className="text-gray-600 dark:text-gray-300">{t('auditPortal.accionCorrectiva')}:</span> {String(f.corrective_action)}</div>}
          {f.preventive_action && <div><span className="text-gray-600 dark:text-gray-300">{t('auditPortal.accionPreventiva')}:</span> {String(f.preventive_action)}</div>}
          {f.deadline && <div><span className="text-gray-600 dark:text-gray-300">{t('auditPortal.plazo')}:</span> {String(f.deadline)}</div>}
          {f.ncr_id && <div><span className="text-gray-600 dark:text-gray-300">{t('auditPortal.ncrVinculada')}:</span> <span className="text-paver-blue">{String(f.ncr_id)}</span></div>}
        </div>
      )}
    </div>
  )
}

// ── Tab 4: Auditores (L4+) ─────────────────────────────────────────────────

function AuditorsTab() {
  const { t } = useTranslation()
  const [typeFilter, setTypeFilter] = useState('')
  const [showCreate, setShowCreate] = useState(false)
  const qc = useQueryClient()

  const { data, isLoading } = useQuery({
    queryKey: ['audit-portal', 'auditors', typeFilter],
    queryFn: () => auditPortalApi.auditors(typeFilter ? { auditor_type: typeFilter } : undefined),
  })

  const auditors = (data?.auditors ?? []) as AuditorRow[]

  const createMut = useMutation({
    mutationFn: (d: AuditorCreateData) => auditPortalApi.createAuditor(safeCast<Record<string, unknown>>(d)),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['audit-portal', 'auditors'] })
      setShowCreate(false)
    },
  })

  return (
    <div className="space-y-4">
      {/* Controls */}
      <div className="flex items-center justify-between">
        <div className="flex items-center gap-3">
          <Filter size={16} className="text-gray-500 dark:text-gray-400" />
          <select
            value={typeFilter}
            onChange={e => setTypeFilter(e.target.value)}
            className="text-sm border rounded-lg px-3 py-1.5 bg-white"
          >
            <option value="">{t('auditPortal.todosLosTipos')}</option>
            <option value="interno">{t('auditPortal.interno')}</option>
            <option value="externo">{t('auditPortal.externo')}</option>
            <option value="cliente">{t('auditPortal.cliente')}</option>
            <option value="organismo">{t('auditPortal.organismo')}</option>
          </select>
          <span className="text-sm text-gray-600 dark:text-gray-300">{auditors.length} {t('auditPortal.auditoresLabel')}</span>
        </div>
        <button
          onClick={() => setShowCreate(!showCreate)}
          className="flex items-center gap-1 px-3 py-1.5 text-sm bg-paver-blue text-white rounded-lg hover:bg-blue-700"
        >
          <Plus size={14} />
          {t('auditPortal.registrarAuditor')}
        </button>
      </div>

      {/* Create Form */}
      {showCreate && <AuditorCreateForm onSubmit={d => createMut.mutate(d)} isPending={createMut.isPending} error={createMut.error} />}

      {/* Table */}
      {isLoading ? (
        <div className="text-center py-8 text-gray-500 dark:text-gray-400">{t('auditPortal.cargandoAuditores')}</div>
      ) : (
        <div className="overflow-x-auto">
          <table className="w-full text-sm">
            <thead>
              <tr className="bg-gray-50 text-gray-600 dark:text-gray-300 text-xs uppercase">
                <th className="text-left px-3 py-2">{t('auditPortal.tipo')}</th>
                <th className="text-left px-3 py-2">{t('auditPortal.nombreStaff')}</th>
                <th className="text-left px-3 py-2">{t('auditPortal.empresa')}</th>
                <th className="text-left px-3 py-2">{t('auditPortal.certificacion')}</th>
                <th className="text-left px-3 py-2">{t('auditPortal.normas')}</th>
                <th className="text-center px-3 py-2">{t('auditPortal.expira')}</th>
                <th className="text-center px-3 py-2">{t('auditPortal.lead')}</th>
              </tr>
            </thead>
            <tbody className="divide-y">
              {auditors.map(a => (
                <tr key={a.id} className="hover:bg-gray-50">
                  <td className="px-3 py-2">
                    <Badge text={a.auditor_type} colorMap={{
                      interno: 'bg-blue-100 text-blue-800',
                      externo: 'bg-purple-100 text-purple-800',
                      cliente: 'bg-orange-100 text-orange-800',
                      organismo: 'bg-green-100 text-green-800',
                    }} />
                  </td>
                  <td className="px-3 py-2 font-medium">
                    {a.external_name || (a.staff_id ? `Staff ${a.staff_id.substring(0, 8)}...` : '—')}
                  </td>
                  <td className="px-3 py-2">{a.external_company || '—'}</td>
                  <td className="px-3 py-2 font-mono text-xs">{a.certification_number || '—'}</td>
                  <td className="px-3 py-2 text-xs max-w-xs truncate">{a.certified_standards || '—'}</td>
                  <td className="px-3 py-2 text-center text-xs">{a.certification_expiry || '—'}</td>
                  <td className="px-3 py-2 text-center">
                    {a.is_lead_auditor ? <CheckCircle size={16} className="mx-auto text-green-500" /> : <XCircle size={16} className="mx-auto text-gray-300" />}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
    </div>
  )
}

function AuditorCreateForm({
  onSubmit,
  isPending,
  error,
}: {
  onSubmit: (data: AuditorCreateData) => void
  isPending: boolean
  error: Error | null
}) {
  const { t } = useTranslation()
  const [form, setForm] = useState({
    auditor_type: 'externo',
    staff_id: '',
    external_name: '',
    external_company: '',
    external_email: '',
    certification_number: '',
    certified_standards: '',
    certification_expiry: '',
    is_lead_auditor: false,
  })
  const [staffList, setStaffList] = useState<Array<{id: string, name: string, code?: string}>>([])
  const [loadingStaff, setLoadingStaff] = useState(false)

  const isInternal = form.auditor_type === 'interno'

  // Efecto guard: dispara la carga de staff la primera vez que isInternal pasa
  // a true. Las dependencias `staffList.length` y `loadingStaff` son guards
  // internos que cambian DENTRO del efecto: anadirlas crearia re-disparos
  // espurios durante la carga. Por diseno solo reacciona a isInternal.
  useEffect(() => {
    if (isInternal && staffList.length === 0 && !loadingStaff) {
      setLoadingStaff(true)
      staffManagementApi.directory({ page_size: 500 }).then((r: any) => {
        const items = Array.isArray(r) ? r : r?.data ?? r?.items ?? []
        setStaffList(items.map((s: any) => ({
          id: s.id,
          name: s.name || s.first_name || s.employee_name || '',
          code: s.code || s.employee_code || ''
        })))
      }).catch(() => {
        setStaffList([])
      }).finally(() => {
        setLoadingStaff(false)
      })
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [isInternal])

  return (
    <div className="bg-white rounded-lg border p-4 space-y-3">
      <h4 className="font-semibold text-sm text-gray-700">{t('auditPortal.nuevoAuditor')}</h4>
      <div className="grid grid-cols-1 md:grid-cols-3 gap-3">
        <div>
          <label className="text-xs text-gray-600 dark:text-gray-300">{t('auditPortal.tipo')}</label>
          <select
            value={form.auditor_type}
            onChange={e => setForm({ ...form, auditor_type: e.target.value })}
            className="w-full text-sm border rounded px-2 py-1.5"
          >
            <option value="interno">{t('auditPortal.interno')}</option>
            <option value="externo">{t('auditPortal.externo')}</option>
            <option value="cliente">{t('auditPortal.cliente')}</option>
            <option value="organismo">{t('auditPortal.organismo')}</option>
          </select>
        </div>
        {isInternal ? (
          <div>
            <div className="flex items-center gap-1 mb-1">
              <label className="text-xs text-gray-600 dark:text-gray-300">Staff</label>
              <GoToMaster path="/staff" title="Staff" />
              <AddNewButton path="/staff" title="Empleado" />
            </div>
            {staffList.length === 0 ? (
              <EmptyDropdownNotice
                entity="empleados"
                masterPath="/staff"
                hint="Da de alta empleados para asignarlos como auditores internos"
              />
            ) : (
              <div className="flex gap-2 items-center">
                <select
                  value={form.staff_id}
                  onChange={e => setForm({ ...form, staff_id: e.target.value })}
                  className="flex-1 text-sm border rounded px-2 py-1.5"
                >
                  <option value="">-- Seleccionar empleado --</option>
                  {staffList.map(s => (
                    <option key={s.id} value={s.id}>{s.name} {s.code ? `(${s.code})` : ''}</option>
                  ))}
                </select>
                {form.staff_id && (
                  <EntityLink type="staff" id={form.staff_id}
                    label={staffList.find(s => s.id === form.staff_id)?.name} />
                )}
              </div>
            )}
          </div>
        ) : (
          <>
            <div>
              <label className="text-xs text-gray-600 dark:text-gray-300">{t('auditPortal.nombre')}</label>
              <input
                value={form.external_name}
                onChange={e => setForm({ ...form, external_name: e.target.value })}
                className="w-full text-sm border rounded px-2 py-1.5"
                placeholder={t('auditPortal.nombreCompleto')}
              />
            </div>
            <div>
              <label className="text-xs text-gray-600 dark:text-gray-300">{t('auditPortal.empresa')}</label>
              <input
                value={form.external_company}
                onChange={e => setForm({ ...form, external_company: e.target.value })}
                className="w-full text-sm border rounded px-2 py-1.5"
                placeholder={t('auditPortal.empresaOrganismo')}
              />
            </div>
          </>
        )}
        <div>
          <label className="text-xs text-gray-600 dark:text-gray-300">{t('auditPortal.noCertificacion')}</label>
          <input
            value={form.certification_number}
            onChange={e => setForm({ ...form, certification_number: e.target.value })}
            className="w-full text-sm border rounded px-2 py-1.5"
            placeholder={t('auditPortal.ejemploIRCA')}
          />
        </div>
        <div>
          <label className="text-xs text-gray-600 dark:text-gray-300">{t('auditPortal.normasCertificadas')}</label>
          <input
            value={form.certified_standards}
            onChange={e => setForm({ ...form, certified_standards: e.target.value })}
            className="w-full text-sm border rounded px-2 py-1.5"
            placeholder={t('auditPortal.ejemploNormas')}
          />
        </div>
        <div>
          <label className="text-xs text-gray-600 dark:text-gray-300">{t('auditPortal.expiracion')}</label>
          <input
            type="date"
            value={form.certification_expiry}
            onChange={e => setForm({ ...form, certification_expiry: e.target.value })}
            className="w-full text-sm border rounded px-2 py-1.5"
          />
        </div>
      </div>
      <div className="flex items-center gap-4">
        <label className="flex items-center gap-2 text-sm">
          <input
            type="checkbox"
            checked={form.is_lead_auditor}
            onChange={e => setForm({ ...form, is_lead_auditor: e.target.checked })}
          />
          {t('auditPortal.auditorJefe')}
        </label>
        <button
          onClick={() => onSubmit(form)}
          disabled={isPending}
          className="px-4 py-1.5 text-sm bg-paver-blue text-white rounded hover:bg-blue-700 disabled:opacity-50"
        >
          {isPending ? t('auditPortal.guardando') : t('auditPortal.guardar')}
        </button>
        {error && <span className="text-xs text-red-500">{(error as Error).message}</span>}
      </div>
    </div>
  )
}
