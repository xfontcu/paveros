import { useState, useEffect } from 'react'
import { useTranslation } from 'react-i18next'
import { useNavigate } from 'react-router-dom'
import { logger } from '../utils/logger'
import { Plus } from 'lucide-react'
import { Button, Badge, Input } from '../components/ui'
import Table, { type Column } from '../components/ui/Table'
import EntityLink from '../components/ui/EntityLink'
import { useProducts } from '../hooks/useApi'
import { usePermissions } from '../hooks/usePermissions'
import { useAuth } from '../contexts/AuthContext'

const statusOptions = [
  { value: '', label: 'Todos' },
  { value: 'development', label: 'Development' },
  { value: 'prototype', label: 'Prototype' },
  { value: 'pre_series', label: 'Pre-Series' },
  { value: 'active', label: 'Active' },
  { value: 'obsolete', label: 'Obsolete' },
]

export default function ProductList() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const { canWrite } = usePermissions()
  const { user } = useAuth()
  const [status, setStatus] = useState('')
  const [search, setSearch] = useState('')
  const [debouncedSearch, setDebouncedSearch] = useState('')
  const [page, setPage] = useState(1)

  useEffect(() => {
    const timer = setTimeout(() => setDebouncedSearch(search), 300)
    return () => clearTimeout(timer)
  }, [search])

  const { data, isLoading } = useProducts({ page, status: status || undefined, search: debouncedSearch || undefined })
  // Defense in depth: filter deleted_at + company_id defensively (V4 + V1)
  const items = (() => {
    const list = (data as { items: Record<string, unknown>[] })?.items || (data as Record<string, unknown>[]) || []
    const originalLength = list.length
    const currentCompanyId = user?.company_id
    const filtered = list.filter(p => !p.deleted_at && (!p.company_id || p.company_id === currentCompanyId))
    if (filtered.length < originalLength) {
      logger.warn(`[SECURITY] Backend devolvió ${originalLength - filtered.length} registros deleted o cross-company en ProductList`)
    }
    return filtered
  })()

  const columns: Column<Record<string, unknown>>[] = [
    { key: 'internal_code', label: t('common.code'), className: 'font-mono font-semibold' },
    { key: 'name', label: t('common.name') },
    { key: 'product_family', label: t('productList.family'), render: (p) => p.product_family ? <span className="text-xs bg-gray-100 px-2 py-0.5 rounded">{String(p.product_family)}</span> : '-' },
    { key: 'customer_part_number', label: t('productList.customerRef'), className: 'font-mono text-xs', render: (p) => String(p.customer_part_number || '-') },
    { key: 'die_numbers', label: t('productList.die'), render: (p) => {
      const dieNumbers = String(p.die_numbers || '').split(', ').filter(Boolean)
      const dieIds = String(p.die_ids || '').split(',').filter(Boolean)
      if (!dieNumbers.length || !dieNumbers[0]) return <span className="text-gray-500 dark:text-gray-400">—</span>
      return (
        <div className="flex flex-wrap gap-1">
          {dieNumbers.map((num, i) => (
            <EntityLink key={dieIds[i] || i} type="die" id={dieIds[i]} label={num} />
          ))}
        </div>
      )
    }},
    { key: 'current_change_level', label: t('productList.changeLevel'), render: (p) => p.current_change_level ? <span className="font-mono text-xs font-semibold">{String(p.current_change_level)}</span> : <span className="text-gray-500 dark:text-gray-400">—</span> },
    { key: 'status', label: t('common.status'), render: (p) => <Badge value={String(p.status || '')} /> },
    { key: 'customer_name', label: t('productList.customer'), render: (p) => String(p.customer_name || '-') },
    { key: 'company_name', label: t('productList.company'), render: (p) => String(p.company_name || '-') },
    { key: 'created_at', label: t('documentDetail.created'), render: (p) => p.created_at ? new Date(String(p.created_at)).toLocaleDateString('es-ES') : '-' },
  ]

  return (
    <div className="space-y-4">
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-3">
        <h1 className="text-2xl font-bold text-gray-800">{t('productList.title')}</h1>
        <div className="flex gap-2">
          {canWrite('gmao') && (
            <Button icon={<Plus size={16} />} onClick={() => navigate('/products/new')}>
              {t('productList.newProduct')}
            </Button>
          )}
        </div>
      </div>

      {/* Filtros */}
      <div className="flex flex-col sm:flex-row gap-3">
        <div className="flex-1">
          <Input
            placeholder={t('productList.searchPlaceholder')}
            value={search}
            onChange={(e) => { setSearch(e.target.value); setPage(1) }}
          />
        </div>
        <select
          className="border rounded-lg px-3 py-2 text-sm bg-white"
          value={status}
          onChange={(e) => { setStatus(e.target.value); setPage(1) }}
        >
          {statusOptions.map(o => <option key={o.value} value={o.value}>{o.label}</option>)}
        </select>
      </div>

      {/* Tabla */}
      <Table
        columns={columns}
        data={items}
        loading={isLoading}
        emptyMessage={t('productList.noProducts')}
        onRowClick={(row) => navigate(`/products/${row.id}`)}
      />

      {/* Páginación simple */}
      <div className="flex justify-center gap-2">
        <Button variant="ghost" size="sm" disabled={page <= 1} onClick={() => setPage(p => p - 1)}>{t('common.previous')}</Button>
        <span className="text-sm text-gray-600 dark:text-gray-300 self-center">{t('productList.page')} {page}</span>
        <Button variant="ghost" size="sm" disabled={items.length < 20} onClick={() => setPage(p => p + 1)}>{t('common.next')}</Button>
      </div>
    </div>
  )
}

