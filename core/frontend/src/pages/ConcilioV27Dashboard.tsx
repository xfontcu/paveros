/**
 * ConcilioV27Dashboard.tsx -- PaverBD Migration 134
 * Dashboard for the Concilio de 45 Expertos V27 compliance status.
 * Shows: verdict coverage, new tables stats, data dictionary progress,
 * quick links to each feature area.
 */
import { useState, useEffect, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import api, { getErrorMessage } from '../services/api'
import {
  Shield, Database, BookOpen, Activity, Award,
  Wrench, FileText, AlertTriangle, ChevronDown, ChevronRight,
  RefreshCw, CheckCircle, TrendingUp, Brain, Layers,
  Thermometer, Zap, Users, Archive,
} from 'lucide-react'

// -- Types ---------------------------------------------------------------

interface ConcilioStats {
  micro_stops: number
  vibration_readings: number
  press_recipes: number
  adjustment_diaries: number
  cutting_tool_entries: number
  pgo_achievements: number
  knowledge_transfers: number
  lessons_learned: number
  asset_lifecycle: number
  press_curves: number
  ai_explanations: number
  data_dictionary_total: number
  data_dictionary_documented: number
  triggers_documented: number
  active_schemas: number
}

interface DashboardData {
  status: string
  migration: number
  verdict_count: number
  tables_created: number
  columns_added: number
  views_created: number
  stats: ConcilioStats
}

interface LessonLearned {
  id: string
  title: string
  category: string
  source_type: string
  impact_level: string
  status: string
  author_name: string
  created_at: string
}

// -- Verdict Card --------------------------------------------------------

interface VerdictInfo {
  id: string
  nameKey: string
  icon: React.ReactNode
  table: string
  statKey?: keyof ConcilioStats
  descriptionKey: string
}

function getVerdicts(_t: any): VerdictInfo[] {
  return [
    { id: '#6', nameKey: 'concilioV27.microStops', icon: <Activity className="w-4 h-4" />, table: 'production.micro_stops', statKey: 'micro_stops', descriptionKey: 'concilioV27.microStopsDesc' },
    { id: '#7', nameKey: 'concilioV27.machineSilence', icon: <Thermometer className="w-4 h-4" />, table: 'telemetry.vibration_readings', statKey: 'vibration_readings', descriptionKey: 'concilioV27.machineSilenceDesc' },
    { id: '#13', nameKey: 'concilioV27.industrialDna', icon: <Zap className="w-4 h-4" />, table: 'engineering.press_setup_recipes', statKey: 'press_recipes', descriptionKey: 'concilioV27.industrialDnaDesc' },
    { id: '#14', nameKey: 'concilioV27.dataDictionary', icon: <BookOpen className="w-4 h-4" />, table: 'dbo.data_dictionary', statKey: 'data_dictionary_total', descriptionKey: 'concilioV27.dataDictionaryDesc' },
    { id: '#15', nameKey: 'concilioV27.gamificationPgo', icon: <Award className="w-4 h-4" />, table: 'rrhh.pgo_achievements', statKey: 'pgo_achievements', descriptionKey: 'concilioV27.gamificationDesc' },
    { id: '#21', nameKey: 'concilioV27.costOfQuality', icon: <TrendingUp className="w-4 h-4" />, table: 'quality.v_cost_of_quality_summary', descriptionKey: 'concilioV27.costOfQualityDesc' },
    { id: '#26', nameKey: 'concilioV27.cuttingHistory', icon: <Wrench className="w-4 h-4" />, table: 'engineering.cutting_tool_history', statKey: 'cutting_tool_entries', descriptionKey: 'concilioV27.cuttingHistoryDesc' },
    { id: '#28', nameKey: 'concilioV27.adjustmentDiary', icon: <FileText className="w-4 h-4" />, table: 'engineering.adjustment_diaries', statKey: 'adjustment_diaries', descriptionKey: 'concilioV27.adjustmentDiaryDesc' },
    { id: '#31', nameKey: 'concilioV27.knowledgeTransfer', icon: <Users className="w-4 h-4" />, table: 'rrhh.knowledge_transfer_sessions', statKey: 'knowledge_transfers', descriptionKey: 'concilioV27.knowledgeTransferDesc' },
    { id: '#34', nameKey: 'concilioV27.pressCurves', icon: <Activity className="w-4 h-4" />, table: 'telemetry.press_curve_profiles', statKey: 'press_curves', descriptionKey: 'concilioV27.pressCurvesDesc' },
    { id: '#39', nameKey: 'concilioV27.lessonsLearned', icon: <Brain className="w-4 h-4" />, table: 'rdi.lessons_learned', statKey: 'lessons_learned', descriptionKey: 'concilioV27.lessonsLearnedDesc' },
    { id: '#40', nameKey: 'concilioV27.assetLifecycle', icon: <Archive className="w-4 h-4" />, table: 'master.asset_lifecycle', statKey: 'asset_lifecycle', descriptionKey: 'concilioV27.assetLifecycleDesc' },
    { id: '#41', nameKey: 'concilioV27.aiBlackbox', icon: <Brain className="w-4 h-4" />, table: 'ai.explainability_log', statKey: 'ai_explanations', descriptionKey: 'concilioV27.aiBlackboxDesc' },
  ]
}

// -- Component -----------------------------------------------------------

export default function ConcilioV27Dashboard() {
  const { t } = useTranslation()
  const [data, setData] = useState<DashboardData | null>(null)
  const [lessons, setLessons] = useState<LessonLearned[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [expandedVerdict, setExpandedVerdict] = useState<string | null>(null)

  const fetchData = useCallback(async () => {
    setLoading(true)
    setError(null)
    try {
      const [dashRes, lessonsRes] = await Promise.all([
        api.get('/concilio/dashboard'),
        api.get('/concilio/lessons-learned?limit=5'),
      ])
      setData(dashRes.data)
      setLessons(lessonsRes.data?.data || [])
    } catch (err) {
      setError(getErrorMessage(err))
    } finally {
      setLoading(false)
    }
  }, [])

  useEffect(() => { fetchData() }, [fetchData])

  if (loading) {
    return (
      <div className="flex items-center justify-center h-64">
        <RefreshCw className="w-6 h-6 animate-spin text-paver-blue" />
        <span className="ml-2 text-gray-600">{t('concilioV27.loading')}</span>
      </div>
    )
  }

  if (error) {
    return (
      <div className="bg-red-50 border border-red-200 rounded-lg p-4 m-4">
        <AlertTriangle className="inline w-5 h-5 text-red-600 mr-2" />
        <span className="text-red-700">{error}</span>
        <button onClick={fetchData} className="ml-4 text-sm underline text-red-600">{t('common.retry')}</button>
      </div>
    )
  }

  const stats = data?.stats
  const dictCoverage = stats
    ? Math.round(((stats.data_dictionary_documented || 0) / Math.max(stats.data_dictionary_total, 1)) * 100)
    : 0

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-2xl font-bold text-gray-900 flex items-center gap-2">
            <Shield className="w-7 h-7 text-paver-blue" />
            {t('concilioV27.title')}
          </h1>
          <p className="text-sm text-gray-600 dark:text-gray-300 mt-1">
            {t('concilioV27.complianceStatus')}: {data?.verdict_count} verdicts | {t('concilioV27.migration')} {data?.migration}
          </p>
        </div>
        <button
          onClick={fetchData}
          className="flex items-center gap-1 px-3 py-2 text-sm bg-paver-blue text-white rounded-lg hover:bg-blue-700"
        >
          <RefreshCw className="w-4 h-4" /> {t('common.refresh')}
        </button>
      </div>

      {/* Summary Cards */}
      <div className="grid grid-cols-2 md:grid-cols-4 gap-4">
        <SummaryCard
          title={t('concilioV27.newTables')}
          value={data?.tables_created || 0}
          icon={<Database className="w-5 h-5 text-blue-600" />}
          color="blue"
        />
        <SummaryCard
          title={t('concilioV27.columns')}
          value={data?.columns_added || 0}
          icon={<Layers className="w-5 h-5 text-green-600" />}
          color="green"
        />
        <SummaryCard
          title={t('concilioV27.views')}
          value={data?.views_created || 0}
          icon={<FileText className="w-5 h-5 text-purple-600" />}
          color="purple"
        />
        <SummaryCard
          title={t('concilioV27.dictCoverage')}
          value={`${dictCoverage}%`}
          icon={<BookOpen className="w-5 h-5 text-amber-600" />}
          color="amber"
        />
      </div>

      {/* Operational Stats */}
      <div className="grid grid-cols-2 md:grid-cols-4 lg:grid-cols-5 gap-3">
        <StatChip label={t('concilioV27.triggersDoc')} value={stats?.triggers_documented || 0} />
        <StatChip label={t('concilioV27.activeSchemas')} value={stats?.active_schemas || 0} />
        <StatChip label={t('concilioV27.pgoAchievements')} value={stats?.pgo_achievements || 0} />
        <StatChip label={t('concilioV27.lessons')} value={stats?.lessons_learned || 0} />
        <StatChip label={t('concilioV27.pressCurves')} value={stats?.press_curves || 0} />
      </div>

      {/* Verdicts Grid */}
      <div>
        <h2 className="text-lg font-semibold text-gray-800 mb-3 flex items-center gap-2">
          <CheckCircle className="w-5 h-5 text-green-600" />
          {t('concilioV27.verdicts')}
        </h2>
        <div className="space-y-2">
          {getVerdicts(t).map((v) => {
            const isExpanded = expandedVerdict === v.id
            const count = v.statKey && stats ? stats[v.statKey] : null
            return (
              <div key={v.id} className="bg-white border rounded-lg shadow-sm">
                <button
                  onClick={() => setExpandedVerdict(isExpanded ? null : v.id)}
                  className="w-full flex items-center justify-between px-4 py-3 text-left hover:bg-gray-50"
                >
                  <div className="flex items-center gap-3">
                    <span className="text-xs font-mono bg-paver-blue text-white px-2 py-0.5 rounded">
                      {v.id}
                    </span>
                    <span className="text-gray-600 dark:text-gray-300">{v.icon}</span>
                    <span className="font-medium text-gray-900">{t(v.nameKey)}</span>
                    {count !== null && (
                      <span className="text-xs bg-gray-100 text-gray-600 px-2 py-0.5 rounded-full">
                        {count} {t('common.records')}
                      </span>
                    )}
                  </div>
                  <div className="flex items-center gap-2">
                    <CheckCircle className="w-4 h-4 text-green-500" />
                    {isExpanded ? <ChevronDown className="w-4 h-4" /> : <ChevronRight className="w-4 h-4" />}
                  </div>
                </button>
                {isExpanded && (
                  <div className="px-4 pb-3 text-sm text-gray-600 border-t">
                    <p className="mt-2">{t(v.descriptionKey)}</p>
                    <p className="mt-1 text-xs text-gray-500 dark:text-gray-400 font-mono">{v.table}</p>
                  </div>
                )}
              </div>
            )
          })}
        </div>
      </div>

      {/* Recent Lessons Learned */}
      {lessons.length > 0 && (
        <div>
          <h2 className="text-lg font-semibold text-gray-800 mb-3 flex items-center gap-2">
            <Brain className="w-5 h-5 text-indigo-600" />
            {t('concilioV27.recentLessons')}
          </h2>
          <div className="bg-white border rounded-lg shadow-sm divide-y">
            {lessons.map((ll) => (
              <div key={ll.id} className="px-4 py-3 flex items-center justify-between">
                <div>
                  <p className="font-medium text-gray-900">{ll.title}</p>
                  <p className="text-xs text-gray-600 dark:text-gray-300">
                    {ll.category} | {ll.source_type} | {ll.author_name}
                  </p>
                </div>
                <span className={`text-xs px-2 py-0.5 rounded-full ${
                  ll.impact_level === 'CRITICAL' ? 'bg-red-100 text-red-700' :
                  ll.impact_level === 'HIGH' ? 'bg-orange-100 text-orange-700' :
                  ll.impact_level === 'MEDIUM' ? 'bg-yellow-100 text-yellow-700' :
                  'bg-gray-100 text-gray-600'
                }`}>
                  {ll.impact_level}
                </span>
              </div>
            ))}
          </div>
        </div>
      )}
    </div>
  )
}

// -- Sub-components ------------------------------------------------------

function SummaryCard({ title, value, icon, color }: {
  title: string; value: number | string; icon: React.ReactNode; color: string
}) {
  const bgMap: Record<string, string> = {
    blue: 'bg-blue-50 border-blue-200',
    green: 'bg-green-50 border-green-200',
    purple: 'bg-purple-50 border-purple-200',
    amber: 'bg-amber-50 border-amber-200',
  }
  return (
    <div className={`rounded-lg border p-4 ${bgMap[color] || 'bg-gray-50 border-gray-200'}`}>
      <div className="flex items-center gap-2 mb-1">{icon}<span className="text-sm text-gray-600">{title}</span></div>
      <p className="text-2xl font-bold text-gray-900">{value}</p>
    </div>
  )
}

function StatChip({ label, value }: { label: string; value: number }) {
  return (
    <div className="bg-white border rounded-lg px-3 py-2 text-center">
      <p className="text-xs text-gray-600 dark:text-gray-300">{label}</p>
      <p className="text-lg font-semibold text-gray-800">{value}</p>
    </div>
  )
}
