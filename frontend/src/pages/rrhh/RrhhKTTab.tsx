/**
 * RrhhKTTab - Knowledge Transfer
 */
import { useTranslation } from 'react-i18next'
import { Card } from '../../components/ui'
import { ArrowRightLeft } from 'lucide-react'
import { clsx } from 'clsx'
import { useKTList, useValidateKT } from '../../hooks/useApi'
import { IluoBadge, ktStatusColors } from './shared'

export default function RrhhKTTab() {
  const { t } = useTranslation()
  const { data: ktList = [], isLoading } = useKTList()
  const validateKT = useValidateKT()

  return (
    <Card title={t('rrhhTabs.knowledgeTransfer')}>
      {isLoading ? (
        <div className="flex justify-center py-8"><div className="animate-spin h-6 w-6 border-2 border-paver-blue border-t-transparent rounded-full" /></div>
      ) : (ktList as Array<{
        id: string; departing_name: string; departing_code: string;
        skill_name: string; skill_code: string; iluo_level_to_transfer: string;
        status: string; successor_name: string | null; target_date: string | null;
      }>).length === 0 ? (
        <div className="text-center py-12 text-gray-300">
          <ArrowRightLeft size={40} className="mx-auto mb-3 opacity-50" />
          <p className="text-sm">{t('rrhhTabs.noKtPending')}</p>
        </div>
      ) : (
        <div className="overflow-x-auto">
          <table className="w-full text-sm">
            <thead>
              <tr className="border-b border-gray-100 bg-gray-50/50">
                <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('rrhhTabs.departingPerson')}</th>
                <th className="text-left px-3 py-3 font-semibold text-gray-600">{t('rrhhTabs.skill')}</th>
                <th className="text-center px-3 py-3 font-semibold text-gray-600">{t('rrhhTabs.level')}</th>
                <th className="text-center px-3 py-3 font-semibold text-gray-600">{t('common.status')}</th>
                <th className="text-left px-3 py-3 font-semibold text-gray-600">{t('rrhhTabs.successor')}</th>
                <th className="text-center px-3 py-3 font-semibold text-gray-600">{t('common.date')}</th>
                <th className="text-center px-3 py-3"></th>
              </tr>
            </thead>
            <tbody>
              {(ktList as Array<{
                id: string; departing_name: string; departing_code: string;
                skill_name: string; skill_code: string; iluo_level_to_transfer: string;
                status: string; successor_name: string | null; target_date: string | null;
              }>).map((kt) => (
                <tr key={kt.id} className="border-b border-gray-50 hover:bg-gray-50/50">
                  <td className="px-4 py-3">
                    <p className="font-medium text-gray-800">{kt.departing_name}</p>
                    <p className="text-xs text-gray-500 dark:text-gray-400">{kt.departing_code}</p>
                  </td>
                  <td className="px-3 py-3">
                    <p className="text-gray-700">{kt.skill_name}</p>
                    <p className="text-xs text-gray-500 dark:text-gray-400">{kt.skill_code}</p>
                  </td>
                  <td className="px-3 py-3 text-center">
                    <IluoBadge level={kt.iluo_level_to_transfer} active={true} />
                  </td>
                  <td className="px-3 py-3 text-center">
                    <span className={clsx('px-2.5 py-1 rounded-full text-xs font-medium', ktStatusColors[kt.status])}>
                      {kt.status.replace('_', ' ')}
                    </span>
                  </td>
                  <td className="px-3 py-3 text-sm text-gray-600">{kt.successor_name || <span className="text-gray-300">{t('rrhhTabs.unassigned')}</span>}</td>
                  <td className="px-3 py-3 text-center text-xs text-gray-600">{kt.target_date || '-'}</td>
                  <td className="px-3 py-3 text-center">
                    {kt.status === 'in_progress' && (
                      <button
                        onClick={() => validateKT.mutate(kt.id)}
                        disabled={validateKT.isPending}
                        className="px-3 py-1 bg-green-500 text-white rounded-lg text-xs font-medium hover:bg-green-600 disabled:opacity-50"
                      >
                        {t('rrhhTabs.validate')}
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
  )
}
