/**
 * PpapManager — Migration 107
 * PPAP (Production Part Approval Process) dossier management.
 * List view with completeness bars + detail view with 18 element cards.
 */
import { useState, useEffect, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import { useParams, useNavigate } from 'react-router-dom'
import {
  FileCheck, CheckCircle, Clock, XCircle,
  ArrowLeft, Play, Send, Download, Plus, ChevronRight,
} from 'lucide-react'
import api, { getErrorMessage } from '../services/api'

 
type R = Record<string, any>

const STATUS_COLORS: Record<string, string> = {
  borrador: 'bg-gray-500/20 text-gray-300',
  compilando: 'bg-blue-500/20 text-blue-300',
  revisión_interna: 'bg-yellow-500/20 text-yellow-300',
  enviado: 'bg-purple-500/20 text-purple-300',
  aprobado: 'bg-green-500/20 text-green-300',
  rechazado: 'bg-red-500/20 text-red-300',
}

const ELEMENT_STATUS_COLORS: Record<string, { bg: string; border: string; icon: typeof CheckCircle }> = {
  disponible: { bg: 'bg-green-500/10', border: 'border-green-500/40', icon: CheckCircle },
  aprobado: { bg: 'bg-green-500/20', border: 'border-green-500/60', icon: CheckCircle },
  pendiente: { bg: 'bg-yellow-500/10', border: 'border-yellow-500/40', icon: Clock },
  no_aplica: { bg: 'bg-gray-500/10', border: 'border-gray-500/30', icon: XCircle },
}

const RESPONSE_COLORS: Record<string, string> = {
  pendiente: 'bg-gray-500/20 text-gray-300',
  aprobado: 'bg-green-500/20 text-green-300',
  aprobado_condicional: 'bg-yellow-500/20 text-yellow-300',
  rechazado: 'bg-red-500/20 text-red-300',
}

function Badge({ text, className }: { text: string; className: string }) {
  return (
    <span className={`px-2 py-0.5 rounded-full text-xs font-medium ${className}`}>
      {text}
    </span>
  )
}

function ProgressBar({ pct }: { pct: number }) {
  const color = pct >= 100 ? 'bg-green-500' : pct >= 50 ? 'bg-blue-500' : 'bg-yellow-500'
  return (
    <div className="flex items-center gap-2 w-full">
      <div className="flex-1 h-2 bg-gray-700 rounded-full overflow-hidden">
        <div className={`h-full ${color} rounded-full transition-all`} style={{ width: `${Math.min(pct, 100)}%` }} />
      </div>
      <span className="text-xs text-gray-500 dark:text-gray-400 w-10 text-right">{pct?.toFixed(0) ?? 0}%</span>
    </div>
  )
}

// ── Detail View ──────────────────────────────────────────────────────────

function PpapDetail({ ppapId }: { ppapId: string }) {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const [ppap, setPpap] = useState<R | null>(null)
  const [elements, setElements] = useState<R[]>([])
  const [completeness, setCompleteness] = useState<R | null>(null)
  const [loading, setLoading] = useState(true)
  const [compiling, setCompiling] = useState(false)

  const load = useCallback(async () => {
    try {
      const { data } = await api.get(`/ppap/${ppapId}`)
      setPpap(data.ppap)
      setElements(data.elements || [])
      setCompleteness(data.completeness)
    } catch {
      // handled by empty state
    } finally {
      setLoading(false)
    }
  }, [ppapId])

  useEffect(() => { load() }, [load])

  const handleCompile = async () => {
    setCompiling(true)
    try {
      await api.post(`/ppap/${ppapId}/compile`)
      await load()
    } catch (e) {
      alert(getErrorMessage(e))
    } finally {
      setCompiling(false)
    }
  }

  const handleSubmit = async () => {
    if (!confirm(t('ppapManager.confirmSubmit'))) return
    try {
      await api.post(`/ppap/${ppapId}/submit`)
      await load()
    } catch (e) {
      alert(getErrorMessage(e))
    }
  }

  const handleElementAction = async (elemId: string, action: string) => {
    try {
      if (action === 'approve') {
        await api.put(`/ppap/elements/${elemId}`, { status: 'aprobado' })
      } else if (action === 'na') {
        await api.put(`/ppap/elements/${elemId}`, { status: 'no_aplica' })
      }
      await load()
    } catch (e) {
      alert(getErrorMessage(e))
    }
  }

  if (loading) {
    return <div className="flex items-center justify-center h-64"><div className="animate-spin h-8 w-8 border-4 border-blue-500 border-t-transparent rounded-full" /></div>
  }

  if (!ppap) {
    return <div className="text-gray-500 dark:text-gray-400 text-center py-12">{t('ppapManager.notFound')}</div>
  }

  const pct = completeness?.complete_pct ?? 0

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex items-center gap-4">
        <button onClick={() => navigate('/quality/ppap')} className="p-2 rounded-lg hover:bg-gray-700/50 text-gray-500 dark:text-gray-400">
          <ArrowLeft size={20} />
        </button>
        <div className="flex-1">
          <h1 className="text-2xl font-bold text-gray-100">{ppap.ppap_code}</h1>
          <p className="text-sm text-gray-500 dark:text-gray-400">{ppap.product_name} &mdash; {ppap.customer_name}</p>
        </div>
        <Badge text={ppap.status || 'borrador'} className={STATUS_COLORS[ppap.status] || STATUS_COLORS.borrador} />
        {ppap.customer_response && (
          <Badge text={`Cliente: ${ppap.customer_response}`} className={RESPONSE_COLORS[ppap.customer_response] || RESPONSE_COLORS.pendiente} />
        )}
      </div>

      {/* Progress & Actions */}
      <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-4">
        <div className="flex items-center gap-4 mb-3">
          <div className="flex-1">
            <p className="text-sm text-gray-500 dark:text-gray-400 mb-1">{t('ppapManager.progressLevel')} {ppap.ppap_level || ppap.submission_level}</p>
            <ProgressBar pct={pct} />
          </div>
          <div className="flex gap-2">
            <button onClick={handleCompile} disabled={compiling}
              className="flex items-center gap-1.5 px-3 py-1.5 bg-blue-600 hover:bg-blue-500 rounded-lg text-sm text-white disabled:opacity-50">
              <Play size={14} /> {compiling ? t('ppapManager.compiling') : t('ppapManager.compile')}
            </button>
            {ppap.status !== 'enviado' && ppap.status !== 'aprobado' && (
              <button onClick={handleSubmit}
                className="flex items-center gap-1.5 px-3 py-1.5 bg-purple-600 hover:bg-purple-500 rounded-lg text-sm text-white">
                <Send size={14} /> {t('ppapManager.submitToCustomer')}
              </button>
            )}
            <button onClick={() => window.open(`/api/v1/ppap/${ppapId}/export`, '_blank')}
              className="flex items-center gap-1.5 px-3 py-1.5 bg-gray-700 hover:bg-gray-600 rounded-lg text-sm text-gray-300">
              <Download size={14} /> {t('ppapManager.export')}
            </button>
          </div>
        </div>
        <div className="grid grid-cols-4 gap-3 text-center">
          <div><p className="text-lg font-bold text-gray-100">{completeness?.total_elements ?? 18}</p><p className="text-xs text-gray-600 dark:text-gray-300">{t('ppapManager.total')}</p></div>
          <div><p className="text-lg font-bold text-green-400">{completeness?.auto_found ?? 0}</p><p className="text-xs text-gray-600 dark:text-gray-300">{t('ppapManager.auto')}</p></div>
          <div><p className="text-lg font-bold text-yellow-400">{completeness?.manual_needed ?? 0}</p><p className="text-xs text-gray-600 dark:text-gray-300">{t('ppapManager.pending')}</p></div>
          <div><p className="text-lg font-bold text-gray-500 dark:text-gray-400">{completeness?.na_elements ?? 0}</p><p className="text-xs text-gray-600 dark:text-gray-300">{t('ppapManager.na')}</p></div>
        </div>
      </div>

      {/* 18 Element Cards */}
      <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-3">
        {elements.map((elem) => {
          const sc = ELEMENT_STATUS_COLORS[elem.status] || ELEMENT_STATUS_COLORS.pendiente
          const Icon = sc.icon
          return (
            <div key={elem.id} className={`rounded-lg border p-3 ${sc.bg} ${sc.border}`}>
              <div className="flex items-start gap-2">
                <div className="flex items-center justify-center w-7 h-7 rounded-full bg-gray-800/60 text-xs font-bold text-gray-300 flex-shrink-0">
                  {elem.element_number}
                </div>
                <div className="flex-1 min-w-0">
                  <p className="text-sm font-medium text-gray-200 truncate">{elem.element_name}</p>
                  <div className="flex items-center gap-2 mt-1">
                    <Icon size={12} className={elem.status === 'disponible' || elem.status === 'aprobado' ? 'text-green-400' : elem.status === 'no_aplica' ? 'text-gray-600 dark:text-gray-300' : 'text-yellow-400'} />
                    <span className="text-xs text-gray-500 dark:text-gray-400">{elem.status}</span>
                    <span className="text-xs text-gray-600">({elem.source_type})</span>
                  </div>
                  {elem.notes && <p className="text-xs text-gray-600 dark:text-gray-300 mt-1 truncate">{elem.notes}</p>}
                </div>
              </div>
              {elem.status === 'pendiente' && (
                <div className="flex gap-1 mt-2">
                  <button onClick={() => handleElementAction(elem.id, 'approve')}
                    className="text-xs px-2 py-0.5 bg-green-600/30 hover:bg-green-600/50 text-green-300 rounded">
                    {t('ppapManager.approve')}
                  </button>
                  <button onClick={() => handleElementAction(elem.id, 'na')}
                    className="text-xs px-2 py-0.5 bg-gray-600/30 hover:bg-gray-600/50 text-gray-500 dark:text-gray-400 rounded">
                    {t('ppapManager.notApplicable')}
                  </button>
                </div>
              )}
            </div>
          )
        })}
      </div>
    </div>
  )
}

// ── List View ────────────────────────────────────────────────────────────

function PpapList() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const [items, setItems] = useState<R[]>([])
  const [loading, setLoading] = useState(true)
  const [showCreate, setShowCreate] = useState(false)
  const [form, setForm] = useState({ product_name: '', customer_name: '', ppap_level: 3 })

  const load = useCallback(async () => {
    try {
      const { data } = await api.get('/ppap/')
      setItems(data.items || [])
    } catch {
      // handled by empty state
    } finally {
      setLoading(false)
    }
  }, [])

  useEffect(() => { load() }, [load])

  const handleCreate = async () => {
    if (!form.product_name || !form.customer_name) return
    try {
      const { data } = await api.post('/ppap/', form)
      navigate(`/quality/ppap/${data.id}`)
    } catch (e) {
      alert(getErrorMessage(e))
    }
  }

  return (
    <div className="space-y-6">
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-2xl font-bold text-gray-100">{t('ppapManager.ppapManager')}</h1>
          <p className="text-sm text-gray-500 dark:text-gray-400">{t('ppapManager.subtitle')}</p>
        </div>
        <button onClick={() => setShowCreate(!showCreate)}
          className="flex items-center gap-1.5 px-4 py-2 bg-blue-600 hover:bg-blue-500 rounded-lg text-sm text-white font-medium">
          <Plus size={16} /> {t('ppapManager.newPpap')}
        </button>
      </div>

      {/* Create Form */}
      {showCreate && (
        <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-4 space-y-3">
          <div className="grid grid-cols-3 gap-3">
            <input placeholder={t('ppapManager.nombreProducto')} value={form.product_name}
              onChange={e => setForm(f => ({ ...f, product_name: e.target.value }))}
              className="bg-gray-900 border border-gray-700 rounded-lg px-3 py-2 text-sm text-gray-200" />
            <input placeholder={t('ppapManager.nombreCliente')} value={form.customer_name}
              onChange={e => setForm(f => ({ ...f, customer_name: e.target.value }))}
              className="bg-gray-900 border border-gray-700 rounded-lg px-3 py-2 text-sm text-gray-200" />
            <select value={form.ppap_level}
              onChange={e => setForm(f => ({ ...f, ppap_level: Number(e.target.value) }))}
              className="bg-gray-900 border border-gray-700 rounded-lg px-3 py-2 text-sm text-gray-200">
              {[1,2,3,4,5].map(l => <option key={l} value={l}>{t('ppapManager.level')} {l}</option>)}
            </select>
          </div>
          <div className="flex gap-2">
            <button onClick={handleCreate} className="px-4 py-1.5 bg-green-600 hover:bg-green-500 rounded-lg text-sm text-white">{t('ppapManager.create')}</button>
            <button onClick={() => setShowCreate(false)} className="px-4 py-1.5 bg-gray-700 hover:bg-gray-600 rounded-lg text-sm text-gray-300">{t('ppapManager.cancel')}</button>
          </div>
        </div>
      )}

      {/* List */}
      {loading ? (
        <div className="flex justify-center py-12"><div className="animate-spin h-8 w-8 border-4 border-blue-500 border-t-transparent rounded-full" /></div>
      ) : items.length === 0 ? (
        <div className="text-center py-12 text-gray-600 dark:text-gray-300">{t('ppapManager.noItems')}</div>
      ) : (
        <div className="space-y-2">
          {items.map(item => (
            <div key={item.ppap_id}
              onClick={() => navigate(`/quality/ppap/${item.ppap_id}`)}
              className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-4 hover:border-blue-500/30 cursor-pointer transition-colors">
              <div className="flex items-center gap-4">
                <FileCheck size={20} className="text-blue-400 flex-shrink-0" />
                <div className="flex-1 min-w-0">
                  <div className="flex items-center gap-2">
                    <span className="font-medium text-gray-200">{item.ppap_code}</span>
                    <Badge text={item.status || 'borrador'} className={STATUS_COLORS[item.status] || STATUS_COLORS.borrador} />
                    {item.customer_response && (
                      <Badge text={item.customer_response} className={RESPONSE_COLORS[item.customer_response] || RESPONSE_COLORS.pendiente} />
                    )}
                  </div>
                  <p className="text-sm text-gray-500 dark:text-gray-400 truncate">{item.product_name} &mdash; {item.customer_name}</p>
                </div>
                <div className="w-32">
                  <ProgressBar pct={item.complete_pct ?? 0} />
                </div>
                <div className="text-center w-16">
                  <p className="text-xs text-gray-600 dark:text-gray-300">{t('ppapManager.auto')}</p>
                  <p className="text-sm font-medium text-green-400">{item.auto_found ?? 0}</p>
                </div>
                <div className="text-center w-16">
                  <p className="text-xs text-gray-600 dark:text-gray-300">{t('ppapManager.pending')}</p>
                  <p className="text-sm font-medium text-yellow-400">{item.manual_needed ?? 0}</p>
                </div>
                <ChevronRight size={16} className="text-gray-600" />
              </div>
            </div>
          ))}
        </div>
      )}
    </div>
  )
}

// ── Router Entry ─────────────────────────────────────────────────────────

export default function PpapManager() {
  const { t } = useTranslation()
  const { id } = useParams()

  return (
    <div className="min-h-screen bg-gray-900 text-gray-100 p-6" aria-label={t('ppap.title')}>
      {id ? <PpapDetail ppapId={id} /> : <PpapList />}
    </div>
  )
}
