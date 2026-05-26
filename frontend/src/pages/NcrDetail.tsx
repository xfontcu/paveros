/**
 * NcrDetail - PaverBD
 * Detalle NCR con pasos 8D (D1-D8), timeline, coste.
 * Dark theme, responsive.
 */
import { useParams, useNavigate } from 'react-router-dom'
import { ArrowLeft, AlertTriangle, Clock, DollarSign } from 'lucide-react'
import EntityLink from '../components/ui/EntityLink'
import { useNcr } from '../hooks/useApi'
import { useTranslation } from 'react-i18next'
import clsx from 'clsx'

const statusConfig: Record<string, { label: string; bg: string; text: string; i18nKey: string }> = {
  abierta:      { label: 'abierta',      bg: 'bg-red-900/60',     text: 'text-red-300', i18nKey: 'ncrDetail.statusOpen' },
  contencion:   { label: 'contencion',   bg: 'bg-orange-900/60',  text: 'text-orange-300', i18nKey: 'ncrDetail.statusContainment' },
  analisis:     { label: 'analisis',     bg: 'bg-yellow-900/60',  text: 'text-yellow-300', i18nKey: 'ncrDetail.statusAnalysis' },
  correccion:   { label: 'correccion',   bg: 'bg-blue-900/60',    text: 'text-blue-300', i18nKey: 'ncrDetail.statusCorrection' },
  verificación: { label: 'verificacion', bg: 'bg-indigo-900/60',  text: 'text-indigo-300', i18nKey: 'ncrDetail.statusVerification' },
  cerrada:      { label: 'cerrada',      bg: 'bg-green-900/60',   text: 'text-green-300', i18nKey: 'ncrDetail.statusClosed' },
  cancelada:    { label: 'cancelada',    bg: 'bg-gray-700',       text: 'text-gray-300', i18nKey: 'ncrDetail.statusCancelled' },
}

const severityConfig: Record<string, { label: string; bg: string; text: string; i18nKey: string }> = {
  critica: { label: 'critica', bg: 'bg-red-900/60',    text: 'text-red-300', i18nKey: 'ncrDetail.severityCritical' },
  mayor:   { label: 'mayor',   bg: 'bg-orange-900/60', text: 'text-orange-300', i18nKey: 'ncrDetail.severityMajor' },
  menor:   { label: 'menor',   bg: 'bg-yellow-900/60', text: 'text-yellow-300', i18nKey: 'ncrDetail.severityMinor' },
}

export default function NcrDetail() {
  const { t } = useTranslation()
  const { id } = useParams<{ id: string }>()
  const navigate = useNavigate()
  const { data: ncr, isLoading } = useNcr(id || '')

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

  if (!ncr) {
    return (
      <div className="text-center py-16">
        <AlertTriangle size={48} className="mx-auto mb-4 text-gray-600" />
        <p className="text-gray-500">{t('ncrDetail.notFound')}</p>
      </div>
    )
  }

  const d8Steps = [
    { key: 'd1_team', label: t('ncrDetail.d1Team'), desc: t('ncrDetail.d1Desc') },
    { key: 'd2_problem', label: t('ncrDetail.d2Problem'), desc: t('ncrDetail.d2Desc') },
    { key: 'd3_containment', label: t('ncrDetail.d3Contencion'), desc: t('ncrDetail.d3Desc') },
    { key: 'd4_root_cause', label: t('ncrDetail.d4CausaRaiz'), desc: t('ncrDetail.d4Desc') },
    { key: 'd5_corrective', label: t('ncrDetail.d5Corrective'), desc: t('ncrDetail.d5Desc') },
    { key: 'd6_verification', label: t('ncrDetail.d6Verificacion'), desc: t('ncrDetail.d6Desc') },
    { key: 'd7_preventive', label: t('ncrDetail.d7Preventive'), desc: t('ncrDetail.d7Desc') },
    { key: 'd8_closure', label: t('ncrDetail.d8Closure'), desc: t('ncrDetail.d8Desc') },
  ]

  const stCfg = statusConfig[ncr.status as string] || statusConfig.abierta
  const svCfg = severityConfig[ncr.severity_level as string] || severityConfig.menor

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex items-center gap-3">
        <button onClick={() => navigate('/quality/ncr')} className="p-2 hover:bg-gray-700/50 rounded-lg transition-colors">
          <ArrowLeft size={20} className="text-gray-400" />
        </button>
        <AlertTriangle className="text-[#c8a96e]" size={24} />
        <div>
          <h1 className="text-2xl font-bold text-gray-100 font-mono">{ncr.ncr_number as string}</h1>
          <p className="text-sm text-gray-500">{ncr.empresa as string}</p>
        </div>
        <div className="flex items-center gap-2 ml-auto">
          <span className={clsx('inline-flex px-2.5 py-1 rounded-full text-xs font-medium', svCfg.bg, svCfg.text)}>{t(svCfg.i18nKey)}</span>
          <span className={clsx('inline-flex px-2.5 py-1 rounded-full text-xs font-medium', stCfg.bg, stCfg.text)}>{t(stCfg.i18nKey)}</span>
        </div>
      </div>

      {/* Info cards */}
      <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
        <InfoCard label={t('ncrDetail.typeOrigin')} value={`${ncr.ncr_type} / ${ncr.ncr_source}`} />
        <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-4">
          <span className="text-xs text-gray-500">{t('ncrDetail.die')}</span>
          <div className="mt-1"><EntityLink type="die" id={ncr.die_id as string} label={ncr.die_number as string} fallback="-" className="text-blue-400 hover:text-blue-300" /></div>
        </div>
        <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-4">
          <span className="text-xs text-gray-500">{t('ncrDetail.product')}</span>
          <div className="mt-1"><EntityLink type="product" id={ncr.product_id as string} label={ncr.product_code as string} fallback="-" className="text-green-400 hover:text-green-300" /></div>
        </div>
        <InfoCard label={t('ncrDetail.responsible')} value={ncr.responsable as string || '-'} />
        <InfoCard label={t('ncrDetail.detected')} value={ncr.detected_date ? new Date(ncr.detected_date as string).toLocaleDateString('es-ES') : '-'} />
        <InfoCard label={t('ncrDetail.daysOpen')} value={`${ncr.dias_abierta} ${t('ncrDetail.days')}`} icon={<Clock size={14} className="text-gray-500" />} />
      </div>

      {/* Descripción */}
      <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-5">
        <h2 className="text-sm font-semibold text-gray-400 mb-2">{t('ncrDetail.description')}</h2>
        <p className="text-gray-200 text-sm whitespace-pre-wrap">{ncr.description as string}</p>
        {(ncr.affected_quantity != null || ncr.total_quantity != null) && (
          <div className="mt-3 flex items-center gap-4 text-xs text-gray-500">
            {ncr.affected_quantity != null && <span>{t('ncrDetail.affected')}: <strong className="text-gray-300">{ncr.affected_quantity as number}</strong></span>}
            {ncr.total_quantity != null && <span>{t('ncrDetail.totalBatch')}: <strong className="text-gray-300">{ncr.total_quantity as number}</strong></span>}
          </div>
        )}
      </div>

      {/* Costes */}
      {(ncr.scrap_cost_eur || ncr.rework_cost_eur || ncr.total_cost_eur) && (
        <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-5">
          <h2 className="text-sm font-semibold text-gray-400 mb-3 flex items-center gap-2">
            <DollarSign size={14} /> {t('ncrDetail.associatedCost')}
          </h2>
          <div className="grid grid-cols-3 gap-4 text-sm">
            <div>
              <p className="text-gray-500 text-xs">{t('ncrDetail.scrap')}</p>
              <p className="text-gray-200 font-semibold">{ncr.scrap_cost_eur ? `${(ncr.scrap_cost_eur as number).toFixed(2)} EUR` : '-'}</p>
            </div>
            <div>
              <p className="text-gray-500 text-xs">{t('ncrDetail.rework')}</p>
              <p className="text-gray-200 font-semibold">{ncr.rework_cost_eur ? `${(ncr.rework_cost_eur as number).toFixed(2)} EUR` : '-'}</p>
            </div>
            <div>
              <p className="text-gray-500 text-xs">{t('common.total')}</p>
              <p className="text-[#c8a96e] font-bold">{ncr.total_cost_eur ? `${(ncr.total_cost_eur as number).toFixed(2)} EUR` : '-'}</p>
            </div>
          </div>
        </div>
      )}

      {/* 8D Steps */}
      <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-5">
        <h2 className="text-lg font-semibold text-gray-200 mb-4">{t('ncrDetail.flow8D')}</h2>
        <div className="space-y-3">
          {d8Steps.map((step, idx) => {
            const value = ncr[step.key] as string | null
            const filled = !!value
            return (
              <div key={step.key} className={clsx(
                'p-4 rounded-lg border transition-colors',
                filled ? 'border-green-700/50 bg-green-900/10' : 'border-gray-700/30 bg-gray-900/30'
              )}>
                <div className="flex items-center gap-3 mb-1">
                  <div className={clsx(
                    'w-7 h-7 rounded-full flex items-center justify-center text-xs font-bold flex-shrink-0',
                    filled ? 'bg-green-600 text-white' : 'bg-gray-700 text-gray-400'
                  )}>
                    {idx + 1}
                  </div>
                  <div>
                    <h3 className="text-sm font-semibold text-gray-200">{step.label}</h3>
                    <p className="text-xs text-gray-500">{step.desc}</p>
                  </div>
                </div>
                {filled && (
                  <p className="mt-2 ml-10 text-sm text-gray-300 whitespace-pre-wrap">{value}</p>
                )}
              </div>
            )
          })}
        </div>
      </div>
    </div>
  )
}

function InfoCard({ label, value, icon }: { label: string; value: string; icon?: React.ReactNode }) {
  return (
    <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-4">
      <p className="text-xs text-gray-500 mb-1">{label}</p>
      <div className="flex items-center gap-1.5">
        {icon}
        <p className="text-sm font-semibold text-gray-200">{value}</p>
      </div>
    </div>
  )
}
