/**
 * SuggestionBox.tsx - Buzón de Sugerencias / Sensor del PGO
 * PaverBD - Migration 079 + 101 (Gemini Gaps)
 *
 * Funciónalidades:
 * - Tipo entrada: Mejora / Queja / Denuncia Etica / Seguridad
 * - Prioridad: Baja / Media / Alta / Critica
 * - Protección "Juez y Parte": check involucra al jefe
 * - Anonimato real (NULL en proposer_id)
 * - Texto publico sanitizado para muro
 * - Impacto economico + recompensas
 * - Adjuntos/evidencia
 */
import { useState, useEffect, useCallback, type FormEvent } from 'react'
import { useTranslation } from 'react-i18next'
import { clsx } from 'clsx'
import { suggestionsApi, getErrorMessage } from '../services/api'
import { useAuth } from '../contexts/AuthContext'
import {
  Lightbulb, Plus, X, Send, MessageSquare, AlertTriangle,
  Shield, Leaf, Target, Users, DollarSign, GraduationCap, Cog,
  CheckCircle2, Clock, Database, Monitor, Wrench, Factory, Truck,
  Eye, TrendingUp, FileText,
} from 'lucide-react'

interface Suggestion {
  id: string
  proposal_code: string
  title: string
  description: string
  category: string
  status: string
  entry_type: string
  priority: string
  expected_benefit: string | null
  estimated_saving_eur: number | null
  actual_saving_eur: number | null
  is_anonymous: boolean
  proposer_name: string
  response_text: string | null
  responded_at: string | null
  responder_name: string | null
  action_taken: string | null
  involves_department_head: boolean
  is_public: boolean
  public_title: string | null
  public_description: string | null
  created_at: string
  completion_date: string | null
}

const getCategoryLabel = (t: (key: string) => string, value: string): string => {
  const labels: Record<string, string> = {
    safety: t('suggestionBox.category.safety'),
    quality: t('suggestionBox.category.quality'),
    productivity: t('suggestionBox.category.productivity'),
    ergonomics: t('suggestionBox.category.ergonomics'),
    environment: t('suggestionBox.category.environment'),
    cost_reduction: t('suggestionBox.category.costReduction'),
    communication: t('suggestionBox.category.communication'),
    training: t('suggestionBox.category.training'),
    base_de_datos: t('suggestionBox.category.database'),
    it: t('suggestionBox.category.it'),
    mantenimiento: t('suggestionBox.category.maintenance'),
    produccion: t('suggestionBox.category.production'),
    logistica: t('suggestionBox.category.logistics'),
    general: t('suggestionBox.category.general'),
  }
  return labels[value] || value
}

const CATEGORIES = [
  { value: 'safety', icon: Shield, color: 'bg-red-100 text-red-700' },
  { value: 'quality', icon: Target, color: 'bg-blue-100 text-blue-700' },
  { value: 'productivity', icon: Cog, color: 'bg-emerald-100 text-emerald-700' },
  { value: 'ergonomics', icon: Users, color: 'bg-purple-100 text-purple-700' },
  { value: 'environment', icon: Leaf, color: 'bg-green-100 text-green-700' },
  { value: 'cost_reduction', icon: DollarSign, color: 'bg-amber-100 text-amber-700' },
  { value: 'communication', icon: MessageSquare, color: 'bg-sky-100 text-sky-700' },
  { value: 'training', icon: GraduationCap, color: 'bg-indigo-100 text-indigo-700' },
  { value: 'base_de_datos', icon: Database, color: 'bg-violet-100 text-violet-700' },
  { value: 'it', icon: Monitor, color: 'bg-cyan-100 text-cyan-700' },
  { value: 'mantenimiento', icon: Wrench, color: 'bg-orange-100 text-orange-700' },
  { value: 'produccion', icon: Factory, color: 'bg-teal-100 text-teal-700' },
  { value: 'logistica', icon: Truck, color: 'bg-lime-100 text-lime-700' },
  { value: 'general', icon: MessageSquare, color: 'bg-gray-100 text-gray-700' },
]

const getEntryTypeLabel = (t: (key: string) => string, value: string): string => {
  const labels: Record<string, string> = {
    mejora: t('suggestionBox.entryType.improvement'),
    queja: t('suggestionBox.entryType.complaint'),
    denuncia: t('suggestionBox.entryType.ethics'),
    seguridad: t('suggestionBox.entryType.security'),
  }
  return labels[value] || value
}

const ENTRY_TYPES = [
  { value: 'mejora', icon: '💡', color: 'text-amber-600' },
  { value: 'queja', icon: '⚠️', color: 'text-orange-600' },
  { value: 'denuncia', icon: '🚨', color: 'text-red-600' },
  { value: 'seguridad', icon: '🛡️', color: 'text-red-700' },
]

const getPriorityLabel = (t: (key: string) => string, value: string): string => {
  const labels: Record<string, string> = {
    baja: t('suggestionBox.priority.low'),
    media: t('suggestionBox.priority.medium'),
    alta: t('suggestionBox.priority.high'),
    critica: t('suggestionBox.priority.critical'),
  }
  return labels[value] || value
}

const PRIORITY_CONFIG: Record<string, { color: string }> = {
  baja: { color: 'bg-gray-100 text-gray-600' },
  media: { color: 'bg-blue-100 text-blue-600' },
  alta: { color: 'bg-orange-100 text-orange-700' },
  critica: { color: 'bg-red-100 text-red-700' },
}

const getStatusLabel = (t: (key: string) => string, value: string): string => {
  const labels: Record<string, string> = {
    submitted: t('suggestionBox.status.submitted'),
    under_review: t('suggestionBox.status.underReview'),
    approved: t('suggestionBox.status.approved'),
    in_progress: t('suggestionBox.status.inProgress'),
    implementing: t('suggestionBox.status.implementing'),
    completed: t('suggestionBox.status.completed'),
    rejected: t('suggestionBox.status.rejected'),
  }
  return labels[value] || value
}

const STATUS_CONFIG: Record<string, { color: string }> = {
  submitted: { color: 'bg-gray-100 text-gray-700' },
  under_review: { color: 'bg-yellow-100 text-yellow-700' },
  approved: { color: 'bg-blue-100 text-blue-700' },
  in_progress: { color: 'bg-indigo-100 text-indigo-700' },
  implementing: { color: 'bg-purple-100 text-purple-700' },
  completed: { color: 'bg-green-100 text-green-700' },
  rejected: { color: 'bg-red-100 text-red-700' },
}

function CategoryBadge({ category, t }: { category: string; t: (key: string) => string }) {
  const cat = CATEGORIES.find(c => c.value === category)
  if (!cat) return <span className="text-xs text-gray-600 dark:text-gray-300">{category}</span>
  const Icon = cat.icon
  return (
    <span className={clsx('inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-[11px] font-medium', cat.color)}>
      <Icon size={11} />
      {getCategoryLabel(t, category)}
    </span>
  )
}

function StatusBadge({ status, t }: { status: string; t: (key: string) => string }) {
  const s = STATUS_CONFIG[status] || { color: 'bg-gray-100 text-gray-700' }
  return (
    <span className={clsx('inline-flex items-center px-2 py-0.5 rounded-full text-[11px] font-medium', s.color)}>
      {getStatusLabel(t, status)}
    </span>
  )
}

function PriorityBadge({ priority, t }: { priority: string; t: (key: string) => string }) {
  const p = PRIORITY_CONFIG[priority] || { color: 'bg-gray-100 text-gray-600' }
  return (
    <span className={clsx('inline-flex items-center px-1.5 py-0.5 rounded text-[10px] font-semibold', p.color)}>
      {getPriorityLabel(t, priority)}
    </span>
  )
}

function EntryTypeBadge({ entryType, t }: { entryType: string; t: (key: string) => string }) {
  const et = ENTRY_TYPES.find(e => e.value === entryType)
  if (!et) return null
  return (
    <span className={clsx('text-[11px] font-medium', et.color)}>
      {et.icon} {getEntryTypeLabel(t, entryType)}
    </span>
  )
}

export default function SuggestionBox() {
  const { t } = useTranslation()
  const { user } = useAuth()
  const userLevel = user?.security_level ?? 1

  const [suggestions, setSuggestions] = useState<Suggestion[]>([])
  const [loading, setLoading] = useState(true)
  const [showCreate, setShowCreate] = useState(false)
  const [expandedId, setExpandedId] = useState<string | null>(null)
  const [filterCategory, setFilterCategory] = useState('')
  const [filterStatus, setFilterStatus] = useState('')
  const [filterType, setFilterType] = useState('')
  const [respondingId, setRespondingId] = useState<string | null>(null)
  const [responseText, setResponseText] = useState('')
  const [submitting, setSubmitting] = useState(false)

  // Create form state
  const [formTitle, setFormTitle] = useState('')
  const [formCategory, setFormCategory] = useState('')
  const [formDescription, setFormDescription] = useState('')
  const [formBenefit, setFormBenefit] = useState('')
  const [formSaving, setFormSaving] = useState('')
  const [formShowName, setFormShowName] = useState(false)
  const [formEntryType, setFormEntryType] = useState('mejora')
  const [formPriority, setFormPriority] = useState('media')
  const [formInvolvesHead, setFormInvolvesHead] = useState(false)

  const loadSuggestions = useCallback(async () => {
    setLoading(true)
    try {
      const params: Record<string, string> = {}
      if (filterCategory) params.category = filterCategory
      if (filterStatus) params.status = filterStatus
      if (filterType) params.entry_type = filterType
      const data = await suggestionsApi.list(params)
      setSuggestions(data)
    } catch {
      // handled by empty state
    } finally {
      setLoading(false)
    }
  }, [filterCategory, filterStatus, filterType])

  useEffect(() => { loadSuggestions() }, [loadSuggestions])

  async function handleCreate(e: FormEvent) {
    e.preventDefault()
    if (!formTitle || !formCategory || !formDescription) return
    if (formTitle.length < 5) { alert(t('suggestionBox.titleMinChars')); return }
    if (formDescription.length < 10) { alert(t('suggestionBox.descriptionMinChars')); return }
    setSubmitting(true)
    try {
      await suggestionsApi.create({
        title: formTitle,
        category: formCategory,
        description: formDescription,
        expected_benefit: formBenefit || undefined,
        estimated_saving_eur: formSaving ? parseFloat(formSaving) : undefined,
        is_anonymous: !formShowName,
        entry_type: formEntryType,
        priority: formPriority,
        involves_department_head: formInvolvesHead,
      })
      setShowCreate(false)
      setFormTitle(''); setFormCategory(''); setFormDescription('')
      setFormBenefit(''); setFormSaving(''); setFormShowName(false)
      setFormEntryType('mejora'); setFormPriority('media'); setFormInvolvesHead(false)
      loadSuggestions()
    } catch (err: unknown) {
      alert(getErrorMessage(err, t('suggestionBox.createError')))
    } finally {
      setSubmitting(false)
    }
  }

  async function handleRespond(id: string) {
    if (!responseText.trim()) return
    setSubmitting(true)
    try {
      await suggestionsApi.respond(id, { response_text: responseText })
      setRespondingId(null)
      setResponseText('')
      loadSuggestions()
    } catch (err) {
      alert(getErrorMessage(err, t('suggestionBox.respondError')))
    } finally {
      setSubmitting(false)
    }
  }

  async function handleStatusChange(id: string, newStatus: string) {
    try {
      await suggestionsApi.updateStatus(id, { status: newStatus })
      loadSuggestions()
    } catch {
      // silently handled
    }
  }

  const formatDate = (iso: string) => {
    const d = new Date(iso)
    return d.toLocaleDateString('es-ES', { day: '2-digit', month: 'short', year: 'numeric' })
  }

  return (
    <div className="max-w-7xl mx-auto">
      {/* Header */}
      <div className="flex items-center justify-between mb-6">
        <div className="flex items-center gap-3">
          <div className="w-10 h-10 bg-amber-100 rounded-xl flex items-center justify-center">
            <Lightbulb size={22} className="text-amber-600" />
          </div>
          <div>
            <h1 className="text-xl font-bold text-gray-800">{t('suggestionBox.title')}</h1>
            <p className="text-sm text-gray-600 dark:text-gray-300">
              {t('suggestionBox.subtitle')}
            </p>
          </div>
        </div>
        <button
          onClick={() => setShowCreate(true)}
          className="flex items-center gap-2 px-4 py-2.5 bg-amber-500 text-white rounded-xl hover:bg-amber-600 transition-colors font-medium text-sm shadow-sm"
        >
          <Plus size={16} />
          {t('suggestionBox.newEntry')}
        </button>
      </div>

      {/* Filters */}
      <div className="flex items-center gap-3 mb-4 flex-wrap">
        <select value={filterType} onChange={e => setFilterType(e.target.value)}
          className="px-3 py-2 border border-gray-200 rounded-lg text-sm bg-white focus:ring-2 focus:ring-amber-200 focus:border-amber-400 outline-none">
          <option value="">{t('suggestionBox.allTypes')}</option>
          {ENTRY_TYPES.map(et => <option key={et.value} value={et.value}>{et.icon} {getEntryTypeLabel(t, et.value)}</option>)}
        </select>
        <select value={filterCategory} onChange={e => setFilterCategory(e.target.value)}
          className="px-3 py-2 border border-gray-200 rounded-lg text-sm bg-white focus:ring-2 focus:ring-amber-200 focus:border-amber-400 outline-none">
          <option value="">{t('suggestionBox.allCategories')}</option>
          {CATEGORIES.map(c => <option key={c.value} value={c.value}>{getCategoryLabel(t, c.value)}</option>)}
        </select>
        <select value={filterStatus} onChange={e => setFilterStatus(e.target.value)}
          className="px-3 py-2 border border-gray-200 rounded-lg text-sm bg-white focus:ring-2 focus:ring-amber-200 focus:border-amber-400 outline-none">
          <option value="">{t('suggestionBox.allStatuses')}</option>
          {Object.keys(STATUS_CONFIG).map(k => <option key={k} value={k}>{getStatusLabel(t, k)}</option>)}
        </select>
        <span className="text-sm text-gray-500 dark:text-gray-400 ml-auto">
          {suggestions.length} {suggestions.length !== 1 ? t('suggestionBox.entries') : t('suggestionBox.entry')}
        </span>
      </div>

      {/* Table */}
      {loading ? (
        <div className="flex items-center justify-center py-16">
          <div className="animate-spin h-8 w-8 border-4 border-amber-400 border-t-transparent rounded-full" />
        </div>
      ) : suggestions.length === 0 ? (
        <div className="text-center py-16 bg-white rounded-xl border border-gray-100">
          <Lightbulb size={40} className="mx-auto text-gray-300 mb-3" />
          <p className="text-gray-600 dark:text-gray-300">{t('suggestionBox.emptyState')}</p>
        </div>
      ) : (
        <div className="bg-white rounded-xl border border-gray-100 overflow-hidden shadow-sm">
          <table className="w-full">
            <thead>
              <tr className="bg-gray-50 border-b border-gray-100">
                <th className="text-left px-4 py-3 text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase tracking-wider w-16">#</th>
                <th className="text-left px-4 py-3 text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase tracking-wider w-24">{t('suggestionBox.date')}</th>
                <th className="text-left px-4 py-3 text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase tracking-wider w-24">{t('suggestionBox.type')}</th>
                <th className="text-left px-4 py-3 text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase tracking-wider w-32">{t('suggestionBox.category')}</th>
                <th className="text-left px-4 py-3 text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase tracking-wider">{t('common.title')}</th>
                <th className="text-center px-4 py-3 text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase tracking-wider w-16">{t('suggestionBox.priority')}</th>
                <th className="text-left px-4 py-3 text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase tracking-wider w-24">{t('suggestionBox.status')}</th>
                <th className="text-center px-4 py-3 text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase tracking-wider w-16">{t('suggestionBox.response')}</th>
              </tr>
            </thead>
            <tbody>
              {suggestions.map((s, i) => (
                <SuggestionRow
                  key={s.id} suggestion={s} index={i}
                  expanded={expandedId === s.id}
                  onToggle={() => setExpandedId(expandedId === s.id ? null : s.id)}
                  userLevel={userLevel}
                  respondingId={respondingId}
                  onStartRespond={() => { setRespondingId(s.id); setResponseText('') }}
                  onCancelRespond={() => setRespondingId(null)}
                  responseText={responseText}
                  onResponseTextChange={setResponseText}
                  onSubmitRespond={() => handleRespond(s.id)}
                  onStatusChange={(status: string) => handleStatusChange(s.id, status)}
                  submitting={submitting}
                  formatDate={formatDate}
                />
              ))}
            </tbody>
          </table>
        </div>
      )}

      {/* Create Modal */}
      {showCreate && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/40 backdrop-blur-sm">
          <div className="bg-white rounded-2xl shadow-2xl w-full max-w-xl mx-4 max-h-[90vh] overflow-y-auto">
            <div className="flex items-center justify-between px-6 py-4 border-b border-gray-100">
              <div className="flex items-center gap-2">
                <Lightbulb size={20} className="text-amber-500" />
                <h2 className="text-lg font-bold text-gray-800">{t('suggestionBox.yourVoiceInPaver')}</h2>
              </div>
              <button onClick={() => setShowCreate(false)} className="p-1 hover:bg-gray-100 rounded-lg">
                <X size={18} className="text-gray-500 dark:text-gray-400" />
              </button>
            </div>
            <form onSubmit={handleCreate} className="p-6 space-y-4">
              {/* Entry Type */}
              <div>
                <label className="block text-sm font-medium text-gray-700 mb-2">{t('suggestionBox.entryType')} *</label>
                <div className="grid grid-cols-2 gap-2">
                  {ENTRY_TYPES.map(et => (
                    <button key={et.value} type="button"
                      onClick={() => setFormEntryType(et.value)}
                      className={clsx(
                        'flex items-center gap-2 px-3 py-2.5 rounded-lg border text-sm font-medium transition-all',
                        formEntryType === et.value
                          ? 'border-amber-400 bg-amber-50 text-amber-800 ring-2 ring-amber-200'
                          : 'border-gray-200 text-gray-600 hover:border-gray-300'
                      )}
                    >
                      <span>{et.icon}</span>
                      <span>{getEntryTypeLabel(t, et.value)}</span>
                    </button>
                  ))}
                </div>
              </div>

              {/* Priority + Category row */}
              <div className="grid grid-cols-2 gap-3">
                <div>
                  <label className="block text-sm font-medium text-gray-700 mb-1">{t('suggestionBox.priorityLabel')} *</label>
                  <select value={formPriority} onChange={e => setFormPriority(e.target.value)}
                    className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:ring-2 focus:ring-amber-200 focus:border-amber-400 outline-none">
                    <option value="baja">{t('suggestionBox.low')}</option>
                    <option value="media">{t('suggestionBox.medium')}</option>
                    <option value="alta">{t('suggestionBox.high')}</option>
                    <option value="critica">{t('suggestionBox.critical')}</option>
                  </select>
                </div>
                <div>
                  <label className="block text-sm font-medium text-gray-700 mb-1">{t('suggestionBox.categoryLabel')} *</label>
                  <select value={formCategory} onChange={e => setFormCategory(e.target.value)}
                    className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:ring-2 focus:ring-amber-200 focus:border-amber-400 outline-none" required>
                    <option value="">{t('suggestionBox.selectCategory')}</option>
                    {CATEGORIES.map(c => <option key={c.value} value={c.value}>{getCategoryLabel(t, c.value)}</option>)}
                  </select>
                </div>
              </div>

              {/* Title */}
              <div>
                <label className="block text-sm font-medium text-gray-700 mb-1">
                  {t('common.title')} * <span className="text-xs text-gray-500 dark:text-gray-400 font-normal">{t('suggestionBox.minCharacters5')}</span>
                </label>
                <input type="text" value={formTitle} onChange={e => setFormTitle(e.target.value)}
                  placeholder={t('suggestionBox.resumenBreve')} required minLength={5} maxLength={200}
                  className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:ring-2 focus:ring-amber-200 focus:border-amber-400 outline-none" />
              </div>

              {/* Description */}
              <div>
                <label className="block text-sm font-medium text-gray-700 mb-1">
                  {t('suggestionBox.description')} * <span className="text-xs text-gray-500 dark:text-gray-400 font-normal">{t('suggestionBox.minCharacters10')}</span>
                </label>
                <textarea value={formDescription} onChange={e => setFormDescription(e.target.value)}
                  placeholder={t('suggestionBox.descriptionPlaceholder')}
                  rows={4} required minLength={10} maxLength={4000}
                  className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:ring-2 focus:ring-amber-200 focus:border-amber-400 outline-none resize-none" />
              </div>

              {/* Benefit + Saving row */}
              <div className="grid grid-cols-2 gap-3">
                <div>
                  <label className="block text-sm font-medium text-gray-700 mb-1">{t('suggestionBox.expectedBenefit')}</label>
                  <textarea value={formBenefit} onChange={e => setFormBenefit(e.target.value)}
                    placeholder={t('suggestionBox.optional')} rows={2} maxLength={2000}
                    className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:ring-2 focus:ring-amber-200 focus:border-amber-400 outline-none resize-none" />
                </div>
                <div>
                  <label className="block text-sm font-medium text-gray-700 mb-1">{t('suggestionBox.estimatedSavingLabel')}</label>
                  <input type="number" value={formSaving} onChange={e => setFormSaving(e.target.value)}
                    placeholder={t('suggestionBox.optional')} min={0} step={0.01}
                    className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:ring-2 focus:ring-amber-200 focus:border-amber-400 outline-none" />
                </div>
              </div>

              {/* Involves department head (Juez y Parte) */}
              {(formEntryType === 'denuncia' || formEntryType === 'queja') && (
                <div className="bg-red-50 border border-red-200 rounded-lg p-3">
                  <label className="flex items-center gap-3 cursor-pointer">
                    <input type="checkbox" checked={formInvolvesHead}
                      onChange={e => setFormInvolvesHead(e.target.checked)}
                      className="w-4 h-4 rounded border-red-300 text-red-500 focus:ring-red-200" />
                    <span className="text-sm font-medium text-red-800">
                      {t('suggestionBox.involvesHeadLabel')}
                    </span>
                  </label>
                  <p className="text-xs text-red-600 mt-1 ml-7">
                    {t('suggestionBox.involvesHeadHint')}
                  </p>
                </div>
              )}

              {/* Anonymous toggle */}
              <div className="bg-amber-50 border border-amber-200 rounded-lg p-3">
                <label className="flex items-center gap-3 cursor-pointer">
                  <input type="checkbox" checked={formShowName}
                    onChange={e => setFormShowName(e.target.checked)}
                    className="w-4 h-4 rounded border-amber-300 text-amber-500 focus:ring-amber-200" />
                  <span className="text-sm font-medium text-amber-800">{t('suggestionBox.showMyName')}</span>
                </label>
                <p className="text-xs text-amber-600 mt-1 ml-7">
                  {t('suggestionBox.anonymousHint')}
                </p>
              </div>

              {/* Submit */}
              <div className="flex justify-end gap-3 pt-2">
                <button type="button" onClick={() => setShowCreate(false)}
                  className="px-4 py-2 text-sm text-gray-600 hover:bg-gray-100 rounded-lg transition-colors">
                  {t('common.cancel')}
                </button>
                <button type="submit"
                  disabled={submitting || formTitle.length < 5 || !formCategory || formDescription.length < 10}
                  className="flex items-center gap-2 px-5 py-2 bg-amber-500 text-white rounded-lg hover:bg-amber-600 disabled:opacity-50 disabled:cursor-not-allowed transition-colors text-sm font-medium">
                  {submitting ? (
                    <div className="animate-spin h-4 w-4 border-2 border-white border-t-transparent rounded-full" />
                  ) : (
                    <Send size={14} />
                  )}
                  {t('common.send')}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}
    </div>
  )
}

/* ── Row Component ─────────────────────────────────────────── */

interface SuggestionRowProps {
  suggestion: Suggestion
  index: number
  expanded: boolean
  onToggle: () => void
  userLevel: number
  respondingId: string | null
  onStartRespond: () => void
  onCancelRespond: () => void
  responseText: string
  onResponseTextChange: (v: string) => void
  onSubmitRespond: () => void
  onStatusChange: (status: string) => void
  submitting: boolean
  formatDate: (iso: string) => string
}

function SuggestionRow({
  suggestion: s, index, expanded, onToggle, userLevel,
  respondingId, onStartRespond, onCancelRespond,
  responseText, onResponseTextChange, onSubmitRespond, onStatusChange,
  submitting, formatDate,
}: SuggestionRowProps) {
  const { t } = useTranslation()
  return (
    <>
      <tr onClick={onToggle}
        className={clsx(
          'border-b border-gray-50 cursor-pointer transition-colors',
          expanded ? 'bg-amber-50/50' : 'hover:bg-gray-50/50',
          s.involves_department_head && 'border-l-2 border-l-red-400',
        )}>
        <td className="px-4 py-3 text-xs text-gray-500 dark:text-gray-400 font-mono">{s.proposal_code || index + 1}</td>
        <td className="px-4 py-3 text-xs text-gray-600 dark:text-gray-300">{formatDate(s.created_at)}</td>
        <td className="px-4 py-3"><EntryTypeBadge entryType={s.entry_type || 'mejora'} t={t} /></td>
        <td className="px-4 py-3"><CategoryBadge category={s.category} t={t} /></td>
        <td className="px-4 py-3">
          <div className="text-sm font-medium text-gray-800 truncate max-w-xs">{s.title}</div>
          {s.is_anonymous && <span className="text-[10px] text-gray-500 dark:text-gray-400 italic">{t('suggestionBox.anonymous')}</span>}
        </td>
        <td className="px-4 py-3 text-center"><PriorityBadge priority={s.priority || 'media'} t={t} /></td>
        <td className="px-4 py-3"><StatusBadge status={s.status} t={t} /></td>
        <td className="px-4 py-3 text-center">
          {s.response_text ? <CheckCircle2 size={16} className="text-green-500 mx-auto" />
            : <Clock size={16} className="text-gray-300 mx-auto" />}
        </td>
      </tr>

      {expanded && (
        <tr>
          <td colSpan={8} className="px-6 py-4 bg-amber-50/30 border-b border-gray-100">
            <div className="space-y-3">
              {/* Flags */}
              <div className="flex items-center gap-3 flex-wrap">
                {s.involves_department_head && (
                  <span className="inline-flex items-center gap-1 px-2 py-1 bg-red-100 text-red-700 rounded text-[11px] font-medium">
                    <AlertTriangle size={12} /> {t('suggestionBox.involvesHeadFlag')}
                  </span>
                )}
                {s.is_public && (
                  <span className="inline-flex items-center gap-1 px-2 py-1 bg-blue-100 text-blue-700 rounded text-[11px] font-medium">
                    <Eye size={12} /> {t('suggestionBox.publishedFlag')}
                  </span>
                )}
                {s.actual_saving_eur != null && s.actual_saving_eur > 0 && (
                  <span className="inline-flex items-center gap-1 px-2 py-1 bg-green-100 text-green-700 rounded text-[11px] font-medium">
                    <TrendingUp size={12} /> {t('suggestionBox.actualSaving')} {s.actual_saving_eur.toLocaleString('es-ES')} EUR
                  </span>
                )}
              </div>

              {/* Description */}
              <div>
                <h4 className="text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase tracking-wider mb-1">{t('suggestionBox.description')}</h4>
                <p className="text-sm text-gray-700 whitespace-pre-wrap">{s.description}</p>
              </div>

              {s.expected_benefit && (
                <div>
                  <h4 className="text-xs font-semibold text-gray-600 dark:text-gray-300 uppercase tracking-wider mb-1">{t('suggestionBox.expectedBenefit')}</h4>
                  <p className="text-sm text-gray-600">{s.expected_benefit}</p>
                </div>
              )}

              {s.estimated_saving_eur != null && s.estimated_saving_eur > 0 && (
                <div className="flex items-center gap-2">
                  <DollarSign size={14} className="text-amber-500" />
                  <span className="text-sm font-medium text-amber-700">
                    {t('suggestionBox.estimatedSaving')} {s.estimated_saving_eur.toLocaleString('es-ES', { minimumFractionDigits: 2 })} EUR
                  </span>
                </div>
              )}

              {/* Action Taken */}
              {s.action_taken && (
                <div className="bg-white border border-blue-200 rounded-lg p-3">
                  <div className="flex items-center gap-2 mb-1">
                    <FileText size={14} className="text-blue-600" />
                    <span className="text-xs font-semibold text-blue-700">{t('suggestionBox.actionTaken')}</span>
                  </div>
                  <p className="text-sm text-gray-700">{s.action_taken}</p>
                </div>
              )}

              {/* Management Response */}
              {s.response_text && (
                <div className="bg-white border border-green-200 rounded-lg p-3">
                  <div className="flex items-center gap-2 mb-1">
                    <MessageSquare size={14} className="text-green-600" />
                    <span className="text-xs font-semibold text-green-700">{t('suggestionBox.managementResponse')}</span>
                    {s.responded_at && <span className="text-[10px] text-gray-500 dark:text-gray-400">({formatDate(s.responded_at)})</span>}
                    {s.responder_name && <span className="text-[10px] text-gray-500 dark:text-gray-400">- {s.responder_name}</span>}
                  </div>
                  <p className="text-sm text-gray-700">{s.response_text}</p>
                </div>
              )}

              {/* Actions */}
              <div className="flex items-center gap-3 pt-2 flex-wrap">
                {userLevel >= 4 && !s.response_text && respondingId !== s.id && (
                  <button onClick={e => { e.stopPropagation(); onStartRespond() }}
                    className="flex items-center gap-1 px-3 py-1.5 bg-green-500 text-white rounded-lg text-xs font-medium hover:bg-green-600 transition-colors">
                    <MessageSquare size={12} /> {t('suggestionBox.respond')}
                  </button>
                )}
                {userLevel >= 3 && (
                  <select value={s.status} onClick={e => e.stopPropagation()}
                    onChange={e => { e.stopPropagation(); onStatusChange(e.target.value) }}
                    className="px-2 py-1.5 border border-gray-200 rounded-lg text-xs bg-white focus:ring-2 focus:ring-amber-200">
                    {Object.keys(STATUS_CONFIG).map(k => <option key={k} value={k}>{getStatusLabel(t, k)}</option>)}
                  </select>
                )}
              </div>

              {/* Respond form */}
              {respondingId === s.id && (
                <div className="bg-white border border-green-200 rounded-lg p-3 space-y-2" onClick={e => e.stopPropagation()}>
                  <label className="text-xs font-semibold text-green-700">{t('suggestionBox.yourResponse')}</label>
                  <textarea value={responseText} onChange={e => onResponseTextChange(e.target.value)}
                    placeholder={t('suggestionBox.writeManagementResponse')}
                    className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:ring-2 focus:ring-green-200 outline-none resize-none"
                    rows={3} autoFocus />
                  <div className="flex justify-end gap-2">
                    <button onClick={onCancelRespond}
                      className="px-3 py-1.5 text-xs text-gray-600 dark:text-gray-300 hover:bg-gray-100 rounded-lg">{t('common.cancel')}</button>
                    <button onClick={onSubmitRespond} disabled={submitting || !responseText.trim()}
                      className="flex items-center gap-1 px-3 py-1.5 bg-green-500 text-white rounded-lg text-xs font-medium hover:bg-green-600 disabled:opacity-50 transition-colors">
                      <Send size={11} /> {t('suggestionBox.sendResponse')}
                    </button>
                  </div>
                </div>
              )}
            </div>
          </td>
        </tr>
      )}
    </>
  )
}
