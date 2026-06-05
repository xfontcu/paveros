/**
 * Shared types and constants for IncidentList sub-components.
 */

export interface Incident {
  id: string
  incident_number: string
  of_id?: string
  of_number?: string
  incident_type: string
  severity: 'low' | 'medium' | 'high' | 'critical'
  status: 'open' | 'investigating' | 'resolved' | 'closed'
  description?: string
  root_cause_category?: string
  detected_at: string
  resolved_at?: string
  downtime_minutes?: number
  impact_cost_eur?: number
  created_at: string
}

export interface IncidentStatsData {
  open_count: number
  critical_count: number
  avg_resolution_hours: number
}

export interface ManufacturingOrder {
  id: string
  of_number: string
}

export interface RCAAnalysis {
  id: string
  methodology: string
  analysis_status: string
  lead_analyst_name: string | null
  validated_by_name: string | null
  validated_at: string | null
  conclusion: string | null
  node_count: number
  root_cause_count: number
  created_at: string
}

export interface RCANode {
  id: string
  parent_node_id: string | null
  node_level: number
  ishikawa_branch: string | null
  description: string
  is_root_cause: boolean
  evidence: string | null
  evidence_type: string | null
  verified_by_name: string | null
  verified_at: string | null
  created_at: string
}

export const severityConfig: Record<string, { label: string; bg: string; text: string; pulse?: boolean }> = {
  critical: { label: 'Critica',  bg: 'bg-red-100',    text: 'text-red-700',    pulse: true },
  high:     { label: 'Alta',     bg: 'bg-orange-100', text: 'text-orange-700' },
  medium:   { label: 'Media',    bg: 'bg-yellow-100', text: 'text-yellow-700' },
  low:      { label: 'Baja',     bg: 'bg-blue-100',   text: 'text-blue-700' },
}

export const statusConfig: Record<string, { label: string; bg: string; text: string }> = {
  open:          { label: 'Abierta',       bg: 'bg-red-100',    text: 'text-red-700' },
  investigating: { label: 'Investigando',  bg: 'bg-yellow-100', text: 'text-yellow-700' },
  resolved:      { label: 'Resuelta',      bg: 'bg-blue-100',   text: 'text-blue-700' },
  closed:        { label: 'Cerrada',       bg: 'bg-gray-100',   text: 'text-gray-700' },
}

export const incidentTypeLabels: Record<string, string> = {
  machine_stop:    'Parada Maquina',
  quality_defect:  'Defecto Calidad',
  material_issue:  'Problema Material',
  tool_break:      'Rotura Herramienta',
  safety:          'Seguridad',
  operator_error:  'Error Operario',
  Eléctrical:      'Electrico',
  hydraulic:       'Hidraulico',
  pneumatic:       'Neumatico',
  other:           'Otro',
}

export const rootCauseCategoryLabels: Record<string, string> = {
  man:         'Hombre',
  machine:     'Maquina',
  method:      'Método',
  material:    'Material',
  measurement: 'Medición',
  environment: 'Entorno',
}

export const rcaMethodologyLabels: Record<string, { label: string; color: string }> = {
  '5_whys':  { label: '5 Por Que',    color: 'bg-blue-100 text-blue-700' },
  ishikawa:  { label: 'Ishikawa 6M',  color: 'bg-purple-100 text-purple-700' },
  pareto:    { label: 'Pareto',        color: 'bg-green-100 text-green-700' },
  '8d':      { label: '8D',           color: 'bg-orange-100 text-orange-700' },
}

export const rcaStatusLabels: Record<string, { label: string; color: string }> = {
  draft:       { label: 'Borrador',    color: 'bg-gray-100 text-gray-600' },
  in_progress: { label: 'En Curso',    color: 'bg-yellow-100 text-yellow-700' },
  validated:   { label: 'Validado',    color: 'bg-green-100 text-green-700' },
  closed:      { label: 'Cerrado',     color: 'bg-blue-100 text-blue-700' },
}

export const ishikawaBranchLabels: Record<string, string> = {
  man:         'Hombre',
  machine:     'Maquina',
  method:      'Método',
  material:    'Material',
  measurement: 'Medición',
  environment: 'Entorno',
}
