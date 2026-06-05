import { useState, useEffect } from 'react'
import { useTranslation } from 'react-i18next'
import api from '../services/api'

type Tab = 'fmea' | 'spc' | '8d' | 'capa' | 'control-plans'

interface SummaryCard { label: string; value: string | number; color: string }

const TABS: { key: Tab; label: string }[] = [
  { key: 'fmea', label: 'FMEA' },
  { key: 'spc', label: 'SPC' },
  { key: '8d', label: '8D' },
  { key: 'capa', label: 'CAPA' },
  { key: 'control-plans', label: 'Planes Control' },
]

const statusColor = (map: Record<string, string>, val: string) => map[val] ?? 'bg-gray-100 text-gray-800'

const FMEA_STATUS: Record<string, string> = { DRAFT: 'bg-gray-100 text-gray-800', REVIEW: 'bg-yellow-100 text-yellow-800', APPROVED: 'bg-green-100 text-green-800', SUPERSEDED: 'bg-red-100 text-red-800' }
const SPC_CAP: Record<string, string> = { EXCELLENT: 'bg-green-100 text-green-800', CAPABLE: 'bg-blue-100 text-blue-800', MARGINAL: 'bg-yellow-100 text-yellow-800', INCAPABLE: 'bg-red-100 text-red-800' }
const D8_PRIO: Record<string, string> = { CRITICAL: 'bg-red-100 text-red-800', HIGH: 'bg-orange-100 text-orange-800', MEDIUM: 'bg-yellow-100 text-yellow-800', LOW: 'bg-green-100 text-green-800' }
const CAPA_STATUS: Record<string, string> = { OPEN: 'bg-blue-100 text-blue-800', IN_PROGRESS: 'bg-yellow-100 text-yellow-800', IMPLEMENTED: 'bg-purple-100 text-purple-800', VERIFIED: 'bg-green-100 text-green-800', CLOSED: 'bg-gray-100 text-gray-800' }

function Card({ label, value, color }: SummaryCard) {
  return (
    <div className={`rounded-lg p-4 ${color} shadow-sm`}>
      <p className="text-sm font-medium opacity-75">{label}</p>
      <p className="text-2xl font-bold mt-1">{value}</p>
    </div>
  )
}

function Badge({ text, colorClass }: { text: string; colorClass: string }) {
  return <span className={`px-2 py-1 rounded-full text-xs font-semibold ${colorClass}`}>{text}</span>
}

 
function Table({ columns, rows, renderRow, emptyMessage = 'Sin datos' }: { columns: string[]; rows: Record<string, any>[]; renderRow: (r: Record<string, any>, i: number) => React.ReactNode; emptyMessage?: string }) {
  return (
    <div className="overflow-x-auto rounded-lg border border-gray-200 mt-4">
      <table className="min-w-full divide-y divide-gray-200">
        <thead className="bg-gray-50">
          <tr>{columns.map(c => <th key={c} className="px-4 py-3 text-left text-xs font-semibold text-gray-600 uppercase tracking-wider">{c}</th>)}</tr>
        </thead>
        <tbody className="bg-white divide-y divide-gray-100">{rows.length ? rows.map(renderRow) : <tr><td colSpan={columns.length} className="px-4 py-8 text-center text-gray-500 dark:text-gray-400">{emptyMessage}</td></tr>}</tbody>
      </table>
    </div>
  )
}

export default function QualityAdvanced() {
  const { t } = useTranslation()
  const [tab, setTab] = useState<Tab>('fmea')
   
  const [data, setData] = useState<Record<string, any>[]>([])
   
  const [summary, setSummary] = useState<Record<string, any> | null>(null)
  const [loading, setLoading] = useState(false)

  useEffect(() => {
    const load = async () => {
      setLoading(true)
      try {
        switch (tab) {
          case 'fmea': {
            const [list, risk] = await Promise.all([api.get('/quality/fmea'), api.get('/quality/fmea/risk-summary')])
            setData(list.data); setSummary(risk.data); break
          }
          case 'spc': {
            const [status, charts] = await Promise.all([api.get('/quality/spc/status'), api.get('/quality/spc/charts')])
            setData(charts.data); setSummary(status.data); break
          }
          case '8d': {
            const res = await api.get('/quality/8d')
            setData(res.data); setSummary(null); break
          }
          case 'capa': {
            const [list, status] = await Promise.all([api.get('/quality/capa'), api.get('/quality/capa/status')])
            setData(list.data); setSummary(status.data); break
          }
          case 'control-plans': {
            const res = await api.get('/quality/control-plans-advanced')
            setData(res.data); setSummary(null); break
          }
        }
      } catch { setData([]); setSummary(null) }
      setLoading(false)
    }
    load()
  }, [tab])

  const fmeaCards: SummaryCard[] = summary ? [
    { label: t('qualityAdvanced.totalFmeas'), value: summary.total ?? 0, color: 'bg-blue-50' },
    { label: 'High Priority Items', value: summary.high_priority ?? 0, color: 'bg-red-50' },
    { label: 'Avg RPN', value: summary.avg_rpn?.toFixed(1) ?? '—', color: 'bg-yellow-50' },
    { label: 'Actions Pending', value: summary.actions_pending ?? 0, color: 'bg-orange-50' },
  ] : []

  const spcCards: SummaryCard[] = summary ? [
    { label: 'Active Charts', value: summary.active_charts ?? 0, color: 'bg-blue-50' },
    { label: 'Out of Control (30d)', value: summary.ooc_30d ?? 0, color: 'bg-red-50' },
    { label: 'Avg Cpk', value: summary.avg_cpk?.toFixed(2) ?? '—', color: 'bg-green-50' },
    { label: 'Incapable Processes', value: summary.incapable ?? 0, color: 'bg-yellow-50' },
  ] : []

  const d8Cards: SummaryCard[] = [
    { label: 'Open 8Ds', value: data.filter((r) => r.step_name !== 'D8').length, color: 'bg-blue-50' },
    { label: 'Avg Days Open', value: data.length ? (data.reduce((a: number, r) => a + ((r.days_open as number) ?? 0), 0) / data.length).toFixed(0) : '—', color: 'bg-yellow-50' },
    { label: 'Critical Priority', value: data.filter((r) => r.priority === 'CRITICAL').length, color: 'bg-red-50' },
    { label: 'At D4+', value: data.filter((r) => { const n = parseInt(String(r.step_name ?? '').replace('D', '') || '0'); return n >= 4 }).length, color: 'bg-green-50' },
  ]

  const capaCards: SummaryCard[] = summary ? [
    { label: 'Open CAPAs', value: summary.open ?? 0, color: 'bg-blue-50' },
    { label: 'Overdue', value: summary.overdue ?? 0, color: 'bg-red-50' },
    { label: 'Effective %', value: summary.effective_pct != null ? `${summary.effective_pct.toFixed(0)}%` : '—', color: 'bg-green-50' },
    { label: 'Avg Days to Complete', value: summary.avg_days?.toFixed(0) ?? '—', color: 'bg-yellow-50' },
  ] : []

  const renderCards = (cards: SummaryCard[]) => (
    <div className="grid grid-cols-2 lg:grid-cols-4 gap-4 mb-4">
      {cards.map(c => <Card key={c.label} {...c} />)}
    </div>
  )

  const renderTab = () => {
    if (loading) return <div className="flex justify-center py-16"><div className="animate-spin rounded-full h-8 w-8 border-b-2 border-blue-600" /></div>

    switch (tab) {
      case 'fmea':
        return <>
          {renderCards(fmeaCards)}
          <Table columns={['Code', 'Title', 'Type', 'Status', 'Items', 'High Prio', 'Avg RPN', 'Max RPN']} rows={data} emptyMessage={t('qualityAdvanced.noData')}
            renderRow={(r, i) => (
              <tr key={i} className="hover:bg-gray-50">
                <td className="px-4 py-3 text-sm font-mono">{r.fmea_code}</td>
                <td className="px-4 py-3 text-sm font-medium">{r.title}</td>
                <td className="px-4 py-3 text-sm">{r.fmea_type}</td>
                <td className="px-4 py-3"><Badge text={r.status} colorClass={statusColor(FMEA_STATUS, r.status)} /></td>
                <td className="px-4 py-3 text-sm text-center">{r.total_items}</td>
                <td className="px-4 py-3 text-sm text-center font-semibold text-red-600">{r.high_priority}</td>
                <td className="px-4 py-3 text-sm text-center">{r.avg_rpn?.toFixed(1)}</td>
                <td className="px-4 py-3 text-sm text-center font-semibold">{r.max_rpn}</td>
              </tr>
            )} />
        </>

      case 'spc':
        return <>
          {renderCards(spcCards)}
          <Table columns={['Code', 'Characteristic', 'Type', 'Machine', 'Cpk', 'Capability', 'OOC (30d)']} rows={data} emptyMessage={t('qualityAdvanced.noData')}
            renderRow={(r, i) => (
              <tr key={i} className="hover:bg-gray-50">
                <td className="px-4 py-3 text-sm font-mono">{r.chart_code}</td>
                <td className="px-4 py-3 text-sm font-medium">{r.characteristic_name}</td>
                <td className="px-4 py-3 text-sm">{r.chart_type}</td>
                <td className="px-4 py-3 text-sm">{r.machine_id}</td>
                <td className="px-4 py-3 text-sm text-center font-semibold">{r.latest_cpk?.toFixed(2)}</td>
                <td className="px-4 py-3"><Badge text={r.capability_status} colorClass={statusColor(SPC_CAP, r.capability_status)} /></td>
                <td className="px-4 py-3 text-sm text-center">{r.ooc_last_30d}</td>
              </tr>
            )} />
        </>

      case '8d':
        return <>
          {renderCards(d8Cards)}
          <Table columns={['Code', 'Title', 'Priority', 'Source', 'Step', 'Days Open', 'Created']} rows={data} emptyMessage={t('qualityAdvanced.noData')}
            renderRow={(r, i) => (
              <tr key={i} className="hover:bg-gray-50">
                <td className="px-4 py-3 text-sm font-mono">{r.report_code}</td>
                <td className="px-4 py-3 text-sm font-medium">{r.title}</td>
                <td className="px-4 py-3"><Badge text={r.priority} colorClass={statusColor(D8_PRIO, r.priority)} /></td>
                <td className="px-4 py-3 text-sm">{r.source}</td>
                <td className="px-4 py-3 text-sm font-semibold">{r.step_name}</td>
                <td className="px-4 py-3 text-sm text-center">{r.days_open}</td>
                <td className="px-4 py-3 text-sm text-gray-600 dark:text-gray-300">{r.created_at?.slice(0, 10)}</td>
              </tr>
            )} />
        </>

      case 'capa':
        return <>
          {renderCards(capaCards)}
          <Table columns={['Code', 'Title', 'Type', 'Status', 'Source', 'Target Date', 'Responsible']} rows={data} emptyMessage={t('qualityAdvanced.noData')}
            renderRow={(r, i) => (
              <tr key={i} className="hover:bg-gray-50">
                <td className="px-4 py-3 text-sm font-mono">{r.capa_code}</td>
                <td className="px-4 py-3 text-sm font-medium">{r.title}</td>
                <td className="px-4 py-3 text-sm">{r.capa_type}</td>
                <td className="px-4 py-3"><Badge text={r.status} colorClass={statusColor(CAPA_STATUS, r.status)} /></td>
                <td className="px-4 py-3 text-sm">{r.source_type}</td>
                <td className="px-4 py-3 text-sm">{r.target_date?.slice(0, 10)}</td>
                <td className="px-4 py-3 text-sm">{r.responsible_id}</td>
              </tr>
            )} />
        </>

      case 'control-plans':
        return <Table columns={['Code', 'Title', 'Type', 'FMEA Ref', 'Status', t('qualityAdvanced.revision')]} rows={data} emptyMessage={t('qualityAdvanced.noData')}
          renderRow={(r, i) => (
            <tr key={i} className="hover:bg-gray-50">
              <td className="px-4 py-3 text-sm font-mono">{r.cp_code}</td>
              <td className="px-4 py-3 text-sm font-medium">{r.title}</td>
              <td className="px-4 py-3 text-sm">{r.cp_type}</td>
              <td className="px-4 py-3 text-sm font-mono text-blue-600">{r.fmea_code ?? '—'}</td>
              <td className="px-4 py-3"><Badge text={r.status} colorClass={statusColor(FMEA_STATUS, r.status)} /></td>
              <td className="px-4 py-3 text-sm text-center">{r.revisión}</td>
            </tr>
          )} />
    }
  }

  return (
    <div className="p-6 max-w-full">
      <h1 className="text-2xl font-bold text-gray-900 mb-6">{t('qualityAdvanced.title')}</h1>
      <div className="border-b border-gray-200 mb-6">
        <nav className="flex space-x-1 -mb-px">
          {TABS.map(t => (
            <button key={t.key} onClick={() => setTab(t.key)}
              className={`px-4 py-2 text-sm font-medium rounded-t-lg transition-colors ${tab === t.key ? 'bg-white border border-b-white border-gray-200 text-blue-700' : 'text-gray-600 dark:text-gray-300 hover:text-gray-700 hover:bg-gray-50'}`}>
              {t.label}
            </button>
          ))}
        </nav>
      </div>
      {renderTab()}
    </div>
  )
}
