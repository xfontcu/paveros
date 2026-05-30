import { useState, useEffect } from 'react'
import { useTranslation } from 'react-i18next'
import { logger } from '../utils/logger'
import { useNavigate, useSearchParams } from 'react-router-dom'
import { Plus, Search } from 'lucide-react'
import { Button, Badge, Input } from '../components/ui'
import Table, { type Column } from '../components/ui/Table'
import { useDies } from '../hooks/useApi'
import { usePermissions } from '../hooks/usePermissions'
import { useAuth } from '../contexts/AuthContext'
import AiContextButton from '../components/AiContextButton'
import type { Die } from '../services/types'

const statusOptions = (t: any) => [
  { value: '', label: t('common.all') },
  { value: 'active', label: t('common.active') },
  { value: 'design', label: t('dieList.design') },
  { value: 'maintenance', label: t('dieList.maintenance') },
  { value: 'retired', label: t('dieList.retired') },
]

export default function DieList() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const { canWrite } = usePermissions()
  const { user } = useAuth()

  const [searchParams, setSearchParams] = useSearchParams()
  const status = searchParams.get('status') || ''
  const search = searchParams.get('q') || ''
  const page = Number(searchParams.get('page')) || 1

  const [debouncedSearch, setDebouncedSearch] = useState(search)

  const updateParam = (key: string, value: string | null) => {
    const next = new URLSearchParams(searchParams)
    if (value === null || value === '') {
      next.delete(key)
    } else {
      next.set(key, value)
    }
    setSearchParams(next, { replace: true })
  }

  useEffect(() => {
    const timer = setTimeout(() => setDebouncedSearch(search), 300)
    return () => clearTimeout(timer)
  }, [search])

  const { data, isLoading } = useDies({ page, status: status || undefined, search: debouncedSearch || undefined })
  // Defense in depth: filter deleted_at defensively (V4 + V1)
  const items = (() => {
    const list = (data as { items: (Die & Record<string, unknown>)[] })?.items || (data as (Die & Record<string, unknown>)[]) || []
    const originalLength = list.length
    const currentCompanyId = user?.company_id
    const filtered = list.filter(d => !d.deleted_at && (!d.company_id || d.company_id === currentCompanyId))
    if (filtered.length < originalLength) {
      logger.warn(`[SECURITY] Backend devolvió ${originalLength - filtered.length} registros deleted en DieList`)
    }
    return filtered as Die[]
  })()

  const columns: Column<Die>[] = [
    { key: 'die_number', label: t('dieList.numberDie'), className: 'font-mono font-semibold' },
    { key: 'process_type_name', label: t('dieList.process') },
    { key: 'press_line_name', label: t('dieList.press') },
    {
      key: 'current_strokes', label: t('dieList.strokes'),
      render: (d) => (
        <div className="flex items-center gap-2">
          <div className="w-20 bg-gray-100 rounded-full h-2">
            <div className="bg-paver-blue h-2 rounded-full" style={{ width: `${Math.min((d.current_strokes / Math.max(d.total_strokes_lifetime, 1)) * 100, 100)}%` }} />
          </div>
          <span className="text-xs text-gray-600 dark:text-gray-300">{(d.current_strokes || 0).toLocaleString()}</span>
        </div>
      ),
    },
    { key: 'status', label: t('dieList.estado'), render: (d) => <Badge value={d.status} type="die-status" /> },
    { key: 'last_maintenance_date', label: t('dieList.ultimoMto'), render: (d) => d.last_maintenance_date ? new Date(d.last_maintenance_date).toLocaleDateString('es-ES') : '-' },
  ]

  return (
    <div className="space-y-4">
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-3">
        <div className="flex items-center justify-between">
          <h1 className="text-2xl font-bold text-gray-800">{t('dieList.title')}</h1>
          <AiContextButton module="dies" action="analyze" />
        </div>
        {canWrite('gmao') && <Button icon={<Plus size={16} />} onClick={() => navigate('/dies/new')}>{t('dieList.newDie')}</Button>}
      </div>

      <div className="flex flex-col sm:flex-row gap-3">
        <div className="relative flex-1">
          <Search size={16} className="absolute left-3 top-1/2 -translate-y-1/2 text-gray-500 dark:text-gray-400" />
          <input
            data-tutorial="die-search"
            data-tour="search-input"
            className="w-full pl-9 pr-3 py-2 text-sm border border-gray-300 rounded-lg focus:outline-none focus:ring-2 focus:ring-paver-blue/30"
            placeholder={t('dieList.buscarTroquel')}
            value={search}
            onChange={e => { updateParam('q', e.target.value); updateParam('page', null) }}
          />
        </div>
        <Input
          variant="select"
          options={statusOptions(t)}
          value={status}
          onChange={e => { updateParam('status', e.target.value); updateParam('page', null) }}
          className="w-full sm:w-40"
        />
      </div>

      <div data-tutorial="die-list" data-tour="die-row-first" className="bg-white rounded-xl shadow-sm border border-gray-100">
        <Table columns={columns} data={items} loading={isLoading} onRowClick={(d) => navigate(`/dies/${d.id}`)} emptyMessage={t('dieList.noDiesFound')} />
      </div>

      <div className="flex justify-center gap-2">
        <Button variant="ghost" size="sm" disabled={page <= 1} onClick={() => updateParam('page', page > 2 ? String(page - 1) : null)}>{t('common.previous')}</Button>
        <span className="px-3 py-1.5 text-sm text-gray-600">{t('common.page')} {page}</span>
        <Button variant="ghost" size="sm" onClick={() => updateParam('page', String(page + 1))}>{t('common.next')}</Button>
      </div>
    </div>
  )
}

