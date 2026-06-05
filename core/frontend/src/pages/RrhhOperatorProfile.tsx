/**
 * RrhhOperatorProfile.tsx - Perfil completo de operario
 *
 * Accesible desde /rrhh/operator/:id
 * 8 tabs: General, ILUO, Badges, Fatiga (IFC), Asignaciones, Formacion, CHR, Historial Fases
 */
import { useState, useEffect } from 'react'
import { useParams, useNavigate } from 'react-router-dom'
import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query'
import { useTranslation } from 'react-i18next'
import api, { interCompany } from '../services/api'
import {
  rrhhBadges,
  rrhhIluoQualifications,
  rrhhFatigue,
  rrhhIFC,
  rrhhStaffAssignments,
  rrhhOnboardingTasks,
} from '../services/api'
import {
  User, Award, BookOpen, Activity, ArrowRightLeft, GraduationCap,
  Mail, Building2, Shield, Briefcase, Hash, ChevronRight,
  AlertTriangle, CheckCircle, Clock, Star, DollarSign, CalendarDays,
  Plus, X as XIcon, Edit2, TrendingUp, TrendingDown, Minus,
} from 'lucide-react'
import { clsx } from 'clsx'
import EntityLink from '../components/ui/EntityLink'
import { PageHeader } from '../components/ui/PageHeader'
import { GoToMaster } from '../components/ui/DropdownActions'
import { EmptyDropdownNotice } from '../components/ui/EmptyDropdownNotice'
import { IluoBadge, badgeCategoryColors, ifcRiskColors, taskTypeLabels } from './rrhh/shared'
// Pilar 2 Zero-Typing — §1.1 staff↔caja↔cupula
// Sonnet Z01 (paralelo) crea MasterDataSelect.
import MasterDataSelect from '../components/ui/MasterDataSelect'

// ---------- Types ----------
interface StaffDetail {
  id: string
  first_name: string
  last_name: string
  nombre_completo: string
  email: string
  employee_code: string
  job_title: string
  company_id: number
  company_name: string
  department_name: string | null
  security_level: number
  iluo_max: string | null
  fatigue_status: string
  pgo_score: string | null
  total_hours: number | null
  chr_individual: number | null
}

interface IluoQualification {
  id: string
  phase_type_id: string
  phase_name: string        // nombre correcto devuelto por el backend
  phase_code: string
  iluo_level: string        // campo real del backend
  required_level: string | null
  is_sufficient: number     // 0 o 1 desde SQL
  certified_at: string | null
  expiry_date: string | null
  is_expired: number        // 0 o 1
  notes: string | null
  is_active: number
}

interface IFCRecord {
  staff_id: string
  record_date: string
  ifc_score: number
  ifc_risk_level: string
  cognitive_load: number
  physical_load: number
  hours_worked: number
  sensors_active: number
  nombre_completo: string
}

interface BadgeRecord {
  id: string
  badge_name: string
  badge_category: string
  badge_description: string | null
  awarded_at: string
  awarded_by_name: string | null
  reason: string | null
}

interface FatigueData {
  risk_level: string
  fatigue_index: number
  hours_today: number
  hours_week: number
  consecutive_days: number
  last_break_minutes: number | null
  alerts: string[]
}

interface Assignment {
  id: string
  // nombres legacy (por si el endpoint antiguo los devuelve)
  source_company_name?: string
  target_company_name?: string
  // campos del nuevo endpoint /rrhh/staff-assignments
  home_company_id?: string
  home_company_name?: string
  working_company_id?: string
  working_company_name?: string
  start_date: string
  end_date: string | null
  assignment_type: string
  reason?: string | null
  is_active?: boolean
  approved_by_name?: string | null
  status?: string
}

interface TrainingRecord {
  id: string
  training_type: string
  title: string
  status: string
  scheduled_date: string | null
  completed_date: string | null
  hours: number | null
}

// ---------- Tab definitions ----------
type TabId = 'general' | 'iluo' | 'badges' | 'fatiga' | 'asignaciones' | 'formacion' | 'chr' | 'historial'

const tabDefs: { id: TabId; labelKey: string; fallback: string; icon: React.ComponentType<{ className?: string }> }[] = [
  { id: 'general', labelKey: 'rrhh.profile.general', fallback: 'General', icon: User },
  { id: 'iluo', labelKey: 'rrhh.profile.iluo', fallback: 'ILUO', icon: BookOpen },
  { id: 'badges', labelKey: 'rrhh.profile.badges', fallback: 'Badges', icon: Award },
  { id: 'fatiga', labelKey: 'rrhh.profile.fatigue', fallback: 'Fatiga (IFC)', icon: Activity },
  { id: 'asignaciones', labelKey: 'rrhh.profile.assignments', fallback: 'Asignaciones', icon: ArrowRightLeft },
  { id: 'formacion', labelKey: 'rrhh.profile.training', fallback: 'Formación', icon: GraduationCap },
  { id: 'chr', labelKey: 'rrhh.profile.chr', fallback: 'CHR', icon: Briefcase },
  { id: 'historial', labelKey: 'rrhh.profile.history', fallback: 'Historial Fases', icon: Clock },
]

// ---------- Helpers ----------
function fmtDate(d: string | null | undefined): string {
  if (!d) return '-'
  try {
    return new Date(d).toLocaleDateString('es-ES', { day: '2-digit', month: '2-digit', year: 'numeric' })
  } catch {
    return d
  }
}

function SectionCard({ title, children, className }: { title: string; children: React.ReactNode; className?: string }) {
  return (
    <div className={clsx('bg-gray-800/50 border border-gray-700/50 rounded-xl p-5', className)}>
      <h3 className="text-sm font-semibold text-[#c8a96e] uppercase tracking-wider mb-4">{title}</h3>
      {children}
    </div>
  )
}


function InfoRow({ label, value, icon: Icon }: { label: string; value: React.ReactNode; icon?: React.ComponentType<{ className?: string }> }) {
  return (
    <div className="flex items-center gap-3 py-2 border-b border-gray-700/30 last:border-0">
      {Icon && <Icon className="w-4 h-4 text-gray-500 dark:text-gray-400 flex-shrink-0" />}
      <span className="text-sm text-gray-500 dark:text-gray-400 w-36 flex-shrink-0">{label}</span>
      <span className="text-sm text-gray-200">{value ?? '-'}</span>
    </div>
  )
}

function EmptyState({ text }: { text: string }) {
  return (
    <div className="text-center py-12 text-gray-600 dark:text-gray-300">
      <p className="text-sm">{text}</p>
    </div>
  )
}

// ---------- Tab: General ----------
function TabGeneral({ staff }: { staff: StaffDetail }) {
  const { t } = useTranslation()
  return (
    <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
      <SectionCard title={t('rrhhProfile.personalData', 'Datos personales')}>
        <div className="flex items-center gap-4 mb-6">
          <div className="w-16 h-16 rounded-full bg-gray-700 flex items-center justify-center text-2xl font-bold text-[#c8a96e]">
            {staff.first_name?.charAt(0)}{staff.last_name?.charAt(0)}
          </div>
          <div>
            <h2 className="text-lg font-semibold text-white">{staff.nombre_completo}</h2>
            <p className="text-sm text-gray-500 dark:text-gray-400">{staff.job_title || '-'}</p>
          </div>
        </div>
        <InfoRow icon={Mail} label={t('rrhhProfile.email', 'Email')} value={staff.email} />
        <InfoRow icon={Hash} label={t('rrhhProfile.employeeCode', 'Código empleado')} value={staff.employee_code} />
        <InfoRow icon={Building2} label={t('rrhhProfile.company', 'Empresa')} value={staff.company_name} />
        <InfoRow icon={Briefcase} label={t('rrhhProfile.department', 'Departamento')} value={staff.department_name} />
        <InfoRow icon={Shield} label={t('rrhhProfile.securityLevel', 'Nivel seguridad')} value={
          <span className={clsx(
            'px-2 py-0.5 rounded text-xs font-medium',
            staff.security_level >= 4 ? 'bg-red-500/20 text-red-300' :
            staff.security_level >= 3 ? 'bg-yellow-500/20 text-yellow-300' :
            'bg-blue-500/20 text-blue-300'
          )}>
            {t('rrhhProfile.level', 'Nivel')} {staff.security_level}
          </span>
        } />
      </SectionCard>

      <SectionCard title={t('rrhhProfile.indicators', 'Indicadores')}>
        <InfoRow icon={Star} label={t('rrhhProfile.iluoMax', 'ILUO Maximo')} value={
          staff.iluo_max ? <IluoBadge level={staff.iluo_max} active /> : '-'
        } />
        <InfoRow icon={Activity} label={t('rrhhProfile.fatigueStatus', 'Estado fatiga')} value={
          <span className={clsx(
            'px-2 py-0.5 rounded text-xs font-medium',
            ifcRiskColors[staff.fatigue_status] || 'bg-gray-100 text-gray-700'
          )}>
            {staff.fatigue_status || 'N/A'}
          </span>
        } />
        <InfoRow label={t('rrhhProfile.pgoScore', 'PGO Score')} value={staff.pgo_score ?? '-'} />
        <InfoRow label={t('rrhhProfile.totalHours', 'Horas totales')} value={staff.total_hours != null ? `${Number(staff.total_hours).toFixed(1)}h` : '-'} />
        <InfoRow label={t('rrhhProfile.chrIndividual', 'CHR Individual')} value={staff.chr_individual != null ? `${Number(staff.chr_individual).toFixed(2)} EUR/h` : '-'} />
      </SectionCard>
    </div>
  )
}

// ---------- Tab: ILUO ----------
const ILUO_LEVELS = ['I', 'L', 'U', 'O'] as const
type IluoLevel = typeof ILUO_LEVELS[number]

const ILUO_LEVEL_LABELS: Record<string, string> = {
  I: 'I — Iniciado',
  L: 'L — Aprendiz',
  U: 'U — Competente',
  O: 'O — Experto',
}

function IluoGauge({ level }: { level: string }) {
  const rank = level === 'O' ? 4 : level === 'U' ? 3 : level === 'L' ? 2 : level === 'I' ? 1 : 0
  const colorAt = (idx: number) => {
    if (idx >= rank) return 'bg-gray-700 text-gray-600'
    if (idx === 3) return 'bg-amber-400 text-black'
    if (idx === 2) return 'bg-green-500 text-white'
    if (idx === 1) return 'bg-yellow-400 text-black'
    return 'bg-gray-400 text-black'
  }
  return (
    <div className="flex items-center gap-0.5">
      {ILUO_LEVELS.map((l, idx) => (
        <div
          key={l}
          className={clsx('w-5 h-5 rounded-sm text-[10px] font-bold flex items-center justify-center', colorAt(idx))}
        >
          {l}
        </div>
      ))}
    </div>
  )
}

function TabIluo({ staffId }: { staffId: string }) {
  const { t } = useTranslation()
  const qc = useQueryClient()
  const [editingId, setEditingId] = useState<string | null>(null)
  const [editLevel, setEditLevel] = useState<string>('I')
  const [editNotes, setEditNotes] = useState<string>('')
  const [showAddForm, setShowAddForm] = useState(false)
  const [addData, setAddData] = useState({ phase_type_id: '', level: 'I' as IluoLevel, required_level: 'U' as IluoLevel, notes: '' })

  const { data: qualifications = [], isLoading } = useQuery<IluoQualification[]>({
    queryKey: ['iluo-qualifications', staffId],
    queryFn: () => rrhhIluoQualifications.list(staffId),
    enabled: !!staffId,
  })

  const upsertMut = useMutation({
    mutationFn: (data: Record<string, unknown>) => rrhhIluoQualifications.upsert(staffId, data),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['iluo-qualifications', staffId] })
      setEditingId(null)
      setShowAddForm(false)
      setAddData({ phase_type_id: '', level: 'I', required_level: 'U', notes: '' })
    },
  })

  const deleteMut = useMutation({
    mutationFn: (phaseTypeId: string) => rrhhIluoQualifications.delete(staffId, phaseTypeId),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['iluo-qualifications', staffId] }),
  })

  const handleUpdate = (q: IluoQualification) => {
    upsertMut.mutate({
      staff_id: staffId,
      phase_type_id: q.phase_type_id,
      level: editLevel,
      required_level: q.required_level ?? undefined,
      notes: editNotes || undefined,
    })
  }

  const startEdit = (q: IluoQualification) => {
    setEditingId(q.phase_type_id)
    setEditLevel(q.iluo_level)
    setEditNotes(q.notes ?? '')
  }

  if (isLoading) return <TabSpinner />

  // Conteo por nivel
  const counts: Record<string, number> = {}
  for (const q of qualifications) { counts[q.iluo_level] = (counts[q.iluo_level] ?? 0) + 1 }

  return (
    <div className="space-y-5">
      {/* Resumen visual por nivel */}
      <div className="grid grid-cols-4 gap-3">
        {ILUO_LEVELS.map(lvl => {
          const colorMap: Record<string, string> = {
            I: 'border-gray-600/50 text-gray-300',
            L: 'border-yellow-500/30 text-yellow-300',
            U: 'border-green-500/30 text-green-300',
            O: 'border-amber-500/30 text-amber-300',
          }
          const bgMap: Record<string, string> = {
            I: 'bg-gray-500/10',
            L: 'bg-yellow-500/10',
            U: 'bg-green-500/10',
            O: 'bg-amber-500/10',
          }
          return (
            <div key={lvl} className={clsx('border rounded-xl p-4 text-center', colorMap[lvl], bgMap[lvl])}>
              <p className="text-3xl font-bold">{counts[lvl] ?? 0}</p>
              <div className="flex justify-center mt-2">
                <IluoBadge level={lvl} active />
              </div>
              <p className="text-xs mt-1 text-gray-600 dark:text-gray-300 uppercase tracking-wider">
                {ILUO_LEVEL_LABELS[lvl]?.split(' — ')[1] ?? lvl}
              </p>
            </div>
          )
        })}
      </div>

      <SectionCard title={t('rrhhProfile.iluoMatrix', 'Matriz ILUO — Cualificaciones por Fase')}>
        <div className="flex justify-end mb-3">
          <button
            onClick={() => setShowAddForm(v => !v)}
            className="flex items-center gap-1.5 px-3 py-1.5 bg-blue-600 hover:bg-blue-700 text-white text-xs font-medium rounded-lg"
          >
            <Plus className="w-3.5 h-3.5" />
            {t('rrhhProfile.certifyPhase', 'Certificar fase')}
          </button>
        </div>

        {showAddForm && (
          <div className="mb-4 p-4 bg-gray-800/70 border border-gray-700 rounded-xl space-y-3">
            <p className="text-xs font-semibold text-[#c8a96e] uppercase tracking-wider">
              {t('rrhhProfile.newCertification', 'Nueva certificación')}
            </p>
            <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-3">
              <div>
                <label className="block text-xs text-gray-500 dark:text-gray-400 mb-1">{t('rrhhProfile.phaseTypeId', 'Tipo de fase')}</label>
                {/* Pilar 2 Zero-Typing: ANTES <input text libre "UUID del tipo de fase">
                    catastrofico (operario debe copiar UUID). AHORA MasterDataSelect. */}
                <MasterDataSelect
                  endpoint="phase_types"
                  value={addData.phase_type_id}
                  onChange={(id) => setAddData(d => ({ ...d, phase_type_id: id == null ? '' : String(id) }))}
                  placeholder={t('rrhhProfile.phaseTypePlaceholder', 'Selecciona fase')}
                  required
                  data-testid="rrhh-phase-type"
                />
              </div>
              <div>
                <label className="block text-xs text-gray-500 dark:text-gray-400 mb-1">{t('rrhhProfile.level', 'Nivel alcanzado')}</label>
                <select
                  className="w-full bg-gray-700 border border-gray-600 rounded px-2 py-1.5 text-sm text-white focus:border-blue-500 focus:outline-none"
                  value={addData.level}
                  onChange={e => setAddData(d => ({ ...d, level: e.target.value as IluoLevel }))}
                >
                  {ILUO_LEVELS.map(l => <option key={l} value={l}>{ILUO_LEVEL_LABELS[l]}</option>)}
                </select>
              </div>
              <div>
                <label className="block text-xs text-gray-500 dark:text-gray-400 mb-1">{t('rrhhProfile.requiredLevel', 'Nivel requerido')}</label>
                <select
                  className="w-full bg-gray-700 border border-gray-600 rounded px-2 py-1.5 text-sm text-white focus:border-blue-500 focus:outline-none"
                  value={addData.required_level}
                  onChange={e => setAddData(d => ({ ...d, required_level: e.target.value as IluoLevel }))}
                >
                  {ILUO_LEVELS.map(l => <option key={l} value={l}>{ILUO_LEVEL_LABELS[l]}</option>)}
                </select>
              </div>
              <div>
                <label className="block text-xs text-gray-500 dark:text-gray-400 mb-1">{t('common.notes', 'Notas')}</label>
                <input
                  className="w-full bg-gray-700 border border-gray-600 rounded px-2 py-1.5 text-sm text-white placeholder-gray-500 focus:border-blue-500 focus:outline-none"
                  placeholder={t('common.optional', 'Opcional')}
                  value={addData.notes}
                  onChange={e => setAddData(d => ({ ...d, notes: e.target.value }))}
                />
              </div>
            </div>
            <div className="flex gap-2">
              <button
                onClick={() => upsertMut.mutate({
                  staff_id: staffId,
                  phase_type_id: addData.phase_type_id,
                  level: addData.level,
                  required_level: addData.required_level,
                  notes: addData.notes || undefined,
                })}
                disabled={upsertMut.isPending || !addData.phase_type_id}
                className="px-4 py-1.5 bg-green-600 hover:bg-green-700 disabled:opacity-50 text-white text-sm rounded-lg"
              >
                {upsertMut.isPending ? t('common.saving', 'Guardando...') : t('common.save', 'Guardar')}
              </button>
              <button
                onClick={() => setShowAddForm(false)}
                className="px-4 py-1.5 border border-gray-600 text-gray-300 hover:bg-gray-700 text-sm rounded-lg"
              >
                {t('common.cancel', 'Cancelar')}
              </button>
            </div>
          </div>
        )}

        {qualifications.length === 0 ? (
          <EmptyState text={t('rrhhProfile.noIluoQualifications', 'Sin cualificaciones ILUO registradas')} />
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="border-b border-gray-700">
                  <th className="text-left py-2 px-3 text-gray-500 dark:text-gray-400 font-medium">{t('rrhhProfile.phaseType', 'Fase')}</th>
                  <th className="text-center py-2 px-3 text-gray-500 dark:text-gray-400 font-medium">{t('rrhhProfile.progress', 'Progreso')}</th>
                  <th className="text-center py-2 px-3 text-gray-500 dark:text-gray-400 font-medium">{t('rrhhProfile.level', 'Nivel')}</th>
                  <th className="text-center py-2 px-3 text-gray-500 dark:text-gray-400 font-medium">{t('rrhhProfile.required', 'Requerido')}</th>
                  <th className="text-center py-2 px-3 text-gray-500 dark:text-gray-400 font-medium">{t('rrhhProfile.status', 'Estado')}</th>
                  <th className="text-left py-2 px-3 text-gray-500 dark:text-gray-400 font-medium">{t('rrhhProfile.certified', 'Cert.')}</th>
                  <th className="text-left py-2 px-3 text-gray-500 dark:text-gray-400 font-medium">{t('rrhhProfile.expiry', 'Caducidad')}</th>
                  <th className="text-right py-2 px-3 text-gray-500 dark:text-gray-400 font-medium" />
                </tr>
              </thead>
              <tbody>
                {qualifications.map((q) => (
                  <tr key={q.phase_type_id} className="border-b border-gray-700/30 hover:bg-gray-700/20">
                    <td className="py-2 px-3">
                      <p className="text-gray-200 font-medium">{q.phase_name ?? q.phase_type_id}</p>
                      <p className="text-xs text-gray-600 dark:text-gray-300">{q.phase_code}</p>
                    </td>
                    <td className="py-2 px-3">
                      <IluoGauge level={q.iluo_level} />
                    </td>
                    <td className="py-2 px-3 text-center">
                      {editingId === q.phase_type_id ? (
                        <select
                          className="bg-gray-700 border border-gray-600 rounded px-1 py-0.5 text-xs text-white focus:border-blue-500 focus:outline-none"
                          value={editLevel}
                          onChange={e => setEditLevel(e.target.value)}
                        >
                          {ILUO_LEVELS.map(l => <option key={l} value={l}>{l}</option>)}
                        </select>
                      ) : (
                        <IluoBadge level={q.iluo_level} active />
                      )}
                    </td>
                    <td className="py-2 px-3 text-center">
                      {q.required_level ? <IluoBadge level={q.required_level} active /> : <span className="text-gray-600 text-xs">—</span>}
                    </td>
                    <td className="py-2 px-3 text-center">
                      {q.is_sufficient ? (
                        <span className="inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-[11px] font-medium bg-green-500/20 text-green-300">
                          <CheckCircle className="w-3 h-3" /> {t('rrhhProfile.sufficient', 'OK')}
                        </span>
                      ) : (
                        <span className="inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-[11px] font-medium bg-red-500/20 text-red-300">
                          <AlertTriangle className="w-3 h-3" /> {t('rrhhProfile.insufficient', 'Gap')}
                        </span>
                      )}
                    </td>
                    <td className="py-2 px-3 text-gray-500 dark:text-gray-400 text-xs">{fmtDate(q.certified_at)}</td>
                    <td className="py-2 px-3 text-xs">
                      {q.expiry_date ? (
                        <span className={clsx(q.is_expired ? 'text-red-400' : 'text-gray-500 dark:text-gray-400')}>
                          {fmtDate(q.expiry_date)}
                          {Boolean(q.is_expired) && (
                            <span className="ml-1 text-[10px] bg-red-500/20 text-red-300 px-1 rounded">EXP</span>
                          )}
                        </span>
                      ) : (
                        <span className="text-gray-600">—</span>
                      )}
                    </td>
                    <td className="py-2 px-3 text-right">
                      {editingId === q.phase_type_id ? (
                        <div className="flex items-center justify-end gap-1">
                          <input
                            className="w-24 bg-gray-700 border border-gray-600 rounded px-1 py-0.5 text-xs text-white placeholder-gray-500 focus:border-blue-500 focus:outline-none"
                            placeholder={t('rrhhProfile.notePlaceholder')}
                            value={editNotes}
                            onChange={e => setEditNotes(e.target.value)}
                          />
                          <button
                            onClick={() => handleUpdate(q)}
                            disabled={upsertMut.isPending}
                            className="p-1 text-green-400 hover:text-green-300 hover:bg-green-500/10 rounded disabled:opacity-50"
                            title={t('common.save', 'Guardar')}
                          >
                            <CheckCircle className="w-4 h-4" />
                          </button>
                          <button
                            onClick={() => setEditingId(null)}
                            className="p-1 text-gray-500 dark:text-gray-400 hover:text-white hover:bg-gray-700 rounded"
                            title={t('common.cancel', 'Cancelar')}
                          >
                            <XIcon className="w-4 h-4" />
                          </button>
                        </div>
                      ) : (
                        <div className="flex items-center justify-end gap-1">
                          <button
                            onClick={() => startEdit(q)}
                            className="p-1 text-blue-400 hover:text-blue-300 hover:bg-blue-500/10 rounded"
                            title={t('rrhhProfile.certify', 'Actualizar nivel')}
                          >
                            <Edit2 className="w-3.5 h-3.5" />
                          </button>
                          <button
                            onClick={() => deleteMut.mutate(q.phase_type_id)}
                            disabled={deleteMut.isPending}
                            className="p-1 text-red-400 hover:text-red-300 hover:bg-red-500/10 rounded disabled:opacity-50"
                            title={t('common.delete', 'Eliminar')}
                          >
                            <XIcon className="w-3.5 h-3.5" />
                          </button>
                        </div>
                      )}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </SectionCard>
    </div>
  )
}

// ---------- Tab: Badges ----------
function TabBadges({ staffId }: { staffId: string }) {
  const { t } = useTranslation()
  const { data: badges = [], isLoading } = useQuery<BadgeRecord[]>({
    queryKey: ['staff-badges', staffId],
    queryFn: () => rrhhBadges.staffBadges(staffId),
    enabled: !!staffId,
  })

  if (isLoading) return <TabSpinner />
  if (badges.length === 0) return <EmptyState text={t('rrhhProfile.noBadgesEarned', 'Sin badges obtenidos')} />

  return (
    <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
      {badges.map((b) => (
        <div
          key={b.id}
          className="bg-gray-800/50 border border-gray-700/50 rounded-xl p-4 hover:border-[#c8a96e]/30 transition-colors"
        >
          <div className="flex items-start gap-3">
            <div className="w-10 h-10 rounded-full bg-[#c8a96e]/10 flex items-center justify-center flex-shrink-0">
              <Award className="w-5 h-5 text-[#c8a96e]" />
            </div>
            <div className="flex-1 min-w-0">
              <h4 className="text-sm font-semibold text-white truncate">{b.badge_name}</h4>
              <span className={clsx(
                'inline-block mt-1 px-2 py-0.5 rounded text-xs font-medium',
                badgeCategoryColors[b.badge_category] || 'bg-gray-100 text-gray-700'
              )}>
                {b.badge_category}
              </span>
              {b.badge_description && (
                <p className="text-xs text-gray-500 dark:text-gray-400 mt-2 line-clamp-2">{b.badge_description}</p>
              )}
              <div className="mt-2 text-xs text-gray-600 dark:text-gray-300">
                {fmtDate(b.awarded_at)}
                {b.awarded_by_name && <span> &middot; {t('rrhhProfile.awardedBy', 'por')} {b.awarded_by_name}</span>}
              </div>
              {b.reason && (
                <p className="mt-1 text-xs text-gray-500 dark:text-gray-400 italic">"{b.reason}"</p>
              )}
            </div>
          </div>
        </div>
      ))}
    </div>
  )
}

// ---------- IFC gauge visual ----------
function IfcGaugeBar({ score }: { score: number }) {
  const pct = Math.min(100, Math.max(0, score))
  const color = pct >= 75 ? 'bg-red-500' : pct >= 50 ? 'bg-orange-400' : pct >= 25 ? 'bg-yellow-400' : 'bg-green-500'
  return (
    <div className="w-full bg-gray-700 rounded-full h-3 overflow-hidden">
      <div
        className={clsx('h-3 rounded-full transition-all duration-500', color)}
        style={{ width: `${pct}%` }}
      />
    </div>
  )
}

// ---------- Tab: Fatiga (IFC) ----------
function TabFatiga({ staffId }: { staffId: string }) {
  const { t } = useTranslation()
  const { data: fatigue, isLoading } = useQuery<FatigueData>({
    queryKey: ['fatigue-realtime', staffId],
    queryFn: () => rrhhFatigue.realtime(staffId),
    enabled: !!staffId,
  })

  const { data: ifcHistory = [], isLoading: loadingHistory } = useQuery<IFCRecord[]>({
    queryKey: ['ifc-history', staffId],
    queryFn: () => rrhhIFC.byStaff(staffId, 7),
    enabled: !!staffId,
  })

  if (isLoading) return <TabSpinner />

  const riskLevelColor = (risk: string) =>
    risk === 'critical' ? 'text-red-400' :
    risk === 'high' ? 'text-orange-400' :
    risk === 'elevated' ? 'text-yellow-400' : 'text-green-400'

  const riskLevelBg = (risk: string) =>
    risk === 'critical' ? 'bg-red-500/10 border-red-500/30' :
    risk === 'high' ? 'bg-orange-500/10 border-orange-500/30' :
    risk === 'elevated' ? 'bg-yellow-500/10 border-yellow-500/30' :
    'bg-green-500/10 border-green-500/30'

  const riskLabelBg = (risk: string) =>
    risk === 'critical' ? 'bg-red-500/20 text-red-300' :
    risk === 'high' ? 'bg-orange-500/20 text-orange-300' :
    risk === 'elevated' ? 'bg-yellow-500/20 text-yellow-300' :
    'bg-green-500/20 text-green-300'

  return (
    <div className="space-y-6">
      {/* Indice de fatiga prominente */}
      {fatigue ? (
        <>
          <div className={clsx('border rounded-xl p-6', riskLevelBg(fatigue.risk_level))}>
            <div className="flex items-center justify-between mb-4">
              <p className="text-sm text-gray-500 dark:text-gray-400">{t('rrhhProfile.cognitiveIndex', 'Indice de Fatiga Cognitiva (IFC)')}</p>
              <span className={clsx('px-3 py-1 rounded-full text-xs font-bold uppercase', riskLabelBg(fatigue.risk_level))}>
                {fatigue.risk_level}
              </span>
            </div>
            <div className="flex items-end gap-4 mb-3">
              <p className={clsx('text-6xl font-bold', riskLevelColor(fatigue.risk_level))}>
                {typeof fatigue.fatigue_index === 'number' ? fatigue.fatigue_index.toFixed(0) : '-'}
              </p>
              <p className="text-gray-600 dark:text-gray-300 text-sm mb-2">/ 100</p>
            </div>
            <IfcGaugeBar score={typeof fatigue.fatigue_index === 'number' ? fatigue.fatigue_index : 0} />
            <div className="flex justify-between mt-1 text-xs text-gray-600">
              <span>0 — Normal</span>
              <span>25 — Elevado</span>
              <span>50 — Alto</span>
              <span>75 — Crítico</span>
            </div>
          </div>

          <div className="grid grid-cols-2 md:grid-cols-4 gap-4">
            <SectionCard title={t('rrhhProfile.hoursToday', 'Horas hoy')}>
              <p className="text-2xl font-bold text-white">
                {typeof fatigue.hours_today === 'number' ? fatigue.hours_today.toFixed(1) : '-'}
                <span className="text-base text-gray-600 dark:text-gray-300">h</span>
              </p>
            </SectionCard>
            <SectionCard title={t('rrhhProfile.hoursWeek', 'Horas semana')}>
              <p className="text-2xl font-bold text-white">
                {typeof fatigue.hours_week === 'number' ? fatigue.hours_week.toFixed(1) : '-'}
                <span className="text-base text-gray-600 dark:text-gray-300">h</span>
              </p>
            </SectionCard>
            <SectionCard title={t('rrhhProfile.consecutiveDays', 'Días consecutivos')}>
              <p className="text-2xl font-bold text-white">{fatigue.consecutive_days ?? '-'}</p>
            </SectionCard>
            <SectionCard title={t('rrhhProfile.lastBreak', 'Último descanso')}>
              <p className="text-2xl font-bold text-white">
                {fatigue.last_break_minutes != null ? fatigue.last_break_minutes : '-'}
                {fatigue.last_break_minutes != null && <span className="text-base text-gray-600 dark:text-gray-300"> min</span>}
              </p>
            </SectionCard>
          </div>

          {fatigue.alerts && fatigue.alerts.length > 0 && (
            <SectionCard title={t('rrhhProfile.activeAlerts', 'Alertas activas')}>
              <div className="space-y-2">
                {fatigue.alerts.map((alert, i) => (
                  <div key={i} className="flex items-center gap-2 text-sm text-yellow-300">
                    <AlertTriangle className="w-4 h-4 flex-shrink-0" />
                    <span>{alert}</span>
                  </div>
                ))}
              </div>
            </SectionCard>
          )}
        </>
      ) : (
        <div className="bg-gray-800/50 border border-gray-700/50 rounded-xl p-8 text-center">
          <Activity className="w-10 h-10 text-gray-600 mx-auto mb-3" />
          <p className="text-gray-500 dark:text-gray-400 text-sm">{t('rrhhProfile.noFatigueData', 'Sin datos de fatiga en tiempo real')}</p>
        </div>
      )}

      {/* Historial IFC 7 días */}
      <SectionCard title={t('rrhhProfile.ifcHistory7d', 'Historial IFC — últimos 7 días')}>
        {loadingHistory ? (
          <div className="flex justify-center py-6">
            <div className="animate-spin h-6 w-6 border-2 border-[#c8a96e] border-t-transparent rounded-full" />
          </div>
        ) : ifcHistory.length === 0 ? (
          <EmptyState text={t('rrhhProfile.noIfcHistory', 'Sin registros IFC en los últimos 7 días')} />
        ) : (
          <div className="space-y-2">
            {ifcHistory.map((rec, idx) => {
              const prev = ifcHistory[idx + 1]
              const delta = prev ? rec.ifc_score - prev.ifc_score : 0
              return (
                <div key={`${rec.record_date}-${idx}`} className="flex items-center gap-3 py-2 border-b border-gray-700/30 last:border-0">
                  <span className="text-xs text-gray-600 dark:text-gray-300 w-20 flex-shrink-0">{fmtDate(rec.record_date)}</span>
                  <div className="flex-1">
                    <IfcGaugeBar score={rec.ifc_score} />
                  </div>
                  <span className={clsx('text-sm font-bold w-12 text-right', riskLevelColor(rec.ifc_risk_level))}>
                    {rec.ifc_score.toFixed(0)}
                  </span>
                  <span className={clsx('px-2 py-0.5 rounded text-xs font-medium w-16 text-center', riskLabelBg(rec.ifc_risk_level))}>
                    {rec.ifc_risk_level}
                  </span>
                  <span className={clsx('text-xs w-10 text-right flex items-center justify-end gap-0.5',
                    delta > 0 ? 'text-red-400' : delta < 0 ? 'text-green-400' : 'text-gray-600'
                  )}>
                    {delta > 0 ? <TrendingUp className="w-3 h-3" /> : delta < 0 ? <TrendingDown className="w-3 h-3" /> : <Minus className="w-3 h-3" />}
                    {delta !== 0 ? Math.abs(delta).toFixed(0) : ''}
                  </span>
                </div>
              )
            })}
          </div>
        )}
      </SectionCard>
    </div>
  )
}

// ---------- Tab: Asignaciones ----------

const getAssignmentTypeBadge = (t: any) => ({
  permanent:     { label: t('rrhhProfile.permanent', 'Permanente'),   cls: 'bg-purple-500/20 text-purple-300' },
  temporary_pgo: { label: t('rrhhProfile.temporaryPgo', 'PGO Temporal'), cls: 'bg-blue-500/20 text-blue-300' },
  training:      { label: t('rrhhProfile.training', 'Formación'),    cls: 'bg-yellow-500/20 text-yellow-300' },
  emergency:     { label: t('rrhhProfile.emergency', 'Emergencia'),   cls: 'bg-red-500/20 text-red-300' },
})

function AssignmentTypeBadge({ type }: { type: string }) {
  const { t } = useTranslation()
  const badges = getAssignmentTypeBadge(t)
  const cfg = (badges as Record<string, any>)[type] ?? { label: type, cls: 'bg-gray-500/20 text-gray-300' }
  return <span className={clsx('px-2 py-0.5 rounded text-xs font-medium', cfg.cls)}>{cfg.label}</span>
}

function TabAsignaciones({ staffId, staffName }: { staffId: string; staffName: string }) {
  const { t } = useTranslation()
  const qc = useQueryClient()
  const [showModal, setShowModal] = useState(false)
  const [form, setForm] = useState({
    home_company_id: '',
    working_company_id: '',
    start_date: '',
    end_date: '',
    assignment_type: 'temporary_pgo',
    reason: '',
  })
  const [companyList, setCompanyList] = useState<Array<{ id: string; name: string }>>([])

  useEffect(() => {
    interCompany.companies().then((data: Array<{ id: string; name: string }>) => {
      setCompanyList(Array.isArray(data) ? data : [])
    }).catch(() => {})
  }, [])

  const { data: assignments = [], isLoading } = useQuery<Assignment[]>({
    queryKey: ['staff-assignments', { staff_id: staffId }],
    queryFn: () => rrhhStaffAssignments.list({ staff_id: staffId, active_only: false }),
    enabled: !!staffId,
  })

  const createMut = useMutation({
    mutationFn: () => rrhhStaffAssignments.create({
      staff_id: staffId,
      home_company_id: form.home_company_id,
      working_company_id: form.working_company_id,
      start_date: form.start_date,
      end_date: form.end_date || undefined,
      assignment_type: form.assignment_type,
      reason: form.reason || undefined,
    }),
    onSuccess: () => {
      qc.invalidateQueries({ queryKey: ['staff-assignments', { staff_id: staffId }] })
      setShowModal(false)
      setForm({ home_company_id: '', working_company_id: '', start_date: '', end_date: '', assignment_type: 'temporary_pgo', reason: '' })
    },
  })

  const deactivateMut = useMutation({
    mutationFn: (id: string) => rrhhStaffAssignments.deactivate(id),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['staff-assignments', { staff_id: staffId }] }),
  })

  if (isLoading) return <TabSpinner />

  return (
    <div className="space-y-4">
      <SectionCard title={t('rrhhProfile.interCompanyAssignments', 'Asignaciones inter-empresa')}>
        <div className="flex justify-end mb-3">
          <button
            onClick={() => setShowModal(true)}
            className="flex items-center gap-1.5 px-3 py-1.5 bg-blue-600 hover:bg-blue-700 text-white text-xs font-medium rounded-lg"
          >
            <Plus className="w-3.5 h-3.5" />
            {t('rrhhProfile.newAssignment', 'Nueva Asignación')}
          </button>
        </div>

        {assignments.length === 0 ? (
          <p className="text-gray-500 dark:text-gray-400 text-sm text-center py-4">{t('rrhhProfile.noAssignmentsRegistered', 'Sin asignaciones inter-empresa registradas')}</p>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="border-b border-gray-700">
                  <th className="text-left py-2 px-3 text-gray-500 dark:text-gray-400 font-medium">{t('rrhhProfile.homeCompany', 'Empresa Origen')}</th>
                  <th className="text-center py-2 px-3 text-gray-500 dark:text-gray-400 font-medium">→</th>
                  <th className="text-left py-2 px-3 text-gray-500 dark:text-gray-400 font-medium">{t('rrhhProfile.workCompany', 'Empresa Destino')}</th>
                  <th className="text-left py-2 px-3 text-gray-500 dark:text-gray-400 font-medium">{t('rrhhProfile.type', 'Tipo')}</th>
                  <th className="text-left py-2 px-3 text-gray-500 dark:text-gray-400 font-medium">{t('rrhhProfile.from', 'Desde')}</th>
                  <th className="text-left py-2 px-3 text-gray-500 dark:text-gray-400 font-medium">{t('rrhhProfile.to', 'Hasta')}</th>
                  <th className="text-left py-2 px-3 text-gray-500 dark:text-gray-400 font-medium">{t('rrhhProfile.approvedBy', 'Aprobado por')}</th>
                  <th className="text-center py-2 px-3 text-gray-500 dark:text-gray-400 font-medium">{t('rrhhProfile.active', 'Activa')}</th>
                  <th className="text-center py-2 px-3 text-gray-500 dark:text-gray-400 font-medium" />
                </tr>
              </thead>
              <tbody>
                {assignments.map((a) => {
                  const homeName = a.home_company_name ?? a.source_company_name ?? '-'
                  const workName = a.working_company_name ?? a.target_company_name ?? '-'
                  const isActive = a.is_active !== false && !a.end_date
                  return (
                    <tr key={a.id} className="border-b border-gray-700/30 hover:bg-gray-700/20">
                      <td className="py-2 px-3">
                        <span className="flex items-center gap-1 text-gray-200">
                          <Building2 className="w-3.5 h-3.5 text-gray-500 dark:text-gray-400 shrink-0" />
                          {homeName}
                        </span>
                      </td>
                      <td className="py-2 px-3 text-center text-gray-600 dark:text-gray-300"><ChevronRight className="w-4 h-4 inline" /></td>
                      <td className="py-2 px-3">
                        <span className="flex items-center gap-1 text-gray-200">
                          <Building2 className="w-3.5 h-3.5 text-blue-400 shrink-0" />
                          {workName}
                        </span>
                      </td>
                      <td className="py-2 px-3"><AssignmentTypeBadge type={a.assignment_type} /></td>
                      <td className="py-2 px-3 text-gray-300">{fmtDate(a.start_date)}</td>
                      <td className="py-2 px-3 text-gray-300">
                        {a.end_date ? fmtDate(a.end_date) : <span className="text-green-400 text-xs">{t('rrhhProfile.activeAssignment')}</span>}
                      </td>
                      <td className="py-2 px-3 text-gray-500 dark:text-gray-400 text-xs">{a.approved_by_name ?? '-'}</td>
                      <td className="py-2 px-3 text-center">
                        {isActive
                          ? <CheckCircle className="w-4 h-4 text-green-400 inline" />
                          : <XIcon className="w-4 h-4 text-gray-600 dark:text-gray-300 inline" />
                        }
                      </td>
                      <td className="py-2 px-3 text-center">
                        {isActive && (
                          <button
                            onClick={() => deactivateMut.mutate(a.id)}
                            disabled={deactivateMut.isPending}
                            title={t('rrhhProfile.closeAssignment', 'Cerrar asignación')}
                            className="p-1 text-red-400 hover:text-red-300 hover:bg-red-500/10 rounded"
                          >
                            <XIcon className="w-3.5 h-3.5" />
                          </button>
                        )}
                      </td>
                    </tr>
                  )
                })}
              </tbody>
            </table>
          </div>
        )}
      </SectionCard>

      {/* Modal nueva asignación */}
      {showModal && (
        <div className="fixed inset-0 bg-black/60 flex items-center justify-center z-50">
          <div className="bg-gray-800 border border-gray-700 rounded-xl p-6 w-full max-w-md shadow-2xl space-y-4">
            <div className="flex items-center justify-between">
              <h3 className="text-white font-semibold text-lg flex items-center gap-2">
                <ArrowRightLeft className="w-5 h-5 text-blue-400" />
                {t('rrhhProfile.newAssignment', 'Nueva Asignación')} — {staffName}
              </h3>
              <button onClick={() => setShowModal(false)} className="text-gray-500 dark:text-gray-400 hover:text-white">
                <XIcon className="w-5 h-5" />
              </button>
            </div>
            <div className="space-y-3">
              <div className="grid grid-cols-2 gap-3">
                <div>
                  <div className="flex items-center gap-1 mb-1">
                    <label className="text-xs text-gray-500 dark:text-gray-400">{t('rrhhProfile.homeCompanyId', 'Empresa Origen')}</label>
                    <GoToMaster path="/master-data" title="Empresas" />
                  </div>
                  {companyList.length === 0 ? (
                    <EmptyDropdownNotice
                      entity="empresas"
                      masterPath="/master-data"
                      hint="Configura empresas del grupo para asignar origen"
                    />
                  ) : (
                    <select
                      className="w-full bg-gray-700 border border-gray-600 rounded px-2 py-1.5 text-sm text-white focus:border-blue-500 focus:outline-none"
                      value={form.home_company_id}
                      onChange={e => setForm(f => ({ ...f, home_company_id: e.target.value }))}
                    >
                      <option value="">{t('common.select', 'Seleccionar...')}</option>
                      {companyList.map(c => (
                        <option key={c.id} value={c.id}>{c.name}</option>
                      ))}
                    </select>
                  )}
                </div>
                <div>
                  <div className="flex items-center gap-1 mb-1">
                    <label className="text-xs text-gray-500 dark:text-gray-400">{t('rrhhProfile.workCompanyId', 'Empresa Destino')}</label>
                    <GoToMaster path="/master-data" title="Empresas" />
                  </div>
                  {companyList.length === 0 ? (
                    <EmptyDropdownNotice
                      entity="empresas"
                      masterPath="/master-data"
                      hint="Configura empresas del grupo para asignar destino"
                    />
                  ) : (
                    <select
                      className="w-full bg-gray-700 border border-gray-600 rounded px-2 py-1.5 text-sm text-white focus:border-blue-500 focus:outline-none"
                      value={form.working_company_id}
                      onChange={e => setForm(f => ({ ...f, working_company_id: e.target.value }))}
                    >
                      <option value="">{t('common.select', 'Seleccionar...')}</option>
                      {companyList.map(c => (
                        <option key={c.id} value={c.id}>{c.name}</option>
                      ))}
                    </select>
                  )}
                </div>
              </div>
              <div>
                <label className="block text-xs text-gray-500 dark:text-gray-400 mb-1">{t('rrhhProfile.assignmentType', 'Tipo de asignación')}</label>
                <select
                  className="w-full bg-gray-700 border border-gray-600 rounded px-2 py-1.5 text-sm text-white focus:border-blue-500 focus:outline-none"
                  value={form.assignment_type}
                  onChange={e => setForm(f => ({ ...f, assignment_type: e.target.value }))}
                >
                  <option value="temporary_pgo">{t('rrhhProfile.temporaryPgo', 'PGO Temporal')}</option>
                  <option value="permanent">{t('rrhhProfile.permanent', 'Permanente')}</option>
                  <option value="training">{t('rrhhProfile.training', 'Formación')}</option>
                  <option value="emergency">{t('rrhhProfile.emergency', 'Emergencia')}</option>
                </select>
              </div>
              <div className="grid grid-cols-2 gap-3">
                <div>
                  <label className="block text-xs text-gray-500 dark:text-gray-400 mb-1">{t('rrhhProfile.startDate', 'Fecha inicio')}</label>
                  <input
                    type="date"
                    className="w-full bg-gray-700 border border-gray-600 rounded px-2 py-1.5 text-sm text-white focus:border-blue-500 focus:outline-none"
                    value={form.start_date}
                    onChange={e => setForm(f => ({ ...f, start_date: e.target.value }))}
                  />
                </div>
                <div>
                  <label className="block text-xs text-gray-500 dark:text-gray-400 mb-1">{t('rrhhProfile.endDate', 'Fecha fin (opcional)')}</label>
                  <input
                    type="date"
                    className="w-full bg-gray-700 border border-gray-600 rounded px-2 py-1.5 text-sm text-white focus:border-blue-500 focus:outline-none"
                    value={form.end_date}
                    onChange={e => setForm(f => ({ ...f, end_date: e.target.value }))}
                  />
                </div>
              </div>
              <div>
                <label className="block text-xs text-gray-500 dark:text-gray-400 mb-1">{t('rrhhProfile.reason', 'Motivo')}</label>
                <textarea
                  rows={2}
                  className="w-full bg-gray-700 border border-gray-600 rounded px-2 py-1.5 text-sm text-white placeholder-gray-500 focus:border-blue-500 focus:outline-none"
                  value={form.reason}
                  onChange={e => setForm(f => ({ ...f, reason: e.target.value }))}
                />
              </div>
            </div>
            {createMut.isError && (
              <p className="text-red-400 text-xs">{t('rrhhProfile.assignmentError', 'Error al crear la asignación. Verifica los datos.')}</p>
            )}
            <div className="flex justify-end gap-2 pt-2">
              <button onClick={() => setShowModal(false)} className="px-4 py-2 rounded border border-gray-600 text-gray-300 hover:bg-gray-700 text-sm">
                {t('common.cancel', 'Cancelar')}
              </button>
              <button
                onClick={() => createMut.mutate()}
                disabled={createMut.isPending || !form.home_company_id || !form.working_company_id || !form.start_date}
                className="px-4 py-2 rounded bg-blue-600 hover:bg-blue-700 text-white text-sm font-medium disabled:opacity-50"
              >
                {createMut.isPending ? t('rrhhProfile.creating', 'Creando...') : t('rrhhProfile.createAssignment', 'Crear Asignación')}
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  )
}

// ---------- Tab: Formacion ----------
function TabFormacion({ staffId }: { staffId: string }) {
  const { t } = useTranslation()
  const { data: trainings = [], isLoading } = useQuery<TrainingRecord[]>({
    queryKey: ['staff-trainings', staffId],
    queryFn: () => api.get(`/rrhh/staff/${staffId}/trainings`).then(r => {
      const items = r.data
      return Array.isArray(items) ? items : []
    }),
    enabled: !!staffId,
  })

  // Also get onboarding tasks
  const { data: onboardingData } = useQuery({
    queryKey: ['staff-onboarding', staffId],
    queryFn: () => rrhhOnboardingTasks.get(staffId),
    enabled: !!staffId,
  })

  if (isLoading) return <TabSpinner />

  const onboardingTasks = Array.isArray(onboardingData) ? onboardingData : []

  return (
    <div className="space-y-6">
      {/* Formaciones */}
      <SectionCard title={t('rrhhProfile.trainingsCapabilities', 'Formaciones y capacitaciones')}>
        {trainings.length === 0 ? (
          <p className="text-sm text-gray-600 dark:text-gray-300">{t('rrhhProfile.noTrainingsRegistered', 'Sin formaciones registradas')}</p>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="border-b border-gray-700">
                  <th className="text-left py-2 px-3 text-gray-500 dark:text-gray-400 font-medium">{t('rrhhProfile.title', 'Titulo')}</th>
                  <th className="text-left py-2 px-3 text-gray-500 dark:text-gray-400 font-medium">{t('rrhhProfile.type', 'Tipo')}</th>
                  <th className="text-left py-2 px-3 text-gray-500 dark:text-gray-400 font-medium">{t('rrhhProfile.status', 'Estado')}</th>
                  <th className="text-left py-2 px-3 text-gray-500 dark:text-gray-400 font-medium">{t('rrhhProfile.date', 'Fecha')}</th>
                  <th className="text-right py-2 px-3 text-gray-500 dark:text-gray-400 font-medium">{t('rrhhProfile.hours', 'Horas')}</th>
                </tr>
              </thead>
              <tbody>
                {trainings.map((t) => (
                  <tr key={t.id} className="border-b border-gray-700/30 hover:bg-gray-700/20">
                    <td className="py-2 px-3 text-gray-200">{t.title}</td>
                    <td className="py-2 px-3 text-gray-300">{t.training_type}</td>
                    <td className="py-2 px-3">
                      <span className={clsx(
                        'inline-flex items-center gap-1 px-2 py-0.5 rounded text-xs font-medium',
                        t.status === 'completed' ? 'bg-green-500/20 text-green-300' :
                        t.status === 'scheduled' ? 'bg-blue-500/20 text-blue-300' :
                        'bg-gray-500/20 text-gray-300'
                      )}>
                        {t.status === 'completed' ? <CheckCircle className="w-3 h-3" /> : <Clock className="w-3 h-3" />}
                        {t.status}
                      </span>
                    </td>
                    <td className="py-2 px-3 text-gray-300">{fmtDate(t.completed_date || t.scheduled_date)}</td>
                    <td className="py-2 px-3 text-right text-gray-300">{t.hours != null ? `${t.hours}h` : '-'}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </SectionCard>

      {/* Tareas de acogida / onboarding */}
      {onboardingTasks.length > 0 && (
        <SectionCard title={t('rrhhProfile.onboardingTasks', 'Tareas de acogida')}>
          <div className="space-y-2">
            {onboardingTasks.map((task: Record<string, unknown>, i: number) => {
              const taskType = String(task.task_type ?? '')
              const completed = Boolean(task.completed_at)
              return (
                <div key={i} className="flex items-center gap-3 py-2 border-b border-gray-700/30 last:border-0">
                  {completed ? (
                    <CheckCircle className="w-4 h-4 text-green-400 flex-shrink-0" />
                  ) : (
                    <Clock className="w-4 h-4 text-gray-600 dark:text-gray-300 flex-shrink-0" />
                  )}
                  <span className={clsx('text-sm', completed ? 'text-gray-300' : 'text-gray-500 dark:text-gray-400')}>
                    {taskTypeLabels[taskType] || taskType}
                  </span>
                  {completed && typeof task.completed_at === 'string' && (
                    <span className="ml-auto text-xs text-gray-600 dark:text-gray-300">{fmtDate(task.completed_at)}</span>
                  )}
                </div>
              )
            })}
          </div>
        </SectionCard>
      )}
    </div>
  )
}

// ---------- Tab: CHR ----------
interface ChrRecord {
  gct_personal_id: string
  staff_id: string
  employee_code: string
  nombre_completo: string
  company_id: number
  salario_bruto_anual: unknown
  seguridad_social_empresa: unknown
  coste_formacion_anual: unknown
  cet_anual: unknown
  chr_individual: unknown
  es_directo: boolean
  es_indirecto: boolean
}

interface StaffSalaryData {
  voluntary_monthly_eur: number
  voluntary_annual_eur: number
  group_code: string
  group_name: string
  base_salary_annual_eur: number
  gross_annual_eur: number
}

function TabChr({ staffId }: { staffId: string }) {
  const { t } = useTranslation()
  const { data: cetData, isLoading, isError } = useQuery<ChrRecord[]>({
    queryKey: ['staff-chr', staffId],
    queryFn: () => api.get('/rrhh/gct/cet').then(r => {
      const rows: ChrRecord[] = Array.isArray(r.data) ? r.data : []
      return rows.filter(row => row.staff_id === staffId)
    }),
    enabled: !!staffId,
  })

  const { data: salaryData } = useQuery<StaffSalaryData>({
    queryKey: ['staff-salary', staffId],
    queryFn: () => api.get(`/convenio/staff/${staffId}/salary`).then(r => r.data),
    enabled: !!staffId,
  })

  if (isLoading) return <TabSpinner />
  if (isError) {
    return (
      <SectionCard title={t('rrhhProfile.realCostPerHour', 'Coste Hora Real (CHR)')}>
        <div className="text-center py-8 text-yellow-400">
          <AlertTriangle className="w-6 h-6 mx-auto mb-2" />
          <p className="text-sm">{t('rrhhProfile.moduleDevelopment', 'Módulo en desarrollo — acceso restringido a nivel 5')}</p>
        </div>
      </SectionCard>
    )
  }

  if (!cetData || cetData.length === 0) {
    return (
      <SectionCard title={t('rrhhProfile.realCostPerHour', 'Coste Hora Real (CHR)')}>
        <EmptyState text={t('rrhhProfile.noChrData', 'Sin datos CHR registrados para este empleado')} />
      </SectionCard>
    )
  }

  const record = cetData[0]
  const isRestricted = (v: unknown) => typeof v === 'string' && v.includes('RBAC')

  return (
    <div className="space-y-4">
      <SectionCard title={t('rrhhProfile.realCostPerHour', 'Coste Hora Real (CHR)')}>
        <div className="flex items-center gap-3 mb-6">
          <div className="w-12 h-12 rounded-full bg-[#c8a96e]/10 flex items-center justify-center">
            <DollarSign className="w-6 h-6 text-[#c8a96e]" />
          </div>
          <div>
            <p className="text-xs text-gray-500 dark:text-gray-400">{t('rrhhProfile.chrIndividual', 'CHR Individual')}</p>
            {isRestricted(record.chr_individual) ? (
              <p className="text-sm text-yellow-400">{t('rrhhProfile.restricted', 'Restringido (requiere nivel 5)')}</p>
            ) : (
              <p className="text-2xl font-bold text-white">
                {record.chr_individual != null
                  ? `${Number(record.chr_individual).toFixed(2)} EUR/h`
                  : '—'}
              </p>
            )}
          </div>
        </div>
        <InfoRow icon={Briefcase} label={t('rrhhProfile.type', 'Tipo')} value={
          <span className="text-sm text-gray-300">
            {record.es_directo ? t('rrhhProfile.direct', 'Directo') : record.es_indirecto ? t('rrhhProfile.indirect', 'Indirecto') : '—'}
          </span>
        } />
        <InfoRow label={t('rrhhProfile.grossAnnualSalary', 'Salario bruto anual')} value={
          isRestricted(record.salario_bruto_anual)
            ? <span className="text-yellow-400 text-xs">{t('rrhhProfile.restricted', 'Restringido')}</span>
            : `${Number(record.salario_bruto_anual ?? 0).toLocaleString('es-ES')} EUR`
        } />
        <InfoRow label={t('rrhhProfile.socialSecurity', 'Seg. Social empresa')} value={
          isRestricted(record.seguridad_social_empresa)
            ? <span className="text-yellow-400 text-xs">{t('rrhhProfile.restricted', 'Restringido')}</span>
            : `${Number(record.seguridad_social_empresa ?? 0).toLocaleString('es-ES')} EUR`
        } />
        <InfoRow label={t('rrhhProfile.annualTrainingCost', 'Coste formación anual')} value={
          isRestricted(record.coste_formacion_anual)
            ? <span className="text-yellow-400 text-xs">{t('rrhhProfile.restricted', 'Restringido')}</span>
            : `${Number(record.coste_formacion_anual ?? 0).toLocaleString('es-ES')} EUR`
        } />
        <InfoRow label={t('rrhhProfile.annualCet', 'CET anual')} value={
          isRestricted(record.cet_anual)
            ? <span className="text-yellow-400 text-xs">{t('rrhhProfile.restricted', 'Restringido')}</span>
            : `${Number(record.cet_anual ?? 0).toLocaleString('es-ES')} EUR`
        } />
      </SectionCard>

      {salaryData && (
        <SectionCard title={t('rrhhProfile.agreementVoluntaryImprovement', 'Convenio y Mejora Voluntaria')}>
          <InfoRow icon={Briefcase} label={t('rrhhProfile.salaryGroup', 'Grupo salarial')} value={
            <span className="text-sm text-gray-300">{salaryData.group_code} — {salaryData.group_name}</span>
          } />
          <InfoRow label={t('rrhhProfile.baseSalaryAnnual', 'Salario base anual')} value={`${Number(salaryData.base_salary_annual_eur ?? 0).toLocaleString('es-ES')} EUR`} />
          <InfoRow label={t('rrhhProfile.voluntaryMonthly', 'Mejora voluntaria mensual')} value={
            <span className={clsx("text-sm font-semibold", salaryData.voluntary_monthly_eur > 0 ? "text-green-400" : "text-gray-600 dark:text-gray-300")}>
              {salaryData.voluntary_monthly_eur > 0
                ? `+${Number(salaryData.voluntary_monthly_eur).toLocaleString('es-ES')} EUR/mes`
                : t('rrhhProfile.noImprovement', 'Sin mejora')}
            </span>
          } />
          <InfoRow label={t('rrhhProfile.voluntaryAnnual', 'Mejora voluntaria anual')} value={
            <span className={clsx("text-sm font-semibold", salaryData.voluntary_annual_eur > 0 ? "text-green-400" : "text-gray-600 dark:text-gray-300")}>
              {salaryData.voluntary_annual_eur > 0
                ? `+${Number(salaryData.voluntary_annual_eur).toLocaleString('es-ES')} EUR/año`
                : '—'}
            </span>
          } />
          <InfoRow label={t('rrhhProfile.totalGrossAnnual', 'Bruto anual total')} value={
            <span className="text-sm font-bold text-[#c8a96e]">
              {Number(salaryData.gross_annual_eur ?? 0).toLocaleString('es-ES')} EUR
            </span>
          } />
        </SectionCard>
      )}
    </div>
  )
}

// ---------- Tab: Historial Fases ----------
interface PhaseHistoryRecord {
  id: string
  manufacturing_order_id: string | null
  of_number: string | null
  phase_type_id: string | null
  phase_name: string
  started_at: string
  completed_at: string | null
  duration_minutes: number | null
  checkout_reason: string | null
  labor_cost_eur: number | null
}

function TabHistorial({ staffId }: { staffId: string }) {
  const { t } = useTranslation()
  const { data: history, isLoading, isError } = useQuery<PhaseHistoryRecord[]>({
    queryKey: ['staff-phase-history', staffId],
    queryFn: () => api.get(`/rrhh/staff/${staffId}/phase-history`, { params: { limit: 20 } })
      .then(r => Array.isArray(r.data) ? r.data : []),
    enabled: !!staffId,
    retry: false,
  })

  if (isLoading) return <TabSpinner />

  if (isError || !history) {
    return (
      <SectionCard title={t('rrhhProfile.phaseHistory', 'Historial de Fases')}>
        <div className="text-center py-8 text-gray-600 dark:text-gray-300">
          <CalendarDays className="w-8 h-8 mx-auto mb-3 text-gray-600" />
          <p className="text-sm">{t('rrhhProfile.errorLoadingHistory', 'Error al cargar el historial de fases')}</p>
        </div>
      </SectionCard>
    )
  }

  if (history.length === 0) {
    return (
      <SectionCard title={t('rrhhProfile.phaseHistory', 'Historial de Fases')}>
        <EmptyState text={t('rrhhProfile.noCompletedPhases', 'Sin fases completadas registradas')} />
      </SectionCard>
    )
  }

  return (
    <SectionCard title={t('rrhhProfile.last20Phases', 'Últimas 20 fases completadas')}>
      <div className="overflow-x-auto">
        <table className="w-full text-sm">
          <thead>
            <tr className="border-b border-gray-700">
              <th className="text-left py-2 px-3 text-gray-500 dark:text-gray-400 font-medium">{t('rrhhProfile.workOrder', 'OF')}</th>
              <th className="text-left py-2 px-3 text-gray-500 dark:text-gray-400 font-medium">{t('rrhhProfile.phase', 'Fase')}</th>
              <th className="text-left py-2 px-3 text-gray-500 dark:text-gray-400 font-medium">{t('rrhhProfile.start', 'Inicio')}</th>
              <th className="text-left py-2 px-3 text-gray-500 dark:text-gray-400 font-medium">{t('rrhhProfile.end', 'Fin')}</th>
              <th className="text-right py-2 px-3 text-gray-500 dark:text-gray-400 font-medium">{t('rrhhProfile.duration', 'Duración')}</th>
              <th className="text-right py-2 px-3 text-gray-500 dark:text-gray-400 font-medium">{t('rrhhProfile.cost', 'Coste €')}</th>
              <th className="text-left py-2 px-3 text-gray-500 dark:text-gray-400 font-medium">{t('rrhhProfile.reason', 'Motivo')}</th>
            </tr>
          </thead>
          <tbody>
            {history.map((h) => (
              <tr key={h.id} className="border-b border-gray-700/30 hover:bg-gray-700/20">
                <td className="py-2 px-3">
                  <EntityLink
                    type="manufacturing-order"
                    id={h.manufacturing_order_id}
                    label={h.of_number ?? '-'}
                    fallback="-"
                  />
                </td>
                <td className="py-2 px-3 text-gray-200">{h.phase_name}</td>
                <td className="py-2 px-3 text-gray-300 text-xs">{fmtDate(h.started_at)}</td>
                <td className="py-2 px-3 text-gray-300 text-xs">{fmtDate(h.completed_at)}</td>
                <td className="py-2 px-3 text-right text-gray-300 text-xs">
                  {h.duration_minutes != null ? `${h.duration_minutes} ${t('rrhhProfile.minutes', 'min')}` : '—'}
                </td>
                <td className="py-2 px-3 text-right text-gray-300 text-xs">
                  {h.labor_cost_eur != null ? `${h.labor_cost_eur.toFixed(2)} €` : '—'}
                </td>
                <td className="py-2 px-3">
                  {h.checkout_reason && (
                    <span className="px-2 py-0.5 rounded text-xs font-medium bg-gray-500/20 text-gray-300">
                      {h.checkout_reason}
                    </span>
                  )}
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </SectionCard>
  )
}

// ---------- Spinner ----------
function TabSpinner() {
  return (
    <div className="flex justify-center py-16">
      <div className="animate-spin h-8 w-8 border-2 border-[#c8a96e] border-t-transparent rounded-full" />
    </div>
  )
}

// ---------- Main Component ----------
export default function RrhhOperatorProfile() {
  const { id } = useParams<{ id: string }>()
  const navigate = useNavigate()
  const { t } = useTranslation()
  const [activeTab, setActiveTab] = useState<TabId>('general')

  const { data: staff, isLoading, error } = useQuery<StaffDetail>({
    queryKey: ['rrhh-staff-detail', id],
    queryFn: () => api.get(`/rrhh/staff/${id}`).then(r => r.data),
    enabled: !!id,
  })

  if (isLoading) {
    return (
      <div className="flex items-center justify-center h-64">
        <div className="animate-spin h-8 w-8 border-2 border-[#c8a96e] border-t-transparent rounded-full" />
      </div>
    )
  }

  if (error || !staff) {
    return (
      <div className="p-6">
        <div className="bg-red-500/10 border border-red-500/30 rounded-xl p-6 text-center">
          <AlertTriangle className="w-8 h-8 text-red-400 mx-auto mb-2" />
          <p className="text-red-300">{t('rrhhProfile.failedToLoad', 'No se pudo cargar el perfil del operario')}</p>
          <button
            onClick={() => navigate(-1)}
            className="mt-4 px-4 py-2 bg-gray-700 text-gray-200 rounded-lg hover:bg-gray-600 transition-colors text-sm"
          >
            {t('common.back', 'Volver')}
          </button>
        </div>
      </div>
    )
  }

  return (
    <div className="p-6 space-y-6">
      {/* Header */}
      <PageHeader
        onBack={() => navigate(-1)}
        title={staff.nombre_completo}
        subtitle={<>{staff.employee_code} · {staff.company_name}{staff.department_name && <> · {staff.department_name}</>}</>}
      />

      {/* Tabs */}
      <div className="border-b border-gray-700/50">
        <div className="flex gap-1 overflow-x-auto pb-px">
          {tabDefs.map((tab) => {
            const Icon = tab.icon
            const isActive = activeTab === tab.id
            return (
              <button
                key={tab.id}
                onClick={() => setActiveTab(tab.id)}
                className={clsx(
                  'flex items-center gap-2 px-4 py-2.5 text-sm font-medium whitespace-nowrap rounded-t-lg transition-colors',
                  isActive
                    ? 'text-[#c8a96e] border-b-2 border-[#c8a96e] bg-gray-800/30'
                    : 'text-gray-500 dark:text-gray-400 hover:text-gray-200 hover:bg-gray-800/20'
                )}
              >
                <Icon className="w-4 h-4" />
                {t(tab.labelKey, tab.fallback)}
              </button>
            )
          })}
        </div>
      </div>

      {/* Tab content */}
      <div>
        {activeTab === 'general' && <TabGeneral staff={staff} />}
        {activeTab === 'iluo' && id && <TabIluo staffId={id} />}
        {activeTab === 'badges' && id && <TabBadges staffId={id} />}
        {activeTab === 'fatiga' && id && <TabFatiga staffId={id} />}
        {activeTab === 'asignaciones' && id && <TabAsignaciones staffId={id} staffName={staff.nombre_completo ?? ''} />}
        {activeTab === 'formacion' && id && <TabFormacion staffId={id} />}
        {activeTab === 'chr' && id && <TabChr staffId={id} />}
        {activeTab === 'historial' && id && <TabHistorial staffId={id} />}
      </div>
    </div>
  )
}
