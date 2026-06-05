import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useNavigate } from 'react-router-dom'
import { ArrowLeft, Sparkles, Loader2, CheckCircle, AlertTriangle, ArrowRight } from 'lucide-react'
import { Button, Input } from '../components/ui'
import { stripDesigns } from '../services/api'

interface IAProposal {
  num_stages?: number
  strip_width_mm?: number
  progression_mm?: number
  material_utilization_pct?: number
  press_force_kn?: number
  press_speed_spm?: number
  parts_per_stroke?: number
  stages?: { stage: number; operations: string[]; notes?: string }[]
  rationale?: string
  warnings?: string[]
  raw_response?: string
}

interface IAResult {
  proposal: IAProposal | null
  model_used: string | null
  references: Record<string, unknown>[]
  references_count: number
  query: Record<string, string>
}

export default function StripDesignIAProposal() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const [form, setForm] = useState({
    material_grade: '',
    thickness_mm: '',
    part_description: '',
  })
  const [loading, setLoading] = useState(false)
  const [result, setResult] = useState<IAResult | null>(null)
  const [error, setError] = useState('')
  const [creating, setCreating] = useState(false)

  const handleProposal = async () => {
    if (!form.material_grade || !form.thickness_mm) {
      setError(t('stripDesignIAProposal.requiredFields'))
      return
    }
    setError('')
    setLoading(true)
    setResult(null)

    try {
      const data = await stripDesigns.iaProposal({
        material_grade: form.material_grade,
        thickness_mm: parseFloat(form.thickness_mm),
        part_description: form.part_description || undefined,
      })
      setResult(data as IAResult)
    } catch (e: unknown) {
      setError(e instanceof Error ? e.message : t('stripDesignIAProposal.errorFetchingProposal'))
    } finally {
      setLoading(false)
    }
  }

  const handleAcceptAsBase = async () => {
    if (!result?.proposal) return
    const p = result.proposal
    setCreating(true)
    try {
      const body: Record<string, unknown> = {
        die_id: '', // {t('stripDesignIAProposal.userSelectDie')}
        num_stages: p.num_stages || 1,
        strip_width_mm: p.strip_width_mm || 0,
        progression_mm: p.progression_mm || 0,
        material_thickness_mm: parseFloat(form.thickness_mm),
        material_grade: form.material_grade,
        material_utilization_pct: p.material_utilization_pct,
        press_force_kn: p.press_force_kn,
        press_speed_spm: p.press_speed_spm,
        parts_per_stroke: p.parts_per_stroke || 1,
        stages_json: p.stages ? JSON.stringify(p.stages) : null,
        design_rationale: `${t('stripDesignIAProposal.proposalFromIA')}${result.model_used || 'desconocido'}] ${p.rationale || ''}`,
      }
      // Redirigir a crear con los datos pre-rellenados (via state)
      navigate('/strip-designs/new', { state: { prefill: body } })
    } finally {
      setCreating(false)
    }
  }

  return (
    <div className="space-y-6 max-w-4xl mx-auto">
      {/* Header */}
      <div className="flex items-center gap-3">
        <button onClick={() => navigate('/strip-designs')} className="p-2 hover:bg-gray-100 dark:hover:bg-gray-700 rounded-lg">
          <ArrowLeft size={20} className="text-gray-600 dark:text-gray-300" />
        </button>
        <div className="w-10 h-10 bg-gradient-to-br from-purple-500 to-indigo-600 rounded-xl flex items-center justify-center">
          <Sparkles size={20} className="text-white" />
        </div>
        <div>
          <h1 className="text-2xl font-bold text-gray-800 dark:text-gray-100">{t('stripDesignIAProposal.title')}</h1>
          <p className="text-sm text-gray-500 dark:text-gray-400">{t('stripDesignIAProposal.subtitle')}</p>
        </div>
      </div>

      {/* Formulario de entrada */}
      <div className="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 p-6">
        <h2 className="text-lg font-semibold text-gray-800 dark:text-gray-100 mb-4">{t('stripDesignIAProposal.formParametersTitle')}</h2>
        <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
          <div>
            <label className="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
              {t('stripDesignIAProposal.formMaterial')} <span className="text-red-500">*</span>
            </label>
            <Input
              placeholder="DC01, DC04, 1.2379..."
              value={form.material_grade}
              onChange={(e) => setForm(f => ({ ...f, material_grade: e.target.value }))}
            />
          </div>
          <div>
            <label className="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
              {t('stripDesignIAProposal.formThickness')} <span className="text-red-500">*</span>
            </label>
            <Input
              type="number"
              step="0.001"
              placeholder="1.500"
              value={form.thickness_mm}
              onChange={(e) => setForm(f => ({ ...f, thickness_mm: e.target.value }))}
            />
          </div>
          <div>
            <label className="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-1">
              {t('stripDesignIAProposal.formDescription')}
            </label>
            <Input
              placeholder={t('stripDesignIAProposal.formDescPlaceholder')}
              value={form.part_description}
              onChange={(e) => setForm(f => ({ ...f, part_description: e.target.value }))}
            />
          </div>
        </div>

        {error && (
          <div className="mt-3 text-sm text-red-600 dark:text-red-400 flex items-center gap-2">
            <AlertTriangle size={14} /> {error}
          </div>
        )}

        <div className="mt-4">
          <Button
            onClick={handleProposal}
            loading={loading}
            icon={<Sparkles size={16} />}
            className="bg-gradient-to-r from-purple-500 to-indigo-600 text-white hover:from-purple-600 hover:to-indigo-700 border-0"
          >
            {t('stripDesignIAProposal.buttonRequestProposal')}
          </Button>
        </div>
      </div>

      {/* Loading state */}
      {loading && (
        <div className="bg-purple-50 dark:bg-purple-900/20 rounded-xl border border-purple-200 dark:border-purple-800 p-8 text-center">
          <Loader2 size={32} className="animate-spin text-purple-500 mx-auto mb-3" />
          <p className="text-purple-800 dark:text-purple-300 font-medium">
            {t('stripDesignIAProposal.loadingAnalyzing')}
          </p>
          <p className="text-sm text-purple-600 dark:text-purple-400 mt-1">
            {t('stripDesignIAProposal.loadingSearching')} <strong>{form.material_grade}</strong> {t('stripDesignIAProposal.loadingThickness')} <strong>{form.thickness_mm} {t('stripDesignIAProposal.loadingMmUnit')}</strong>
          </p>
        </div>
      )}

      {/* Resultado */}
      {result && !loading && (
        <div className="space-y-4">
          {/* Propuesta */}
          {result.proposal && !result.proposal.raw_response ? (
            <div className="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-green-200 dark:border-green-800 p-6">
              <div className="flex items-center gap-2 mb-4">
                <CheckCircle size={20} className="text-green-500" />
                <h3 className="text-lg font-semibold text-gray-800 dark:text-gray-100">{t('stripDesignIAProposal.proposalTitle')}</h3>
                {result.model_used && (
                  <span className="text-xs bg-purple-100 dark:bg-purple-900/30 text-purple-700 dark:text-purple-300 px-2 py-0.5 rounded-full">
                    {result.model_used}
                  </span>
                )}
              </div>

              <div className="grid grid-cols-2 md:grid-cols-4 gap-4 mb-4">
                <ProposalCard label={t('stripDesignIAProposal.cardStages')} value={String(result.proposal.num_stages || '-')} />
                <ProposalCard label={t('stripDesignIAProposal.cardStripWidth')} value={result.proposal.strip_width_mm ? `${result.proposal.strip_width_mm} mm` : '-'} />
                <ProposalCard label={t('stripDesignIAProposal.cardProgression')} value={result.proposal.progression_mm ? `${result.proposal.progression_mm} mm` : '-'} />
                <ProposalCard label={t('stripDesignIAProposal.cardUtilization')} value={result.proposal.material_utilization_pct ? `${result.proposal.material_utilization_pct}%` : '-'} highlight />
                <ProposalCard label={t('stripDesignIAProposal.cardForce')} value={result.proposal.press_force_kn ? `${result.proposal.press_force_kn} kN` : '-'} />
                <ProposalCard label={t('stripDesignIAProposal.cardSpeed')} value={result.proposal.press_speed_spm ? `${result.proposal.press_speed_spm} spm` : '-'} />
                <ProposalCard label={t('stripDesignIAProposal.cardPartsPerStroke')} value={String(result.proposal.parts_per_stroke || 1)} />
              </div>

              {/* Etapas propuestas */}
              {result.proposal.stages && result.proposal.stages.length > 0 && (
                <div className="mb-4">
                  <h4 className="text-sm font-semibold text-gray-600 dark:text-gray-400 mb-2">{t('stripDesignIAProposal.stagesProposedTitle')}</h4>
                  <div className="overflow-x-auto">
                    <table className="min-w-full text-sm">
                      <thead>
                        <tr className="border-b dark:border-gray-600">
                          <th className="text-left py-2 px-3 font-semibold text-gray-600 dark:text-gray-300">{t('stripDesignIAProposal.stageTableStage')}</th>
                          <th className="text-left py-2 px-3 font-semibold text-gray-600 dark:text-gray-300">{t('stripDesignIAProposal.stageTableOperations')}</th>
                          <th className="text-left py-2 px-3 font-semibold text-gray-600 dark:text-gray-300">{t('stripDesignIAProposal.stageTableNotes')}</th>
                        </tr>
                      </thead>
                      <tbody>
                        {result.proposal.stages.map((s, i) => (
                          <tr key={i} className="border-b dark:border-gray-700">
                            <td className="py-2 px-3 font-mono font-semibold">{s.stage}</td>
                            <td className="py-2 px-3">
                              <div className="flex flex-wrap gap-1">
                                {s.operations.map((op, j) => (
                                  <span key={j} className="px-2 py-0.5 bg-blue-50 dark:bg-blue-900/30 text-blue-700 dark:text-blue-300 rounded text-xs">
                                    {op}
                                  </span>
                                ))}
                              </div>
                            </td>
                            <td className="py-2 px-3 text-xs text-gray-500 dark:text-gray-400">{s.notes || ''}</td>
                          </tr>
                        ))}
                      </tbody>
                    </table>
                  </div>
                </div>
              )}

              {/* Rationale */}
              {result.proposal.rationale && (
                <div className="bg-gray-50 dark:bg-gray-900 rounded-lg p-4 mb-4">
                  <h4 className="text-sm font-semibold text-gray-600 dark:text-gray-400 mb-1">{t('stripDesignIAProposal.rationaleTitle')}</h4>
                  <p className="text-sm text-gray-700 dark:text-gray-300 whitespace-pre-wrap">{result.proposal.rationale}</p>
                </div>
              )}

              {/* Warnings */}
              {result.proposal.warnings && result.proposal.warnings.length > 0 && (
                <div className="space-y-2 mb-4">
                  {result.proposal.warnings.map((w, i) => (
                    <div key={i} className="flex items-start gap-2 bg-yellow-50 dark:bg-yellow-900/20 rounded-lg p-3 border border-yellow-200 dark:border-yellow-800">
                      <AlertTriangle size={14} className="text-yellow-600 dark:text-yellow-400 mt-0.5 flex-shrink-0" />
                      <span className="text-sm text-yellow-800 dark:text-yellow-300">{w}</span>
                    </div>
                  ))}
                </div>
              )}

              {/* Aceptar como base */}
              <div className="flex justify-end">
                <Button
                  icon={<ArrowRight size={16} />}
                  onClick={handleAcceptAsBase}
                  loading={creating}
                  className="bg-green-600 hover:bg-green-700 text-white border-0"
                >
                  {t('stripDesignIAProposal.buttonAcceptAsBase')}
                </Button>
              </div>
            </div>
          ) : result.proposal?.raw_response ? (
            <div className="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-yellow-200 dark:border-yellow-800 p-6">
              <h3 className="text-lg font-semibold text-gray-800 dark:text-gray-100 mb-3">{t('stripDesignIAProposal.responseUnformatted')}</h3>
              <pre className="text-sm bg-gray-50 dark:bg-gray-900 rounded-lg p-4 overflow-x-auto whitespace-pre-wrap text-gray-700 dark:text-gray-300">
                {result.proposal.raw_response}
              </pre>
            </div>
          ) : (
            <div className="bg-yellow-50 dark:bg-yellow-900/20 rounded-xl border border-yellow-200 dark:border-yellow-800 p-6 text-center">
              <AlertTriangle size={24} className="text-yellow-500 mx-auto mb-2" />
              <p className="text-yellow-800 dark:text-yellow-300">{t('stripDesignIAProposal.noProposalError')}</p>
            </div>
          )}

          {/* Diseños de referencia */}
          {result.references && result.references.length > 0 && (
            <div className="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 p-6">
              <h3 className="text-lg font-semibold text-gray-800 dark:text-gray-100 mb-3">
                {t('stripDesignIAProposal.referenceDesignsTitle')} ({result.references_count})
              </h3>
              <div className="space-y-3">
                {result.references.map((ref, i) => (
                  <div
                    key={i}
                    className="bg-gray-50 dark:bg-gray-900 rounded-lg p-4 border border-gray-200 dark:border-gray-700 hover:border-blue-300 dark:hover:border-blue-600 cursor-pointer transition-colors"
                    onClick={() => navigate(`/strip-designs/${ref.id}`)}
                  >
                    <div className="flex items-center justify-between mb-1">
                      <span className="font-semibold text-gray-800 dark:text-gray-100 font-mono">
                        {String(ref.die_number || '-')}
                      </span>
                      <span className="text-xs px-2 py-0.5 rounded-full bg-gray-100 dark:bg-gray-700 text-gray-600 dark:text-gray-300">
                        {String(ref.quality_outcome || 'pendiente')}
                      </span>
                    </div>
                    <div className="grid grid-cols-4 gap-2 text-xs text-gray-500 dark:text-gray-400">
                      <span>{String(ref.num_stages || '?')} etapas</span>
                      <span>Ancho: {String(ref.strip_width_mm || '-')} mm</span>
                      <span>Paso: {String(ref.progression_mm || '-')} mm</span>
                      <span>Aprov: {ref.material_utilization_pct != null ? `${Number(ref.material_utilization_pct).toFixed(1)}%` : '-'}</span>
                    </div>
                    {ref.design_rationale ? (
                      <p className="text-xs text-gray-500 dark:text-gray-400 mt-1 line-clamp-1">{String(ref.design_rationale)}</p>
                    ) : null}
                  </div>
                ))}
              </div>
            </div>
          )}
        </div>
      )}
    </div>
  )
}

function ProposalCard({ label, value, highlight }: { label: string; value: string; highlight?: boolean }) {
  return (
    <div className={`rounded-lg p-3 ${highlight ? 'bg-green-50 dark:bg-green-900/20 border border-green-200 dark:border-green-700' : 'bg-gray-50 dark:bg-gray-900'}`}>
      <div className="text-xs text-gray-500 dark:text-gray-400 mb-1">{label}</div>
      <div className={`text-lg font-bold ${highlight ? 'text-green-700 dark:text-green-300' : 'text-gray-800 dark:text-gray-100'}`}>{value}</div>
    </div>
  )
}
