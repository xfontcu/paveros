/**
 * DieCostDetail - PaverBD (Migracion 014)
 * Coste total desglosado de un troquel (Motor Hermes).
 * Barra visual, comparar con presupuesto, margen real.
 * Dark theme #c8a96e. Responsive. Espanol.
 */
import { useState, useEffect } from 'react'
import { useTranslation } from 'react-i18next'
import { useParams, useNavigate } from 'react-router-dom'
import { ArrowLeft, Wrench, DollarSign, Clock, TrendingUp, AlertTriangle } from 'lucide-react'
import api from '../services/api'
import EntityLink from '../components/ui/EntityLink'
import clsx from 'clsx'

interface DieCost {
  die_id: string
  die_number: string
  company_id: number
  horas_diseno: number
  horas_mecanizado: number
  horas_total: number
  coste_fases_estimado: number
  coste_subcontratacion: number
  coste_material: number
  precio_oferta_original: number | null
  tasa_hora_eur: number
  coste_horas_real: number
  coste_total_real: number
  margen_real_eur: number | null
  margen_real_pct: number | null
}

function fmtEur(v: number | undefined | null): string {
  if (v == null) return '-'
  return new Intl.NumberFormat('es-ES', { style: 'currency', currency: 'EUR', maximumFractionDigits: 2 }).format(v)
}

function BreakdownBar({ items }: { items: { label: string; value: number; color: string }[] }) {
  const { t } = useTranslation()
  const total = items.reduce((s, i) => s + Math.max(i.value, 0), 0)
  if (total <= 0) return <p className="text-sm text-gray-600 dark:text-gray-300">{t('dieCostDetail.noCostData')}</p>
  return (
    <div className="space-y-2">
      <div className="flex h-8 rounded-lg overflow-hidden">
        {items.filter(i => i.value > 0).map(item => (
          <div
            key={item.label}
            className={clsx('flex items-center justify-center text-xs font-bold text-white', item.color)}
            style={{ width: `${(item.value / total) * 100}%`, minWidth: '30px' }}
            title={`${item.label}: ${fmtEur(item.value)}`}
          >
            {((item.value / total) * 100).toFixed(0)}%
          </div>
        ))}
      </div>
      <div className="flex flex-wrap gap-4">
        {items.filter(i => i.value > 0).map(item => (
          <div key={item.label} className="flex items-center gap-2">
            <div className={clsx('w-3 h-3 rounded-sm', item.color)} />
            <span className="text-xs text-gray-500 dark:text-gray-400">{item.label}: <span className="text-gray-200 font-medium">{fmtEur(item.value)}</span></span>
          </div>
        ))}
      </div>
    </div>
  )
}

export default function DieCostDetail() {
  const { t } = useTranslation()
  const { id } = useParams<{ id: string }>()
  const navigate = useNavigate()
  const [data, setData] = useState<DieCost | null>(null)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')

  useEffect(() => {
    if (!id) return
    setLoading(true)
    setError('')
    api.get(`/costing/die-cost/${id}`)
      .then(res => setData(res.data))
      .catch(err => setError(err.response?.data?.detail ?? t('common.loadError')))
      .finally(() => setLoading(false))
  }, [id, t])

  if (loading) {
    return (
      <div className="flex items-center justify-center py-20">
        <div className="animate-spin h-8 w-8 border-4 border-[#c8a96e] border-t-transparent rounded-full" />
      </div>
    )
  }

  if (error || !data) {
    return (
      <div className="space-y-4">
        <button onClick={() => navigate('/costing')} className="flex items-center gap-2 text-gray-500 dark:text-gray-400 hover:text-gray-200">
          <ArrowLeft size={18} /> {t('dieCostDetail.backToHermes')}
        </button>
        <div className="bg-red-900/20 border border-red-700/50 rounded-xl p-6 text-center">
          <AlertTriangle size={32} className="text-red-400 mx-auto mb-3" />
          <p className="text-red-300">{error || t('dieCostDetail.notFound')}</p>
        </div>
      </div>
    )
  }

  const breakdownItems = [
    { label: t('dieCostDetail.laborHours'), value: data.coste_horas_real, color: 'bg-blue-500' },
    { label: t('dieCostDetail.material'), value: data.coste_material, color: 'bg-emerald-500' },
    { label: t('dieCostDetail.outsourcing'), value: data.coste_subcontratacion, color: 'bg-orange-500' },
  ]

  const margenPositive = (data.margen_real_pct ?? 0) >= 0

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex items-center gap-3 flex-wrap">
        <button onClick={() => navigate('/costing')} className="p-2 rounded-lg bg-gray-800 hover:bg-gray-700 text-gray-500 dark:text-gray-400 hover:text-gray-200 transition-colors">
          <ArrowLeft size={18} />
        </button>
        <Wrench className="text-[#c8a96e]" size={24} />
        <div>
          <h1 className="text-2xl font-bold text-gray-100">{t('dieCostDetail.dieCost')} <EntityLink type="die" id={data.die_id} label={data.die_number} className="text-[#c8a96e] hover:text-[#d4b97a] underline decoration-dotted" /></h1>
          <p className="text-xs text-gray-600 dark:text-gray-300">{t('dieCostDetail.fullBreakdownHermes')}</p>
        </div>
      </div>

      {/* Coste total central */}
      <div className="bg-gradient-to-br from-gray-800/80 to-gray-900/80 rounded-2xl border border-gray-700/50 p-8 text-center">
        <p className="text-sm text-gray-500 dark:text-gray-400 mb-2">{t('dieCostDetail.totalRealCost')}</p>
        <p className="text-5xl font-black text-[#c8a96e]">{fmtEur(data.coste_total_real)}</p>
        {data.precio_oferta_original && (
          <div className="mt-4 flex items-center justify-center gap-6">
            <div>
              <p className="text-xs text-gray-600 dark:text-gray-300">{t('dieCostDetail.quotePrice')}</p>
              <p className="text-lg font-semibold text-gray-300">{fmtEur(data.precio_oferta_original)}</p>
            </div>
            <div className={clsx('px-4 py-2 rounded-xl', margenPositive ? 'bg-green-900/30 border border-green-700/50' : 'bg-red-900/30 border border-red-700/50')}>
              <p className="text-xs text-gray-600 dark:text-gray-300">{t('dieCostDetail.realMargin')}</p>
              <p className={clsx('text-xl font-bold', margenPositive ? 'text-green-400' : 'text-red-400')}>
                {data.margen_real_pct?.toFixed(1)}%
              </p>
              <p className={clsx('text-xs font-medium', margenPositive ? 'text-green-400' : 'text-red-400')}>
                {fmtEur(data.margen_real_eur)}
              </p>
            </div>
          </div>
        )}
      </div>

      {/* Barra de desglose */}
      <div className="bg-gray-800/50 rounded-2xl border border-gray-700/50 p-6">
        <h2 className="text-base font-semibold text-gray-300 mb-4">{t('dieCostDetail.costBreakdown')}</h2>
        <BreakdownBar items={breakdownItems} />
      </div>

      {/* KPIs detallados */}
      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        <div className="bg-gray-800/50 rounded-2xl border border-gray-700/50 p-5">
          <div className="flex items-center gap-2 text-blue-400 mb-2">
            <Clock size={18} /> <span className="text-sm font-semibold">{t('dieCostDetail.totalHours')}</span>
          </div>
          <p className="text-2xl font-bold text-gray-100">{data.horas_total.toFixed(1)}h</p>
          <p className="text-xs text-gray-600 dark:text-gray-300 mt-1">
            {t('dieCostDetail.design')}: {data.horas_diseno.toFixed(1)}h | {t('dieCostDetail.machining')}: {data.horas_mecanizado.toFixed(1)}h
          </p>
        </div>

        <div className="bg-gray-800/50 rounded-2xl border border-gray-700/50 p-5">
          <div className="flex items-center gap-2 text-[#c8a96e] mb-2">
            <DollarSign size={18} /> <span className="text-sm font-semibold">{t('dieCostDetail.hourlyRate')}</span>
          </div>
          <p className="text-2xl font-bold text-gray-100">{fmtEur(data.tasa_hora_eur)}</p>
          <p className="text-xs text-gray-600 dark:text-gray-300 mt-1">{t('dieCostDetail.hermesCalculated')}</p>
        </div>

        <div className="bg-gray-800/50 rounded-2xl border border-gray-700/50 p-5">
          <div className="flex items-center gap-2 text-emerald-400 mb-2">
            <DollarSign size={18} /> <span className="text-sm font-semibold">{t('dieCostDetail.phasesCostEst')}</span>
          </div>
          <p className="text-2xl font-bold text-gray-100">{fmtEur(data.coste_fases_estimado)}</p>
          <p className="text-xs text-gray-600 dark:text-gray-300 mt-1">{t('dieCostDetail.estimatedInQuotes')}</p>
        </div>

        <div className="bg-gray-800/50 rounded-2xl border border-gray-700/50 p-5">
          <div className="flex items-center gap-2 text-orange-400 mb-2">
            <TrendingUp size={18} /> <span className="text-sm font-semibold">{t('dieCostDetail.laborCost')}</span>
          </div>
          <p className="text-2xl font-bold text-gray-100">{fmtEur(data.coste_horas_real)}</p>
          <p className="text-xs text-gray-600 dark:text-gray-300 mt-1">{data.horas_total.toFixed(1)}h x {fmtEur(data.tasa_hora_eur)}</p>
        </div>
      </div>
    </div>
  )
}
