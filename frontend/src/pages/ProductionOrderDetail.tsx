/**
 * ProductionOrderDetail - PaverBD
 * Detalle con runs, tiempo, OEE, costes. Dark theme, responsive.
 */
import { useTranslation } from 'react-i18next'
import { useParams } from 'react-router-dom'
import { Factory, Clock, Gauge, Package } from 'lucide-react'
import { PageHeader } from '../components/ui/PageHeader'
import CascadeTreeView from '../components/CascadeTreeView'
import QualityGatesPanel from '../components/QualityGatesPanel'
import EntityLink from '../components/ui/EntityLink'
import { useProductionOrder } from '../hooks/useApi'
import clsx from 'clsx'

const statusConfig: Record<string, { label: string; bg: string; text: string }> = {
  planificada:    { label: 'Planificada',    bg: 'bg-gray-700',       text: 'text-gray-300' },
  preparando:     { label: 'Preparando',     bg: 'bg-blue-900/60',    text: 'text-blue-300' },
  en_Producción:  { label: 'En Producción',  bg: 'bg-green-900/60',   text: 'text-green-300' },
  pausada:        { label: 'Pausada',        bg: 'bg-yellow-900/60',  text: 'text-yellow-300' },
  completada:     { label: 'Completada',     bg: 'bg-emerald-900/60', text: 'text-emerald-300' },
  cancelada:      { label: 'Cancelada',      bg: 'bg-red-900/60',     text: 'text-red-300' },
}

export default function ProductionOrderDetail() {
  const { t } = useTranslation()
  const { id } = useParams<{ id: string }>()
  const { data: order, isLoading } = useProductionOrder(id || '')

  if (isLoading) {
    return (
      <div className="flex items-center justify-center py-16">
        <svg className="animate-spin h-8 w-8 text-[#c8a96e]" viewBox="0 0 24 24">
          <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" fill="none" />
          <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8v4a4 4 0 00-4 4H4z" />
        </svg>
      </div>
    )
  }

  if (!order) {
    return (
      <div className="text-center py-16">
        <Factory size={48} className="mx-auto mb-4 text-gray-600" />
        <p className="text-gray-600 dark:text-gray-300">{t('productionOrderDetail.notFound')}</p>
      </div>
    )
  }

  const stCfg = statusConfig[order.status as string] || statusConfig.planificada
  const runs = (order.runs as Array<Record<string, unknown>>) || []

  return (
    <div className="space-y-6">
      {/* Header */}
      <PageHeader
        backTo="/production/orders"
        title={order.po_number as string}
        subtitle={<>{order.empresa as string}</>}
        badges={<span className={clsx('inline-flex px-2.5 py-1 rounded-full text-xs font-medium', stCfg.bg, stCfg.text)}>{stCfg.label}</span>}
      />

      {/* Info grid */}
      <div className="grid grid-cols-2 md:grid-cols-4 gap-4">
        <div className="bg-gray-800/50 rounded-lg border border-gray-700/50 p-3">
          <span className="text-xs text-gray-600 dark:text-gray-300">{t('productionOrderDetail.die')}</span>
          <div className="mt-0.5"><EntityLink type="die" id={order.die_id as string} label={order.die_number as string} fallback="-" className="text-blue-400 hover:text-blue-300" /></div>
        </div>
        <div className="bg-gray-800/50 rounded-lg border border-gray-700/50 p-3">
          <span className="text-xs text-gray-600 dark:text-gray-300">{t('productionOrderDetail.product')}</span>
          <div className="mt-0.5"><EntityLink type="product" id={order.product_id as string} label={order.product_code as string} fallback="-" className="text-green-400 hover:text-green-300" /></div>
        </div>
        <div className="bg-gray-800/50 rounded-lg border border-gray-700/50 p-3">
          <span className="text-xs text-gray-600 dark:text-gray-300">{t('productionOrderDetail.workcenter')}</span>
          <div className="mt-0.5"><EntityLink type="machine" id={order.workcenter_id as string} label={order.workcenter_name as string} fallback="-" className="text-red-400 hover:text-red-300" /></div>
        </div>
        <InfoCard label={t('productionOrderDetail.turno')} value={order.shift_name as string || '-'} />
        <InfoCard label={t('productionOrderDetail.ordered')} value={String(order.quantity_ordered)} icon={<Package size={14} className="text-gray-600 dark:text-gray-300" />} />
        <InfoCard label={t('productionOrderDetail.produced')} value={String(order.quantity_produced ?? 0)} />
        <InfoCard label={t('productionOrderDetail.good')} value={String(order.quantity_good ?? 0)} />
        <InfoCard label={t('productionOrderDetail.scrap')} value={String(order.quantity_scrap ?? 0)} />
      </div>

      {/* OEE + Coste */}
      <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
        <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-5">
          <h2 className="text-sm font-semibold text-gray-500 dark:text-gray-400 mb-3 flex items-center gap-2">
            <Gauge size={14} /> {t('productionOrderDetail.oee')}
          </h2>
          <div className="grid grid-cols-4 gap-4 text-center">
            <OeeItem label={t('productionOrderDetail.availability')} value={order.oee_availability_pct as number} />
            <OeeItem label={t('productionOrderDetail.performance')} value={order.oee_performance_pct as number} />
            <OeeItem label={t('productionOrderDetail.quality')} value={order.oee_quality_pct as number} />
            <OeeItem label={t('productionOrderDetail.overall')} value={order.oee_overall_pct as number} highlight />
          </div>
        </div>
        <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-5">
          <h2 className="text-sm font-semibold text-gray-500 dark:text-gray-400 mb-3 flex items-center gap-2">
            <Clock size={14} /> {t('productionOrderDetail.timeAndCost')}
          </h2>
          <div className="grid grid-cols-2 gap-4 text-sm">
            <div>
              <p className="text-xs text-gray-600 dark:text-gray-300">{t('productionOrderDetail.estimatedCost')}</p>
              <p className="text-gray-200 font-semibold">{order.estimated_cost_eur ? `${(order.estimated_cost_eur as number).toFixed(2)} EUR` : '-'}</p>
            </div>
            <div>
              <p className="text-xs text-gray-600 dark:text-gray-300">{t('productionOrderDetail.actualCost')}</p>
              <p className="text-gray-200 font-semibold">{order.actual_cost_eur ? `${(order.actual_cost_eur as number).toFixed(2)} EUR` : '-'}</p>
            </div>
            <div>
              <p className="text-xs text-gray-600 dark:text-gray-300">{t('productionOrderDetail.costPerPiece')}</p>
              <p className="text-[#c8a96e] font-bold">{order.cost_per_piece_eur ? `${(order.cost_per_piece_eur as number).toFixed(4)} EUR` : '-'}</p>
            </div>
            <div>
              <p className="text-xs text-gray-600 dark:text-gray-300">{t('productionOrderDetail.completed')}</p>
              <p className="text-gray-200 font-semibold">{order.completion_pct != null ? `${order.completion_pct}%` : '-'}</p>
            </div>
          </div>
        </div>
      </div>

      {/* Runs */}
      <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-5">
        <h2 className="text-lg font-semibold text-gray-200 mb-4">{t('productionOrderDetail.productionRuns')}</h2>
        {runs.length === 0 ? (
          <p className="text-sm text-gray-600 dark:text-gray-300 text-center py-6">{t('productionOrderDetail.noRuns')}</p>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="border-b border-gray-700/50">
                  <th className="text-left px-3 py-2 font-semibold text-gray-500 dark:text-gray-400">{t('productionOrderDetail.start')}</th>
                  <th className="text-left px-3 py-2 font-semibold text-gray-500 dark:text-gray-400">{t('productionOrderDetail.end')}</th>
                  <th className="text-left px-3 py-2 font-semibold text-gray-500 dark:text-gray-400">{t('productionOrderDetail.operator')}</th>
                  <th className="text-right px-3 py-2 font-semibold text-gray-500 dark:text-gray-400">{t('productionOrderDetail.strokes')}</th>
                  <th className="text-right px-3 py-2 font-semibold text-gray-500 dark:text-gray-400">{t('productionOrderDetail.pieces')}</th>
                  <th className="text-right px-3 py-2 font-semibold text-gray-500 dark:text-gray-400">{t('productionOrderDetail.scrap')}</th>
                  <th className="text-right px-3 py-2 font-semibold text-gray-500 dark:text-gray-400">{t('productionOrderDetail.good')}</th>
                </tr>
              </thead>
              <tbody>
                {runs.map((r) => (
                  <tr key={r.id as string} className="border-b border-gray-700/30">
                    <td className="px-3 py-2 text-gray-300 text-xs">{r.run_start ? new Date(r.run_start as string).toLocaleString('es-ES') : '-'}</td>
                    <td className="px-3 py-2 text-gray-500 dark:text-gray-400 text-xs">{r.run_end ? new Date(r.run_end as string).toLocaleString('es-ES') : t('productionOrderDetail.inProgress')}</td>
                    <td className="px-3 py-2 text-gray-300">{r.operario as string}</td>
                    <td className="px-3 py-2 text-right text-gray-500 dark:text-gray-400">{(r.strokes as number)?.toLocaleString()}</td>
                    <td className="px-3 py-2 text-right text-gray-300">{(r.pieces_produced as number)?.toLocaleString()}</td>
                    <td className="px-3 py-2 text-right text-red-400">{r.pieces_scrap as number}</td>
                    <td className="px-3 py-2 text-right text-green-400">{(r.pieces_good as number)?.toLocaleString()}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </div>

      {/* Notas */}
      {order.notes && (
        <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-5">
          <h2 className="text-sm font-semibold text-gray-500 dark:text-gray-400 mb-2">{t('productionOrderDetail.notes')}</h2>
          <p className="text-gray-200 text-sm whitespace-pre-wrap">{order.notes as string}</p>
        </div>
      )}

      {/* Quality Gates */}
      {id && <QualityGatesPanel entityType="po" entityId={id} />}

      {/* Cascade Documental */}
      {id && <CascadeTreeView entityType="po" entityId={id} />}
    </div>
  )
}

function InfoCard({ label, value, icon }: { label: string; value: string; icon?: React.ReactNode }) {
  return (
    <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-4">
      <p className="text-xs text-gray-600 dark:text-gray-300 mb-1">{label}</p>
      <div className="flex items-center gap-1.5">
        {icon}
        <p className="text-sm font-semibold text-gray-200">{value}</p>
      </div>
    </div>
  )
}

function OeeItem({ label, value, highlight }: { label: string; value?: number | null; highlight?: boolean }) {
  const display = value != null ? `${value}%` : '-'
  const cls = value == null ? 'text-gray-500' :
    value >= 85 ? 'text-green-400' : value >= 60 ? 'text-yellow-400' : 'text-red-400'
  return (
    <div>
      <p className="text-xs text-gray-600 dark:text-gray-300 mb-1">{label}</p>
      <p className={clsx('font-bold', highlight ? 'text-lg' : 'text-sm', cls)}>{display}</p>
    </div>
  )
}
