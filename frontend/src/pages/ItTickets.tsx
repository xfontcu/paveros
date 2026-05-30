/**
 * ItTickets — Migration 125
 * IT Helpdesk: Ticket list, create, detail, assign, resolve. SLA tracking.
 */
import { useState, useEffect, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import {
  Monitor, Search, RefreshCw, Plus, X, MessageSquare,
  Clock, AlertTriangle, CheckCircle, User, Send,
} from 'lucide-react'
import api, { getErrorMessage } from '../services/api'

 
type R = Record<string, any>

const CATEGORY_LABELS: Record<string, string> = {
  hardware: 'Hardware',
  software: 'Software',
  red: 'Red',
  acceso: 'Acceso',
  bd: 'Base de Datos',
  impresora: 'Impresora',
  otro: 'Otro',
}

const PRIORITY_COLORS: Record<string, string> = {
  baja: 'bg-gray-500/20 text-gray-300',
  media: 'bg-blue-500/20 text-blue-300',
  alta: 'bg-orange-500/20 text-orange-300',
  critica: 'bg-red-500/20 text-red-300',
}

const STATUS_COLORS: Record<string, string> = {
  abierto: 'bg-yellow-500/20 text-yellow-300 border-yellow-500/30',
  asignado: 'bg-blue-500/20 text-blue-300 border-blue-500/30',
  en_curso: 'bg-purple-500/20 text-purple-300 border-purple-500/30',
  resuelto: 'bg-green-500/20 text-green-300 border-green-500/30',
  cerrado: 'bg-gray-500/20 text-gray-500 dark:text-gray-400 border-gray-500/30',
}

const STATUS_LABELS: Record<string, string> = {
  abierto: 'Abierto',
  asignado: 'Asignado',
  en_curso: 'En Curso',
  resuelto: 'Resuelto',
  cerrado: 'Cerrado',
}

function StatCard({ icon: Icon, label, value, color }: {
  icon: typeof Monitor; label: string; value: string | number; color: string
}) {
  const colors: Record<string, string> = {
    blue: 'from-blue-500/20 to-blue-600/5 border-blue-500/30',
    green: 'from-green-500/20 to-green-600/5 border-green-500/30',
    yellow: 'from-yellow-500/20 to-yellow-600/5 border-yellow-500/30',
    red: 'from-red-500/20 to-red-600/5 border-red-500/30',
    purple: 'from-purple-500/20 to-purple-600/5 border-purple-500/30',
  }
  const iconColors: Record<string, string> = {
    blue: 'text-blue-400', green: 'text-green-400', yellow: 'text-yellow-400',
    red: 'text-red-400', purple: 'text-purple-400',
  }
  return (
    <div className={`rounded-xl border bg-gradient-to-br p-4 ${colors[color] || colors.blue}`}>
      <div className="flex items-center gap-3">
        <Icon size={20} className={iconColors[color] || 'text-gray-500 dark:text-gray-400'} />
        <span className="text-sm text-gray-500 dark:text-gray-400">{label}</span>
      </div>
      <p className="text-2xl font-bold text-white mt-2">{value}</p>
    </div>
  )
}

export default function ItTickets() {
  const { t } = useTranslation('itTickets')
  const [tab, setTab] = useState<'list' | 'detail'>('list')
  const [tickets, setTickets] = useState<R[]>([])
  const [kpis, setKpis] = useState<R>({})
  const [selectedTicket, setSelectedTicket] = useState<R | null>(null)
  const [comments, setComments] = useState<R[]>([])
  const [loading, setLoading] = useState(false)
  const [error, setError] = useState('')
  const [search, setSearch] = useState('')
  const [filterStatus, setFilterStatus] = useState('')
  const [filterCategory, setFilterCategory] = useState('')
  const [showCreate, setShowCreate] = useState(false)
  const [newComment, setNewComment] = useState('')

  // Create form
  const [form, setForm] = useState({ title: '', description: '', category: 'software', priority: 'media', sla_hours: 24 })

  const load = useCallback(async () => {
    setLoading(true)
    setError('')
    try {
      const params = new URLSearchParams()
      if (search) params.set('search', search)
      if (filterStatus) params.set('status', filterStatus)
      if (filterCategory) params.set('category', filterCategory)
      const [dashRes, listRes] = await Promise.all([
        api.get('/it/tickets/dashboard'),
        api.get(`/it/tickets/?${params.toString()}`),
      ])
      setKpis(dashRes.data.kpis || {})
      setTickets(listRes.data.items || [])
    } catch (e) { setError(getErrorMessage(e)) }
    finally { setLoading(false) }
  }, [search, filterStatus, filterCategory])

  useEffect(() => { load() }, [load])

  const openDetail = async (ticket: R) => {
    try {
      const res = await api.get(`/it/tickets/${ticket.id}`)
      setSelectedTicket(res.data.ticket)
      setComments(res.data.comments || [])
      setTab('detail')
    } catch (e) { setError(getErrorMessage(e)) }
  }

  const createTicket = async () => {
    try {
      await api.post('/it/tickets/', form)
      setShowCreate(false)
      setForm({ title: '', description: '', category: 'software', priority: 'media', sla_hours: 24 })
      load()
    } catch (e) { setError(getErrorMessage(e)) }
  }

  const addComment = async () => {
    if (!selectedTicket || !newComment.trim()) return
    try {
      await api.post(`/it/tickets/${selectedTicket.id}/comments`, { comment: newComment })
      setNewComment('')
      openDetail(selectedTicket)
    } catch (e) { setError(getErrorMessage(e)) }
  }

  const updateStatus = async (status: string) => {
    if (!selectedTicket) return
    try {
      await api.put(`/it/tickets/${selectedTicket.id}`, { status })
      openDetail({ id: selectedTicket.id })
      load()
    } catch (e) { setError(getErrorMessage(e)) }
  }

  return (
    <div className="min-h-screen bg-[#0a0a0f] text-white p-6 space-y-6">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-2xl font-bold flex items-center gap-3">
            <Monitor className="text-blue-400" size={28} />
            {t('title')}
          </h1>
          <p className="text-gray-600 dark:text-gray-300 text-sm mt-1">{t('subtitle')}</p>
        </div>
        <div className="flex gap-2">
          <button onClick={load} className="p-2 rounded-lg bg-gray-800 hover:bg-gray-700 transition-colors" aria-label={t('refresh')}>
            <RefreshCw size={16} className={loading ? 'animate-spin' : ''} />
          </button>
          <button
            onClick={() => setShowCreate(true)}
            className="flex items-center gap-2 px-4 py-2 bg-blue-600 hover:bg-blue-500 rounded-lg text-sm font-medium transition-colors"
          >
            <Plus size={16} /> {t('newTicket')}
          </button>
        </div>
      </div>

      {error && <div className="bg-red-500/20 border border-red-500/30 text-red-300 rounded-lg p-3 text-sm">{error}</div>}

      {/* KPIs */}
      <div className="grid grid-cols-2 md:grid-cols-5 gap-4">
        <StatCard icon={Monitor} label={t('kpiOpen')} value={kpis.open_count ?? 0} color="yellow" />
        <StatCard icon={CheckCircle} label={t('kpiResolved')} value={kpis.resolved ?? 0} color="green" />
        <StatCard icon={AlertTriangle} label={t('kpiCritical')} value={kpis.critical_open ?? 0} color="red" />
        <StatCard icon={Clock} label={t('kpiAvgTime')} value={kpis.avg_resolution_hours ? Number(kpis.avg_resolution_hours).toFixed(1) : '—'} color="blue" />
        <StatCard icon={Monitor} label={t('total')} value={kpis.total ?? 0} color="purple" />
      </div>

      {/* Tabs */}
      {tab === 'detail' && selectedTicket ? (
        <div className="space-y-4">
          <button onClick={() => setTab('list')} className="text-sm text-blue-400 hover:text-blue-300">
            &larr; {t('backToList')}
          </button>
          <div className="bg-gray-900/50 rounded-xl border border-gray-800 p-6">
            <div className="flex justify-between items-start mb-4">
              <div>
                <span className="text-gray-600 dark:text-gray-300 text-xs">{selectedTicket.ticket_code}</span>
                <h2 className="text-xl font-bold">{selectedTicket.title}</h2>
              </div>
              <span className={`px-3 py-1 rounded-full text-xs border ${STATUS_COLORS[selectedTicket.status] || ''}`}>
                {STATUS_LABELS[selectedTicket.status] || selectedTicket.status}
              </span>
            </div>
            <div className="grid grid-cols-2 md:grid-cols-4 gap-4 text-sm mb-4">
              <div><span className="text-gray-600 dark:text-gray-300">{t('detailCategory')}:</span> {CATEGORY_LABELS[selectedTicket.category] || selectedTicket.category}</div>
              <div><span className="text-gray-600 dark:text-gray-300">{t('detailPriority')}:</span> <span className={`px-2 py-0.5 rounded text-xs ${PRIORITY_COLORS[selectedTicket.priority] || ''}`}>{selectedTicket.priority}</span></div>
              <div><span className="text-gray-600 dark:text-gray-300">SLA:</span> {selectedTicket.sla_hours}h</div>
              <div><span className="text-gray-600 dark:text-gray-300">{t('detailElapsed')}:</span> {selectedTicket.elapsed_hours ?? '—'}</div>
              <div><span className="text-gray-600 dark:text-gray-300">{t('detailReportedBy')}:</span> {selectedTicket.reported_by_name || '—'}</div>
              <div><span className="text-gray-600 dark:text-gray-300">{t('detailAssigned')}:</span> {selectedTicket.assigned_to_name || t('notAssigned')}</div>
              <div><span className="text-gray-600 dark:text-gray-300">SLA OK:</span> {selectedTicket.sla_ok ? '✓' : '✗'}</div>
            </div>
            {selectedTicket.description && (
              <div className="bg-gray-800/50 rounded-lg p-4 text-sm text-gray-300 mb-4">{selectedTicket.description}</div>
            )}
            {selectedTicket.resolution && (
              <div className="bg-green-900/20 border border-green-500/20 rounded-lg p-4 text-sm text-green-300 mb-4">
                <strong>{t('detailResolution')}:</strong> {selectedTicket.resolution}
              </div>
            )}

            {/* Status actions */}
            <div className="flex gap-2 mb-6">
              {selectedTicket.status === 'abierto' && (
                <button onClick={() => updateStatus('en_curso')} className="px-3 py-1.5 bg-purple-600 hover:bg-purple-500 rounded-lg text-xs">{t('actionStart')}</button>
              )}
              {['abierto', 'asignado', 'en_curso'].includes(selectedTicket.status) && (
                <button onClick={() => updateStatus('resuelto')} className="px-3 py-1.5 bg-green-600 hover:bg-green-500 rounded-lg text-xs">{t('actionResolve')}</button>
              )}
              {selectedTicket.status === 'resuelto' && (
                <button onClick={() => updateStatus('cerrado')} className="px-3 py-1.5 bg-gray-600 hover:bg-gray-500 rounded-lg text-xs">{t('actionClose')}</button>
              )}
            </div>

            {/* Comments */}
            <h3 className="text-sm font-semibold mb-3 flex items-center gap-2">
              <MessageSquare size={14} /> {t('comments')} ({comments.length})
            </h3>
            <div className="space-y-3 mb-4">
              {comments.map((c: R, i: number) => (
                <div key={i} className="bg-gray-800/50 rounded-lg p-3 text-sm">
                  <div className="flex justify-between text-xs text-gray-600 dark:text-gray-300 mb-1">
                    <span className="flex items-center gap-1"><User size={12} /> {c.author_name || 'Sistema'}</span>
                    <span>{c.created_at ? new Date(c.created_at).toLocaleString() : ''}</span>
                  </div>
                  <p className="text-gray-300">{c.comment}</p>
                </div>
              ))}
            </div>
            <div className="flex gap-2">
              <input
                value={newComment}
                onChange={(e) => setNewComment(e.target.value)}
                placeholder={t('commentPlaceholder')}
                className="flex-1 bg-gray-800 border border-gray-700 rounded-lg px-3 py-2 text-sm focus:outline-none focus:border-blue-500"
                onKeyDown={(e) => e.key === 'Enter' && addComment()}
              />
              <button onClick={addComment} className="px-4 py-2 bg-blue-600 hover:bg-blue-500 rounded-lg text-sm">
                <Send size={14} />
              </button>
            </div>
          </div>
        </div>
      ) : (
        <>
          {/* Filters */}
          <div className="flex flex-wrap gap-3">
            <div className="relative flex-1 min-w-[200px]">
              <Search size={16} className="absolute left-3 top-2.5 text-gray-600 dark:text-gray-300" />
              <input
                value={search}
                onChange={(e) => setSearch(e.target.value)}
                placeholder={t('buscarPorTituloOCodigo')}
                className="w-full bg-gray-900/50 border border-gray-800 rounded-lg pl-9 pr-3 py-2 text-sm focus:outline-none focus:border-blue-500"
              />
            </div>
            <select
              value={filterStatus}
              onChange={(e) => setFilterStatus(e.target.value)}
              className="bg-gray-900/50 border border-gray-800 rounded-lg px-3 py-2 text-sm"
            >
              <option value="">{t('allStatuses')}</option>
              {Object.entries(STATUS_LABELS).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
            </select>
            <select
              value={filterCategory}
              onChange={(e) => setFilterCategory(e.target.value)}
              className="bg-gray-900/50 border border-gray-800 rounded-lg px-3 py-2 text-sm"
            >
              <option value="">{t('allCategories')}</option>
              {Object.entries(CATEGORY_LABELS).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
            </select>
          </div>

          {/* Table */}
          <div className="bg-gray-900/50 rounded-xl border border-gray-800 overflow-hidden">
            <table className="w-full text-sm">
              <thead>
                <tr className="border-b border-gray-800 text-gray-600 dark:text-gray-300 text-xs uppercase">
                  <th className="text-left p-3">{t('tableCode')}</th>
                  <th className="text-left p-3">{t('tableTitle')}</th>
                  <th className="text-left p-3">{t('tableCategory')}</th>
                  <th className="text-left p-3">{t('tablePriority')}</th>
                  <th className="text-left p-3">{t('tableStatus')}</th>
                  <th className="text-left p-3">{t('tableAssigned')}</th>
                  <th className="text-left p-3">SLA</th>
                  <th className="text-left p-3">{t('tableDate')}</th>
                </tr>
              </thead>
              <tbody>
                {tickets.map((t: R) => (
                  <tr
                    key={t.id}
                    onClick={() => openDetail(t)}
                    className="border-b border-gray-800/50 hover:bg-gray-800/30 cursor-pointer transition-colors"
                  >
                    <td className="p-3 font-mono text-blue-400 text-xs">{t.ticket_code}</td>
                    <td className="p-3 font-medium">{t.title}</td>
                    <td className="p-3">{CATEGORY_LABELS[t.category] || t.category}</td>
                    <td className="p-3"><span className={`px-2 py-0.5 rounded text-xs ${PRIORITY_COLORS[t.priority] || ''}`}>{t.priority}</span></td>
                    <td className="p-3"><span className={`px-2 py-0.5 rounded-full text-xs border ${STATUS_COLORS[t.status] || ''}`}>{STATUS_LABELS[t.status] || t.status}</span></td>
                    <td className="p-3 text-gray-500 dark:text-gray-400">{t.assigned_to_name || '—'}</td>
                    <td className="p-3">{t.sla_ok ? <CheckCircle size={14} className="text-green-400" /> : <AlertTriangle size={14} className="text-red-400" />}</td>
                    <td className="p-3 text-gray-600 dark:text-gray-300 text-xs">{t.created_at ? new Date(t.created_at).toLocaleDateString() : ''}</td>
                  </tr>
                ))}
                {!tickets.length && !loading && (
                  <tr><td colSpan={8} className="p-8 text-center text-gray-600 dark:text-gray-300">{t('noTickets')}</td></tr>
                )}
              </tbody>
            </table>
          </div>
        </>
      )}

      {/* Create Modal */}
      {showCreate && (
        <div className="fixed inset-0 bg-black/60 flex items-center justify-center z-50 p-4">
          <div className="bg-gray-900 rounded-2xl border border-gray-700 w-full max-w-lg p-6 space-y-4">
            <div className="flex justify-between items-center">
              <h3 className="text-lg font-bold">{t('modalTitle')}</h3>
              <button onClick={() => setShowCreate(false)}><X size={18} /></button>
            </div>
            <input
              value={form.title}
              onChange={(e) => setForm({ ...form, title: e.target.value })}
              placeholder={t('modalTitlePlaceholder')}
              className="w-full bg-gray-800 border border-gray-700 rounded-lg px-3 py-2 text-sm focus:outline-none focus:border-blue-500"
            />
            <textarea
              value={form.description}
              onChange={(e) => setForm({ ...form, description: e.target.value })}
              placeholder={t('descripcionDelProblema')}
              rows={3}
              className="w-full bg-gray-800 border border-gray-700 rounded-lg px-3 py-2 text-sm focus:outline-none focus:border-blue-500"
            />
            <div className="grid grid-cols-3 gap-3">
              <select
                value={form.category}
                onChange={(e) => setForm({ ...form, category: e.target.value })}
                className="bg-gray-800 border border-gray-700 rounded-lg px-3 py-2 text-sm"
              >
                {Object.entries(CATEGORY_LABELS).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
              </select>
              <select
                value={form.priority}
                onChange={(e) => setForm({ ...form, priority: e.target.value })}
                className="bg-gray-800 border border-gray-700 rounded-lg px-3 py-2 text-sm"
              >
                <option value="baja">{t('priorityLow')}</option>
                <option value="media">{t('priorityMedium')}</option>
                <option value="alta">{t('priorityHigh')}</option>
                <option value="critica">{t('priorityCritical')}</option>
              </select>
              <input
                type="number"
                value={form.sla_hours}
                onChange={(e) => setForm({ ...form, sla_hours: Number(e.target.value) })}
                placeholder={t('slaHours')}
                className="bg-gray-800 border border-gray-700 rounded-lg px-3 py-2 text-sm"
              />
            </div>
            <button
              onClick={createTicket}
              disabled={!form.title}
              className="w-full py-2 bg-blue-600 hover:bg-blue-500 disabled:bg-gray-700 rounded-lg text-sm font-medium transition-colors"
            >
              {t('createButton')}
            </button>
          </div>
        </div>
      )}
    </div>
  )
}
