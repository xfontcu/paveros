import { useState, useEffect } from 'react'
import { useTranslation } from 'react-i18next'
import { useNavigate } from 'react-router-dom'
import { logger } from '../utils/logger'
import { Plus, Sparkles, Layers } from 'lucide-react'
import { Button, Badge, Input } from '../components/ui'
import Table, { type Column } from '../components/ui/Table'
import { useStripDesigns } from '../hooks/useApi'
import { usePermissions } from '../hooks/usePermissions'
import { useAuth } from '../contexts/AuthContext'

const qualityOptions = [
  { value: '', label: 'Todos' },
  { value: 'pendiente', label: 'Pendiente' },
  { value: 'ok', label: 'OK' },
  { value: 'con_problemas', label: 'Con Problemas' },
  { value: 'rediseniado', label: 'Rediseniado' },
]

const statusOptions = [
  { value: '', label: 'Todos' },
  { value: 'borrador', label: 'Borrador' },
  { value: 'en_revisión', label: 'En Revisión' },
  { value: 'aprobado', label: 'Aprobado' },
  { value: 'en_Producción', label: 'En Producción' },
  { value: 'obsoleto', label: 'Obsoleto' },
]

const qualityColors: Record<string, string> = {
  pendiente: 'bg-gray-100 text-gray-700 dark:bg-gray-700 dark:text-gray-300',
  ok: 'bg-green-100 text-green-800 dark:bg-green-900/40 dark:text-green-300',
  con_problemas: 'bg-yellow-100 text-yellow-800 dark:bg-yellow-900/40 dark:text-yellow-300',
  rediseniado: 'bg-red-100 text-red-800 dark:bg-red-900/40 dark:text-red-300',
}

export default function StripDesignList() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const { canWrite } = usePermissions()
  const { user } = useAuth()
  const [quality, setQuality] = useState('')
  const [status, setStatus] = useState('')
  const [search, setSearch] = useState('')
  const [debouncedSearch, setDebouncedSearch] = useState('')
  const [page, setPage] = useState(1)

  useEffect(() => {
    const timer = setTimeout(() => setDebouncedSearch(search), 300)
    return () => clearTimeout(timer)
  }, [search])

  const { data, isLoading } = useStripDesigns({
    page,
    quality_outcome: quality || undefined,
    status: status || undefined,
    search: debouncedSearch || undefined,
  })
  // Defense in depth: filter deleted_at + company_id defensively (V4 + V1)
  const items = (() => {
    const list = (data as { items: Record<string, unknown>[] })?.items || []
    const originalLength = list.length
    const currentCompanyId = user?.company_id
    const filtered = list.filter(s => !s.deleted_at && (!s.company_id || s.company_id === currentCompanyId))
    if (filtered.length < originalLength) {
      logger.warn(`[SECURITY] Backend devolvió ${originalLength - filtered.length} registros deleted o cross-company en StripDesignList`)
    }
    return filtered
  })()
  const total = (data as { total: number })?.total || 0

  const columns: Column<Record<string, unknown>>[] = [
    {
      key: 'die_number',
      label: t('stripDesignList.troquel'),
      className: 'font-mono font-semibold text-paver-blue dark:text-blue-400',
    },
    { key: 'num_stages', label: t('stripDesignList.etapas'), className: 'text-center' },
    {
      key: 'material_grade',
      label: t('stripDesignList.material'),
      render: (r) => (
        <span className="text-xs bg-gray-100 dark:bg-gray-700 px-2 py-0.5 rounded">
          {String(r.material_grade || '-')}
        </span>
      ),
    },
    {
      key: 'material_thickness_mm',
      label: t('stripDesignList.espesor'),
      render: (r) => r.material_thickness_mm != null ? `${r.material_thickness_mm}` : '-',
    },
    {
      key: 'strip_width_mm',
      label: t('stripDesignList.ancho'),
      render: (r) => r.strip_width_mm != null ? `${r.strip_width_mm}` : '-',
    },
    {
      key: 'progression_mm',
      label: t('stripDesignList.paso'),
      render: (r) => r.progression_mm != null ? `${r.progression_mm}` : '-',
    },
    {
      key: 'material_utilization_pct',
      label: t('stripDesignList.aprovechamiento'),
      render: (r) => {
        const val = r.material_utilization_pct as number | null
        if (val == null) return '-'
        const color = val >= 80 ? 'text-green-600 dark:text-green-400' : val >= 60 ? 'text-yellow-600 dark:text-yellow-400' : 'text-red-600 dark:text-red-400'
        return <span className={`font-semibold ${color}`}>{val.toFixed(1)}%</span>
      },
    },
    {
      key: 'quality_outcome',
      label: t('stripDesignList.calidad'),
      render: (r) => {
        const q = String(r.quality_outcome || 'pendiente')
        return (
          <span className={`px-2 py-0.5 rounded-full text-xs font-medium ${qualityColors[q] || ''}`}>
            {q.replace('_', ' ')}
          </span>
        )
      },
    },
    {
      key: 'status',
      label: t('stripDesignList.estado'),
      render: (r) => <Badge value={String(r.status || '')} />,
    },
    {
      key: 'disenador',
      label: t('stripDesignList.disenador'),
      render: (r) => String(r.disenador || '-'),
    },
    {
      key: 'created_at',
      label: t('stripDesignList.creado'),
      render: (r) => r.created_at ? new Date(String(r.created_at)).toLocaleDateString('es-ES') : '-',
    },
  ]

  return (
    <div className="space-y-4">
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-3">
        <div className="flex items-center gap-2">
          <Layers size={24} className="text-paver-blue dark:text-blue-400" />
          <h1 className="text-2xl font-bold text-gray-800 dark:text-gray-100">{t('stripDesignList.title')}</h1>
          <span className="text-sm text-gray-500 dark:text-gray-400">({total})</span>
        </div>
        <div className="flex gap-2">
          <Button
            variant="secondary"
            icon={<Sparkles size={16} />}
            onClick={() => navigate('/strip-designs/ia-proposal')}
            className="bg-gradient-to-r from-purple-500 to-indigo-600 text-white hover:from-purple-600 hover:to-indigo-700 border-0"
          >
            {t('stripDesignList.propuestaIA')}
          </Button>
          {canWrite('gmao') && (
            <Button icon={<Plus size={16} />} onClick={() => navigate('/strip-designs/new')}>
              {t('stripDesignList.nuevoDiseño')}
            </Button>
          )}
        </div>
      </div>

      {/* Filtros */}
      <div className="flex flex-col sm:flex-row gap-3">
        <div className="flex-1">
          <Input
            placeholder={t('stripDesignList.buscarPorTroquelMaterial')}
            value={search}
            onChange={(e) => { setSearch(e.target.value); setPage(1) }}
          />
        </div>
        <select
          className="border rounded-lg px-3 py-2 text-sm bg-white dark:bg-gray-800 dark:border-gray-600 dark:text-gray-200"
          value={quality}
          onChange={(e) => { setQuality(e.target.value); setPage(1) }}
        >
          {qualityOptions.map(o => <option key={o.value} value={o.value}>{o.label}</option>)}
        </select>
        <select
          className="border rounded-lg px-3 py-2 text-sm bg-white dark:bg-gray-800 dark:border-gray-600 dark:text-gray-200"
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
        emptyMessage={t('stripDesignList.noEncontrados')}
        onRowClick={(row) => navigate(`/strip-designs/${row.id}`)}
      />

      {/* Páginacion */}
      {total > 20 && (
        <div className="flex items-center justify-between text-sm text-gray-500 dark:text-gray-400">
          <span>{t('stripDesignList.paginaX', { page, total: Math.ceil(total / 20) })}</span>
          <div className="flex gap-2">
            <button
              disabled={page <= 1}
              onClick={() => setPage(p => p - 1)}
              className="px-3 py-1 border rounded-lg disabled:opacity-40 hover:bg-gray-100 dark:hover:bg-gray-700 dark:border-gray-600"
            >
              {t('stripDesignList.anterior')}
            </button>
            <button
              disabled={page >= Math.ceil(total / 20)}
              onClick={() => setPage(p => p + 1)}
              className="px-3 py-1 border rounded-lg disabled:opacity-40 hover:bg-gray-100 dark:hover:bg-gray-700 dark:border-gray-600"
            >
              {t('stripDesignList.siguiente')}
            </button>
          </div>
        </div>
      )}
    </div>
  )
}

