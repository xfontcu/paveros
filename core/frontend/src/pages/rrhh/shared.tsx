/**
 * Shared constants, utilities and types for RRHH Dashboard sub-components.
 */
import { clsx } from 'clsx'

// ILUO badge colors
export const iluoColors: Record<string, { bg: string; text: string; glow?: string }> = {
  O: { bg: 'bg-amber-400', text: 'text-black', glow: 'shadow-amber-400/50 shadow-md' },
  U: { bg: 'bg-green-500', text: 'text-white' },
  L: { bg: 'bg-yellow-400', text: 'text-black' },
  I: { bg: 'bg-gray-400', text: 'text-black' },
}

export function IluoBadge({ level, active }: { level: string; active: boolean }) {
  const style = active ? iluoColors[level] : { bg: 'bg-gray-700', text: 'text-gray-600 dark:text-gray-300' }
  return (
    <span className={clsx(
      'inline-flex items-center justify-center w-7 h-7 rounded-full text-xs font-bold',
      style.bg, style.text, active && style.glow
    )}>
      {level}
    </span>
  )
}

export function iluoRank(level: string | null) {
  return level === 'O' ? 4 : level === 'U' ? 3 : level === 'L' ? 2 : level === 'I' ? 1 : 0
}

// Badge category colors
export const badgeCategoryColors: Record<string, string> = {
  generosity: 'bg-amber-100 text-amber-700',
  quality: 'bg-blue-100 text-blue-700',
  knowledge: 'bg-purple-100 text-purple-700',
  reliability: 'bg-green-100 text-green-700',
  safety: 'bg-red-100 text-red-700',
  innovation: 'bg-cyan-100 text-cyan-700',
  mentoring: 'bg-indigo-100 text-indigo-700',
}

// KT status colors
export const ktStatusColors: Record<string, string> = {
  pending: 'bg-gray-100 text-gray-700',
  successor_assigned: 'bg-blue-100 text-blue-700',
  in_progress: 'bg-yellow-100 text-yellow-700',
  validated: 'bg-green-100 text-green-700',
  waived: 'bg-purple-100 text-purple-700',
}

// Onboarding status colors
export const onboardingStatusColors: Record<string, string> = {
  pending: 'bg-gray-100 text-gray-700',
  preparing: 'bg-blue-100 text-blue-700',
  ready: 'bg-green-100 text-green-700',
  delivered: 'bg-emerald-100 text-emerald-700',
  cancelled: 'bg-red-100 text-red-700',
}

// IFC risk colors
export const ifcRiskColors: Record<string, string> = {
  normal: 'bg-green-100 text-green-700',
  elevated: 'bg-yellow-100 text-yellow-700',
  high: 'bg-orange-100 text-orange-700',
  critical: 'bg-red-100 text-red-700',
}

// ILUO level order for selects
export const iluoLevelOrder = ['I', 'L', 'U', 'O']

// Task type labels for onboarding
export const taskTypeLabels: Record<string, string> = {
  contract_signed: 'Contrato firmado',
  badge_issued: 'Tarjeta de acceso emitida',
  safety_briefing: 'Charla de seguridad',
  equipment_delivered: 'Equipamiento entregado',
  it_access: 'Acceso IT',
  iluo_assessment: 'Evaluación ILUO inicial',
  mentor_assigned: 'Mentor asignado',
  first_week_review: 'Revisión primera semana',
}

// Shared staff type used across tabs
export interface StaffMember {
  id: string
  first_name: string
  last_name: string
  nombre_completo: string
  employee_code: string
  job_title: string
  company_id: number
  company_name: string
  department_name?: string
  iluo_max: string | null
  skill_count: number
  pgo_score: string | null
  epi_alerts: number
  fatigue_status: string
  total_hours: number | null
  chr_individual: number | null
}
