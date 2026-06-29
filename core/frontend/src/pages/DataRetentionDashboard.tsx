import { useEffect, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { Calendar, AlertTriangle, Trash2, CheckCircle } from 'lucide-react'
import { Card, Badge } from '../components/ui'

interface RetentionPolicy {
  data_type: string
  retention_days: number
  retention_date_calculated: string
  last_purge_date: string
  records_count: number
  status: 'active' | 'expiring_soon' | 'expired'
}

export default function DataRetentionDashboard() {
  const { t } = useTranslation()
  const [policies, setPolicies] = useState<RetentionPolicy[]>([])
  const [loading, setLoading] = useState(true)

  useEffect(() => {
    loadRetentionPolicies()
  }, [])

  async function loadRetentionPolicies() {
    try {
      setLoading(true)
      // Mock data for demonstration - backend would provide real policies
      const mockPolicies: RetentionPolicy[] = [
        {
          data_type: 'Personal Data',
          retention_days: 1095, // 3 years
          retention_date_calculated: '2029-06-28',
          last_purge_date: '2024-06-28',
          records_count: 1240,
          status: 'active'
        },
        {
          data_type: 'Salary/Tax Data',
          retention_days: 2555, // 7 years
          retention_date_calculated: '2033-06-28',
          last_purge_date: '2024-06-28',
          records_count: 5820,
          status: 'active'
        },
        {
          data_type: 'Audit Logs',
          retention_days: 2555, // 7 years
          retention_date_calculated: '2033-06-28',
          last_purge_date: '2024-06-28',
          records_count: 234890,
          status: 'active'
        },
        {
          data_type: 'Biometric Data',
          retention_days: 30,
          retention_date_calculated: '2026-07-28',
          last_purge_date: '2024-06-28',
          records_count: 58,
          status: 'expiring_soon'
        },
        {
          data_type: 'Access Logs',
          retention_days: 180,
          retention_date_calculated: '2026-12-25',
          last_purge_date: '2024-06-28',
          records_count: 123456,
          status: 'active'
        },
        {
          data_type: 'Email/Communication',
          retention_days: 1095, // 3 years
          retention_date_calculated: '2029-06-28',
          last_purge_date: '2024-06-28',
          records_count: 45670,
          status: 'active'
        }
      ]
      setPolicies(mockPolicies)
    } catch (error) {
      console.error('Error loading retention policies:', error)
    } finally {
      setLoading(false)
    }
  }

  const statusIcon = (status: string) => {
    switch (status) {
      case 'active':
        return <CheckCircle className="text-green-600" size={20} aria-hidden="true" />
      case 'expiring_soon':
        return <AlertTriangle className="text-yellow-600" size={20} aria-hidden="true" />
      case 'expired':
        return <Trash2 className="text-red-600" size={20} aria-hidden="true" />
      default:
        return null
    }
  }

  const daysUntilExpiry = (dateStr: string) => {
    const target = new Date(dateStr)
    const today = new Date()
    const days = Math.floor((target.getTime() - today.getTime()) / (1000 * 60 * 60 * 24))
    return days
  }

  return (
    <div className="max-w-6xl mx-auto py-8 px-4">
      {/* Header */}
      <div className="mb-8">
        <div className="flex items-center gap-3 mb-2">
          <Calendar className="text-blue-600" size={32} />
          <h1 className="text-3xl font-bold text-gray-900">
            {t('compliance.dataRetention')}
          </h1>
        </div>
        <p className="text-gray-600">
          {t('compliance.dataRetentionDescription')} - GDPR Art. 5(1)(e)
        </p>
      </div>

      {/* GDPR Requirement Box */}
      <Card className="mb-8 bg-blue-50 border-l-4 border-l-blue-600">
        <div className="p-6">
          <h2 className="font-semibold text-blue-900 mb-2">{t('compliance.gdprArticle5')}</h2>
          <p className="text-sm text-blue-800">
            {t('compliance.gdprArticle5Description')}
          </p>
        </div>
      </Card>

      {/* Retention Policies List */}
      <div className="space-y-4">
        {loading ? (
          <div className="text-center py-12 text-gray-500">
            {t('common.loading')}...
          </div>
        ) : policies.length === 0 ? (
          <div className="text-center py-12 text-gray-500">
            {t('common.noData')}
          </div>
        ) : (
          policies.map((policy, idx) => {
            const daysLeft = daysUntilExpiry(policy.retention_date_calculated)
            const percentUsed = Math.min(100, Math.max(0, 100 - (daysLeft / (policy.retention_days / 100))))

            return (
              <Card key={idx} className="overflow-hidden">
                <div className="p-6">
                  {/* Header Row */}
                  <div className="flex items-center justify-between mb-4">
                    <div className="flex items-center gap-3">
                      {statusIcon(policy.status)}
                      <div>
                        <h3 className="font-semibold text-gray-900">
                          {policy.data_type}
                        </h3>
                        <p className="text-sm text-gray-600">
                          {policy.records_count.toLocaleString()} {t('common.records')}
                        </p>
                      </div>
                    </div>
                    <Badge
                      variant={
                        policy.status === 'active'
                          ? 'success'
                          : policy.status === 'expiring_soon'
                            ? 'warning'
                            : 'danger'
                      }
                    >
                      {policy.status === 'active' && `✅ ${t('compliance.active')}`}
                      {policy.status === 'expiring_soon' && `⚠️ ${t('compliance.expiringSoon')}`}
                      {policy.status === 'expired' && `❌ ${t('compliance.expired')}`}
                    </Badge>
                  </div>

                  {/* Timeline */}
                  <div className="bg-gray-100 rounded-full h-2 mb-2 overflow-hidden">
                    <div
                      role="progressbar"
                      aria-valuenow={Math.round(percentUsed)}
                      aria-valuemin={0}
                      aria-valuemax={100}
                      aria-label={t('compliance.retentionProgress', { type: policy.data_type })}
                      className={`h-full transition-all ${
                        policy.status === 'active'
                          ? 'bg-green-600'
                          : policy.status === 'expiring_soon'
                            ? 'bg-yellow-600'
                            : 'bg-red-600'
                      }`}
                      style={{ width: `${percentUsed}%` }}
                    />
                  </div>

                  {/* Details */}
                  <div className="grid grid-cols-3 gap-4 text-sm">
                    <div>
                      <p className="text-gray-600">{t('compliance.retentionPeriod')}</p>
                      <p className="font-semibold text-gray-900">
                        {policy.retention_days} {t('common.days')} ({(policy.retention_days / 365).toFixed(1)} {t('common.years')})
                      </p>
                    </div>
                    <div>
                      <p className="text-gray-600">{t('compliance.expiresOn')}</p>
                      <p className="font-semibold text-gray-900">
                        {new Date(policy.retention_date_calculated).toLocaleDateString()}
                      </p>
                    </div>
                    <div>
                      <p className="text-gray-600">{t('compliance.daysUntilExpiry')}</p>
                      <p
                        className={`font-semibold ${
                          daysLeft < 30 ? 'text-red-600' : daysLeft < 90 ? 'text-yellow-600' : 'text-green-600'
                        }`}
                      >
                        {daysLeft} {t('common.days')}
                      </p>
                    </div>
                  </div>

                  {/* Warning for expiring soon */}
                  {policy.status === 'expiring_soon' && (
                    <div role="alert" className="mt-4 p-3 bg-yellow-50 border border-yellow-200 rounded text-sm text-yellow-700">
                      ⚠️ {t('compliance.purgeWarning', { days: daysLeft })}
                    </div>
                  )}
                </div>
              </Card>
            )
          })
        )}
      </div>

      {/* Compliance Status */}
      <div className="mt-8 p-6 bg-green-50 border border-green-200 rounded-lg">
        <div className="flex items-start gap-4">
          <CheckCircle className="text-green-600 flex-shrink-0 mt-1" size={24} />
          <div>
            <h3 className="font-semibold text-green-900 mb-1">
              {t('compliance.policiesActive')}
            </h3>
            <p className="text-sm text-green-700">
              {t('compliance.policiesActiveDescription')}
            </p>
          </div>
        </div>
      </div>

      {/* Actions */}
      <div className="mt-8 flex gap-4 justify-end">
        <button
          type="button"
          onClick={() => alert(t('compliance.downloadReport'))}
          className="px-4 py-2 bg-gray-100 text-gray-700 rounded-lg hover:bg-gray-200 font-medium"
        >
          {t('common.download')} {t('common.report')}
        </button>
        <button
          type="button"
          onClick={() => alert(t('compliance.triggerPurge'))}
          className="px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700 font-medium"
        >
          {t('compliance.forcePurge')}
        </button>
      </div>
    </div>
  )
}
