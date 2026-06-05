import { useState, useRef, useCallback, useEffect } from 'react'
import { useTranslation } from 'react-i18next'
import { useParams, useNavigate } from 'react-router-dom'
import { normalizeApiList } from '../utils/normalizeApiList'
import { Check, AlertTriangle, Sparkles, Layers, Edit2, Image, Upload, Gauge, Target, Weight, Zap, CircleDot, Factory, Clock, DollarSign, BarChart3 } from 'lucide-react'
import { PageHeader } from '../components/ui/PageHeader'
import { Button, Badge } from '../components/ui'
import { EmptyDropdownNotice } from '../components/ui/EmptyDropdownNotice'
import EntityLink from '../components/ui/EntityLink'
import { useStripDesign, useApproveStripDesign, useSetStripDesignQuality, useStripDesignsSimilar, useStampingMaterials, useStripAnalysis, useAnalyzeStrip } from '../hooks/useApi'
import { engineeringWorkflowApi } from '../services/api'
import { usePermissions } from '../hooks/usePermissions'

const getTabLabels = (t: any) => ({
  design: t('stripDesign.design', 'Diseño'),
  stages: t('stripDesign.stages', 'Etapas'),
  efficiency: t('stripDesign.efficiency', 'Eficiencia'),
  quality: t('stripDesign.quality', 'Calidad'),
  analyzer: t('stripDesign.analyzer', 'Analyzer'),
  ai: t('stripDesign.ai', 'IA')
})

const getTabList = () => ['design', 'stages', 'efficiency', 'quality', 'analyzer', 'ai'] as const
type TabKey = ReturnType<typeof getTabList>[number]

interface StripDesignData {
  die_id: string
  die_number: string
  design_version: number
  status: string
  quality_outcome: string
  quality_notes: string | null
  empresa: string | null
  strip_image_path: string | null
  product_id: string | null
  product_name: string | null
  product_code: string | null
  material_grade: string | null
  material_thickness_mm: number | null
  num_stages: number | null
  strip_width_mm: number | null
  progression_mm: number | null
  parts_per_stroke: number | null
  press_force_kn: number | null
  press_speed_spm: number | null
  disenador: string | null
  design_rationale: string | null
  stages_json: string | null
  pilots_json: string | null
  problems_detected: string | null
  material_utilization_pct: number | null
  scrap_pct: number | null
  strip_study_id: string | null
}

interface StampingMaterial {
  code: string
  name: string
  tensile_rm_mpa: number
  yield_re_mpa: number
  shear_tau_mpa: number
  elongation_pct: number
}

interface HoleDetail {
  type: string
  diameter_mm: number
  position?: { x: number; y: number; z: number }
}

interface StripAnalysisResult {
  analysis_status: string
  error?: string
  strip_length_mm: number
  strip_width_mm: number
  strip_height_mm: number
  holes?: {
    total: number
    pilots: number
    piercing: number
    details: HoleDetail[]
  }
  progression_estimated_mm?: number
  num_stations_estimated?: number
  num_faces: number
  num_edges: number
  volume_mm3: number
  surface_area_mm2: number
  force_breakdown?: ForceBreakdown
  recommended_press_tn?: number
  total_force_kn?: number
  required_press_tonnage?: number
  material_utilization_pct?: number
  scrap_pct?: number
  weight_per_piece_g?: number
  face_stats?: {
    planar: number
    cylindrical: number
    other: number
  }
  has_embossing?: boolean
  unique_hole_diameters_mm?: number[]
}

interface ForceBreakdown {
  cutting_kn: number
  hole_cutting_kn: number
  drawing_kn: number
  stripper_kn: number
  total_kn: number
  subtotal_kn: number
  safety_margin_pct: number
  tonnage: number
}

const qualityColors: Record<string, string> = {
  pendiente: 'bg-gray-100 text-gray-700 dark:bg-gray-700 dark:text-gray-300',
  ok: 'bg-green-100 text-green-800 dark:bg-green-900/40 dark:text-green-300',
  con_problemas: 'bg-yellow-100 text-yellow-800 dark:bg-yellow-900/40 dark:text-yellow-300',
  rediseniado: 'bg-red-100 text-red-800 dark:bg-red-900/40 dark:text-red-300',
}

export default function StripDesignDetail() {
  const { t } = useTranslation()
  const { id } = useParams<{ id: string }>()
  const navigate = useNavigate()
  const { canWrite } = usePermissions()
  const tabLabels = getTabLabels(t)
  const tabList = getTabList()
  const [tab, setTab] = useState<TabKey>(tabList[0])
  const [qualityForm, setQualityForm] = useState({ quality_outcome: '', quality_notes: '', problems_detected: '' })

  const { data: sd, isLoading } = useStripDesign(id || '')
  const approveMut = useApproveStripDesign()
  const qualityMut = useSetStripDesignQuality()

  const design = sd as StripDesignData | undefined

  // Buscar similares para la tab IA
  const { data: similarData } = useStripDesignsSimilar(
    design ? {
      material_grade: String(design.material_grade || ''),
      thickness_mm: Number(design.material_thickness_mm || 0),
      num_stages: Number(design.num_stages || 0),
    } : undefined
  )
  const similarItems = (similarData as { items: Record<string, unknown>[] })?.items || []

  if (isLoading) {
    return (
      <div className="flex items-center justify-center h-64">
        <div className="animate-spin h-8 w-8 border-4 border-blue-500 border-t-transparent rounded-full" />
      </div>
    )
  }

  if (!design) {
    return <div className="text-center text-gray-500 dark:text-gray-400 py-12">{t('stripDesignDetail.notFound')}</div>
  }

  const stages = (() => {
    try { return JSON.parse(String(design.stages_json || '[]')) as Record<string, unknown>[] }
    catch { return [] }
  })()

  const pilots = (() => {
    try { return JSON.parse(String(design.pilots_json || '[]')) as Record<string, unknown>[] }
    catch { return [] }
  })()

  const problems = (() => {
    try { return JSON.parse(String(design.problems_detected || '[]')) as Record<string, unknown>[] }
    catch { return [] }
  })()

  const qOutcome = String(design.quality_outcome || 'pendiente')

  const handleApprove = () => {
    if (!id) return
    approveMut.mutate(id, {
      onSuccess: () => window.location.reload(),
    })
  }

  const handleSetQuality = () => {
    if (!id || !qualityForm.quality_outcome) return
    qualityMut.mutate({ id, data: qualityForm }, {
      onSuccess: () => window.location.reload(),
    })
  }

  return (
    <div className="space-y-4">
      {/* Header */}
      <PageHeader
        backTo="/strip-designs"
        entityType="troquel"
        entityId={design.die_id || undefined}
        imageAlt={String(design.die_number || 'Troquel')}
        imageSize="sm"
        title={
          <h1 className="text-2xl font-bold text-gray-800 dark:text-gray-100">
            Troquel <EntityLink type="die" id={design.die_id} label={String(design.die_number || '')} fallback="" className="text-blue-600 dark:text-blue-400 hover:text-blue-800 dark:hover:text-blue-300" /> — v{String(design.design_version || 1)}
          </h1>
        }
        badges={
          <>
            <Badge value={String(design.status || '')} />
            <span className={`px-2 py-0.5 rounded-full text-xs font-medium ${qualityColors[qOutcome] || ''}`}>
              {qOutcome.replace('_', ' ')}
            </span>
            {design.empresa ? <span className="text-xs text-gray-500 dark:text-gray-400">{String(design.empresa)}</span> : null}
          </>
        }
        actions={
          <div className="flex gap-2">
            {canWrite('gmao') && design.status === 'borrador' && (
              <Button
                icon={<Check size={16} />}
                onClick={handleApprove}
                loading={approveMut.isPending}
                className="bg-green-600 hover:bg-green-700 text-white border-0"
              >
                {t('stripDesign.approve', 'Aprobar')}
              </Button>
            )}
            {canWrite('gmao') && (
              <Button variant="secondary" icon={<Edit2 size={16} />} onClick={() => navigate(`/strip-designs/${id}/edit`)}>
                {t('common.edit', 'Editar')}
              </Button>
            )}
          </div>
        }
      />

      {/* Tabs */}
      <div className="border-b border-gray-200 dark:border-gray-700">
        <nav className="flex gap-0 -mb-px">
          {tabList.map(tabKey => (
            <button
              key={tabKey}
              onClick={() => setTab(tabKey)}
              className={`px-4 py-2.5 text-sm font-medium border-b-2 transition-colors ${
                tab === tabKey
                  ? 'border-paver-blue text-paver-blue dark:border-blue-400 dark:text-blue-400'
                  : 'border-transparent text-gray-500 hover:text-gray-700 dark:text-gray-400 dark:hover:text-gray-200'
              }`}
            >
              {tabLabels[tabKey as TabKey]}
            </button>
          ))}
        </nav>
      </div>

      {/* Tab Content */}
      <div className="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 p-6">
        {tab === 'design' && (
          <div className="space-y-6">
            {/* Imagen del diseno */}
            {design.strip_image_path ? (
              <div className="border dark:border-gray-600 rounded-lg overflow-hidden">
                <img
                  src={`/api/v1/images/${design.strip_image_path}`}
                  alt={t('stripDesignDetail.disenoDeBanda')}
                  className="w-full max-h-96 object-contain bg-gray-50 dark:bg-gray-900"
                />
              </div>
            ) : (
              <div className="flex items-center justify-center h-48 bg-gray-50 dark:bg-gray-900 rounded-lg border-2 border-dashed border-gray-300 dark:border-gray-600">
                <div className="text-center text-gray-500 dark:text-gray-400">
                  <Image size={32} className="mx-auto mb-2" />
                  <p className="text-sm">{t('stripDesign.noImage', 'Sin imagen de diseño')}</p>
                </div>
              </div>
            )}

            {/* Datos principales */}
            <div className="grid grid-cols-2 md:grid-cols-4 gap-4">
              <div className="bg-gray-50 dark:bg-gray-900 rounded-lg p-3">
                <div className="text-xs text-gray-500 dark:text-gray-400 mb-1">{t('stripDesign.die', 'Troquel')}</div>
                <div className="text-sm font-semibold"><EntityLink type="die" id={design.die_id} label={String(design.die_number || '')} fallback="-" /></div>
              </div>
              <div className="bg-gray-50 dark:bg-gray-900 rounded-lg p-3">
                <div className="text-xs text-gray-500 dark:text-gray-400 mb-1">{t('stripDesign.product', 'Producto')}</div>
                <div className="text-sm font-semibold"><EntityLink type="product" id={design.product_id} label={String(design.product_name || design.product_code || '')} fallback="-" /></div>
              </div>
              <InfoCard label={t('stripDesign.material', 'Material')} value={String(design.material_grade || '-')} />
              <InfoCard label={t('stripDesign.thickness', 'Espesor (mm)')} value={design.material_thickness_mm != null ? String(design.material_thickness_mm) : '-'} />
              <InfoCard label={t('stripDesign.numStages', 'N.º Etapas')} value={String(design.num_stages || '-')} />
              <InfoCard label={t('stripDesign.stripWidth', 'Ancho Banda (mm)')} value={design.strip_width_mm != null ? String(design.strip_width_mm) : '-'} />
              <InfoCard label={t('stripDesign.progression', 'Paso (mm)')} value={design.progression_mm != null ? String(design.progression_mm) : '-'} />
              <InfoCard label={t('stripDesign.partsPerStroke', 'Piezas/Golpe')} value={String(design.parts_per_stroke || 1)} />
              <InfoCard label={t('stripDesign.pressForce', 'Fuerza Prensa (kN)')} value={design.press_force_kn != null ? String(design.press_force_kn) : '-'} />
              <InfoCard label={t('stripDesign.speed', 'Velocidad (spm)')} value={design.press_speed_spm != null ? String(design.press_speed_spm) : '-'} />
              <InfoCard label={t('stripDesign.designer', 'Diseñador')} value={String(design.disenador || '-')} />
              <InfoCard label={t('stripDesign.version', 'Versión')} value={String(design.design_version || 1)} />
            </div>

            {/* Notas de diseno */}
            {design.design_rationale && (
              <div>
                <h3 className="text-sm font-semibold text-gray-600 dark:text-gray-400 mb-2">{t('stripDesign.designNotes', 'Notas de Diseño (Know-How)')}</h3>
                <p className="text-sm text-gray-700 dark:text-gray-300 bg-gray-50 dark:bg-gray-900 rounded-lg p-4 whitespace-pre-wrap">
                  {String(design.design_rationale)}
                </p>
              </div>
            )}
          </div>
        )}

        {tab === 'stages' && (
          <div className="space-y-4">
            <h3 className="text-lg font-semibold text-gray-800 dark:text-gray-100">{t('stripDesign.stagesTitle', 'Etapas del Troquel')}</h3>
            {stages.length === 0 ? (
              <p className="text-gray-500 dark:text-gray-400 text-sm">{t('stripDesign.noStages', 'No hay etapas definidas')}</p>
            ) : (
              <div className="overflow-x-auto">
                <table className="min-w-full text-sm">
                  <thead>
                    <tr className="border-b dark:border-gray-600">
                      <th className="text-left py-2 px-3 font-semibold text-gray-600 dark:text-gray-300">{t('stripDesignDetail.stageColumnHeader', 'Etapa')}</th>
                      <th className="text-left py-2 px-3 font-semibold text-gray-600 dark:text-gray-300">{t('stripDesignDetail.operationsColumnHeader', 'Operaciones')}</th>
                      <th className="text-left py-2 px-3 font-semibold text-gray-600 dark:text-gray-300">{t('stripDesignDetail.toolsColumnHeader', 'Herramientas')}</th>
                      <th className="text-right py-2 px-3 font-semibold text-gray-600 dark:text-gray-300">{t('stripDesignDetail.forceColumnHeader', 'Fuerza (kN)')}</th>
                      <th className="text-left py-2 px-3 font-semibold text-gray-600 dark:text-gray-300">{t('stripDesignDetail.notesColumnHeader', 'Notas')}</th>
                    </tr>
                  </thead>
                  <tbody>
                    {stages.map((s, i) => (
                      <tr key={i} className="border-b dark:border-gray-700 hover:bg-gray-50 dark:hover:bg-gray-700/50">
                        <td className="py-2 px-3 font-mono font-semibold">{String(s.stage || i + 1)}</td>
                        <td className="py-2 px-3">
                          <div className="flex flex-wrap gap-1">
                            {normalizeApiList<string>(s.operations).map((op: string, j: number) => (
                              <span key={j} className="px-2 py-0.5 bg-blue-50 dark:bg-blue-900/30 text-blue-700 dark:text-blue-300 rounded text-xs">
                                {op}
                              </span>
                            ))}
                          </div>
                        </td>
                        <td className="py-2 px-3 text-xs text-gray-500 dark:text-gray-400">
                          {Array.isArray(s.tools) ? (s.tools as string[]).join(', ') : '-'}
                        </td>
                        <td className="py-2 px-3 text-right font-mono">{s.forces_kn != null ? String(s.forces_kn) : '-'}</td>
                        <td className="py-2 px-3 text-xs text-gray-500 dark:text-gray-400">{String(s.notes || '')}</td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            )}

            {/* Pilotos */}
            {pilots.length > 0 && (
              <div className="mt-6">
                <h4 className="text-sm font-semibold text-gray-600 dark:text-gray-400 mb-2">{t('stripDesignDetail.pilots', 'Pilotos')}</h4>
                <div className="grid grid-cols-2 md:grid-cols-4 gap-3">
                  {pilots.map((p, i) => (
                    <div key={i} className="bg-gray-50 dark:bg-gray-900 rounded-lg p-3 text-sm">
                      <div className="font-semibold">{t('stripDesignDetail.stageLabel', 'Etapa')} {String(p.stage || i + 1)}</div>
                      <div className="text-gray-500 dark:text-gray-400">{t('stripDesignDetail.diameterLabel', 'Diámetro')}: {String(p.diameter_mm || '-')} mm</div>
                      <div className="text-gray-500 dark:text-gray-400">{t('stripDesignDetail.positionLabel', 'Pos')}: ({String(p.position_x || 0)}, {String(p.position_y || 0)})</div>
                    </div>
                  ))}
                </div>
              </div>
            )}
          </div>
        )}

        {tab === 'efficiency' && (
          <EficienciaTab design={design} studyId={id || ''} t={t} />
        )}

        {tab === 'quality' && (
          <div className="space-y-6">
            <h3 className="text-lg font-semibold text-gray-800 dark:text-gray-100">{t('stripDesignDetail.qualityResult', 'Resultado de Calidad')}</h3>

            <div className="flex items-center gap-3">
              <span className={`px-3 py-1 rounded-full text-sm font-medium ${qualityColors[qOutcome] || ''}`}>
                {qOutcome.replace('_', ' ')}
              </span>
            </div>

            {design.quality_notes && (
              <div>
                <h4 className="text-sm font-semibold text-gray-600 dark:text-gray-400 mb-1">{t('stripDesignDetail.qualityNotes', 'Notas de Calidad')}</h4>
                <p className="text-sm text-gray-700 dark:text-gray-300 bg-gray-50 dark:bg-gray-900 rounded-lg p-4 whitespace-pre-wrap">
                  {String(design.quality_notes)}
                </p>
              </div>
            )}

            {/* Problemas detectados */}
            {problems.length > 0 && (
              <div>
                <h4 className="text-sm font-semibold text-gray-600 dark:text-gray-400 mb-2">{t('stripDesignDetail.detectedProblems', 'Problemas Detectados')}</h4>
                <div className="space-y-2">
                  {problems.map((p, i) => (
                    <div key={i} className="flex items-start gap-3 bg-yellow-50 dark:bg-yellow-900/20 rounded-lg p-3 border border-yellow-200 dark:border-yellow-800">
                      <AlertTriangle size={16} className="text-yellow-600 dark:text-yellow-400 mt-0.5 flex-shrink-0" />
                      <div className="text-sm">
                        <div className="font-semibold text-yellow-800 dark:text-yellow-300">
                          {t('stripDesignDetail.stageLabel', 'Etapa')} {String(p.stage || '?')}: {String(p.problem || '')}
                        </div>
                        {p.solution ? (
                          <div className="text-yellow-700 dark:text-yellow-400 mt-1">
                            {t('stripDesignDetail.solution', 'Solución')}: {String(p.solution)}
                          </div>
                        ) : null}
                      </div>
                    </div>
                  ))}
                </div>
              </div>
            )}

            {/* Formulario registrar calidad */}
            {canWrite('gmao') && (
              <div className="border-t dark:border-gray-700 pt-4 mt-4">
                <h4 className="text-sm font-semibold text-gray-600 dark:text-gray-400 mb-3">{t('stripDesignDetail.recordResult', 'Registrar Resultado')}</h4>
                <div className="space-y-3 max-w-md">
                  <select
                    className="w-full border rounded-lg px-3 py-2 text-sm bg-white dark:bg-gray-800 dark:border-gray-600 dark:text-gray-200"
                    value={qualityForm.quality_outcome}
                    onChange={(e) => setQualityForm(f => ({ ...f, quality_outcome: e.target.value }))}
                  >
                    <option value="">{t('stripDesignDetail.selectResult', 'Seleccionar resultado...')}</option>
                    <option value="ok">{t('stripDesignDetail.qualityOk', 'OK')}</option>
                    <option value="con_problemas">{t('stripDesignDetail.qualityProblems', 'Con Problemas')}</option>
                    <option value="rediseniado">{t('stripDesignDetail.qualityRedesigned', 'Rediseñado')}</option>
                  </select>
                  <textarea
                    className="w-full border rounded-lg px-3 py-2 text-sm bg-white dark:bg-gray-800 dark:border-gray-600 dark:text-gray-200"
                    rows={3}
                    placeholder={t('stripDesignDetail.notasDeCalidad')}
                    value={qualityForm.quality_notes}
                    onChange={(e) => setQualityForm(f => ({ ...f, quality_notes: e.target.value }))}
                  />
                  <textarea
                    className="w-full border rounded-lg px-3 py-2 text-sm bg-white dark:bg-gray-800 dark:border-gray-600 dark:text-gray-200"
                    rows={3}
                    placeholder={t('stripDesignDetail.problemsDetectedPlaceholder', 'Problemas detectados (JSON): [{"stage":3,"problem":"rebaba","solution":"ajustar juego"}]')}
                    value={qualityForm.problems_detected}
                    onChange={(e) => setQualityForm(f => ({ ...f, problems_detected: e.target.value }))}
                  />
                  <Button
                    onClick={handleSetQuality}
                    loading={qualityMut.isPending}
                    disabled={!qualityForm.quality_outcome}
                  >
                    {t('stripDesignDetail.recordQuality', 'Registrar Calidad')}
                  </Button>
                </div>
              </div>
            )}
          </div>
        )}

        {tab === 'analyzer' && (
          <StripAnalyzerTab designId={id || ''} design={design} t={t} />
        )}

        {tab === 'ai' && (
          <div className="space-y-6">
            <div className="flex items-center gap-2">
              <Sparkles size={20} className="text-purple-500" />
              <h3 className="text-lg font-semibold text-gray-800 dark:text-gray-100">{t('stripDesignDetail.aiAnalysisTitle', 'Análisis IA y Diseños Similares')}</h3>

            </div>

            <div className="bg-purple-50 dark:bg-purple-900/20 rounded-lg p-4 border border-purple-200 dark:border-purple-800">
              <p className="text-sm text-purple-800 dark:text-purple-300">
                {t('stripDesignDetail.aiSearchDescription', 'La IA busca diseños con parámetros similares (material: ')}
                <strong>{String(design.material_grade || '-')}</strong>
                {t('stripDesignDetail.aiSearchThickness', ', espesor: ')}
                <strong>{String(design.material_thickness_mm || '-')} mm</strong>
                {t('stripDesignDetail.aiSearchStages', ', etapas: ')}
                <strong>{String(design.num_stages || '-')} +/-1</strong>
                {t('stripDesignDetail.aiSearchEnd', ') para identificar patrones y mejores prácticas.')}
              </p>
            </div>

            {similarItems.length === 0 ? (
              <p className="text-gray-500 dark:text-gray-400 text-sm">{t('stripDesignDetail.noSimilarDesigns', 'No se encontraron diseños similares en la base de datos.')}</p>
            ) : (
              <div className="space-y-3">
                <h4 className="text-sm font-semibold text-gray-600 dark:text-gray-400">
                  {t('stripDesignDetail.similarDesignsFound', '{{count}} diseño(s) similar(es) encontrado(s)', { count: similarItems.length })}
                </h4>
                {similarItems.map((s, i) => (
                  <div
                    key={i}
                    className="bg-gray-50 dark:bg-gray-900 rounded-lg p-4 border border-gray-200 dark:border-gray-700 hover:border-purple-300 dark:hover:border-purple-600 cursor-pointer transition-colors"
                    onClick={() => navigate(`/strip-designs/${s.id}`)}
                  >
                    <div className="flex items-center justify-between mb-2">
                      <span className="font-semibold text-gray-800 dark:text-gray-100">
                        {String(s.die_number || '-')} — {String(s.num_stages || '?')} etapas
                      </span>
                      <span className={`px-2 py-0.5 rounded-full text-xs font-medium ${qualityColors[String(s.quality_outcome || 'pendiente')]}`}>
                        {String(s.quality_outcome || 'pendiente').replace('_', ' ')}
                      </span>
                    </div>
                    <div className="grid grid-cols-3 gap-2 text-xs text-gray-500 dark:text-gray-400">
                      <span>Ancho: {String(s.strip_width_mm || '-')} mm</span>
                      <span>Paso: {String(s.progression_mm || '-')} mm</span>
                      <span>Aprovech.: {s.material_utilization_pct != null ? `${Number(s.material_utilization_pct).toFixed(1)}%` : '-'}</span>
                    </div>
                    {s.design_rationale ? (
                      <p className="text-xs text-gray-500 dark:text-gray-400 mt-2 line-clamp-2">
                        {String(s.design_rationale)}
                      </p>
                    ) : null}
                  </div>
                ))}
              </div>
            )}

            <div className="text-center pt-4">
              <Button
                variant="secondary"
                icon={<Sparkles size={16} />}
                onClick={() => navigate('/strip-designs/ia-proposal')}
                className="bg-gradient-to-r from-purple-500 to-indigo-600 text-white hover:from-purple-600 hover:to-indigo-700 border-0"
              >
                {t('stripDesignDetail.requestFullProposal', 'Pedir Propuesta IA Completa')}
              </Button>
            </div>
          </div>
        )}
      </div>
    </div>
  )
}

function InfoCard({ label, value }: { label: string; value: string }) {
  return (
    <div className="bg-gray-50 dark:bg-gray-900 rounded-lg p-3">
      <div className="text-xs text-gray-500 dark:text-gray-400 mb-1">{label}</div>
      <div className="text-sm font-semibold text-gray-800 dark:text-gray-100">{value}</div>
    </div>
  )
}

function MetricCard({ label, value, color }: { label: string; value: string; color: string }) {
  const colorMap: Record<string, string> = {
    green: 'border-green-300 dark:border-green-700 bg-green-50 dark:bg-green-900/20',
    yellow: 'border-yellow-300 dark:border-yellow-700 bg-yellow-50 dark:bg-yellow-900/20',
    red: 'border-red-300 dark:border-red-700 bg-red-50 dark:bg-red-900/20',
    blue: 'border-blue-300 dark:border-blue-700 bg-blue-50 dark:bg-blue-900/20',
  }
  const textColorMap: Record<string, string> = {
    green: 'text-green-700 dark:text-green-300',
    yellow: 'text-yellow-700 dark:text-yellow-300',
    red: 'text-red-700 dark:text-red-300',
    blue: 'text-blue-700 dark:text-blue-300',
  }
  return (
    <div className={`rounded-xl border-2 p-4 text-center ${colorMap[color] || ''}`}>
      <div className="text-xs text-gray-500 dark:text-gray-400 mb-1">{label}</div>
      <div className={`text-2xl font-bold ${textColorMap[color] || ''}`}>{value}</div>
    </div>
  )
}


// ═══════════════════════════════════════════════════════════════════════════════
// STRIP ANALYZER TAB (M-084)
// ═══════════════════════════════════════════════════════════════════════════════

function StripAnalyzerTab({ designId, design, t }: { designId: string; design: StripDesignData; t: any }) {
  const fileRef = useRef<HTMLInputElement>(null)
  const [selectedFile, setSelectedFile] = useState<File | null>(null)
  const [materialCode, setMaterialCode] = useState(String(design.material_grade || ''))
  const [thickness, setThickness] = useState(Number(design.material_thickness_mm || 0))
  const [liveResult, setLiveResult] = useState<StripAnalysisResult | null>(null)

  const { data: materialsData } = useStampingMaterials()
  const { data: savedAnalysis } = useStripAnalysis(designId)
  const analyzeMut = useAnalyzeStrip()

  const materialsObj = materialsData as { items?: StampingMaterial[] } | undefined
  const materials: StampingMaterial[] = Array.isArray(materialsObj?.items) ? materialsObj.items : []
  const savedObj = savedAnalysis as { analysis?: StripAnalysisResult; summary?: { analysis_timestamp?: string } } | undefined
  const analysis: StripAnalysisResult | null = liveResult || savedObj?.analysis || null
  const hasAnalysis = !!analysis

  const handleAnalyze = useCallback(() => {
    if (!selectedFile) return
    analyzeMut.mutate(
      { file: selectedFile, materialCode, thicknessMm: thickness || undefined, stripDesignId: designId },
      { onSuccess: (data: StripAnalysisResult) => setLiveResult(data) }
    )
  }, [selectedFile, materialCode, thickness, designId, analyzeMut])

  const selectedMat = materials.find((m) => m.code === materialCode)

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex items-center gap-2">
        <Target size={20} className="text-indigo-500" />
        <h3 className="text-lg font-semibold text-gray-800 dark:text-gray-100">{t('stripDesignDetail.analyzerTitle', 'Strip Design Analyzer (STEP)')}</h3>
      </div>

      {/* Upload & Settings */}
      <div className="bg-indigo-50 dark:bg-indigo-900/20 rounded-xl p-5 border border-indigo-200 dark:border-indigo-800">
        <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
          {/* File upload */}
          <div>
            <label className="block text-xs font-semibold text-gray-600 dark:text-gray-400 mb-1">{t('stripDesignDetail.stepFileLabel', 'Archivo STEP')}</label>
            <input
              ref={fileRef}
              type="file"
              accept=".step,.stp"
              className="hidden"
              onChange={(e) => setSelectedFile(e.target.files?.[0] || null)}
            />
            <button
              onClick={() => fileRef.current?.click()}
              className="w-full flex items-center gap-2 px-3 py-2 border-2 border-dashed border-indigo-300 dark:border-indigo-600 rounded-lg text-sm text-indigo-600 dark:text-indigo-400 hover:bg-indigo-100 dark:hover:bg-indigo-900/40 transition-colors"
            >
              <Upload size={16} />
              {selectedFile ? selectedFile.name : t('stripDesignDetail.selectStepFile', 'Seleccionar STEP...')}
            </button>
          </div>

          {/* Material selector */}
          <div>
            <label className="block text-xs font-semibold text-gray-600 dark:text-gray-400 mb-1">{t('stripDesignDetail.sheetMaterialLabel', 'Material Chapa')}</label>
            {materials.length === 0 ? (
              <EmptyDropdownNotice
                entity="materiales a estampar"
                masterPath="/master-data"
                hint="Da de alta el catálogo de materiales antes de analizar el strip"
              />
            ) : (
              <select
                className="w-full border rounded-lg px-3 py-2 text-sm bg-white dark:bg-gray-800 dark:border-gray-600 dark:text-gray-200"
                value={materialCode}
                onChange={(e) => setMaterialCode(e.target.value)}
              >
                <option value="">{t('stripDesignDetail.selectMaterial', 'Seleccionar material...')}</option>
                {materials.map((m) => (
                  <option key={m.code} value={m.code}>
                    {m.code} — {m.name} (Rm={m.tensile_rm_mpa} MPa)
                  </option>
                ))}
              </select>
            )}
            {selectedMat && (
              <div className="mt-1 text-xs text-gray-500 dark:text-gray-400">
                Rm={selectedMat.tensile_rm_mpa} | Re={selectedMat.yield_re_mpa} | tau={selectedMat.shear_tau_mpa} MPa | A={selectedMat.elongation_pct}%
              </div>
            )}
          </div>

          {/* Thickness */}
          <div>
            <label className="block text-xs font-semibold text-gray-600 dark:text-gray-400 mb-1">{t('stripDesignDetail.thicknessLabel', 'Espesor (mm)')}</label>
            <input
              type="number"
              step="0.05"
              min="0.1"
              max="20"
              className="w-full border rounded-lg px-3 py-2 text-sm bg-white dark:bg-gray-800 dark:border-gray-600 dark:text-gray-200"
              value={thickness || ''}
              onChange={(e) => setThickness(parseFloat(e.target.value) || 0)}
              placeholder="1.50"
            />
          </div>
        </div>

        <div className="mt-4 flex items-center gap-3">
          <Button
            onClick={handleAnalyze}
            loading={analyzeMut.isPending}
            disabled={!selectedFile}
            className="bg-indigo-600 hover:bg-indigo-700 text-white border-0"
            icon={<Zap size={16} />}
          >
            {t('stripDesignDetail.analyzeStepButton', 'Analizar STEP')}
          </Button>
          {analyzeMut.isPending && (
            <span className="text-sm text-indigo-600 dark:text-indigo-400 animate-pulse">{t('stripDesignDetail.analyzingGeometry', 'Analizando geometría...')}</span>
          )}
          {analysis?.analysis_status === 'failed' && (
            <span className="text-sm text-red-600 dark:text-red-400">Error: {analysis.error}</span>
          )}
        </div>
      </div>

      {/* Results */}
      {hasAnalysis && analysis.analysis_status === 'completed' && (
        <div className="space-y-6">
          {/* Summary cards */}
          <div className="grid grid-cols-2 md:grid-cols-4 lg:grid-cols-6 gap-3">
            <AnalyzerCard icon={<Layers size={16} />} label={t('stripDesignDetail.stripLength', 'Largo Banda')} value={`${analysis.strip_length_mm} mm`} />
            <AnalyzerCard icon={<Layers size={16} />} label={t('stripDesignDetail.stripWidth', 'Ancho Banda')} value={`${analysis.strip_width_mm} mm`} />
            <AnalyzerCard icon={<Layers size={16} />} label={t('stripDesignDetail.height', 'Alto')} value={`${analysis.strip_height_mm} mm`} />
            <AnalyzerCard icon={<CircleDot size={16} />} label={t('stripDesignDetail.holes', 'Agujeros')} value={String(analysis.holes?.total || 0)} />
            <AnalyzerCard icon={<Target size={16} />} label={t('stripDesignDetail.pilots', 'Pilotos')} value={String(analysis.holes?.pilots || 0)} />
            <AnalyzerCard icon={<CircleDot size={16} />} label={t('stripDesignDetail.piercing', 'Perforación')} value={String(analysis.holes?.piercing || 0)} />
            {analysis.progression_estimated_mm && (
              <AnalyzerCard icon={<Layers size={16} />} label={t('stripDesignDetail.estimatedProgression', 'Paso Estimado')} value={`${analysis.progression_estimated_mm} mm`} />
            )}
            {analysis.num_stations_estimated && (
              <AnalyzerCard icon={<Factory size={16} />} label={t('stripDesignDetail.estimatedStations', 'Estaciones Est.')} value={String(analysis.num_stations_estimated)} />
            )}
            <AnalyzerCard icon={<Layers size={16} />} label={t('stripDesignDetail.faces', 'Caras')} value={String(analysis.num_faces || 0)} />
            <AnalyzerCard icon={<Layers size={16} />} label={t('stripDesignDetail.edges', 'Aristas')} value={String(analysis.num_edges || 0)} />
            <AnalyzerCard icon={<Layers size={16} />} label={t('stripDesignDetail.volume', 'Volumen')} value={`${(analysis.volume_mm3 || 0).toFixed(1)} mm3`} />
            <AnalyzerCard icon={<Layers size={16} />} label={t('stripDesignDetail.surfaceArea', 'Área Sup.')} value={`${(analysis.surface_area_mm2 || 0).toFixed(1)} mm2`} />
          </div>

          {/* Force diagram */}
          {analysis.force_breakdown && (
            <div className="bg-white dark:bg-gray-900 rounded-xl border border-gray-200 dark:border-gray-700 p-5">
              <h4 className="text-sm font-semibold text-gray-700 dark:text-gray-300 mb-4 flex items-center gap-2">
                <Zap size={16} className="text-orange-500" />
                {t('stripDesignDetail.forceDiagram', 'Diagrama de Fuerzas')}
              </h4>
              <ForceBreakdownChart breakdown={analysis.force_breakdown} t={t} />

              {/* Press recommendation */}
              {analysis.recommended_press_tn && (
                <div className="mt-4 flex items-center gap-3 bg-orange-50 dark:bg-orange-900/20 rounded-lg p-4 border border-orange-200 dark:border-orange-800">
                  <Factory size={20} className="text-orange-600 dark:text-orange-400" />
                  <div>
                    <div className="text-sm font-semibold text-orange-800 dark:text-orange-300">
                      {t('stripDesignDetail.recommendedPress', 'Prensa recomendada')}: {'>='} {analysis.recommended_press_tn} Tn
                    </div>
                    <div className="text-xs text-orange-600 dark:text-orange-400">
                      {t('stripDesignDetail.totalForce', 'Fuerza total')}: {analysis.total_force_kn} kN ({analysis.required_press_tonnage} Tn) {t('stripDesignDetail.withSafetyMargin', 'con 30% margen de seguridad')}
                    </div>
                  </div>
                </div>
              )}
            </div>
          )}

          {/* Material utilization */}
          {analysis.material_utilization_pct !== undefined && (
            <div className="bg-white dark:bg-gray-900 rounded-xl border border-gray-200 dark:border-gray-700 p-5">
              <h4 className="text-sm font-semibold text-gray-700 dark:text-gray-300 mb-4 flex items-center gap-2">
                <Gauge size={16} className="text-green-500" />
                {t('stripDesignDetail.materialUtilization', 'Aprovechamiento de Material')}
              </h4>
              <div className="flex items-center gap-6">
                <UtilizationGauge pct={analysis.material_utilization_pct} />
                <div className="space-y-2 text-sm">
                  <div>{t('stripDesignDetail.utilizationLabel', 'Aprovechamiento')}: <strong>{analysis.material_utilization_pct}%</strong></div>
                  <div>{t('stripDesignDetail.scrapLabel', 'Scrap')}: <strong>{analysis.scrap_pct}%</strong></div>
                  {analysis.weight_per_piece_g && (
                    <div className="flex items-center gap-1">
                      <Weight size={14} />
                      {t('stripDesignDetail.weightPerPiece', 'Peso/pieza')}: <strong>{analysis.weight_per_piece_g} g</strong>
                    </div>
                  )}
                </div>
              </div>
            </div>
          )}

          {/* Hole map */}
          {(analysis.holes?.details?.length ?? 0) > 0 && analysis.holes && analysis.holes.details && (
            <div className="bg-white dark:bg-gray-900 rounded-xl border border-gray-200 dark:border-gray-700 p-5">
              <h4 className="text-sm font-semibold text-gray-700 dark:text-gray-300 mb-4 flex items-center gap-2">
                <CircleDot size={16} className="text-blue-500" />
                {t('stripDesignDetail.holeMap', 'Mapa de Agujeros')} ({analysis.holes.total})
              </h4>
              <div className="overflow-x-auto">
                <table className="min-w-full text-sm">
                  <thead>
                    <tr className="border-b dark:border-gray-600">
                      <th className="text-left py-2 px-3 font-semibold text-gray-600 dark:text-gray-300">#</th>
                      <th className="text-left py-2 px-3 font-semibold text-gray-600 dark:text-gray-300">{t('stripDesignDetail.typeColumnHeader', 'Tipo')}</th>
                      <th className="text-right py-2 px-3 font-semibold text-gray-600 dark:text-gray-300">{t('stripDesignDetail.diameterColumnHeader', 'Diámetro (mm)')}</th>
                      <th className="text-right py-2 px-3 font-semibold text-gray-600 dark:text-gray-300">X</th>
                      <th className="text-right py-2 px-3 font-semibold text-gray-600 dark:text-gray-300">Y</th>
                      <th className="text-right py-2 px-3 font-semibold text-gray-600 dark:text-gray-300">Z</th>
                    </tr>
                  </thead>
                  <tbody>
                    {analysis.holes.details.slice(0, 50).map((h, i) => (
                      <tr key={i} className="border-b dark:border-gray-700 hover:bg-gray-50 dark:hover:bg-gray-800/50">
                        <td className="py-1.5 px-3 font-mono text-xs">{i + 1}</td>
                        <td className="py-1.5 px-3">
                          <span className={`px-2 py-0.5 rounded text-xs font-medium ${
                            h.type === 'pilot' ? 'bg-green-100 text-green-700 dark:bg-green-900/30 dark:text-green-300' :
                            h.type === 'mounting' ? 'bg-purple-100 text-purple-700 dark:bg-purple-900/30 dark:text-purple-300' :
                            'bg-blue-100 text-blue-700 dark:bg-blue-900/30 dark:text-blue-300'
                          }`}>
                            {h.type}
                          </span>
                        </td>
                        <td className="py-1.5 px-3 text-right font-mono">{h.diameter_mm}</td>
                        <td className="py-1.5 px-3 text-right font-mono text-xs">{h.position?.x}</td>
                        <td className="py-1.5 px-3 text-right font-mono text-xs">{h.position?.y}</td>
                        <td className="py-1.5 px-3 text-right font-mono text-xs">{h.position?.z}</td>
                      </tr>
                    ))}
                  </tbody>
                </table>
                {analysis.holes.details.length > 50 && (
                  <p className="text-xs text-gray-500 dark:text-gray-400 mt-2">{t('stripDesignDetail.showingHoles', 'Mostrando {{count}} de {{total}} agujeros', { count: 50, total: analysis.holes.details.length })}</p>
                )}
              </div>
            </div>
          )}

          {/* Face statistics */}
          {analysis.face_stats && (
            <div className="grid grid-cols-2 md:grid-cols-4 gap-3">
              <InfoCard label={t('stripDesignDetail.planarFaces', 'Caras planas')} value={String(analysis.face_stats.planar || 0)} />
              <InfoCard label={t('stripDesignDetail.cylindricalFaces', 'Caras cilíndricas')} value={String(analysis.face_stats.cylindrical || 0)} />
              <InfoCard label={t('stripDesignDetail.otherFaces', 'Caras otras')} value={String(analysis.face_stats.other || 0)} />
              <InfoCard label={t('stripDesignDetail.embossingDetected', 'Embutición detectada')} value={analysis.has_embossing ? t('stripDesignDetail.yes', 'Sí') : t('stripDesignDetail.no', 'No')} />
            </div>
          )}

          {/* Unique diameters */}
          {(analysis.unique_hole_diameters_mm?.length ?? 0) > 0 && analysis.unique_hole_diameters_mm && (
            <div>
              <h4 className="text-xs font-semibold text-gray-600 dark:text-gray-400 mb-2">{t('stripDesignDetail.uniqueDiameters', 'Diámetros únicos detectados')}</h4>
              <div className="flex flex-wrap gap-2">
                {analysis.unique_hole_diameters_mm.map((d, i) => (
                  <span key={i} className="px-2 py-1 bg-gray-100 dark:bg-gray-800 rounded text-xs font-mono">{d} mm</span>
                ))}
              </div>
            </div>
          )}
        </div>
      )}

      {/* Saved analysis info */}
      {!liveResult && savedObj?.summary?.analysis_timestamp && (
        <div className="text-xs text-gray-400 dark:text-gray-500">
          {t('stripDesignDetail.lastAnalysis', 'Último análisis')}: {String(savedObj.summary.analysis_timestamp || '')}
        </div>
      )}
    </div>
  )
}

function AnalyzerCard({ icon, label, value }: { icon: React.ReactNode; label: string; value: string }) {
  return (
    <div className="bg-gray-50 dark:bg-gray-900 rounded-lg p-3 border border-gray-200 dark:border-gray-700">
      <div className="flex items-center gap-1 text-xs text-gray-500 dark:text-gray-400 mb-1">{icon}{label}</div>
      <div className="text-sm font-bold text-gray-800 dark:text-gray-100">{value}</div>
    </div>
  )
}

function ForceBreakdownChart({ breakdown, t }: { breakdown: ForceBreakdown; t?: any }) {
  const labels = {
    perimeter: t?.('stripDesignDetail.perimeterCut', 'Corte Perim.') || 'Corte Perim.',
    holeCut: t?.('stripDesignDetail.holeCut', 'Corte Aguj.') || 'Corte Aguj.',
    drawing: t?.('stripDesignDetail.drawing', 'Embutición') || 'Embutición',
    stripper: t?.('stripDesignDetail.stripper', 'Pisador') || 'Pisador',
  }
  const bars = [
    { label: labels.perimeter, value: breakdown.cutting_kn || 0, color: 'bg-blue-500' },
    { label: labels.holeCut, value: breakdown.hole_cutting_kn || 0, color: 'bg-cyan-500' },
    { label: labels.drawing, value: breakdown.drawing_kn || 0, color: 'bg-purple-500' },
    { label: labels.stripper, value: breakdown.stripper_kn || 0, color: 'bg-yellow-500' },
  ].filter(b => b.value > 0)

  const maxVal = breakdown.total_kn || 1

  return (
    <div className="space-y-2">
      {bars.map((b, i) => (
        <div key={i} className="flex items-center gap-3">
          <div className="w-24 text-xs text-gray-600 dark:text-gray-400 text-right">{b.label}</div>
          <div className="flex-1 bg-gray-100 dark:bg-gray-800 rounded-full h-5 relative overflow-hidden">
            <div
              className={`${b.color} h-full rounded-full transition-all duration-500`}
              style={{ width: `${Math.max((b.value / maxVal) * 100, 2)}%` }}
            />
          </div>
          <div className="w-20 text-xs font-mono text-right text-gray-700 dark:text-gray-300">{b.value} kN</div>
        </div>
      ))}

      {/* Subtotal line */}
      <div className="flex items-center gap-3 border-t dark:border-gray-700 pt-2">
        <div className="w-24 text-xs text-gray-600 dark:text-gray-400 text-right font-semibold">{t?.('stripDesignDetail.subtotal', 'Subtotal') || 'Subtotal'}</div>
        <div className="flex-1" />
        <div className="w-20 text-xs font-mono text-right font-semibold">{breakdown.subtotal_kn} kN</div>
      </div>

      {/* Safety margin */}
      <div className="flex items-center gap-3">
        <div className="w-24 text-xs text-gray-600 dark:text-gray-400 text-right">+{breakdown.safety_margin_pct}% {t?.('stripDesignDetail.safetyMargin', 'seg.') || 'seg.'}</div>
        <div className="flex-1 bg-gray-100 dark:bg-gray-800 rounded-full h-5 relative overflow-hidden">
          <div className="bg-orange-500 h-full rounded-full transition-all duration-500" style={{ width: '100%' }} />
        </div>
        <div className="w-20 text-xs font-mono text-right font-bold text-orange-600 dark:text-orange-400">{breakdown.total_kn} kN</div>
      </div>

      {/* Tonnage */}
      <div className="flex items-center gap-3 pt-1">
        <div className="w-24 text-xs text-gray-600 dark:text-gray-400 text-right font-bold">{t?.('stripDesignDetail.tonnage', 'TONELAJE') || 'TONELAJE'}</div>
        <div className="flex-1" />
        <div className="w-20 text-sm font-mono text-right font-bold text-orange-700 dark:text-orange-300">{breakdown.tonnage} Tn</div>
      </div>
    </div>
  )
}

// ============================================================
// Eficiencia Tab (enhanced with time estimate + visualization)
// ============================================================
function EficienciaTab({ design, studyId, t }: { design: StripDesignData; studyId: string; t: any }) {
  const [timeEstimate, setTimeEstimate] = useState<Record<string, unknown> | null>(null)
  const [vizData, setVizData] = useState<Record<string, unknown> | null>(null)
  const [loading, setLoading] = useState(false)

  const stripStudyId = String(design.strip_study_id || studyId || '')

  useEffect(() => {
    if (!stripStudyId) return
    setLoading(true)
    Promise.allSettled([
      engineeringWorkflowApi.stripStudyTimeEstimate(stripStudyId),
      engineeringWorkflowApi.stripStudyVisualization(stripStudyId),
    ]).then(([teResult, vizResult]) => {
      if (teResult.status === 'fulfilled') setTimeEstimate(teResult.value as Record<string, unknown>)
      if (vizResult.status === 'fulfilled') setVizData(vizResult.value as Record<string, unknown>)
    }).finally(() => setLoading(false))
  }, [stripStudyId])

  const materialUsage = (vizData?.material_usage_chart as Array<{ category: string; value: number; color: string }>) || []
  const costBreakdown = (vizData?.cost_breakdown as Array<{ category: string; value: number; color: string }>) || []
  const phaseBreakdown = (timeEstimate?.breakdown_by_phase as Array<Record<string, unknown>>) || []
  const totalMaterialUsage = materialUsage.reduce((s, m) => s + m.value, 0)

  return (
    <div className="space-y-6">
      {/* Existing efficiency metrics */}
      <h3 className="text-lg font-semibold text-gray-800 dark:text-gray-100">{t('stripDesignDetail.materialEfficiency', 'Eficiencia del Material')}</h3>
      <div className="grid grid-cols-1 md:grid-cols-3 gap-6">
        <MetricCard
          label={t('stripDesignDetail.utilization', 'Aprovechamiento')}
          value={design.material_utilization_pct != null ? `${Number(design.material_utilization_pct).toFixed(1)}%` : '-'}
          color={Number(design.material_utilization_pct || 0) >= 80 ? 'green' : Number(design.material_utilization_pct || 0) >= 60 ? 'yellow' : 'red'}
        />
        <MetricCard
          label={t('stripDesignDetail.scrap', 'Scrap')}
          value={design.scrap_pct != null ? `${Number(design.scrap_pct).toFixed(1)}%` : '-'}
          color={Number(design.scrap_pct || 100) <= 20 ? 'green' : Number(design.scrap_pct || 100) <= 40 ? 'yellow' : 'red'}
        />
        <MetricCard
          label={t('stripDesignDetail.partsPerStroke', 'Piezas / Golpe')}
          value={String(design.parts_per_stroke || 1)}
          color="blue"
        />
      </div>

      <div className="grid grid-cols-1 md:grid-cols-3 gap-6">
        <MetricCard label={t('stripDesignDetail.pressForce', 'Fuerza Prensa')} value={design.press_force_kn != null ? `${design.press_force_kn} kN` : '-'} color="blue" />
        <MetricCard label={t('stripDesignDetail.speed', 'Velocidad')} value={design.press_speed_spm != null ? `${design.press_speed_spm} spm` : '-'} color="blue" />
        <MetricCard label={t('stripDesignDetail.stripWidth', 'Ancho Banda')} value={design.strip_width_mm != null ? `${design.strip_width_mm} mm` : '-'} color="blue" />
      </div>

      {loading && (
        <div className="animate-pulse space-y-4">
          <div className="h-32 bg-gray-100 dark:bg-gray-700 rounded-lg" />
          <div className="h-48 bg-gray-100 dark:bg-gray-700 rounded-lg" />
        </div>
      )}

      {/* Material Yield Visualization */}
      {materialUsage.length > 0 && totalMaterialUsage > 0 && (
        <div>
          <h3 className="text-lg font-semibold text-gray-800 dark:text-gray-100 flex items-center gap-2 mb-3">
            <BarChart3 size={20} /> {t('stripDesignDetail.materialUtilization', 'Aprovechamiento de Material')}
          </h3>
          <div className="bg-gray-50 dark:bg-gray-900 rounded-lg p-4">
            <div className="flex gap-6 items-center">
              <div className="flex-1 space-y-2">
                {materialUsage.map(m => {
                  const pct = totalMaterialUsage > 0 ? (m.value / totalMaterialUsage) * 100 : 0
                  return (
                    <div key={m.category}>
                      <div className="flex justify-between text-xs mb-1">
                        <span className="text-gray-600 dark:text-gray-400">{m.category}</span>
                        <span className="font-medium">{m.value.toFixed(1)} mm2 ({pct.toFixed(1)}%)</span>
                      </div>
                      <div className="h-6 bg-gray-200 dark:bg-gray-700 rounded-full overflow-hidden">
                        <div className="h-full rounded-full transition-all duration-500" style={{ width: `${pct}%`, backgroundColor: m.color }} />
                      </div>
                    </div>
                  )
                })}
              </div>
              <div className="flex-shrink-0">
                <UtilizationGauge pct={Number(vizData?.yield_pct || 0)} />
                <p className="text-xs text-center text-gray-600 dark:text-gray-300 mt-1">{t('stripDesignDetail.yield', 'Rendimiento')}</p>
              </div>
            </div>
          </div>
        </div>
      )}

      {/* Cost Per Piece Breakdown */}
      {costBreakdown.length > 0 && (
        <div>
          <h3 className="text-lg font-semibold text-gray-800 dark:text-gray-100 flex items-center gap-2 mb-3">
            <DollarSign size={20} /> {t('stripDesignDetail.costPerPiece', 'Coste por Pieza')}: {Number(vizData?.cost_per_piece_eur || 0).toFixed(4)} EUR
          </h3>
          <div className="bg-gray-50 dark:bg-gray-900 rounded-lg p-4">
            <div className="space-y-2">
              {costBreakdown.map(c => {
                const totalCost = Number(vizData?.cost_per_piece_eur || 1)
                const pct = totalCost > 0 ? (c.value / totalCost) * 100 : 0
                return (
                  <div key={c.category} className="flex items-center gap-3">
                    <div className="w-3 h-3 rounded-full flex-shrink-0" style={{ backgroundColor: c.color }} />
                    <span className="text-sm text-gray-600 dark:text-gray-400 w-32">{c.category}</span>
                    <div className="flex-1 h-4 bg-gray-200 dark:bg-gray-700 rounded-full overflow-hidden">
                      <div className="h-full rounded-full" style={{ width: `${pct}%`, backgroundColor: c.color }} />
                    </div>
                    <span className="text-xs font-mono w-20 text-right">{c.value.toFixed(4)} EUR</span>
                  </div>
                )
              })}
            </div>
          </div>
        </div>
      )}

      {/* Time Estimation Table */}
      {phaseBreakdown.length > 0 && (
        <div>
          <h3 className="text-lg font-semibold text-gray-800 dark:text-gray-100 flex items-center gap-2 mb-3">
            <Clock size={20} /> {t('stripDesignDetail.timeEstimation', 'Estimación de Tiempos')}: {Number(timeEstimate?.total_hours || 0).toFixed(1)} h
          </h3>
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="border-b border-gray-200 dark:border-gray-600 text-left">
                  <th className="py-2 px-3 text-gray-600 dark:text-gray-300 text-xs font-medium">{t('stripDesignDetail.phaseColumnHeader', 'Fase')}</th>
                  <th className="py-2 px-3 text-gray-600 dark:text-gray-300 text-xs font-medium text-right">{t('stripDesignDetail.minutesColumnHeader', 'Minutos')}</th>
                  <th className="py-2 px-3 text-gray-600 dark:text-gray-300 text-xs font-medium text-right">{t('stripDesignDetail.hoursColumnHeader', 'Horas')}</th>
                  <th className="py-2 px-3 text-gray-600 dark:text-gray-300 text-xs font-medium text-right">{t('stripDesignDetail.factorColumnHeader', 'Factor (min/kg)')}</th>
                  <th className="py-2 px-3 text-gray-600 dark:text-gray-300 text-xs font-medium text-right">{t('stripDesignDetail.rateColumnHeader', 'Tarifa (EUR/h)')}</th>
                  <th className="py-2 px-3 text-gray-600 dark:text-gray-300 text-xs font-medium text-right">{t('stripDesignDetail.costColumnHeader', 'Coste EUR')}</th>
                </tr>
              </thead>
              <tbody>
                {phaseBreakdown.map((p, i) => (
                  <tr key={i} className="border-b border-gray-50 dark:border-gray-700 hover:bg-gray-50/50 dark:hover:bg-gray-700/30">
                    <td className="py-2 px-3 font-medium text-gray-800 dark:text-gray-200">
                      {String(p.phase_name)}
                      {Boolean(p.is_subcontracted) && (
                        <span className="ml-1.5 px-1.5 py-0.5 rounded text-[10px] bg-violet-50 dark:bg-violet-900/30 text-violet-600 dark:text-violet-400 font-medium">{t('stripDesignDetail.externalBadge', 'EXT')}</span>
                      )}
                    </td>
                    <td className="py-2 px-3 text-right font-mono">{Number(p.estimated_minutes).toFixed(1)}</td>
                    <td className="py-2 px-3 text-right font-mono">{Number(p.estimated_hours).toFixed(2)}</td>
                    <td className="py-2 px-3 text-right font-mono text-gray-600 dark:text-gray-300">{Number(p.rate_factor_min_per_kg).toFixed(1)}</td>
                    <td className="py-2 px-3 text-right font-mono text-gray-600 dark:text-gray-300">{Number(p.cost_rate_eur_hour).toFixed(0)}</td>
                    <td className="py-2 px-3 text-right font-mono font-medium">{Number(p.phase_cost_eur).toFixed(2)}</td>
                  </tr>
                ))}
              </tbody>
              <tfoot>
                <tr className="border-t-2 border-gray-200 dark:border-gray-600 font-semibold">
                  <td className="py-2 px-3">{t('stripDesignDetail.total', 'Total')}</td>
                  <td className="py-2 px-3 text-right font-mono">{Number(timeEstimate?.total_minutes || 0).toFixed(1)}</td>
                  <td className="py-2 px-3 text-right font-mono">{Number(timeEstimate?.total_hours || 0).toFixed(2)}</td>
                  <td colSpan={2} className="py-2 px-3 text-right text-gray-600 dark:text-gray-300 text-xs">
                    + {t('stripDesignDetail.materialLabel', 'Material')}: {Number(timeEstimate?.material_cost_eur || 0).toFixed(2)} EUR
                  </td>
                  <td className="py-2 px-3 text-right font-mono text-paver-blue dark:text-blue-400">
                    {Number(timeEstimate?.total_cost_eur || 0).toFixed(2)} EUR
                  </td>
                </tr>
              </tfoot>
            </table>
          </div>
        </div>
      )}
    </div>
  )
}

function UtilizationGauge({ pct }: { pct: number }) {
  const radius = 45
  const circumference = 2 * Math.PI * radius
  const offset = circumference * (1 - pct / 100)
  const color = pct >= 80 ? '#22c55e' : pct >= 60 ? '#eab308' : '#ef4444'

  return (
    <svg width="110" height="110" viewBox="0 0 110 110">
      <circle cx="55" cy="55" r={radius} fill="none" stroke="#e5e7eb" strokeWidth="10" className="dark:stroke-gray-700" />
      <circle
        cx="55" cy="55" r={radius} fill="none" stroke={color} strokeWidth="10"
        strokeDasharray={circumference} strokeDashoffset={offset}
        strokeLinecap="round"
        transform="rotate(-90 55 55)"
        className="transition-all duration-700"
      />
      <text x="55" y="55" textAnchor="middle" dy="0.35em" className="fill-gray-800 dark:fill-gray-100 text-lg font-bold" fontSize="18">
        {pct}%
      </text>
    </svg>
  )
}
