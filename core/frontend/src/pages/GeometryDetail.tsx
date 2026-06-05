/**
 * GeometryDetail — PaverBD (M-082)
 *
 * Detalle de un analisis geometrico con sistema de Feature Learning.
 * Los expertos matriceros pueden validar/corregir las clasificaciones
 * automaticas para que el sistema aprenda.
 *
 * Tabs:
 *   - Resumen: metricas del analisis (bbox, volumen, topologia)
 *   - Features: lista de features detectados con predicciones + Validación
 *   - Reglas: reglas de clasificacion activas con stats
 *   - Aprendizaje: metricas de como el sistema mejora
 */
import { useState } from 'react'
import { useParams } from 'react-router-dom'
import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query'
import { geometryApi } from '../services/api'
import {
  Box, Eye, Brain, CheckCircle, XCircle, Edit3, ChevronDown,
  BarChart3, Target, Layers, Activity
} from 'lucide-react'
import { useTranslation } from 'react-i18next'

type Tab = 'summary' | 'features' | 'rules' | 'learning'

const FEATURE_TYPES = [
  'agujero_pasador', 'agujero_tornillo', 'agujero_expulsor', 'agujero_guia_banda',
  'agujero_refrigeracion', 'agujero_sensor', 'agujero_generico',
  'alojamiento_muelle', 'alojamiento_nitro', 'alojamiento_casquillo',
  'corte_exterior', 'corte_interior', 'corte_notch',
  'doblado', 'embuticion', 'acunado', 'estampado_relieve',
  'superficie_pisador', 'superficie_guia_banda', 'superficie_apoyo',
  'radio_entrada', 'radio_matriz', 'chaflan',
  'ranura_t', 'ranura_guia', 'canal_refrigeracion',
  'rosca', 'avellanado', 'centrado',
  'otro',
] as const

const FEATURE_LABELS: Record<string, string> = {
  agujero_pasador: 'Agujero pasador guia',
  agujero_tornillo: 'Agujero tornillo',
  agujero_expulsor: 'Agujero expulsor',
  agujero_guia_banda: 'Agujero guia banda',
  agujero_refrigeracion: 'Agujero refrigeracion',
  agujero_sensor: 'Agujero sensor',
  agujero_generico: 'Agujero generico',
  alojamiento_muelle: 'Alojamiento muelle',
  alojamiento_nitro: 'Alojamiento nitrogeno',
  alojamiento_casquillo: 'Alojamiento casquillo',
  corte_exterior: 'Corte exterior',
  corte_interior: 'Corte interior',
  corte_notch: 'Corte notch',
  doblado: 'Doblado',
  embuticion: 'Embuticion',
  acunado: 'Acunado',
  estampado_relieve: 'Estampado relieve',
  superficie_pisador: 'Superficie pisador',
  superficie_guia_banda: 'Superficie guia banda',
  superficie_apoyo: 'Superficie apoyo',
  radio_entrada: 'Radio de entrada',
  radio_matriz: 'Radio de matriz',
  chaflan: 'Chaflan',
  ranura_t: 'Ranura T',
  ranura_guia: 'Ranura guia',
  canal_refrigeracion: 'Canal refrigeracion',
  rosca: 'Rosca',
  avellanado: 'Avellanado',
  centrado: 'Centrado',
  otro: 'Otro',
}

function confidenceColor(c: number | null): string {
  if (!c) return 'text-gray-500 dark:text-gray-400'
  if (c >= 0.85) return 'text-green-600'
  if (c >= 0.70) return 'text-yellow-600'
  return 'text-red-500'
}

function confidenceBg(c: number | null): string {
  if (!c) return 'bg-gray-100'
  if (c >= 0.85) return 'bg-green-50 border-green-200'
  if (c >= 0.70) return 'bg-yellow-50 border-yellow-200'
  return 'bg-red-50 border-red-200'
}

function statusBadge(s: string, t: (key: string) => string) {
  switch (s) {
    case 'confirmed': return <span className="px-2 py-0.5 text-xs font-medium rounded-full bg-green-100 text-green-700">{t('geometryDetail.confirmed')}</span>
    case 'corrected': return <span className="px-2 py-0.5 text-xs font-medium rounded-full bg-orange-100 text-orange-700">{t('geometryDetail.corrected')}</span>
    case 'rejected': return <span className="px-2 py-0.5 text-xs font-medium rounded-full bg-red-100 text-red-700">{t('geometryDetail.rejected')}</span>
    default: return <span className="px-2 py-0.5 text-xs font-medium rounded-full bg-blue-100 text-blue-700">{t('geometryDetail.pending')}</span>
  }
}

// ── Feature Card ─────────────────────────────────────────────────────────────

interface FeatureCardProps {
  feature: Record<string, unknown>
  onValidate: (id: string, type: string, notes?: string) => void
  isValidating: boolean
}

function FeatureCard({ feature, onValidate, isValidating }: FeatureCardProps) {
  const { t } = useTranslation()
  const [showCorrect, setShowCorrect] = useState(false)
  const [selectedType, setSelectedType] = useState('')
  const [notes, setNotes] = useState('')

  const id = feature.id as string
  const idx = feature.feature_index as number
  const surface = feature.surface_type as string
  const diameter = feature.diameter_mm as number | null
  const depth = feature.depth_mm as number | null
  const isThrough = feature.is_through as boolean | null
  const predicted = feature.predicted_feature_type as string | null
  const confidence = feature.predicted_confidence as number | null
  const status = feature.validation_status as string
  const ruleName = feature.matched_rule_name as string | null
  const validated = feature.validated_feature_type as string | null

  const isValidated = status !== 'pending'

  // Build description line
  const parts: string[] = []
  if (surface) parts.push(surface.charAt(0).toUpperCase() + surface.slice(1))
  if (diameter) parts.push(`O${diameter}mm`)
  if (depth) parts.push(`${t('geometryDetail.depth')}. ${depth}mm`)
  if (isThrough === true) parts.push(t('geometryDetail.through'))
  if (isThrough === false) parts.push(t('geometryDetail.blind'))
  const desc = parts.join(' / ')

  return (
    <div className={`border rounded-lg p-4 ${confidenceBg(isValidated ? 1.0 : confidence)}`}>
      <div className="flex items-start justify-between gap-3">
        <div className="flex-1 min-w-0">
          <div className="flex items-center gap-2 mb-1">
            <span className="font-mono text-xs text-gray-600 dark:text-gray-300">#{idx}</span>
            <span className="font-medium text-sm text-gray-900">{desc}</span>
            {statusBadge(status, t)}
          </div>

          {predicted && (
            <div className="flex items-center gap-2 mt-1.5">
              <Brain size={14} className={confidenceColor(confidence)} />
              <span className="text-sm">
                <span className="font-medium">{FEATURE_LABELS[predicted] || predicted}</span>
                {confidence !== null && (
                  <span className={`ml-1 ${confidenceColor(confidence)}`}>
                    ({Math.round(confidence * 100)}%)
                  </span>
                )}
              </span>
              {ruleName && (
                <span className="text-xs text-gray-500 dark:text-gray-400 truncate max-w-[200px]" title={ruleName}>
                  {t('geometryDetail.via')} {ruleName}
                </span>
              )}
            </div>
          )}

          {isValidated && validated && (
            <div className="flex items-center gap-2 mt-1 text-sm">
              <CheckCircle size={14} className="text-green-600" />
              <span className="text-green-700 font-medium">
                {FEATURE_LABELS[validated] || validated}
              </span>
            </div>
          )}
        </div>

        {/* Validation buttons */}
        {!isValidated && (
          <div className="flex flex-col gap-1.5 flex-shrink-0">
            <button
              onClick={() => onValidate(id, predicted || 'otro')}
              disabled={isValidating}
              className="flex items-center gap-1 px-3 py-1.5 text-xs font-medium rounded-md bg-green-600 text-white hover:bg-green-700 disabled:opacity-50"
              title={t('geometryDetail.confirmPrediction')}
            >
              <CheckCircle size={13} /> {t('geometryDetail.confirm')}
            </button>
            <button
              onClick={() => setShowCorrect(!showCorrect)}
              className="flex items-center gap-1 px-3 py-1.5 text-xs font-medium rounded-md bg-orange-500 text-white hover:bg-orange-600"
              title={t('geometryDetail.correctClassification')}
            >
              <Edit3 size={13} /> {t('geometryDetail.correct')}
            </button>
            <button
              onClick={() => onValidate(id, 'otro', t('geometryDetail.rejectedByExpert'))}
              disabled={isValidating}
              className="flex items-center gap-1 px-3 py-1.5 text-xs font-medium rounded-md bg-red-500 text-white hover:bg-red-600 disabled:opacity-50"
              title={t('geometryDetail.reject')}
            >
              <XCircle size={13} /> {t('geometryDetail.reject')}
            </button>
          </div>
        )}
      </div>

      {/* Correction dropdown */}
      {showCorrect && !isValidated && (
        <div className="mt-3 pt-3 border-t border-gray-200 space-y-2">
          <div className="flex items-center gap-2">
            <label className="text-xs font-medium text-gray-600 w-24">{t('geometryDetail.correctType')}:</label>
            <div className="relative flex-1">
              <select
                value={selectedType}
                onChange={(e) => setSelectedType(e.target.value)}
                className="w-full text-sm border border-gray-300 rounded-md px-2 py-1.5 appearance-none pr-8 bg-white"
              >
                <option value="">-- {t('geometryDetail.selectType')} --</option>
                {FEATURE_TYPES.map(ft => (
                  <option key={ft} value={ft}>{FEATURE_LABELS[ft] || ft}</option>
                ))}
              </select>
              <ChevronDown size={14} className="absolute right-2 top-2 text-gray-500 dark:text-gray-400 pointer-events-none" />
            </div>
          </div>
          <div className="flex items-center gap-2">
            <label className="text-xs font-medium text-gray-600 w-24">{t('geometryDetail.notes')}:</label>
            <input
              type="text"
              value={notes}
              onChange={(e) => setNotes(e.target.value)}
              placeholder={t('geometryDetail.optionalComment')}
              className="flex-1 text-sm border border-gray-300 rounded-md px-2 py-1.5"
            />
          </div>
          <div className="flex justify-end">
            <button
              onClick={() => {
                if (selectedType) {
                  onValidate(id, selectedType, notes || undefined)
                  setShowCorrect(false)
                  setSelectedType('')
                  setNotes('')
                }
              }}
              disabled={!selectedType || isValidating}
              className="px-3 py-1.5 text-xs font-medium rounded-md bg-indigo-600 text-white hover:bg-indigo-700 disabled:opacity-50"
            >
              {t('geometryDetail.applyCorrection')}
            </button>
          </div>
        </div>
      )}
    </div>
  )
}

// ── Main Page ────────────────────────────────────────────────────────────────

export default function GeometryDetail() {
  const { t } = useTranslation()
  const { id } = useParams<{ id: string }>()
  const [tab, setTab] = useState<Tab>('features')
  const queryClient = useQueryClient()

  const analysis = useQuery({
    queryKey: ['geometry-analysis', id],
    queryFn: () => geometryApi.analysisDetail(id!),
    enabled: !!id,
  })

  const features = useQuery({
    queryKey: ['geometry-features', id],
    queryFn: () => geometryApi.features(id!),
    enabled: !!id && tab === 'features',
  })

  const rules = useQuery({
    queryKey: ['geometry-rules'],
    queryFn: () => geometryApi.rules(),
    enabled: tab === 'rules',
  })

  const learning = useQuery({
    queryKey: ['geometry-learning'],
    queryFn: () => geometryApi.learningStats(),
    enabled: tab === 'learning',
  })

  const validateMutation = useMutation({
    mutationFn: ({ featureId, type, notes }: { featureId: string; type: string; notes?: string }) =>
      geometryApi.validateFeature(featureId, {
        validated_feature_type: type,
        expert_notes: notes,
      }),
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['geometry-features', id] })
      queryClient.invalidateQueries({ queryKey: ['geometry-learning'] })
      queryClient.invalidateQueries({ queryKey: ['geometry-rules'] })
    },
  })

  const handleValidate = (featureId: string, type: string, notes?: string) => {
    validateMutation.mutate({ featureId, type, notes })
  }

  const a = analysis.data?.analysis || {}

  const tabs: { key: Tab; label: string; icon: React.ReactNode }[] = [
    { key: 'summary', label: t('geometryDetail.summary'), icon: <Box size={16} /> },
    { key: 'features', label: `${t('geometryDetail.features')}${features.data ? ` (${features.data.total})` : ''}`, icon: <Layers size={16} /> },
    { key: 'rules', label: t('geometryDetail.rules'), icon: <Target size={16} /> },
    { key: 'learning', label: t('geometryDetail.learning'), icon: <Activity size={16} /> },
  ]

  return (
    <div className="space-y-4">
      <div className="flex items-center gap-3">
        <Eye className="text-indigo-600" size={28} />
        <div>
          <h1 className="text-2xl font-bold text-gray-900">
            {t('geometryDetail.title')}
          </h1>
          <p className="text-sm text-gray-600 dark:text-gray-300">
            {a.source_file_name || t('geometryDetail.loading')} &mdash; {t('geometryDetail.featureLearning')} (M-082)
          </p>
        </div>
      </div>

      {/* Tabs */}
      <div className="flex flex-wrap gap-1 border-b">
        {tabs.map(t => (
          <button key={t.key} onClick={() => setTab(t.key)}
            className={`flex items-center gap-1.5 px-3 py-2 text-sm font-medium rounded-t-lg transition-colors ${
              tab === t.key ? 'bg-indigo-50 text-indigo-700 border-b-2 border-indigo-600' : 'text-gray-600 dark:text-gray-300 hover:text-gray-700'
            }`}
          >
            {t.icon} {t.label}
          </button>
        ))}
      </div>

      {/* ── TAB: Summary ── */}
      {tab === 'summary' && (
        <div className="grid grid-cols-2 md:grid-cols-4 gap-4">
          {[
            { label: t('geometryDetail.file'), value: a.source_file_name },
            { label: t('geometryDetail.format'), value: a.file_format?.toUpperCase() },
            { label: t('geometryDetail.engine'), value: a.analysis_engine },
            { label: t('geometryDetail.status'), value: a.analysis_status },
            { label: t('geometryDetail.bboxLength'), value: a.bbox_length_mm ? `${a.bbox_length_mm} mm` : '-' },
            { label: t('geometryDetail.bboxWidth'), value: a.bbox_width_mm ? `${a.bbox_width_mm} mm` : '-' },
            { label: t('geometryDetail.bboxHeight'), value: a.bbox_height_mm ? `${a.bbox_height_mm} mm` : '-' },
            { label: t('geometryDetail.volume'), value: a.total_volume_mm3 ? `${Number(a.total_volume_mm3).toLocaleString()} mm3` : '-' },
            { label: t('geometryDetail.area'), value: a.total_surface_area_mm2 ? `${Number(a.total_surface_area_mm2).toLocaleString()} mm2` : '-' },
            { label: t('geometryDetail.faces'), value: a.num_faces },
            { label: t('geometryDetail.edges'), value: a.num_edges },
            { label: t('geometryDetail.holes'), value: a.num_holes },
          ].map((item, i) => (
            <div key={i} className="bg-white rounded-lg border p-3">
              <p className="text-xs text-gray-600 dark:text-gray-300">{item.label}</p>
              <p className="text-sm font-semibold text-gray-900 mt-0.5">{item.value ?? '-'}</p>
            </div>
          ))}
          {a.ai_description && (
            <div className="col-span-full bg-indigo-50 rounded-lg border border-indigo-200 p-3">
              <p className="text-xs text-indigo-500 font-medium">{t('geometryDetail.aiDescription')}</p>
              <p className="text-sm text-gray-800 mt-1">{a.ai_description}</p>
            </div>
          )}
        </div>
      )}

      {/* ── TAB: Features ── */}
      {tab === 'features' && (
        <div className="space-y-3">
          {features.isLoading && <p className="text-sm text-gray-600 dark:text-gray-300">{t('geometryDetail.loadingFeatures')}</p>}
          {features.data && features.data.total === 0 && (
            <div className="text-center py-8 text-gray-500 dark:text-gray-400">
              <Layers size={40} className="mx-auto mb-2 opacity-40" />
              <p>{t('geometryDetail.noFeaturesDetected')}</p>
              <p className="text-xs mt-1">{t('geometryDetail.cadqueryHint')}</p>
            </div>
          )}

          {features.data && features.data.total > 0 && (
            <>
              {/* Stats bar */}
              <div className="flex items-center gap-4 bg-white rounded-lg border p-3">
                <div className="text-center">
                  <p className="text-lg font-bold text-gray-900">{features.data.total}</p>
                  <p className="text-xs text-gray-600 dark:text-gray-300">{t('geometryDetail.total')}</p>
                </div>
                <div className="text-center">
                  <p className="text-lg font-bold text-blue-600">{features.data.pending}</p>
                  <p className="text-xs text-gray-600 dark:text-gray-300">{t('geometryDetail.pending')}</p>
                </div>
                <div className="text-center">
                  <p className="text-lg font-bold text-green-600">{features.data.confirmed}</p>
                  <p className="text-xs text-gray-600 dark:text-gray-300">{t('geometryDetail.confirmed')}</p>
                </div>
                <div className="text-center">
                  <p className="text-lg font-bold text-orange-600">{features.data.corrected}</p>
                  <p className="text-xs text-gray-600 dark:text-gray-300">{t('geometryDetail.corrected')}</p>
                </div>
              </div>

              {/* Feature cards */}
              <div className="space-y-2">
                {(features.data.features as Record<string, unknown>[]).map((f) => (
                  <FeatureCard
                    key={f.id as string}
                    feature={f}
                    onValidate={handleValidate}
                    isValidating={validateMutation.isPending}
                  />
                ))}
              </div>
            </>
          )}
        </div>
      )}

      {/* ── TAB: Rules ── */}
      {tab === 'rules' && (
        <div className="space-y-3">
          {rules.isLoading && <p className="text-sm text-gray-600 dark:text-gray-300">{t('geometryDetail.loadingRules')}</p>}
          {rules.data && (
            <div className="overflow-x-auto">
              <table className="min-w-full text-sm">
                <thead>
                  <tr className="bg-gray-50 text-left text-xs font-medium text-gray-600 dark:text-gray-300 uppercase">
                    <th className="px-3 py-2">{t('geometryDetail.priority')}</th>
                    <th className="px-3 py-2">{t('geometryDetail.rule')}</th>
                    <th className="px-3 py-2">{t('geometryDetail.type')}</th>
                    <th className="px-3 py-2">{t('geometryDetail.surface')}</th>
                    <th className="px-3 py-2">{t('geometryDetail.diameter')}</th>
                    <th className="px-3 py-2">{t('geometryDetail.threshold')}</th>
                    <th className="px-3 py-2">{t('geometryDetail.matches')}</th>
                    <th className="px-3 py-2">{t('geometryDetail.accuracy')}</th>
                  </tr>
                </thead>
                <tbody className="divide-y">
                  {(rules.data.rules as Record<string, unknown>[]).map((r) => (
                    <tr key={r.id as string} className="hover:bg-gray-50">
                      <td className="px-3 py-2 font-mono text-xs">{r.priority as number}</td>
                      <td className="px-3 py-2 font-medium">{r.rule_name as string}</td>
                      <td className="px-3 py-2">
                        <span className="px-2 py-0.5 text-xs rounded-full bg-indigo-100 text-indigo-700">
                          {FEATURE_LABELS[r.feature_type as string] || (r.feature_type as string)}
                        </span>
                      </td>
                      <td className="px-3 py-2 text-gray-600 dark:text-gray-300">{(r.surface_type as string) || '-'}</td>
                      <td className="px-3 py-2 text-gray-600 dark:text-gray-300">
                        {r.min_diameter_mm != null ? `${r.min_diameter_mm}-${r.max_diameter_mm}mm` : '-'}
                      </td>
                      <td className="px-3 py-2">{Math.round((r.confidence_threshold as number) * 100)}%</td>
                      <td className="px-3 py-2">{r.times_matched as number}</td>
                      <td className="px-3 py-2">
                        <span className={`font-medium ${
                          (r.accuracy_pct as number) >= 90 ? 'text-green-600' :
                          (r.accuracy_pct as number) >= 70 ? 'text-yellow-600' : 'text-gray-500 dark:text-gray-400'
                        }`}>
                          {r.times_matched as number > 0 ? `${r.accuracy_pct}%` : '-'}
                        </span>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </div>
      )}

      {/* ── TAB: Learning ── */}
      {tab === 'learning' && (
        <div className="space-y-4">
          {learning.isLoading && <p className="text-sm text-gray-600 dark:text-gray-300">{t('geometryDetail.loadingStats')}</p>}
          {learning.data && (
            <>
              {/* Overall stats */}
              <div className="grid grid-cols-2 md:grid-cols-5 gap-4">
                {[
                  { label: t('geometryDetail.totalFeatures'), value: learning.data.overall?.total_features, color: 'text-gray-900' },
                  { label: t('geometryDetail.confirmed'), value: learning.data.overall?.confirmed, color: 'text-green-600' },
                  { label: t('geometryDetail.corrected'), value: learning.data.overall?.corrected, color: 'text-orange-600' },
                  { label: t('geometryDetail.pending'), value: learning.data.overall?.pending, color: 'text-blue-600' },
                  { label: t('geometryDetail.overallAccuracy'), value: learning.data.overall?.overall_accuracy_pct ? `${learning.data.overall.overall_accuracy_pct}%` : '-', color: 'text-indigo-600' },
                ].map((s, i) => (
                  <div key={i} className="bg-white rounded-lg border p-3 text-center">
                    <p className={`text-2xl font-bold ${s.color}`}>{s.value ?? 0}</p>
                    <p className="text-xs text-gray-600 dark:text-gray-300 mt-1">{s.label}</p>
                  </div>
                ))}
              </div>

              {/* Accuracy by type */}
              {learning.data.accuracy_by_type?.length > 0 && (
                <div className="bg-white rounded-lg border p-4">
                  <h3 className="text-sm font-semibold text-gray-700 mb-3 flex items-center gap-2">
                    <BarChart3 size={16} /> {t('geometryDetail.accuracyByType')}
                  </h3>
                  <div className="space-y-2">
                    {(learning.data.accuracy_by_type as Record<string, unknown>[]).map((row, i: number) => {
                      const total = (row.confirmed as number) + (row.corrected as number)
                      const acc = total > 0 ? Math.round((row.confirmed as number) / total * 100) : 0
                      return (
                        <div key={i} className="flex items-center gap-3">
                          <span className="text-xs w-40 truncate text-gray-600">
                            {FEATURE_LABELS[row.predicted_feature_type as string] || (row.predicted_feature_type as string)}
                          </span>
                          <div className="flex-1 bg-gray-100 rounded-full h-4 relative">
                            <div
                              className={`h-4 rounded-full ${acc >= 85 ? 'bg-green-500' : acc >= 70 ? 'bg-yellow-500' : 'bg-red-400'}`}
                              style={{ width: `${acc}%` }}
                            />
                          </div>
                          <span className="text-xs font-mono w-12 text-right">{acc}%</span>
                          <span className="text-xs text-gray-500 dark:text-gray-400 w-10 text-right">({row.total as number})</span>
                        </div>
                      )
                    })}
                  </div>
                </div>
              )}

              {/* Recent events */}
              {learning.data.recent_events?.length > 0 && (
                <div className="bg-white rounded-lg border p-4">
                  <h3 className="text-sm font-semibold text-gray-700 mb-3">{t('geometryDetail.recentEvents')}</h3>
                  <div className="space-y-1.5">
                    {(learning.data.recent_events as Record<string, unknown>[]).map((e, i: number) => (
                      <div key={i} className="flex items-center gap-2 text-xs text-gray-600">
                        <span className="px-1.5 py-0.5 rounded bg-gray-100 font-mono">{e.event_type as string}</span>
                        <span className="flex-1 truncate">{(e.details as string)?.slice(0, 100) || '-'}</span>
                        <span className="text-gray-500 dark:text-gray-400">{new Date(e.created_at as string).toLocaleString()}</span>
                      </div>
                    ))}
                  </div>
                </div>
              )}
            </>
          )}
        </div>
      )}
    </div>
  )
}
