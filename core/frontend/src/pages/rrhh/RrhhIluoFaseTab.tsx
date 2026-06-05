/**
 * RrhhIluoFaseTab - ILUO por Fase (Mig 27)
 */
import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { Card } from '../../components/ui'
import { BookOpen, AlertTriangle, CheckCircle, Plus, Trash2 } from 'lucide-react'
// clsx removed — not used in this tab
import { useStaffIluoQualifications, useUpsertIluoQualification, useDeleteIluoQualification } from '../../hooks/useApi'
import { IluoBadge, iluoLevelOrder, StaffMember } from './shared'
import { EmptyDropdownNotice } from '../../components/ui/EmptyDropdownNotice'

interface RrhhIluoFaseTabProps {
  staff: StaffMember[]
}

export default function RrhhIluoFaseTab({ staff }: RrhhIluoFaseTabProps) {
  const { t } = useTranslation()
  const [selectedStaff, setSelectedStaff] = useState<string>('')
  const [showForm, setShowForm] = useState(false)
  const [formData, setFormData] = useState({ phase_type_id: '', level: 'I', required_level: 'U', notes: '' })

  const { data: quals = [], isLoading } = useStaffIluoQualifications(selectedStaff)
  const upsertMut = useUpsertIluoQualification()
  const deleteMut = useDeleteIluoQualification()

  const handleUpsert = () => {
    if (!selectedStaff || !formData.phase_type_id) return
    upsertMut.mutate(
      { staffId: selectedStaff, data: formData },
      { onSuccess: () => { setShowForm(false); setFormData({ phase_type_id: '', level: 'I', required_level: 'U', notes: '' }) } }
    )
  }

  type QualRow = {
    phase_type_id: string; phase_name: string | null; phase_code: string;
    level: string; required_level: string | null; is_sufficient: boolean; notes: string | null;
  }

  return (
    <div className="space-y-5">
      <Card title={t('rrhhTabs.iluoByPhaseTitle')}>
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
          {selectedStaff && (
            <button
              onClick={() => setShowForm(v => !v)}
              className="flex items-center gap-1.5 px-3 py-2 bg-paver-blue text-white rounded-lg text-sm hover:bg-paver-blue/90"
            >
              <Plus size={14} /> {t('rrhhTabs.newQualification')}
            </button>
          )}
        </div>

        {showForm && (
          <div className="bg-gray-50 rounded-xl p-4 mb-5 grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-3">
            <div>
              <label className="block text-xs text-gray-600 dark:text-gray-300 mb-1">{t('rrhhTabs.phaseTypeIdLabel')}</label>
              <input
                className="w-full border border-gray-200 rounded-lg px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/30"
                placeholder={t('rrhhTabs.phaseTypeIdPlaceholder')}
                value={formData.phase_type_id}
                onChange={e => setFormData(f => ({ ...f, phase_type_id: e.target.value }))}
              />
            </div>
            <div>
              <label className="block text-xs text-gray-600 dark:text-gray-300 mb-1">{t('rrhhTabs.currentLevel')}</label>
              <select
                className="w-full border border-gray-200 rounded-lg px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/30"
                value={formData.level}
                onChange={e => setFormData(f => ({ ...f, level: e.target.value }))}
              >
                {iluoLevelOrder.map(l => <option key={l} value={l}>{l}</option>)}
              </select>
            </div>
            <div>
              <label className="block text-xs text-gray-600 dark:text-gray-300 mb-1">{t('rrhhTabs.requiredLevel')}</label>
              <select
                className="w-full border border-gray-200 rounded-lg px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/30"
                value={formData.required_level}
                onChange={e => setFormData(f => ({ ...f, required_level: e.target.value }))}
              >
                {iluoLevelOrder.map(l => <option key={l} value={l}>{l}</option>)}
              </select>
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
                onClick={handleUpsert}
                disabled={upsertMut.isPending}
                className="px-4 py-2 bg-green-600 text-white rounded-lg text-sm hover:bg-green-700 disabled:opacity-50"
              >
                {upsertMut.isPending ? t('rrhhTabs.saving') : t('common.save')}
              </button>
              <button onClick={() => setShowForm(false)} className="px-4 py-2 bg-gray-200 text-gray-700 rounded-lg text-sm hover:bg-gray-300">
                {t('common.cancel')}
              </button>
            </div>
          </div>
        )}

        {!selectedStaff ? (
          <div className="text-center py-12 text-gray-300">
            <BookOpen size={40} className="mx-auto mb-3 opacity-50" />
            <p className="text-sm">{t('rrhhTabs.selectCollaborator')}</p>
          </div>
        ) : isLoading ? (
          <div className="flex justify-center py-8"><div className="animate-spin h-6 w-6 border-2 border-paver-blue border-t-transparent rounded-full" /></div>
        ) : (quals as QualRow[]).length === 0 ? (
          <div className="text-center py-12 text-gray-300">
            <BookOpen size={40} className="mx-auto mb-3 opacity-50" />
            <p className="text-sm">{t('rrhhTabs.noIluoQualifications')}</p>
          </div>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="border-b border-gray-100 bg-gray-50/50">
                  <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('rrhhTabs.phaseType')}</th>
                  <th className="text-center px-3 py-3 font-semibold text-gray-600">{t('rrhhTabs.currentLevel')}</th>
                  <th className="text-center px-3 py-3 font-semibold text-gray-600">{t('rrhhTabs.required')}</th>
                  <th className="text-center px-3 py-3 font-semibold text-gray-600">{t('common.status')}</th>
                  <th className="text-left px-3 py-3 font-semibold text-gray-600">{t('common.notes')}</th>
                  <th className="px-3 py-3" />
                </tr>
              </thead>
              <tbody>
                {(quals as QualRow[]).map((q) => (
                  <tr key={q.phase_type_id} className="border-b border-gray-50 hover:bg-gray-50/50">
                    <td className="px-4 py-3">
                      <p className="font-medium text-gray-800">{q.phase_name ?? q.phase_type_id}</p>
                      <p className="text-xs text-gray-500 dark:text-gray-400">{q.phase_code}</p>
                    </td>
                    <td className="px-3 py-3 text-center">
                      <IluoBadge level={q.level} active />
                    </td>
                    <td className="px-3 py-3 text-center">
                      {q.required_level ? <IluoBadge level={q.required_level} active /> : <span className="text-gray-500 dark:text-gray-400 text-xs">{'\u2014'}</span>}
                    </td>
                    <td className="px-3 py-3 text-center">
                      {q.is_sufficient
                        ? <span className="inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-[11px] font-medium bg-green-100 text-green-700"><CheckCircle size={12} /> {t('rrhhTabs.sufficient')}</span>
                        : <span className="inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-[11px] font-medium bg-red-100 text-red-700"><AlertTriangle size={12} /> {t('rrhhTabs.insufficient')}</span>
                      }
                    </td>
                    <td className="px-3 py-3 text-xs text-gray-600 dark:text-gray-300">{q.notes ?? '\u2014'}</td>
                    <td className="px-3 py-3 text-right">
                      <button
                        onClick={() => deleteMut.mutate({ staffId: selectedStaff, phaseTypeId: q.phase_type_id })}
                        disabled={deleteMut.isPending}
                        className="text-gray-500 dark:text-gray-400 hover:text-red-500 transition-colors"
                        title={t('common.delete')}
                      >
                        <Trash2 size={15} />
                      </button>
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
