/**
 * RrhhDashboard - Dashboard Integral RRHH PaverBD
 * Thin orchestrator: manages tab state and data queries, delegates rendering to sub-components.
 * Acceso: Nivel 4-5 solamente.
 */
import { lazy, Suspense, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useQuery } from '@tanstack/react-query'
import api from '../services/api'
import {
  Users, Heart, GraduationCap, Shirt, Brain, DollarSign,
  Award, Package, ArrowRightLeft, Settings, Activity,
  BookOpen, ClipboardList, UserCheck, ChevronDown, ChevronUp,
} from 'lucide-react'
import { clsx } from 'clsx'
import type { StaffMember } from './rrhh/shared'

// Lazy-loaded tab components
const RrhhOverviewTab = lazy(() => import('./rrhh/RrhhOverviewTab'))
const RrhhBadgesTab = lazy(() => import('./rrhh/RrhhBadgesTab'))
const RrhhOnboardingTab = lazy(() => import('./rrhh/RrhhOnboardingTab'))
const RrhhKTTab = lazy(() => import('./rrhh/RrhhKTTab'))
const RrhhMachineIluoTab = lazy(() => import('./rrhh/RrhhMachineIluoTab'))
const RrhhIFCTab = lazy(() => import('./rrhh/RrhhIFCTab'))
const RrhhChrTab = lazy(() => import('./rrhh/RrhhChrTab'))
const RrhhIluoFaseTab = lazy(() => import('./rrhh/RrhhIluoFaseTab'))
const RrhhOnboardingTasksTab = lazy(() => import('./rrhh/RrhhOnboardingTasksTab'))
const RrhhAsignacionesTab = lazy(() => import('./rrhh/RrhhAsignacionesTab'))

// Tab definitions
type TabId = 'resumen' | 'badges' | 'onboarding' | 'kt' | 'machine-iluo' | 'ifc' | 'chr' | 'iluo-fase' | 'onboarding-tasks' | 'asignaciónes'

const tabs: { id: TabId; label: string; icon: React.ComponentType<Record<string, unknown>> }[] = [
  { id: 'resumen', label: 'resumen', icon: Users },
  { id: 'badges', label: 'badges', icon: Award },
  { id: 'onboarding', label: 'onboarding', icon: Package },
  { id: 'kt', label: 'transferencia', icon: ArrowRightLeft },
  { id: 'machine-iluo', label: 'reqMaquina', icon: Settings },
  { id: 'ifc', label: 'ifc', icon: Activity },
  { id: 'chr', label: 'chrIndividual', icon: DollarSign },
  { id: 'iluo-fase', label: 'iluoFases', icon: BookOpen },
  { id: 'onboarding-tasks', label: 'tareasAcogida', icon: ClipboardList },
  { id: 'asignaciónes', label: 'asignaciones', icon: UserCheck },
]

function TabSpinner() {
  return (
    <div className="flex justify-center py-16">
      <div className="animate-spin h-8 w-8 border-2 border-paver-blue border-t-transparent rounded-full" />
    </div>
  )
}

export default function RrhhDashboard() {
  const { t } = useTranslation()
  const [activeTab, setActiveTab] = useState<TabId>('resumen')
  const [selectedStaff, setSelectedStaff] = useState<string | null>(null)
  const [showGct, setShowGct] = useState(false)

  // Shared data queries
  const { data: summary } = useQuery({
    queryKey: ['rrhh-summary'],
    queryFn: () => api.get('/rrhh/summary').then(r => r.data),
  })

  const { data: staff = [] } = useQuery<StaffMember[]>({
    queryKey: ['rrhh-staff'],
    queryFn: () => api.get('/rrhh/staff').then(r => r.data),
  })

  const { data: gct } = useQuery<{
    precio_hora: number; total_estructura: number; horas_facturables: number; eficiencia: number;
    sueldos_directos: number; sueldos_indirectos: number; amortizacion_anual: number;
    otros_directos: number; gastos_indirectos: number; beneficio_objetivo: number;
  }>({
    queryKey: ['rrhh-gct-summary'],
    queryFn: () => api.get('/rrhh/gct/summary').then(r => r.data),
  })

  const { data: staffIluo = [] } = useQuery({
    queryKey: ['rrhh-iluo', selectedStaff],
    queryFn: () => api.get(`/rrhh/iluo/${selectedStaff}`).then(r => r.data),
    enabled: !!selectedStaff,
  })

  const { data: staffEpis = [] } = useQuery({
    queryKey: ['rrhh-epis', selectedStaff],
    queryFn: () => api.get(`/rrhh/epis/${selectedStaff}`).then(r => r.data),
    enabled: !!selectedStaff,
  })

  const selectedPerson = staff.find((s) => s.id === selectedStaff)

  return (
    <div className="space-y-5">
      {/* Header */}
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3">
        <div>
          <h1 className="text-2xl font-bold text-gray-800 flex items-center gap-2">
            <Users size={28} className="text-paver-blue" />
            {t('rrhhDash.title')}
          </h1>
          <p className="text-sm text-gray-500 dark:text-gray-400 mt-0.5">{t('rrhhDash.subtitle')}</p>
        </div>
      </div>

      {/* KPIs */}
      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        <KpiCard icon={<Heart size={24} className="text-paver-gold" />} bgIcon="bg-paver-gold/10" border="border-paver-gold" label={t('rrhhDash.pgoAvg')} value={summary?.pgo_average || 0} suffix="/ 5.0" />
        <KpiCard icon={<GraduationCap size={24} className="text-green-600" />} bgIcon="bg-green-50" border="border-green-500" label={t('rrhhDash.polyvalence')} value={`${summary?.polivalencia_pct || 0}%`} suffix={`${summary?.high_iluo || 0}/${summary?.total_iluo || 0}`} suffixColor="text-green-500" />
        <KpiCard
          icon={<Shirt size={24} className={(summary?.epi_alerts || 0) > 0 ? 'text-orange-500' : 'text-green-600'} />}
          bgIcon={(summary?.epi_alerts || 0) > 0 ? 'bg-orange-50' : 'bg-green-50'}
          border={(summary?.epi_alerts || 0) > 0 ? 'border-orange-500' : 'border-green-500'}
          label={t('rrhhDash.epiAlerts')}
          value={summary?.epi_alerts || 0}
          valueColor={(summary?.epi_alerts || 0) > 0 ? 'text-orange-500' : undefined}
          suffix={t('rrhhDash.replacements')}
        />
        <KpiCard
          icon={<Brain size={24} className={(summary?.fatiga_riesgo || 0) > 0 ? 'text-red-500' : 'text-green-600'} />}
          bgIcon={(summary?.fatiga_riesgo || 0) > 0 ? 'bg-red-50' : 'bg-green-50'}
          border={(summary?.fatiga_riesgo || 0) > 0 ? 'border-red-500' : 'border-green-500'}
          label={t('rrhhDash.fatigue')}
          value={summary?.fatiga_riesgo || 0}
          valueColor={(summary?.fatiga_riesgo || 0) > 0 ? 'text-red-500' : undefined}
          suffix={t('rrhhDash.atRisk')}
        />
      </div>

      {/* CHR Banner */}
      {gct && typeof gct.precio_hora === 'number' && (
        <div
          className="bg-gradient-to-r from-paver-dark to-gray-800 rounded-xl p-5 text-white cursor-pointer"
          onClick={() => setShowGct(!showGct)}
        >
          <div className="flex items-center justify-between">
            <div className="flex items-center gap-4">
              <div className="w-14 h-14 bg-paver-gold/20 rounded-xl flex items-center justify-center">
                <DollarSign size={28} className="text-paver-gold" />
              </div>
              <div>
                <p className="text-xs text-gray-500 dark:text-gray-400 uppercase tracking-wider">{t('rrhhDash.chrLabel')}</p>
                <p className="text-3xl font-bold text-paver-gold">{gct.precio_hora.toFixed(2)} EUR/h</p>
              </div>
            </div>
            <div className="flex items-center gap-6 text-sm text-gray-500 dark:text-gray-400">
              <div className="text-center hidden sm:block">
                <p className="text-white font-semibold">{(gct.total_estructura / 1000).toFixed(0)}k EUR</p>
                <p>{t('rrhhDash.totalCost')}</p>
              </div>
              <div className="text-center hidden sm:block">
                <p className="text-white font-semibold">{gct.horas_facturables.toFixed(0)}h</p>
                <p>{t('rrhhDash.hoursYear')}</p>
              </div>
              <div className="text-center hidden sm:block">
                <p className="text-white font-semibold">{(gct.eficiencia * 100).toFixed(0)}%</p>
                <p>{t('rrhhDash.efficiency')}</p>
              </div>
              {showGct ? <ChevronUp size={20} /> : <ChevronDown size={20} />}
            </div>
          </div>
          {showGct && (
            <div className="mt-5 pt-5 border-t border-white/10 grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-6 gap-4 text-sm">
              <div><p className="text-gray-500 dark:text-gray-400">{t('rrhhDash.directSalaries')}</p><p className="font-semibold">{(gct.sueldos_directos / 1000).toFixed(1)}k EUR</p></div>
              <div><p className="text-gray-500 dark:text-gray-400">{t('rrhhDash.indirectSalaries')}</p><p className="font-semibold">{(gct.sueldos_indirectos / 1000).toFixed(1)}k EUR</p></div>
              <div><p className="text-gray-500 dark:text-gray-400">{t('rrhhDash.depreciation')}</p><p className="font-semibold">{(gct.amortizacion_anual / 1000).toFixed(1)}k EUR</p></div>
              <div><p className="text-gray-500 dark:text-gray-400">{t('rrhhDash.otherDirect')}</p><p className="font-semibold">{(gct.otros_directos / 1000).toFixed(1)}k EUR</p></div>
              <div><p className="text-gray-500 dark:text-gray-400">{t('rrhhDash.indirectExpenses')}</p><p className="font-semibold">{(gct.gastos_indirectos / 1000).toFixed(1)}k EUR</p></div>
              <div><p className="text-gray-500 dark:text-gray-400">{t('rrhhDash.targetProfit')}</p><p className="font-semibold">{(gct.beneficio_objetivo / 1000).toFixed(0)}k EUR</p></div>
            </div>
          )}
        </div>
      )}

      {/* Tab Navigation */}
      <div className="bg-white rounded-xl shadow-sm border border-gray-100 p-1 flex gap-1 overflow-x-auto">
        {tabs.map(tab => {
          const Icon = tab.icon
          return (
            <button
              key={tab.id}
              onClick={() => setActiveTab(tab.id)}
              className={clsx(
                'flex items-center gap-1.5 px-4 py-2 rounded-lg text-sm font-medium transition-colors whitespace-nowrap',
                activeTab === tab.id
                  ? 'bg-paver-blue text-white'
                  : 'text-gray-600 dark:text-gray-300 hover:bg-gray-50'
              )}
            >
              <Icon size={16} />
              {t(`rrhhDash.tab.${tab.label}`)}
            </button>
          )
        })}
      </div>

      {/* Tab Content */}
      <Suspense fallback={<TabSpinner />}>
        {activeTab === 'resumen' && (
          <RrhhOverviewTab
            staff={staff}
            selectedStaff={selectedStaff}
            setSelectedStaff={setSelectedStaff}
            selectedPerson={selectedPerson}
            staffIluo={staffIluo}
            staffEpis={staffEpis}
          />
        )}
        {activeTab === 'badges' && <RrhhBadgesTab />}
        {activeTab === 'onboarding' && <RrhhOnboardingTab />}
        {activeTab === 'kt' && <RrhhKTTab />}
        {activeTab === 'machine-iluo' && <RrhhMachineIluoTab />}
        {activeTab === 'ifc' && <RrhhIFCTab />}
        {activeTab === 'chr' && <RrhhChrTab />}
        {activeTab === 'iluo-fase' && <RrhhIluoFaseTab staff={staff} />}
        {activeTab === 'onboarding-tasks' && <RrhhOnboardingTasksTab staff={staff} />}
        {activeTab === 'asignaciónes' && <RrhhAsignacionesTab />}
      </Suspense>
    </div>
  )
}

// Small KPI card helper used only in the orchestrator
function KpiCard({ icon, bgIcon, border, label, value, suffix, suffixColor, valueColor }: {
  icon: React.ReactNode; bgIcon: string; border: string; label: string;
  value: string | number; suffix?: string; suffixColor?: string; valueColor?: string;
}) {
  return (
    <div className={clsx('bg-white rounded-xl border-l-4 p-4 flex items-center gap-4 shadow-sm', border)}>
      <div className={clsx('w-12 h-12 rounded-xl flex items-center justify-center', bgIcon)}>
        {icon}
      </div>
      <div>
        <p className="text-xs text-gray-500 dark:text-gray-400 font-medium">{label}</p>
        <p className={clsx('text-2xl font-bold', valueColor || 'text-gray-800')}>
          {value}
          {suffix && <span className={clsx('text-sm font-normal ml-1', suffixColor || 'text-gray-500 dark:text-gray-400')}>{suffix}</span>}
        </p>
      </div>
    </div>
  )
}
