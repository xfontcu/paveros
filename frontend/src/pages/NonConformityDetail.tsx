/**
 * NonConformityDetail — Migration 105
 * NC detail + workflow: containment, escalation to 8D, close.
 * Dark theme.
 */
import { useState, useEffect, useCallback } from 'react'
import { useParams, useNavigate } from 'react-router-dom'
import {
  ShieldAlert, ArrowLeft, Clock, DollarSign,
  Shield, FileWarning, ChevronRight,
} from 'lucide-react'
import api, { getErrorMessage } from '../services/api'
import EntityLink from '../components/ui/EntityLink'
import { useTranslation } from 'react-i18next'

 
type R = Record<string, any>

const SEVERITY_COLORS: Record<string, string> = {
  menor: 'bg-yellow-500/20 text-yellow-300 border-yellow-500/30',
  mayor: 'bg-orange-500/20 text-orange-300 border-orange-500/30',
  critica: 'bg-red-500/20 text-red-300 border-red-500/30',
}

const STATUS_STEPS = ['abierta', 'contencion', 'analisis', 'acción_correctiva', 'verificación', 'cerrada']

function Badge({ text, className }: { text: string; className: string }) {
  return <span className={`px-2 py-0.5 rounded-full text-xs font-semibold border ${className}`}>{text}</span>
}

function InfoRow({ label, value }: { label: string; value: string | number | null | undefined }) {
  return (
    <div className="flex justify-between py-2 border-b border-gray-700/50">
      <span className="text-sm text-gray-500 dark:text-gray-400">{label}</span>
      <span className="text-sm text-gray-200 font-medium">{value ?? '-'}</span>
    </div>
  )
}

export default function NonConformityDetail() {
  const { t } = useTranslation()
  const { id } = useParams<{ id: string }>()
  const navigate = useNavigate()
  const [nc, setNc] = useState<R | null>(null)
  const [loading, setLoading] = useState(true)
  const [containmentText, setContainmentText] = useState('')
  const [saving, setSaving] = useState(false)

  const load = useCallback(() => {
    if (!id) return
    setLoading(true)
    api.get(`/quality-reactive/nc/${id}`)
      .then(r => setNc(r.data))
      .catch(() => setNc(null))
      .finally(() => setLoading(false))
  }, [id])

  useEffect(() => { load() }, [load])

  const handleContainment = async () => {
    if (!containmentText.trim() || !id) return
    setSaving(true)
    try {
      await api.post(`/quality-reactive/nc/${id}/containment`, {
        containment_action: containmentText,
      })
      setContainmentText('')
      load()
    } catch (err) {
      alert(getErrorMessage(err))
    } finally {
      setSaving(false)
    }
  }

  const handleEscalate8D = async () => {
    if (!id) return
    setSaving(true)
    try {
      const r = await api.post(`/quality-reactive/nc/${id}/escalate-8d`)
      load()
      if (r.data?.id) {
        navigate(`/quality/reactive/8d/${r.data.id}`)
      }
    } catch (err) {
      alert(getErrorMessage(err))
    } finally {
      setSaving(false)
    }
  }

  const handleClose = async () => {
    if (!id) return
    setSaving(true)
    try {
      await api.post(`/quality-reactive/nc/${id}/close`)
      load()
    } catch (err) {
      alert(getErrorMessage(err))
    } finally {
      setSaving(false)
    }
  }

  if (loading) {
    return (
      <div className="flex items-center justify-center h-64">
        <div className="animate-spin h-8 w-8 border-2 border-[#c8a96e] border-t-transparent rounded-full" />
      </div>
    )
  }

  if (!nc) {
    return (
      <div className="text-center py-16">
        <ShieldAlert size={48} className="mx-auto text-gray-600 mb-4" />
        <p className="text-gray-500 dark:text-gray-400">{t('nonConformity.notFound', 'No conformidad no encontrada')}</p>
        <button onClick={() => navigate(-1)} className="mt-4 text-sm text-[#c8a96e] hover:underline">{t('nonConformity.back', 'Volver')}</button>
      </div>
    )
  }

  const currentStepIdx = STATUS_STEPS.indexOf(nc.status)

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex items-center gap-3">
        <button onClick={() => navigate(-1)} className="text-gray-500 dark:text-gray-400 hover:text-gray-200">
          <ArrowLeft size={20} />
        </button>
        <ShieldAlert className="text-[#c8a96e]" size={24} />
        <div>
          <h1 className="text-xl font-bold text-gray-100 flex items-center gap-2">
            {nc.nc_code}
            <Badge text={nc.severity} className={SEVERITY_COLORS[nc.severity] || ''} />
          </h1>
          <p className="text-sm text-gray-500 dark:text-gray-400">{nc.title}</p>
        </div>
      </div>

      {/* Status Progress */}
      <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-4">
        <div className="flex items-center gap-1">
          {STATUS_STEPS.map((step, i) => (
            <div key={step} className="flex items-center flex-1">
              <div className={`flex items-center gap-1 px-2 py-1 rounded text-xs font-medium ${
                i <= currentStepIdx
                  ? 'bg-[#c8a96e]/20 text-[#c8a96e] border border-[#c8a96e]/30'
                  : 'bg-gray-700/30 text-gray-600 dark:text-gray-300 border border-gray-700/30'
              }`}>
                {step.replace('_', ' ')}
              </div>
              {i < STATUS_STEPS.length - 1 && <ChevronRight size={14} className="text-gray-600 mx-0.5 flex-shrink-0" />}
            </div>
          ))}
        </div>
      </div>

      <div className="grid grid-cols-1 lg:grid-cols-3 gap-6">
        {/* Left: Info */}
        <div className="lg:col-span-2 space-y-6">
          {/* Description */}
          <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-5">
            <h2 className="text-lg font-semibold text-gray-200 mb-3">{t('nonConformity.description', 'Descripción')}</h2>
            <p className="text-sm text-gray-300 whitespace-pre-wrap">{nc.description || t('nonConformity.noDescription', 'Sin Descripción')}</p>
          </div>

          {/* Context */}
          <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-5">
            <h2 className="text-lg font-semibold text-gray-200 mb-3">{t('nonConformity.context', 'Contexto')}</h2>
            <div className="grid grid-cols-2 gap-x-6">
              <InfoRow label={t('nonConformityDetail.sourceType')} value={nc.source_type} />
              <InfoRow label={t('nonConformityDetail.defectType')} value={nc.defect_type} />
              <div className="py-1"><span className="text-sm text-gray-500 dark:text-gray-400">{t('nonConformityDetail.of')}</span><div><EntityLink type="manufacturing-order" id={nc.source_of_id as string} label={nc.source_of_number as string || (nc.source_of_id ? String(nc.source_of_id).slice(0, 8) + '...' : null)} className="text-purple-400 hover:text-purple-300" /></div></div>
              <InfoRow label={t('nonConformityDetail.stroke')} value={nc.stroke_number} />
              <div className="py-1"><span className="text-sm text-gray-500 dark:text-gray-400">{t('nonConformityDetail.die')}</span><div><EntityLink type="die" id={nc.die_id as string} label={nc.die_number as string || (nc.die_id ? String(nc.die_id).slice(0, 8) + '...' : null)} className="text-blue-400 hover:text-blue-300" /></div></div>
              <div className="py-1"><span className="text-sm text-gray-500 dark:text-gray-400">{t('nonConformityDetail.product')}</span><div><EntityLink type="product" id={nc.product_id as string} label={nc.product_name as string || (nc.product_id ? String(nc.product_id).slice(0, 8) + '...' : null)} className="text-green-400 hover:text-green-300" /></div></div>
            </div>
          </div>

          {/* Quantities */}
          <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-5">
            <h2 className="text-lg font-semibold text-gray-200 mb-3">{t('nonConformityDetail.quantities')}</h2>
            <div className="grid grid-cols-2 gap-x-6">
              <InfoRow label={t('nonConformityDetail.quantityAffected')} value={nc.quantity_affected} />
              <InfoRow label={t('nonConformityDetail.quantityQuarantined')} value={nc.quantity_quarantined} />
              <InfoRow label={t('nonConformityDetail.quantityScrapped')} value={nc.quantity_scrapped} />
              <InfoRow label={t('nonConformityDetail.quantityReworked')} value={nc.quantity_reworked} />
            </div>
          </div>

          {/* Containment */}
          <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-5">
            <h2 className="text-lg font-semibold text-gray-200 mb-3 flex items-center gap-2">
              <Shield size={18} className="text-orange-400" />
              {t('nonConformity.containmentAction', 'Acción de Contencion')}
            </h2>
            {nc.containment_action ? (
              <div className="p-3 bg-orange-500/10 rounded-lg border border-orange-500/20">
                <p className="text-sm text-gray-200">{nc.containment_action}</p>
                <p className="text-xs text-gray-600 dark:text-gray-300 mt-1">
                  {nc.containment_at ? new Date(nc.containment_at).toLocaleString() : ''}
                </p>
              </div>
            ) : nc.status === 'abierta' ? (
              <div className="space-y-3">
                <textarea
                  value={containmentText}
                  onChange={e => setContainmentText(e.target.value)}
                  placeholder={t('nonConformityDetail.containmentPlaceholder')}
                  className="w-full bg-gray-900/50 border border-gray-700 rounded-lg p-3 text-sm text-gray-200 placeholder-gray-500 focus:border-[#c8a96e] focus:outline-none"
                  rows={3}
                />
                <button
                  onClick={handleContainment}
                  disabled={saving || !containmentText.trim()}
                  className="px-4 py-2 bg-orange-600 hover:bg-orange-500 disabled:bg-gray-700 text-white rounded-lg text-sm font-medium transition-colors"
                >
                  {saving ? t('common.saving') : t('nonConformityDetail.registerContainment')}
                </button>
              </div>
            ) : (
              <p className="text-sm text-gray-600 dark:text-gray-300">{t('nonConformityDetail.noContainmentAction')}</p>
            )}
          </div>
        </div>

        {/* Right: Costs + Actions */}
        <div className="space-y-6">
          {/* Costs */}
          <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-5">
            <h2 className="text-lg font-semibold text-gray-200 mb-3 flex items-center gap-2">
              <DollarSign size={18} className="text-red-400" />
              {t('nonConformityDetail.qualityCost')}
            </h2>
            <InfoRow label={t('nonConformityDetail.costScrap')} value={nc.cost_scrap_eur ? `${nc.cost_scrap_eur} EUR` : null} />
            <InfoRow label={t('nonConformityDetail.costRework')} value={nc.cost_rework_eur ? `${nc.cost_rework_eur} EUR` : null} />
            <InfoRow label={t('nonConformityDetail.costSorting')} value={nc.cost_sorting_eur ? `${nc.cost_sorting_eur} EUR` : null} />
            <div className="flex justify-between py-2 mt-1 border-t border-[#c8a96e]/30">
              <span className="text-sm font-semibold text-[#c8a96e]">{t('nonConformityDetail.total')}</span>
              <span className="text-sm font-bold text-[#c8a96e]">{nc.cost_total_eur ?? 0} EUR</span>
            </div>
          </div>

          {/* Time */}
          <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-5">
            <h2 className="text-lg font-semibold text-gray-200 mb-3 flex items-center gap-2">
              <Clock size={18} className="text-blue-400" />
              {t('nonConformityDetail.dates')}
            </h2>
            <InfoRow label={t('nonConformityDetail.createdDate')} value={nc.created_at ? new Date(nc.created_at).toLocaleString() : null} />
            <InfoRow label={t('nonConformityDetail.closedDate')} value={nc.closed_at ? new Date(nc.closed_at).toLocaleString() : null} />
          </div>

          {/* Actions */}
          <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-5 space-y-3">
            <h2 className="text-lg font-semibold text-gray-200 mb-2">{t('nonConformityDetail.actions')}</h2>

            {!nc.eight_d_id && nc.status !== 'cerrada' && (
              <button
                onClick={handleEscalate8D}
                disabled={saving}
                className="w-full flex items-center gap-2 justify-center px-4 py-2.5 bg-blue-600 hover:bg-blue-500 disabled:bg-gray-700 text-white rounded-lg text-sm font-medium transition-colors"
              >
                <FileWarning size={16} />
                {t('nonConformityDetail.escalateTo8D')}
              </button>
            )}

            {nc.eight_d_id && (
              <button
                onClick={() => navigate(`/quality/reactive/8d/${nc.eight_d_id}`)}
                className="w-full flex items-center gap-2 justify-center px-4 py-2.5 bg-gray-700 hover:bg-gray-600 text-gray-200 rounded-lg text-sm font-medium transition-colors"
              >
                <FileWarning size={16} />
                {t('nonConformityDetail.view8DReport')}
              </button>
            )}

            {nc.status !== 'cerrada' && (
              <button
                onClick={handleClose}
                disabled={saving}
                className="w-full flex items-center gap-2 justify-center px-4 py-2.5 bg-green-600 hover:bg-green-500 disabled:bg-gray-700 text-white rounded-lg text-sm font-medium transition-colors"
              >
                {t('nonConformityDetail.closeNc')}
              </button>
            )}
          </div>
        </div>
      </div>
    </div>
  )
}
