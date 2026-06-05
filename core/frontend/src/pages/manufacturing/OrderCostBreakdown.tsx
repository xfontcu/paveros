/**
 * OrderCostBreakdown - Phase cost breakdown panel
 */
import { useTranslation } from 'react-i18next'
import { Clock, DollarSign, Wrench, Package, Truck, TrendingDown, TrendingUp, LogIn, LogOut, Plus } from 'lucide-react'
import { Card } from '../../components/ui'
import { CostBreakdownData, phaseStatusColors } from './shared'

interface OrderCostBreakdownProps {
  ofId: string
  costData: CostBreakdownData
  canWrite: boolean
  checkinMut: { mutate: (params: { ofId: string; lineId: string; phaseId: string; data?: { is_training_session?: boolean } }) => void; isPending: boolean }
  onCheckout: (phaseId: string, lineId: string, phaseName: string) => void
  onAddConsumable: (phaseId: string, lineId: string) => void
}

export default function OrderCostBreakdown({ ofId, costData, canWrite, checkinMut, onCheckout, onAddConsumable }: OrderCostBreakdownProps) {
  const { t } = useTranslation()
  const { phases, totals } = costData
  const liveTotal = totals.labor_in_progress_eur + totals.consumables_in_progress_eur

  const kpis = [
    { icon: <DollarSign size={16} />, label: t('manufacturingDetail.labor'), value: totals.labor_cost_eur, color: 'text-blue-600' },
    { icon: <Wrench size={16} />, label: t('manufacturingDetail.machine'), value: totals.machine_cost_eur, color: 'text-indigo-600' },
    { icon: <Package size={16} />, label: t('manufacturingDetail.consumables'), value: totals.consumables_cost_eur, color: 'text-orange-600' },
    { icon: <Truck size={16} />, label: t('manufacturingDetail.subcontract'), value: totals.subcontract_cost_eur, color: 'text-purple-600' },
    { icon: <TrendingUp size={16} />, label: t('manufacturingDetail.totalClosed'), value: totals.total_cost_eur, color: 'text-green-700', bold: true },
  ]

  return (
    <Card title={
      <div className="flex items-center gap-2">
        <Clock size={18} /> {t('manufacturingDetail.timesAndCosts')}
        {liveTotal > 0 && (
          <span className="ml-2 inline-flex items-center px-2 py-0.5 rounded-full text-xs bg-blue-100 text-blue-700 font-medium">
            {t('manufacturingDetail.inProgress')}: +{liveTotal.toFixed(2)} EUR
          </span>
        )}
      </div>
    }>
      {/* KPI row */}
      <div className="grid grid-cols-2 md:grid-cols-5 gap-3 mb-4">
        {kpis.map(k => (
          <div key={k.label} className="bg-gray-50 rounded-lg p-3 text-center">
            <div className={`flex items-center justify-center gap-1 text-xs text-gray-600 dark:text-gray-300 mb-1 ${k.color}`}>
              {k.icon} {k.label}
            </div>
            <p className={`text-lg font-bold ${k.bold ? k.color : 'text-gray-800'}`}>
              {k.value.toFixed(2)} <span className="text-xs font-normal">EUR</span>
            </p>
          </div>
        ))}
      </div>

      {/* Phase table */}
      <div className="overflow-x-auto">
        <table className="w-full text-xs">
          <thead>
            <tr className="text-left text-gray-600 dark:text-gray-300 border-b">
              <th className="py-2 pr-2">{t('manufacturingDetail.comp')}</th>
              <th className="py-2 pr-2">{t('manufacturingDetail.phase')}</th>
              <th className="py-2 pr-2">{t('common.status')}</th>
              <th className="py-2 pr-2">{t('manufacturingDetail.operators')}</th>
              <th className="py-2 pr-2 text-right">{t('manufacturingDetail.estMin')}</th>
              <th className="py-2 pr-2 text-right">{t('manufacturingDetail.actualMin')}</th>
              <th className="py-2 pr-2 text-right">{t('manufacturingDetail.laborEur')}</th>
              <th className="py-2 pr-2 text-right">{t('manufacturingDetail.machineEur')}</th>
              <th className="py-2 pr-2 text-right">{t('manufacturingDetail.consEur')}</th>
              <th className="py-2 pr-2 text-right">{t('manufacturingDetail.estEur')}</th>
              <th className="py-2 pr-2 text-right">{t('manufacturingDetail.totalEur')}</th>
              {canWrite && <th className="py-2 text-center">{t('manufacturingDetail.clock')}</th>}
            </tr>
          </thead>
          <tbody>
            {phases.map(p => {
              const hasActiveSessions = p.sesiones_activas > 0
              const varianceMin = p.actual_minutes != null && p.estimated_minutes != null
                ? p.actual_minutes - p.estimated_minutes : null

              return (
                <tr key={p.phase_id} className="border-b last:border-0 hover:bg-gray-50">
                  <td className="py-2 pr-2 font-mono font-medium text-gray-700">
                    {String(p.position_code || '').trim()}-{String(p.revisión_code || '').trim()}
                  </td>
                  <td className="py-2 pr-2">{p.phase_name}</td>
                  <td className="py-2 pr-2">
                    <span className={`inline-flex items-center px-1.5 py-0.5 rounded-full text-xs font-medium ${phaseStatusColors[p.phase_status] || 'bg-gray-100 text-gray-600 dark:text-gray-300'}`}>
                      {p.phase_status === 'in_progress' ? t('manufacturingDetail.statusInProgress') :
                       p.phase_status === 'completed' ? t('manufacturingDetail.statusCompleted') :
                       p.phase_status === 'pending' ? t('manufacturingDetail.statusPending') :
                       p.phase_status === 'skipped' ? t('manufacturingDetail.statusSkipped') : p.phase_status}
                      {hasActiveSessions && <span className="ml-1 w-1.5 h-1.5 rounded-full bg-blue-500 animate-pulse inline-block" />}
                    </span>
                  </td>
                  <td className="py-2 pr-2 text-gray-600 dark:text-gray-300 max-w-[120px] truncate">
                    {p.operadores || '\u2014'}
                  </td>
                  <td className="py-2 pr-2 text-right text-gray-600 dark:text-gray-300">{p.estimated_minutes ?? '\u2014'}</td>
                  <td className="py-2 pr-2 text-right">
                    <span className={varianceMin != null && varianceMin > 0 ? 'text-red-600 font-medium' : ''}>
                      {p.actual_minutes ?? '\u2014'}
                    </span>
                    {varianceMin != null && (
                      <span className={`ml-1 ${varianceMin > 0 ? 'text-red-500' : 'text-green-500'}`}>
                        {varianceMin > 0 ? <TrendingDown size={10} className="inline" /> : <TrendingUp size={10} className="inline" />}
                      </span>
                    )}
                  </td>
                  <td className="py-2 pr-2 text-right">{p.labor_cost_eur > 0 ? p.labor_cost_eur.toFixed(2) : '\u2014'}</td>
                  <td className="py-2 pr-2 text-right">{p.machine_cost_eur > 0 ? p.machine_cost_eur.toFixed(2) : '\u2014'}</td>
                  <td className="py-2 pr-2 text-right">
                    <span className={p.consumables_cost_eur > 0 ? 'font-medium' : ''}>
                      {p.consumables_cost_eur > 0 ? p.consumables_cost_eur.toFixed(2) : '\u2014'}
                    </span>
                    {!p.is_subcontracted && canWrite && p.phase_status !== 'completed' && p.phase_status !== 'skipped' && (
                      <button
                        onClick={() => onAddConsumable(p.phase_id, p.line_id)}
                        className="ml-1 p-0.5 hover:bg-orange-50 rounded text-orange-400 hover:text-orange-600"
                        title={t('manufacturingDetail.addConsumable')}
                      >
                        <Plus size={10} />
                      </button>
                    )}
                  </td>
                  <td className="py-2 pr-2 text-right text-gray-600 dark:text-gray-300">
                    {p.estimated_cost_eur != null && p.estimated_cost_eur > 0 ? p.estimated_cost_eur.toFixed(2) : '\u2014'}
                  </td>
                  <td className={`py-2 pr-2 text-right font-semibold ${
                    p.estimated_cost_eur != null && p.estimated_cost_eur > 0 && p.total_cost_eur > p.estimated_cost_eur * 1.15
                      ? 'text-red-600' : 'text-gray-800'
                  }`}>
                    {p.total_cost_eur > 0 ? p.total_cost_eur.toFixed(2) : '\u2014'}
                    {p.is_subcontracted && p.subcontract_cost > 0 && (
                      <span className="ml-1 text-purple-600">(SC: {p.subcontract_cost.toFixed(2)})</span>
                    )}
                  </td>
                  {canWrite && (
                    <td className="py-2 text-center">
                      {!p.is_subcontracted && p.phase_status !== 'completed' && p.phase_status !== 'skipped' && (
                        <div className="flex gap-1 justify-center">
                          {!hasActiveSessions ? (
                            <button
                              onClick={() => checkinMut.mutate({ ofId, lineId: p.line_id, phaseId: p.phase_id })}
                              disabled={checkinMut.isPending}
                              className="p-1 hover:bg-green-50 rounded text-green-600"
                              title={t('manufacturingDetail.clockIn')}
                            >
                              <LogIn size={14} />
                            </button>
                          ) : (
                            <button
                              onClick={() => onCheckout(p.phase_id, p.line_id, p.phase_name)}
                              className="p-1 hover:bg-red-50 rounded text-red-500 animate-pulse"
                              title={t('manufacturingDetail.clockOut')}
                            >
                              <LogOut size={14} />
                            </button>
                          )}
                        </div>
                      )}
                    </td>
                  )}
                </tr>
              )
            })}
          </tbody>
        </table>
        {phases.length === 0 && (
          <p className="text-sm text-gray-500 dark:text-gray-400 text-center py-4">
            {t('manufacturingDetail.noPhaseCostData')}
          </p>
        )}
      </div>
    </Card>
  )
}
