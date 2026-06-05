/**
 * AiPanel - Shared types and config
 */

export interface SqlResult {
  success: boolean
  columns: string[]
  data: Record<string, unknown>[]
  row_count: number
  execution_time_ms: number
  error?: string
}

export interface TutorialSection {
  heading: string
  content: string
}

export interface TutorialData {
  key: string
  title: string
  icon: string
  sections: TutorialSection[]
}

export interface RelatedTutorial {
  key: string
  title: string
}

export interface Message {
  role: 'user' | 'assistant' | 'system'
  content: string
  timestamp: Date
  module?: string
  sources?: string[]
  entities?: Record<string, unknown>
  restrictedTopics?: string[]
  modelUsed?: string
  analysisDurationMs?: number
  fileName?: string
  navigationAction?: string
  navigation?: { route: string; label: string }
  permissionDenied?: { label: string; minLevel: number }
  smartSuggestions?: { route: string; label: string }[]
  steps?: string[]
  sqlQuery?: string
  sqlResult?: SqlResult | null
  intent?: string
  tutorial?: TutorialData
  relatedTutorials?: RelatedTutorial[]
  schemaData?: { table_pattern: string; columns: Record<string, unknown>[]; relationships: Record<string, unknown>[] }
  latencyMs?: number
  dieNumber?: string
  fromCache?: boolean
  fileCount?: number
  chartConfig?: Record<string, unknown>
}

export interface AttachedFile {
  file: File
  name: string
  size: number
  type: string
}

export interface NavResult {
  type: 'allowed' | 'denied'
  route: string
  label: string
  minLevel: number
}

export const FILE_ACCEPT = '.csv,.xlsx,.xls,.docx,.doc,.pdf,.png,.jpg,.jpeg,.bmp,.gif,.tif,.tiff,.txt,.sql,.json,.xml,.py,.md,.log,.step,.stp,.dxf,.wkf'

export function formatFileSize(bytes: number): string {
  if (bytes < 1024) return `${bytes} B`
  if (bytes < 1024 * 1024) return `${(bytes / 1024).toFixed(1)} KB`
  return `${(bytes / (1024 * 1024)).toFixed(1)} MB`
}

export const routeModuleMap: Record<string, string> = {
  '/': 'general',
  '/dashboard': 'dashboard',
  '/dies': 'dies',
  '/components': 'components',
  '/work-orders': 'work-orders',
  '/manufacturing-orders': 'manufacturing-orders',
  '/oee-dashboard': 'oee',
  '/iot-monitor': 'iot',
  '/incidents': 'incidents',
  '/traceability': 'traceability',
  '/cnc-programs': 'cnc-programs',
  '/stock': 'stock',
  '/machines': 'machines',
  '/kpi': 'dashboard',
  '/simulations': 'general',
  '/dome': 'general',
  '/users': 'general',
}

export const moduleLabels: Record<string, string> = {
  general: 'General',
  dashboard: 'Dashboard',
  dies: 'Troqueles',
  components: 'Componentes',
  'work-orders': 'Ordenes Trabajo',
  'manufacturing-orders': 'Ordenes Fab.',
  oee: 'OEE',
  iot: 'IoT',
  incidents: 'Incidencias',
  traceability: 'Trazabilidad',
  'cnc-programs': 'Mecanizados',
  stock: 'Stock',
  machines: 'Maquinaria',
}
