import React, { useState, useEffect } from 'react'
import { useTranslation } from 'react-i18next'
import api from '../services/api'

// ---------- Interfaces ----------

/** Fila genérica para la tabla reutilizable — acepta cualquier record con propiedades conocidas */
 
type TableRow = Record<string, any>

/** Renderizadores personalizados por columna */
type CellRenderer = (value: never, row: TableRow) => React.ReactNode

interface SystemCensus {
  total_tables: number
  total_schemas: number
  total_indexes: number
  total_triggers: number
  total_views: number
  total_procedures: number
  total_sequences: number
  total_rls_policies: number
  total_masked_columns: number
  nexus_objects: number
  db_size_mb: number
}

interface SchemaSummary {
  schema_name: string
  tables: number
  views: number
  procedures: number
  triggers: number
}

interface SecurityPosture {
  feature: string
  status: string
  description: string
}

interface ThreadGraphRow {
  link_type: string
  source_entity: string
  target_entity: string
  link_count: number
  avg_strength: number
}

interface ThreadLink {
  source_entity: string
  target_entity: string
  link_type: string
  strength: number
  created_at: string
}

interface ExpensiveQuery {
  query_sql_text: string
  avg_duration_ms: number
  avg_cpu_ms: number
  avg_logical_reads: number
  count_executions: number
}

interface CompressionRow {
  table_name: string
  compression_type: string
  total_rows: number
  size_mb: number
}

interface WaitStat {
  wait_type: string
  waiting_tasks_count: number
  wait_time_ms: number
  pct_total: number
}

interface IndexUsage {
  index_name: string
  table_name: string
  user_seeks: number
  user_scans: number
  user_lookups: number
  user_updates: number
  status: string
}

interface Capability {
  machine_id: string
  product_id: string
  die_id: string
  capability_type: string
  max_strokes_per_hour: number
  oee_baseline: number
  operator_skill_required: string
}

interface Handover {
  handover_date: string
  from_shift: string
  to_shift: string
  area_name: string
  machines_running: number
  machines_down: number
  open_incidents: number
  acknowledged: boolean
  production_summary: string | null
  issues_notes: string | null
}

interface ProcessParameter {
  machine_id: string
  param_name: string
  nominal_value: number
  tolerance_plus: number
  tolerance_minus: number
  min_value: number
  max_value: number
  is_critical: boolean
  category: string
}

type Tab = 'censo' | 'thread' | 'rendimiento' | 'capacidades' | 'relevos' | 'parametros'

// TABS labels will be created inside DigitalThreadDashboard component for i18n access

const CAP_COLORS: Record<string, string> = {
  CAN_PRODUCE: 'bg-green-100 text-green-800',
  PREFERRED: 'bg-blue-100 text-blue-800',
  CERTIFIED: 'bg-purple-100 text-purple-800',
  RESTRICTED: 'bg-orange-100 text-orange-800',
  PROHIBITED: 'bg-red-100 text-red-800',
}

const THREAD_COLORS: Record<string, string> = {
  PRODUCES: '#22c55e', REQUIRES: '#3b82f6', FEEDS: '#a855f7',
  MONITORS: '#f59e0b', DEPENDS_ON: '#ef4444', CONTAINS: '#06b6d4',
}

function Card({ label, value }: { label: string; value: string | number }) {
  return (
    <div className="bg-slate-800 border border-slate-700 rounded-lg p-4 text-center">
      <div className="text-2xl font-bold text-blue-300">{value ?? '-'}</div>
      <div className="text-xs text-slate-400 mt-1">{label}</div>
    </div>
  )
}

function Table({ cols, rows, render }: { cols: { key: string; label: string }[]; rows: TableRow[]; render?: Record<string, CellRenderer> }) {
  return (
    <div className="overflow-x-auto">
      <table className="w-full text-sm text-left">
        <thead className="bg-slate-700 text-slate-300 text-xs uppercase">
          <tr>{cols.map(c => <th key={c.key} className="px-3 py-2">{c.label}</th>)}</tr>
        </thead>
        <tbody>{rows.map((r, i) => (
          <tr key={i} className="border-b border-slate-700 hover:bg-slate-750">
            {cols.map(c => <td key={c.key} className="px-3 py-2 text-slate-300">{render?.[c.key] ? render[c.key](r[c.key] as never, r) : (r[c.key] ?? '-')}</td>)}
          </tr>
        ))}</tbody>
      </table>
    </div>
  )
}

function Section({ title, children }: { title: string; children: React.ReactNode }) {
  return <div className="mb-6"><h3 className="text-md font-semibold text-blue-300 mb-2">{title}</h3>{children}</div>
}

function useFetch<T>(url: string, active: boolean) {
  const [data, setData] = useState<T | null>(null)
  const [loading, setLoading] = useState(false)
  useEffect(() => {
    if (!active) return
    setLoading(true)
    api.get(url).then(r => setData(r.data)).catch(() => { /* handled by empty state */ }).finally(() => setLoading(false))
  }, [url, active])
  return { data, loading }
}

function CensoTab() {
  const { t } = useTranslation()
  const { data: census, loading: l1 } = useFetch<SystemCensus>('/digital-thread/system-census', true)
  const { data: schemas } = useFetch<SchemaSummary[]>('/digital-thread/schema-summary', true)
  const { data: security } = useFetch<SecurityPosture[]>('/digital-thread/security-posture', true)
  if (l1) return <p className="text-slate-400">{t('digitalThreadDashboard.loading')}</p>
  const fields = [
    ['total_tables', t('digitalThreadDashboard.tables')], ['total_schemas', t('digitalThreadDashboard.schemas')], ['total_indexes', t('digitalThreadDashboard.indexes')],
    ['total_triggers', t('digitalThreadDashboard.triggers')], ['total_views', t('digitalThreadDashboard.views')], ['total_procedures', t('digitalThreadDashboard.procedures')],
    ['total_sequences', t('digitalThreadDashboard.sequences')], ['total_rls_policies', t('digitalThreadDashboard.rlsPolicies')], ['total_masked_columns', t('digitalThreadDashboard.maskedCols')],
    ['nexus_objects', t('digitalThreadDashboard.nexusObjects')], ['db_size_mb', t('digitalThreadDashboard.dbSizeMb')],
  ]
  return <>
    <div className="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-4 xl:grid-cols-6 gap-3 mb-6">
      {census && fields.map(([k, l]) => <Card key={k} label={l} value={census[k as keyof SystemCensus]} />)}
    </div>
    {schemas && <Section title={t('digitalThreadDashboard.schemaBreakdown')}>
      <Table cols={[{ key: 'schema_name', label: t('digitalThreadDashboard.schema') }, { key: 'tables', label: t('digitalThreadDashboard.tables') }, { key: 'views', label: t('digitalThreadDashboard.views') }, { key: 'procedures', label: t('digitalThreadDashboard.procs') }, { key: 'triggers', label: t('digitalThreadDashboard.triggers') }]} rows={schemas} />
    </Section>}
    {security && <Section title={t('digitalThreadDashboard.securityPosture')}>
      <Table cols={[{ key: 'feature', label: 'Feature' }, { key: 'status', label: t('digitalThreadDashboard.estado') }, { key: 'description', label: t('digitalThreadDashboard.descripcion') }]} rows={security}
        render={{ status: (v: string) => <span className={`px-2 py-0.5 rounded text-xs font-bold ${v === 'ENABLED' || v === 'OK' ? 'bg-green-900 text-green-300' : 'bg-red-900 text-red-300'}`}>{v}</span> }} />
    </Section>}
  </>
}

function ThreadTab() {
  const { t } = useTranslation()
  const { data: graph, loading } = useFetch<ThreadGraphRow[]>('/digital-thread/graph', true)
  const { data: links } = useFetch<ThreadLink[]>('/digital-thread/links', true)
  if (loading) return <p className="text-slate-400">{t('digitalThreadDashboard.loading')}</p>
  return <>
    {graph && <Section title={t('digitalThreadDashboard.grafoDeConexiones')}>
      <div className="flex flex-wrap gap-2 mb-4">
        {Object.entries(THREAD_COLORS).map(([k, c]) => <span key={k} className="text-xs px-2 py-1 rounded" style={{ backgroundColor: c + '22', color: c, border: `1px solid ${c}` }}>{k}</span>)}
      </div>
      <Table cols={[{ key: 'link_type', label: t('digitalThreadDashboard.tipo') }, { key: 'source_entity', label: t('digitalThreadDashboard.source') }, { key: 'target_entity', label: t('digitalThreadDashboard.target') }, { key: 'link_count', label: t('digitalThreadDashboard.links') }, { key: 'avg_strength', label: t('digitalThreadDashboard.avgStrength') }]} rows={graph}
        render={{ link_type: (v: string) => <span className="px-2 py-0.5 rounded text-xs font-bold" style={{ backgroundColor: (THREAD_COLORS[v] || '#666') + '33', color: THREAD_COLORS[v] || '#ccc' }}>{v}</span>, avg_strength: (v: number) => v?.toFixed(2) }} />
    </Section>}
    {links && <Section title={t('digitalThreadDashboard.recentLinks')}>
      <Table cols={[{ key: 'source_entity', label: t('digitalThreadDashboard.source') }, { key: 'target_entity', label: t('digitalThreadDashboard.target') }, { key: 'link_type', label: t('digitalThreadDashboard.tipo') }, { key: 'strength', label: t('digitalThreadDashboard.strength') }, { key: 'created_at', label: t('digitalThreadDashboard.created') }]} rows={links.slice(0, 50)}
        render={{ created_at: (v: string) => v ? new Date(v).toLocaleString() : '-' }} />
    </Section>}
  </>
}

function RendimientoTab() {
  const { t } = useTranslation()
  const { data: queries, loading } = useFetch<ExpensiveQuery[]>('/digital-thread/expensive-queries', true)
  const { data: compression } = useFetch<CompressionRow[]>('/digital-thread/compression', true)
  const { data: waits } = useFetch<WaitStat[]>('/digital-thread/wait-stats', true)
  const { data: indexes } = useFetch<IndexUsage[]>('/digital-thread/index-usage', true)
  if (loading) return <p className="text-slate-400">{t('digitalThreadDashboard.loading')}</p>
  const truncate = (s: string, n = 80) => s && s.length > n ? s.slice(0, n) + '...' : s
  return <>
    {queries && <Section title={t('digitalThreadDashboard.mostExpensiveQueries')}>
      <Table cols={[{ key: 'query_sql_text', label: t('digitalThreadDashboard.query') }, { key: 'avg_duration_ms', label: t('digitalThreadDashboard.avgDurationMs') }, { key: 'avg_cpu_ms', label: t('digitalThreadDashboard.avgCpuMs') }, { key: 'avg_logical_reads', label: t('digitalThreadDashboard.avgReads') }, { key: 'count_executions', label: t('digitalThreadDashboard.ejecuciones') }]} rows={queries}
        render={{ query_sql_text: (v: string) => <span className="font-mono text-xs">{truncate(v)}</span>, avg_duration_ms: (v: number) => v?.toFixed(1), avg_cpu_ms: (v: number) => v?.toFixed(1) }} />
    </Section>}
    {compression && <Section title={t('digitalThreadDashboard.tableCompression')}>
      <Table cols={[{ key: 'table_name', label: t('digitalThreadDashboard.schemaTable') }, { key: 'compression_type', label: t('digitalThreadDashboard.compression') }, { key: 'total_rows', label: t('digitalThreadDashboard.rows') }, { key: 'size_mb', label: t('digitalThreadDashboard.sizeMb') }]} rows={compression}
        render={{ total_rows: (v: number) => v?.toLocaleString(), size_mb: (v: number) => v?.toFixed(2) }} />
    </Section>}
    {waits && <Section title={t('digitalThreadDashboard.waitStats')}>
      <Table cols={[{ key: 'wait_type', label: t('digitalThreadDashboard.waitType') }, { key: 'waiting_tasks_count', label: t('digitalThreadDashboard.tasks') }, { key: 'wait_time_ms', label: t('digitalThreadDashboard.waitMs') }, { key: 'pct_total', label: t('digitalThreadDashboard.total') }]} rows={waits}
        render={{ wait_time_ms: (v: number) => v?.toLocaleString(), pct_total: (v: number) => v != null ? v.toFixed(1) + '%' : '-' }} />
    </Section>}
    {indexes && <Section title={t('digitalThreadDashboard.indexUsage')}>
      <Table cols={[{ key: 'index_name', label: t('digitalThreadDashboard.index') }, { key: 'table_name', label: t('digitalThreadDashboard.table') }, { key: 'user_seeks', label: t('digitalThreadDashboard.seeks') }, { key: 'user_scans', label: t('digitalThreadDashboard.scans') }, { key: 'user_lookups', label: t('digitalThreadDashboard.lookups') }, { key: 'user_updates', label: t('digitalThreadDashboard.updates') }, { key: 'status', label: t('digitalThreadDashboard.estado') }]} rows={indexes}
        render={{ status: (v: string) => <span className={`px-2 py-0.5 rounded text-xs font-bold ${v === 'UNUSED' ? 'bg-red-900 text-red-300' : 'bg-green-900 text-green-300'}`}>{v || 'ACTIVE'}</span> }} />
    </Section>}
  </>
}

function CapacidadesTab() {
  const { t } = useTranslation()
  const { data, loading } = useFetch<Capability[]>('/digital-thread/capabilities', true)
  if (loading) return <p className="text-slate-400">{t('digitalThreadDashboard.loading')}</p>
  return <Section title={t('digitalThreadDashboard.capacidadesDeProduccion')}>
    {data && <Table cols={[{ key: 'machine_id', label: t('digitalThreadDashboard.machine') }, { key: 'product_id', label: t('digitalThreadDashboard.product') }, { key: 'die_id', label: t('digitalThreadDashboard.die') }, { key: 'capability_type', label: t('digitalThreadDashboard.capability') }, { key: 'max_strokes_per_hour', label: t('digitalThreadDashboard.maxStrokesPerHour') }, { key: 'oee_baseline', label: t('digitalThreadDashboard.oeeBaseline') }, { key: 'operator_skill_required', label: t('digitalThreadDashboard.skillRequired') }]} rows={data}
      render={{ capability_type: (v: string) => <span className={`px-2 py-0.5 rounded text-xs font-bold ${CAP_COLORS[v] || 'bg-slate-600 text-slate-200'}`}>{v}</span>, oee_baseline: (v: number) => v != null ? (v * 100).toFixed(1) + '%' : '-' }} />}
  </Section>
}

function RelevosTab() {
  const { t } = useTranslation()
  const { data, loading } = useFetch<Handover[]>('/digital-thread/handovers', true)
  const [expanded, setExpanded] = useState<number | null>(null)
  if (loading) return <p className="text-slate-400">{t('digitalThreadDashboard.loading')}</p>
  return <Section title={t('digitalThreadDashboard.relevosDeTurno')}>
    {data && <div className="overflow-x-auto"><table className="w-full text-sm text-left">
      <thead className="bg-slate-700 text-slate-300 text-xs uppercase">
        <tr><th className="px-3 py-2">{t('digitalThreadDashboard.date')}</th><th className="px-3 py-2">{t('digitalThreadDashboard.from')}</th><th className="px-3 py-2">{t('digitalThreadDashboard.to')}</th><th className="px-3 py-2">{t('digitalThreadDashboard.area')}</th><th className="px-3 py-2">{t('digitalThreadDashboard.machinesRunning')}</th><th className="px-3 py-2">{t('digitalThreadDashboard.machinesDown')}</th><th className="px-3 py-2">{t('digitalThreadDashboard.incidents')}</th><th className="px-3 py-2">{t('digitalThreadDashboard.ack')}</th><th className="px-3 py-2"></th></tr>
      </thead>
      <tbody>{data.map((r, i) => <React.Fragment key={i}>
        <tr className="border-b border-slate-700 hover:bg-slate-750">
          <td className="px-3 py-2 text-slate-300">{r.handover_date ? new Date(r.handover_date).toLocaleDateString() : '-'}</td>
          <td className="px-3 py-2 text-slate-300">{r.from_shift}</td>
          <td className="px-3 py-2 text-slate-300">{r.to_shift}</td>
          <td className="px-3 py-2 text-slate-300">{r.area_name}</td>
          <td className="px-3 py-2 text-green-400">{r.machines_running}</td>
          <td className="px-3 py-2 text-red-400">{r.machines_down}</td>
          <td className="px-3 py-2 text-yellow-400">{r.open_incidents}</td>
          <td className="px-3 py-2">{r.acknowledged ? <span className="text-green-400">{t('digitalThreadDashboard.ok')}</span> : <span className="text-red-400">{t('digitalThreadDashboard.pending')}</span>}</td>
          <td className="px-3 py-2"><button onClick={() => setExpanded(expanded === i ? null : i)} className="text-blue-400 hover:text-blue-300 text-xs">{expanded === i ? t('digitalThreadDashboard.close') : t('digitalThreadDashboard.details')}</button></td>
        </tr>
        {expanded === i && <tr className="bg-slate-800"><td colSpan={9} className="px-4 py-3 text-xs text-slate-400">
          <div className="mb-1"><strong className="text-slate-300">{t('digitalThreadDashboard.summary')}:</strong> {r.production_summary || t('digitalThreadDashboard.noData')}</div>
          <div><strong className="text-slate-300">{t('digitalThreadDashboard.notes')}:</strong> {r.issues_notes || t('digitalThreadDashboard.noNotes')}</div>
        </td></tr>}
      </React.Fragment>)}</tbody>
    </table></div>}
  </Section>
}

function ParametrosTab() {
  const { t } = useTranslation()
  const { data, loading } = useFetch<ProcessParameter[]>('/digital-thread/parameters', true)
  if (loading) return <p className="text-slate-400">{t('digitalThreadDashboard.loading')}</p>
  return <Section title={t('digitalThreadDashboard.processParameters')}>
    {data && <Table cols={[{ key: 'machine_id', label: t('digitalThreadDashboard.machine') }, { key: 'param_name', label: t('digitalThreadDashboard.parameter') }, { key: 'nominal_value', label: t('digitalThreadDashboard.nominal') }, { key: 'tolerance_plus', label: t('digitalThreadDashboard.tolPlus') }, { key: 'tolerance_minus', label: t('digitalThreadDashboard.tolMinus') }, { key: 'min_value', label: t('digitalThreadDashboard.min') }, { key: 'max_value', label: t('digitalThreadDashboard.max') }, { key: 'is_critical', label: t('digitalThreadDashboard.critical') }, { key: 'category', label: t('digitalThreadDashboard.category') }]} rows={data}
      render={{ is_critical: (v: boolean) => v ? <span className="text-red-400 font-bold">{t('digitalThreadDashboard.yes')}</span> : <span className="text-slate-500">{t('digitalThreadDashboard.no')}</span>, param_name: (v: string, r: TableRow) => <span className={r.is_critical ? 'text-red-300 font-bold' : ''}>{v}</span> }} />}
  </Section>
}

export default function DigitalThreadDashboard() {
  const { t } = useTranslation()
  const [tab, setTab] = useState<Tab>('censo')

  const TABS: { key: Tab; label: string }[] = [
    { key: 'censo', label: t('digitalThread.censusSystem') },
    { key: 'thread', label: t('digitalThread.digitalThread') },
    { key: 'rendimiento', label: t('digitalThread.performanceDb') },
    { key: 'capacidades', label: t('digitalThread.capacities') },
    { key: 'relevos', label: t('digitalThread.shifts') },
    { key: 'parametros', label: t('digitalThread.processParameters') },
  ]

  return (
    <div className="min-h-screen bg-slate-900 text-white p-6">
      <h1 className="text-2xl font-bold text-blue-300 mb-1">{t('digitalThread.title')}</h1>
      <p className="text-slate-500 text-sm mb-4">{t('digitalThread.subtitle')}</p>
      <div className="flex flex-wrap gap-1 mb-6 border-b border-slate-700 pb-2">
        {TABS.map(tabItem => (
          <button key={tabItem.key} onClick={() => setTab(tabItem.key)}
            className={`px-4 py-2 rounded-t text-sm font-medium transition-colors ${tab === tabItem.key ? 'bg-blue-900 text-blue-200 border-b-2 border-blue-400' : 'text-slate-400 hover:text-slate-200 hover:bg-slate-800'}`}>
            {tabItem.label}
          </button>
        ))}
      </div>
      {tab === 'censo' && <CensoTab />}
      {tab === 'thread' && <ThreadTab />}
      {tab === 'rendimiento' && <RendimientoTab />}
      {tab === 'capacidades' && <CapacidadesTab />}
      {tab === 'relevos' && <RelevosTab />}
      {tab === 'parametros' && <ParametrosTab />}
    </div>
  )
}
