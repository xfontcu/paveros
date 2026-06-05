/**
 * RrhhBadgesTab - Badges PGO catalog and ranking
 */
import { useTranslation } from 'react-i18next'
import { Card } from '../../components/ui'
import { Award } from 'lucide-react'
import { clsx } from 'clsx'
import { useBadgeCatalog, useBadgeRanking } from '../../hooks/useApi'
import { badgeCategoryColors } from './shared'

export default function RrhhBadgesTab() {
  const { t } = useTranslation()
  const { data: catalog = [], isLoading: loadingCatalog } = useBadgeCatalog()
  const { data: ranking = [], isLoading: loadingRanking } = useBadgeRanking()

  return (
    <div className="grid grid-cols-1 lg:grid-cols-2 gap-5">
      {/* Badge Catalog */}
      <Card title={t('rrhhTabs.badgeCatalog')}>
        {loadingCatalog ? (
          <div className="flex justify-center py-8"><div className="animate-spin h-6 w-6 border-2 border-paver-blue border-t-transparent rounded-full" /></div>
        ) : (catalog as Array<{ id: string; badge_name: string; description: string; badge_category: string; points_value: number }>).length === 0 ? (
          <p className="text-sm text-gray-500 dark:text-gray-400 text-center py-8">{t('rrhhTabs.noBadgesConfigured')}</p>
        ) : (
          <div className="space-y-3">
            {(catalog as Array<{ id: string; badge_name: string; description: string; badge_category: string; points_value: number }>).map((b) => (
              <div key={b.id} className="flex items-center gap-3 p-3 bg-gray-50 rounded-lg">
                <div className="w-10 h-10 bg-paver-gold/10 rounded-lg flex items-center justify-center">
                  <Award size={20} className="text-paver-gold" />
                </div>
                <div className="flex-1 min-w-0">
                  <p className="font-medium text-gray-800 text-sm">{b.badge_name}</p>
                  <p className="text-xs text-gray-500 dark:text-gray-400 truncate">{b.description}</p>
                </div>
                <div className="flex items-center gap-2">
                  <span className={clsx('px-2 py-0.5 rounded-full text-[10px] font-medium', badgeCategoryColors[b.badge_category] || 'bg-gray-100 text-gray-600')}>
                    {b.badge_category}
                  </span>
                  <span className="text-sm font-bold text-paver-gold">{b.points_value}pts</span>
                </div>
              </div>
            ))}
          </div>
        )}
      </Card>

      {/* Badge Ranking */}
      <Card title={t('rrhhTabs.rankingByPoints')}>
        {loadingRanking ? (
          <div className="flex justify-center py-8"><div className="animate-spin h-6 w-6 border-2 border-paver-blue border-t-transparent rounded-full" /></div>
        ) : (ranking as Array<{ staff_id: string; staff_name: string; company_name: string; total_badges: number; total_points: number }>).length === 0 ? (
          <p className="text-sm text-gray-500 dark:text-gray-400 text-center py-8">{t('rrhhTabs.noBadgesAwarded')}</p>
        ) : (
          <div className="space-y-2">
            {(ranking as Array<{ staff_id: string; staff_name: string; company_name: string; total_badges: number; total_points: number }>).map((r, i) => (
              <div key={r.staff_id} className="flex items-center gap-3 p-3 rounded-lg hover:bg-gray-50">
                <span className={clsx(
                  'w-8 h-8 rounded-full flex items-center justify-center text-sm font-bold',
                  i === 0 ? 'bg-amber-100 text-amber-700' :
                  i === 1 ? 'bg-gray-200 text-gray-700' :
                  i === 2 ? 'bg-orange-100 text-orange-700' :
                  'bg-gray-100 text-gray-600 dark:text-gray-300'
                )}>
                  {i + 1}
                </span>
                <div className="flex-1">
                  <p className="text-sm font-medium text-gray-800">{r.staff_name}</p>
                  <p className="text-xs text-gray-500 dark:text-gray-400">{r.company_name} · {r.total_badges} badges</p>
                </div>
                <span className="text-lg font-bold text-paver-gold">{r.total_points}</span>
              </div>
            ))}
          </div>
        )}
      </Card>
    </div>
  )
}
