/**
 * QualityDashboard - PaverBD
 * Resumen: NCRs abiertas, AMFEs con RPN alto, certificados pendientes.
 * Dark theme, responsive.
 */
import { useMemo } from 'react'
import { useTranslation } from 'react-i18next'
import { useNavigate } from 'react-router-dom'
import { normalizeApiList } from '../utils/normalizeApiList'
import {
  ShieldAlert, FileWarning, Award, AlertTriangle,
  ArrowRight, BarChart3,
} from 'lucide-react'
import { useNcrs, useAmfes, useQualityCertificates } from '../hooks/useApi'
import clsx from 'clsx'

export default function QualityDashboard() {
  const { t } = useTranslation()
  const navigate = useNavigate()

  const { data: ncrs = [], isLoading: loadNcr } = useNcrs({ page_size: 100 })
  const { data: amfes = [], isLoading: loadAmfe } = useAmfes({ page_size: 100 })
  const { data: certs = [], isLoading: loadCert } = useQualityCertificates({ page_size: 100 })

  const ncrList = normalizeApiList(ncrs)
  const amfeList = normalizeApiList(amfes)
  const certList = normalizeApiList(certs)

  const stats = useMemo(() => ({
    ncrAbiertas: ncrList.filter((n: Record<string, unknown>) => n.status !== 'cerrada' && n.status !== 'cancelada').length,
    ncrCriticas: ncrList.filter((n: Record<string, unknown>) => n.severity_level === 'critica' && n.status !== 'cerrada').length,
    amfeAltoRpn: amfeList.filter((a: Record<string, unknown>) => (a.max_rpn as number) >= 200).length,
    certPendientes: certList.filter((c: Record<string, unknown>) => c.result === 'pendiente').length,
  }), [ncrList, amfeList, certList])

  const isLoading = loadNcr || loadAmfe || loadCert

  const topNcrs = ncrList
    .filter((n: Record<string, unknown>) => n.status !== 'cerrada' && n.status !== 'cancelada')
    .slice(0, 5)

  const topAmfes = amfeList
    .filter((a: Record<string, unknown>) => (a.max_rpn as number) >= 100)
    .slice(0, 5)

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex items-center gap-3">
        <ShieldAlert className="text-[#c8a96e]" size={28} />
        <h1 className="text-2xl font-bold text-gray-100">{t('qualityDashboard.title')}</h1>
      </div>

      {/* Stats */}
      <div className="grid grid-cols-2 lg:grid-cols-4 gap-4">
        <StatCard icon={AlertTriangle} label={t('qualityDashboard.openNcrs')} value={stats.ncrAbiertas} color="orange" loading={isLoading} />
        <StatCard icon={ShieldAlert} label={t('qualityDashboard.criticalNcrs')} value={stats.ncrCriticas} color="red" loading={isLoading} />
        <StatCard icon={FileWarning} label={t('qualityDashboard.highRpn')} value={stats.amfeAltoRpn} color="yellow" loading={isLoading} />
        <StatCard icon={Award} label={t('qualityDashboard.pendingCerts')} value={stats.certPendientes} color="blue" loading={isLoading} />
      </div>

      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
        {/* NCRs abiertas */}
        <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-5">
          <div className="flex items-center justify-between mb-4">
            <h2 className="text-lg font-semibold text-gray-200 flex items-center gap-2">
              <AlertTriangle size={18} className="text-orange-400" />
              {t('qualityDashboard.openNonConformities')}
            </h2>
            <button onClick={() => navigate('/quality/ncr')} className="text-xs text-[#c8a96e] hover:underline flex items-center gap-1">
              {t('qualityDashboard.viewAll')} <ArrowRight size={12} />
            </button>
          </div>
          {isLoading ? <LoadingSpinner /> : topNcrs.length === 0 ? (
            <p className="text-sm text-gray-600 dark:text-gray-300 text-center py-6">{t('qualityDashboard.noOpenNcrs')}</p>
          ) : (
            <div className="space-y-2">
              {topNcrs.map((n: Record<string, unknown>) => (
                <div
                  key={n.id as string}
                  onClick={() => navigate(`/quality/ncr/${n.id}`)}
                  className="flex items-center justify-between p-3 bg-gray-900/50 rounded-lg cursor-pointer hover:bg-gray-700/30 transition-colors"
                >
                  <div className="min-w-0 flex-1">
                    <div className="flex items-center gap-2">
                      <span className="font-mono text-sm font-semibold text-gray-200">{n.ncr_number as string}</span>
                      <SeverityBadge severity={n.severity_level as string} t={t} />
                    </div>
                    <p className="text-xs text-gray-600 dark:text-gray-300 truncate mt-0.5">{n.description as string}</p>
                  </div>
                  <span className="text-xs text-gray-600 dark:text-gray-300 ml-2 flex-shrink-0">{n.dias_abierta as number}d</span>
                </div>
              ))}
            </div>
          )}
        </div>

        {/* AMFEs con RPN alto */}
        <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-5">
          <div className="flex items-center justify-between mb-4">
            <h2 className="text-lg font-semibold text-gray-200 flex items-center gap-2">
              <BarChart3 size={18} className="text-yellow-400" />
              {t('qualityDashboard.highRpnAmfe')}
            </h2>
            <button onClick={() => navigate('/quality/amfe')} className="text-xs text-[#c8a96e] hover:underline flex items-center gap-1">
              {t('qualityDashboard.viewAll')} <ArrowRight size={12} />
            </button>
          </div>
          {isLoading ? <LoadingSpinner /> : topAmfes.length === 0 ? (
            <p className="text-sm text-gray-600 dark:text-gray-300 text-center py-6">{t('qualityDashboard.noHighRpn')}</p>
          ) : (
            <div className="space-y-2">
              {topAmfes.map((a: Record<string, unknown>) => (
                <div
                  key={a.id as string}
                  className="flex items-center justify-between p-3 bg-gray-900/50 rounded-lg"
                >
                  <div className="min-w-0 flex-1">
                    <span className="font-mono text-sm font-semibold text-gray-200">{a.amfe_code as string}</span>
                    <p className="text-xs text-gray-600 dark:text-gray-300 truncate">{a.title as string}</p>
                  </div>
                  <RpnBadge rpn={a.max_rpn as number} />
                </div>
              ))}
            </div>
          )}
        </div>
      </div>
    </div>
  )
}

// ---- Sub-components ----
function StatCard({ icon: Icon, label, value, color, loading }: {
  icon: typeof ShieldAlert; label: string; value: number; color: string; loading: boolean
}) {
  const colorMap: Record<string, string> = {
    red: 'bg-red-900/30 text-red-400',
    orange: 'bg-orange-900/30 text-orange-400',
    yellow: 'bg-yellow-900/30 text-yellow-400',
    blue: 'bg-blue-900/30 text-blue-400',
  }
  return (
    <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-4 flex items-center gap-4">
      <div className={clsx('p-2.5 rounded-lg', colorMap[color])}>
        <Icon size={20} />
      </div>
      <div>
        <p className="text-2xl font-bold text-gray-100">{loading ? '-' : value}</p>
        <p className="text-xs text-gray-600 dark:text-gray-300">{label}</p>
      </div>
    </div>
  )
}

function SeverityBadge({ severity, t }: { severity: string; t: (key: string) => string }) {
  const cfg: Record<string, { label: string; cls: string }> = {
    critica: { label: t('qualityDashboard.severityCritical'), cls: 'bg-red-100 dark:bg-red-900/40 text-danger-light dark:text-danger-dark border border-red-200 dark:border-red-700' },
    mayor: { label: t('qualityDashboard.severityMajor'), cls: 'bg-amber-100 dark:bg-amber-900/40 text-warning-light dark:text-warning-dark border border-amber-200 dark:border-amber-700' },
    menor: { label: t('qualityDashboard.severityMinor'), cls: 'bg-blue-100 dark:bg-blue-900/40 text-info-light dark:text-info-dark border border-blue-200 dark:border-blue-700' },
  }
  const c = cfg[severity] || cfg.menor
  return <span className={clsx('inline-flex px-2.5 py-1 rounded-full text-[11px] font-semibold', c.cls)}>{c.label}</span>
}

function RpnBadge({ rpn }: { rpn: number }) {
  const cls = rpn >= 200 ? 'text-red-400' : rpn >= 100 ? 'text-orange-400' : rpn >= 50 ? 'text-yellow-400' : 'text-green-400'
  return <span className={clsx('text-sm font-bold', cls)}>RPN {rpn}</span>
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
