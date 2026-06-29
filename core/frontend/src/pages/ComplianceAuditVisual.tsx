import { useEffect, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { CheckCircle, AlertTriangle, Shield, Eye, Copy, Download } from 'lucide-react'
import { Card, Badge } from '../components/ui'
import api from '../services/api'

interface AuditRecord {
  id: string
  table_name: string
  operation: string
  entity_id: string
  changed_by_name: string
  changed_at: string
  hash_chain_valid: boolean
  hash_value?: string
}

export default function ComplianceAuditVisual() {
  const { t } = useTranslation()
  const [records, setRecords] = useState<AuditRecord[]>([])
  const [loading, setLoading] = useState(true)
  const [filter, setFilter] = useState<'all' | 'valid' | 'compromised'>('all')
  const [showDetails, setShowDetails] = useState<string | null>(null)

  useEffect(() => {
    loadAuditTrail()
  }, [])

  async function loadAuditTrail() {
    try {
      setLoading(true)
      const response = await api.get('/audit/trail')
      // Assumir que el backend retorna array de registros con hash_chain_valid
      setRecords(response.data || [])
    } catch (error) {
      console.error('Error loading audit trail:', error)
    } finally {
      setLoading(false)
    }
  }

  const filteredRecords = records.filter(r => {
    if (filter === 'valid') return r.hash_chain_valid
    if (filter === 'compromised') return !r.hash_chain_valid
    return true
  })

  const compromisedCount = records.filter(r => !r.hash_chain_valid).length
  const validCount = records.filter(r => r.hash_chain_valid).length

  return (
    <div className="max-w-6xl mx-auto py-8 px-4">
      {/* Header */}
      <div className="mb-8">
        <div className="flex items-center gap-3 mb-2">
          <Shield className="text-blue-600" size={32} />
          <h1 className="text-3xl font-bold text-gray-900">
            {t('compliance.auditTrail')}
          </h1>
        </div>
        <p className="text-gray-600">
          {t('compliance.auditTrailDescription')} - IATF 8.2.3
        </p>
      </div>

      {/* Status Overview */}
      <div className="grid grid-cols-3 gap-4 mb-8">
        <Card>
          <div className="p-6">
            <p className="text-sm text-gray-600 mb-2">{t('compliance.totalRecords')}</p>
            <p className="text-3xl font-bold text-gray-900">{records.length}</p>
          </div>
        </Card>

        <Card className={validCount > 0 ? 'border-l-4 border-l-green-600' : ''}>
          <div className="p-6">
            <div className="flex items-center gap-2 mb-2">
              <CheckCircle className="text-green-600" size={20} />
              <p className="text-sm text-gray-600">{t('compliance.validRecords')}</p>
            </div>
            <p className="text-3xl font-bold text-green-600">{validCount}</p>
          </div>
        </Card>

        <Card className={compromisedCount > 0 ? 'border-l-4 border-l-red-600 bg-red-50' : ''}>
          <div className="p-6">
            <div className="flex items-center gap-2 mb-2">
              <AlertTriangle className="text-red-600" size={20} />
              <p className="text-sm text-red-700 font-semibold">
                {t('compliance.compromisedRecords')}
              </p>
            </div>
            <p className="text-3xl font-bold text-red-600">{compromisedCount}</p>
          </div>
        </Card>
      </div>

      {/* Critical Alert */}
      {compromisedCount > 0 && (
        <div role="alert" className="mb-8 p-6 bg-red-50 border-2 border-red-300 rounded-lg">
          <div className="flex gap-4">
            <AlertTriangle className="text-red-600 flex-shrink-0 mt-0.5" size={24} />
            <div>
              <h3 className="font-bold text-red-900 mb-2">
                🚨 {t('compliance.auditLedgerCompromised')}
              </h3>
              <p className="text-red-700 text-sm mb-3">
                {t('compliance.hashChainViolation')}: {compromisedCount} {t('common.records')} {t('compliance.contactAdmin')}
              </p>
              <button
                onClick={() => alert(t('compliance.incidentReportTBA'))}
                className="px-4 py-2 bg-red-600 text-white rounded-lg hover:bg-red-700 text-sm font-medium"
              >
                {t('compliance.reportIncident')}
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Filter Tabs */}
      <div className="flex gap-2 mb-6">
        {(['all', 'valid', 'compromised'] as const).map(f => (
          <button
            key={f}
            type="button"
            aria-pressed={filter === f}
            onClick={() => setFilter(f)}
            className={`px-4 py-2 rounded-lg font-medium transition-colors ${
              filter === f
                ? 'bg-blue-600 text-white'
                : 'bg-gray-100 text-gray-700 hover:bg-gray-200'
            }`}
          >
            {f === 'all' && t('common.all')}
            {f === 'valid' && `✅ ${t('compliance.valid')}`}
            {f === 'compromised' && `⚠️ ${t('compliance.compromised')}`}
          </button>
        ))}
      </div>

      {/* Audit Records List */}
      <ul role="list" className="space-y-3">
        {loading ? (
          <div className="text-center py-12 text-gray-500">
            {t('common.loading')}...
          </div>
        ) : filteredRecords.length === 0 ? (
          <div className="text-center py-12 text-gray-500">
            {t('common.noData')}
          </div>
        ) : (
          filteredRecords.map(record => (
            <li key={record.id}>
            <Card className="overflow-hidden">
              <div className="p-4">
                <div className="flex items-start justify-between">
                  <div className="flex-1">
                    <div className="flex items-center gap-2 mb-2">
                      {record.hash_chain_valid ? (
                        <CheckCircle className="text-green-600" size={20} />
                      ) : (
                        <AlertTriangle className="text-red-600" size={20} />
                      )}
                      <span className="font-semibold text-gray-900">
                        {record.table_name}
                      </span>
                      <Badge variant="secondary">
                        {record.operation.toUpperCase()}
                      </Badge>
                      <span className="text-sm text-gray-500">
                        {t('common.by')} {record.changed_by_name}
                      </span>
                    </div>
                    <p className="text-sm text-gray-600 mb-2">
                      {t('compliance.entity')}: {record.entity_id} • {new Date(record.changed_at).toLocaleString()}
                    </p>
                    <div className="flex items-center gap-2">
                      <span
                        className={`text-xs font-mono px-2 py-1 rounded ${
                          record.hash_chain_valid
                            ? 'bg-green-50 text-green-700'
                            : 'bg-red-50 text-red-700'
                        }`}
                      >
                        {record.hash_chain_valid ? `✅ ${t('compliance.valid')}` : `❌ ${t('compliance.compromised')}`}
                      </span>
                      {record.hash_value && (
                        <button
                          type="button"
                          aria-expanded={showDetails === record.id}
                          onClick={() => setShowDetails(showDetails === record.id ? null : record.id)}
                          className="text-xs text-blue-600 hover:underline flex items-center gap-1"
                        >
                          <Eye size={14} aria-hidden="true" />
                          {t('common.details')}
                        </button>
                      )}
                    </div>
                  </div>
                </div>

                {/* Expanded Details */}
                {showDetails === record.id && record.hash_value && (
                  <div className="mt-4 pt-4 border-t">
                    <p className="text-xs text-gray-600 mb-2">{t('compliance.hashValue')}:</p>
                    <div className="flex items-center gap-2 bg-gray-50 p-2 rounded font-mono text-xs">
                      <code className="flex-1 break-all text-gray-700">
                        {record.hash_value}
                      </code>
                      <button
                        type="button"
                        aria-label={t('common.copyHash')}
                        onClick={() => {
                          navigator.clipboard.writeText(record.hash_value || '')
                          alert(t('common.copiedToClipboard'))
                        }}
                        className="text-gray-500 hover:text-gray-700"
                      >
                        <Copy size={14} aria-hidden="true" />
                      </button>
                    </div>
                  </div>
                )}
              </div>
            </Card>
            </li>
          ))
        )}
      </ul>

      {/* Export Audit Trail */}
      <div className="mt-8 flex justify-center">
        <button
          onClick={() => alert(t('common.featureComingSoon'))}
          className="flex items-center gap-2 px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700"
        >
          <Download size={18} />
          {t('common.export')} {t('compliance.auditTrail')}
        </button>
      </div>
    </div>
  )
}
