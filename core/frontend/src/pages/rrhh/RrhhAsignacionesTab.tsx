/**
 * RrhhAsignacionesTab - Asignaciónes de Personal (Mig 27)
 */
import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { Card } from '../../components/ui'
import { UserCheck, Plus } from 'lucide-react'
import { useStaffAssignments, useCreateStaffAssignment, useEndStaffAssignment } from '../../hooks/useApi'
// Pilar 2 Zero-Typing — §1.1 staff↔caja↔cupula
// Sonnet Z01 (paralelo) crea StaffSelect/MasterDataSelect.
import StaffSelect from '../../components/ui/StaffSelect'
import MasterDataSelect from '../../components/ui/MasterDataSelect'

export default function RrhhAsignacionesTab() {
  const { t } = useTranslation()
  const [showForm, setShowForm] = useState(false)
  const [formData, setFormData] = useState({
    staff_id: '', assignment_type: 'work_cell',
    scope_id: '', notes: '',
  })
  const { data: assignments = [], isLoading } = useStaffAssignments()
  const createMut = useCreateStaffAssignment()
  const endMut = useEndStaffAssignment()

  const handleCreate = () => {
    if (!formData.staff_id || !formData.scope_id) return
    createMut.mutate(formData, {
      onSuccess: () => {
        setShowForm(false)
        setFormData({ staff_id: '', assignment_type: 'work_cell', scope_id: '', notes: '' })
      },
    })
  }

  type AssignmentRow = {
    id: string; staff_name: string | null; staff_id: string; employee_code: string;
    assignment_type: string; scope_name: string | null; scope_id: string;
    start_date: string | null; end_date: string | null; notes: string | null;
  }

  return (
    <div className="space-y-5">
      <Card title={t('rrhhTabs.assignmentsTitle')}>
        <div className="flex justify-end mb-4">
          <button
            onClick={() => setShowForm(v => !v)}
            className="flex items-center gap-1.5 px-3 py-2 bg-paver-blue text-white rounded-lg text-sm hover:bg-paver-blue/90"
          >
            <Plus size={14} /> {t('rrhhTabs.newAssignment')}
          </button>
        </div>

        {showForm && (
          <div className="bg-gray-50 rounded-xl p-4 mb-5 grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-3">
            <div>
              <label className="block text-xs text-gray-600 dark:text-gray-300 mb-1">{t('rrhhTabs.staffIdLabel')}</label>
              {/* Pilar 2 Zero-Typing + §1.1 staff↔caja↔cupula:
                  ANTES <input text libre> donde el usuario pegaba UUID → VIOLABA §1.1.
                  AHORA <StaffSelect> cataloga TODO staff activo con avatar+rol. */}
              <StaffSelect
                value={formData.staff_id}
                onChange={(id) => setFormData(f => ({ ...f, staff_id: id ?? '' }))}
                filter="all"
                required
                showAvatar
                showRole
                data-testid="rrhh-staff-assign"
              />
            </div>
            <div>
              <label className="block text-xs text-gray-600 dark:text-gray-300 mb-1">{t('rrhhTabs.assignmentType')}</label>
              <select
                className="w-full border border-gray-200 rounded-lg px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/30"
                value={formData.assignment_type}
                onChange={e => setFormData(f => ({ ...f, assignment_type: e.target.value }))}
              >
                <option value="work_cell">{t('rrhhTabs.workCell')}</option>
                <option value="machine">{t('rrhhTabs.machine')}</option>
                <option value="project">{t('rrhhTabs.project')}</option>
                <option value="department">{t('common.department')}</option>
              </select>
            </div>
            <div>
              <label className="block text-xs text-gray-600 dark:text-gray-300 mb-1">{t('rrhhTabs.scopeIdLabel')}</label>
              {/* Pilar 2 Zero-Typing: scope_id dependiente de assignment_type.
                  Endpoint mapeado dinamicamente a tabla maestra correspondiente. */}
              <MasterDataSelect
                endpoint={
                  formData.assignment_type === 'machine' ? 'machines' :
                  formData.assignment_type === 'project' ? 'projects' :
                  formData.assignment_type === 'department' ? 'departments' :
                  'work_cells'
                }
                value={formData.scope_id}
                onChange={(id) => setFormData(f => ({ ...f, scope_id: id == null ? '' : String(id) }))}
                placeholder={t('rrhhTabs.scopeIdPlaceholder')}
                required
                data-testid="rrhh-scope-id"
              />
            </div>
            <div>
              <label className="block text-xs text-gray-600 dark:text-gray-300 mb-1">{t('common.notes')}</label>
              <input
                className="w-full border border-gray-200 rounded-lg px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/30"
                placeholder={t('common.optional')}
                value={formData.notes}
                onChange={e => setFormData(f => ({ ...f, notes: e.target.value }))}
              />
            </div>
            <div className="sm:col-span-2 lg:col-span-4 flex gap-2">
              <button
                onClick={handleCreate}
                disabled={createMut.isPending}
                className="px-4 py-2 bg-green-600 text-white rounded-lg text-sm hover:bg-green-700 disabled:opacity-50"
              >
                {createMut.isPending ? t('rrhhTabs.saving') : t('common.save')}
              </button>
              <button onClick={() => setShowForm(false)} className="px-4 py-2 bg-gray-200 text-gray-700 rounded-lg text-sm hover:bg-gray-300">
                {t('common.cancel')}
              </button>
            </div>
          </div>
        )}

        {isLoading ? (
          <div className="flex justify-center py-8"><div className="animate-spin h-6 w-6 border-2 border-paver-blue border-t-transparent rounded-full" /></div>
        ) : (assignments as AssignmentRow[]).length === 0 ? (
          <div className="text-center py-12 text-gray-300">
            <UserCheck size={40} className="mx-auto mb-3 opacity-50" />
            <p className="text-sm">{t('rrhhTabs.noActiveAssignments')}</p>
          </div>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="border-b border-gray-100 bg-gray-50/50">
                  <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('rrhhTabs.collaborator')}</th>
                  <th className="text-left px-3 py-3 font-semibold text-gray-600">{t('common.type')}</th>
                  <th className="text-left px-3 py-3 font-semibold text-gray-600">{t('rrhhTabs.resource')}</th>
                  <th className="text-center px-3 py-3 font-semibold text-gray-600">{t('rrhhTabs.start')}</th>
                  <th className="text-center px-3 py-3 font-semibold text-gray-600">{t('rrhhTabs.end')}</th>
                  <th className="text-left px-3 py-3 font-semibold text-gray-600">{t('common.notes')}</th>
                  <th className="px-3 py-3" />
                </tr>
              </thead>
              <tbody>
                {(assignments as AssignmentRow[]).map((a) => (
                  <tr key={a.id} className="border-b border-gray-50 hover:bg-gray-50/50">
                    <td className="px-4 py-3">
                      <p className="font-medium text-gray-800">{a.staff_name ?? a.staff_id}</p>
                      <p className="text-xs text-gray-500 dark:text-gray-400">{a.employee_code}</p>
                    </td>
                    <td className="px-3 py-3">
                      <span className="px-2 py-0.5 rounded-full text-[11px] font-medium bg-blue-100 text-blue-700">
                        {a.assignment_type}
                      </span>
                    </td>
                    <td className="px-3 py-3 text-xs text-gray-600">{a.scope_name ?? a.scope_id}</td>
                    <td className="px-3 py-3 text-center text-xs text-gray-600">
                      {a.start_date ? new Date(a.start_date).toLocaleDateString('es-ES') : '\u2014'}
                    </td>
                    <td className="px-3 py-3 text-center text-xs text-gray-600">
                      {a.end_date
                        ? new Date(a.end_date).toLocaleDateString('es-ES')
                        : <span className="text-green-600 font-medium">{t('common.active')}</span>
                      }
                    </td>
                    <td className="px-3 py-3 text-xs text-gray-600 dark:text-gray-300">{a.notes ?? '\u2014'}</td>
                    <td className="px-3 py-3 text-right">
                      {!a.end_date && (
                        <button
                          onClick={() => endMut.mutate({ id: a.id })}
                          disabled={endMut.isPending}
                          className="text-xs px-2 py-1 bg-gray-100 text-gray-600 rounded hover:bg-red-100 hover:text-red-700 transition-colors disabled:opacity-50"
                          title={t('rrhhTabs.endAssignment')}
                        >
                          {t('rrhhTabs.finalize')}
                        </button>
                      )}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </Card>
    </div>
  )
}
