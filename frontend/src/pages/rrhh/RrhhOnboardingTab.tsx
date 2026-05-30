/**
 * RrhhOnboardingTab - Kits de Onboarding
 */
import { useTranslation } from 'react-i18next'
import { Card } from '../../components/ui'
import { Package } from 'lucide-react'
import { clsx } from 'clsx'
import { useOnboardingList, useDeliverOnboarding } from '../../hooks/useApi'
import { onboardingStatusColors } from './shared'

export default function RrhhOnboardingTab() {
  const { t } = useTranslation()
  const { data: kits = [], isLoading } = useOnboardingList()
  const deliverKit = useDeliverOnboarding()

  return (
    <Card title={t('rrhhTabs.onboardingKits')}>
      {isLoading ? (
        <div className="flex justify-center py-8"><div className="animate-spin h-6 w-6 border-2 border-paver-blue border-t-transparent rounded-full" /></div>
      ) : (kits as Array<{
        id: string; staff_name: string; employee_code: string; status: string;
        target_arrival_date: string; mentor_name: string | null;
        epi_assigned: boolean; locker_prepared: boolean; badge_access_ready: boolean;
        system_account_ready: boolean; mentor_assigned: boolean;
      }>).length === 0 ? (
        <div className="text-center py-12 text-gray-300">
          <Package size={40} className="mx-auto mb-3 opacity-50" />
          <p className="text-sm">{t('rrhhTabs.noOnboardingKits')}</p>
        </div>
      ) : (
        <div className="overflow-x-auto">
          <table className="w-full text-sm">
            <thead>
              <tr className="border-b border-gray-100 bg-gray-50/50">
                <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('rrhhTabs.collaborator')}</th>
                <th className="text-center px-3 py-3 font-semibold text-gray-600">{t('common.status')}</th>
                <th className="text-center px-3 py-3 font-semibold text-gray-600">{t('rrhhTabs.arrival')}</th>
                <th className="text-center px-3 py-3 font-semibold text-gray-600">{t('rrhhTabs.checklist')}</th>
                <th className="text-center px-3 py-3 font-semibold text-gray-600">{t('rrhhTabs.mentor')}</th>
                <th className="text-center px-3 py-3"></th>
              </tr>
            </thead>
            <tbody>
              {(kits as Array<{
                id: string; staff_name: string; employee_code: string; status: string;
                target_arrival_date: string; mentor_name: string | null;
                epi_assigned: boolean; locker_prepared: boolean; badge_access_ready: boolean;
                system_account_ready: boolean; mentor_assigned: boolean;
              }>).map((kit) => {
                const checks = [kit.epi_assigned, kit.locker_prepared, kit.badge_access_ready, kit.system_account_ready, kit.mentor_assigned]
                const done = checks.filter(Boolean).length
                return (
                  <tr key={kit.id} className="border-b border-gray-50 hover:bg-gray-50/50">
                    <td className="px-4 py-3">
                      <p className="font-medium text-gray-800">{kit.staff_name}</p>
                      <p className="text-xs text-gray-500 dark:text-gray-400">{kit.employee_code}</p>
                    </td>
                    <td className="px-3 py-3 text-center">
                      <span className={clsx('px-2.5 py-1 rounded-full text-xs font-medium', onboardingStatusColors[kit.status])}>
                        {kit.status}
                      </span>
                    </td>
                    <td className="px-3 py-3 text-center text-xs text-gray-600">{kit.target_arrival_date}</td>
                    <td className="px-3 py-3 text-center">
                      <div className="flex items-center justify-center gap-1">
                        <div className="w-16 bg-gray-200 rounded-full h-2">
                          <div className="bg-paver-blue h-2 rounded-full" style={{ width: `${(done / 5) * 100}%` }} />
                        </div>
                        <span className="text-xs text-gray-600 dark:text-gray-300">{done}/5</span>
                      </div>
                    </td>
                    <td className="px-3 py-3 text-center text-xs text-gray-600">{kit.mentor_name || '-'}</td>
                    <td className="px-3 py-3 text-center">
                      {kit.status !== 'delivered' && kit.status !== 'cancelled' && (
                        <button
                          onClick={() => deliverKit.mutate(kit.id)}
                          disabled={deliverKit.isPending}
                          className="px-3 py-1 bg-green-500 text-white rounded-lg text-xs font-medium hover:bg-green-600 disabled:opacity-50"
                        >
                          {t('rrhhTabs.deliver')}
                        </button>
                      )}
                    </td>
                  </tr>
                )
              })}
            </tbody>
          </table>
        </div>
      )}
    </Card>
  )
}
