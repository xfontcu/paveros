/**
 * RrhhMachineIluoTab - Machine ILUO Requirements
 */
import { useTranslation } from 'react-i18next'
import { Card } from '../../components/ui'
import { Settings } from 'lucide-react'
import { useMachineIluo } from '../../hooks/useApi'
import { IluoBadge } from './shared'

export default function RrhhMachineIluoTab() {
  const { t } = useTranslation()
  const { data: requirements = [], isLoading } = useMachineIluo()

  return (
    <Card title={t('rrhhTabs.machineIluoTitle')}>
      {isLoading ? (
        <div className="flex justify-center py-8"><div className="animate-spin h-6 w-6 border-2 border-paver-blue border-t-transparent rounded-full" /></div>
      ) : (requirements as Array<{
        id: string; press_line_name: string; skill_name: string; skill_code: string;
        required_iluo_level: string; die_number: string | null;
        restriction_reason: string | null; valid_from: string; valid_to: string | null;
      }>).length === 0 ? (
        <div className="text-center py-12 text-gray-300">
          <Settings size={40} className="mx-auto mb-3 opacity-50" />
          <p className="text-sm">{t('rrhhTabs.noRequirements')}</p>
        </div>
      ) : (
        <div className="overflow-x-auto">
          <table className="w-full text-sm">
            <thead>
              <tr className="border-b border-gray-100 bg-gray-50/50">
                <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('rrhhTabs.pressLine')}</th>
                <th className="text-left px-3 py-3 font-semibold text-gray-600">{t('rrhhTabs.skill')}</th>
                <th className="text-center px-3 py-3 font-semibold text-gray-600">{t('rrhhTabs.requiredLevel')}</th>
                <th className="text-left px-3 py-3 font-semibold text-gray-600">{t('rrhhTabs.die')}</th>
                <th className="text-left px-3 py-3 font-semibold text-gray-600">{t('rrhhTabs.restriction')}</th>
                <th className="text-center px-3 py-3 font-semibold text-gray-600">{t('rrhhTabs.validity')}</th>
              </tr>
            </thead>
            <tbody>
              {(requirements as Array<{
                id: string; press_line_name: string; skill_name: string; skill_code: string;
                required_iluo_level: string; die_number: string | null;
                restriction_reason: string | null; valid_from: string; valid_to: string | null;
              }>).map((r) => (
                <tr key={r.id} className="border-b border-gray-50 hover:bg-gray-50/50">
                  <td className="px-4 py-3 font-medium text-gray-800">{r.press_line_name}</td>
                  <td className="px-3 py-3">
                    <p className="text-gray-700">{r.skill_name}</p>
                    <p className="text-xs text-gray-500 dark:text-gray-400">{r.skill_code}</p>
                  </td>
                  <td className="px-3 py-3 text-center">
                    <IluoBadge level={r.required_iluo_level} active={true} />
                  </td>
                  <td className="px-3 py-3 text-sm text-gray-600">{r.die_number || <span className="text-gray-300">{t('rrhhTabs.entireMachine')}</span>}</td>
                  <td className="px-3 py-3 text-xs text-gray-600 dark:text-gray-300 max-w-[200px] truncate">{r.restriction_reason || '-'}</td>
                  <td className="px-3 py-3 text-center text-xs text-gray-600">
                    {r.valid_from}{r.valid_to ? ` - ${r.valid_to}` : ` (${t('rrhhTabs.noEnd')})`}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
    </Card>
  )
}
