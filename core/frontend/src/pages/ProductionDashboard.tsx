/**
 * ProductionDashboard - PaverBD
 * OEE por workcenter, piezas/hora, ordenes activas.
 * Dark theme, responsive.
 */
import { useMemo } from 'react'
import { useTranslation } from 'react-i18next'
import { useNavigate } from 'react-router-dom'
import { normalizeApiList } from '../utils/normalizeApiList'
import {
  Factory, Activity, ArrowRight, Gauge, Package,
} from 'lucide-react'
import { useProductionDashboard, useProductionWorkcenters } from '../hooks/useApi'
import clsx from 'clsx'

function getStatusConfig(t: (key: string) => string): Record<string, { label: string; bg: string; text: string }> {
  return {
    planificada:    { label: t('productionDashboard.statusPlanned'),      bg: 'bg-gray-700',       text: 'text-gray-300' },
    preparando:     { label: t('productionDashboard.statusPreparing'),    bg: 'bg-blue-900/60',    text: 'text-blue-300' },
    en_Producción:  { label: t('productionDashboard.statusProducing'),    bg: 'bg-green-900/60',   text: 'text-green-300' },
    pausada:        { label: t('productionDashboard.statusPaused'),       bg: 'bg-yellow-900/60',  text: 'text-yellow-300' },
    completada:     { label: t('productionDashboard.statusCompleted'),    bg: 'bg-emerald-900/60', text: 'text-emerald-300' },
    cancelada:      { label: t('productionDashboard.statusCancelled'),    bg: 'bg-red-900/60',     text: 'text-red-300' },
  }
}

export default function ProductionDashboard() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const { data: orders = [], isLoading: loadOrders } = useProductionDashboard()
  const { data: workcenters = [], isLoading: loadWc } = useProductionWorkcenters()

  const orderList = normalizeApiList(orders)
  const wcList = normalizeApiList(workcenters)
  const statusConfig = getStatusConfig(t)

  const stats = useMemo(() => ({
    activas: orderList.filter((o: Record<string, unknown>) => o.status === 'en_Producción').length,
    planificadas: orderList.filter((o: Record<string, unknown>) => o.status === 'planificada').length,
    completadas: orderList.filter((o: Record<string, unknown>) => o.status === 'completada').length,
    avgOee: (() => {
      const withOee = orderList.filter((o: Record<string, unknown>) => o.oee_overall_pct != null)
      if (withOee.length === 0) return 0
      return Math.round(withOee.reduce((sum: number, o: Record<string, unknown>) => sum + (o.oee_overall_pct as number), 0) / withOee.length)
    })(),
  }), [orderList])

  const isLoading = loadOrders || loadWc

  const activeOrders = orderList
    .filter((o: Record<string, unknown>) => o.status === 'en_Producción' || o.status === 'preparando')
    .slice(0, 8)

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex items-center gap-3">
        <Factory className="text-[#c8a96e]" size={28} />
        <h1 className="text-2xl font-bold text-gray-100">{t('production.title')}</h1>
      </div>

      {/* Stats */}
      <div className="grid grid-cols-2 lg:grid-cols-4 gap-4">
        <StatCard icon={Activity} label={t('production.activeOrders')} value={stats.activas} color="green" loading={isLoading} />
        <StatCard icon={Package} label={t('production.planned')} value={stats.planificadas} color="blue" loading={isLoading} />
        <StatCard icon={Factory} label={t('production.completed')} value={stats.completadas} color="gold" loading={isLoading} />
        <StatCard icon={Gauge} label={t('production.avgOee')} value={stats.avgOee} suffix="%" color="orange" loading={isLoading} />
      </div>

      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
        {/* Ordenes activas */}
        <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-5">
          <div className="flex items-center justify-between mb-4">
            <h2 className="text-lg font-semibold text-gray-200 flex items-center gap-2">
              <Activity size={18} className="text-green-400" />
              {t('production.activeOrders')}
            </h2>
            <button onClick={() => navigate('/production/orders')} className="text-xs text-[#c8a96e] hover:underline flex items-center gap-1">
              {t('productionDashboard.viewAll')} <ArrowRight size={12} />
            </button>
          </div>
          {isLoading ? <LoadingSpinner /> : activeOrders.length === 0 ? (
            <p className="text-sm text-gray-600 dark:text-gray-300 text-center py-6">{t('productionDashboard.noActiveOrders')}</p>
          ) : (
            <div className="space-y-2">
              {activeOrders.map((o: Record<string, unknown>) => {
                const stCfg = statusConfig[o.status as string] || statusConfig.planificada
                return (
                  <div key={o.po_number as string}
                    onClick={() => navigate('/production/orders')}
                    className="flex items-center justify-between p-3 bg-gray-900/50 rounded-lg cursor-pointer hover:bg-gray-700/30 transition-colors">
                    <div className="min-w-0 flex-1">
                      <div className="flex items-center gap-2">
                        <span className="font-mono text-sm font-semibold text-gray-200">{o.po_number as string}</span>
                        <span className={clsx('inline-flex px-2 py-0.5 rounded-full text-[10px] font-medium', stCfg.bg, stCfg.text)}>{stCfg.label}</span>
                      </div>
                      <p className="text-xs text-gray-600 dark:text-gray-300 mt-0.5">{o.die_number as string} - {o.workcenter_name as string || t('productionDashboard.noWorkcenter')}</p>
                    </div>
                    <div className="text-right flex-shrink-0 ml-2">
                      {o.completion_pct != null && (
                        <span className="text-sm font-semibold text-[#c8a96e]">{o.completion_pct as number}%</span>
                      )}
                    </div>
                  </div>
                )
              })}
            </div>
          )}
        </div>

        {/* Workcenters */}
        <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-5">
          <div className="flex items-center justify-between mb-4">
            <h2 className="text-lg font-semibold text-gray-200 flex items-center gap-2">
              <Gauge size={18} className="text-blue-400" />
              {t('productionDashboard.workcenters')}
            </h2>
            <button onClick={() => navigate('/production/workcenters')} className="text-xs text-[#c8a96e] hover:underline flex items-center gap-1">
              {t('productionDashboard.viewAll')} <ArrowRight size={12} />
            </button>
          </div>
          {isLoading ? <LoadingSpinner /> : wcList.length === 0 ? (
            <p className="text-sm text-gray-600 dark:text-gray-300 text-center py-6">{t('productionDashboard.noWorkcenters')}</p>
          ) : (
            <div className="space-y-2">
              {wcList.slice(0, 8).map((wc: Record<string, unknown>) => {
                const active = (wc.ordenes_activas as number) || 0
                const statusCls = wc.status === 'activo' ? 'text-green-400' : wc.status === 'mantenimiento' ? 'text-yellow-400' : 'text-gray-500'
                return (
                  <div key={wc.id as string} className="flex items-center justify-between p-3 bg-gray-900/50 rounded-lg">
                    <div className="min-w-0 flex-1">
                      <span className="font-mono text-sm font-semibold text-gray-200">{wc.workcenter_code as string}</span>
                      <span className="text-xs text-gray-600 dark:text-gray-300 ml-2">{wc.workcenter_name as string}</span>
                    </div>
                    <div className="flex items-center gap-3 flex-shrink-0">
                      {active > 0 && (
                        <span className="text-xs text-green-400 font-medium">{active} OPs</span>
                      )}
                      <span className={clsx('text-xs font-medium capitalize', statusCls)}>{wc.status as string}</span>
                    </div>
                  </div>
                )
              })}
            </div>
          )}
        </div>
      </div>
    </div>
  )
}

function StatCard({ icon: Icon, label, value, color, suffix, loading }: {
  icon: typeof Factory; label: string; value: number; color: string; suffix?: string; loading: boolean
}) {
  const colorMap: Record<string, string> = {
    gold: 'bg-[#c8a96e]/10 text-[#c8a96e]',
    green: 'bg-green-900/30 text-green-400',
    blue: 'bg-blue-900/30 text-blue-400',
    orange: 'bg-orange-900/30 text-orange-400',
  }
  return (
    <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-4 flex items-center gap-4">
      <div className={clsx('p-2.5 rounded-lg', colorMap[color])}>
        <Icon size={20} />
      </div>
      <div>
        <p className="text-2xl font-bold text-gray-100">{loading ? '-' : `${value}${suffix || ''}`}</p>
        <p className="text-xs text-gray-600 dark:text-gray-300">{label}</p>
      </div>
    </div>
  )
}

function LoadingSpinner() {
  return (
    <div className="flex items-center justify-center py-8">
      <svg className="animate-spin h-6 w-6 text-[#c8a96e]" viewBox="0 0 24 24">
        <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" fill="none" />
        <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8v4a4 4 0 00-4 4H4z" />
      </svg>
    </div>
  )
}
