/**
 * StaffProfile - Fitxa Individual de Col·laborador
 * URL: /rrhh/staff/:id
 * Tabs: General | ILUO | Salari | Historial
 * Accés: nivell 3+ (RequireAuth minLevel={3})
 */
import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useParams, useNavigate, Link } from 'react-router-dom'
import {
  ArrowLeft, User, Mail, Phone, Building2, Briefcase, Calendar,
  DollarSign, BookOpen, History, CheckCircle, AlertTriangle,
  Clock, Award, Activity, Hash, ChevronRight,
} from 'lucide-react'
import { useQuery } from '@tanstack/react-query'
import { Card } from '../components/ui'
import { IluoBadge } from './rrhh/shared'
import EntityLink from '../components/ui/EntityLink'
import { useStaff, useStaffIluoQualifications } from '../hooks/useApi'
import api from '../services/api'

// ── Types ────────────────────────────────────────────────────────────────────

type Tab = 'general' | 'iluo' | 'salari' | 'historial'

interface SalaryRow {
  id: string
  full_name: string
  employee_code: string
  group_code: string
  group_name: string
  base_salary_annual_eur: number | string
  extra_payments_eur: number | string
  transport_plus_eur: number | string
  voluntary_improvement_eur: number | string
  total_annual_eur: number | string
  monthly_eur: number | string
  convenio_name: string
  effective_from: string | null
  effective_to: string | null
}

interface PhaseHistoryRow {
  id: string
  of_number: string | null
  phase_name: string | null
  started_at: string | null
  completed_at: string | null
  duration_minutes: number | null
  labor_cost_eur: number | null
  checkout_reason: string | null
  manufacturing_order_id: string | null
}

interface IluoMatrixRow {
  id: string
  iluo_level: string
  certified_at: string | null
  notes: string | null
  skill_code: string
  skill_name: string
  category: string
}

// ── Helpers ──────────────────────────────────────────────────────────────────

const GP_COLORS: Record<string, string> = {
  GP1: 'bg-slate-100 text-slate-700',
  GP2: 'bg-blue-100 text-blue-700',
  GP3: 'bg-cyan-100 text-cyan-700',
  GP4: 'bg-emerald-100 text-emerald-700',
  GP5: 'bg-amber-100 text-amber-700',
  GP6: 'bg-orange-100 text-orange-700',
  GP7: 'bg-red-100 text-red-700',
}

function fmtDate(d: string | null | undefined): string {
  if (!d) return '—'
  return new Date(d).toLocaleDateString('ca-ES', { day: '2-digit', month: '2-digit', year: 'numeric' })
}

function fmtEur(v: number | string | null | undefined): string {
  if (v == null) return '—'
  if (typeof v === 'string' && v.includes('RBAC')) return '*** (RBAC)'
  const n = typeof v === 'string' ? parseFloat(v) : v
  if (isNaN(n)) return '—'
  return n.toLocaleString('ca-ES', { style: 'currency', currency: 'EUR', minimumFractionDigits: 2 })
}

function fmtMins(mins: number | null | undefined): string {
  if (mins == null) return '—'
  const h = Math.floor(mins / 60)
  const m = mins % 60
  return h > 0 ? `${h}h ${m}min` : `${m}min`
}

function Spinner() {
  return (
    <div className="flex justify-center py-16">
      <div className="animate-spin h-8 w-8 border-2 border-paver-blue border-t-transparent rounded-full" />
    </div>
  )
}

function EmptyState({ icon: Icon, text }: { icon: React.ComponentType<Record<string, unknown>>; text: string }) {
  return (
    <div className="flex flex-col items-center gap-3 py-16 text-gray-400">
      <Icon size={40} className="opacity-40" />
      <p className="text-sm">{text}</p>
    </div>
  )
}

// ── Sub-components ────────────────────────────────────────────────────────────

function InfoRow({ label, value, mono }: { label: string; value: React.ReactNode; mono?: boolean }) {
  return (
    <div className="flex flex-col sm:flex-row sm:items-center gap-0.5 sm:gap-3 py-2.5 border-b border-gray-100 last:border-0">
      <span className="w-44 shrink-0 text-xs font-medium text-gray-500 uppercase tracking-wide">{label}</span>
      <span className={`text-sm text-gray-800 ${mono ? 'font-mono' : ''}`}>{value ?? '—'}</span>
    </div>
  )
}

function TabButton({ active, label, onClick }: { active: boolean; label: string; onClick: () => void }) {
  return (
    <button
      type="button"
      onClick={onClick}
      className={`
        px-4 py-2.5 text-sm font-medium rounded-t-lg border-b-2 transition-colors whitespace-nowrap
        ${active
          ? 'border-paver-blue text-paver-blue bg-white'
          : 'border-transparent text-gray-500 hover:text-gray-700 hover:bg-gray-50'
        }
      `}
    >
      {label}
    </button>
  )
}

// ── Tab: General ─────────────────────────────────────────────────────────────

function TabGeneral({ staff }: { staff: Record<string, unknown> }) {
  const { t } = useTranslation()
  const gpCode = staff.group_code as string | null

  return (
    <div className="grid grid-cols-1 lg:grid-cols-2 gap-5">
      {/* Dades personals */}
      <Card title={t('staffProfile.personalData', 'Dades personals')}>
        <div className="divide-y divide-gray-50">
          <InfoRow label={t('staffProfile.employeeCode', 'Codi')} value={<span className="font-mono font-semibold">{staff.employee_code as string}</span>} />
          <InfoRow label={t('staffProfile.firstName', 'Nom')} value={staff.first_name as string} />
          <InfoRow label={t('staffProfile.lastName', 'Cognoms')} value={staff.last_name as string} />
          <InfoRow label={t('staffProfile.jobTitle', 'Càrrec')} value={staff.job_title as string} />
          <InfoRow
            label={t('staffProfile.company', 'Empresa')}
            value={staff.company_name as string ?? '—'}
          />
          <InfoRow
            label={t('staffProfile.department', 'Departament')}
            value={(staff.department_name as string) ?? '—'}
          />
          <InfoRow label={t('staffProfile.hireDate', 'Data d\'incorporació')} value={fmtDate(staff.hire_date as string)} />
          <InfoRow
            label={t('staffProfile.isExternal', 'Tipus')}
            value={
              staff.is_external
                ? <span className="px-2 py-0.5 rounded-full bg-yellow-100 text-yellow-700 text-xs">{t('staffProfile.external', 'Extern')}</span>
                : <span className="px-2 py-0.5 rounded-full bg-green-100 text-green-700 text-xs">{t('staffProfile.internal', 'Intern')}</span>
            }
          />
        </div>
      </Card>

      {/* Contacte i grups */}
      <div className="space-y-5">
        <Card title={t('staffProfile.contact', 'Contacte')}>
          <div className="divide-y divide-gray-50">
            <InfoRow
              label={t('staffProfile.email', 'Correu')}
              value={
                staff.email
                  ? <a href={`mailto:${staff.email}`} className="text-paver-blue hover:underline flex items-center gap-1.5"><Mail size={13} />{staff.email as string}</a>
                  : '—'
              }
            />
            <InfoRow
              label={t('staffProfile.phone', 'Telèfon')}
              value={staff.phone ? <span className="flex items-center gap-1.5"><Phone size={13} />{staff.phone as string}</span> : '—'}
            />
          </div>
        </Card>

        <Card title={t('staffProfile.salaryGroup', 'Grup salarial')}>
          {gpCode ? (
            <div className="flex items-center gap-3">
              <span className={`px-4 py-2 rounded-xl text-lg font-bold ${GP_COLORS[gpCode] ?? 'bg-gray-100 text-gray-700'}`}>
                {gpCode}
              </span>
              <div>
                <p className="font-medium text-gray-800">{staff.group_name as string ?? gpCode}</p>
                {(staff.convenio_name as string) && (
                  <p className="text-xs text-gray-400">{staff.convenio_name as string}</p>
                )}
              </div>
            </div>
          ) : (
            <EmptyState icon={Briefcase} text={t('staffProfile.noSalaryGroup', 'Sense grup salarial assignat')} />
          )}
        </Card>

        {/* CHR individual */}
        {staff.chr_individual != null && (
          <Card title={t('staffProfile.chrReal', 'CHR real (€/h)')}>
            <div className="flex items-center gap-2">
              <Activity size={20} className="text-paver-blue" />
              <span className="text-2xl font-bold text-gray-800">
                {typeof staff.chr_individual === 'string' && staff.chr_individual.includes('RBAC')
                  ? '***'
                  : `${parseFloat(String(staff.chr_individual)).toFixed(2)} €`}
              </span>
              <span className="text-xs text-gray-400">{t('staffProfile.perHour', '/ hora')}</span>
            </div>
          </Card>
        )}
      </div>
    </div>
  )
}

// ── Tab: ILUO ────────────────────────────────────────────────────────────────

function TabIluo({ staffId }: { staffId: string }) {
  const { t } = useTranslation()

  // Matrix ILUO (rrhh.iluo_matrix via skill_categories)
  const { data: matrix = [], isLoading: loadingMatrix } = useQuery<IluoMatrixRow[]>({
    queryKey: ['iluo-matrix', staffId],
    queryFn: () => api.get(`/rrhh/iluo/${staffId}`).then(r => r.data),
    enabled: !!staffId,
  })

  // Qualifications per fase (rrhh.iluo_qualifications)
  const { data: quals = [], isLoading: loadingQuals } = useStaffIluoQualifications(staffId)

  const isLoading = loadingMatrix || loadingQuals

  // Group matrix by category
  const byCategory = (matrix as IluoMatrixRow[]).reduce<Record<string, IluoMatrixRow[]>>((acc, row) => {
    const cat = row.category || t('staffProfile.iluoOther', 'Altres')
    if (!acc[cat]) acc[cat] = []
    acc[cat].push(row)
    return acc
  }, {})

  type QualRow = {
    phase_type_id: string; phase_name: string | null; phase_code: string;
    level: string; required_level: string | null; is_sufficient: boolean; notes: string | null;
  }

  const ILUO_LEGEND = [
    { level: 'I', label: t('staffProfile.iluoI', 'Instrucció'), color: 'bg-gray-400 text-black' },
    { level: 'L', label: t('staffProfile.iluoL', 'Lliure amb supervisió'), color: 'bg-yellow-400 text-black' },
    { level: 'U', label: t('staffProfile.iluoU', 'Autònom'), color: 'bg-green-500 text-white' },
    { level: 'O', label: t('staffProfile.iluoO', "Pot ensenyar"), color: 'bg-amber-400 text-black' },
  ]

  return (
    <div className="space-y-5">
      {/* Legend */}
      <div className="flex flex-wrap gap-3">
        {ILUO_LEGEND.map(({ level, label, color }) => (
          <span key={level} className="flex items-center gap-2 text-xs text-gray-600">
            <span className={`inline-flex items-center justify-center w-6 h-6 rounded-full text-xs font-bold ${color}`}>{level}</span>
            {label}
          </span>
        ))}
      </div>

      {isLoading ? <Spinner /> : (
        <>
          {/* Habilitats ILUO (skill categories) */}
          {Object.keys(byCategory).length > 0 && (
            <Card title={t('staffProfile.iluoSkills', 'Habilitats per categoria')}>
              <div className="space-y-4">
                {Object.entries(byCategory).map(([cat, rows]) => (
                  <div key={cat}>
                    <h4 className="text-xs font-semibold text-gray-500 uppercase tracking-wide mb-2">{cat}</h4>
                    <div className="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-4 gap-2">
                      {rows.map(row => (
                        <div key={row.id} className="flex items-center gap-2 p-2 rounded-lg bg-gray-50 border border-gray-100">
                          <IluoBadge level={row.iluo_level} active />
                          <div className="min-w-0">
                            <p className="text-xs font-medium text-gray-700 truncate">{row.skill_name}</p>
                            <p className="text-[10px] text-gray-400">{row.skill_code}</p>
                            {row.certified_at && (
                              <p className="text-[10px] text-gray-300">{fmtDate(row.certified_at)}</p>
                            )}
                          </div>
                        </div>
                      ))}
                    </div>
                  </div>
                ))}
              </div>
            </Card>
          )}

          {/* Qualificacions per fase de producció */}
          {(quals as QualRow[]).length > 0 && (
            <Card title={t('staffProfile.iluoByPhase', 'Qualificacions per fase de producció')}>
              <div className="overflow-x-auto">
                <table className="w-full text-sm">
                  <thead>
                    <tr className="border-b border-gray-100 bg-gray-50/50">
                      <th className="text-left px-4 py-3 font-semibold text-gray-600 text-xs">{t('staffProfile.phaseType', 'Fase')}</th>
                      <th className="text-center px-3 py-3 font-semibold text-gray-600 text-xs">{t('staffProfile.currentLevel', 'Nivell actual')}</th>
                      <th className="text-center px-3 py-3 font-semibold text-gray-600 text-xs">{t('staffProfile.required', 'Requerit')}</th>
                      <th className="text-center px-3 py-3 font-semibold text-gray-600 text-xs">{t('common.status', 'Estat')}</th>
                      <th className="text-left px-3 py-3 font-semibold text-gray-600 text-xs">{t('common.notes', 'Notes')}</th>
                    </tr>
                  </thead>
                  <tbody>
                    {(quals as QualRow[]).map(q => (
                      <tr key={q.phase_type_id} className="border-b border-gray-50 hover:bg-gray-50/30 transition-colors">
                        <td className="px-4 py-3">
                          <p className="font-medium text-gray-800 text-sm">{q.phase_name ?? q.phase_type_id}</p>
                          <p className="text-[11px] text-gray-400">{q.phase_code}</p>
                        </td>
                        <td className="px-3 py-3 text-center"><IluoBadge level={q.level} active /></td>
                        <td className="px-3 py-3 text-center">
                          {q.required_level
                            ? <IluoBadge level={q.required_level} active />
                            : <span className="text-gray-400 text-xs">—</span>
                          }
                        </td>
                        <td className="px-3 py-3 text-center">
                          {q.is_sufficient
                            ? <span className="inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-[11px] font-medium bg-green-100 text-green-700"><CheckCircle size={11} /> {t('staffProfile.sufficient', 'Suficient')}</span>
                            : <span className="inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-[11px] font-medium bg-red-100 text-red-700"><AlertTriangle size={11} /> {t('staffProfile.insufficient', 'Insuficient')}</span>
                          }
                        </td>
                        <td className="px-3 py-3 text-xs text-gray-500">{q.notes ?? '—'}</td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            </Card>
          )}

          {(matrix as IluoMatrixRow[]).length === 0 && (quals as QualRow[]).length === 0 && (
            <EmptyState icon={BookOpen} text={t('staffProfile.noIluo', 'Sense dades ILUO registrades')} />
          )}
        </>
      )}
    </div>
  )
}

// ── Tab: Salari ───────────────────────────────────────────────────────────────

function TabSalari({ staffId }: { staffId: string }) {
  const { t } = useTranslation()

  const { data: allBreakdowns = [], isLoading } = useQuery<SalaryRow[]>({
    queryKey: ['salary-breakdown'],
    queryFn: () => api.get('/rrhh/salary-breakdown').then(r => r.data),
  })

  const row = (allBreakdowns as SalaryRow[]).find(r => r.id === staffId)

  // Also try individual calculation endpoint (L5 restricted, may fail gracefully)
  const { data: calc } = useQuery({
    queryKey: ['staff-salary-calc', staffId],
    queryFn: () => api.get(`/rrhh/staff/${staffId}/salary-calculation`).then(r => r.data).catch(() => null),
    enabled: !!staffId,
  })

  if (isLoading) return <Spinner />

  if (!row) {
    return <EmptyState icon={DollarSign} text={t('staffProfile.noSalaryData', 'Sense dades de salari (accés restringit o sense assignació)')} />
  }

  const SalaryLine = ({ label, value, bold }: { label: string; value: number | string | null | undefined; bold?: boolean }) => (
    <div className={`flex items-center justify-between py-2.5 border-b border-gray-50 last:border-0 ${bold ? 'font-semibold' : ''}`}>
      <span className="text-sm text-gray-600">{label}</span>
      <span className={`text-sm ${bold ? 'text-gray-900' : 'text-gray-700'}`}>{fmtEur(value)}</span>
    </div>
  )

  return (
    <div className="grid grid-cols-1 lg:grid-cols-2 gap-5">
      <Card title={t('staffProfile.salaryBreakdown', 'Desglose salarial anual')}>
        <SalaryLine label={t('staffProfile.baseSalary', 'Salari base anual')} value={row.base_salary_annual_eur} />
        <SalaryLine label={t('staffProfile.extraPayments', 'Pagues extres')} value={row.extra_payments_eur} />
        <SalaryLine label={t('staffProfile.transportPlus', 'Plus transport')} value={row.transport_plus_eur} />
        <SalaryLine label={t('staffProfile.voluntaryImprovement', 'Millora voluntària')} value={row.voluntary_improvement_eur} />
        <SalaryLine label={t('staffProfile.totalAnnual', 'Total anual brut')} value={row.total_annual_eur} bold />
        <SalaryLine label={t('staffProfile.monthly', 'Mensual brut aprox.')} value={row.monthly_eur} bold />
        {row.effective_from && (
          <div className="mt-3 text-xs text-gray-400">
            {t('staffProfile.convenioValid', 'Conveni vigent')}:&nbsp;
            {fmtDate(row.effective_from)}
            {row.effective_to ? ` – ${fmtDate(row.effective_to)}` : ` – ${t('staffProfile.present', 'actualitat')}`}
          </div>
        )}
      </Card>

      {calc && (
        <Card title={t('staffProfile.salaryCalc', 'Càlcul personalitzat amb antiguitat')}>
          {Object.entries(calc as Record<string, unknown>).map(([k, v]) => (
            <div key={k} className="flex items-center justify-between py-2 border-b border-gray-50 last:border-0">
              <span className="text-xs text-gray-500 capitalize">{k.replace(/_/g, ' ')}</span>
              <span className="text-sm text-gray-700">{typeof v === 'number' ? fmtEur(v) : String(v ?? '—')}</span>
            </div>
          ))}
        </Card>
      )}
    </div>
  )
}

// ── Tab: Historial ─────────────────────────────────────────────────────────────

function TabHistorial({ staffId }: { staffId: string }) {
  const { t } = useTranslation()

  const { data: history = [], isLoading } = useQuery<PhaseHistoryRow[]>({
    queryKey: ['staff-phase-history', staffId],
    queryFn: () => api.get(`/rrhh/staff/${staffId}/phase-history`, { params: { limit: 30 } }).then(r => r.data),
    enabled: !!staffId,
  })

  const { data: badges = [] } = useQuery({
    queryKey: ['staff-badges', staffId],
    queryFn: () => api.get(`/rrhh/badges/staff/${staffId}`).then(r => r.data).catch(() => []),
    enabled: !!staffId,
  })

  if (isLoading) return <Spinner />

  type BadgeRow = { badge_name: string; category: string; awarded_at: string; points: number }

  return (
    <div className="space-y-5">
      {/* Badges */}
      {(badges as BadgeRow[]).length > 0 && (
        <Card title={t('staffProfile.badgesEarned', 'Badges obtinguts')}>
          <div className="flex flex-wrap gap-2">
            {(badges as BadgeRow[]).map((b, i) => (
              <div key={i} className="flex items-center gap-2 px-3 py-1.5 rounded-full bg-amber-50 border border-amber-200">
                <Award size={13} className="text-amber-500" />
                <span className="text-xs font-medium text-amber-700">{b.badge_name}</span>
                {b.points > 0 && <span className="text-[10px] text-amber-500">+{b.points}pts</span>}
              </div>
            ))}
          </div>
        </Card>
      )}

      {/* Phase history */}
      <Card title={t('staffProfile.recentPhases', 'Últimes fases completades')}>
        {(history as PhaseHistoryRow[]).length === 0 ? (
          <EmptyState icon={History} text={t('staffProfile.noHistory', 'Sense activitat registrada')} />
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="border-b border-gray-100 bg-gray-50/50">
                  <th className="text-left px-4 py-3 font-semibold text-gray-600 text-xs">{t('staffProfile.phase', 'Fase')}</th>
                  <th className="text-left px-3 py-3 font-semibold text-gray-600 text-xs">{t('staffProfile.manufacturingOrder', 'OF')}</th>
                  <th className="text-left px-3 py-3 font-semibold text-gray-600 text-xs">{t('staffProfile.completedAt', 'Completada')}</th>
                  <th className="text-right px-3 py-3 font-semibold text-gray-600 text-xs">{t('staffProfile.duration', 'Durada')}</th>
                  <th className="text-right px-3 py-3 font-semibold text-gray-600 text-xs">{t('staffProfile.laborCost', 'Cost laboral')}</th>
                </tr>
              </thead>
              <tbody>
                {(history as PhaseHistoryRow[]).map(h => (
                  <tr key={h.id} className="border-b border-gray-50 hover:bg-gray-50/30 transition-colors">
                    <td className="px-4 py-3">
                      <p className="font-medium text-gray-800">{h.phase_name ?? '—'}</p>
                    </td>
                    <td className="px-3 py-3">
                      {h.manufacturing_order_id
                        ? <EntityLink type="manufacturing-order" id={h.manufacturing_order_id} label={h.of_number ?? h.manufacturing_order_id.slice(0, 8)} />
                        : <span className="text-gray-400 text-xs">—</span>
                      }
                    </td>
                    <td className="px-3 py-3 text-xs text-gray-500">{fmtDate(h.completed_at)}</td>
                    <td className="px-3 py-3 text-right text-xs">
                      <span className="flex items-center justify-end gap-1 text-gray-600">
                        <Clock size={11} />
                        {fmtMins(h.duration_minutes)}
                      </span>
                    </td>
                    <td className="px-3 py-3 text-right text-xs text-gray-600">{fmtEur(h.labor_cost_eur)}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </Card>
    </div>
  )
}

// ── Main Component ────────────────────────────────────────────────────────────

export default function StaffProfile() {
  const { t } = useTranslation()
  const { id } = useParams<{ id: string }>()
  const navigate = useNavigate()
  const [activeTab, setActiveTab] = useState<Tab>('general')

  const { data: staff, isLoading, isError } = useStaff(id ?? '')

  const tabs: { id: Tab; label: string; icon: React.ComponentType<Record<string, unknown>> }[] = [
    { id: 'general', label: t('staffProfile.tabGeneral', 'General'), icon: User },
    { id: 'iluo', label: t('staffProfile.tabIluo', 'ILUO'), icon: BookOpen },
    { id: 'salari', label: t('staffProfile.tabSalari', 'Salari'), icon: DollarSign },
    { id: 'historial', label: t('staffProfile.tabHistorial', 'Historial'), icon: History },
  ]

  if (isLoading) return <Spinner />

  if (isError || !staff) {
    return (
      <div className="flex flex-col items-center gap-4 py-24 text-gray-400">
        <AlertTriangle size={40} className="opacity-50" />
        <p className="text-sm">{t('staffProfile.notFound', 'Col·laborador no trobat')}</p>
        <button
          onClick={() => navigate('/rrhh')}
          className="text-paver-blue text-sm hover:underline"
        >
          {t('staffProfile.backToRrhh', 'Tornar a RRHH')}
        </button>
      </div>
    )
  }

  const staffData = staff as Record<string, unknown>
  const fullName = `${staffData.first_name ?? ''} ${staffData.last_name ?? ''}`.trim()

  return (
    <div className="max-w-7xl mx-auto px-4 py-6 space-y-5">
      {/* Breadcrumb / back */}
      <nav className="flex items-center gap-2 text-sm text-gray-400">
        <Link to="/rrhh" className="hover:text-paver-blue transition-colors">RRHH</Link>
        <ChevronRight size={14} />
        <span className="text-gray-700 font-medium">{fullName}</span>
      </nav>

      {/* Header card */}
      <div className="bg-white rounded-2xl border border-gray-100 shadow-sm p-6 flex flex-col sm:flex-row gap-5 items-start sm:items-center">
        {/* Avatar placeholder */}
        <div className="w-20 h-20 rounded-2xl bg-gradient-to-br from-paver-blue/20 to-paver-blue/10 flex items-center justify-center shrink-0">
          <span className="text-2xl font-bold text-paver-blue">
            {(staffData.first_name as string ?? '?')[0]}{(staffData.last_name as string ?? '')[0]}
          </span>
        </div>

        <div className="flex-1 min-w-0">
          <div className="flex flex-wrap items-center gap-3 mb-1">
            <h1 className="text-xl font-bold text-gray-900">{fullName}</h1>
            {!!staffData.is_external && (
              <span className="px-2 py-0.5 rounded-full bg-yellow-100 text-yellow-700 text-xs font-medium">
                {t('staffProfile.external', 'Extern')}
              </span>
            )}
            {!!(staffData.group_code as string) && (
              <span className={`px-3 py-1 rounded-full text-sm font-bold ${GP_COLORS[staffData.group_code as string] ?? 'bg-gray-100 text-gray-700'}`}>
                {staffData.group_code as string}
              </span>
            )}
          </div>
          <p className="text-sm text-gray-500">{staffData.job_title as string ?? '—'}</p>
          <div className="flex flex-wrap gap-4 mt-2 text-xs text-gray-400">
            <span className="flex items-center gap-1.5">
              <Hash size={12} />
              {staffData.employee_code as string}
            </span>
            {!!(staffData.company_name as string) && (
              <span className="flex items-center gap-1.5">
                <Building2 size={12} />
                {staffData.company_name as string}
              </span>
            )}
            {!!(staffData.department_name as string) && (
              <span className="flex items-center gap-1.5">
                <Briefcase size={12} />
                {staffData.department_name as string}
              </span>
            )}
            {!!(staffData.hire_date as string) && (
              <span className="flex items-center gap-1.5">
                <Calendar size={12} />
                {fmtDate(staffData.hire_date as string)}
              </span>
            )}
          </div>
        </div>

        <button
          type="button"
          onClick={() => navigate(-1)}
          className="flex items-center gap-1.5 px-3 py-2 text-sm text-gray-500 hover:text-gray-700 border border-gray-200 rounded-lg hover:bg-gray-50 transition-colors"
        >
          <ArrowLeft size={15} />
          {t('common.back', 'Tornar')}
        </button>
      </div>

      {/* Tab bar */}
      <div className="flex gap-1 border-b border-gray-200 overflow-x-auto">
        {tabs.map(tab => (
          <TabButton
            key={tab.id}
            active={activeTab === tab.id}
            label={tab.label}
            onClick={() => setActiveTab(tab.id)}
          />
        ))}
      </div>

      {/* Tab content */}
      <div className="pb-10">
        {activeTab === 'general' && <TabGeneral staff={staffData} />}
        {activeTab === 'iluo' && <TabIluo staffId={id ?? ''} />}
        {activeTab === 'salari' && <TabSalari staffId={id ?? ''} />}
        {activeTab === 'historial' && <TabHistorial staffId={id ?? ''} />}
      </div>
    </div>
  )
}
