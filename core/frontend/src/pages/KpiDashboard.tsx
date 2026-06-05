/**
 * KPI Dashboard Avanzado — PaverBD Fase 4
 * MTBF, MTTR, Disponibilidad, Tendencia de Costes, Desgaste, Alertas Predictivas
 * Graficos interactivos con Recharts
 */
import { useState, useCallback } from 'react'
import {
  Activity, TrendingUp, AlertTriangle, BarChart3, Shield,
  Clock, Wrench, DollarSign, FileText, FileSpreadsheet, Download,
} from 'lucide-react'
import api from '../services/api'
import {
  BarChart, Bar, XAxis, YAxis, CartesianGrid, Tooltip, Legend,
  ResponsiveContainer, PieChart, Pie, Cell, AreaChart, Area,
  ComposedChart, Line,
} from 'recharts'
import { Card, Badge, StatsCard } from '../components/ui'
import {
  useMtbfMttr, useCostTrends, useComponentWear,
  useWoFlowStats, usePredictiveAlerts,
} from '../hooks/useApi'
import { useTranslation } from 'react-i18next'

type MtbfRow = {
  die_number: string; completed_wos: number; mttr_hours: number;
  mtbf_days: number; availability_pct: number; total_downtime_hours: number;
}
type CostRow = {
  month: string; completed_wos: number; total_labor_hours: number;
  total_parts_cost: number; total_cost: number; avg_cost_per_wo: number;
}
type WearRow = {
  instance_id: string; barcode_id: string; position_code: string;
  die_number: string; component_category: string; current_length_mm: number;
  nominal_length_mm: number; minimum_safe_length_mm: number;
  wear_pct: number; remaining_mm: number; severity: string;
  regrind_count: number; cycles_remaining: number;
}
type Alert = {
  type: string; severity: string; title: string; detail: string;
  entity: { die_number: string; barcode?: string };
}
type FlowStats = {
  total_wos: number; completed: number; cancelled: number; in_flight: number;
  completion_rate: number; avg_hours_to_start: number | null;
  avg_mttr_hours: number | null; avg_cost: number | null;
  preventive_count: number; corrective_count: number; predictive_count: number;
}

const severityColors: Record<string, string> = {
  critical: 'bg-red-100 text-red-800 border-red-200',
  high: 'bg-orange-100 text-orange-800 border-orange-200',
  medium: 'bg-yellow-100 text-yellow-800 border-yellow-200',
  low: 'bg-green-100 text-green-800 border-green-200',
}

const PAVER_BLUE = '#1e3a5f'
const PAVER_GOLD = '#d4a843'
const PIE_COLORS = ['#3b82f6', '#ef4444', '#8b5cf6']

export default function KpiDashboard() {
  const { t } = useTranslation()
  const [months, setMonths] = useState(6)
  const [exporting, setExporting] = useState<'pdf' | 'excel' | null>(null)

  const handleExport = useCallback(async (format: 'pdf' | 'excel') => {
    setExporting(format)
    try {
      const url = format === 'pdf'
        ? `/exports/pdf/kpi-report?months=${months}`
        : `/exports/excel/kpi-report?months=${months}`
      const resp = await api.get(url, { responseType: 'blob' })
      const blob = new Blob([resp.data])
      const link = document.createElement('a')
      link.href = URL.createObjectURL(blob)
      link.download = format === 'pdf'
        ? `KPI_Report_${months}m.pdf`
        : `KPI_Report_${months}m.xlsx`
      link.click()
      URL.revokeObjectURL(link.href)
    } catch {
      alert(t('kpiDashboard.errorAlExportar'))
    } finally {
      setExporting(null)
    }
  }, [months, t])

  const { data: mtbfData, isLoading: loadingMtbf } = useMtbfMttr(months)
  const { data: costData } = useCostTrends(12)
  const { data: wearData } = useComponentWear()
  const { data: flowStats } = useWoFlowStats(months)
  const { data: alertsData } = usePredictiveAlerts()

  const mtbf = (mtbfData as MtbfRow[]) || []
  const costs = (costData as CostRow[]) || []
  const wear = (wearData as WearRow[]) || []
  const flow = flowStats as FlowStats | undefined
  const alerts = alertsData as { total_alerts: number; by_severity: Record<string, number>; alerts: Alert[] } | undefined

  if (loadingMtbf) {
    return <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
      {[...Array(4)].map((_, i) => <div key={i} className="h-32 bg-white rounded-xl animate-pulse" />)}
    </div>
  }

  // Calcular promedios globales
  const avgMttr = mtbf.length > 0
    ? mtbf.reduce((a, b) => a + b.mttr_hours, 0) / mtbf.filter(m => m.completed_wos > 0).length || 0
    : 0
  const avgMtbf = mtbf.length > 0
    ? mtbf.filter(m => m.mtbf_days > 0).reduce((a, b) => a + b.mtbf_days, 0) / mtbf.filter(m => m.mtbf_days > 0).length || 0
    : 0
  const avgAvailability = mtbf.length > 0
    ? mtbf.reduce((a, b) => a + b.availability_pct, 0) / mtbf.length
    : 100

  // Coste total periodo
  const totalCost = costs.reduce((a, b) => a + b.total_cost, 0)

  // Datos para grafico costes
  const costChartData = costs.map(c => ({
    mes: c.month.slice(5),
    'Coste Labor': +(c.total_labor_hours * 35).toFixed(0),
    'Coste Piezas': +c.total_parts_cost.toFixed(0),
    'Coste Total': +c.total_cost.toFixed(0),
    OTs: c.completed_wos,
  }))

  // Datos para pie chart tipo mantenimiento
  const maintenancePieData = flow ? [
    { name: 'Preventivo', value: flow.preventive_count },
    { name: 'Correctivo', value: flow.corrective_count },
    { name: 'Predictivo', value: flow.predictive_count },
  ].filter(d => d.value > 0) : []

  // Datos para MTBF/MTTR bar chart (top 10)
  const mtbfChartData = mtbf.slice(0, 10).map(m => ({
    troquel: m.die_number,
    'MTTR (h)': +m.mttr_hours.toFixed(1),
    'MTBF (d)': +m.mtbf_days.toFixed(0),
    'Disp. %': +m.availability_pct.toFixed(1),
  }))

  // Datos para desgaste scatter (top 15)
  const wearChartData = wear.slice(0, 15).map(w => ({
    name: `${w.die_number}/${w.position_code}`,
    desgaste: +w.wear_pct.toFixed(1),
    restante: +w.remaining_mm.toFixed(2),
    severity: w.severity,
  }))

  return (
    <div className="space-y-6">
      <div className="flex items-center justify-between flex-wrap gap-3">
        <h1 className="text-2xl font-bold text-gray-800 flex items-center gap-2">
          <BarChart3 size={24} className="text-paver-blue" /> {t('kpiDashboard.title')}
        </h1>
        <div className="flex items-center gap-2">
          <button
            onClick={() => handleExport('pdf')}
            disabled={exporting !== null}
            className="flex items-center gap-1.5 px-3 py-1.5 text-sm font-medium text-red-700 bg-red-50 border border-red-200 rounded-lg hover:bg-red-100 disabled:opacity-50 transition-colors"
          >
            {exporting === 'pdf' ? <Download size={14} className="animate-bounce" /> : <FileText size={14} />}
            PDF
          </button>
          <button
            onClick={() => handleExport('excel')}
            disabled={exporting !== null}
            className="flex items-center gap-1.5 px-3 py-1.5 text-sm font-medium text-green-700 bg-green-50 border border-green-200 rounded-lg hover:bg-green-100 disabled:opacity-50 transition-colors"
          >
            {exporting === 'excel' ? <Download size={14} className="animate-bounce" /> : <FileSpreadsheet size={14} />}
            Excel
          </button>
          <select
            className="border rounded-lg px-3 py-1.5 text-sm bg-white"
            value={months}
            onChange={e => setMonths(Number(e.target.value))}
          >
            <option value={3}>{t('kpiDashboard.tresMeses')}</option>
            <option value={6}>{t('kpiDashboard.seisMeses')}</option>
            <option value={12}>{t('kpiDashboard.doceMeses')}</option>
            <option value={24}>{t('kpiDashboard.veinticuatroMeses')}</option>
          </select>
        </div>
      </div>

      {/* ── Resumen KPIs ── */}
      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        <StatsCard icon={<Clock size={22} />} label={t('kpiDashboard.mttrPromedio')} value={`${avgMttr.toFixed(1)}h`} color="blue" />
        <StatsCard icon={<Activity size={22} />} label={t('kpiDashboard.mtbfPromedio')} value={`${avgMtbf.toFixed(0)}d`} color="green" />
        <StatsCard icon={<Shield size={22} />} label={t('kpiDashboard.disponibilidad')} value={`${avgAvailability.toFixed(1)}%`} color="gold" />
        <StatsCard icon={<DollarSign size={22} />} label={`${t('kpiDashboard.costeTotalMeses')} ${months}m`} value={`${totalCost.toFixed(0)} EUR`} color="orange" />
      </div>

      {/* ── Flujo OTs + Pie Chart tipo mantenimiento ── */}
      {flow && (
        <div className="grid grid-cols-1 lg:grid-cols-3 gap-6">
          <Card title={t('kpiDashboard.flujoDeOrdenesDeTrabajo')} className="lg:col-span-2">
            <div className="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-6 gap-4 text-center">
              <div>
                <p className="text-2xl font-bold text-gray-800">{flow.total_wos}</p>
                <p className="text-xs text-gray-600 dark:text-gray-300">{t('kpiDashboard.totalOts')}</p>
              </div>
              <div>
                <p className="text-2xl font-bold text-green-600">{flow.completed}</p>
                <p className="text-xs text-gray-600 dark:text-gray-300">{t('kpiDashboard.completadas')}</p>
              </div>
              <div>
                <p className="text-2xl font-bold text-paver-blue">{flow.in_flight}</p>
                <p className="text-xs text-gray-600 dark:text-gray-300">{t('kpiDashboard.enCurso')}</p>
              </div>
              <div>
                <p className="text-2xl font-bold text-red-500">{flow.cancelled}</p>
                <p className="text-xs text-gray-600 dark:text-gray-300">{t('kpiDashboard.canceladas')}</p>
              </div>
              <div>
                <p className="text-2xl font-bold text-paver-gold">{flow.completion_rate?.toFixed(1)}%</p>
                <p className="text-xs text-gray-600 dark:text-gray-300">{t('kpiDashboard.tasaCompletado')}</p>
              </div>
              <div>
                <p className="text-2xl font-bold text-gray-800">{flow.avg_cost?.toFixed(0) || '-'} EUR</p>
                <p className="text-xs text-gray-600 dark:text-gray-300">{t('kpiDashboard.costeMedioOt')}</p>
              </div>
            </div>
          </Card>

          {/* Pie chart tipo mantenimiento */}
          <Card title={t('kpiDashboard.tipoMantenimiento')}>
            {maintenancePieData.length > 0 ? (
              <ResponsiveContainer width="100%" height={180}>
                <PieChart>
                  <Pie
                    data={maintenancePieData}
                    cx="50%"
                    cy="50%"
                    innerRadius={40}
                    outerRadius={70}
                    paddingAngle={3}
                    dataKey="value"
                    label={({ name, value }) => `${name}: ${value}`}
                  >
                    {maintenancePieData.map((_, i) => (
                      <Cell key={i} fill={PIE_COLORS[i % PIE_COLORS.length]} />
                    ))}
                  </Pie>
                  <Tooltip />
                </PieChart>
              </ResponsiveContainer>
            ) : (
              <p className="text-center py-8 text-gray-500 dark:text-gray-400">{t('kpiDashboard.sinDatos')}</p>
            )}
          </Card>
        </div>
      )}

      {/* ── Tendencia de Costes (AreaChart) + MTBF/MTTR (ComposedChart) ── */}
      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <Card title={t('kpiDashboard.tendenciaCostes')}>
          {costChartData.length > 0 ? (
            <ResponsiveContainer width="100%" height={300}>
              <AreaChart data={costChartData} margin={{ top: 5, right: 20, bottom: 5, left: 0 }}>
                <CartesianGrid strokeDasharray="3 3" stroke="#f0f0f0" />
                <XAxis dataKey="mes" tick={{ fontSize: 11 }} />
                <YAxis tick={{ fontSize: 11 }} tickFormatter={v => `${v}€`} />
                <Tooltip
                  formatter={(value) => [`${Number(value).toLocaleString('es-ES')} EUR`]}
                  labelFormatter={l => `${t('kpiDashboard.mes')}: ${l}`}
                />
                <Legend wrapperStyle={{ fontSize: 12 }} />
                <Area type="monotone" dataKey={t('kpiDashboard.costeLabor')} stackId="1" fill={PAVER_BLUE} stroke={PAVER_BLUE} fillOpacity={0.6} />
                <Area type="monotone" dataKey={t('kpiDashboard.costePiezas')} stackId="1" fill={PAVER_GOLD} stroke={PAVER_GOLD} fillOpacity={0.6} />
              </AreaChart>
            </ResponsiveContainer>
          ) : (
            <p className="text-center py-8 text-gray-500 dark:text-gray-400">{t('kpiDashboard.sinDatosCostes')}</p>
          )}
          {/* Resumen */}
          {costs.length > 0 && (
            <div className="grid grid-cols-3 gap-3 pt-3 border-t text-center text-sm mt-3">
              <div>
                <p className="font-semibold text-gray-800">{costs.reduce((a, b) => a + b.completed_wos, 0)}</p>
                <p className="text-xs text-gray-600 dark:text-gray-300">{t('kpiDashboard.otCompletadas')}</p>
              </div>
              <div>
                <p className="font-semibold text-gray-800">{costs.reduce((a, b) => a + b.total_labor_hours, 0).toFixed(0)}h</p>
                <p className="text-xs text-gray-600 dark:text-gray-300">{t('kpiDashboard.horasLabor')}</p>
              </div>
              <div>
                <p className="font-semibold" style={{ color: PAVER_BLUE }}>{totalCost.toFixed(0)} EUR</p>
                <p className="text-xs text-gray-600 dark:text-gray-300">{t('kpiDashboard.costeTotalResumen')}</p>
              </div>
            </div>
          )}
        </Card>

        {/* ── MTBF / MTTR Grafico combinado ── */}
        <Card title={t('kpiDashboard.mtbfMttrTop10')}>
          {mtbfChartData.length > 0 ? (
            <ResponsiveContainer width="100%" height={300}>
              <ComposedChart data={mtbfChartData} margin={{ top: 5, right: 20, bottom: 5, left: 0 }}>
                <CartesianGrid strokeDasharray="3 3" stroke="#f0f0f0" />
                <XAxis dataKey="troquel" tick={{ fontSize: 10 }} angle={-30} textAnchor="end" height={50} />
                <YAxis yAxisId="left" tick={{ fontSize: 11 }} />
                <YAxis yAxisId="right" orientation="right" tick={{ fontSize: 11 }} domain={[0, 100]} tickFormatter={v => `${v}%`} />
                <Tooltip />
                <Legend wrapperStyle={{ fontSize: 12 }} />
                <Bar yAxisId="left" dataKey={t('kpiDashboard.mttrHoras')} fill="#ef4444" radius={[4, 4, 0, 0]} barSize={16} />
                <Bar yAxisId="left" dataKey={t('kpiDashboard.mtbfDias')} fill={PAVER_BLUE} radius={[4, 4, 0, 0]} barSize={16} />
                <Line yAxisId="right" type="monotone" dataKey={t('kpiDashboard.dispPct')} stroke={PAVER_GOLD} strokeWidth={2} dot={{ r: 4 }} />
              </ComposedChart>
            </ResponsiveContainer>
          ) : (
            <p className="text-center py-8 text-gray-500 dark:text-gray-400">{t('kpiDashboard.sinDatosMantenimiento')}</p>
          )}
        </Card>
      </div>

      {/* ── Tabla MTBF/MTTR completa ── */}
      <Card title={t('kpiDashboard.mtbfMttrDetalle')}>
        <div className="overflow-x-auto max-h-80">
          <table className="w-full text-sm">
            <thead className="sticky top-0 bg-white">
              <tr className="text-left text-gray-600 dark:text-gray-300 border-b">
                <th className="py-2 pr-3">{t('kpiDashboard.troquel')}</th>
                <th className="py-2 pr-3 text-right">{t('kpiDashboard.ots')}</th>
                <th className="py-2 pr-3 text-right">{t('kpiDashboard.mttrHoras')}</th>
                <th className="py-2 pr-3 text-right">{t('kpiDashboard.mtbfDias')}</th>
                <th className="py-2 text-right">{t('kpiDashboard.dispPct')}</th>
              </tr>
            </thead>
            <tbody>
              {mtbf.map(m => (
                <tr key={m.die_number} className="border-b last:border-0 hover:bg-gray-50">
                  <td className="py-2 pr-3 font-mono font-medium">{m.die_number}</td>
                  <td className="py-2 pr-3 text-right">{m.completed_wos}</td>
                  <td className="py-2 pr-3 text-right">
                    <span className={m.mttr_hours > 24 ? 'text-red-600 font-semibold' : ''}>
                      {m.mttr_hours.toFixed(1)}
                    </span>
                  </td>
                  <td className="py-2 pr-3 text-right">
                    <span className={m.mtbf_days > 0 && m.mtbf_days < 7 ? 'text-orange-600 font-semibold' : ''}>
                      {m.mtbf_days > 0 ? m.mtbf_days.toFixed(0) : '-'}
                    </span>
                  </td>
                  <td className="py-2 text-right">
                    <span className={`px-2 py-0.5 rounded text-xs font-medium ${
                      m.availability_pct >= 95 ? 'bg-green-100 text-green-700' :
                      m.availability_pct >= 80 ? 'bg-yellow-100 text-yellow-700' :
                      'bg-red-100 text-red-700'
                    }`}>
                      {m.availability_pct.toFixed(1)}%
                    </span>
                  </td>
                </tr>
              ))}
              {mtbf.length === 0 && (
                <tr><td colSpan={5} className="text-center py-6 text-gray-500 dark:text-gray-400">{t('kpiDashboard.sinDatosMantenimiento')}</td></tr>
              )}
            </tbody>
          </table>
        </div>
      </Card>

      {/* ── Desgaste de Componentes — Grafico + Tabla ── */}
      <Card title={`${t('kpiDashboard.analisisDesgaste')} (${wear.length} ${t('kpiDashboard.instancias')})`}>
        {/* Bar chart desgaste top 15 */}
        {wearChartData.length > 0 && (
          <div className="mb-4">
            <ResponsiveContainer width="100%" height={220}>
              <BarChart data={wearChartData} margin={{ top: 5, right: 20, bottom: 5, left: 0 }}>
                <CartesianGrid strokeDasharray="3 3" stroke="#f0f0f0" />
                <XAxis dataKey="name" tick={{ fontSize: 9 }} angle={-35} textAnchor="end" height={55} />
                <YAxis tick={{ fontSize: 11 }} domain={[0, 100]} tickFormatter={v => `${v}%`} />
                <Tooltip formatter={(value) => [`${value}%`, t('kpiDashboard.desgaste')]} />
                <Bar dataKey={t('kpiDashboard.desgaste')} radius={[4, 4, 0, 0]}>
                  {wearChartData.map((entry, i) => (
                    <Cell
                      key={i}
                      fill={entry.severity === 'critical' ? '#ef4444' :
                            entry.severity === 'high' ? '#f97316' :
                            entry.severity === 'medium' ? '#eab308' : '#22c55e'}
                    />
                  ))}
                </Bar>
              </BarChart>
            </ResponsiveContainer>
          </div>
        )}
        <div className="overflow-x-auto max-h-80">
          <table className="w-full text-sm">
            <thead className="sticky top-0 bg-white">
              <tr className="text-left text-gray-600 dark:text-gray-300 border-b">
                <th className="py-2 pr-2">{t('kpiDashboard.troquel')}</th>
                <th className="py-2 pr-2">{t('kpiDashboard.pos')}</th>
                <th className="py-2 pr-2">{t('kpiDashboard.barcode')}</th>
                <th className="py-2 pr-2">{t('kpiDashboard.categoria')}</th>
                <th className="py-2 pr-2 text-right">{t('kpiDashboard.longMm')}</th>
                <th className="py-2 pr-2 text-right">{t('kpiDashboard.desgaste')}</th>
                <th className="py-2 pr-2 text-right">{t('kpiDashboard.restante')}</th>
                <th className="py-2 pr-2 text-right">{t('kpiDashboard.rectif')}</th>
                <th className="py-2">{t('kpiDashboard.nivel')}</th>
              </tr>
            </thead>
            <tbody>
              {wear.map(w => (
                <tr key={w.instance_id} className="border-b last:border-0 hover:bg-gray-50">
                  <td className="py-1.5 pr-2 font-mono text-xs">{w.die_number}</td>
                  <td className="py-1.5 pr-2 font-mono text-xs">{w.position_code}</td>
                  <td className="py-1.5 pr-2 font-mono text-[11px] text-gray-600 dark:text-gray-300">{w.barcode_id}</td>
                  <td className="py-1.5 pr-2 text-xs capitalize">{w.component_category}</td>
                  <td className="py-1.5 pr-2 text-right text-xs">
                    {w.current_length_mm?.toFixed(2)} / {w.nominal_length_mm?.toFixed(2)}
                  </td>
                  <td className="py-1.5 pr-2 text-right">
                    <div className="flex items-center gap-1 justify-end">
                      <div className="w-16 bg-gray-100 rounded-full h-2 overflow-hidden">
                        <div
                          className={`h-full rounded-full ${
                            w.wear_pct > 80 ? 'bg-red-500' :
                            w.wear_pct > 50 ? 'bg-yellow-500' :
                            'bg-green-500'
                          }`}
                          style={{ width: `${Math.min(w.wear_pct, 100)}%` }}
                        />
                      </div>
                      <span className="text-xs w-10 text-right">{w.wear_pct?.toFixed(0)}%</span>
                    </div>
                  </td>
                  <td className="py-1.5 pr-2 text-right text-xs">{w.remaining_mm?.toFixed(2)} mm</td>
                  <td className="py-1.5 pr-2 text-right text-xs">{w.regrind_count}/{w.regrind_count + w.cycles_remaining}</td>
                  <td className="py-1.5">
                    <span className={`px-2 py-0.5 rounded text-[10px] font-medium border ${severityColors[w.severity] || severityColors.low}`}>
                      {w.severity}
                    </span>
                  </td>
                </tr>
              ))}
              {wear.length === 0 && (
                <tr><td colSpan={9} className="text-center py-6 text-gray-500 dark:text-gray-400">{t('kpiDashboard.sinInstanciasActivas')}</td></tr>
              )}
            </tbody>
          </table>
        </div>
      </Card>

      {/* ── Alertas Predictivas ── */}
      {alerts && (
        <Card title={`${t('kpiDashboard.alertasPredictivas')} (${alerts.total_alerts})`}>
          {alerts.total_alerts > 0 ? (
            <>
              <div className="flex gap-3 mb-4 text-sm">
                {alerts.by_severity.critical > 0 && (
                  <span className="px-3 py-1 rounded-full bg-red-100 text-red-700 font-medium">
                    {alerts.by_severity.critical} {t('kpiDashboard.criticas')}
                  </span>
                )}
                {alerts.by_severity.high > 0 && (
                  <span className="px-3 py-1 rounded-full bg-orange-100 text-orange-700 font-medium">
                    {alerts.by_severity.high} {t('kpiDashboard.altas')}
                  </span>
                )}
                {alerts.by_severity.medium > 0 && (
                  <span className="px-3 py-1 rounded-full bg-yellow-100 text-yellow-700 font-medium">
                    {alerts.by_severity.medium} {t('kpiDashboard.medias')}
                  </span>
                )}
              </div>
              <div className="space-y-2 max-h-72 overflow-y-auto">
                {alerts.alerts.map((a: Alert, i: number) => (
                  <div key={i} className={`p-3 rounded-lg border ${severityColors[a.severity] || severityColors.low}`}>
                    <div className="flex items-start justify-between">
                      <div>
                        <p className="font-medium text-sm flex items-center gap-2">
                          {a.type === 'wear' && <Wrench size={14} />}
                          {a.type === 'overdue' && <Clock size={14} />}
                          {a.type === 'frequent_failure' && <AlertTriangle size={14} />}
                          {a.type === 'regrind_exhausted' && <TrendingUp size={14} />}
                          {a.title}
                        </p>
                        <p className="text-xs mt-1 opacity-80">{a.detail}</p>
                      </div>
                      <Badge value={a.severity} type="custom" />
                    </div>
                  </div>
                ))}
              </div>
            </>
          ) : (
            <div className="text-center py-8">
              <Shield size={32} className="mx-auto text-green-400 mb-2" />
              <p className="text-gray-600 dark:text-gray-300">{t('kpiDashboard.sinAlertasActivas')} {t('kpiDashboard.sistemaOperandoNormalmente')}</p>
            </div>
          )}
        </Card>
      )}
    </div>
  )
}
