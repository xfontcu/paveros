/**
 * WorkcenterList - PaverBD
 * Lista workcenters con estado. Dark theme, responsive.
 */
import { useTranslation } from 'react-i18next'
import { logger } from '../utils/logger'
import { Gauge, Settings, Activity } from 'lucide-react'
import { normalizeApiList } from '../utils/normalizeApiList'
import { useProductionWorkcenters } from '../hooks/useApi'
import clsx from 'clsx'

const getStatusConfig = (t: (key: string) => string): Record<string, { label: string; cls: string }> => ({
  activo:        { label: t('workcenterList.statusActive'),        cls: 'bg-green-900/60 text-green-300' },
  inactivo:      { label: t('workcenterList.statusInactive'),      cls: 'bg-gray-700 text-gray-300' },
  mantenimiento: { label: t('workcenterList.statusMaintenance'), cls: 'bg-yellow-900/60 text-yellow-300' },
})

const getTypeLabels = (t: (key: string) => string): Record<string, string> => ({
  prensa_estampacion: t('workcenterList.typePresaEstampacion'),
  cnc_fresa: t('workcenterList.typeCncFresa'),
  cnc_hilo: t('workcenterList.typeCncHilo'),
  cnc_penetracion: t('workcenterList.typeCncPenetracion'),
  rectificadora: t('workcenterList.typeRectificadora'),
  torno: t('workcenterList.typeTorno'),
  montaje: t('workcenterList.typeMontaje'),
  Inspección: t('workcenterList.typeInspection'),
  Almacén: t('workcenterList.typeWarehouse'),
  otro: t('workcenterList.typeOther'),
})

export default function WorkcenterList() {
  const { t } = useTranslation()
  const { data: rawData, isLoading } = useProductionWorkcenters()
  const statusConfig = getStatusConfig(t)
  const typeLabels = getTypeLabels(t)

  // Defense in depth: filter deleted_at defensively
  const items = (() => {
    const list = normalizeApiList(rawData)
    const originalLength = list.length
    const filtered = list.filter(w => !w.deleted_at)
    if (filtered.length < originalLength) {
      logger.warn(`[SECURITY] Backend devolvió ${originalLength - filtered.length} registros deleted en WorkcenterList`)
    }
    return filtered
  })()

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex items-center gap-3">
        <Gauge className="text-[#c8a96e]" size={28} />
        <h1 className="text-2xl font-bold text-gray-100">{t('workcenters.title')}</h1>
        <span className="px-2.5 py-0.5 rounded-full bg-[#c8a96e]/10 text-[#c8a96e] text-sm font-semibold">{items.length}</span>
      </div>

      {/* Cards grid */}
      <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
        {isLoading ? (
          <div className="col-span-full flex items-center justify-center py-16">
            <svg className="animate-spin h-8 w-8 text-[#c8a96e]" viewBox="0 0 24 24">
              <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" fill="none" />
              <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8v4a4 4 0 00-4 4H4z" />
            </svg>
          </div>
        ) : items.length === 0 ? (
          <div className="col-span-full flex flex-col items-center justify-center py-16 text-gray-600 dark:text-gray-300">
            <Gauge size={40} className="mb-3 opacity-50" />
            <p className="text-sm">{t('workcenterList.noWorkcenters')}</p>
          </div>
        ) : (
          items.map((wc: Record<string, unknown>) => {
            const st = statusConfig[wc.status as string] || statusConfig.inactivo
            const activeOrders = (wc.ordenes_activas as number) || 0
            return (
              <div key={wc.id as string}
                className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-5 hover:border-[#c8a96e]/30 transition-colors">
                <div className="flex items-center justify-between mb-3">
                  <div className="flex items-center gap-2">
                    <Settings size={18} className="text-[#c8a96e]" />
                    <span className="font-mono font-bold text-gray-100">{wc.workcenter_code as string}</span>
                  </div>
                  <span className={clsx('inline-flex px-2.5 py-1 rounded-full text-xs font-medium', st.cls)}>{st.label}</span>
                </div>
                <h3 className="text-sm font-semibold text-gray-200 mb-2">{wc.workcenter_name as string}</h3>
                <div className="grid grid-cols-2 gap-2 text-xs text-gray-600 dark:text-gray-300">
                  <span>{t('workcenterList.labelType')} <span className="text-gray-500 dark:text-gray-400">{typeLabels[wc.workcenter_type as string] || String(wc.workcenter_type)}</span></span>
                  <span>{t('workcenterList.labelMachine')} <span className="text-gray-500 dark:text-gray-400">{String(wc.machine_name || '-')}</span></span>
                  <span>{t('workcenterList.labelOeeTarget')} <span className="text-[#c8a96e] font-medium">{wc.target_oee_pct ? `${wc.target_oee_pct}%` : '-'}</span></span>
                  <span>{t('workcenterList.labelCostPerHour')} <span className="text-gray-500 dark:text-gray-400">{wc.cost_per_hour_eur ? `${(wc.cost_per_hour_eur as number).toFixed(2)} EUR` : '-'}</span></span>
                </div>
                {activeOrders > 0 && (
                  <div className="mt-3 flex items-center gap-1.5 text-xs text-green-400">
                    <Activity size={12} />
                    <span className="font-medium">{activeOrders} {t('workcenterList.activeOrders')}{activeOrders > 1 ? 'es' : ''} activa{activeOrders > 1 ? 's' : ''}</span>
                  </div>
                )}
              </div>
            )
          })
        )}
      </div>
    </div>
  )
}

