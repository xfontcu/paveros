/**
 * WellbeingSurveys.tsx - Bienestar y Clima Laboral
 * PaverBD - Encuestas eNPS, Engagement, Stress, etc.
 *
 * Tab 1: Formulario de encuesta (todos los usuarios, L1+)
 * Tab 2: Resultados/promedios (L3+)
 * Tab 3: Tendencia eNPS mensual (L3+)
 */
import { useState, useEffect, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import {
  Heart, BarChart3, Send, TrendingUp, Users,
  CheckCircle, AlertCircle, RefreshCw,
} from 'lucide-react'
import api, { getErrorMessage } from '../services/api'
import { PageHeader } from '../components/ui/PageHeader'
import { useAuth } from '../contexts/AuthContext'

 
type R = Record<string, any>

// ── Componente KPI Card ──────────────────────────────────────────────────────

function KpiCard({
  icon: Icon, label, value, suffix, color,
}: {
  icon: typeof Heart
  label: string
  value: string | number
  suffix?: string
  color: 'blue' | 'green' | 'rose' | 'amber' | 'purple'
}) {
  const gradients: Record<string, string> = {
    blue:   'from-blue-500/20 to-blue-600/5 border-blue-500/30',
    green:  'from-green-500/20 to-green-600/5 border-green-500/30',
    rose:   'from-rose-500/20 to-rose-600/5 border-rose-500/30',
    amber:  'from-amber-500/20 to-amber-600/5 border-amber-500/30',
    purple: 'from-purple-500/20 to-purple-600/5 border-purple-500/30',
  }
  const iconColors: Record<string, string> = {
    blue: 'text-blue-400', green: 'text-green-400', rose: 'text-rose-400',
    amber: 'text-amber-400', purple: 'text-purple-400',
  }
  return (
    <div className={`rounded-xl border bg-gradient-to-br p-4 ${gradients[color]}`}>
      <div className="flex items-center gap-2">
        <Icon size={18} className={iconColors[color]} />
        <span className="text-sm text-gray-500 dark:text-gray-400">{label}</span>
      </div>
      <p className="text-2xl font-bold text-white mt-2">
        {value}
        {suffix && <span className="text-sm text-gray-500 dark:text-gray-400 ml-1">{suffix}</span>}
      </p>
    </div>
  )
}

// ── Componente Slider de puntuacion ─────────────────────────────────────────

function ScoreSlider({
  label, value, min, max, onChange, helpText,
}: {
  label: string
  value: number
  min: number
  max: number
  onChange: (v: number) => void
  helpText?: string
}) {
  const pct = ((value - min) / (max - min)) * 100
  const color = pct < 30 ? 'bg-red-500' : pct < 60 ? 'bg-amber-500' : 'bg-green-500'

  return (
    <div className="space-y-2">
      <div className="flex items-center justify-between">
        <label className="text-sm font-medium text-gray-300">{label}</label>
        <span className="text-lg font-bold text-white w-8 text-right">{value}</span>
      </div>
      {helpText && <p className="text-xs text-gray-600 dark:text-gray-300">{helpText}</p>}
      <input
        type="range"
        min={min}
        max={max}
        value={value}
        onChange={e => onChange(Number(e.target.value))}
        className="w-full h-2 rounded-lg appearance-none cursor-pointer bg-gray-700"
        style={{
          background: `linear-gradient(to right, ${color === 'bg-red-500' ? '#ef4444' : color === 'bg-amber-500' ? '#f59e0b' : '#22c55e'} ${pct}%, #374151 ${pct}%)`,
        }}
      />
      <div className="flex justify-between text-xs text-gray-600 dark:text-gray-300">
        <span>{min}</span>
        <span>{max}</span>
      </div>
    </div>
  )
}

// ── Componente Barra de progreso para resultados ─────────────────────────────

function ProgressBar({ label, value, max, color = 'blue' }: {
  label: string; value: number; max: number; color?: string
}) {
  const pct = Math.min(100, (value / max) * 100)
  const barColors: Record<string, string> = {
    blue: 'bg-blue-500', green: 'bg-green-500', rose: 'bg-rose-500',
    amber: 'bg-amber-500', purple: 'bg-purple-500',
  }
  return (
    <div className="space-y-1">
      <div className="flex justify-between text-sm">
        <span className="text-gray-300">{label}</span>
        <span className="text-white font-semibold">{value.toFixed(2)} / {max}</span>
      </div>
      <div className="w-full bg-gray-700 rounded-full h-3">
        <div
          className={`h-3 rounded-full transition-all duration-500 ${barColors[color] || barColors.blue}`}
          style={{ width: `${pct}%` }}
        />
      </div>
    </div>
  )
}

// ── Tab 1: Formulario de encuesta ────────────────────────────────────────────

function TabEncuesta() {
  const { t } = useTranslation()
  const [form, setForm] = useState({
    enps_score: 7,
    stress_level: 3,
    engagement_score: 4,
    work_life_balance: 3,
    growth_satisfaction: 3,
    team_collaboration: 4,
    comments: '',
    is_anonymous: true,
  })
  const [submitting, setSubmitting] = useState(false)
  const [success, setSuccess] = useState(false)
  const [error, setError] = useState<string | null>(null)

  const setField = (field: string, value: number | string | boolean) => {
    setForm(prev => ({ ...prev, [field]: value }))
  }

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault()
    setSubmitting(true)
    setError(null)
    try {
      await api.post('/rrhh/surveys', form)
      setSuccess(true)
    } catch (err) {
      setError(getErrorMessage(err))
    } finally {
      setSubmitting(false)
    }
  }

  if (success) {
    return (
      <div className="flex flex-col items-center justify-center py-16 space-y-4">
        <CheckCircle size={56} className="text-green-400" />
        <h3 className="text-xl font-bold text-white">{t('wellbeingSurveys.surveySent')}</h3>
        <p className="text-gray-500 dark:text-gray-400 text-center max-w-sm">
          {t('wellbeingSurveys.thankYouFeedback')}
        </p>
        <button
          onClick={() => setSuccess(false)}
          className="mt-4 px-5 py-2 bg-paver-blue text-white rounded-lg text-sm font-medium hover:opacity-90"
        >
          {t('wellbeingSurveys.answerAgain')}
        </button>
      </div>
    )
  }

  return (
    <form onSubmit={handleSubmit} className="max-w-2xl mx-auto space-y-6">
      {error && (
        <div className="flex items-center gap-2 p-3 bg-red-900/30 border border-red-700 rounded-lg text-red-300 text-sm">
          <AlertCircle size={16} />
          {error}
        </div>
      )}

      {/* eNPS */}
      <div className="bg-gray-800/50 rounded-xl p-5 border border-gray-700">
        <ScoreSlider
          label={t('wellbeingSurveys.enpsLabel')}
          helpText={t('wellbeingSurveys.enpsHelpText')}
          value={form.enps_score}
          min={0}
          max={10}
          onChange={v => setField('enps_score', v)}
        />
      </div>

      {/* Campos 1-5 */}
      <div className="bg-gray-800/50 rounded-xl p-5 border border-gray-700 space-y-6">
        <ScoreSlider
          label={t('wellbeingSurveys.stressLabel')}
          helpText={t('wellbeingSurveys.stressHelp')}
          value={form.stress_level}
          min={1}
          max={5}
          onChange={v => setField('stress_level', v)}
        />
        <ScoreSlider
          label={t('wellbeingSurveys.engagementLabel')}
          helpText={t('wellbeingSurveys.engagementHelp')}
          value={form.engagement_score}
          min={1}
          max={5}
          onChange={v => setField('engagement_score', v)}
        />
        <ScoreSlider
          label={t('wellbeingSurveys.workLifeBalanceLabel')}
          helpText={t('wellbeingSurveys.workLifeBalanceHelp')}
          value={form.work_life_balance}
          min={1}
          max={5}
          onChange={v => setField('work_life_balance', v)}
        />
        <ScoreSlider
          label={t('wellbeingSurveys.growthLabel')}
          helpText={t('wellbeingSurveys.growthHelp')}
          value={form.growth_satisfaction}
          min={1}
          max={5}
          onChange={v => setField('growth_satisfaction', v)}
        />
        <ScoreSlider
          label={t('wellbeingSurveys.collaborationLabel')}
          helpText={t('wellbeingSurveys.collaborationHelp')}
          value={form.team_collaboration}
          min={1}
          max={5}
          onChange={v => setField('team_collaboration', v)}
        />
      </div>

      {/* Comentarios */}
      <div className="bg-gray-800/50 rounded-xl p-5 border border-gray-700 space-y-3">
        <label className="text-sm font-medium text-gray-300">{t('wellbeingSurveys.commentsLabel')}</label>
        <textarea
          value={form.comments}
          onChange={e => setField('comments', e.target.value)}
          rows={3}
          placeholder={t('wellbeingSurveys.commentsPlaceholder')}
          className="w-full bg-gray-900 text-gray-200 rounded-lg border border-gray-600 px-3 py-2 text-sm resize-none focus:outline-none focus:border-blue-500"
        />
      </div>

      {/* Anonimo */}
      <div className="flex items-center gap-3">
        <input
          type="checkbox"
          id="is_anonymous"
          checked={form.is_anonymous}
          onChange={e => setField('is_anonymous', e.target.checked)}
          className="w-4 h-4 rounded accent-blue-500"
        />
        <label htmlFor="is_anonymous" className="text-sm text-gray-300 cursor-pointer">
          {t('wellbeingSurveys.sendAnonymous')}
        </label>
      </div>

      <button
        type="submit"
        disabled={submitting}
        className="w-full flex items-center justify-center gap-2 py-3 bg-blue-600 hover:bg-blue-700 disabled:opacity-50 text-white rounded-xl font-medium transition-colors"
      >
        {submitting ? (
          <RefreshCw size={18} className="animate-spin" />
        ) : (
          <Send size={18} />
        )}
        {submitting ? t('wellbeingSurveys.submitting') : t('wellbeingSurveys.submitButton')}
      </button>
    </form>
  )
}

// ── Tab 2: Resultados / promedios ────────────────────────────────────────────

function TabResultados() {
  const { t } = useTranslation()
  const [summary, setSummary] = useState<R | null>(null)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)

  const load = useCallback(async () => {
    setLoading(true)
    setError(null)
    try {
      const { data } = await api.get('/rrhh/surveys/summary/wellness')
      setSummary(data)
    } catch (err) {
      setError(getErrorMessage(err))
    } finally {
      setLoading(false)
    }
  }, [])

  useEffect(() => { void load() }, [load])

  if (loading) {
    return (
      <div className="flex items-center justify-center py-20">
        <RefreshCw size={24} className="animate-spin text-blue-400" />
      </div>
    )
  }

  if (error) {
    return (
      <div className="flex flex-col items-center justify-center py-16 space-y-3 text-gray-500 dark:text-gray-400">
        <AlertCircle size={32} className="text-red-400" />
        <p className="text-sm">{error}</p>
        <button onClick={load} className="text-blue-400 text-sm underline">{t('wellbeingSurveys.retryBtn')}</button>
      </div>
    )
  }

  if (!summary) return null

  const avg = summary.averages || {}

  const metrics = [
    { label: t('wellbeingSurveys.engagementLabel'), value: Number(avg.engagement_score ?? 0), max: 5, color: 'blue' },
    { label: t('wellbeingSurveys.workLifeBalanceLabel'), value: Number(avg.work_life_balance ?? 0), max: 5, color: 'green' },
    { label: t('wellbeingSurveys.growthLabel'), value: Number(avg.growth_satisfaction ?? 0), max: 5, color: 'purple' },
    { label: t('wellbeingSurveys.collaborationLabel'), value: Number(avg.team_collaboration ?? 0), max: 5, color: 'amber' },
    { label: t('wellbeingSurveys.stressInvertedLabel'), value: 5 - Number(avg.stress_level ?? 0), max: 5, color: 'rose' },
  ]

  return (
    <div className="max-w-2xl mx-auto space-y-6">
      <div className="flex items-center justify-between">
        <h3 className="text-lg font-semibold text-white">{t('wellbeingSurveys.teamAverages')}</h3>
        <button
          onClick={load}
          className="flex items-center gap-1 text-sm text-gray-500 dark:text-gray-400 hover:text-white transition-colors"
        >
          <RefreshCw size={14} />
          {t('wellbeingSurveys.refresh')}
        </button>
      </div>

      {/* Wellness score global */}
      {summary.wellness_score != null && (
        <div className="bg-gray-800/50 rounded-xl p-5 border border-gray-700 text-center">
          <p className="text-sm text-gray-500 dark:text-gray-400 mb-1">{t('wellbeingSurveys.globalWellnessScore')}</p>
          <p className="text-5xl font-bold text-white">{Number(summary.wellness_score).toFixed(1)}</p>
          <p className="text-xs text-gray-600 dark:text-gray-300 mt-1">{t('wellbeingSurveys.outOf5')}</p>
        </div>
      )}

      <div className="bg-gray-800/50 rounded-xl p-5 border border-gray-700 space-y-5">
        {metrics.map(m => (
          <ProgressBar
            key={m.label}
            label={m.label}
            value={m.value}
            max={m.max}
            color={m.color}
          />
        ))}
      </div>

      {summary.total_responses != null && (
        <p className="text-center text-xs text-gray-600 dark:text-gray-300">
          {t('wellbeingSurveys.basedOnResponses', { count: summary.total_responses })}
        </p>
      )}
    </div>
  )
}

// ── Tab 3: Tendencia eNPS mensual ────────────────────────────────────────────

function TabEnpsTrend() {
  const { t } = useTranslation()
  const [trend, setTrend] = useState<R[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)

  const load = useCallback(async () => {
    setLoading(true)
    setError(null)
    try {
      const { data } = await api.get('/rrhh/surveys/summary/enps')
      setTrend(Array.isArray(data) ? data : data.trend || [])
    } catch (err) {
      setError(getErrorMessage(err))
    } finally {
      setLoading(false)
    }
  }, [])

  useEffect(() => { void load() }, [load])

  if (loading) {
    return (
      <div className="flex items-center justify-center py-20">
        <RefreshCw size={24} className="animate-spin text-blue-400" />
      </div>
    )
  }

  if (error) {
    return (
      <div className="flex flex-col items-center justify-center py-16 space-y-3 text-gray-500 dark:text-gray-400">
        <AlertCircle size={32} className="text-red-400" />
        <p className="text-sm">{error}</p>
        <button onClick={load} className="text-blue-400 text-sm underline">{t('wellbeingSurveys.retry')}</button>
      </div>
    )
  }

  if (trend.length === 0) {
    return (
      <div className="flex flex-col items-center justify-center py-16 text-gray-600 dark:text-gray-300">
        <TrendingUp size={32} className="mb-3" />
        <p className="text-sm">{t('wellbeingSurveys.noTrendData')}</p>
      </div>
    )
  }

  return (
    <div className="max-w-3xl mx-auto space-y-4">
      <div className="flex items-center justify-between">
        <h3 className="text-lg font-semibold text-white">{t('wellbeingSurveys.enpsMonthlyTrend')}</h3>
        <button
          onClick={load}
          className="flex items-center gap-1 text-sm text-gray-500 dark:text-gray-400 hover:text-white transition-colors"
        >
          <RefreshCw size={14} />
          {t('wellbeingSurveys.refresh')}
        </button>
      </div>
      <div className="overflow-x-auto rounded-xl border border-gray-700">
        <table className="w-full text-sm">
          <thead>
            <tr className="border-b border-gray-700 bg-gray-800/60">
              <th className="px-4 py-3 text-left text-gray-500 dark:text-gray-400 font-medium">{t('wellbeingSurveys.period')}</th>
              <th className="px-4 py-3 text-right text-gray-500 dark:text-gray-400 font-medium">{t('wellbeingSurveys.enpsHeader')}</th>
              <th className="px-4 py-3 text-right text-gray-500 dark:text-gray-400 font-medium">{t('wellbeingSurveys.promoters')}</th>
              <th className="px-4 py-3 text-right text-gray-500 dark:text-gray-400 font-medium">{t('wellbeingSurveys.passives')}</th>
              <th className="px-4 py-3 text-right text-gray-500 dark:text-gray-400 font-medium">{t('wellbeingSurveys.detractors')}</th>
              <th className="px-4 py-3 text-right text-gray-500 dark:text-gray-400 font-medium">{t('wellbeingSurveys.responses')}</th>
            </tr>
          </thead>
          <tbody>
            {trend.map((row: R, i: number) => {
              const enps = Number(row.enps_score ?? row.enps ?? 0)
              const enpsColor = enps >= 30 ? 'text-green-400' : enps >= 0 ? 'text-amber-400' : 'text-red-400'
              return (
                <tr
                  key={i}
                  className="border-b border-gray-700/50 hover:bg-gray-800/40 transition-colors"
                >
                  <td className="px-4 py-3 text-gray-300 font-medium">
                    {row.period || row.month || row.periodo || '—'}
                  </td>
                  <td className={`px-4 py-3 text-right font-bold ${enpsColor}`}>
                    {enps > 0 ? '+' : ''}{enps.toFixed(0)}
                  </td>
                  <td className="px-4 py-3 text-right text-green-400">
                    {row.promoters ?? row.promotores ?? '—'}
                  </td>
                  <td className="px-4 py-3 text-right text-gray-500 dark:text-gray-400">
                    {row.passives ?? row.neutros ?? '—'}
                  </td>
                  <td className="px-4 py-3 text-right text-red-400">
                    {row.detractors ?? row.detractores ?? '—'}
                  </td>
                  <td className="px-4 py-3 text-right text-gray-300">
                    {row.responses ?? row.total ?? '—'}
                  </td>
                </tr>
              )
            })}
          </tbody>
        </table>
      </div>
      <p className="text-xs text-gray-600 dark:text-gray-300 text-center">
        {t('wellbeingSurveys.enpsScale')}
      </p>
    </div>
  )
}

// ── Componente principal ─────────────────────────────────────────────────────

type TabId = 'encuesta' | 'resultados' | 'enps'

export default function WellbeingSurveys() {
  const { t } = useTranslation()
  const { user } = useAuth()
  const [activeTab, setActiveTab] = useState<TabId>('encuesta')
  const [kpis, setKpis] = useState<R>({
    total_surveys: 0,
    enps_score: 0,
    avg_engagement: 0,
    avg_stress: 0,
  })
  const [kpisLoading, setKpisLoading] = useState(true)

  const level = user?.security_level ?? 0
  const canSeeResults = level >= 3

  const loadKpis = useCallback(async () => {
    setKpisLoading(true)
    try {
      const { data } = await api.get('/rrhh/surveys/summary/wellness')
      setKpis({
        total_surveys:  data.total_responses ?? data.total_surveys ?? 0,
        enps_score:     data.enps_score ?? 0,
        avg_engagement: data.averages?.engagement_score ?? 0,
        avg_stress:     data.averages?.stress_level ?? 0,
      })
    } catch {
      // silencioso — no bloquear la pagina
    } finally {
      setKpisLoading(false)
    }
  }, [])

  useEffect(() => {
    if (canSeeResults) void loadKpis()
  }, [canSeeResults, loadKpis])

  const tabs: { id: TabId; label: string; icon: typeof Heart; minLevel: number }[] = [
    { id: 'encuesta',   label: t('wellbeingSurveys.tabSurvey'),     icon: Send,      minLevel: 1 },
    { id: 'resultados', label: t('wellbeingSurveys.tabResults'),    icon: BarChart3, minLevel: 3 },
    { id: 'enps',       label: t('wellbeingSurveys.tabEnpsTrend'),  icon: TrendingUp, minLevel: 3 },
  ]

  return (
    <div className="min-h-screen bg-gray-900 text-gray-100">
      <div className="max-w-5xl mx-auto px-4 py-6 space-y-6">

        {/* Header */}
        <PageHeader
          backTo={null}
          title={t('nav.wellbeing', 'Bienestar y Clima Laboral')}
          subtitle={<>Encuestas de satisfaccion y seguimiento de bienestar del equipo</>}
        />

        {/* KPI Cards (solo L3+) */}
        {canSeeResults && (
          <div className="grid grid-cols-2 sm:grid-cols-4 gap-4">
            <KpiCard
              icon={Users}
              label={t('wellbeingSurveys.kpiTotalSurveys')}
              value={kpisLoading ? '...' : kpis.total_surveys}
              color="blue"
            />
            <KpiCard
              icon={TrendingUp}
              label={t('wellbeingSurveys.kpiCurrentEnps')}
              value={kpisLoading ? '...' : (Number(kpis.enps_score) > 0 ? '+' : '') + Number(kpis.enps_score).toFixed(0)}
              color="green"
            />
            <KpiCard
              icon={Heart}
              label={t('wellbeingSurveys.kpiAvgEngagement')}
              value={kpisLoading ? '...' : Number(kpis.avg_engagement).toFixed(2)}
              suffix="/ 5"
              color="purple"
            />
            <KpiCard
              icon={BarChart3}
              label={t('wellbeingSurveys.kpiAvgStress')}
              value={kpisLoading ? '...' : Number(kpis.avg_stress).toFixed(2)}
              suffix="/ 5"
              color="amber"
            />
          </div>
        )}

        {/* Tabs */}
        <div className="flex gap-1 bg-gray-800/60 rounded-xl p-1 border border-gray-700">
          {tabs
            .filter(t => level >= t.minLevel)
            .map(tab => {
              const Icon = tab.icon
              return (
                <button
                  key={tab.id}
                  onClick={() => setActiveTab(tab.id)}
                  className={`flex items-center gap-2 px-4 py-2 rounded-lg text-sm font-medium transition-colors flex-1 justify-center ${
                    activeTab === tab.id
                      ? 'bg-blue-600 text-white shadow-md'
                      : 'text-gray-500 dark:text-gray-400 hover:text-white hover:bg-gray-700/50'
                  }`}
                >
                  <Icon size={16} />
                  {tab.label}
                </button>
              )
            })}
        </div>

        {/* Contenido de la tab activa */}
        <div className="pb-10">
          {activeTab === 'encuesta' && <TabEncuesta />}
          {activeTab === 'resultados' && canSeeResults && <TabResultados />}
          {activeTab === 'enps' && canSeeResults && <TabEnpsTrend />}
          {(activeTab === 'resultados' || activeTab === 'enps') && !canSeeResults && (
            <div className="flex flex-col items-center justify-center py-16 text-gray-600 dark:text-gray-300 space-y-3">
              <Heart size={32} className="text-rose-400" />
              <p className="text-sm">{t('wellbeingSurveys.accessDenied')}</p>
            </div>
          )}
        </div>
      </div>
    </div>
  )
}
