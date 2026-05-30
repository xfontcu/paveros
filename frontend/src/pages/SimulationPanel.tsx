/**
 * SimulationPanel — Lista y creación de escenarios what-if
 * PaverBD — Cúpula Cuántica (Dark Theme)
 */
import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useNavigate } from 'react-router-dom'
import { FlaskConical, Plus, Eye, XCircle, Clock, CheckCircle2, AlertTriangle, Trash2 } from 'lucide-react'
import { useSimulations, useCreateSimulation, useCloseSimulation, useDeleteSimulation } from '../hooks/useApi'
import { useAuth } from '../contexts/AuthContext'

const ACCENT = '#c8a96e'

export default function SimulationPanel() {
  const { t } = useTranslation()
  const { user } = useAuth()
  const navigate = useNavigate()
  const [showCreate, setShowCreate] = useState(false)
  const [name, setName] = useState('')
  const [description, setDescription] = useState('')
  const [statusFilter, setStatusFilter] = useState<string | undefined>(undefined)

  const { data, isLoading, error } = useSimulations(statusFilter ? { status: statusFilter } : undefined)
  const createMut = useCreateSimulation()
  const closeMut = useCloseSimulation()
  const deleteMut = useDeleteSimulation()

  const secLevel = user?.security_level ?? 0
  if (secLevel < 3) {
    return (
      <div className="flex flex-col items-center justify-center h-64 text-gray-500 dark:text-gray-400">
        <AlertTriangle size={48} className="mb-4 text-amber-400" />
        <p className="text-lg font-medium">{t('simulationPanel.restrictedAccess')}</p>
        <p className="text-sm mt-1">{t('simulationPanel.requiredSecurityLevel')}</p>
      </div>
    )
  }

  const handleCreate = async () => {
    if (!name.trim()) return
    try {
      const result = await createMut.mutateAsync({ scenario_name: name.trim(), description: description.trim() || undefined })
      setShowCreate(false)
      setName('')
      setDescription('')
      navigate(`/simulations/${result.scenario_id}`)
    } catch {
      // Error handled by mutation
    }
  }

  const handleClose = async (id: string) => {
    if (!confirm(t('simulationPanel.closeScenarioConfirm'))) return
    closeMut.mutate(id)
  }

  const handleDelete = async (id: string) => {
    if (!confirm(t('hardcoded.confirmDeleteScenario'))) return
    deleteMut.mutate(id)
  }

  const scenarios = data?.scenarios ?? []

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div className="flex items-center gap-3">
          <div className="p-2 rounded-lg" style={{ backgroundColor: `${ACCENT}20` }}>
            <FlaskConical size={28} style={{ color: ACCENT }} />
          </div>
          <div>
            <h1 className="text-2xl font-bold text-gray-100">{t('simulationPanel.title')}</h1>
            <p className="text-sm text-gray-500 dark:text-gray-400">{t('simulationPanel.subtitle')}</p>
          </div>
        </div>
        <button
          onClick={() => setShowCreate(true)}
          className="flex items-center gap-2 px-4 py-2 text-white rounded-lg hover:opacity-90 transition-opacity text-sm font-medium"
          style={{ backgroundColor: ACCENT }}
        >
          <Plus size={16} />
          {t('simulationPanel.newScenario')}
        </button>
      </div>

      {/* Stats summary */}
      <div className="grid grid-cols-3 gap-4">
        {[
          { label: t('simulationPanel.total'), value: scenarios.length },
          { label: t('simulationPanel.active'), value: scenarios.filter((s: Record<string, unknown>) => s.status === 'active').length },
          { label: t('simulationPanel.completed'), value: scenarios.filter((s: Record<string, unknown>) => s.status === 'completed').length },
        ].map(stat => (
          <div key={stat.label} className="bg-gray-800/50 border border-gray-700/50 rounded-xl p-4 text-center">
            <p className="text-2xl font-bold text-gray-100">{stat.value}</p>
            <p className="text-xs text-gray-500 dark:text-gray-400 mt-1">{stat.label}</p>
          </div>
        ))}
      </div>

      {/* Filtros */}
      <div className="flex gap-2">
        {[
          { label: t('simulationPanel.allFilter'), value: undefined },
          { label: t('simulationPanel.activeFilter'), value: 'active' },
          { label: t('simulationPanel.completedFilter'), value: 'completed' },
          { label: t('simulationPanel.cancelledFilter'), value: 'cancelled' },
        ].map(f => (
          <button
            key={String(f.value)}
            onClick={() => setStatusFilter(f.value)}
            className={`px-3 py-1.5 rounded-full text-xs font-medium transition-colors ${
              statusFilter === f.value
                ? 'text-white'
                : 'bg-gray-700/50 text-gray-300 hover:bg-gray-600/50'
            }`}
            style={statusFilter === f.value ? { backgroundColor: ACCENT } : undefined}
          >
            {f.label}
          </button>
        ))}
      </div>

      {/* Modal crear */}
      {showCreate && (
        <div className="fixed inset-0 bg-black/70 flex items-center justify-center z-50">
          <div className="bg-gray-800 border border-gray-700/50 rounded-xl shadow-xl p-6 w-full max-w-md mx-4">
            <h2 className="text-lg font-semibold text-gray-100 mb-4">{t('simulationPanel.createScenarioModal')}</h2>
            <div className="space-y-4">
              <div>
                <label className="block text-sm font-medium text-gray-300 mb-1">{t('simulationPanel.scenarioName')} *</label>
                <input
                  type="text"
                  value={name}
                  onChange={e => setName(e.target.value)}
                  placeholder={t('simulationPanel.ejReduccionCostesQ22026')}
                  className="w-full bg-gray-900/50 border border-gray-600 rounded-lg px-3 py-2 text-sm text-gray-100 placeholder-gray-500 focus:ring-2 focus:border-transparent"
                  style={{ '--tw-ring-color': ACCENT } as React.CSSProperties}
                  autoFocus
                />
              </div>
              <div>
                <label className="block text-sm font-medium text-gray-300 mb-1">{t('simulationPanel.scenarioDescription')}</label>
                <textarea
                  value={description}
                  onChange={e => setDescription(e.target.value)}
                  placeholder={t('simulationPanel.describeQueQuieresSimular')}
                  rows={3}
                  className="w-full bg-gray-900/50 border border-gray-600 rounded-lg px-3 py-2 text-sm text-gray-100 placeholder-gray-500 focus:ring-2 focus:border-transparent"
                  style={{ '--tw-ring-color': ACCENT } as React.CSSProperties}
                />
              </div>
              <p className="text-xs text-gray-600 dark:text-gray-300">
                Se creará una copia (snapshot) de las OTs, stock y componentes actuales
                para poder modificarlos sin afectar produccion.
              </p>
            </div>
            <div className="flex justify-end gap-3 mt-6">
              <button
                onClick={() => setShowCreate(false)}
                className="px-4 py-2 text-sm text-gray-500 dark:text-gray-400 hover:bg-gray-700 rounded-lg"
              >
                {t('simulationPanel.cancel')}
              </button>
              <button
                onClick={handleCreate}
                disabled={!name.trim() || createMut.isPending}
                className="px-4 py-2 text-sm text-white rounded-lg hover:opacity-90 disabled:opacity-50 disabled:cursor-not-allowed"
                style={{ backgroundColor: ACCENT }}
              >
                {createMut.isPending ? t('simulationPanel.creating') : t('simulationPanel.create')}
              </button>
            </div>
            {createMut.isError && (
              <p className="mt-3 text-sm text-red-400">{t('simulationPanel.error')}</p>
            )}
          </div>
        </div>
      )}

      {/* Lista */}
      {isLoading ? (
        <div className="flex justify-center py-12">
          <div className="animate-spin h-8 w-8 border-4 border-t-transparent rounded-full" style={{ borderColor: `${ACCENT} transparent ${ACCENT} ${ACCENT}` }} />
        </div>
      ) : error ? (
        <div className="text-center py-12 text-red-400">
          <AlertTriangle size={32} className="mx-auto mb-2" />
          <p>{t('simulationPanel.loading')}</p>
        </div>
      ) : scenarios.length === 0 ? (
        <div className="text-center py-16 text-gray-600 dark:text-gray-300">
          <FlaskConical size={48} className="mx-auto mb-4 opacity-50" />
          <p className="text-lg">{t('simulationPanel.noScenarios')}</p>
          <p className="text-sm mt-1">{t('simulationPanel.noScenariosHelp')}</p>
        </div>
      ) : (
        <div className="grid gap-4 md:grid-cols-2 lg:grid-cols-3">
          {scenarios.map((sc: Record<string, unknown>) => {
            const status = sc.status as string
            const statusConfig: Record<string, { color: string; icon: typeof Clock; label: string }> = {
              active: { color: 'bg-green-900/50 text-green-400', icon: Clock, label: t('simulationPanel.activo') },
              completed: { color: 'bg-blue-900/50 text-blue-400', icon: CheckCircle2, label: t('simulationPanel.completado') },
              cancelled: { color: 'bg-gray-700/50 text-gray-400', icon: XCircle, label: 'Cancelado' },
            }
            const cfg = statusConfig[status] ?? { color: 'bg-gray-700/50 text-gray-400', icon: Clock, label: status }

            return (
              <div
                key={sc.id as string}
                className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-5 hover:border-gray-600 transition-colors cursor-pointer group"
                onClick={() => navigate(`/simulations/${sc.id}`)}
              >
                <div className="flex items-start justify-between mb-3">
                  <h3 className="font-semibold text-gray-100 text-sm group-hover:text-white transition-colors">
                    {sc.scenario_name as string}
                  </h3>
                  <span className={`flex items-center gap-1 px-2 py-0.5 rounded-full text-xs font-medium ${cfg.color}`}>
                    <cfg.icon size={12} />
                    {cfg.label}
                  </span>
                </div>

                {sc.description ? (
                  <p className="text-xs text-gray-500 dark:text-gray-400 mb-3 line-clamp-2">{String(sc.description)}</p>
                ) : null}

                <div className="grid grid-cols-3 gap-2 mb-4">
                  <div className="text-center bg-gray-900/30 rounded-lg py-2">
                    <p className="text-lg font-bold text-gray-100">{sc.wo_count as number}</p>
                    <p className="text-xs text-gray-600 dark:text-gray-300">OTs</p>
                  </div>
                  <div className="text-center bg-gray-900/30 rounded-lg py-2">
                    <p className="text-lg font-bold text-gray-100">{sc.stock_count as number}</p>
                    <p className="text-xs text-gray-600 dark:text-gray-300">{t('simulationPanel.stockLabel')}</p>
                  </div>
                  <div className="text-center bg-gray-900/30 rounded-lg py-2">
                    <p className="text-lg font-bold text-gray-100">{sc.ci_count as number}</p>
                    <p className="text-xs text-gray-600 dark:text-gray-300">{t('simulationPanel.compsLabel')}</p>
                  </div>
                </div>

                <div className="text-xs text-gray-600 dark:text-gray-300 mb-3">
                  Creado: {new Date(sc.created_at as string).toLocaleDateString('es-ES', { day: '2-digit', month: 'short', year: 'numeric', hour: '2-digit', minute: '2-digit' })}
                </div>

                <div className="flex gap-2" onClick={e => e.stopPropagation()}>
                  <button
                    onClick={() => navigate(`/simulations/${sc.id}`)}
                    className="flex-1 flex items-center justify-center gap-1 px-3 py-1.5 text-xs font-medium rounded-lg transition-colors"
                    style={{ backgroundColor: `${ACCENT}20`, color: ACCENT }}
                    onMouseEnter={e => { e.currentTarget.style.backgroundColor = `${ACCENT}35` }}
                    onMouseLeave={e => { e.currentTarget.style.backgroundColor = `${ACCENT}20` }}
                  >
                    <Eye size={14} />
                    {t('simulationPanel.viewDetail')}
                  </button>
                  {status === 'active' && (
                    <button
                      onClick={() => handleClose(sc.id as string)}
                      className="flex items-center gap-1 px-3 py-1.5 text-xs font-medium bg-gray-700/50 text-gray-300 rounded-lg hover:bg-gray-600/50"
                    >
                      <CheckCircle2 size={14} />
                      {t('simulationPanel.close')}
                    </button>
                  )}
                  {status !== 'active' && (
                    <button
                      onClick={() => handleDelete(sc.id as string)}
                      className="flex items-center gap-1 px-3 py-1.5 text-xs font-medium bg-red-900/30 text-red-400 rounded-lg hover:bg-red-900/50"
                    >
                      <Trash2 size={14} />
                      {t('simulationPanel.delete')}
                    </button>
                  )}
                </div>
              </div>
            )
          })}
        </div>
      )}
    </div>
  )
}
