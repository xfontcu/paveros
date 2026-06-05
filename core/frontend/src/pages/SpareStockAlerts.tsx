/**
 * SpareStockAlerts — Migration 112
 * Dedicated alert panel for spare parts stock management.
 * Grouped by severity: critical (red), warning (yellow), info (blue).
 */
import { useState, useEffect, useCallback } from 'react'
import { useNavigate } from 'react-router-dom'
import { useTranslation } from 'react-i18next'
import { AlertTriangle, ArrowLeft, RefreshCw, Package, TrendingDown, Wrench, ShieldAlert } from 'lucide-react'
import api, { getErrorMessage } from '../services/api'

 
type R = Record<string, any>

const SEVERITY_CONFIG: Record<string, { bg: string; border: string; icon: string; key: string }> = {
  critical: { bg: 'bg-red-500/5', border: 'border-red-500/40', icon: 'text-red-400', key: 'spareStockAlerts.severityCritical' },
  warning: { bg: 'bg-yellow-500/5', border: 'border-yellow-500/40', icon: 'text-yellow-400', key: 'spareStockAlerts.severityWarning' },
  info: { bg: 'bg-blue-500/5', border: 'border-blue-500/40', icon: 'text-blue-400', key: 'spareStockAlerts.severityInfo' },
}

const ALERT_TYPE_CONFIG: Record<string, { icon: typeof AlertTriangle; labelKey: string; actionKey: string }> = {
  below_minimum: { icon: TrendingDown, labelKey: 'spareStockAlerts.belowMinimum', actionKey: 'spareStockAlerts.generatePurchase' },
  near_end_of_life: { icon: AlertTriangle, labelKey: 'spareStockAlerts.endOfLife', actionKey: 'spareStockAlerts.planReplacement' },
  sharpening_needed: { icon: Wrench, labelKey: 'spareStockAlerts.sharpeningNeeded', actionKey: 'spareStockAlerts.createOtSharpening' },
  no_backup: { icon: ShieldAlert, labelKey: 'spareStockAlerts.noBackup', actionKey: 'spareStockAlerts.requestManufacturing' },
}

export default function SpareStockAlerts() {
  const navigate = useNavigate()
  const { t } = useTranslation()
  const [alerts, setAlerts] = useState<R[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')
  const [successMsg, setSuccessMsg] = useState('')
  const [filterSeverity, setFilterSeverity] = useState('')
  const [filterType, setFilterType] = useState('')

  const loadAlerts = useCallback(() => {
    setLoading(true)
    api.get('/spare-parts/alerts', {
      params: {
        ...(filterSeverity ? { severity: filterSeverity } : {}),
        ...(filterType ? { alert_type: filterType } : {}),
      },
    })
      .then(res => setAlerts(res.data))
      .catch(err => setError(getErrorMessage(err)))
      .finally(() => setLoading(false))
  }, [filterSeverity, filterType])

  useEffect(() => { loadAlerts() }, [loadAlerts])

  const grouped: Record<string, R[]> = { critical: [], warning: [], info: [] }
  alerts.forEach((a: R) => {
    const sev = a.severity || 'info'
    if (!grouped[sev]) grouped[sev] = []
    grouped[sev].push(a)
  })

  return (
    <div className="min-h-screen bg-gray-950 text-white p-6 space-y-6">
      {/* Header */}
      <div className="flex items-center gap-4">
        <button onClick={() => navigate('/spare-parts')} className="p-2 rounded-lg bg-gray-800 hover:bg-gray-700">
          <ArrowLeft size={18} />
        </button>
        <div className="flex-1">
          <h1 className="text-2xl font-bold flex items-center gap-2">
            <AlertTriangle className="text-yellow-400" />
            {t('spareParts.alertsTitle')}
          </h1>
          <p className="text-sm text-gray-500 dark:text-gray-400 mt-1">
            {alerts.length} {t('spareParts.alertsTotal')} | {grouped.critical.length} {t('spareStockAlerts.criticals')}
          </p>
        </div>
        <div className="flex items-center gap-2">
          <select value={filterSeverity} onChange={e => setFilterSeverity(e.target.value)} className="px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-white">
            <option value="">{t('spareStockAlerts.allSeverities')}</option>
            <option value="critical">{t('spareStockAlerts.criticals')}</option>
            <option value="warning">{t('spareStockAlerts.warnings')}</option>
          </select>
          <select value={filterType} onChange={e => setFilterType(e.target.value)} className="px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-white">
            <option value="">{t('spareStockAlerts.allTypes')}</option>
            <option value="below_minimum">{t('spareStockAlerts.belowMinimum')}</option>
            <option value="near_end_of_life">{t('spareStockAlerts.endOfLife')}</option>
            <option value="sharpening_needed">{t('spareStockAlerts.sharpeningNeeded')}</option>
            <option value="no_backup">{t('spareStockAlerts.noBackup')}</option>
          </select>
          <button onClick={loadAlerts} className="p-2 rounded-lg bg-gray-800 hover:bg-gray-700" aria-label={t('spareStockAlerts.refreshLabel')}>
            <RefreshCw size={16} className={loading ? 'animate-spin' : ''} />
          </button>
        </div>
      </div>

      {error && <div className="bg-red-500/10 border border-red-500/30 rounded-lg p-3 text-red-300 text-sm">{error}</div>}
      {successMsg && <div className="bg-green-500/10 border border-green-500/30 rounded-lg p-3 text-green-300 text-sm">✓ {successMsg}</div>}

      {/* Severity Groups */}
      {(['critical', 'warning', 'info'] as const).map(sev => {
        const items = grouped[sev] || []
        if (items.length === 0) return null
        const config = SEVERITY_CONFIG[sev]
        return (
          <div key={sev} className="space-y-3">
            <h2 className={`text-lg font-semibold ${config.icon} flex items-center gap-2`}>
              <AlertTriangle size={18} />
              {t(config.key)} ({items.length})
            </h2>
            {items.map((alert: R, i: number) => {
              const typeConfig = ALERT_TYPE_CONFIG[alert.alert_type]
              const TypeIcon = typeConfig?.icon || AlertTriangle
              return (
                <div key={i} className={`border rounded-xl p-4 ${config.bg} ${config.border}`}>
                  <div className="flex items-start gap-3">
                    <TypeIcon size={18} className={`flex-shrink-0 mt-0.5 ${config.icon}`} />
                    <div className="flex-1 min-w-0">
                      <div className="flex items-center gap-2 flex-wrap">
                        <span className="text-xs font-medium text-gray-500 dark:text-gray-400 uppercase">{typeConfig ? t(typeConfig.labelKey) : alert.alert_type}</span>
                        {alert.die_name && <span className="text-xs text-gray-600 dark:text-gray-300">| {t('spareStockAlerts.die')}: {alert.die_name}</span>}
                        {alert.component_name && <span className="text-xs text-gray-600 dark:text-gray-300">| {alert.component_name}</span>}
                        {alert.category && <span className="text-xs text-gray-600 dark:text-gray-300">| {alert.category}</span>}
                      </div>
                      <p className="text-sm text-white mt-1">{alert.message}</p>
                      {alert.spare_code && (
                        <button onClick={() => navigate(`/spare-parts/${alert.spare_code}`)} className="text-xs text-blue-400 hover:underline mt-1">
                          {t('spareStockAlerts.viewSparePart')} {alert.spare_code}
                        </button>
                      )}
                    </div>
                    {typeConfig?.actionKey && (
                      <button
                        onClick={async () => {
                          try {
                            const res = await api.post('/api/v1/approvals/check-of/' + (alert.of_id || 'manual'), {
                              proposal_type: alert.alert_type === 'below_minimum' ? 'orden_compra'
                                : alert.alert_type === 'sharpening_needed' ? 'ot_mantenimiento'
                                : 'ot_mecanizado',
                              source_type: 'auto_check_stock',
                              title: `[Auto] ${t(typeConfig.labelKey)}: ${alert.component_name || alert.spare_code}`,
                              reason: alert.message,
                              target_die_id: alert.die_id || null,
                              priority: sev === 'critical' ? 1 : sev === 'warning' ? 2 : 3,
                            })
                            if (res.status === 200 || res.status === 201) {
                              alert.handled = true
                              setAlerts([...alerts])
                              setSuccessMsg(t('spareStockAlerts.proposalCreated'))
                              setTimeout(() => setSuccessMsg(''), 4000)
                            }
                          } catch {
                            navigate('/approvals')
                          }
                        }}
                        className="px-3 py-1.5 text-xs rounded-lg bg-paver-gold/20 hover:bg-paver-gold/30 text-paver-gold whitespace-nowrap font-medium"
                      >
                        {t(typeConfig.actionKey)}
                      </button>
                    )}
                  </div>
                </div>
              )
            })}
          </div>
        )
      })}

      {alerts.length === 0 && !loading && (
        <div className="text-center py-16">
          <Package size={48} className="mx-auto text-gray-700 mb-4" />
          <p className="text-gray-600 dark:text-gray-300">{t('spareParts.noAlerts')}</p>
          <p className="text-xs text-gray-600 mt-1">{t('spareStockAlerts.allLevelsOk')}</p>
        </div>
      )}
    </div>
  )
}
