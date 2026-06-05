/**
 * RrhhOnboardingTasksTab - Tareas de Acogida (Mig 27)
 */
import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { Card } from '../../components/ui'
import { ClipboardList, Check, X } from 'lucide-react'
import { clsx } from 'clsx'
import { useStaffOnboarding, useCompleteOnboardingTask } from '../../hooks/useApi'
import { taskTypeLabels, StaffMember } from './shared'
import { EmptyDropdownNotice } from '../../components/ui/EmptyDropdownNotice'

interface RrhhOnboardingTasksTabProps {
  staff: StaffMember[]
}

export default function RrhhOnboardingTasksTab({ staff }: RrhhOnboardingTasksTabProps) {
  const { t } = useTranslation()
  const [selectedStaff, setSelectedStaff] = useState<string>('')
  const { data: onboarding, isLoading } = useStaffOnboarding(selectedStaff)
  const completeMut = useCompleteOnboardingTask()

  const tasks: Array<{ task_type: string; completed_at: string | null }> = (onboarding as { tasks?: Array<{ task_type: string; completed_at: string | null }> })?.tasks ?? []
  const pending: Array<{ task_type: string }> = (onboarding as { pending?: Array<{ task_type: string }> })?.pending ?? []
  const completionPct: number = (onboarding as { completion_pct?: number })?.completion_pct ?? 0

  return (
    <div className="space-y-5">
      <Card title={t('rrhhTabs.onboardingTasksTitle')}>
        <div className="flex flex-wrap items-end gap-4 mb-5">
          <div>
            <label className="block text-xs text-gray-600 dark:text-gray-300 mb-1">{t('rrhhTabs.collaborator')}</label>
            {staff.length === 0 ? (
              <EmptyDropdownNotice entity="colaboradores" masterPath="/rrhh" hint="Da de alta al menos un colaborador en RRHH" />
            ) : (
              <select
                className="border border-gray-200 rounded-lg px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/30"
                value={selectedStaff}
                onChange={e => setSelectedStaff(e.target.value)}
              >
                <option value="">{t('rrhhTabs.selectOption')}</option>
                {staff.map((s) => (
                  <option key={s.id} value={s.id}>{s.nombre_completo} ({s.employee_code})</option>
                ))}
              </select>
            )}
          </div>
          {selectedStaff && onboarding && (
            <div className="flex items-center gap-3">
              <div className="w-32 bg-gray-100 rounded-full h-2">
                <div className="bg-paver-blue h-2 rounded-full transition-all" style={{ width: `${completionPct}%` }} />
              </div>
              <span className="text-sm font-semibold text-gray-700">{completionPct.toFixed(0)}%</span>
              {pending.length > 0 && (
                <span className="text-xs text-orange-600 font-medium">{pending.length} pendiente{pending.length !== 1 ? 's' : ''}</span>
              )}
            </div>
          )}
        </div>

        {!selectedStaff ? (
          <div className="text-center py-12 text-gray-300">
            <ClipboardList size={40} className="mx-auto mb-3 opacity-50" />
            <p className="text-sm">{t('rrhhTabs.selectCollaborator')}</p>
          </div>
        ) : isLoading ? (
          <div className="flex justify-center py-8"><div className="animate-spin h-6 w-6 border-2 border-paver-blue border-t-transparent rounded-full" /></div>
        ) : (
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
            {Object.entries(taskTypeLabels).map(([type, label]) => {
              const task = tasks.find((t) => t.task_type === type)
              const done = !!task?.completed_at
              return (
                <div
                  key={type}
                  className={clsx(
                    'flex items-center justify-between p-3 rounded-xl border',
                    done ? 'border-green-200 bg-green-50' : 'border-gray-200 bg-white'
                  )}
                >
                  <div className="flex items-center gap-3">
                    <div className={clsx('w-7 h-7 rounded-full flex items-center justify-center flex-shrink-0',
                      done ? 'bg-green-500' : 'bg-gray-200'
                    )}>
                      {done
                        ? <Check size={14} className="text-white" />
                        : <X size={14} className="text-gray-500 dark:text-gray-400" />
                      }
                    </div>
                    <div>
                      <p className={clsx('text-sm font-medium', done ? 'text-green-800' : 'text-gray-700')}>{label}</p>
                      {done && task?.completed_at && (
                        <p className="text-xs text-gray-500 dark:text-gray-400">{new Date(task.completed_at).toLocaleDateString('es-ES')}</p>
                      )}
                    </div>
                  </div>
                  {!done && (
                    <button
                      onClick={() => completeMut.mutate({ staffId: selectedStaff, taskType: type })}
                      disabled={completeMut.isPending}
                      className="text-xs px-3 py-1.5 bg-paver-blue text-white rounded-lg hover:bg-paver-blue/90 disabled:opacity-50 flex-shrink-0"
                    >
                      {t('rrhhTabs.complete')}
                    </button>
                  )}
                </div>
              )
            })}
          </div>
        )}
      </Card>
    </div>
  )
}
