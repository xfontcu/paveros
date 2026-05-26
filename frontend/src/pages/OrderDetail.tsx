/**
 * OrderDetail - PaverBD
 * Detalle de pedido confirmado con Información general, estado y actividad.
 */
import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useParams, useNavigate } from 'react-router-dom'
import { normalizeApiList } from '../utils/normalizeApiList'
import {
  ArrowLeft, ShoppingCart, DollarSign, Activity,
  FileText, Package, Truck,
} from 'lucide-react'
import EntityLink from '../components/ui/EntityLink'
import { Button, Card } from '../components/ui'
import { useOrder, useOrderActivity, useCreateActivity } from '../hooks/useApi'
import { usePermissions } from '../hooks/usePermissions'
import clsx from 'clsx'

const statusConfig: Record<string, { labelKey: string; bg: string; text: string }> = {
  confirmado:      { labelKey: 'orderDetail.statusConfirmado',      bg: 'bg-blue-900/60',    text: 'text-blue-300' },
  en_diseno:       { labelKey: 'orderDetail.statusEnDiseno',       bg: 'bg-purple-900/60',  text: 'text-purple-300' },
  en_Fabricación:  { labelKey: 'orderDetail.statusEnFabricacion',  bg: 'bg-yellow-900/60',  text: 'text-yellow-300' },
  en_pruebas:      { labelKey: 'orderDetail.statusEnPruebas',      bg: 'bg-orange-900/60',  text: 'text-orange-300' },
  entregado:       { labelKey: 'orderDetail.statusEntregado',       bg: 'bg-green-900/60',   text: 'text-green-300' },
  facturado:       { labelKey: 'orderDetail.statusFacturado',       bg: 'bg-emerald-900/60', text: 'text-emerald-300' },
  cerrado:         { labelKey: 'orderDetail.statusCerrado',         bg: 'bg-gray-700',       text: 'text-gray-300' },
  cancelado:       { labelKey: 'orderDetail.statusCancelado',       bg: 'bg-red-900/60',     text: 'text-red-300' },
}

function getActivityTypeLabel(type: string, t: ReturnType<typeof useTranslation>['t']): string {
  const labels: Record<string, string> = {
    llamada: t('orderDetail.activityLlamada'),
    email: t('orderDetail.activityEmail'),
    Reunión: t('orderDetail.activityReunion'),
    visita: t('orderDetail.activityVisita'),
    envio_oferta: t('orderDetail.activityEnvioOferta'),
    negociacion: t('orderDetail.activityNegociacion'),
    seguimiento: t('orderDetail.activitySeguimiento'),
    reclamacion: t('orderDetail.activityReclamacion'),
    feedback: t('orderDetail.activityFeedback'),
    otro: t('orderDetail.activityOtro'),
  }
  return labels[type] || type
}

type TabKey = 'general' | 'actividad'

export default function OrderDetail() {
  const { t } = useTranslation()
  const { id } = useParams<{ id: string }>()
  const navigate = useNavigate()
  const { data: order, isLoading } = useOrder(id!)
  const [activeTab, setActiveTab] = useState<TabKey>('general')

  if (isLoading) {
    return (
      <div className="animate-pulse space-y-4">
        <div className="h-10 bg-gray-700/50 rounded-lg w-1/3" />
        <div className="h-64 bg-gray-700/50 rounded-xl" />
      </div>
    )
  }

  const o = order as Record<string, unknown> | undefined
  if (!o) return <div className="text-center py-12 text-gray-500">{t('orderDetail.notFound')}</div>

  const status = String(o.status || 'confirmado')
  const stCfg = statusConfig[status] || statusConfig.confirmado

  return (
    <div className="space-y-4">
      {/* Header */}
      <div className="flex flex-col sm:flex-row sm:items-center gap-3">
        <Button variant="ghost" size="sm" onClick={() => navigate('/orders')}>
          <ArrowLeft size={16} /> {t('common.back')}
        </Button>
        <div className="flex-1 min-w-0">
          <div className="flex flex-wrap items-center gap-2">
            <h1 className="text-2xl font-bold text-gray-100">{String(o.order_number)}</h1>
            <span className={clsx('inline-flex px-2.5 py-1 rounded-full text-xs font-medium', stCfg.bg, stCfg.text)}>
              {t(stCfg.labelKey)}
            </span>
          </div>
          <p className="text-sm text-gray-500 mt-0.5">
            {String(o.customer_name || '')}
            {Boolean(o.quotation_number) && <> - Oferta: <span className="font-mono">{String(o.quotation_number)}</span></>}
          </p>
        </div>
      </div>

      {/* Tabs */}
      <div className="flex gap-1 bg-gray-800/50 p-1 rounded-lg overflow-x-auto">
        {[
          { key: 'general' as TabKey, label: t('orderDetail.general'), icon: ShoppingCart },
          { key: 'actividad' as TabKey, label: t('orderDetail.activity'), icon: Activity },
        ].map(tb => {
          const Icon = tb.icon
          return (
            <button
              key={tb.key}
              onClick={() => setActiveTab(tb.key)}
              className={clsx(
                'flex items-center gap-1.5 px-4 py-2 rounded-md text-sm font-medium transition-colors whitespace-nowrap',
                activeTab === tb.key ? 'bg-gray-700 text-[#c8a96e] shadow-sm' : 'text-gray-500 hover:text-gray-300'
              )}
            >
              <Icon size={14} />
              {tb.label}
            </button>
          )
        })}
      </div>

      {activeTab === 'general' && <TabGeneral o={o} />}
      {activeTab === 'actividad' && <TabActividad orderId={id!} />}
    </div>
  )
}

// ============================================================
// TAB: General
// ============================================================
function TabGeneral({ o }: { o: Record<string, unknown> }) {
  const { t } = useTranslation()
  const value = Number(o.order_value_eur || 0)

  return (
    <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
      <Card title={t('orderDetail.orderInfo')} icon={<ShoppingCart size={18} />}>
        <dl className="space-y-3 text-sm">
          {([
            ['orderDetail.orderNumber', o.order_number],
            ['orderDetail.orderStatus', t(statusConfig[String(o.status)]?.labelKey || 'orderDetail.statusConfirmado')],
            ['orderDetail.orderDate', o.order_date ? new Date(String(o.order_date)).toLocaleDateString('es-ES') : '-'],
            ['orderDetail.customerPO', o.customer_po_number || '-'],
            ['orderDetail.originQuotation', o.quotation_number || '-'],
            ['orderDetail.comercial', o.comercial || '-'],
            ['orderDetail.projectManager', o.project_manager || '-'],
            ['orderDetail.createdBy', o.creado_por || '-'],
          ] as [string, unknown][]).map(([k, v]) => (
            <div key={String(k)}>
              <dt className="text-gray-500 text-xs">{t(String(k))}</dt>
              <dd className="font-medium text-gray-200">{String(v ?? '-')}</dd>
            </div>
          ))}
        </dl>
      </Card>

      <Card title={t('orderDetail.customerProduct')} icon={<Package size={18} />}>
        <dl className="space-y-3 text-sm">
          <div><dt className="text-gray-500 text-xs">{t('orderDetail.customer')}</dt><dd className="font-medium text-gray-200">{`${o.customer_name || '-'} (${o.customer_code || '-'})`}</dd></div>
          <div><dt className="text-gray-500 text-xs">{t('orderDetail.country')}</dt><dd className="font-medium text-gray-200">{String(o.customer_country || '-')}</dd></div>
          <div><dt className="text-gray-500 text-xs">{t('orderDetail.product')}</dt><dd><EntityLink type="product" id={o.product_id as string} label={o.product_name ? `${o.product_name} (${o.product_code})` : null} fallback="-" className="text-green-400 hover:text-green-300" /></dd></div>
          <div><dt className="text-gray-500 text-xs">{t('orderDetail.die')}</dt><dd><EntityLink type="die" id={o.die_id as string} label={o.die_number as string} fallback="-" className="text-blue-400 hover:text-blue-300" /></dd></div>
          <div><dt className="text-gray-500 text-xs">{t('orderDetail.partDescription')}</dt><dd className="font-medium text-gray-200">{String(o.part_description || '-')}</dd></div>
        </dl>
      </Card>

      {/* Económico */}
      <Card title={t('orderDetail.orderValue')} icon={<DollarSign size={18} />}>
        <div className="text-center">
          <p className="text-3xl font-bold text-[#c8a96e]">
            {value.toLocaleString('es-ES', { minimumFractionDigits: 2 })} EUR
          </p>
          <p className="text-xs text-gray-500 mt-1">{String(o.currency_code || 'EUR')}</p>
          {Boolean(o.payment_terms) && (
            <p className="text-sm text-gray-400 mt-2">{t('orderDetail.conditions')}: {String(o.payment_terms)}</p>
          )}
        </div>
      </Card>

      {/* Entregas */}
      <Card title={t('orderDetail.deliveryDates')} icon={<Truck size={18} />}>
        <dl className="space-y-3 text-sm">
          <div>
            <dt className="text-gray-500 text-xs">{t('orderDetail.deliveryRequested')}</dt>
            <dd className="font-medium text-gray-200">
              {o.requested_delivery ? new Date(String(o.requested_delivery)).toLocaleDateString('es-ES') : '-'}
            </dd>
          </div>
          <div>
            <dt className="text-gray-500 text-xs">{t('orderDetail.deliveryConfirmed')}</dt>
            <dd className="font-medium text-gray-200">
              {o.confirmed_delivery ? new Date(String(o.confirmed_delivery)).toLocaleDateString('es-ES') : '-'}
            </dd>
          </div>
          <div>
            <dt className="text-gray-500 text-xs">{t('orderDetail.deliveryActual')}</dt>
            <dd className={clsx('font-medium', o.actual_delivery ? 'text-green-400' : 'text-gray-200')}>
              {o.actual_delivery ? new Date(String(o.actual_delivery)).toLocaleDateString('es-ES') : t('orderDetail.deliveryPending')}
            </dd>
          </div>
          <div>
            <dt className="text-gray-500 text-xs">{t('orderDetail.elapsedDays')}</dt>
            <dd className="font-medium text-gray-200">{String(o.dias_transcurridos ?? '-')} {t('orderDetail.days')}</dd>
          </div>
        </dl>
      </Card>

      {/* Notas */}
      {Boolean(o.notes) && (
        <Card title={t('common.notes')} icon={<FileText size={18} />} className="md:col-span-2">
          <p className="text-sm text-gray-300">{String(o.notes)}</p>
        </Card>
      )}
    </div>
  )
}

// ============================================================
// TAB: Actividad
// ============================================================
function TabActividad({ orderId }: { orderId: string }) {
  const { t } = useTranslation()
  const { data: activityRaw } = useOrderActivity(orderId)
  const createActivityMut = useCreateActivity()
  const { canWrite } = usePermissions()
  const [showAdd, setShowAdd] = useState(false)
  const [newAct, setNewAct] = useState({ activity_type: 'seguimiento', description: '' })

  const activities = normalizeApiList<Record<string, unknown>>(activityRaw)

  const handleAdd = () => {
    if (!newAct.description.trim()) return
    createActivityMut.mutate({
      company_id: 1,
      entity_type: 'order',
      entity_id: orderId,
      activity_type: newAct.activity_type,
      description: newAct.description,
    }, {
      onSuccess: () => {
        setShowAdd(false)
        setNewAct({ activity_type: 'seguimiento', description: '' })
      },
    })
  }

  return (
    <Card title={t('orderDetail.activity')} icon={<Activity size={18} />}>
      {activities.length === 0 && !showAdd ? (
        <div className="text-center py-8 text-gray-500">
          <Activity size={32} className="mx-auto mb-2 opacity-50" />
          <p className="text-sm">{t('orderDetail.noActivity')}</p>
        </div>
      ) : (
        <div className="space-y-3">
          {activities.map((a, idx) => (
            <div key={idx} className="bg-gray-900/50 border border-gray-700/30 rounded-lg p-3">
              <div className="flex items-center justify-between mb-1">
                <span className="text-xs font-semibold text-[#c8a96e] uppercase">
                  {getActivityTypeLabel(String(a.activity_type), t)}
                </span>
                <span className="text-xs text-gray-600">
                  {a.activity_date ? new Date(String(a.activity_date)).toLocaleString('es-ES') : '-'}
                </span>
              </div>
              <p className="text-sm text-gray-300">{String(a.description || '-')}</p>
              <p className="text-xs text-gray-500 mt-1">{String(a.performed_by_name || '-')}</p>
            </div>
          ))}
        </div>
      )}

      {canWrite('gmao') && (
        <div className="mt-4">
          {!showAdd ? (
            <Button variant="secondary" size="sm" onClick={() => setShowAdd(true)}>
              {t('orderDetail.recordActivity')}
            </Button>
          ) : (
            <div className="bg-gray-900/50 p-4 rounded-lg border border-gray-700/50 space-y-3">
              <select
                value={newAct.activity_type}
                onChange={e => setNewAct(p => ({ ...p, activity_type: e.target.value }))}
                className="w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200"
              >
                {['llamada', 'email', 'Reunión', 'visita', 'envio_oferta', 'negociacion', 'seguimiento', 'reclamacion', 'feedback', 'otro'].map(k => (
                  <option key={k} value={k}>{getActivityTypeLabel(k, t)}</option>
                ))}
              </select>
              <textarea
                value={newAct.description}
                onChange={e => setNewAct(p => ({ ...p, description: e.target.value }))}
                rows={2}
                placeholder={t('orderDetail.activityDescription')}
                className="w-full px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200"
              />
              <div className="flex gap-2">
                <Button variant="primary" size="sm" loading={createActivityMut.isPending} onClick={handleAdd}>{t('common.save')}</Button>
                <Button variant="ghost" size="sm" onClick={() => setShowAdd(false)}>{t('common.cancel')}</Button>
              </div>
            </div>
          )}
        </div>
      )}
    </Card>
  )
}
