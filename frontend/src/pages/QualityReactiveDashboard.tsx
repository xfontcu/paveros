/**
 * QualityReactiveDashboard — Migration 105
 * KPI overview: NC abiertas, Coste no calidad, PPM, SPC alertas, 8D pendientes
 * Dark theme.
 */
import { useState, useEffect } from 'react'
import { useTranslation } from 'react-i18next'
import { useNavigate } from 'react-router-dom'
import {
  ShieldAlert, AlertTriangle, DollarSign, BarChart3,
  FileWarning, ArrowRight, Activity, CheckCircle,
} from 'lucide-react'
import api from '../services/api'
import TutorialTooltip from '../components/TutorialTooltip'

 
type R = Record<string, any>

const SEVERITY_COLORS: Record<string, string> = {
  menor: 'bg-yellow-500/20 text-yellow-300',
  mayor: 'bg-orange-500/20 text-orange-300',
  critica: 'bg-red-500/20 text-red-300',
}

const STATUS_COLORS: Record<string, string> = {
  abierta: 'bg-red-500/20 text-red-300',
  contencion: 'bg-orange-500/20 text-orange-300',
  analisis: 'bg-yellow-500/20 text-yellow-300',
  acción_correctiva: 'bg-blue-500/20 text-blue-300',
  verificación: 'bg-purple-500/20 text-purple-300',
  cerrada: 'bg-green-500/20 text-green-300',
}

function StatCard({ icon: Icon, label, value, color, loading }: {
  icon: typeof ShieldAlert; label: string; value: string | number; color: string; loading?: boolean
}) {
  const colors: Record<string, string> = {
    red: 'from-red-500/20 to-red-600/5 border-red-500/30',
    orange: 'from-orange-500/20 to-orange-600/5 border-orange-500/30',
    yellow: 'from-yellow-500/20 to-yellow-600/5 border-yellow-500/30',
    blue: 'from-blue-500/20 to-blue-600/5 border-blue-500/30',
    green: 'from-green-500/20 to-green-600/5 border-green-500/30',
    purple: 'from-purple-500/20 to-purple-600/5 border-purple-500/30',
  }
  const iconColors: Record<string, string> = {
    red: 'text-red-400', orange: 'text-orange-400', yellow: 'text-yellow-400',
    blue: 'text-blue-400', green: 'text-green-400', purple: 'text-purple-400',
  }
  return (
    <div className={`rounded-xl border bg-gradient-to-br p-4 ${colors[color] || colors.blue}`}>
      <div className="flex items-center gap-3">
        <Icon size={20} className={iconColors[color] || 'text-gray-500 dark:text-gray-400'} />
        <span className="text-sm text-gray-500 dark:text-gray-400">{label}</span>
      </div>
      <p className="text-2xl font-bold text-gray-100 mt-2">
        {loading ? '...' : value}
      </p>
    </div>
  )
}

function Badge({ text, className }: { text: string; className: string }) {
  return <span className={`px-2 py-0.5 rounded-full text-xs font-semibold ${className}`}>{text}</span>
}

export default function QualityReactiveDashboard() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const [data, setData] = useState<R | null>(null)
  const [loading, setLoading] = useState(true)

  useEffect(() => {
    api.get('/quality-reactive/dashboard')
      .then(r => setData(r.data))
      .catch(() => setData(null))
      .finally(() => setLoading(false))
  }, [])

  const nc = data?.nc || {}
  const eightD = data?.eight_d || {}
  const aql = data?.aql || {}
  const spcAlerts = data?.spc_alerts?.charts_ooc || 0
  const ppm = data?.ppm || 0
  const recentNc = data?.recent_nc || []

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex items-center gap-3">
        <ShieldAlert className="text-[#c8a96e]" size={28} />
        <h1 className="text-2xl font-bold text-gray-100">{t('qualityReactive.title')}</h1>
      </div>

      {/* KPI Cards */}
      <div className="grid grid-cols-2 lg:grid-cols-5 gap-4">
        <StatCard icon={AlertTriangle} label={t('qualityReactiveDashboard.ncOpen')} value={nc.nc_open ?? 0} color="orange" loading={loading} />
        <StatCard icon={DollarSign} label={t('qualityReactiveDashboard.costNoQualityMonth')} value={`${(nc.cost_month_eur ?? 0).toLocaleString()} EUR`} color="red" loading={loading} />
        <StatCard icon={BarChart3} label={t('qualityReactiveDashboard.ppm')} value={ppm} color="yellow" loading={loading} />
        <StatCard icon={Activity} label={t('qualityReactiveDashboard.spcAlerts')} value={spcAlerts} color="purple" loading={loading} />
        <StatCard icon={FileWarning} label={t('qualityReactiveDashboard.eightDPending')} value={eightD.open_8d ?? 0} color="blue" loading={loading} />
      </div>

      {/* Second row: critical, AQL, overdue */}
      <div className="grid grid-cols-3 gap-4">
        <StatCard icon={ShieldAlert} label={t('qualityReactiveDashboard.ncCritical')} value={nc.nc_critical ?? 0} color="red" loading={loading} />
        <StatCard icon={CheckCircle} label={t('qualityReactiveDashboard.aqlPending')} value={aql.pending ?? 0} color="green" loading={loading} />
        <StatCard icon={AlertTriangle} label={t('qualityReactiveDashboard.eightDOverdue')} value={eightD.overdue_8d ?? 0} color="orange" loading={loading} />
      </div>

      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
        {/* Recent NCs */}
        <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-5">
          <div className="flex items-center justify-between mb-4">
            <h2 className="text-lg font-semibold text-gray-200 flex items-center gap-2">
              <AlertTriangle size={18} className="text-orange-400" />
              {t('qualityReactiveDashboard.recentNc')}
            </h2>
            <button onClick={() => navigate('/quality/reactive/nc')} className="text-xs text-[#c8a96e] hover:underline flex items-center gap-1">
              {t('qualityReactiveDashboard.viewAll')} <ArrowRight size={12} />
            </button>
          </div>
          {loading ? (
            <p className="text-sm text-gray-600 dark:text-gray-300 text-center py-6">{t('qualityReactiveDashboard.loading')}</p>
          ) : recentNc.length === 0 ? (
            <p className="text-sm text-gray-600 dark:text-gray-300 text-center py-6">{t('qualityReactiveDashboard.noNcsRegistered')}</p>
          ) : (
            <div className="space-y-2">
              {recentNc.map((n: R) => (
                <div
                  key={n.id}
                  onClick={() => navigate(`/quality/reactive/nc/${n.id}`)}
                  className="flex items-center justify-between p-3 bg-gray-900/50 rounded-lg cursor-pointer hover:bg-gray-700/30 transition-colors"
                >
                  <div className="min-w-0 flex-1">
                    <div className="flex items-center gap-2">
                      <span className="font-mono text-sm font-semibold text-gray-200">{n.nc_code}</span>
                      <Badge text={n.severity} className={SEVERITY_COLORS[n.severity] || 'bg-gray-500/20 text-gray-300'} />
                      <Badge text={n.status} className={STATUS_COLORS[n.status] || 'bg-gray-500/20 text-gray-300'} />
                    </div>
                    <p className="text-xs text-gray-600 dark:text-gray-300 truncate mt-0.5">{n.title}</p>
                  </div>
                  <div className="flex items-center gap-2 ml-2 flex-shrink-0">
                    {n.cost_total_eur > 0 && (
                      <span className="text-xs text-red-400">{n.cost_total_eur} EUR</span>
                    )}
                    <button
                      onClick={(e) => { e.stopPropagation(); navigate('/quality/reactive/spc') }}
                      className="text-xs text-blue-400 hover:text-blue-300 whitespace-nowrap"
                      title={t('qualityReactiveDashboard.viewSpc')}
                    >
                      {t('qualityReactiveDashboard.spcAbbr')}
                    </button>
                  </div>
                </div>
              ))}
            </div>
          )}
        </div>

        {/* Quick Actions */}
        <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-5">
          <h2 className="text-lg font-semibold text-gray-200 mb-4">{t('qualityReactiveDashboard.quickAccess')}</h2>
          <div className="grid grid-cols-2 gap-3">
            {[
              { label: t('qualityReactiveDashboard.spcDashboard'), path: '/quality/reactive/spc', icon: BarChart3, color: 'text-blue-400' },
              { label: t('qualityReactiveDashboard.nonConformities'), path: '/quality/ncr', icon: FileWarning, color: 'text-orange-400' },
              { label: t('qualityReactiveDashboard.traceabilityLink'), path: '/traceability', icon: Activity, color: 'text-cyan-400' },
              { label: t('qualityReactiveDashboard.qualityPanel'), path: '/quality', icon: ShieldAlert, color: 'text-[#c8a96e]' },
            ].map(item => (
              <button
                key={item.path}
                onClick={() => navigate(item.path)}
                className="flex items-center gap-3 p-4 bg-gray-900/50 rounded-lg hover:bg-gray-700/30 transition-colors text-left"
              >
                <item.icon size={20} className={item.color} />
                <span className="text-sm text-gray-300">{item.label}</span>
              </button>
            ))}
          </div>

          {/* Cost Trend Mini */}
          {data?.cost_trend && data.cost_trend.length > 0 && (
            <div className="mt-4">
              <h3 className="text-sm font-medium text-gray-500 dark:text-gray-400 mb-2">{t('qualityReactiveDashboard.costTrend')}</h3>
              <div className="flex items-end gap-1 h-20">
                {data.cost_trend.slice().reverse().map((m: R, i: number) => {
                  const maxCost = Math.max(...data.cost_trend.map((x: R) => x.cost_eur || 1))
                  const h = Math.max(4, ((m.cost_eur || 0) / maxCost) * 100)
                  return (
                    <div key={i} className="flex-1 flex flex-col items-center gap-1">
                      <div
                        className="w-full bg-red-500/40 rounded-t"
                        style={{ height: `${h}%` }}
                        title={`${m.cost_eur || 0} EUR`}
                      />
                      <span className="text-[9px] text-gray-600 dark:text-gray-300">{m.month_num}/{String(m.year_num).slice(-2)}</span>
                    </div>
                  )
                })}
              </div>
            </div>
          )}
        </div>
      </div>

      <TutorialTooltip
        page="quality-reactive"
        message={t('qualityReactiveDashboard.tutorialMessage')}
        position="top-right"
      />
    </div>
  )
}
