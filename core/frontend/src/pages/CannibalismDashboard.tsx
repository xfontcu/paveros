/**
 * CannibalismDashboard — Dashboard de canibalismos activos entre troqueles
 * Endpoints: GET /api/v2/spare-parts/cannibalism/* + POST create/resolve
 */
import { useState, useEffect, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import { useAuth } from '../contexts/AuthContext'
import { Scissors, RefreshCw, CheckCircle, PlusCircle, ArrowRightLeft, Clock, XCircle } from 'lucide-react'
import EntityLink from '../components/ui/EntityLink'
import { getErrorMessage } from '../services/api'
import axios from 'axios'
import { EmptyDropdownNotice } from '../components/ui/EmptyDropdownNotice'

 
type R = Record<string, any>

const API_V2 = '/api/v2'

async function fetchV2(path: string) {
  const r = await axios.get(`${API_V2}${path}`, { withCredentials: true })
  return r.data
}

async function postV2(path: string, body?: R) {
  const r = await axios.post(`${API_V2}${path}`, body ?? {}, { withCredentials: true })
  return r.data
}

const STATUS_COLORS: Record<string, string> = {
  active: 'bg-red-500/20 text-red-300',
  resolved: 'bg-green-500/20 text-green-300',
  pending: 'bg-yellow-500/20 text-yellow-300',
}

const STATUS_LABELS: Record<string, string> = {
  active: 'cannibalismDashboard.statusActive',
  resolved: 'cannibalismDashboard.statusResolved',
  pending: 'cannibalismDashboard.statusPending',
}

function StatusBadge({ status }: { status: string }) {
  const { t } = useTranslation()
  const labelKey = STATUS_LABELS[status]
  const label = labelKey ? t(labelKey) : status
  return (
    <span className={`px-2 py-0.5 rounded-full text-xs font-medium ${STATUS_COLORS[status] ?? 'bg-slate-500/20 text-slate-300'}`}>
      {label}
    </span>
  )
}

// ── Modal Resolver ─────────────────────────────────────────────────────────────
function ResolveModal({ item, onClose, onResolved }: { item: R; onClose: () => void; onResolved: () => void }) {
  const { t } = useTranslation()
  const [notes, setNotes] = useState('')
  const [saving, setSaving] = useState(false)
  const [error, setError] = useState('')

  const handleSubmit = async () => {
    if (!notes.trim()) { setError(t('cannibalismDashboard.errorNotesRequired')); return }
    try {
      setSaving(true)
      await postV2(`/spare-parts/cannibalism/${item.id}/resolve`, { resolution_notes: notes })
      onResolved()
      onClose()
    } catch (e) {
      setError(getErrorMessage(e))
    } finally {
      setSaving(false)
    }
  }

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/60" onClick={onClose}>
      <div className="bg-slate-800 rounded-xl p-6 max-w-lg w-full mx-4 shadow-2xl" onClick={e => e.stopPropagation()}>
        <div className="flex items-center gap-3 mb-4">
          <CheckCircle className="w-5 h-5 text-green-400" />
          <h2 className="text-lg font-bold text-white">{t('cannibalismDashboard.resolveTitle')}</h2>
        </div>
        <div className="text-sm text-slate-400 mb-4">
          {t('cannibalismDashboard.sourceDie')}: <span className="text-white font-mono">{item.source_die_number ?? item.source_die_id}</span>
          {' → '}
          {t('cannibalismDashboard.targetDie')}: <span className="text-white font-mono">{item.target_die_number ?? item.target_die_id}</span>
        </div>
        {error && <div className="text-red-400 text-sm mb-3">{error}</div>}
        <label className="block text-sm text-slate-300 mb-1">{t('cannibalismDashboard.resolutionNotes')} <span className="text-red-400">*</span></label>
        <textarea
          className="w-full bg-slate-700 text-white rounded-lg px-3 py-2 text-sm resize-none h-28 focus:outline-none focus:ring-2 focus:ring-green-500/50"
          placeholder={t('cannibalismDashboard.resolutionNotesPlaceholder')}
          value={notes}
          onChange={e => setNotes(e.target.value)}
        />
        <div className="flex justify-end gap-2 mt-4">
          <button onClick={onClose} className="px-4 py-2 rounded text-sm text-slate-300 hover:bg-slate-700">
            {t('common.cancel')}
          </button>
          <button
            onClick={handleSubmit}
            disabled={saving}
            className="flex items-center gap-2 px-5 py-2 bg-green-600 hover:bg-green-500 text-white rounded text-sm disabled:opacity-50"
          >
            {saving ? <RefreshCw className="w-4 h-4 animate-spin" /> : <CheckCircle className="w-4 h-4" />}
            {t('cannibalismDashboard.resolve')}
          </button>
        </div>
      </div>
    </div>
  )
}

// ── Formulario Nuevo Canibalismo ───────────────────────────────────────────────
function NewCannibalismForm({ dies, onCreated }: { dies: R[]; onCreated: () => void }) {
  const { t } = useTranslation()
  const [open, setOpen] = useState(false)
  const [form, setForm] = useState({
    source_die_id: '',
    source_position: '',
    target_die_id: '',
    target_position: '',
    reason: '',
  })
  const [saving, setSaving] = useState(false)
  const [error, setError] = useState('')

  const set = (k: string, v: string) => setForm(f => ({ ...f, [k]: v }))

  const handleSubmit = async () => {
    if (!form.source_die_id || !form.target_die_id || !form.reason.trim()) {
      setError(t('cannibalismDashboard.errorFormRequired'))
      return
    }
    try {
      setSaving(true)
      await postV2('/spare-parts/cannibalism/', form)
      setForm({ source_die_id: '', source_position: '', target_die_id: '', target_position: '', reason: '' })
      setOpen(false)
      setError('')
      onCreated()
    } catch (e) {
      setError(getErrorMessage(e))
    } finally {
      setSaving(false)
    }
  }

  return (
    <div className="bg-slate-800 rounded-xl">
      <button
        onClick={() => setOpen(v => !v)}
        className="flex items-center gap-2 w-full px-5 py-3 text-left text-sm font-medium text-white hover:bg-slate-700/50 rounded-xl transition-colors"
      >
        <PlusCircle className="w-5 h-5 text-blue-400" />
        {t('cannibalismDashboard.registerNewCannibalism')}
        <span className="ml-auto text-slate-400">{open ? '▲' : '▼'}</span>
      </button>

      {open && (
        <div className="px-5 pb-5 space-y-4 border-t border-slate-700 pt-4">
          {error && <div className="text-red-400 text-sm">{error}</div>}
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
            <div>
              <label className="block text-xs text-slate-400 mb-1">{t('cannibalismDashboard.sourceDie')} <span className="text-red-400">*</span></label>
              {dies.length === 0 ? (
                <EmptyDropdownNotice entity="troqueles" masterPath="/dies" hint="Crea troqueles antes de registrar canibalismos" />
              ) : (
                <select
                  className="w-full bg-slate-700 text-white rounded px-3 py-2 text-sm"
                  value={form.source_die_id}
                  onChange={e => set('source_die_id', e.target.value)}
                >
                  <option value="">{t('cannibalismDashboard.selectDie')}</option>
                  {dies.map((d: R) => (
                    <option key={d.id} value={d.id}>{d.die_number ?? d.reference ?? d.id}</option>
                  ))}
                </select>
              )}
            </div>
            <div>
              <label className="block text-xs text-slate-400 mb-1">{t('cannibalismDashboard.sourcePosition')}</label>
              <input
                className="w-full bg-slate-700 text-white rounded px-3 py-2 text-sm"
                placeholder="P01"
                value={form.source_position}
                onChange={e => set('source_position', e.target.value)}
              />
            </div>
            <div>
              <label className="block text-xs text-slate-400 mb-1">{t('cannibalismDashboard.targetDie')} <span className="text-red-400">*</span></label>
              {dies.length === 0 ? (
                <EmptyDropdownNotice entity="troqueles" masterPath="/dies" hint="Crea troqueles antes de registrar canibalismos" />
              ) : (
                <select
                  className="w-full bg-slate-700 text-white rounded px-3 py-2 text-sm"
                  value={form.target_die_id}
                  onChange={e => set('target_die_id', e.target.value)}
                >
                  <option value="">{t('cannibalismDashboard.selectDie')}</option>
                  {dies.map((d: R) => (
                    <option key={d.id} value={d.id}>{d.die_number ?? d.reference ?? d.id}</option>
                  ))}
                </select>
              )}
            </div>
            <div>
              <label className="block text-xs text-slate-400 mb-1">{t('cannibalismDashboard.targetPosition')}</label>
              <input
                className="w-full bg-slate-700 text-white rounded px-3 py-2 text-sm"
                placeholder="P01"
                value={form.target_position}
                onChange={e => set('target_position', e.target.value)}
              />
            </div>
          </div>
          <div>
            <label className="block text-xs text-slate-400 mb-1">{t('cannibalismDashboard.reason')} <span className="text-red-400">*</span></label>
            <textarea
              className="w-full bg-slate-700 text-white rounded px-3 py-2 text-sm resize-none h-20"
              placeholder={t('cannibalismDashboard.reasonPlaceholder')}
              value={form.reason}
              onChange={e => set('reason', e.target.value)}
            />
          </div>
          <div className="flex justify-end">
            <button
              onClick={handleSubmit}
              disabled={saving}
              className="flex items-center gap-2 px-5 py-2 bg-blue-600 hover:bg-blue-500 text-white rounded text-sm disabled:opacity-50"
            >
              {saving ? <RefreshCw className="w-4 h-4 animate-spin" /> : <PlusCircle className="w-4 h-4" />}
              {t('cannibalismDashboard.register')}
            </button>
          </div>
        </div>
      )}
    </div>
  )
}

// ── Componente principal ───────────────────────────────────────────────────────
export default function CannibalismDashboard() {
  const { t } = useTranslation()
  const { user } = useAuth()
  const canCreate = (user?.security_level ?? 0) >= 3

  const [active, setActive] = useState<R[]>([])
  const [all, setAll] = useState<R[]>([])
  const [stats, setStats] = useState<R | null>(null)
  const [dies, setDies] = useState<R[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')
  const [resolveItem, setResolveItem] = useState<R | null>(null)
  const [tab, setTab] = useState<'active' | 'history'>('active')

  const load = useCallback(async () => {
    try {
      setLoading(true)
      setError('')
      const [activeData, allData, statsData] = await Promise.all([
        fetchV2('/spare-parts/cannibalism/active'),
        fetchV2('/spare-parts/cannibalism/'),
        fetchV2('/spare-parts/cannibalism/stats/summary'),
      ])
      const normalizeList = (d: unknown): R[] => {
        if (Array.isArray(d)) return d
        if (d && typeof d === 'object') {
          const obj = d as R
          for (const k of ['items', 'data', 'results']) {
            if (Array.isArray(obj[k])) return obj[k]
          }
        }
        return []
      }
      setActive(normalizeList(activeData))
      setAll(normalizeList(allData))
      setStats(typeof statsData === 'object' && statsData !== null ? statsData as R : {})
    } catch (e) {
      setError(getErrorMessage(e))
    } finally {
      setLoading(false)
    }
  }, [])

  // Cargar lista de troqueles para el formulario
  useEffect(() => {
    if (!canCreate) return
    axios.get('/api/v1/dies/', { withCredentials: true })
      .then(r => {
        const d = r.data
        if (Array.isArray(d)) setDies(d)
        else if (d?.items) setDies(d.items)
      })
      .catch(() => {/* ignorar si falla el preload */})
  }, [canCreate])

  useEffect(() => { load() }, [load])

  // KPIs calculados
  const activeCount = active.length
  const resolvedLastMonth = stats?.resolved_last_month ?? (all.filter((c: R) => c.status === 'resolved' || c.resolved).length)
  const uniqueDies = new Set([
    ...active.map((c: R) => c.source_die_id),
    ...active.map((c: R) => c.target_die_id),
  ].filter(Boolean)).size

  const resolved = all.filter((c: R) => c.status === 'resolved' || c.resolved)

  return (
    <div className="p-6 space-y-6">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div className="flex items-center gap-3">
          <Scissors className="w-7 h-7 text-red-400" />
          <div>
            <h1 className="text-2xl font-bold text-white">{t('cannibalism.title', 'Canibalismos entre Troqueles')}</h1>
            <p className="text-sm text-slate-400">{t('cannibalism.subtitle', 'Préstamos de componentes entre troqueles')}</p>
          </div>
        </div>
        <button
          onClick={load}
          disabled={loading}
          className="flex items-center gap-2 px-4 py-2 bg-slate-700 hover:bg-slate-600 text-white rounded-lg text-sm"
        >
          <RefreshCw className={`w-4 h-4 ${loading ? 'animate-spin' : ''}`} />
          {t('common.refresh', 'Actualizar')}
        </button>
      </div>

      {/* Error */}
      {error && (
        <div className="bg-red-500/20 text-red-300 p-3 rounded-lg text-sm flex items-center justify-between">
          <span>{error}</span>
          <button onClick={() => { setError(''); load() }} className="text-xs underline hover:text-red-200">
            {t('common.retry', 'Reintentar')}
          </button>
        </div>
      )}

      {/* KPI Cards */}
      <div className="grid grid-cols-1 sm:grid-cols-3 gap-4">
        <div className="bg-slate-800 rounded-xl p-5 border border-red-500/20">
          <div className="flex items-center gap-2 text-red-400 mb-2">
            <XCircle className="w-5 h-5" />
            <span className="text-sm font-medium">{t('cannibalism.kpiActive', 'Canibalismos activos')}</span>
          </div>
          <div className="text-4xl font-bold text-white">{loading ? '—' : activeCount}</div>
          <div className="text-xs text-slate-500 mt-1">{t('cannibalism.kpiActiveDesc', 'Préstamos pendientes de resolver')}</div>
        </div>

        <div className="bg-slate-800 rounded-xl p-5 border border-green-500/20">
          <div className="flex items-center gap-2 text-green-400 mb-2">
            <CheckCircle className="w-5 h-5" />
            <span className="text-sm font-medium">{t('cannibalism.kpiResolved', 'Resueltos último mes')}</span>
          </div>
          <div className="text-4xl font-bold text-white">{loading ? '—' : resolvedLastMonth}</div>
          <div className="text-xs text-slate-500 mt-1">{t('cannibalism.kpiResolvedDesc', 'Canibalismos cerrados en 30 días')}</div>
        </div>

        <div className="bg-slate-800 rounded-xl p-5 border border-orange-500/20">
          <div className="flex items-center gap-2 text-orange-400 mb-2">
            <ArrowRightLeft className="w-5 h-5" />
            <span className="text-sm font-medium">{t('cannibalism.kpiDies', 'Troqueles afectados')}</span>
          </div>
          <div className="text-4xl font-bold text-white">{loading ? '—' : uniqueDies}</div>
          <div className="text-xs text-slate-500 mt-1">{t('cannibalism.kpiDiesDesc', 'Troqueles con canibalismos activos')}</div>
        </div>
      </div>

      {/* Nuevo Canibalismo — solo L3+ */}
      {canCreate && (
        <NewCannibalismForm dies={dies} onCreated={load} />
      )}

      {/* Tabs */}
      <div className="flex gap-1 border-b border-slate-700">
        <button
          onClick={() => setTab('active')}
          className={`px-4 py-2 text-sm font-medium rounded-t transition-colors ${
            tab === 'active'
              ? 'bg-slate-800 text-white border-b-2 border-red-400'
              : 'text-slate-400 hover:text-white'
          }`}
        >
          {t('cannibalismDashboard.tabActive')} {!loading && <span className="ml-1 text-xs bg-red-500/20 text-red-300 px-1.5 py-0.5 rounded-full">{activeCount}</span>}
        </button>
        <button
          onClick={() => setTab('history')}
          className={`px-4 py-2 text-sm font-medium rounded-t transition-colors ${
            tab === 'history'
              ? 'bg-slate-800 text-white border-b-2 border-green-400'
              : 'text-slate-400 hover:text-white'
          }`}
        >
          {t('cannibalismDashboard.tabHistory')} {!loading && <span className="ml-1 text-xs bg-green-500/20 text-green-300 px-1.5 py-0.5 rounded-full">{resolved.length}</span>}
        </button>
      </div>

      {/* Tabla activos */}
      {tab === 'active' && (
        <div className="bg-slate-800 rounded-xl overflow-hidden">
          <table className="w-full text-sm">
            <thead className="bg-slate-700 text-slate-300">
              <tr>
                <th className="px-4 py-3 text-left">{t('cannibalism.colSourceDie', 'Troquel origen')}</th>
                <th className="px-4 py-3 text-center">{t('cannibalism.colSourcePos', 'Posición origen')}</th>
                <th className="px-4 py-3 text-left">{t('cannibalism.colTargetDie', 'Troquel destino')}</th>
                <th className="px-4 py-3 text-center">{t('cannibalism.colTargetPos', 'Posición destino')}</th>
                <th className="px-4 py-3 text-left">{t('cannibalism.colDate', 'Fecha')}</th>
                <th className="px-4 py-3 text-left">{t('cannibalism.colReason', 'Motivo')}</th>
                <th className="px-4 py-3 text-center">{t('common.status', 'Estado')}</th>
                <th className="px-4 py-3 text-center">{t('common.actions', 'Acciones')}</th>
              </tr>
            </thead>
            <tbody>
              {loading ? (
                <tr><td colSpan={8} className="text-center py-10 text-slate-400">{t('common.loading')}</td></tr>
              ) : active.length === 0 ? (
                <tr>
                  <td colSpan={8} className="text-center py-12 text-slate-500">
                    <CheckCircle className="w-10 h-10 mx-auto mb-2 text-green-500 opacity-50" />
                    <p>{t('cannibalismDashboard.noActive')}</p>
                  </td>
                </tr>
              ) : active.map((c: R) => (
                <tr key={c.id} className="border-t border-slate-700 hover:bg-slate-700/40">
                  <td className="px-4 py-3">
                    <EntityLink
                      type="die"
                      id={c.source_die_id}
                      label={c.source_die_number ?? c.source_die_id?.slice(0, 8)}
                      showIcon={false}
                      className="font-mono font-semibold text-white"
                    />
                  </td>
                  <td className="px-4 py-3 text-center text-slate-300 font-mono">{c.source_position || '—'}</td>
                  <td className="px-4 py-3">
                    <EntityLink
                      type="die"
                      id={c.target_die_id}
                      label={c.target_die_number ?? c.target_die_id?.slice(0, 8)}
                      showIcon={false}
                      className="font-mono font-semibold text-white"
                    />
                  </td>
                  <td className="px-4 py-3 text-center text-slate-300 font-mono">{c.target_position || '—'}</td>
                  <td className="px-4 py-3 text-slate-400 whitespace-nowrap">
                    <div className="flex items-center gap-1">
                      <Clock className="w-3 h-3" />
                      {c.performed_at
                        ? new Date(c.performed_at).toLocaleDateString('es-ES')
                        : c.created_at
                          ? new Date(c.created_at).toLocaleDateString('es-ES')
                          : '—'}
                    </div>
                  </td>
                  <td className="px-4 py-3 text-slate-300 max-w-xs truncate" title={c.reason}>{c.reason || '—'}</td>
                  <td className="px-4 py-3 text-center">
                    <StatusBadge status={c.status ?? (c.resolved ? 'resolved' : 'active')} />
                  </td>
                  <td className="px-4 py-3 text-center">
                    {(!c.resolved && (c.status === 'active' || c.status === 'pending' || !c.status)) && (
                      <button
                        onClick={() => setResolveItem(c)}
                        className="flex items-center gap-1 mx-auto px-3 py-1.5 bg-green-600/20 hover:bg-green-600/40 text-green-300 rounded text-xs font-medium transition-colors"
                      >
                        <CheckCircle className="w-3 h-3" />
                        {t('cannibalism.resolve', 'Resolver')}
                      </button>
                    )}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}

      {/* Historial resueltos */}
      {tab === 'history' && (
        <div className="bg-slate-800 rounded-xl overflow-hidden">
          <table className="w-full text-sm">
            <thead className="bg-slate-700 text-slate-300">
              <tr>
                <th className="px-4 py-3 text-left">{t('cannibalism.colSourceDie', 'Troquel origen')}</th>
                <th className="px-4 py-3 text-left">{t('cannibalism.colTargetDie', 'Troquel destino')}</th>
                <th className="px-4 py-3 text-left">{t('cannibalism.colReason', 'Motivo')}</th>
                <th className="px-4 py-3 text-left">{t('cannibalism.colDate', 'Fecha')}</th>
                <th className="px-4 py-3 text-left">{t('cannibalism.colResolutionNotes', 'Notas resolución')}</th>
                <th className="px-4 py-3 text-center">{t('common.status', 'Estado')}</th>
              </tr>
            </thead>
            <tbody>
              {loading ? (
                <tr><td colSpan={6} className="text-center py-10 text-slate-400">{t('common.loading')}</td></tr>
              ) : resolved.length === 0 ? (
                <tr>
                  <td colSpan={6} className="text-center py-12 text-slate-500">
                    {t('cannibalismDashboard.noResolved')}
                  </td>
                </tr>
              ) : [...resolved].sort((a, b) => {
                const da = a.resolved_at ?? a.updated_at ?? ''
                const db = b.resolved_at ?? b.updated_at ?? ''
                return db.localeCompare(da)
              }).map((c: R) => (
                <tr key={c.id} className="border-t border-slate-700 hover:bg-slate-700/40">
                  <td className="px-4 py-3">
                    <EntityLink
                      type="die"
                      id={c.source_die_id}
                      label={c.source_die_number ?? c.source_die_id?.slice(0, 8)}
                      showIcon={false}
                      className="font-mono font-semibold text-white"
                    />
                  </td>
                  <td className="px-4 py-3">
                    <EntityLink
                      type="die"
                      id={c.target_die_id}
                      label={c.target_die_number ?? c.target_die_id?.slice(0, 8)}
                      showIcon={false}
                      className="font-mono font-semibold text-white"
                    />
                  </td>
                  <td className="px-4 py-3 text-slate-300 max-w-xs truncate" title={c.reason}>{c.reason || '—'}</td>
                  <td className="px-4 py-3 text-slate-400 whitespace-nowrap">
                    {c.performed_at
                      ? new Date(c.performed_at).toLocaleDateString('es-ES')
                      : c.created_at
                        ? new Date(c.created_at).toLocaleDateString('es-ES')
                        : '—'}
                  </td>
                  <td className="px-4 py-3 text-slate-300 max-w-xs truncate italic" title={c.resolution_notes}>
                    {c.resolution_notes || '—'}
                  </td>
                  <td className="px-4 py-3 text-center">
                    <StatusBadge status="resolved" />
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}

      {/* Modal resolver */}
      {resolveItem && (
        <ResolveModal
          item={resolveItem}
          onClose={() => setResolveItem(null)}
          onResolved={load}
        />
      )}
    </div>
  )
}
