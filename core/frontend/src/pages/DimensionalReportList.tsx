/**
 * DimensionalReportList - PaverBD
 * Lista de Informes Dimensionales
 * Filtros: troquel, smart_code, resultado
 * Dark theme, responsive
 */
import { useState, useEffect } from 'react'
import { useNavigate } from 'react-router-dom'
import { useTranslation } from 'react-i18next'
import { logger } from '../utils/logger'
import { Plus, Search } from 'lucide-react'
import { Button, Input } from '../components/ui'
import Table, { type Column } from '../components/ui/Table'
import EntityLink from '../components/ui/EntityLink'
import { usePermissions } from '../hooks/usePermissions'
import { useAuth } from '../contexts/AuthContext'

interface DimensionalReport {
  id: string
  report_number: string
  smart_code: string
  die_number: string
  die_id: string
  batch_number: string
  report_date: string
  result: string
  pass_rate_pct: number | null
  inspector_name: string | null
  source_format: string | null
  company_name?: string
}

const resultBadgeConfig: Record<string, { bg: string; text: string }> = {
  approved: { bg: 'bg-green-900/60', text: 'text-green-300' },
  rejected: { bg: 'bg-red-900/60', text: 'text-red-300' },
  conditional: { bg: 'bg-yellow-900/60', text: 'text-yellow-300' },
  pending: { bg: 'bg-gray-700', text: 'text-gray-300' },
  pass: { bg: 'bg-green-900/60', text: 'text-green-300' },
  fail: { bg: 'bg-red-900/60', text: 'text-red-300' },
}

export default function DimensionalReportList() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const { canWrite } = usePermissions()
  const { user } = useAuth()

  const [reports, setReports] = useState<DimensionalReport[]>([])
  const [isLoading, setIsLoading] = useState(true)
  const [error, setError] = useState('')

  const [filters, setFilters] = useState({
    smart_code: '',
    die_id: '',
    result: '',
  })
  const [debouncedSearch, setDebouncedSearch] = useState('')
  const [page, setPage] = useState(1)

  // Debounce search
  useEffect(() => {
    const timer = setTimeout(() => setDebouncedSearch(filters.smart_code), 300)
    return () => clearTimeout(timer)
  }, [filters.smart_code])

  // Fetch reports
  useEffect(() => {
    const fetchReports = async () => {
      setIsLoading(true)
      setError('')
      try {
        const params = new URLSearchParams({
          page: String(page),
          page_size: '20',
        })

        if (debouncedSearch) params.append('smart_code', debouncedSearch)
        if (filters.die_id) params.append('die_id', filters.die_id)
        if (filters.result) params.append('result', filters.result)

        const response = await fetch(`/api/quality/dimensional-reports?${params}`)
        if (!response.ok) throw new Error(`HTTP ${response.status}`)

        const data = await response.json()
        let items = Array.isArray(data) ? data : data.items || []
        // Defense in depth: filter deleted_at + company_id defensively (V4 + V1)
        const originalLength = items.length
        const currentCompanyId = user?.company_id
        items = items.filter((r: Record<string, unknown>) => !r.deleted_at && (!r.company_id || r.company_id === currentCompanyId))
        if (items.length < originalLength) {
          logger.warn(`[SECURITY] Backend devolvió ${originalLength - items.length} registros deleted o cross-company en DimensionalReportList`)
        }
        setReports(items as DimensionalReport[])
      } catch (err) {
        setError(String(err))
        setReports([])
      } finally {
        setIsLoading(false)
      }
    }

    fetchReports()
  }, [page, debouncedSearch, filters.die_id, filters.result, user?.company_id])

  const resultBadge = (result: string) => {
    const cfg = resultBadgeConfig[result] || resultBadgeConfig.pending
    return (
      <span className={`inline-block px-2.5 py-1 rounded-full text-xs font-medium ${cfg.bg} ${cfg.text}`}>
        {result}
      </span>
    )
  }

  const columns: Column<DimensionalReport>[] = [
    {
      key: 'report_number',
      label: t('dimensionalReports.reportNumber'),
      className: 'font-mono font-semibold',
      render: (row) => (
        <span
          onClick={() => navigate(`/quality/dimensional-reports/${row.id}`)}
          className="text-blue-400 hover:text-blue-300 cursor-pointer"
        >
          {row.report_number}
        </span>
      ),
    },
    {
      key: 'smart_code',
      label: t('dimensionalReports.smartCode'),
      className: 'font-mono text-sm',
    },
    {
      key: 'die_number',
      label: t('dimensionalReports.die'),
      render: (row) => (
        <EntityLink
          type="die"
          id={row.die_id}
          label={row.die_number}
          fallback={row.die_number || '-'}
        />
      ),
    },
    {
      key: 'batch_number',
      label: t('dimensionalReports.batch'),
      className: 'font-mono',
    },
    {
      key: 'report_date',
      label: t('dimensionalReports.date'),
      render: (row) =>
        row.report_date
          ? new Date(row.report_date).toLocaleDateString('es-ES')
          : '-',
    },
    {
      key: 'result',
      label: t('dimensionalReports.result'),
      render: (row) => resultBadge(row.result),
    },
    {
      key: 'pass_rate_pct',
      label: t('dimensionalReports.passRate'),
      render: (row) =>
        row.pass_rate_pct != null ? `${row.pass_rate_pct.toFixed(1)}%` : '-',
    },
    {
      key: 'inspector_name',
      label: t('dimensionalReports.inspector'),
    },
    {
      key: 'source_format',
      label: t('dimensionalReports.source'),
      render: (row) => (
        <span className="text-xs bg-gray-700/50 px-2 py-1 rounded">
          {row.source_format || '-'}
        </span>
      ),
    },
  ]

  return (
    <div className="space-y-4">
      {/* Header */}
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-3">
        <h1 className="text-2xl font-bold text-gray-100">
          {t('dimensionalReports.title')}
        </h1>
        <div className="flex gap-2">
          {canWrite('quality') && (
            <Button icon={<Plus size={16} />} onClick={() => navigate('/quality/dimensional-reports/new')}>
              {t('dimensionalReports.newReport')}
            </Button>
          )}
        </div>
      </div>

      {/* Filtros */}
      <div className="flex flex-col sm:flex-row gap-3">
        <div className="flex-1 relative">
          <Search size={16} className="absolute left-3 top-1/2 -translate-y-1/2 text-gray-600 dark:text-gray-300 pointer-events-none" />
          <Input
            placeholder={t('dimensionalReports.searchSmartCode')}
            value={filters.smart_code}
            className="pl-9"
            onChange={(e) => {
              setFilters({ ...filters, smart_code: e.target.value })
              setPage(1)
            }}
          />
        </div>
        <select
          className="border border-gray-700 rounded-lg px-3 py-2 text-sm bg-gray-800 text-gray-100 hover:border-gray-600"
          value={filters.result}
          onChange={(e) => {
            setFilters({ ...filters, result: e.target.value })
            setPage(1)
          }}
        >
          <option value="">{t('dimensionalReports.allResults')}</option>
          <option value="approved">{t('dimensionalReports.approved')}</option>
          <option value="rejected">{t('dimensionalReports.rejected')}</option>
          <option value="conditional">{t('dimensionalReports.conditional')}</option>
          <option value="pending">{t('dimensionalReports.pending')}</option>
        </select>
      </div>

      {/* Error */}
      {error && (
        <div className="bg-red-900/20 border border-red-700/50 rounded-lg p-3 text-red-300 text-sm">
          {error}
        </div>
      )}

      {/* Tabla */}
      <Table
        columns={columns}
        data={reports}
        loading={isLoading}
        emptyMessage={t('dimensionalReports.noReports')}
        onRowClick={(row) => navigate(`/quality/dimensional-reports/${row.id}`)}
      />

      {/* Paginación */}
      <div className="flex justify-center gap-2">
        <Button
          variant="ghost"
          size="sm"
          disabled={page <= 1}
          onClick={() => setPage((p) => p - 1)}
        >
          {t('common.previous')}
        </Button>
        <span className="text-sm text-gray-500 dark:text-gray-400 self-center">
          {t('dimensionalReports.page')} {page}
        </span>
        <Button
          variant="ghost"
          size="sm"
          disabled={reports.length < 20}
          onClick={() => setPage((p) => p + 1)}
        >
          {t('common.next')}
        </Button>
      </div>
    </div>
  )
}

