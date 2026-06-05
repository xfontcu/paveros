/**
 * PredictiveMaintenance — Migration 147 (45 Experts)
 * Panel de mantenimiento predictivo: modelos, predicciones, riesgo.
 */
import { useState, useEffect, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import { normalizeApiList } from '../utils/normalizeApiList'
import { Brain, TrendingUp, AlertTriangle, Activity } from 'lucide-react'
import api, { getErrorMessage } from '../services/api'
import EntityLink from '../components/ui/EntityLink'

 
type R = Record<string, any>

const RISK_COLORS: Record<string, string> = {
  critical: 'bg-red-500/20 text-red-300',
  high: 'bg-orange-500/20 text-orange-300',
  medium: 'bg-amber-500/20 text-amber-300',
  low: 'bg-green-500/20 text-green-300',
}

export default function PredictiveMaintenance() {
  const { t } = useTranslation()
  const [models, setModels] = useState<R[]>([])
  const [predictions, setPredictions] = useState<R[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')
  const [riskFilter, setRiskFilter] = useState('')

  const load = useCallback(async () => {
    try {
      setLoading(true)
      const [mRes, pRes] = await Promise.all([
        api.get('/api/v1/ai/predictions/models'),
        api.get(`/api/v1/ai/predictions${riskFilter ? `?risk_level=${riskFilter}` : ''}`),
      ])
      setModels(normalizeApiList(mRes.data))
      setPredictions(normalizeApiList(pRes.data))
    } catch (e) { setError(getErrorMessage(e)) }
    finally { setLoading(false) }
  }, [riskFilter])

  useEffect(() => { load() }, [load])

  const criticalCount = predictions.filter(p => p.risk_level === 'critical').length
  const highCount = predictions.filter(p => p.risk_level === 'high').length

  return (
    <div className="p-6 space-y-6">
      <div className="flex items-center justify-between">
        <div className="flex items-center gap-3">
          <Brain className="w-6 h-6 text-purple-400" />
          <h1 className="text-2xl font-bold text-white">{t('predictive.title')}</h1>
          {criticalCount > 0 && <span className="bg-red-500/20 text-red-300 px-2 py-1 rounded text-xs">{criticalCount} {t('predictive.critical')}</span>}
          {highCount > 0 && <span className="bg-orange-500/20 text-orange-300 px-2 py-1 rounded text-xs">{highCount} {t('predictive.high')}</span>}
        </div>
        <select className="bg-slate-700 text-white rounded px-3 py-2 text-sm"
          value={riskFilter} onChange={e => setRiskFilter(e.target.value)}>
          <option value="">{t('predictive.allRisks')}</option>
          <option value="critical">{t('predictive.riskCritical')}</option>
          <option value="high">{t('predictive.riskHigh')}</option>
          <option value="medium">{t('predictive.riskMedium')}</option>
          <option value="low">{t('predictive.riskLow')}</option>
        </select>
      </div>

      {error && (
        <div className="bg-red-500/20 text-red-300 p-3 rounded text-sm">
          {error} <button onClick={() => { setError(''); load() }} className="ml-2 underline">{t('common.retry')}</button>
        </div>
      )}

      {/* Models summary */}
      <div className="grid grid-cols-4 gap-4">
        <StatCard icon={<Brain className="w-5 h-5 text-purple-400" />} label={t('predictive.activeModels')} value={models.filter(m => m.is_active).length} />
        <StatCard icon={<TrendingUp className="w-5 h-5 text-blue-400" />} label={t('predictive.predictions30d')} value={predictions.length} />
        <StatCard icon={<AlertTriangle className="w-5 h-5 text-red-400" />} label={t('predictive.criticalRisk')} value={criticalCount} />
        <StatCard icon={<Activity className="w-5 h-5 text-emerald-400" />} label={t('predictive.avgAccuracy')} value={models.length > 0 ? `${(models.reduce((a, m) => a + (m.accuracy_pct || 0), 0) / models.length).toFixed(1)}%` : '—'} />
      </div>

      {/* Models table */}
      {models.length > 0 && (
        <div className="bg-slate-800 rounded-lg overflow-hidden">
          <div className="px-4 py-3 bg-slate-700 text-slate-300 font-semibold text-sm">{t('predictive.trainedModels')}</div>
          <table className="w-full text-sm">
            <thead className="bg-slate-700/50 text-slate-400">
              <tr>
                <th className="px-4 py-2 text-left">{t('predictive.modelName')}</th>
                <th className="px-4 py-2 text-left">{t('predictive.type')}</th>
                <th className="px-4 py-2 text-center">{t('predictive.samples')}</th>
                <th className="px-4 py-2 text-center">{t('predictive.accuracy')}</th>
                <th className="px-4 py-2 text-center">{t('predictive.f1Score')}</th>
                <th className="px-4 py-2 text-center">{t('predictive.totalPredictions')}</th>
                <th className="px-4 py-2 text-center">{t('predictive.correctPredictions')}</th>
              </tr>
            </thead>
            <tbody>
              {models.map((m: R) => (
                <tr key={m.id} className="border-t border-slate-700 hover:bg-slate-700/50">
                  <td className="px-4 py-3 text-white font-medium">{m.model_name}</td>
                  <td className="px-4 py-3"><span className="bg-purple-500/20 text-purple-300 px-2 py-1 rounded text-xs">{m.model_type}</span></td>
                  <td className="px-4 py-3 text-center text-slate-300">{m.training_samples || '—'}</td>
                  <td className="px-4 py-3 text-center text-white font-mono">{m.accuracy_pct ? `${m.accuracy_pct}%` : '—'}</td>
                  <td className="px-4 py-3 text-center text-slate-300">{m.f1_score || '—'}</td>
                  <td className="px-4 py-3 text-center text-white">{m.total_predictions || 0}</td>
                  <td className="px-4 py-3 text-center text-emerald-400">{m.accurate_predictions || 0}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}

      {/* Predictions table */}
      <div className="bg-slate-800 rounded-lg overflow-hidden">
        <div className="px-4 py-3 bg-slate-700 text-slate-300 font-semibold text-sm">{t('predictive.activePredictions')}</div>
        <table className="w-full text-sm">
          <thead className="bg-slate-700/50 text-slate-400">
            <tr>
              <th className="px-4 py-2 text-left">{t('predictive.entity')}</th>
              <th className="px-4 py-2 text-left">{t('predictive.predictionType')}</th>
              <th className="px-4 py-2 text-center">{t('predictive.value')}</th>
              <th className="px-4 py-2 text-center">{t('predictive.predictionDate')}</th>
              <th className="px-4 py-2 text-center">{t('predictive.confidence')}</th>
              <th className="px-4 py-2 text-center">{t('predictive.risk')}</th>
              <th className="px-4 py-2 text-left">{t('predictive.model')}</th>
            </tr>
          </thead>
          <tbody>
            {loading ? (
              <tr><td colSpan={7} className="text-center py-8 text-slate-400">{t('common.loading')}</td></tr>
            ) : predictions.length === 0 ? (
              <tr><td colSpan={7} className="text-center py-8 text-slate-500">{t('predictive.noPredictions')}</td></tr>
            ) : predictions.map((p: R) => (
              <tr key={p.id} className="border-t border-slate-700 hover:bg-slate-700/50">
                <td className="px-4 py-3 text-white">
                  <span className="text-xs text-slate-400">{p.entity_type}</span><br />
                  {p.entity_name ? (
                    <EntityLink
                      type={(p.entity_type === 'machine' ? 'machine' : p.entity_type === 'die' ? 'die' : 'work-order') as 'machine' | 'die' | 'work-order'}
                      id={String(p.entity_id)}
                      label={String(p.entity_name)}
                      className="text-xs"
                    />
                  ) : (
                    <span className="font-mono text-xs text-slate-300" title={String(p.entity_id)}>
                      {String(p.entity_id).slice(0, 8)}…
                    </span>
                  )}
                </td>
                <td className="px-4 py-3 text-slate-300">{p.prediction_type}</td>
                <td className="px-4 py-3 text-center text-white font-mono">{p.predicted_value ?? '—'}</td>
                <td className="px-4 py-3 text-center text-slate-300">{p.predicted_date || '—'}</td>
                <td className="px-4 py-3 text-center">{p.confidence_pct ? `${p.confidence_pct}%` : '—'}</td>
                <td className="px-4 py-3 text-center">
                  <span className={`px-2 py-1 rounded text-xs ${RISK_COLORS[p.risk_level] || ''}`}>{p.risk_level || '—'}</span>
                </td>
                <td className="px-4 py-3 text-slate-400 text-xs">{p.model_name}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </div>
  )
}

function StatCard({ icon, label, value }: { icon: React.ReactNode; label: string; value: number | string }) {
  return (
    <div className="bg-slate-800 rounded-lg p-4 flex items-center gap-3">
      {icon}
      <div>
        <div className="text-2xl font-bold text-white">{value}</div>
        <div className="text-xs text-slate-400">{label}</div>
      </div>
    </div>
  )
}
