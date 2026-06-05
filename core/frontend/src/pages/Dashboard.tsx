import { useState, useEffect } from 'react'
import { useTranslation } from 'react-i18next'
import { normalizeApiList } from '../utils/normalizeApiList'
import { useNavigate } from 'react-router-dom'
import {
  Wrench, ClipboardList, AlertTriangle, Clock, Settings, ListOrdered,
  Activity, TrendingUp, Gauge, DollarSign, ShieldAlert, BarChart3, FileCheck,
  Factory, Package, Cpu, Users, FileText, ShoppingCart, Brain, Database,
  Layers, CheckCircle, Zap, Target, ArrowRight, Lightbulb, MessageSquare,
} from 'lucide-react'
import { StatsCard, Card, Badge } from '../components/ui'
import AiContextButton from '../components/AiContextButton'
import TutorialTooltip from '../components/TutorialTooltip'
import { AnomalyAlert, useAnomalyAlert } from '../components/AnomalyAlert'
import { useAuth } from '../contexts/AuthContext'
import {
  useDashboardSummary, useDieStatusDistribution, useRecentActivity,
  useMtbfMttr, useCostTrends, useWoFlowStats, usePredictiveAlerts
} from '../hooks/useApi'
import api from '../services/api'
import EntityLink from '../components/ui/EntityLink'

const statusColors: Record<string, string> = {
  active: 'bg-paver-green', design: 'bg-blue-500', maintenance: 'bg-paver-orange',
  manufacturing: 'bg-indigo-500', retired: 'bg-gray-400', scrapped: 'bg-paver-red',
}

const severityStyle: Record<string, string> = {
  critical: 'bg-red-100 text-red-700 border-red-300',
  high: 'bg-orange-100 text-orange-700 border-orange-300',
  medium: 'bg-yellow-100 text-yellow-700 border-yellow-300',
  low: 'bg-green-100 text-green-700 border-green-300',
}

function fmt(n: unknown, decimals = 1): string {
  if (n == null || n === '') return '-'
  const v = Number(n)
  return isNaN(v) ? '-' : v.toFixed(decimals)
}

function fmtEur(n: unknown): string {
  if (n == null) return '-'
  const v = Number(n)
  return isNaN(v) ? '-' : v.toLocaleString('es-ES', { style: 'currency', currency: 'EUR', maximumFractionDigits: 0 })
}

// ── Role-Specific Section Components ──────────────────────────────────────

function RoleHeader({ title, icon: Icon, color }: { title: string; icon: typeof Factory; color: string }) {
  return (
    <div className={`flex items-center gap-3 px-4 py-3 rounded-xl ${color} mb-4`}>
      <Icon size={22} className="text-white flex-shrink-0" />
      <h2 className="text-lg font-bold text-white">{title}</h2>
    </div>
  )
}

function QuickLink({ to, label, icon: Icon }: { to: string; label: string; icon: typeof Factory }) {
  const navigate = useNavigate()
  return (
    <button
      onClick={() => navigate(to)}
      className="flex items-center gap-2 px-3 py-2 bg-white rounded-lg border border-gray-200 hover:border-blue-300 hover:bg-blue-50 transition-colors text-sm text-gray-700"
    >
      <Icon size={14} />
      <span>{label}</span>
      <ArrowRight size={12} className="ml-auto text-gray-500 dark:text-gray-400" />
    </button>
  )
}

/** Producción: OEE, OFs activas, máquinas, produccion hoy */
function ProduccionDashboard() {
  const { t } = useTranslation()
  const [data, setData] = useState<Record<string, unknown>>({})
  const [machines, setMachines] = useState<Record<string, unknown>[]>([])
  const [ofs, setOfs] = useState<Record<string, unknown>[]>([])

  useEffect(() => {
    api.get('/production/dashboard').then(r => setData(r.data || {})).catch(() => {})
    api.get('/machines', { params: { limit: 10, status: 'running' } }).then(r => {
      setMachines((r.data?.items || r.data?.machines || []).slice(0, 6) as Record<string, unknown>[])
    }).catch(() => {})
    api.get('/manufacturing-orders', { params: { status: 'active', limit: 5 } }).then(r => {
      setOfs((r.data?.items || r.data?.manufacturing_orders || []).slice(0, 5) as Record<string, unknown>[])
    }).catch(() => {})
  }, [])

  const oee = Number(data.oee_avg) || 0

  return (
    <>
      <RoleHeader title={t('dashboard.panelProduction', 'Mi Panel: Producción')} icon={Factory} color="bg-gradient-to-r from-green-600 to-green-700" />
      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4 mb-4">
        <StatsCard icon={<Gauge size={22} />} label={t('dashboard.oeeActual', 'OEE Actual')} value={`${fmt(oee, 1)}%`} color="green" />
        <StatsCard icon={<Factory size={22} />} label={t('dashboard.ofsActive', 'OFs Activas')} value={ofs.length} color="blue" />
        <StatsCard icon={<Zap size={22} />} label={t('dashboard.machinesRunning', 'Máquinas en Marcha')} value={machines.length} color="orange" />
        <StatsCard icon={<Package size={22} />} label={t('dashboard.piecestoday', 'Piezas Hoy')} value={String(data.pieces_today ?? '-')} color="gold" />
      </div>
      <div className="grid grid-cols-1 lg:grid-cols-2 gap-4 mb-4">
        <Card title={t('dashboard.ofsActive', 'OFs Activas')} icon={<Factory size={16} className="text-blue-500" />}>
          <div className="space-y-2">
            {ofs.length > 0 ? ofs.map((of, i) => (
              <div key={i} className="flex items-center justify-between p-2 bg-blue-50 rounded-lg text-sm">
                <span className="font-medium text-gray-800">{(of.of_number || of.order_number || `OF-${i + 1}`) as string}</span>
                <span className="text-xs text-gray-600 dark:text-gray-300">{(of.product_name || of.description || '') as string}</span>
                <span className="px-2 py-0.5 bg-green-100 text-green-700 rounded text-xs font-medium">{t('dashboard.statusActive')}</span>
              </div>
            )) : <p className="text-center py-3 text-gray-500 dark:text-gray-400 text-sm">{t('dashboard.noOfsActive')}</p>}
          </div>
        </Card>
        <Card title={t('dashboard.machinesRunning', 'Máquinas en Marcha')} icon={<Zap size={16} className="text-orange-500" />}>
          <div className="grid grid-cols-2 gap-2">
            {machines.length > 0 ? machines.map((m, i) => (
              <div key={i} className="flex items-center gap-2 p-2 bg-green-50 rounded-lg">
                <div className="w-2 h-2 rounded-full bg-green-500 animate-pulse" />
                <span className="text-sm text-gray-700 truncate">{(m.machine_name || m.name || `M-${i + 1}`) as string}</span>
              </div>
            )) : <p className="col-span-2 text-center py-3 text-gray-500 dark:text-gray-400 text-sm">{t('dashboard.noMachinesRunning')}</p>}
          </div>
        </Card>
      </div>
      <div className="grid grid-cols-2 sm:grid-cols-4 gap-2 mb-6">
        <QuickLink to="/kiosk-production" label={t('dashboard.kiosk', 'Kiosco')} icon={Gauge} />
        <QuickLink to="/manufacturing-orders" label={t('dashboard.ofs', 'OFs')} icon={Factory} />
        <QuickLink to="/oee-dashboard" label={t('dashboard.oee', 'OEE')} icon={Activity} />
        <QuickLink to="/machines" label={t('dashboard.machines', 'Máquinas')} icon={Settings} />
      </div>
    </>
  )
}

/** Mantenimiento: OTs abiertas, vencidas, recambios, preventivo */
function MantenimientoDashboard() {
  const { t } = useTranslation()
  const [data, setData] = useState<Record<string, unknown>>({})
  const [overdueWOs, setOverdueWOs] = useState<Record<string, unknown>[]>([])

  useEffect(() => {
    api.get('/dashboard/gmao-summary').then(r => setData(r.data || {})).catch(() => {})
    api.get('/work-orders', { params: { status: 'overdue', limit: 5 } }).then(r => {
      setOverdueWOs((r.data?.work_orders || r.data?.items || []).slice(0, 5) as Record<string, unknown>[])
    }).catch(() => {})
  }, [])

  return (
    <>
      <RoleHeader title={t('dashboard.panelMaintenance', 'Mi Panel: Mantenimiento')} icon={Wrench} color="bg-gradient-to-r from-orange-600 to-orange-700" />
      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4 mb-4">
        <StatsCard icon={<ClipboardList size={22} />} label={t('dashboard.wosOpen', 'OTs Abiertas')} value={String(data.open_work_orders ?? '-')} color="blue" />
        <StatsCard icon={<AlertTriangle size={22} />} label={t('dashboard.wosOverdue', 'OTs Vencidas')} value={String(data.overdue_maintenance ?? '-')} color="red" />
        <StatsCard icon={<Package size={22} />} label={t('dashboard.stockLow', 'Stock Bajo')} value={String(data.low_stock_alerts ?? '-')} color="orange" />
        <StatsCard icon={<Clock size={22} />} label={t('dashboard.nextPreventive', 'Prox. Preventivo')} value={String(data.next_preventive ?? '-')} color="green" />
      </div>
      {overdueWOs.length > 0 && (
        <Card title={t('dashboard.wosOverdue', 'OTs Vencidas')} icon={<AlertTriangle size={16} className="text-red-500" />} className="mb-4">
          <div className="space-y-2">
            {overdueWOs.map((wo, i) => (
              <div key={i} className="flex items-center gap-3 p-2 bg-red-50 rounded-lg border border-red-200 text-sm">
                <AlertTriangle size={14} className="text-red-500 flex-shrink-0" />
                <span className="font-medium text-gray-800">{(wo.wo_number || '') as string}</span>
                <span className="text-xs text-gray-600 dark:text-gray-300 flex-1 truncate">{(wo.description || '') as string}</span>
                <span className="px-2 py-0.5 bg-red-100 text-red-700 rounded text-xs">{t('dashboard.statusOverdue')}</span>
              </div>
            ))}
          </div>
        </Card>
      )}
      <div className="grid grid-cols-2 sm:grid-cols-4 gap-2 mb-6">
        <QuickLink to="/work-orders" label={t('dashboard.wos', 'OTs')} icon={ClipboardList} />
        <QuickLink to="/maintenance-kanban" label={t('dashboard.kanbanMaintenance', 'Kanban Mto.')} icon={Layers} />
        <QuickLink to="/spare-parts" label={t('dashboard.spareParts', 'Recambios')} icon={Package} />
        <QuickLink to="/him" label={t('dashboard.him', 'HIM')} icon={Wrench} />
      </div>
    </>
  )
}

/** Ingeniería: Estudios viabilidad, OTs troqueles, planos */
function IngenieriaDashboard() {
  const { t } = useTranslation()
  const [feasibility, setFeasibility] = useState<Record<string, unknown>[]>([])
  const [dieWOs, setDieWOs] = useState<Record<string, unknown>[]>([])

  useEffect(() => {
    api.get('/engineering-workflow/feasibility', { params: { status: 'active', limit: 5 } }).then(r => {
      setFeasibility((r.data?.items || r.data?.studies || []).slice(0, 5) as Record<string, unknown>[])
    }).catch(() => {})
    api.get('/work-orders', { params: { wo_type: 'tool_build', limit: 5 } }).then(r => {
      setDieWOs((r.data?.work_orders || r.data?.items || []).slice(0, 5) as Record<string, unknown>[])
    }).catch(() => {})
  }, [])

  return (
    <>
      <RoleHeader title={t('dashboard.panelEngineering', 'Mi Panel: Ingeniería')} icon={Cpu} color="bg-gradient-to-r from-indigo-600 to-indigo-700" />
      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4 mb-4">
        <StatsCard icon={<FileText size={22} />} label={t('dashboard.studiesActive', 'Estudios Activos')} value={feasibility.length} color="blue" />
        <StatsCard icon={<Wrench size={22} />} label={t('dashboard.wosDies', 'OTs Troqueles')} value={dieWOs.length} color="orange" />
        <StatsCard icon={<Layers size={22} />} label={t('dashboard.drawingsPending', 'Planos Pendientes')} value="-" color="gold" />
        <StatsCard icon={<Target size={22} />} label={t('dashboard.budgets', 'Presupuestos')} value="-" color="green" />
      </div>
      <div className="grid grid-cols-1 lg:grid-cols-2 gap-4 mb-4">
        <Card title={t('dashboard.feasibilityStudies', 'Estudios de Viabilidad')} icon={<FileText size={16} className="text-indigo-500" />}>
          <div className="space-y-2">
            {feasibility.length > 0 ? feasibility.map((s, i) => (
              <div key={i} className="flex items-center justify-between p-2 bg-indigo-50 rounded-lg text-sm">
                <span className="font-medium text-gray-800">{(s.study_code || s.title || `EST-${i + 1}`) as string}</span>
                <span className="px-2 py-0.5 bg-indigo-100 text-indigo-700 rounded text-xs">{(s.status || t('dashboard.activeStudyStatus')) as string}</span>
              </div>
            )) : <p className="text-center py-3 text-gray-500 dark:text-gray-400 text-sm">{t('dashboard.noActiveStudies')}</p>}
          </div>
        </Card>
        <Card title={t('dashboard.wosWorkshop', 'OTs en Taller')} icon={<Wrench size={16} className="text-orange-500" />}>
          <div className="space-y-2">
            {dieWOs.length > 0 ? dieWOs.map((wo, i) => (
              <div key={i} className="flex items-center justify-between p-2 bg-orange-50 rounded-lg text-sm">
                <span className="font-medium text-gray-800">{(wo.wo_number || '') as string}</span>
                <span className="text-xs text-gray-600 dark:text-gray-300 truncate">{(wo.description || '') as string}</span>
              </div>
            )) : <p className="text-center py-3 text-gray-500 dark:text-gray-400 text-sm">{t('dashboard.noWosDies')}</p>}
          </div>
        </Card>
      </div>
      <div className="grid grid-cols-2 sm:grid-cols-4 gap-2 mb-6">
        <QuickLink to="/dies" label={t('dashboard.dies', 'Troqueles')} icon={Wrench} />
        <QuickLink to="/engineering/feasibility" label={t('dashboard.feasibility', 'Viabilidad')} icon={FileText} />
        <QuickLink to="/engineering/drawings" label={t('dashboard.drawings', 'Planos')} icon={Layers} />
        <QuickLink to="/engineering/budgets" label={t('dashboard.budgets', 'Presupuestos')} icon={DollarSign} />
      </div>
    </>
  )
}

/** Calidad: NCs abiertas, SPC, 8D, AQL */
function CalidadDashboard() {
  const { t } = useTranslation()
  const [qualityData, setQualityData] = useState<Record<string, unknown>>({})

  useEffect(() => {
    api.get('/quality-reactive/dashboard').then(r => setQualityData(r.data || {})).catch(() => {})
  }, [])

  const ncOpen = Number(qualityData.open_ncs ?? qualityData.nc_open ?? 0)
  const spcAlerts = Number(qualityData.spc_alerts ?? 0)
  const pending8d = Number(qualityData.pending_8d ?? 0)
  const aqlPending = Number(qualityData.aql_pending ?? 0)

  return (
    <>
      <RoleHeader title={t('dashboard.panelQuality', 'Mi Panel: Calidad')} icon={ShieldAlert} color="bg-gradient-to-r from-red-600 to-red-700" />
      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4 mb-4">
        <StatsCard icon={<AlertTriangle size={22} />} label={t('dashboard.ncsOpen', 'NCs Abiertas')} value={ncOpen} color="red" />
        <StatsCard icon={<BarChart3 size={22} />} label={t('dashboard.spcAlerts', 'Alertas SPC')} value={spcAlerts} color="orange" />
        <StatsCard icon={<FileText size={22} />} label={t('dashboard.eightDPending', '8D Pendientes')} value={pending8d} color="blue" />
        <StatsCard icon={<CheckCircle size={22} />} label={t('dashboard.aqlPending', 'AQL Pendientes')} value={aqlPending} color="green" />
      </div>
      <div className="grid grid-cols-2 sm:grid-cols-4 gap-2 mb-6">
        <QuickLink to="/quality/reactive" label={t('dashboard.reactiveQuality', 'Calidad Reactiva')} icon={Activity} />
        <QuickLink to="/quality/reactive/spc" label={t('dashboard.spc', 'SPC')} icon={BarChart3} />
        <QuickLink to="/quality/ncr" label={t('dashboard.ncs', 'NCs')} icon={AlertTriangle} />
        <QuickLink to="/quality/ppap" label={t('dashboard.ppap', 'PPAP')} icon={FileCheck} />
      </div>
    </>
  )
}

/** Comercial: Pipeline, Cotizaciones, pedidos, facturación */
function ComercialDashboard() {
  const { t } = useTranslation()
  const [data, setData] = useState<Record<string, unknown>>({})

  useEffect(() => {
    // TODO: backend endpoint missing — /commercial/dashboard does not exist; using /commercial/pipeline as fallback
    api.get('/commercial/pipeline').then(r => setData(r.data || {})).catch(() => {})
  }, [])

  return (
    <>
      <RoleHeader title={t('dashboard.panelCommercial', 'Mi Panel: Comercial')} icon={ShoppingCart} color="bg-gradient-to-r from-blue-600 to-blue-700" />
      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4 mb-4">
        <StatsCard icon={<TrendingUp size={22} />} label={t('dashboard.pipeline', 'Pipeline')} value={String(data.pipeline_count ?? '-')} color="blue" />
        <StatsCard icon={<FileText size={22} />} label={t('dashboard.quotationsPending', 'Cotiz. Pendientes')} value={String(data.pending_quotations ?? '-')} color="orange" />
        <StatsCard icon={<ShoppingCart size={22} />} label={t('dashboard.ordersOpen', 'Pedidos Abiertos')} value={String(data.open_orders ?? '-')} color="green" />
        <StatsCard icon={<DollarSign size={22} />} label={t('dashboard.billingMonth', 'Facturación Mes')} value={data.monthly_billing ? fmtEur(data.monthly_billing) : '-'} color="gold" />
      </div>
      <div className="grid grid-cols-2 sm:grid-cols-4 gap-2 mb-6">
        <QuickLink to="/commercial/dashboard" label={t('dashboard.dashboard', 'Dashboard')} icon={BarChart3} />
        <QuickLink to="/quotations" label={t('dashboard.quotations', 'Cotizaciones')} icon={FileText} />
        <QuickLink to="/orders" label={t('dashboard.orders', 'Pedidos')} icon={ShoppingCart} />
        <QuickLink to="/commercial/order-tracking" label={t('dashboard.tracking', 'Seguimiento')} icon={Activity} />
      </div>
    </>
  )
}

/** RRHH: Staff en turno, ILUO, onboarding */
function RrhhDashboard() {
  const { t } = useTranslation()
  const [data, setData] = useState<Record<string, unknown>>({})

  useEffect(() => {
    api.get('/rrhh/dashboard').then(r => setData(r.data || {})).catch(() => {})
  }, [])

  return (
    <>
      <RoleHeader title={t('dashboard.panelHr', 'Mi Panel: RRHH')} icon={Users} color="bg-gradient-to-r from-teal-600 to-teal-700" />
      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4 mb-4">
        <StatsCard icon={<Users size={22} />} label={t('dashboard.staffOnShift', 'Personal en Turno')} value={String(data.staff_on_shift ?? '-')} color="blue" />
        <StatsCard icon={<AlertTriangle size={22} />} label={t('dashboard.ilioGaps', 'Gaps ILUO')} value={String(data.iluo_gaps ?? '-')} color="red" />
        <StatsCard icon={<ClipboardList size={22} />} label={t('dashboard.onboardingActive', 'Onboarding Activo')} value={String(data.onboarding_active ?? '-')} color="orange" />
        <StatsCard icon={<Target size={22} />} label={t('dashboard.trainingPending', 'Formaciones Pend.')} value={String(data.pending_training ?? '-')} color="green" />
      </div>
      <div className="grid grid-cols-2 sm:grid-cols-4 gap-2 mb-6">
        <QuickLink to="/rrhh" label={t('dashboard.hrPanel', 'RRHH Panel')} icon={Users} />
        <QuickLink to="/users" label={t('dashboard.staff', 'Personal')} icon={Users} />
        <QuickLink to="/time-entry" label={t('dashboard.timeEntry', 'Fichajes')} icon={Clock} />
        <QuickLink to="/rrhh" label={t('dashboard.ilio', 'ILUO')} icon={BarChart3} />
      </div>
    </>
  )
}

/** IT/Admin: System health, data quality, backups, IA */
function AdminDashboard() {
  const { t } = useTranslation()
  const [health, setHealth] = useState<Record<string, unknown>>({})
  const [dq, setDq] = useState<Record<string, unknown>>({})

  useEffect(() => {
    api.get('/system/health').then(r => setHealth(r.data || {})).catch(() => {})
    api.get('/data-quality/score').then(r => setDq(r.data || {})).catch(() => {})
  }, [])

  const dbStatus = health.database === 'ok' || health.db_status === 'ok' ? 'OK' : 'Error'
  const aiStatus = health.ai_status === 'ok' || health.ollama === 'ok' ? 'OK' : 'Offline'

  return (
    <>
      <RoleHeader title={t('dashboard.panelAdministration', 'Mi Panel: IT / Administración')} icon={Database} color="bg-gradient-to-r from-gray-700 to-gray-800" />
      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4 mb-4">
        <StatsCard icon={<Database size={22} />} label={t('dashboard.databaseStatus', 'Estado BD')} value={dbStatus} color={dbStatus === 'OK' ? 'green' : 'red'} />
        <StatsCard icon={<BarChart3 size={22} />} label={t('dashboard.dataQuality', 'Data Quality')} value={dq.score != null ? `${fmt(dq.score, 0)}%` : '-'} color="blue" />
        <StatsCard icon={<CheckCircle size={22} />} label={t('dashboard.backups', 'Backups')} value={String(health.last_backup ?? 'OK')} color="green" />
        <StatsCard icon={<Brain size={22} />} label={t('dashboard.aiStatus', 'Estado IA')} value={aiStatus} color={aiStatus === 'OK' ? 'green' : 'orange'} />
      </div>
      <div className="grid grid-cols-2 sm:grid-cols-4 gap-2 mb-6">
        <QuickLink to="/dome" label={t('dashboard.dome', 'Cúpula')} icon={Database} />
        <QuickLink to="/data-quality" label={t('dashboard.dataQuality', 'Data Quality')} icon={BarChart3} />
        <QuickLink to="/ai/it-chat" label={t('dashboard.aiChat', 'IA Chat')} icon={Brain} />
        <QuickLink to="/security" label={t('dashboard.security', 'Seguridad')} icon={ShieldAlert} />
      </div>
    </>
  )
}

// ── Department Code Mapping ──────────────────────────────────────────────
function getDeptSection(code: string | null | undefined): string {
  if (!code) return 'default'
  const c = code.toUpperCase()
  if (c.includes('PROD') || c.includes('FAB') || c === 'PRD') return 'Producción'
  if (c.includes('MANT') || c.includes('MTO') || c === 'MNT') return 'mantenimiento'
  if (c.includes('ING') || c.includes('ENG') || c === 'ING') return 'Ingeniería'
  if (c.includes('CAL') || c.includes('QUA') || c === 'CAL') return 'calidad'
  if (c.includes('COM') || c.includes('VEN') || c === 'COM') return 'comercial'
  if (c.includes('RRH') || c.includes('HR') || c === 'RRHH') return 'rrhh'
  if (c.includes('IT') || c.includes('SIS') || c.includes('ADM') || c === 'IT') return 'admin'
  return 'default'
}

// ── Buzón de Sugerencias Widget ──────────────────────────────────────────

interface SuggestionItem {
  id: string
  title: string
  category: string
  status: string
  created_at: string
}

const categoryColors: Record<string, string> = {
  safety: 'bg-red-100 text-red-700',
  quality: 'bg-blue-100 text-blue-700',
  productivity: 'bg-emerald-100 text-emerald-700',
  ergonomics: 'bg-purple-100 text-purple-700',
  environment: 'bg-green-100 text-green-700',
  cost_reduction: 'bg-amber-100 text-amber-700',
  communication: 'bg-sky-100 text-sky-700',
  training: 'bg-indigo-100 text-indigo-700',
  base_de_datos: 'bg-violet-100 text-violet-700',
  it: 'bg-cyan-100 text-cyan-700',
  mantenimiento: 'bg-orange-100 text-orange-700',
  Producción: 'bg-teal-100 text-teal-700',
  Logística: 'bg-lime-100 text-lime-700',
}

const categoryLabels: Record<string, string> = {
  safety: 'Seguridad', quality: 'Calidad', productivity: 'Productividad',
  ergonomics: 'Ergonomía', environment: 'Medio Ambiente', cost_reduction: 'Costes',
  communication: 'Comunicación', training: 'Formación', base_de_datos: 'BD',
  it: 'IT', mantenimiento: 'Mto.', Producción: 'Producción', Logística: 'Logística',
}

const statusBadge: Record<string, string> = {
  pending: 'bg-yellow-100 text-yellow-700',
  under_review: 'bg-blue-100 text-blue-700',
  approved: 'bg-green-100 text-green-700',
  implemented: 'bg-emerald-100 text-emerald-700',
  rejected: 'bg-red-100 text-red-700',
}

function BuzonWidget() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const [suggestions, setSuggestions] = useState<SuggestionItem[]>([])

  // Status labels with translations
  const statusLabels: Record<string, string> = {
    pending: t('dashboard.statusPending'),
    under_review: t('dashboard.statusUnderReview'),
    approved: t('dashboard.statusApproved'),
    implemented: t('dashboard.statusImplemented'),
    rejected: t('dashboard.statusRejected'),
  }

  useEffect(() => {
    api.get('/suggestions', { params: { limit: 3, sort: '-created_at' } })
      .then(r => {
        const items = r.data?.items || r.data?.suggestions || r.data || []
        setSuggestions(normalizeApiList<SuggestionItem>(items).slice(0, 3))
      })
      .catch(() => {})
  }, [])

  return (
    <div className="bg-white rounded-xl shadow-sm border border-amber-200 overflow-hidden">
      <div className="flex items-center justify-between px-5 py-3 bg-gradient-to-r from-amber-50 to-yellow-50 border-b border-amber-100">
        <div className="flex items-center gap-2">
          <div className="w-8 h-8 rounded-lg bg-amber-100 flex items-center justify-center">
            <Lightbulb size={16} className="text-amber-600" />
          </div>
          <h3 className="font-semibold text-gray-800 text-sm">{t('dashboard.suggestionBox')}</h3>
        </div>
        <div className="flex items-center gap-2">
          <button
            onClick={() => navigate('/suggestions')}
            className="flex items-center gap-1.5 px-3 py-1.5 text-xs font-medium text-white bg-amber-500 hover:bg-amber-600 rounded-lg transition-colors"
          >
            <MessageSquare size={12} />
            {t('dashboard.newSuggestion')}
          </button>
        </div>
      </div>
      <div className="px-5 py-3">
        {suggestions.length > 0 ? (
          <div className="space-y-2">
            {suggestions.map((s) => (
              <div key={s.id} className="flex items-center gap-3 p-2 rounded-lg bg-gray-50 hover:bg-amber-50/50 transition-colors">
                <Lightbulb size={14} className="text-amber-500 flex-shrink-0" />
                <span className="text-sm text-gray-800 flex-1 truncate">{s.title}</span>
                <span className={`px-2 py-0.5 rounded-full text-[10px] font-medium ${categoryColors[s.category] || 'bg-gray-100 text-gray-700'}`}>
                  {categoryLabels[s.category] || s.category}
                </span>
                <span className={`px-2 py-0.5 rounded-full text-[10px] font-medium ${statusBadge[s.status] || 'bg-gray-100 text-gray-700'}`}>
                  {statusLabels[s.status] || s.status}
                </span>
                <span className="text-[10px] text-gray-500 dark:text-gray-400 flex-shrink-0">
                  {new Date(s.created_at).toLocaleDateString('es-ES', { day: '2-digit', month: 'short' })}
                </span>
              </div>
            ))}
          </div>
        ) : (
          <p className="text-center py-3 text-gray-500 dark:text-gray-400 text-sm">{t('dashboard.noRecentSuggestions')}</p>
        )}
      </div>
      <div className="px-5 py-2 bg-gray-50 border-t border-gray-100 text-right">
        <button
          onClick={() => navigate('/suggestions')}
          className="text-xs text-amber-600 hover:text-amber-700 font-medium inline-flex items-center gap-1"
        >
          {t('dashboard.seeAll')} <ArrowRight size={12} />
        </button>
      </div>
    </div>
  )
}

// ── Operario Dashboard (nivel 1): Solo mis datos personales ─────────────
function OperarioDashboard({ staffId }: { staffId: string }) {
  const { t } = useTranslation()
  const [myOfs, setMyOfs] = useState<Record<string, unknown>[]>([])
  const [myIfc, setMyIfc] = useState<Record<string, unknown>>({})
  const [myShifts, setMyShifts] = useState<Record<string, unknown>[]>([])

  useEffect(() => {
    if (!staffId) return
    api.get('/manufacturing-orders', { params: { operator_id: staffId, status: 'active', limit: 5 } })
      .then(r => setMyOfs((r.data?.items || r.data?.manufacturing_orders || []).slice(0, 5) as Record<string, unknown>[]))
      .catch(() => {})
    api.get('/rrhh/fatigue', { params: { staff_id: staffId } })
      .then(r => setMyIfc(r.data || {}))
      .catch(() => {})
    api.get('/rrhh/shifts', { params: { staff_id: staffId, limit: 3 } })
      .then(r => setMyShifts((r.data?.items || r.data?.shifts || []).slice(0, 3) as Record<string, unknown>[]))
      .catch(() => {})
  }, [staffId])

  const ifcScore = Number(myIfc.ifc_score ?? myIfc.fatigue_score ?? null)
  const ifcColor = ifcScore > 75 ? 'red' : ifcScore > 50 ? 'orange' : 'green'

  return (
    <>
      <RoleHeader title={t('dashboard.panelOperator', 'Mi Panel: Operario')} icon={Factory} color="bg-gradient-to-r from-green-600 to-green-700" />
      <div className="grid grid-cols-1 sm:grid-cols-3 gap-4 mb-4">
        <StatsCard icon={<Factory size={22} />} label={t('dashboard.myOfsActive2', 'Mis OFs Activas')} value={myOfs.length} color="blue" />
        <StatsCard icon={<Activity size={22} />} label={t('dashboard.ifcFatigue', 'IFC (Fatiga)')} value={isNaN(ifcScore) ? '-' : `${ifcScore.toFixed(0)}%`} color={ifcColor} />
        <StatsCard icon={<Clock size={22} />} label={t('dashboard.recentShifts', 'Turnos Recientes')} value={myShifts.length} color="green" />
      </div>
      <div className="grid grid-cols-1 lg:grid-cols-2 gap-4 mb-4">
        <Card title={t('dashboard.myOfsActive2', 'Mis OFs Activas')} icon={<Factory size={16} className="text-blue-500" />}>
          <div className="space-y-2">
            {myOfs.length > 0 ? myOfs.map((of, i) => (
              <div key={i} className="flex items-center justify-between p-2 bg-blue-50 rounded-lg text-sm">
                <span className="font-medium text-gray-800">{(of.of_number || of.order_number || `OF-${i + 1}`) as string}</span>
                <span className="text-xs text-gray-600 dark:text-gray-300 truncate max-w-[120px]">{(of.product_name || of.description || '') as string}</span>
                <span className="px-2 py-0.5 bg-green-100 text-green-700 rounded text-xs font-medium">{t('dashboard.statusActive')}</span>
              </div>
            )) : <p className="text-center py-3 text-gray-500 dark:text-gray-400 text-sm">{t('dashboard.noOfsActive')}</p>}
          </div>
        </Card>
        <Card title={t('dashboard.myRecentShifts', 'Mis Turnos Recientes')} icon={<Clock size={16} className="text-green-500" />}>
          <div className="space-y-2">
            {myShifts.length > 0 ? myShifts.map((s, i) => (
              <div key={i} className="flex items-center justify-between p-2 bg-green-50 rounded-lg text-sm">
                <span className="font-medium text-gray-800">{(s.shift_name || s.shift_type || t('dashboard.shiftDefault', { index: i + 1 })) as string}</span>
                <span className="text-xs text-gray-600 dark:text-gray-300">{s.start_time ? new Date(s.start_time as string).toLocaleDateString('es-ES', { day: '2-digit', month: 'short' }) : '-'}</span>
                <span className={`px-2 py-0.5 rounded text-xs font-medium ${s.status === 'completed' ? 'bg-green-100 text-green-700' : 'bg-blue-100 text-blue-700'}`}>
                  {(s.status === 'completed' ? t('dashboard.statusCompleted') : s.status || t('dashboard.statusActive')) as string}
                </span>
              </div>
            )) : <p className="text-center py-3 text-gray-500 dark:text-gray-400 text-sm">{t('dashboard.noRecentShifts')}</p>}
          </div>
        </Card>
      </div>
      <div className="grid grid-cols-2 sm:grid-cols-3 gap-2 mb-6">
        <QuickLink to="/kiosk-production" label={t('dashboard.kiosk', 'Kiosco')} icon={Gauge} />
        <QuickLink to="/manufacturing-orders" label={t('dashboard.ofs', 'OFs')} icon={Factory} />
        <QuickLink to="/time-entry" label={t('dashboard.timeEntry2', 'Fichaje')} icon={Clock} />
      </div>
    </>
  )
}

// ── Main Dashboard ──────────────────────────────────────────────────────
export default function Dashboard() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const { user } = useAuth()
  const level = user?.security_level ?? 1
  const deptSection = getDeptSection(user?.department_code)

  const { data: summary, isLoading: loadingSummary } = useDashboardSummary()
  const { data: dieStatus } = useDieStatusDistribution()
  const { data: activity } = useRecentActivity()
  const { data: mtbf } = useMtbfMttr(6)
  const { data: costRaw } = useCostTrends(6)
  const { data: woFlow } = useWoFlowStats(6)
  const { data: predictive } = usePredictiveAlerts()

  // Anomaly alert from behavioral tracking
  const { anomalyAlert, checkAnomalyStatus } = useAnomalyAlert()

  const [maintenanceDies, setMaintenanceDies] = useState<Record<string, unknown>[]>([])
  const [queueDies, setQueueDies] = useState<Record<string, unknown>[]>([])

  useEffect(() => {
    api.get('/dies', { params: { status: 'maintenance' } }).then(r => {
      setMaintenanceDies((r.data?.dies || r.data || []) as Record<string, unknown>[])
    }).catch(() => { /* handled by empty state */ })
    api.get('/work-orders', { params: { status: 'pending' } }).then(r => {
      setQueueDies((r.data?.work_orders || r.data || []).slice(0, 10) as Record<string, unknown>[])
    }).catch(() => { /* handled by empty state */ })
  }, [])

  // Check anomaly status periodically (every 60 seconds)
  useEffect(() => {
    checkAnomalyStatus()
    const interval = setInterval(checkAnomalyStatus, 60000)
    return () => clearInterval(interval)
  }, [checkAnomalyStatus])

  // Cost trends data
  const costTrends = (costRaw as Record<string, unknown>[] | undefined) || []
  const lastMonth = costTrends.length > 0 ? costTrends[costTrends.length - 1] : null

  // Predictive alerts data
  const pred = (predictive as Record<string, unknown>) || {}
  const wearAlerts = (pred.wear_alerts as Record<string, unknown>[]) || []
  const overdueAlerts = (pred.overdue_maintenance as Record<string, unknown>[]) || []
  const regrindExhausted = (pred.regrind_exhausted as Record<string, unknown>[]) || []
  const allAlerts: Record<string, unknown>[] = [
    ...wearAlerts.map(a => ({ ...a, _type: 'Desgaste' } as Record<string, unknown>)),
    ...overdueAlerts.map(a => ({ ...a, _type: 'Mto. Vencido', severity: a.severity || 'high' } as Record<string, unknown>)),
    ...regrindExhausted.map(a => ({ ...a, _type: 'Reafilado agotado', severity: a.severity || 'critical' } as Record<string, unknown>)),
  ]

  // WO flow data
  const flow = (woFlow as Record<string, unknown>) || {}
  const byType = (flow.by_type as Record<string, unknown>) || {}

  if (loadingSummary) {
    return <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
      {[...Array(4)].map((_, i) => <div key={i} className="h-32 bg-white rounded-xl animate-pulse" />)}
    </div>
  }

  return (
    <div className="space-y-6">
      {/* Anomaly Alert Component */}
      <AnomalyAlert
        anomalyScore={anomalyAlert.score}
        recommendation={anomalyAlert.recommendation}
        visible={anomalyAlert.visible}
      />

      {/* Header */}
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-2xl font-bold text-gray-800">
            {user?.full_name ? t('dashboard.helloUser', { name: user.full_name.split(' ')[0] }) : 'Dashboard'}
          </h1>
          {user?.department_name && (
            <p className="text-sm text-gray-600 dark:text-gray-300 mt-0.5">{user.department_name}</p>
          )}
        </div>
        <AiContextButton module="dashboard" action="summary" label={t('dashboard.aiSummary')} />
      </div>

      {/* Nivel 1 (Operario): Vista personal únicamente, sin datos generales */}
      {level === 1 && (
        <>
          <OperarioDashboard staffId={user?.staff_id ?? ''} />
          <BuzonWidget />
        </>
      )}

      {/* Nivel 2+ Role-Specific Section (shown FIRST) */}
      {level >= 2 && deptSection === 'Producción' && <ProduccionDashboard />}
      {level >= 2 && deptSection === 'mantenimiento' && <MantenimientoDashboard />}
      {level >= 2 && deptSection === 'Ingeniería' && <IngenieriaDashboard />}
      {level >= 2 && deptSection === 'calidad' && <CalidadDashboard />}
      {level >= 2 && deptSection === 'comercial' && <ComercialDashboard />}
      {level >= 2 && deptSection === 'rrhh' && <RrhhDashboard />}
      {level >= 2 && deptSection === 'admin' && <AdminDashboard />}

      {/* Buzón de Sugerencias - visible a todos los niveles >= 2 */}
      {level >= 2 && <BuzonWidget />}

      {/* Separator between role section and general overview (solo nivel >= 2) */}
      {level >= 2 && deptSection !== 'default' && (
        <div className="flex items-center gap-3">
          <div className="flex-1 h-px bg-gray-200" />
          <span className="text-xs text-gray-500 dark:text-gray-400 font-medium uppercase">{t('dashboard.generalOverview')}</span>
          <div className="flex-1 h-px bg-gray-200" />
        </div>
      )}

      {/* Row 1: Summary Cards (clickable) — Nivel 2+: OTs y troqueles. Sin financiero para nivel 2. */}
      {level >= 2 && (
      <div data-tutorial="portal-sections" className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        <StatsCard icon={<Wrench size={22} />} label={t('dashboard.activeDies')} value={summary?.active_dies ?? 0} color="blue" onClick={() => navigate('/dies')} />
        <StatsCard icon={<ClipboardList size={22} />} label={t('dashboard.openWorkOrders')} value={summary?.open_work_orders ?? 0} color="orange" onClick={() => navigate('/work-orders?status=pending&priority=1')} />
        <StatsCard icon={<AlertTriangle size={22} />} label={t('dashboard.stockAlerts')} value={summary?.low_stock_alerts ?? 0} color="red" onClick={() => navigate('/spare-parts/alerts')} />
        <StatsCard icon={<Clock size={22} />} label={t('dashboard.overdueMaintenance')} value={summary?.overdue_maintenance ?? 0} color="gold" onClick={() => navigate('/maintenance-kanban?section=troqueles')} />
      </div>
      )}

      {/* Row 2: KPI Cards — MTBF/MTTR nivel 2+; Coste mensual solo nivel 3+ */}
      {level >= 2 && (
      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        <Card className="text-center p-4">
          <div className="flex flex-col items-center gap-2">
            <div className="w-10 h-10 rounded-full bg-blue-100 flex items-center justify-center">
              <Activity size={20} className="text-blue-600" />
            </div>
            <div className="text-2xl font-bold text-gray-800">{fmt((mtbf as Record<string, unknown>)?.mtbf_days, 1)}</div>
            <div className="text-xs text-gray-600 dark:text-gray-300 font-medium">{t('dashboard.mtbfDays')}</div>
          </div>
        </Card>
        <Card className="text-center p-4">
          <div className="flex flex-col items-center gap-2">
            <div className="w-10 h-10 rounded-full bg-orange-100 flex items-center justify-center">
              <Clock size={20} className="text-orange-600" />
            </div>
            <div className="text-2xl font-bold text-gray-800">{fmt((mtbf as Record<string, unknown>)?.mttr_hours, 1)}</div>
            <div className="text-xs text-gray-600 dark:text-gray-300 font-medium">{t('dashboard.mttrHours')}</div>
          </div>
        </Card>
        <Card className="text-center p-4">
          <div className="flex flex-col items-center gap-2">
            <div className="w-10 h-10 rounded-full bg-green-100 flex items-center justify-center">
              <Gauge size={20} className="text-green-600" />
            </div>
            <div className="text-2xl font-bold text-gray-800">{fmt((mtbf as Record<string, unknown>)?.availability_pct, 1)}%</div>
            <div className="text-xs text-gray-600 dark:text-gray-300 font-medium">{t('dashboard.availability')}</div>
          </div>
        </Card>
        {/* Coste mensual: solo nivel 3+ (supervisor y dirección) */}
        {level >= 3 ? (
          <Card className="text-center p-4">
            <div className="flex flex-col items-center gap-2">
              <div className="w-10 h-10 rounded-full bg-purple-100 flex items-center justify-center">
                <DollarSign size={20} className="text-purple-600" />
              </div>
              <div className="text-2xl font-bold text-gray-800">{fmtEur(lastMonth?.total_cost)}</div>
              <div className="text-xs text-gray-600 dark:text-gray-300 font-medium">{t('dashboard.monthlyCost')}</div>
            </div>
          </Card>
        ) : (
          <Card className="text-center p-4">
            <div className="flex flex-col items-center gap-2">
              <div className="w-10 h-10 rounded-full bg-teal-100 flex items-center justify-center">
                <CheckCircle size={20} className="text-teal-600" />
              </div>
              <div className="text-2xl font-bold text-gray-800">{fmt((mtbf as Record<string, unknown>)?.pm_compliance_pct, 1)}%</div>
              <div className="text-xs text-gray-600 dark:text-gray-300 font-medium">{t('dashboard.prevCompliance')}</div>
            </div>
          </Card>
        )}
      </div>
      )}

      {/* Row 3: Maintenance Dies + Queue — nivel 2+ */}
      {level >= 2 && <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <Card title={t('dashboard.diesMaintenance', 'Troqueles en Mantenimiento')} icon={<Settings size={18} className="text-orange-500 animate-spin" style={{ animationDuration: '3s' }} />}>
          <div className="space-y-3">
            {maintenanceDies.length > 0 ? maintenanceDies.map((d, i) => (
              <div key={i} className="flex items-center gap-3 p-3 bg-orange-50 rounded-lg border border-orange-200">
                <div className="w-10 h-10 rounded-lg bg-orange-100 flex items-center justify-center">
                  <Wrench size={18} className="text-orange-600" />
                </div>
                <div className="flex-1 min-w-0">
                  <div className="flex items-center gap-2">
                    <span className="font-bold text-sm text-gray-800">
                      {(d.id || d.die_id)
                        ? <EntityLink type="die" id={String(d.id || d.die_id)} label={d.die_number as string} />
                        : (d.die_number as string)}
                    </span>
                    <span className="px-2 py-0.5 rounded text-[10px] bg-orange-200 text-orange-800 font-medium">{t('dashboard.statusInMaintenance')}</span>
                  </div>
                  <p className="text-xs text-gray-600 dark:text-gray-300 mt-0.5">
                    {t('dashboard.accumulatedStrokes', { count: ((d.current_strokes as number) / 1000).toFixed(0) })}
                  </p>
                </div>
                <div className="text-right">
                  <div className="text-xs text-gray-600 dark:text-gray-300">{t('dashboard.estEnd')}</div>
                  <div className="text-sm font-medium text-orange-700">
                    {d.scheduled_date ? new Date(d.scheduled_date as string).toLocaleDateString('es-ES', { day: '2-digit', month: 'short' }) : t('dashboard.statusPending')}
                  </div>
                </div>
              </div>
            )) : (
              <p className="text-center py-4 text-gray-500 dark:text-gray-400 text-sm">{t('dashboard.allOperational')}</p>
            )}
          </div>
        </Card>

        <Card title={t('dashboard.maintenanceQueue', 'Cola de Mantenimiento')} icon={<ListOrdered size={18} className="text-blue-500" />}>
          <div className="space-y-2">
            {queueDies.length > 0 ? queueDies.map((wo, i) => (
              <div key={i} className="flex items-center gap-3 p-2.5 bg-blue-50 rounded-lg border border-blue-100">
                <div className="w-7 h-7 rounded-full bg-blue-200 flex items-center justify-center text-xs font-bold text-blue-700">
                  {i + 1}
                </div>
                <div className="flex-1 min-w-0">
                  <span className="text-sm font-medium text-gray-800">
                    {wo.id
                      ? <EntityLink type="work-order" id={String(wo.id)} label={wo.wo_number as string} />
                      : (wo.wo_number as string)}
                  </span>
                  <p className="text-xs text-gray-600 dark:text-gray-300 truncate">{wo.description as string}</p>
                </div>
                <div className="text-right flex-shrink-0">
                  <span className={`px-2 py-0.5 rounded text-[10px] font-medium ${
                    (wo.priority as number) >= 4 ? 'bg-red-100 text-red-700' :
                    (wo.priority as number) >= 3 ? 'bg-amber-100 text-amber-700' :
                    'bg-blue-100 text-blue-700'
                  }`}>P{wo.priority as number}</span>
                  <div className="text-[10px] text-gray-500 dark:text-gray-400 mt-0.5">
                    {wo.scheduled_date ? new Date(wo.scheduled_date as string).toLocaleDateString('es-ES', { day: '2-digit', month: 'short' }) : '-'}
                  </div>
                </div>
              </div>
            )) : (
              <p className="text-center py-4 text-gray-500 dark:text-gray-400 text-sm">{t('dashboard.noQueue')}</p>
            )}
          </div>
        </Card>
      </div>}

      {/* Row 4: Predictive Alerts + Die Status Distribution — nivel 2+ */}
      {level >= 2 && <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <Card title={t('dashboard.predictiveAlerts', 'Alertas Predictivas')} icon={<ShieldAlert size={18} className="text-red-500" />}>
          <div className="space-y-2 max-h-72 overflow-y-auto">
            {allAlerts.length > 0 ? allAlerts.map((a, i) => {
              const sev = (a.severity as string) || 'medium'
              return (
                <div key={i} className={`flex items-center gap-3 p-2.5 rounded-lg border ${severityStyle[sev] || severityStyle.medium}`}>
                  <AlertTriangle size={16} className="flex-shrink-0" />
                  <div className="flex-1 min-w-0">
                    <div className="flex items-center gap-2">
                      <span className="text-sm font-medium">{(a.die_number as string) || (a.barcode_id as string) || '-'}</span>
                      <span className="px-1.5 py-0.5 rounded text-[10px] font-bold uppercase">{sev}</span>
                    </div>
                    <p className="text-xs mt-0.5 opacity-80">{(a._type as string)}{a.wear_pct != null ? ` - ${fmt(a.wear_pct, 0)}% desgaste` : ''}{a.remaining_mm != null ? ` - ${fmt(a.remaining_mm, 2)}mm restantes` : ''}</p>
                  </div>
                </div>
              )
            }) : (
              <p className="text-center py-4 text-gray-500 dark:text-gray-400 text-sm">{t('dashboard.noPredictiveAlerts')}</p>
            )}
          </div>
        </Card>

        <Card title={t('dashboard.diesStatus', 'Estado Troqueles')} icon={<BarChart3 size={18} className="text-blue-500" />}>
          <div className="space-y-3">
            {(dieStatus as { status: string; count: number }[] || []).map((s) => {
              const total = (dieStatus as { count: number }[]).reduce((a, b) => a + b.count, 0) || 1
              return (
                <div key={s.status} className="flex items-center gap-3">
                  <span className="w-28 text-sm text-gray-600 capitalize">{s.status}</span>
                  <div className="flex-1 bg-gray-100 rounded-full h-5 overflow-hidden">
                    <div
                      className={`h-full rounded-full ${statusColors[s.status] || 'bg-gray-400'}`}
                      style={{ width: `${(s.count / total) * 100}%` }}
                    />
                  </div>
                  <span className="text-sm font-semibold w-10 text-right">{s.count}</span>
                </div>
              )
            })}
          </div>
        </Card>
      </div>}

      {/* Row 5: Cost Trends (solo nivel 3+) + WO Flow (nivel 2+) */}
      {level >= 2 && <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
        {/* Tendencia costes: solo nivel 3+ (supervisor/dirección) */}
        {level >= 3 && <Card title={t('dashboard.costTrend6Months', 'Tendencia Costes 6 meses')} icon={<TrendingUp size={18} className="text-purple-500" />}>
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="border-b border-gray-200">
                  <th className="text-left py-2 text-gray-600 dark:text-gray-300 font-medium">{t('dashboard.month')}</th>
                  <th className="text-right py-2 text-gray-600 dark:text-gray-300 font-medium">{t('dashboard.totalCost')}</th>
                  <th className="text-right py-2 text-gray-600 dark:text-gray-300 font-medium">{t('dashboard.totalWos')}</th>
                  <th className="text-right py-2 text-gray-600 dark:text-gray-300 font-medium">{t('dashboard.avgCost')}</th>
                  <th className="py-2 w-24"></th>
                </tr>
              </thead>
              <tbody>
                {costTrends.length > 0 ? costTrends.map((row, i) => {
                  const maxCost = Math.max(...costTrends.map(r => Number(r.total_cost) || 0)) || 1
                  const pct = ((Number(row.total_cost) || 0) / maxCost) * 100
                  return (
                    <tr key={i} className="border-b border-gray-50">
                      <td className="py-2 text-gray-800 font-medium">{row.month as string}</td>
                      <td className="py-2 text-right text-gray-800">{fmtEur(row.total_cost)}</td>
                      <td className="py-2 text-right text-gray-600">{String(row.completed_wos ?? '-')}</td>
                      <td className="py-2 text-right text-gray-600">{fmtEur(row.avg_cost)}</td>
                      <td className="py-2 pl-2">
                        <div className="bg-gray-100 rounded-full h-3 overflow-hidden">
                          <div className="h-full rounded-full bg-purple-400" style={{ width: `${pct}%` }} />
                        </div>
                      </td>
                    </tr>
                  )
                }) : (
                  <tr><td colSpan={5} className="text-center py-4 text-gray-500 dark:text-gray-400">{t('dashboard.noCostData')}</td></tr>
                )}
              </tbody>
            </table>
          </div>
        </Card>}

        <Card title={t('dashboard.woFlow', 'Flujo de OTs')} icon={<FileCheck size={18} className="text-green-500" />}>
          <div className="space-y-5">
            {/* Completion rate */}
            <div>
              <div className="flex items-center justify-between mb-1">
                <span className="text-sm text-gray-600">{t('dashboard.completionRate')}</span>
                <span className="text-lg font-bold text-gray-800">{fmt(flow.completion_rate, 1)}%</span>
              </div>
              <div className="bg-gray-100 rounded-full h-4 overflow-hidden">
                <div className="h-full rounded-full bg-paver-green" style={{ width: `${Number(flow.completion_rate) || 0}%` }} />
              </div>
            </div>

            {/* Stats grid */}
            <div className="grid grid-cols-2 gap-4">
              <div className="bg-blue-50 rounded-lg p-3 text-center">
                <div className="text-xl font-bold text-blue-700">{String(flow.total ?? '-')}</div>
                <div className="text-xs text-gray-600 dark:text-gray-300">{t('dashboard.totalWos')}</div>
              </div>
              <div className="bg-green-50 rounded-lg p-3 text-center">
                <div className="text-xl font-bold text-green-700">{String(flow.completed ?? '-')}</div>
                <div className="text-xs text-gray-600 dark:text-gray-300">{t('dashboard.completed')}</div>
              </div>
              <div className="bg-orange-50 rounded-lg p-3 text-center">
                <div className="text-xl font-bold text-orange-700">{String(byType.preventive ?? '-')}</div>
                <div className="text-xs text-gray-600 dark:text-gray-300">{t('dashboard.preventive')}</div>
              </div>
              <div className="bg-red-50 rounded-lg p-3 text-center">
                <div className="text-xl font-bold text-red-700">{String(byType.corrective ?? '-')}</div>
                <div className="text-xs text-gray-600 dark:text-gray-300">{t('dashboard.corrective')}</div>
              </div>
            </div>

            {/* Avg MTTR */}
            <div className="flex items-center justify-between bg-gray-50 rounded-lg p-3">
              <span className="text-sm text-gray-600">{t('dashboard.avgMttr')}</span>
              <span className="text-lg font-bold text-gray-800">{fmt(flow.avg_mttr, 1)}h</span>
            </div>
          </div>
        </Card>
      </div>}

      {/* Row 6: Recent Activity — nivel 2+ */}
      {level >= 2 && <div className="grid grid-cols-1 gap-6">
        <Card title={t('dashboard.recentActivity', 'Actividad Reciente')}>
          <div className="space-y-3 max-h-72 overflow-y-auto">
            {(activity as { event_type: string; die_number: string; barcode_id: string; performed_by_name: string; created_at: string }[] || []).map((ev, i) => (
              <div key={i} className="flex items-start gap-3 text-sm">
                <div className="w-2 h-2 rounded-full bg-paver-blue mt-2 flex-shrink-0" />
                <div className="flex-1 min-w-0">
                  <p className="text-gray-800">
                    <Badge value={ev.event_type} /> en <span className="font-medium">{ev.die_number}</span>
                  </p>
                  {ev.barcode_id && <p className="text-xs text-gray-600 dark:text-gray-300">Pieza: {ev.barcode_id}</p>}
                  <p className="text-xs text-gray-500 dark:text-gray-400">{ev.performed_by_name} - {new Date(ev.created_at).toLocaleString('es-ES')}</p>
                </div>
              </div>
            ))}
            {(!activity || !Array.isArray(activity) || !activity.length) && <p className="text-gray-500 dark:text-gray-400 text-center py-6">{t('dashboard.noRecentActivity')}</p>}
          </div>
        </Card>
      </div>}

      {/* Tutorial Tooltip */}
      <TutorialTooltip
        page="dashboard"
        message={t('dashboard.tutorialMessage')}
        position="top-right"
      />
    </div>
  )
}
