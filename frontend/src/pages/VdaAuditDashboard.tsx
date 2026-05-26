/**
 * VdaAuditDashboard — PaverBD
 * Gestión de auditorías VDA 6.3: resumen, elementos P1-P7 y nueva auditoría.
 */
import { useState, useCallback, useEffect } from 'react'
import { useTranslation } from 'react-i18next'
import {
  Shield,
  ClipboardCheck,
  BarChart3,
  Calendar,
  User,
  RefreshCw,
  Plus,
  CheckCircle2,
  AlertTriangle,
  XCircle,
} from 'lucide-react'
import api, { getErrorMessage } from '../services/api'

 
type R = Record<string, any>

// ────────────────────────────────────────────────────────────
// Helpers
// ────────────────────────────────────────────────────────────
function scoreColor(score: number | null | undefined): string {
  if (score == null) return 'text-slate-400'
  if (score >= 8) return 'text-green-400'
  if (score >= 5) return 'text-amber-400'
  return 'text-red-400'
}

function scoreBg(score: number | null | undefined): string {
  if (score == null) return 'bg-slate-700/40'
  if (score >= 8) return 'bg-green-500/15 border border-green-500/30'
  if (score >= 5) return 'bg-amber-500/15 border border-amber-500/30'
  return 'bg-red-500/15 border border-red-500/30'
}

function StatusBadge({ score }: { score: number | null | undefined }) {
  if (score == null) return <span className="text-xs text-slate-500">—</span>
  const icon = score >= 8
    ? <CheckCircle2 className="w-3.5 h-3.5 text-green-400" />
    : score >= 5
      ? <AlertTriangle className="w-3.5 h-3.5 text-amber-400" />
      : <XCircle className="w-3.5 h-3.5 text-red-400" />
  return (
    <span className={`inline-flex items-center gap-1 text-xs px-2 py-0.5 rounded-full font-medium ${scoreBg(score)} ${scoreColor(score)}`}>
      {icon}
      {score.toFixed(1)}
    </span>
  )
}

function KpiCard({ icon: Icon, label, value, sub, color }: {
  icon: React.ElementType
  label: string
  value: string | number
  sub?: string
  color?: string
}) {
  return (
    <div className="bg-slate-800/50 rounded-xl border border-slate-700/50 p-5">
      <div className="flex items-start justify-between">
        <div>
          <p className="text-xs text-slate-400 mb-1">{label}</p>
          <p className={`text-2xl font-bold ${color ?? 'text-white'}`}>{value}</p>
          {sub && <p className="text-xs text-slate-400 mt-1">{sub}</p>}
        </div>
        <div className="w-10 h-10 rounded-lg bg-slate-700/60 flex items-center justify-center">
          <Icon className={`w-5 h-5 ${color ?? 'text-[#c8a96e]'}`} />
        </div>
      </div>
    </div>
  )
}

// ────────────────────────────────────────────────────────────
// Tab 1: Resumen
// ────────────────────────────────────────────────────────────
function TabResumen() {
  const { t } = useTranslation()
  const [audits, setAudits] = useState<R[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')

  const load = useCallback(async () => {
    try {
      setLoading(true)
      setError('')
      const res = await api.get('/api/v2/quality/vda/audits')
      const data: R[] = Array.isArray(res.data)
        ? res.data
        : (res.data?.items ?? res.data?.data ?? [])
      setAudits(data)
    } catch (e) {
      setError(getErrorMessage(e))
    } finally {
      setLoading(false)
    }
  }, [])

  useEffect(() => { load() }, [load])

  const completed = audits.filter(a => a.status === 'completed' || a.status === 'cerrada' || a.completed_at)
  const scores = audits
    .map(a => a.overall_score ?? a.score ?? a.average_score)
    .filter((s): s is number => s != null)
  const avgScore = scores.length > 0 ? (scores.reduce((a, b) => a + b, 0) / scores.length).toFixed(1) : '—'
  const lastAudit = audits.length > 0
    ? (audits[0].audit_date ?? audits[0].created_at ?? '—')
    : '—'
  const lastAuditDate = lastAudit !== '—' ? new Date(lastAudit).toLocaleDateString('es-ES') : '—'

  return (
    <div className="space-y-6">
      {/* KPIs */}
      <div className="grid grid-cols-1 sm:grid-cols-3 gap-4">
        <KpiCard
          icon={ClipboardCheck}
          label={t('vda.completedAudits', 'Auditorías completadas')}
          value={loading ? '...' : completed.length}
          sub={t('vda.ofTotal', `de ${audits.length} total`)}
        />
        <KpiCard
          icon={BarChart3}
          label={t('vda.avgScore', 'Score promedio')}
          value={loading ? '...' : avgScore}
          sub={t('vda.scale', 'Escala 0-10')}
          color={
            avgScore === '—' ? undefined
              : Number(avgScore) >= 8 ? 'text-green-400'
                : Number(avgScore) >= 5 ? 'text-amber-400'
                  : 'text-red-400'
          }
        />
        <KpiCard
          icon={Calendar}
          label={t('vda.lastAudit', 'Última auditoría')}
          value={loading ? '...' : lastAuditDate}
        />
      </div>

      {/* Error */}
      {error && (
        <div className="bg-red-500/20 border border-red-500/30 text-red-300 p-3 rounded-lg text-sm">{error}</div>
      )}

      {/* Table */}
      <div className="bg-slate-800/50 rounded-xl border border-slate-700/50 overflow-hidden">
        <div className="px-5 py-4 border-b border-slate-700/50 flex items-center justify-between">
          <h2 className="text-sm font-semibold text-slate-200">
            {t('vda.recentAudits', 'Auditorías recientes')}
          </h2>
          <button onClick={load} disabled={loading} className="text-xs text-slate-400 hover:text-slate-200 flex items-center gap-1">
            <RefreshCw size={12} className={loading ? 'animate-spin' : ''} />
            {t('common.refresh', 'Actualizar')}
          </button>
        </div>

        {loading ? (
          <div className="flex items-center justify-center py-12">
            <RefreshCw className="animate-spin text-[#c8a96e]" size={24} />
          </div>
        ) : audits.length === 0 ? (
          <div className="text-center py-12 text-slate-400">
            <Shield size={36} className="mx-auto mb-3 opacity-40" />
            <p className="text-sm">{t('vda.noAudits', 'No hay auditorías registradas')}</p>
          </div>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="border-b border-slate-700/50">
                  <th className="text-left px-5 py-3 text-xs font-medium text-slate-400">{t('vda.process', 'Proceso')}</th>
                  <th className="text-left px-5 py-3 text-xs font-medium text-slate-400">{t('vda.auditor', 'Auditor')}</th>
                  <th className="text-left px-5 py-3 text-xs font-medium text-slate-400">{t('vda.date', 'Fecha')}</th>
                  <th className="text-left px-5 py-3 text-xs font-medium text-slate-400">{t('vda.score', 'Score')}</th>
                  <th className="text-left px-5 py-3 text-xs font-medium text-slate-400">{t('vda.status', 'Estado')}</th>
                </tr>
              </thead>
              <tbody>
                {audits.slice(0, 20).map((a, i) => (
                  <tr key={a.id ?? i} className="border-b border-slate-700/30 hover:bg-slate-700/20 transition-colors">
                    <td className="px-5 py-3 text-slate-200">{a.process_name ?? a.process ?? `Proceso ${i + 1}`}</td>
                    <td className="px-5 py-3 text-slate-300">
                      <div className="flex items-center gap-1.5">
                        <User size={12} className="text-slate-400" />
                        {a.auditor_name ?? a.auditor ?? '—'}
                      </div>
                    </td>
                    <td className="px-5 py-3 text-slate-400">
                      {a.audit_date ? new Date(a.audit_date).toLocaleDateString('es-ES') : '—'}
                    </td>
                    <td className="px-5 py-3">
                      <StatusBadge score={a.overall_score ?? a.score ?? a.average_score} />
                    </td>
                    <td className="px-5 py-3">
                      <span className={`text-xs px-2 py-0.5 rounded-full ${
                        a.status === 'completed' || a.status === 'cerrada'
                          ? 'bg-green-500/15 text-green-400'
                          : a.status === 'in_progress' || a.status === 'en_curso'
                            ? 'bg-amber-500/15 text-amber-400'
                            : 'bg-slate-700 text-slate-300'
                      }`}>
                        {a.status ?? 'borrador'}
                      </span>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </div>
    </div>
  )
}

// ────────────────────────────────────────────────────────────
// Tab 2: Elementos de Proceso
// ────────────────────────────────────────────────────────────
function TabElementos() {
  const { t } = useTranslation()
  const [elements, setElements] = useState<R[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')
  const [openEl, setOpenEl] = useState<number | null>(null)

  const load = useCallback(async () => {
    try {
      setLoading(true)
      setError('')
      const res = await api.get('/api/v2/quality/vda/elements')
      const data: R[] = Array.isArray(res.data)
        ? res.data
        : (res.data?.items ?? res.data?.data ?? [])
      setElements(data)
    } catch (e) {
      setError(getErrorMessage(e))
    } finally {
      setLoading(false)
    }
  }, [])

  useEffect(() => { load() }, [load])

  return (
    <div className="space-y-4">
      {error && (
        <div className="bg-red-500/20 border border-red-500/30 text-red-300 p-3 rounded-lg text-sm">{error}</div>
      )}

      {loading ? (
        <div className="flex items-center justify-center py-16">
          <RefreshCw className="animate-spin text-[#c8a96e]" size={28} />
        </div>
      ) : elements.length === 0 ? (
        <div className="text-center py-16 text-slate-400">
          <ClipboardCheck size={40} className="mx-auto mb-3 opacity-40" />
          <p className="text-sm">{t('vda.noElements', 'No se encontraron elementos VDA')}</p>
        </div>
      ) : (
        elements.map(el => (
          <div key={el.id ?? el.code} className="bg-slate-800/50 rounded-xl border border-slate-700/50 overflow-hidden">
            <button
              className="w-full flex items-center justify-between px-5 py-4 hover:bg-slate-700/30 transition-colors"
              onClick={() => setOpenEl(openEl === el.id ? null : el.id)}
            >
              <div className="flex items-center gap-3">
                <span className="w-10 h-10 rounded-lg bg-[#c8a96e]/15 flex items-center justify-center text-sm font-bold text-[#c8a96e]">
                  {el.code ?? el.element_code ?? '?'}
                </span>
                <div className="text-left">
                  <p className="text-sm font-medium text-slate-100">{el.name ?? el.element_name}</p>
                  {el.description && (
                    <p className="text-xs text-slate-400 mt-0.5">{el.description}</p>
                  )}
                </div>
              </div>
              <div className="flex items-center gap-3">
                {el.question_count != null && (
                  <span className="text-xs text-slate-400">
                    {el.question_count} {t('vdaAuditDashboard.questions', 'preguntas')}
                  </span>
                )}
                <span className="text-slate-400 text-xs">{openEl === el.id ? '▲' : '▼'}</span>
              </div>
            </button>

            {openEl === el.id && (
              <div className="border-t border-slate-700/50 px-5 py-4">
                {Array.isArray(el.questions) && el.questions.length > 0 ? (
                  <div className="space-y-2">
                    {el.questions.map((q: R, qi: number) => (
                      <div key={q.id ?? qi} className="flex items-start gap-3 py-2 border-b border-slate-700/30 last:border-0">
                        <span className="flex-shrink-0 text-xs font-mono bg-slate-700 text-slate-300 px-1.5 py-0.5 rounded mt-0.5">
                          {q.question_number ?? q.number ?? `Q${qi + 1}`}
                        </span>
                        <p className="text-sm text-slate-300 flex-1">{q.question_text ?? q.text ?? q.question}</p>
                        {q.weight != null && (
                          <span className="flex-shrink-0 text-xs text-slate-400">
                            {t('vdaAuditDashboard.weight', 'Peso')}: {q.weight}
                          </span>
                        )}
                      </div>
                    ))}
                  </div>
                ) : (
                  <p className="text-xs text-slate-500 text-center py-2">
                    {t('vdaAuditDashboard.noQuestionsLoaded', 'Preguntas no cargadas en este endpoint')}
                  </p>
                )}
              </div>
            )}
          </div>
        ))
      )}
    </div>
  )
}

// ────────────────────────────────────────────────────────────
// Tab 3: Nueva Auditoría
// ────────────────────────────────────────────────────────────
const PROCESS_ELEMENTS = ['P1', 'P2', 'P3', 'P4', 'P5', 'P6', 'P7'] as const
type PElement = (typeof PROCESS_ELEMENTS)[number]

const getProcessLabels = (t: ReturnType<typeof useTranslation>['t']): Record<PElement, string> => ({
  P1: t('vdaAuditDashboard.p1Label', 'P1 — Gestión del Proyecto'),
  P2: t('vdaAuditDashboard.p2Label', 'P2 — Gestión del Riesgo'),
  P3: t('vdaAuditDashboard.p3Label', 'P3 — Planificación de la Calidad'),
  P4: t('vdaAuditDashboard.p4Label', 'P4 — Personal, Calificación y Capacitación'),
  P5: t('vdaAuditDashboard.p5Label', 'P5 — Proceso de Entrada de Material'),
  P6: t('vdaAuditDashboard.p6Label', 'P6 — Análisis del Proceso de Producción'),
  P7: t('vdaAuditDashboard.p7Label', 'P7 — Soporte al Cliente, Satisfacción y Servicio'),
})

function TabNuevaAuditoria() {
  const { t } = useTranslation()
  const [proceso, setProceso] = useState('')
  const [fecha, setFecha] = useState(new Date().toISOString().split('T')[0])
  const [auditor, setAuditor] = useState('')
  const [scores, setScores] = useState<Partial<Record<PElement, string>>>({})
  const [saving, setSaving] = useState(false)
  const [success, setSuccess] = useState(false)
  const [error, setError] = useState('')

  const setScore = (el: PElement, val: string) => {
    setScores(prev => ({ ...prev, [el]: val }))
  }

  const handleSubmit = async () => {
    if (!proceso || !fecha || !auditor) {
      setError(t('vda.requiredFields', 'Proceso, fecha y auditor son obligatorios'))
      return
    }

    const scoreEntries = PROCESS_ELEMENTS.map(el => ({
      element: el,
      score: scores[el] !== undefined && scores[el] !== '' ? parseFloat(scores[el]!) : null,
    }))

    try {
      setSaving(true)
      setError('')
      await api.post('/api/v2/quality/vda/audits', {
        process_name: proceso,
        audit_date: fecha,
        auditor_name: auditor,
        scores: scoreEntries,
      })
      setSuccess(true)
      setTimeout(() => setSuccess(false), 4000)
      setProceso('')
      setAuditor('')
      setScores({})
    } catch (e) {
      setError(getErrorMessage(e))
    } finally {
      setSaving(false)
    }
  }

  return (
    <div className="space-y-6 max-w-3xl">
      {success && (
        <div className="bg-green-500/20 border border-green-500/30 text-green-300 p-3 rounded-lg text-sm flex items-center gap-2">
          <CheckCircle2 size={16} />
          {t('vda.auditCreated', 'Auditoría creada correctamente')}
        </div>
      )}
      {error && (
        <div className="bg-red-500/20 border border-red-500/30 text-red-300 p-3 rounded-lg text-sm">{error}</div>
      )}

      {/* Cabecera */}
      <div className="bg-slate-800/50 rounded-xl border border-slate-700/50 p-5 space-y-4">
        <h3 className="text-sm font-semibold text-slate-200">{t('vda.auditInfo', 'Información de la auditoría')}</h3>
        <div className="grid grid-cols-1 sm:grid-cols-3 gap-4">
          <div>
            <label className="block text-xs text-slate-400 mb-1">{t('vda.process', 'Proceso')} *</label>
            <input
              type="text"
              value={proceso}
              onChange={e => setProceso(e.target.value)}
              placeholder={t('vda.processPlaceholder', 'Ej: Línea de prensas A')}
              className="w-full bg-slate-700/60 border border-slate-600 text-slate-100 text-sm rounded-lg px-3 py-2 placeholder-slate-500 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/40"
            />
          </div>
          <div>
            <label className="block text-xs text-slate-400 mb-1">{t('vda.date', 'Fecha')} *</label>
            <input
              type="date"
              value={fecha}
              onChange={e => setFecha(e.target.value)}
              className="w-full bg-slate-700/60 border border-slate-600 text-slate-100 text-sm rounded-lg px-3 py-2 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/40"
            />
          </div>
          <div>
            <label className="block text-xs text-slate-400 mb-1">{t('vda.auditor', 'Auditor')} *</label>
            <input
              type="text"
              value={auditor}
              onChange={e => setAuditor(e.target.value)}
              placeholder={t('vda.auditorPlaceholder', 'Nombre del auditor')}
              className="w-full bg-slate-700/60 border border-slate-600 text-slate-100 text-sm rounded-lg px-3 py-2 placeholder-slate-500 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/40"
            />
          </div>
        </div>
      </div>

      {/* Grid scoring P1-P7 */}
      <div className="bg-slate-800/50 rounded-xl border border-slate-700/50 p-5 space-y-4">
        <h3 className="text-sm font-semibold text-slate-200">
          {t('vda.scoringGrid', 'Puntuación por elemento (0-10)')}
        </h3>
        <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
          {PROCESS_ELEMENTS.map(el => {
            const val = scores[el] ?? ''
            const numVal = val !== '' ? parseFloat(val) : null
            return (
              <div key={el} className={`rounded-lg p-4 ${scoreBg(numVal)}`}>
                <div className="flex items-center justify-between mb-2">
                  <div>
                    <p className="text-xs font-semibold text-slate-200">{el}</p>
                    <p className="text-xs text-slate-400 mt-0.5">{getProcessLabels(t)[el].replace(`${el} — `, '')}</p>
                  </div>
                  {numVal != null && (
                    <span className={`text-xl font-bold ${scoreColor(numVal)}`}>{numVal.toFixed(1)}</span>
                  )}
                </div>
                <input
                  type="number"
                  min={0}
                  max={10}
                  step={0.1}
                  value={val}
                  onChange={e => setScore(el, e.target.value)}
                  placeholder="—"
                  className="w-full bg-slate-700/60 border border-slate-600 text-slate-100 text-sm rounded-lg px-3 py-2 placeholder-slate-500 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/40"
                />
              </div>
            )
          })}
        </div>

        {/* Score promedio */}
        {Object.values(scores).some(s => s !== '') && (() => {
          const vals = Object.values(scores)
            .filter(s => s !== '' && s != null)
            .map(s => parseFloat(s!))
            .filter(n => !isNaN(n))
          const avg = vals.length > 0 ? (vals.reduce((a, b) => a + b, 0) / vals.length) : null
          return avg != null ? (
            <div className="flex items-center justify-end gap-2 pt-2 border-t border-slate-700/30">
              <span className="text-sm text-slate-400">{t('vda.avgScore', 'Score promedio')}:</span>
              <span className={`text-lg font-bold ${scoreColor(avg)}`}>{avg.toFixed(2)}</span>
            </div>
          ) : null
        })()}
      </div>

      {/* Botón guardar */}
      <button
        onClick={handleSubmit}
        disabled={saving}
        className="flex items-center gap-2 px-6 py-3 bg-[#c8a96e] hover:bg-[#b8945a] text-slate-900 font-semibold text-sm rounded-xl transition-colors disabled:opacity-50"
      >
        {saving
          ? <RefreshCw size={16} className="animate-spin" />
          : <Plus size={16} />
        }
        {saving
          ? t('vda.saving', 'Guardando...')
          : t('vda.createAudit', 'Crear auditoría')
        }
      </button>
    </div>
  )
}

// ────────────────────────────────────────────────────────────
// Main component
// ────────────────────────────────────────────────────────────
type Tab = 'resumen' | 'elementos' | 'nueva'

const TABS: { id: Tab; labelKey: string; defaultLabel: string }[] = [
  { id: 'resumen',   labelKey: 'vda.tabSummary',   defaultLabel: 'Resumen' },
  { id: 'elementos', labelKey: 'vda.tabElements',  defaultLabel: 'Elementos P1-P7' },
  { id: 'nueva',     labelKey: 'vda.tabNewAudit',  defaultLabel: 'Nueva Auditoría' },
]

export default function VdaAuditDashboard() {
  const { t } = useTranslation()
  const [activeTab, setActiveTab] = useState<Tab>('resumen')

  return (
    <div className="space-y-6 p-1">
      {/* Header */}
      <div className="flex items-center gap-3">
        <Shield className="text-[#c8a96e]" size={28} />
        <div>
          <h1 className="text-2xl font-bold text-gray-100">
            {t('vda.title', 'Auditorias VDA 6.3')}
          </h1>
          <p className="text-sm text-slate-400 mt-0.5">
            {t('vda.subtitle', 'Gestión de auditorías de proceso según VDA 6.3')}
          </p>
        </div>
      </div>

      {/* Tabs */}
      <div className="flex gap-1 bg-slate-800/50 rounded-xl p-1 w-fit">
        {TABS.map(tab => (
          <button
            key={tab.id}
            onClick={() => setActiveTab(tab.id)}
            className={`px-4 py-2 text-sm font-medium rounded-lg transition-colors ${
              activeTab === tab.id
                ? 'bg-[#c8a96e] text-slate-900'
                : 'text-slate-400 hover:text-slate-200 hover:bg-slate-700/50'
            }`}
          >
            {t(tab.labelKey, tab.defaultLabel)}
          </button>
        ))}
      </div>

      {/* Tab content */}
      {activeTab === 'resumen'   && <TabResumen />}
      {activeTab === 'elementos' && <TabElementos />}
      {activeTab === 'nueva'     && <TabNuevaAuditoria />}
    </div>
  )
}
