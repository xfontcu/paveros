/**
 * OperatorMachineBoard - PaverBD Migration 109
 * Multi-Machine Operator Control Dashboard
 *
 * Real-time board showing:
 * - LEFT: Operators on shift with their machine assignments
 * - RIGHT: Machine grid with current operator status
 * - BOTTOM: Capacity alerts and warnings
 *
 * Auto-refresh every 15 seconds.
 */
import { useState, useMemo } from 'react'
import { useTranslation } from 'react-i18next'
import { normalizeApiList } from '../utils/normalizeApiList'
import {
  Users, Cog, AlertTriangle, User, Monitor, Play, Square,
  ChevronRight, RefreshCw, Settings, Clock, Percent,
} from 'lucide-react'
import clsx from 'clsx'
import {
  useOperatorMachinesCurrent,
  useOperatorMachinesAvailable,
  useOperatorsOnShift,
  useCapacityRules,
  useAssignOperatorMachine,
  useEndOperatorSession,
} from '../hooks/useApi'
import { getErrorMessage } from '../services/api'

// ── Types ────────────────────────────────────────────────────────

interface OperatorAssignment {
  operator_id: string
  operator_name: string
  badge_number: string | null
  machine_count: number
  machines_list: string | null
  primary_machine: string | null
  monitoring_machines: string | null
  total_allocation_pct: number | null
  earliest_start: string | null
  company_id: number
}

interface MachineStatus {
  machine_id: string
  machine_name: string
  machine_category: string
  operator_id: string | null
  operator_name: string | null
  role: string | null
  cost_allocation_pct: number | null
  started_at: string | null
  duration_minutes: number | null
  session_id: string | null
  wo_id: string | null
  of_id: string | null
  run_id: string | null
  company_id: number | null
}

interface OperatorOnShift {
  id: string
  name: string
  badge_number: string | null
  department: string | null
  position: string | null
  machine_count: number
  machines_list: string | null
  primary_machine: string | null
  total_allocation_pct: number | null
}

interface CapacityRule {
  id: string
  machine_category: string
  max_machines_per_operator: number
  allows_monitoring: boolean | number
  default_monitoring_allocation_pct: number | null
  default_primary_allocation_pct: number | null
  notes: string | null
}

// ── Helpers ───��──────────────────────────────────────────────────

const CATEGORY_ICONS: Record<string, string> = {
  cnc_mill: 'CNC-F',
  cnc_lathe: 'CNC-T',
  edm_wire: 'EDM-H',
  edm_sink: 'EDM-P',
  grinder: 'RECT',
  press_hydraulic: 'PR-H',
  press_mechanical: 'PR-M',
  press_servo: 'PR-S',
  saw: 'SIER',
  cmm: 'CMM',
  bench: 'BANC',
}

const CATEGORY_COLORS: Record<string, string> = {
  cnc_mill: 'bg-blue-600',
  cnc_lathe: 'bg-blue-500',
  edm_wire: 'bg-purple-600',
  edm_sink: 'bg-purple-500',
  grinder: 'bg-orange-600',
  press_hydraulic: 'bg-red-600',
  press_mechanical: 'bg-red-500',
  press_servo: 'bg-red-400',
  saw: 'bg-yellow-600',
  cmm: 'bg-teal-600',
  bench: 'bg-gray-500',
}

function formatDuration(minutes: number | null): string {
  if (minutes == null) return '-'
  const h = Math.floor(minutes / 60)
  const m = minutes % 60
  return h > 0 ? `${h}h ${m}m` : `${m}m`
}

function machineCountColor(count: number): string {
  if (count === 0) return 'bg-gray-100 text-gray-600'
  if (count === 1) return 'bg-green-100 text-green-700'
  if (count === 2) return 'bg-yellow-100 text-yellow-700'
  return 'bg-orange-100 text-orange-700'
}

function roleBadge(role: string | null, t: ReturnType<typeof useTranslation>['t']): { label: string; cls: string } {
  switch (role) {
    case 'primary': return { label: t('operatorMachineBoard.rolePrimary'), cls: 'bg-green-100 text-green-700' }
    case 'monitoring': return { label: t('operatorMachineBoard.roleMonitoring'), cls: 'bg-blue-100 text-blue-700' }
    case 'secondary': return { label: t('operatorMachineBoard.roleSecondary'), cls: 'bg-yellow-100 text-yellow-700' }
    default: return { label: '-', cls: 'bg-gray-100 text-gray-500' }
  }
}


// ── Main Component ───────────────────────────────────────────────

export default function OperatorMachineBoard() {
  const { t } = useTranslation()
  const [selectedOperator, setSelectedOperator] = useState<string | null>(null)
  const [assignModal, setAssignModal] = useState<{ operatorId: string; operatorName: string } | null>(null)
  const [tab, setTab] = useState<'board' | 'rules'>('board')

  // Queries (auto-refresh 15s)
  const { data: assignments = [], isLoading: loadAssign } = useOperatorMachinesCurrent()
  const { data: machinesRaw = [], isLoading: loadMachines } = useOperatorMachinesAvailable()
  const { data: operators = [], isLoading: loadOps } = useOperatorsOnShift()
  const { data: rules = [] } = useCapacityRules()

  // Mutations
  const assignMut = useAssignOperatorMachine()
  const endMut = useEndOperatorSession()

  const assignmentList = normalizeApiList<OperatorAssignment>(assignments)
  const machineList = normalizeApiList<MachineStatus>(machinesRaw)
  const operatorList = normalizeApiList<OperatorOnShift>(operators)
  const ruleList = normalizeApiList<CapacityRule>(rules)

  const isLoading = loadAssign || loadMachines || loadOps

  // Group machines by category
  const machinesByCategory = useMemo(() => {
    const groups: Record<string, MachineStatus[]> = {}
    for (const m of machineList) {
      const cat = m.machine_category || 'other'
      if (!groups[cat]) groups[cat] = []
      groups[cat].push(m)
    }
    return groups
  }, [machineList])

  // Alerts
  const alerts = useMemo(() => {
    const result: { type: 'warning' | 'info'; message: string }[] = []

    // Operators near capacity
    for (const a of assignmentList) {
      const maxForCategories = ruleList.reduce((max, r) => Math.max(max, r.max_machines_per_operator), 3)
      if (a.machine_count >= maxForCategories) {
        result.push({
          type: 'warning',
          message: `${a.operator_name} ${t('operatorMachineBoard.hasMachinesAssigned')} ${a.machine_count} ${t('operatorMachineBoard.machinesLimit')}`,
        })
      }
      if (a.total_allocation_pct != null && a.total_allocation_pct > 100) {
        result.push({
          type: 'warning',
          message: `${a.operator_name}: ${t('operatorMachineBoard.totalAllocation')} ${a.total_allocation_pct}% (>100%)`,
        })
      }
    }

    // Machines without operators
    const unassigned = machineList.filter(m => !m.operator_id)
    if (unassigned.length > 0 && unassigned.length <= 5) {
      for (const m of unassigned) {
        result.push({
          type: 'info',
          message: `${m.machine_name} ${t('operatorMachineBoard.noOperatorAssigned')}`,
        })
      }
    } else if (unassigned.length > 5) {
      result.push({
        type: 'info',
        message: `${unassigned.length} ${t('operatorMachineBoard.machinesNoOperator')}`,
      })
    }

    return result
  }, [assignmentList, machineList, ruleList, t])

  // Stats
  const stats = useMemo(() => ({
    totalOperators: operatorList.length,
    activeOperators: assignmentList.length,
    totalMachines: machineList.length,
    assignedMachines: new Set(machineList.filter(m => m.operator_id).map(m => m.machine_id)).size,
    multiMachineOps: assignmentList.filter(a => a.machine_count >= 2).length,
  }), [operatorList, assignmentList, machineList])

  // Handle assign
  async function handleAssign(operatorId: string, machineId: string, role: string) {
    try {
      await assignMut.mutateAsync({ operator_id: operatorId, machine_id: machineId, role })
      setAssignModal(null)
    } catch (err) {
      alert(getErrorMessage(err))
    }
  }

  // Handle end session
  async function handleEndSession(operatorId: string, machineId: string) {
    if (!confirm(t('operatorMachineBoard.confirmEndAssignment'))) return
    try {
      await endMut.mutateAsync({ operator_id: operatorId, machine_id: machineId })
    } catch (err) {
      alert(getErrorMessage(err))
    }
  }

  return (
    <div className="space-y-4">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-2xl font-bold text-gray-800 flex items-center gap-2">
            <Users className="w-7 h-7 text-paver-blue" />
            {t('operatorMachines.title', 'Control Operario Multi-Maquina')}
          </h1>
          <p className="text-sm text-gray-600 dark:text-gray-300 mt-1">
            {t('operatorMachines.subtitle', 'Asignación en tiempo real de operarios a maquinas')}
          </p>
        </div>
        <div className="flex items-center gap-2">
          <button
            onClick={() => setTab('board')}
            className={clsx('px-3 py-1.5 text-sm rounded-lg font-medium transition-colors', tab === 'board' ? 'bg-paver-blue text-white' : 'bg-gray-100 text-gray-600 hover:bg-gray-200')}
          >
            {t('operatorMachineBoard.dashboard')}
          </button>
          <button
            onClick={() => setTab('rules')}
            className={clsx('px-3 py-1.5 text-sm rounded-lg font-medium transition-colors flex items-center gap-1', tab === 'rules' ? 'bg-paver-blue text-white' : 'bg-gray-100 text-gray-600 hover:bg-gray-200')}
          >
            <Settings className="w-4 h-4" /> {t('operatorMachineBoard.rules')}
          </button>
          {isLoading && <RefreshCw className="w-4 h-4 text-gray-500 dark:text-gray-400 animate-spin" />}
        </div>
      </div>

      {/* Stats Bar */}
      <div className="grid grid-cols-2 sm:grid-cols-5 gap-3">
        <StatCard label={t('operatorMachineBoard.operatorsOnShift')} value={stats.totalOperators} icon={<Users className="w-5 h-5 text-blue-500" />} />
        <StatCard label={t('operatorMachineBoard.operatorsWithMachine')} value={stats.activeOperators} icon={<User className="w-5 h-5 text-green-500" />} />
        <StatCard label={t('operatorMachineBoard.totalMachines')} value={stats.totalMachines} icon={<Cog className="w-5 h-5 text-gray-600 dark:text-gray-300" />} />
        <StatCard label={t('operatorMachineBoard.assignedMachines')} value={stats.assignedMachines} icon={<Monitor className="w-5 h-5 text-purple-500" />} />
        <StatCard label={t('operatorMachineBoard.multiMachine')} value={stats.multiMachineOps} icon={<Percent className="w-5 h-5 text-orange-500" />} />
      </div>

      {tab === 'board' ? (
        <div className="grid grid-cols-1 lg:grid-cols-3 gap-4">
          {/* LEFT: Operators */}
          <div className="lg:col-span-1 space-y-3">
            <h2 className="font-semibold text-gray-700 flex items-center gap-2">
              <Users className="w-5 h-5" /> {t('operatorMachineBoard.operatorsOnShift')}
            </h2>
            <div className="space-y-2 max-h-[600px] overflow-y-auto pr-1">
              {operatorList.length === 0 && !isLoading && (
                <p className="text-sm text-gray-500 dark:text-gray-400 italic py-4 text-center">{t('operatorMachineBoard.noOperatorsOnShift')}</p>
              )}
              {operatorList.map((op) => (
                <OperatorCard
                  key={op.id}
                  operator={op}
                  isSelected={selectedOperator === op.id}
                  onSelect={() => setSelectedOperator(selectedOperator === op.id ? null : op.id)}
                  onAssign={() => setAssignModal({ operatorId: op.id, operatorName: op.name })}
                  onEndSession={(machineId: string) => handleEndSession(op.id, machineId)}
                  machines={machineList.filter(m => m.operator_id === op.id)}
                />
              ))}
            </div>
          </div>

          {/* RIGHT: Machine Grid */}
          <div className="lg:col-span-2 space-y-3">
            <h2 className="font-semibold text-gray-700 flex items-center gap-2">
              <Cog className="w-5 h-5" /> {t('operatorMachineBoard.machinesByCategory')}
            </h2>
            <div className="space-y-4 max-h-[600px] overflow-y-auto pr-1">
              {Object.entries(machinesByCategory).sort(([a], [b]) => a.localeCompare(b)).map(([cat, machines]) => (
                <div key={cat}>
                  <div className="flex items-center gap-2 mb-2">
                    <span className={clsx('px-2 py-0.5 rounded text-xs font-bold text-white', CATEGORY_COLORS[cat] || 'bg-gray-500')}>
                      {CATEGORY_ICONS[cat] || cat.toUpperCase()}
                    </span>
                    <span className="text-sm font-medium text-gray-600">
                      {cat.replace(/_/g, ' ').toUpperCase()} ({machines.length})
                    </span>
                  </div>
                  <div className="grid grid-cols-1 sm:grid-cols-2 xl:grid-cols-3 gap-2">
                    {machines.map((m) => (
                      <MachineCard
                        key={`${m.machine_id}-${m.session_id || 'none'}`}
                        machine={m}
                        isHighlighted={selectedOperator != null && m.operator_id === selectedOperator}
                        onAssign={selectedOperator ? () => handleAssign(selectedOperator, m.machine_id, 'primary') : undefined}
                        onEnd={m.operator_id ? () => handleEndSession(m.operator_id!, m.machine_id) : undefined}
                      />
                    ))}
                  </div>
                </div>
              ))}
            </div>
          </div>
        </div>
      ) : (
        <CapacityRulesTab rules={ruleList} />
      )}

      {/* BOTTOM: Alerts */}
      {alerts.length > 0 && (
        <div className="space-y-2">
          <h2 className="font-semibold text-gray-700 flex items-center gap-2">
            <AlertTriangle className="w-5 h-5 text-yellow-500" /> {t('operatorMachineBoard.capacityAlerts')}
          </h2>
          <div className="space-y-1">
            {alerts.map((a, i) => (
              <div key={i} className={clsx('px-3 py-2 rounded-lg text-sm flex items-center gap-2',
                a.type === 'warning' ? 'bg-yellow-50 text-yellow-800 border border-yellow-200' : 'bg-blue-50 text-blue-800 border border-blue-200'
              )}>
                <AlertTriangle className="w-4 h-4 flex-shrink-0" />
                {a.message}
              </div>
            ))}
          </div>
        </div>
      )}

      {/* Assign Modal */}
      {assignModal && (
        <AssignModal
          operatorId={assignModal.operatorId}
          operatorName={assignModal.operatorName}
          machines={machineList.filter(m => !m.operator_id)}
          onAssign={(machineId, role) => handleAssign(assignModal.operatorId, machineId, role)}
          onClose={() => setAssignModal(null)}
          isLoading={assignMut.isPending}
        />
      )}
    </div>
  )
}


// ── Sub-Components ───────────────────────────────────────────────

function StatCard({ label, value, icon }: { label: string; value: number; icon: React.ReactNode }) {
  return (
    <div className="bg-white rounded-xl border border-gray-200 p-3 flex items-center gap-3">
      {icon}
      <div>
        <p className="text-xl font-bold text-gray-800">{value}</p>
        <p className="text-xs text-gray-600 dark:text-gray-300">{label}</p>
      </div>
    </div>
  )
}

function OperatorCard({
  operator, isSelected, onSelect, onAssign, onEndSession, machines,
}: {
  operator: OperatorOnShift
  isSelected: boolean
  onSelect: () => void
  onAssign: () => void
  onEndSession: (machineId: string) => void
  machines: MachineStatus[]
}) {
  const { t } = useTranslation()
  const mc = operator.machine_count

  return (
    <div
      className={clsx(
        'bg-white rounded-xl border-2 p-3 transition-all cursor-pointer',
        isSelected ? 'border-paver-blue shadow-md' : 'border-gray-200 hover:border-gray-300'
      )}
      onClick={onSelect}
    >
      <div className="flex items-center justify-between">
        <div className="flex items-center gap-2">
          <div className={clsx('w-9 h-9 rounded-full flex items-center justify-center text-sm font-bold', machineCountColor(mc))}>
            {mc}
          </div>
          <div>
            <p className="font-semibold text-gray-800 text-sm">{operator.name}</p>
            <p className="text-xs text-gray-600 dark:text-gray-300">
              {operator.badge_number && `#${operator.badge_number}`}
              {operator.department && ` - ${operator.department}`}
            </p>
          </div>
        </div>
        <button
          onClick={(e) => { e.stopPropagation(); onAssign() }}
          className="p-1.5 rounded-lg bg-paver-blue/10 text-paver-blue hover:bg-paver-blue/20 transition-colors"
          title={t('operatorMachineBoard.assignMachine')}
        >
          <Play className="w-4 h-4" />
        </button>
      </div>

      {/* Assigned machines */}
      {machines.length > 0 && (
        <div className="mt-2 space-y-1">
          {machines.map((m) => {
            const rb = roleBadge(m.role, t)
            return (
              <div key={m.session_id || m.machine_id} className="flex items-center justify-between text-xs bg-gray-50 rounded-lg px-2 py-1.5">
                <div className="flex items-center gap-1.5">
                  <span className={clsx('px-1.5 py-0.5 rounded text-[10px] font-bold text-white', CATEGORY_COLORS[m.machine_category] || 'bg-gray-500')}>
                    {CATEGORY_ICONS[m.machine_category] || '?'}
                  </span>
                  <span className="font-medium text-gray-700">{m.machine_name}</span>
                  <span className={clsx('px-1.5 py-0.5 rounded text-[10px] font-medium', rb.cls)}>{rb.label}</span>
                </div>
                <div className="flex items-center gap-2">
                  <span className="text-gray-500 dark:text-gray-400 flex items-center gap-0.5">
                    <Clock className="w-3 h-3" /> {formatDuration(m.duration_minutes)}
                  </span>
                  <button
                    onClick={(e) => { e.stopPropagation(); onEndSession(m.machine_id) }}
                    className="p-0.5 rounded text-red-400 hover:text-red-600 hover:bg-red-50"
                    title={t('operatorMachineBoard.endAssignment')}
                  >
                    <Square className="w-3.5 h-3.5" />
                  </button>
                </div>
              </div>
            )
          })}
        </div>
      )}

      {operator.total_allocation_pct != null && operator.total_allocation_pct > 0 && (
        <div className="mt-1.5 flex items-center gap-1 text-xs text-gray-500 dark:text-gray-400">
          <Percent className="w-3 h-3" />
          {t('operatorMachineBoard.totalAllocation')}: {operator.total_allocation_pct}%
        </div>
      )}
    </div>
  )
}

function MachineCard({
  machine, isHighlighted, onAssign, onEnd,
}: {
  machine: MachineStatus
  isHighlighted: boolean
  onAssign?: () => void
  onEnd?: () => void
}) {
  const { t } = useTranslation()
  const hasOp = !!machine.operator_id
  const rb = roleBadge(machine.role, t)

  return (
    <div className={clsx(
      'rounded-lg border p-2.5 transition-all text-sm',
      isHighlighted ? 'border-paver-blue bg-blue-50/50 shadow' : '',
      hasOp ? 'border-gray-200 bg-white' : 'border-dashed border-gray-300 bg-gray-50',
    )}>
      <div className="flex items-center justify-between mb-1.5">
        <span className="font-semibold text-gray-800 text-xs truncate">{machine.machine_name}</span>
        {hasOp && onEnd && (
          <button
            onClick={onEnd}
            className="p-0.5 rounded text-red-400 hover:text-red-600"
            title={t('operatorMachineBoard.finish')}
          >
            <Square className="w-3.5 h-3.5" />
          </button>
        )}
        {!hasOp && onAssign && (
          <button
            onClick={onAssign}
            className="p-0.5 rounded text-green-500 hover:text-green-700"
            title={t('operatorMachineBoard.assignSelectedOperator')}
            aria-label={t('operatorMachineBoard.assignOperator')}
          >
            <ChevronRight className="w-4 h-4" />
          </button>
        )}
      </div>

      {hasOp ? (
        <div className="space-y-1">
          <div className="flex items-center gap-1.5">
            <User className="w-3.5 h-3.5 text-gray-500 dark:text-gray-400" />
            <span className="text-xs text-gray-700 truncate">{machine.operator_name}</span>
          </div>
          <div className="flex items-center gap-1.5">
            <span className={clsx('px-1.5 py-0.5 rounded text-[10px] font-medium', rb.cls)}>{rb.label}</span>
            {machine.cost_allocation_pct != null && (
              <span className="text-[10px] text-gray-500 dark:text-gray-400">{machine.cost_allocation_pct}%</span>
            )}
            <span className="text-[10px] text-gray-500 dark:text-gray-400 ml-auto flex items-center gap-0.5">
              <Clock className="w-3 h-3" /> {formatDuration(machine.duration_minutes)}
            </span>
          </div>
        </div>
      ) : (
        <p className="text-xs text-gray-500 dark:text-gray-400 italic">{t('operatorMachineBoard.noOperator')}</p>
      )}
    </div>
  )
}

function AssignModal({
  operatorId: _operatorId, operatorName, machines, onAssign, onClose, isLoading,
}: {
  operatorId: string
  operatorName: string
  machines: MachineStatus[]
  onAssign: (machineId: string, role: string) => void
  onClose: () => void
  isLoading: boolean
}) {
  const { t } = useTranslation()
  void _operatorId // available for future use
  const [roleAssign, setRoleAssign] = useState<string>('primary')

  return (
    <div className="fixed inset-0 bg-black/40 flex items-center justify-center z-50" onClick={onClose}>
      <div className="bg-white rounded-2xl shadow-2xl w-full max-w-lg mx-4 max-h-[80vh] flex flex-col" onClick={e => e.stopPropagation()}>
        <div className="p-4 border-b">
          <h3 className="font-bold text-gray-800">{t('operatorMachineBoard.assignMachineToOperator')} {operatorName}</h3>
          <div className="flex items-center gap-2 mt-2">
            <label className="text-sm text-gray-600">{t('operatorMachineBoard.role')}:</label>
            {['primary', 'monitoring', 'secondary'].map(r => (
              <button
                key={r}
                onClick={() => setRoleAssign(r)}
                className={clsx('px-2 py-1 rounded text-xs font-medium transition-colors',
                  roleAssign === r ? roleBadge(r, t).cls + ' ring-2 ring-offset-1 ring-paver-blue' : 'bg-gray-100 text-gray-600 dark:text-gray-300'
                )}
              >
                {roleBadge(r, t).label}
              </button>
            ))}
          </div>
        </div>
        <div className="p-4 overflow-y-auto flex-1 space-y-2">
          {machines.length === 0 ? (
            <p className="text-sm text-gray-500 dark:text-gray-400 italic text-center py-4">{t('operatorMachineBoard.allMachinesAssigned')}</p>
          ) : (
            machines.map(m => (
              <button
                key={m.machine_id}
                onClick={() => onAssign(m.machine_id, roleAssign)}
                disabled={isLoading}
                className="w-full flex items-center gap-3 p-3 rounded-lg border border-gray-200 hover:border-paver-blue hover:bg-blue-50/30 transition-all text-left disabled:opacity-50"
              >
                <span className={clsx('px-2 py-1 rounded text-xs font-bold text-white', CATEGORY_COLORS[m.machine_category] || 'bg-gray-500')}>
                  {CATEGORY_ICONS[m.machine_category] || '?'}
                </span>
                <div>
                  <p className="font-medium text-gray-800 text-sm">{m.machine_name}</p>
                  <p className="text-xs text-gray-600 dark:text-gray-300">{m.machine_category.replace(/_/g, ' ')}</p>
                </div>
              </button>
            ))
          )}
        </div>
        <div className="p-3 border-t flex justify-end">
          <button onClick={onClose} className="px-4 py-2 text-sm rounded-lg bg-gray-100 text-gray-600 hover:bg-gray-200">
            {t('operatorMachineBoard.cancel')}
          </button>
        </div>
      </div>
    </div>
  )
}

function CapacityRulesTab({ rules }: { rules: CapacityRule[] }) {
  const { t } = useTranslation()
  return (
    <div className="bg-white rounded-xl border border-gray-200 overflow-hidden">
      <div className="p-4 border-b bg-gray-50">
        <h3 className="font-semibold text-gray-700 flex items-center gap-2">
          <Settings className="w-5 h-5" /> {t('operatorMachineBoard.capacityRulesByCategory')}
        </h3>
        <p className="text-xs text-gray-600 dark:text-gray-300 mt-1">{t('operatorMachineBoard.defineCapacityRulesDescription')}</p>
      </div>
      <div className="overflow-x-auto">
        <table className="w-full text-sm">
          <thead className="bg-gray-50 text-gray-600 text-xs uppercase">
            <tr>
              <th className="px-4 py-2 text-left">{t('operatorMachineBoard.category')}</th>
              <th className="px-4 py-2 text-center">{t('operatorMachineBoard.maxMachines')}</th>
              <th className="px-4 py-2 text-center">{t('operatorMachineBoard.allowsMonitoring')}</th>
              <th className="px-4 py-2 text-center">{t('operatorMachineBoard.primaryPercent')}</th>
              <th className="px-4 py-2 text-center">{t('operatorMachineBoard.monitoringPercent')}</th>
              <th className="px-4 py-2 text-left">{t('operatorMachineBoard.notes')}</th>
            </tr>
          </thead>
          <tbody className="divide-y divide-gray-100">
            {rules.map(r => (
              <tr key={r.id} className="hover:bg-gray-50">
                <td className="px-4 py-2.5">
                  <div className="flex items-center gap-2">
                    <span className={clsx('px-2 py-0.5 rounded text-xs font-bold text-white', CATEGORY_COLORS[r.machine_category] || 'bg-gray-500')}>
                      {CATEGORY_ICONS[r.machine_category] || '?'}
                    </span>
                    <span className="font-medium text-gray-800">{r.machine_category.replace(/_/g, ' ')}</span>
                  </div>
                </td>
                <td className="px-4 py-2.5 text-center">
                  <span className="font-bold text-gray-800">{r.max_machines_per_operator}</span>
                </td>
                <td className="px-4 py-2.5 text-center">
                  {r.allows_monitoring ? (
                    <span className="text-green-600 font-medium">{t('operatorMachineBoard.yes')}</span>
                  ) : (
                    <span className="text-red-500 font-medium">{t('operatorMachineBoard.no')}</span>
                  )}
                </td>
                <td className="px-4 py-2.5 text-center text-gray-600">
                  {r.default_primary_allocation_pct != null ? `${r.default_primary_allocation_pct}%` : '-'}
                </td>
                <td className="px-4 py-2.5 text-center text-gray-600">
                  {r.default_monitoring_allocation_pct != null ? `${r.default_monitoring_allocation_pct}%` : '-'}
                </td>
                <td className="px-4 py-2.5 text-gray-600 dark:text-gray-300 text-xs max-w-xs truncate">{r.notes || '-'}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </div>
  )
}
