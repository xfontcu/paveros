/**
 * ControlPlanDetail - PaverBD
 * Vista de detall d'una Pauta de Control (view-only).
 * Mostra capçalera, stats i taula de punts de control.
 * Per editar, utilitza el botó "Editar" → ControlPlanEditor.
 */
import { useCallback, useEffect, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useNavigate, useParams } from 'react-router-dom'
import {
  ArrowLeft, ClipboardList, Star, Loader2, AlertTriangle,
  Shield, Pencil, Package, Wrench,
} from 'lucide-react'
import { PageHeader } from '../components/ui/PageHeader'
import clsx from 'clsx'
import api, { getErrorMessage } from '../services/api'
import EntityLink from '../components/ui/EntityLink'

interface ControlPlanItem {
  cpi_id: number
  cp_id: number
  item_number: number
  operation_name: string | null
  characteristic: string
  char_type: string
  specification: string | null
  tolerance: string | null
  measurement_method: string | null
  sample_size: string | null
  sample_frequency: string | null
  control_method: string | null
  reaction_plan: string | null
  is_critical: boolean
  is_significant: boolean
  created_at: string
  measurement_summary?: {
    total: number
    ok_count: number
    nok_count: number
    avg_value: number | null
    last_measured_at: string | null
  }
}

interface ControlPlan {
  id: string
  plan_code: string
  plan_type: string
  title: string
  revision: number
  product_id: string | null
  die_id: string | null
  amfe_id: string | null
  status: string
  approved_by: string | null
  approved_at: string | null
  initial_series_count: number
  requires_supervisor_approval: boolean
  customer_approved?: boolean
  created_at: string
  is_active: boolean
  items: ControlPlanItem[]
  characteristics?: ControlPlanItem[]
  [key: string]: unknown
}

const statusConfig: Record<string, { label: string; bg: string; text: string }> = {
  borrador:    { label: 'Borrador',   bg: 'bg-gray-700',       text: 'text-gray-300' },
  en_revision: { label: 'En Revisió', bg: 'bg-yellow-900/60',  text: 'text-yellow-300' },
  en_revisión: { label: 'En Revisió', bg: 'bg-yellow-900/60',  text: 'text-yellow-300' },
  aprobado:    { label: 'Aprovat',    bg: 'bg-green-900/60',   text: 'text-green-300' },
  aprobada:    { label: 'Aprovat',    bg: 'bg-green-900/60',   text: 'text-green-300' },
  obsoleto:    { label: 'Obsolet',    bg: 'bg-red-900/60',     text: 'text-red-300' },
  obsoleta:    { label: 'Obsolet',    bg: 'bg-red-900/60',     text: 'text-red-300' },
}

const typeConfig: Record<string, { label: string; bg: string; text: string }> = {
  prototipo:  { label: 'Prototip',  bg: 'bg-purple-900/40', text: 'text-purple-300' },
  pre_serie:  { label: 'Pre-sèrie', bg: 'bg-blue-900/40',   text: 'text-blue-300' },
  produccion: { label: 'Producció', bg: 'bg-green-900/40',  text: 'text-green-300' },
}

const charTypeBadge: Record<string, string> = {
  visual:      'bg-purple-900/40 text-purple-300',
  dimensional: 'bg-blue-900/40 text-blue-300',
  funciónal:   'bg-green-900/40 text-green-300',
  funcional:   'bg-green-900/40 text-green-300',
}

export default function ControlPlanDetail() {
  const { t } = useTranslation()
  const { id } = useParams<{ id: string }>()
  const navigate = useNavigate()

  const [plan, setPlan] = useState<ControlPlan | null>(null)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)

  const loadPlan = useCallback(async () => {
    if (!id) return
    setLoading(true)
    setError(null)
    try {
      // Try the document_chain endpoint first (has items)
      const res = await api.get(`/control-plans/${id}`)
      setPlan(res.data)
    } catch {
      try {
        // Fallback to cascade endpoint (has characteristics)
        const res2 = await api.get(`/cascade/control-plans/${id}`)
        const data = res2.data
        // Normalize: characteristics → items
        if (data.characteristics && !data.items) {
          data.items = data.characteristics
        }
        setPlan(data)
      } catch (err2) {
        setError(getErrorMessage(err2))
      }
    } finally {
      setLoading(false)
    }
  }, [id])

  useEffect(() => { loadPlan() }, [loadPlan])

  if (loading) {
    return (
      <div className="flex items-center justify-center min-h-[300px]">
        <Loader2 className="w-8 h-8 animate-spin text-[#c8a96e]" />
      </div>
    )
  }

  if (error || !plan) {
    return (
      <div className="space-y-4">
        <button
          onClick={() => navigate(-1)}
          className="flex items-center gap-2 text-sm text-gray-500 dark:text-gray-400 hover:text-gray-200"
        >
          <ArrowLeft size={16} /> {t('controlPlanDetail.back')}
        </button>
        <div className="flex items-center gap-3 px-4 py-3 bg-red-900/30 border border-red-800 rounded-xl text-red-300 text-sm">
          <AlertTriangle size={16} />
          {error ?? t('controlPlanDetail.notFound')}
        </div>
      </div>
    )
  }

  const sc = statusConfig[plan.status] ?? statusConfig.borrador
  const tc = typeConfig[plan.plan_type]
  const allItems: ControlPlanItem[] = plan.items || plan.characteristics || []
  const criticalCount = allItems.filter(i => i.is_critical).length
  const significantCount = allItems.filter(i => i.is_significant).length

  return (
    <div className="space-y-6">
      {/* Header */}
      <PageHeader
        onBack={() => navigate(-1)}
        title={plan.plan_code}
        subtitle={<>{plan.title}</>}
        badges={
          <>
            <span className={clsx('px-2.5 py-0.5 rounded-full text-xs font-semibold', sc.bg, sc.text)}>{sc.label}</span>
            {tc && <span className={clsx('px-2 py-0.5 rounded text-xs font-medium', tc.bg, tc.text)}>{tc.label}</span>}
            <span className="text-sm text-gray-600 dark:text-gray-300">Rev {plan.revision ?? plan.revisión ?? 1}</span>
          </>
        }
        actions={
          <button
            onClick={() => navigate(`/quality/control-plans/${id}/edit`)}
            className="flex items-center gap-2 px-3 py-2 bg-gray-700 hover:bg-gray-600 text-gray-200 rounded-lg text-sm font-medium transition-colors"
          >
            <Pencil size={14} /> {t('controlPlanDetail.edit')}
          </button>
        }
      />

      {/* Info cards */}
      <div className="grid grid-cols-2 md:grid-cols-4 gap-4">
        <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-4">
          <p className="text-xs text-gray-600 dark:text-gray-300 mb-1">{t('controlPlanDetail.controlPoints')}</p>
          <p className="text-2xl font-bold text-gray-100">{allItems.length}</p>
        </div>
        <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-4">
          <p className="text-xs text-gray-600 dark:text-gray-300 mb-1">{t('controlPlanDetail.criticalFmea')}</p>
          <p className="text-2xl font-bold text-red-400">{criticalCount}</p>
        </div>
        <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-4">
          <p className="text-xs text-gray-600 dark:text-gray-300 mb-1">{t('controlPlanDetail.significant')}</p>
          <p className="text-2xl font-bold text-yellow-400">{significantCount}</p>
        </div>
        <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-4">
          <p className="text-xs text-gray-600 dark:text-gray-300 mb-1">{t('controlPlanDetail.initialSeries')}</p>
          <p className="text-2xl font-bold text-gray-100">{plan.initial_series_count ?? '-'}</p>
        </div>
      </div>

      {/* Links row */}
      <div className="flex flex-wrap gap-4 bg-gray-800/30 rounded-xl border border-gray-700/40 px-5 py-4">
        {/* Product */}
        <div className="flex items-center gap-2">
          <Package size={14} className="text-gray-600 dark:text-gray-300" />
          <span className="text-xs text-gray-600 dark:text-gray-300">{t('controlPlanDetail.product')}:</span>
          {plan.product_id ? (
            <EntityLink
              type="product"
              id={plan.product_id}
              label={(plan as Record<string, unknown>).product_code as string ?? plan.product_id}
              showIcon={false}
            />
          ) : (
            <span className="text-gray-600 text-xs">-</span>
          )}
        </div>

        {/* Die */}
        <div className="flex items-center gap-2">
          <Wrench size={14} className="text-gray-600 dark:text-gray-300" />
          <span className="text-xs text-gray-600 dark:text-gray-300">{t('controlPlanDetail.die')}:</span>
          {plan.die_id ? (
            <EntityLink
              type="die"
              id={plan.die_id}
              label={(plan as Record<string, unknown>).die_number as string ?? plan.die_id}
              showIcon={false}
            />
          ) : (
            <span className="text-gray-600 text-xs">-</span>
          )}
        </div>

        {/* AMFE */}
        <div className="flex items-center gap-2">
          <Shield size={14} className="text-gray-600 dark:text-gray-300" />
          <span className="text-xs text-gray-600 dark:text-gray-300">{t('controlPlanDetail.amfe')}:</span>
          {plan.amfe_id ? (
            <EntityLink
              type="amfe"
              id={plan.amfe_id}
              label={`AMFE-${plan.amfe_id.substring(0, 8)}`}
              showIcon={false}
            />
          ) : (
            <span className="text-gray-600 text-xs">-</span>
          )}
        </div>

        {/* Customer approved */}
        <div className="flex items-center gap-2">
          <span className="text-xs text-gray-600 dark:text-gray-300">{t('controlPlanDetail.customerApproved')}:</span>
          {plan.customer_approved
            ? <span className="text-green-400 text-xs font-medium">{t('common.yes')}</span>
            : <span className="text-gray-600 text-xs">{t('common.no')}</span>
          }
        </div>

        {/* Supervisor required */}
        <div className="flex items-center gap-2">
          <span className="text-xs text-gray-600 dark:text-gray-300">{t('controlPlanDetail.supervisorRequired')}:</span>
          <span className="text-gray-300 text-xs">
            {plan.requires_supervisor_approval ? t('common.yes') : t('common.no')}
          </span>
        </div>
      </div>

      {/* Items table */}
      <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 overflow-hidden">
        <div className="px-4 py-3 border-b border-gray-700/50 flex items-center justify-between">
          <h2 className="text-sm font-semibold text-gray-300">
            {t('controlPlanEditor.controlPoints', 'Punts de Control')}
          </h2>
          <span className="text-xs text-gray-600 dark:text-gray-300">{allItems.length} elements</span>
        </div>
        {allItems.length === 0 ? (
          <div className="flex flex-col items-center justify-center py-12 text-gray-600 dark:text-gray-300">
            <ClipboardList size={32} className="mb-2 opacity-40" />
            <p className="text-sm">{t('controlPlanEditor.noPoints', 'Sense punts de control')}</p>
          </div>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="bg-gray-900/30 text-gray-500 dark:text-gray-400 text-xs border-b border-gray-700/40">
                  <th className="py-2.5 px-3 text-left w-10">#</th>
                  <th className="py-2.5 px-3 text-left w-24">{t('controlPlanDetail.type')}</th>
                  <th className="py-2.5 px-3 text-left">{t('controlPlanDetail.characteristic')}</th>
                  <th className="py-2.5 px-3 text-left">{t('controlPlanDetail.specification')}</th>
                  <th className="py-2.5 px-3 text-left">{t('controlPlanDetail.tolerance')}</th>
                  <th className="py-2.5 px-3 text-left">{t('controlPlanDetail.measurementMethod')}</th>
                  <th className="py-2.5 px-3 text-left">{t('controlPlanDetail.frequency')}</th>
                  <th className="py-2.5 px-3 text-left">{t('controlPlanDetail.controlMethod')}</th>
                  <th className="py-2.5 px-3 text-left">{t('controlPlanDetail.reactionPlan')}</th>
                  <th className="py-2.5 px-3 text-center w-8 text-red-400" title={t('controlPlanDetail.critical')}>CC</th>
                  <th className="py-2.5 px-3 text-center w-8 text-yellow-400" title={t('controlPlanDetail.significant')}>CS</th>
                  {allItems.some(i => i.measurement_summary) && (
                    <th className="py-2.5 px-3 text-center">{t('controlPlanDetail.measurements')}</th>
                  )}
                </tr>
              </thead>
              <tbody>
                {allItems.map(item => {
                  const charBadge = charTypeBadge[item.char_type] ?? 'bg-gray-700 text-gray-300'
                  const hasMeasures = !!item.measurement_summary
                  return (
                    <tr key={item.cpi_id} className="border-t border-gray-700/30 hover:bg-gray-700/10">
                      <td className="py-2 px-3 text-gray-600 dark:text-gray-300 text-xs">{item.item_number}</td>
                      <td className="py-2 px-3">
                        <span className={clsx('px-1.5 py-0.5 rounded text-xs font-medium', charBadge)}>
                          {item.char_type}
                        </span>
                      </td>
                      <td className="py-2 px-3 text-gray-200 font-medium max-w-[180px]">
                        <span title={item.characteristic} className="block truncate">{item.characteristic}</span>
                        {item.operation_name && (
                          <span className="text-xs text-gray-600 dark:text-gray-300 block truncate">{item.operation_name}</span>
                        )}
                      </td>
                      <td className="py-2 px-3 text-gray-500 dark:text-gray-400 font-mono text-xs">{item.specification || '-'}</td>
                      <td className="py-2 px-3 text-gray-500 dark:text-gray-400 font-mono text-xs">{item.tolerance || '-'}</td>
                      <td className="py-2 px-3 text-gray-500 dark:text-gray-400 text-xs">{item.measurement_method || '-'}</td>
                      <td className="py-2 px-3 text-gray-500 dark:text-gray-400 text-xs">{item.sample_frequency || '-'}</td>
                      <td className="py-2 px-3 text-gray-500 dark:text-gray-400 text-xs">{item.control_method || '-'}</td>
                      <td className="py-2 px-3 text-gray-500 dark:text-gray-400 text-xs max-w-[160px]">
                        <span className="block truncate" title={item.reaction_plan ?? undefined}>
                          {item.reaction_plan || '-'}
                        </span>
                      </td>
                      <td className="py-2 px-3 text-center">
                        {item.is_critical && (
                          <span title={t('controlPlanDetail.criticalChar')}><Star size={13} className="text-red-400 fill-red-400 mx-auto" /></span>
                        )}
                      </td>
                      <td className="py-2 px-3 text-center">
                        {item.is_significant && (
                          <span title={t('controlPlanDetail.significantChar')}><Star size={13} className="text-yellow-400 fill-yellow-400 mx-auto" /></span>
                        )}
                      </td>
                      {hasMeasures && item.measurement_summary && (
                        <td className="py-2 px-3 text-center">
                          <div className="flex items-center justify-center gap-1 text-xs">
                            <span className="text-green-400">{item.measurement_summary.ok_count ?? 0}✓</span>
                            <span className="text-gray-600">/</span>
                            <span className="text-red-400">{item.measurement_summary.nok_count ?? 0}✗</span>
                          </div>
                        </td>
                      )}
                    </tr>
                  )
                })}
              </tbody>
            </table>
          </div>
        )}
      </div>
    </div>
  )
}
