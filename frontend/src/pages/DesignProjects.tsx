/**
 * DesignProjects — Migration 120
 * Design Project Management (Oficina Técnica)
 * Kanban board by status, project cards with progress, task management.
 */
import { useState, useEffect, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import {
  Briefcase, Plus, Search, RefreshCw, Clock, User,
  Calendar, AlertTriangle, CheckCircle, Play,
  X, Layers,
} from 'lucide-react'
import api, { getErrorMessage } from '../services/api'

 
type R = Record<string, any>

// TYPE_COLORS are enum values, not displayed strings
const TYPE_COLORS: Record<string, string> = {
  troquel_nuevo: 'bg-blue-500/20 text-blue-300',
  modificación: 'bg-yellow-500/20 text-yellow-300',
  reparación: 'bg-orange-500/20 text-orange-300',
  estudio: 'bg-purple-500/20 text-purple-300',
}

function getTypeLabel(type: string, t: ReturnType<typeof useTranslation>['t']): string {
  const labels: Record<string, string> = {
    troquel_nuevo: t('designProjects.typeTroquelNuevo'),
    modificación: t('designProjects.typeModificacion'),
    reparación: t('designProjects.typeReparacion'),
    estudio: t('designProjects.typeEstudio'),
  }
  return labels[type] || type
}

function getStatusLabel(status: string, t: ReturnType<typeof useTranslation>['t']): string {
  const labels: Record<string, string> = {
    pendiente: t('designProjects.statusPendiente'),
    en_diseno: t('designProjects.statusEnDiseno'),
    revisión: t('designProjects.statusRevision'),
    aprobado: t('designProjects.statusAprobado'),
    en_Fabricación: t('designProjects.statusEnFabricacion'),
    completado: t('designProjects.statusCompletado'),
  }
  return labels[status] || status?.replace('_', ' ') || ''
}

function getPriorityLabel(priority: number, t: ReturnType<typeof useTranslation>['t']): string {
  const labels: Record<number, string> = {
    1: t('designProjects.priorityCritica'),
    2: t('designProjects.priorityAlta'),
    3: t('designProjects.priorityNormal'),
    4: t('designProjects.priorityBaja'),
    5: t('designProjects.priorityMinima'),
  }
  return labels[priority] || String(priority)
}

function getPriorityColor(priority: number): string {
  const colors: Record<number, string> = {
    1: 'text-red-400',
    2: 'text-orange-400',
    3: 'text-gray-400',
    4: 'text-blue-400',
    5: 'text-gray-500',
  }
  return colors[priority] || 'text-gray-400'
}

function StatCard({ icon: Icon, label, value, color }: {
  icon: typeof Briefcase; label: string; value: string | number; color: string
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

export default function DesignProjects() {
  const { t } = useTranslation()
  const [projects, setProjects] = useState<R[]>([])
  const [stats, setStats] = useState<R>({})
  const [loading, setLoading] = useState(true)
  const [search, setSearch] = useState('')
  const [selectedProject, setSelectedProject] = useState<R | null>(null)
  const [showCreateModal, setShowCreateModal] = useState(false)
  const [viewMode, setViewMode] = useState<'kanban' | 'list'>('kanban')

  const fetchData = useCallback(async () => {
    setLoading(true)
    try {
      const [projRes, statsRes] = await Promise.all([
        api.get('/design-projects/projects', { params: search ? { search } : {} }),
        api.get('/design-projects/projects/dashboard/stats'),
      ])
      setProjects(projRes.data?.items || [])
      setStats(statsRes.data || {})
    } catch {
      // handled by empty state
    } finally {
      setLoading(false)
    }
  }, [search])

  useEffect(() => { fetchData() }, [fetchData])

  const fetchProjectDetail = async (id: string) => {
    try {
      const res = await api.get(`/design-projects/projects/${id}`)
      setSelectedProject(res.data)
    } catch {
      // handled by empty state
    }
  }

  const getProjectsByStatus = (status: string) =>
    projects.filter(p => p.status === status)

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-2xl font-bold text-white flex items-center gap-3">
            <Briefcase className="text-blue-400" size={28} />
            {t('designProjects.title')}
          </h1>
          <p className="text-sm text-gray-500 dark:text-gray-400 mt-1">
            {t('designProjects.subtitle')}
          </p>
        </div>
        <div className="flex gap-3">
          <button
            onClick={() => setViewMode(viewMode === 'kanban' ? 'list' : 'kanban')}
            className="px-3 py-2 rounded-lg bg-gray-700 text-gray-300 hover:bg-gray-600 text-sm"
          >
            {viewMode === 'kanban' ? t('designProjects.list') : t('designProjects.kanban')}
          </button>
          <button onClick={fetchData} className="p-2 rounded-lg bg-gray-700 text-gray-500 dark:text-gray-400 hover:bg-gray-600" aria-label={t('designProjects.refresh')}>
            <RefreshCw size={18} className={loading ? 'animate-spin' : ''} />
          </button>
          <button
            onClick={() => setShowCreateModal(true)}
            className="flex items-center gap-2 px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-500 text-sm font-medium"
          >
            <Plus size={16} /> {t('designProjects.newProject')}
          </button>
        </div>
      </div>

      {/* Stats */}
      <div className="grid grid-cols-2 md:grid-cols-5 gap-4">
        <StatCard icon={Briefcase} label={t('designProjects.total')} value={stats.total_projects ?? 0} color="blue" />
        <StatCard icon={Play} label={t('designProjects.enDiseno')} value={stats.in_design ?? 0} color="purple" />
        <StatCard icon={Clock} label={t('designProjects.enRevision')} value={stats.in_review ?? 0} color="yellow" />
        <StatCard icon={CheckCircle} label={t('designProjects.completed')} value={stats.completed ?? 0} color="green" />
        <StatCard icon={AlertTriangle} label={t('designProjects.overdue')} value={stats.overdue ?? 0} color="red" />
      </div>

      {/* Search */}
      <div className="relative max-w-md">
        <Search size={16} className="absolute left-3 top-1/2 -translate-y-1/2 text-gray-600 dark:text-gray-300" />
        <input
          value={search}
          onChange={e => setSearch(e.target.value)}
          placeholder={t('designProjects.buscarPorCodigoOTitulo')}
          className="w-full pl-10 pr-4 py-2 bg-gray-800 border border-gray-700 rounded-lg text-sm text-gray-200 placeholder-gray-500 focus:border-blue-500 focus:outline-none"
        />
      </div>

      {/* Kanban View */}
      {viewMode === 'kanban' ? (
        <div className="flex gap-4 overflow-x-auto pb-4">
          {[
            { key: 'pendiente', labelKey: 'statusPendiente', color: 'border-gray-500/50 bg-gray-500/5' },
            { key: 'en_diseno', labelKey: 'statusEnDiseno', color: 'border-blue-500/50 bg-blue-500/5' },
            { key: 'revisión', labelKey: 'statusRevision', color: 'border-yellow-500/50 bg-yellow-500/5' },
            { key: 'aprobado', labelKey: 'statusAprobado', color: 'border-green-500/50 bg-green-500/5' },
            { key: 'en_Fabricación', labelKey: 'statusEnFabricacion', color: 'border-purple-500/50 bg-purple-500/5' },
            { key: 'completado', labelKey: 'statusCompletado', color: 'border-emerald-500/50 bg-emerald-500/5' },
          ].map(col => {
            const colProjects = getProjectsByStatus(col.key)
            return (
              <div key={col.key} className={`min-w-[280px] flex-shrink-0 rounded-xl border p-3 ${col.color}`}>
                <div className="flex items-center justify-between mb-3">
                  <h3 className="text-sm font-semibold text-gray-200">{t(`designProjects.${col.labelKey}`)}</h3>
                  <span className="text-xs bg-gray-700 text-gray-500 dark:text-gray-400 px-2 py-0.5 rounded-full">
                    {colProjects.length}
                  </span>
                </div>
                <div className="space-y-2">
                  {colProjects.map(p => (
                    <div
                      key={p.id}
                      onClick={() => fetchProjectDetail(p.id)}
                      className="bg-gray-800/80 border border-gray-700/50 rounded-lg p-3 cursor-pointer hover:border-blue-500/50 transition-colors"
                    >
                      <div className="flex items-start justify-between">
                        <span className="text-xs text-gray-600 dark:text-gray-300 font-mono">{p.project_code}</span>
                        <span className={`text-xs px-1.5 py-0.5 rounded ${TYPE_COLORS[p.project_type] || 'bg-gray-600 text-gray-300'}`}>
                          {getTypeLabel(p.project_type, t)}
                        </span>
                      </div>
                      <h4 className="text-sm font-medium text-white mt-1 line-clamp-2">{p.title}</h4>
                      {/* Progress bar */}
                      <div className="mt-2">
                        <div className="flex justify-between text-xs text-gray-600 dark:text-gray-300 mb-1">
                          <span>{p.completed_tasks ?? 0}/{p.total_tasks ?? 0} {t('designProjects.tasks')}</span>
                          <span>{p.progress_pct ?? 0}%</span>
                        </div>
                        <div className="h-1.5 bg-gray-700 rounded-full overflow-hidden">
                          <div
                            className="h-full bg-blue-500 rounded-full transition-all"
                            style={{ width: `${p.progress_pct ?? 0}%` }}
                          />
                        </div>
                      </div>
                      <div className="flex items-center justify-between mt-2 text-xs text-gray-600 dark:text-gray-300">
                        <div className="flex items-center gap-1">
                          <User size={12} />
                          <span>{p.lead_designer_name || t('designProjects.unassigned')}</span>
                        </div>
                        {p.deadline && (
                          <div className="flex items-center gap-1">
                            <Calendar size={12} />
                            <span>{new Date(p.deadline).toLocaleDateString('es-ES')}</span>
                          </div>
                        )}
                      </div>
                      {p.priority <= 2 && (
                        <div className={`mt-1 text-xs ${getPriorityColor(p.priority)}`}>
                          {t('designProjects.priority')}: {getPriorityLabel(p.priority, t)}
                        </div>
                      )}
                    </div>
                  ))}
                  {colProjects.length === 0 && (
                    <p className="text-xs text-gray-600 text-center py-4">{t('designProjects.noProjects')}</p>
                  )}
                </div>
              </div>
            )
          })}
        </div>
      ) : (
        /* List View */
        <div className="bg-gray-800/50 border border-gray-700/50 rounded-xl overflow-hidden">
          <table className="w-full text-sm">
            <thead className="bg-gray-800/80 text-gray-500 dark:text-gray-400 text-xs uppercase">
              <tr>
                <th className="px-4 py-3 text-left">{t('designProjects.code')}</th>
                <th className="px-4 py-3 text-left">{t('designProjects.title')}</th>
                <th className="px-4 py-3 text-left">{t('designProjects.type')}</th>
                <th className="px-4 py-3 text-left">{t('designProjects.status')}</th>
                <th className="px-4 py-3 text-left">{t('designProjects.designer')}</th>
                <th className="px-4 py-3 text-center">{t('designProjects.progress')}</th>
                <th className="px-4 py-3 text-left">{t('designProjects.deadline')}</th>
                <th className="px-4 py-3 text-center">{t('designProjects.priority')}</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-gray-700/50">
              {projects.map(p => (
                <tr
                  key={p.id}
                  onClick={() => fetchProjectDetail(p.id)}
                  className="hover:bg-gray-700/30 cursor-pointer transition-colors"
                >
                  <td className="px-4 py-3 text-gray-300 font-mono text-xs">{p.project_code}</td>
                  <td className="px-4 py-3 text-white font-medium">{p.title}</td>
                  <td className="px-4 py-3">
                    <span className={`text-xs px-2 py-0.5 rounded ${TYPE_COLORS[p.project_type] || ''}`}>
                      {getTypeLabel(p.project_type, t)}
                    </span>
                  </td>
                  <td className="px-4 py-3 text-gray-300 text-xs capitalize">{p.status?.replace('_', ' ')}</td>
                  <td className="px-4 py-3 text-gray-500 dark:text-gray-400 text-xs">{p.lead_designer_name || '-'}</td>
                  <td className="px-4 py-3 text-center">
                    <div className="w-16 mx-auto">
                      <div className="h-1.5 bg-gray-700 rounded-full overflow-hidden">
                        <div className="h-full bg-blue-500 rounded-full" style={{ width: `${p.progress_pct ?? 0}%` }} />
                      </div>
                      <span className="text-xs text-gray-600 dark:text-gray-300">{p.progress_pct ?? 0}%</span>
                    </div>
                  </td>
                  <td className="px-4 py-3 text-gray-500 dark:text-gray-400 text-xs">
                    {p.deadline ? new Date(p.deadline).toLocaleDateString('es-ES') : '-'}
                  </td>
                  <td className={`px-4 py-3 text-center text-xs ${getPriorityColor(p.priority)}`}>
                    {getPriorityLabel(p.priority, t)}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
          {projects.length === 0 && (
            <p className="text-center text-gray-600 dark:text-gray-300 py-8">{t('designProjects.noProjectsFound')}</p>
          )}
        </div>
      )}

      {/* Project Detail Sidebar */}
      {selectedProject && (
        <div className="fixed inset-y-0 right-0 w-[500px] bg-gray-900 border-l border-gray-700 shadow-2xl z-50 overflow-y-auto">
          <div className="p-6">
            <div className="flex items-center justify-between mb-4">
              <h2 className="text-lg font-bold text-white">{selectedProject.project_code}</h2>
              <button onClick={() => setSelectedProject(null)} className="text-gray-500 dark:text-gray-400 hover:text-white">
                <X size={20} />
              </button>
            </div>
            <h3 className="text-white font-medium mb-2">{selectedProject.title}</h3>
            <div className="flex gap-2 mb-4">
              <span className={`text-xs px-2 py-0.5 rounded ${TYPE_COLORS[selectedProject.project_type] || ''}`}>
                {getTypeLabel(selectedProject.project_type, t)}
              </span>
              <span className="text-xs px-2 py-0.5 rounded bg-gray-700 text-gray-300 capitalize">
                {getStatusLabel(selectedProject.status, t)}
              </span>
            </div>
            {selectedProject.description && (
              <p className="text-sm text-gray-500 dark:text-gray-400 mb-4">{selectedProject.description}</p>
            )}
            <div className="grid grid-cols-2 gap-3 text-sm mb-6">
              <div className="bg-gray-800 rounded-lg p-3">
                <span className="text-gray-600 dark:text-gray-300 text-xs">{t('designProjects.designer')}</span>
                <p className="text-white">{selectedProject.lead_designer_name || t('designProjects.unassigned')}</p>
              </div>
              <div className="bg-gray-800 rounded-lg p-3">
                <span className="text-gray-600 dark:text-gray-300 text-xs">{t('designProjects.deadline')}</span>
                <p className="text-white">
                  {selectedProject.deadline ? new Date(selectedProject.deadline).toLocaleDateString('es-ES') : '-'}
                </p>
              </div>
              <div className="bg-gray-800 rounded-lg p-3">
                <span className="text-gray-600 dark:text-gray-300 text-xs">{t('designProjects.estimatedHours')}</span>
                <p className="text-white">{selectedProject.estimated_hours ?? '-'}h</p>
              </div>
              <div className="bg-gray-800 rounded-lg p-3">
                <span className="text-gray-600 dark:text-gray-300 text-xs">{t('designProjects.actualHours')}</span>
                <p className="text-white">{selectedProject.actual_hours ?? 0}h</p>
              </div>
            </div>

            {/* Tasks */}
            <h4 className="text-sm font-semibold text-gray-300 mb-3 flex items-center gap-2">
              <Layers size={16} /> {t('designProjects.tasks')} ({selectedProject.tasks?.length || 0})
            </h4>
            <div className="space-y-2">
              {(selectedProject.tasks || []).map((task: R) => (
                <div key={task.id} className="bg-gray-800 border border-gray-700/50 rounded-lg p-3">
                  <div className="flex items-start justify-between">
                    <div>
                      <span className="text-xs text-gray-600 dark:text-gray-300 font-mono">#{task.task_order}</span>
                      <h5 className="text-sm text-white">{task.task_name}</h5>
                    </div>
                    <span className={`text-xs px-2 py-0.5 rounded ${
                      task.status === 'completada' ? 'bg-green-500/20 text-green-300' :
                      task.status === 'en_curso' ? 'bg-blue-500/20 text-blue-300' :
                      task.status === 'bloqueada' ? 'bg-red-500/20 text-red-300' :
                      'bg-gray-600/50 text-gray-500 dark:text-gray-400'
                    }`}>
                      {task.status}
                    </span>
                  </div>
                  <div className="flex items-center gap-4 mt-2 text-xs text-gray-600 dark:text-gray-300">
                    <span>{task.task_type}</span>
                    {task.assigned_name && <span>@ {task.assigned_name}</span>}
                    {task.estimated_hours && <span>{task.actual_hours ?? 0}/{task.estimated_hours}h</span>}
                  </div>
                  {task.review_result && (
                    <div className={`mt-2 text-xs ${
                      task.review_result === 'aprobado' ? 'text-green-400' :
                      task.review_result === 'rechazado' ? 'text-red-400' : 'text-yellow-400'
                    }`}>
                      {t('designProjects.review')}: {task.review_result}
                      {task.review_notes && ` — ${task.review_notes}`}
                    </div>
                  )}
                </div>
              ))}
              {(!selectedProject.tasks || selectedProject.tasks.length === 0) && (
                <p className="text-xs text-gray-600 text-center py-4">{t('designProjects.noTasks')}</p>
              )}
            </div>
          </div>
        </div>
      )}

      {/* Create Modal */}
      {showCreateModal && (
        <CreateProjectModal
          onClose={() => setShowCreateModal(false)}
          onCreated={() => { setShowCreateModal(false); fetchData() }}
        />
      )}
    </div>
  )
}

function CreateProjectModal({ onClose, onCreated }: { onClose: () => void; onCreated: () => void }) {
  const { t } = useTranslation()
  const [form, setForm] = useState({
    title: '', description: '', project_type: 'troquel_nuevo', priority: 3,
    estimated_hours: '', deadline: '',
  })
  const [saving, setSaving] = useState(false)
  const [error, setError] = useState('')

  const handleSubmit = async () => {
    if (!form.title.trim()) { setError(t('designProjects.titleRequired')); return }
    setSaving(true)
    setError('')
    try {
      await api.post('/design-projects/projects', {
        title: form.title,
        description: form.description || undefined,
        project_type: form.project_type,
        priority: form.priority,
        estimated_hours: form.estimated_hours ? parseFloat(form.estimated_hours) : undefined,
        deadline: form.deadline || undefined,
      })
      onCreated()
    } catch (e) {
      setError(getErrorMessage(e))
    } finally {
      setSaving(false)
    }
  }

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/60">
      <div className="bg-gray-900 border border-gray-700 rounded-xl p-6 w-full max-w-lg shadow-2xl">
        <div className="flex items-center justify-between mb-4">
          <h2 className="text-lg font-bold text-white">{t('designProjects.newProjectModal')}</h2>
          <button onClick={onClose} className="text-gray-500 dark:text-gray-400 hover:text-white" aria-label={t('designProjects.close')}><X size={20} /></button>
        </div>
        {error && <p className="text-red-400 text-sm mb-3">{error}</p>}
        <div className="space-y-4">
          <div>
            <label className="text-sm text-gray-500 dark:text-gray-400">{t('designProjects.title')} *</label>
            <input value={form.title} onChange={e => setForm(f => ({ ...f, title: e.target.value }))}
              className="w-full mt-1 px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm focus:border-blue-500 focus:outline-none" />
          </div>
          <div>
            <label className="text-sm text-gray-500 dark:text-gray-400">{t('designProjects.description')}</label>
            <textarea value={form.description} onChange={e => setForm(f => ({ ...f, description: e.target.value }))}
              rows={3}
              className="w-full mt-1 px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm focus:border-blue-500 focus:outline-none" />
          </div>
          <div className="grid grid-cols-2 gap-4">
            <div>
              <label className="text-sm text-gray-500 dark:text-gray-400">{t('designProjects.type')}</label>
              <select value={form.project_type} onChange={e => setForm(f => ({ ...f, project_type: e.target.value }))}
                className="w-full mt-1 px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm focus:border-blue-500 focus:outline-none">
                <option value="troquel_nuevo">{getTypeLabel('troquel_nuevo', t)}</option>
                <option value="modificación">{getTypeLabel('modificación', t)}</option>
                <option value="reparacion">{getTypeLabel('reparacion', t)}</option>
                <option value="estudio">{getTypeLabel('estudio', t)}</option>
              </select>
            </div>
            <div>
              <label className="text-sm text-gray-500 dark:text-gray-400">{t('designProjects.priority')}</label>
              <select value={form.priority} onChange={e => setForm(f => ({ ...f, priority: parseInt(e.target.value) }))}
                className="w-full mt-1 px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm focus:border-blue-500 focus:outline-none">
                <option value={1}>1 - {getPriorityLabel(1, t)}</option>
                <option value={2}>2 - {getPriorityLabel(2, t)}</option>
                <option value={3}>3 - {getPriorityLabel(3, t)}</option>
                <option value={4}>4 - {getPriorityLabel(4, t)}</option>
                <option value={5}>5 - {getPriorityLabel(5, t)}</option>
              </select>
            </div>
          </div>
          <div className="grid grid-cols-2 gap-4">
            <div>
              <label className="text-sm text-gray-500 dark:text-gray-400">{t('designProjects.estimatedHours')}</label>
              <input type="number" value={form.estimated_hours}
                onChange={e => setForm(f => ({ ...f, estimated_hours: e.target.value }))}
                className="w-full mt-1 px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm focus:border-blue-500 focus:outline-none" />
            </div>
            <div>
              <label className="text-sm text-gray-500 dark:text-gray-400">{t('designProjects.deadline')}</label>
              <input type="date" value={form.deadline}
                onChange={e => setForm(f => ({ ...f, deadline: e.target.value }))}
                className="w-full mt-1 px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm focus:border-blue-500 focus:outline-none" />
            </div>
          </div>
        </div>
        <div className="flex justify-end gap-3 mt-6">
          <button onClick={onClose} className="px-4 py-2 text-gray-500 dark:text-gray-400 hover:text-white text-sm">{t('designProjects.cancel')}</button>
          <button onClick={handleSubmit} disabled={saving}
            className="px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-500 text-sm font-medium disabled:opacity-50">
            {saving ? t('designProjects.creating') : t('designProjects.createProject')}
          </button>
        </div>
      </div>
    </div>
  )
}
