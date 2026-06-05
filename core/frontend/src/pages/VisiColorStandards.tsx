/**
 * VisiColorStandards - PaverBD
 * Tabla de los 29 colores VISI Paver con deteccion automatica de tipo de mecanizado.
 * Ruta: /visi/colors
 */
import { useMemo, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { normalizeApiList } from '../utils/normalizeApiList'
import { Palette, Zap, Target, Wrench, CircleDot, Eye, EyeOff } from 'lucide-react'
import { useVisiColorStandards } from '../hooks/useApi'
import { Card } from '../components/ui'
import clsx from 'clsx'

interface ColorStandard {
  color_id: number
  r: number
  g: number
  b: number
  tolerance_type: string
  tolerance_inner: string | null
  tolerance_outer: string | null
  surface_finish: string | null
  machining_type: string
  vdwf_compatible: boolean | number
  description_es: string | null
  description_en: string | null
  is_active: boolean | number
}

// Helper para traducir badges dinámicamente (necesita t() en el componente)
const getMachiningBadgeTranslations = (t: ReturnType<typeof useTranslation>['t']): Record<string, { label: string; bg: string; text: string; icon: typeof Zap }> => ({
  acabado_preciso:  { label: t('visiColorStandards.precisoLabel'),       bg: 'bg-orange-900/60',  text: 'text-orange-300',  icon: Target },
  acabado_standard: { label: t('visiColorStandards.standardLabel'),      bg: 'bg-green-900/60',   text: 'text-green-300',   icon: Wrench },
  desbaste:         { label: t('visiColorStandards.desbasteLabel'),      bg: 'bg-gray-700',       text: 'text-gray-300',    icon: Wrench },
  wire_edm:         { label: t('visiColorStandards.wireEdmLabel'),       bg: 'bg-blue-900/60',    text: 'text-blue-300',    icon: Zap },
  rosca:            { label: t('visiColorStandards.roscaLabel'),         bg: 'bg-yellow-900/60',  text: 'text-yellow-300',  icon: CircleDot },
  rosca_fina:       { label: t('visiColorStandards.roscaFinaLabel'),     bg: 'bg-yellow-900/60',  text: 'text-yellow-300',  icon: CircleDot },
  rosca_pulgada:    { label: t('visiColorStandards.roscaPulgLabel'),     bg: 'bg-yellow-900/60',  text: 'text-yellow-300',  icon: CircleDot },
  rosca_especial:   { label: t('visiColorStandards.roscaEspLabel'),      bg: 'bg-yellow-900/60',  text: 'text-yellow-300',  icon: CircleDot },
  referencia:       { label: t('visiColorStandards.referenciaLabel'),    bg: 'bg-purple-900/60',  text: 'text-purple-300',  icon: Target },
  libre:            { label: t('visiColorStandards.libreLabel'),         bg: 'bg-gray-800',       text: 'text-gray-500',    icon: Eye },
})

type FilterType = 'all' | 'acabado_preciso' | 'acabado_standard' | 'desbaste' | 'wire_edm' | 'rosca' | 'referencia' | 'libre'

// Helper para opciones de filtro con traducción dinámica
const getFilterOptions = (t: ReturnType<typeof useTranslation>['t']): { value: FilterType; label: string }[] => [
  { value: 'all', label: t('visiColorStandards.todosLabel') },
  { value: 'acabado_preciso', label: t('visiColorStandards.precisoLabel') },
  { value: 'acabado_standard', label: t('visiColorStandards.standardLabel') },
  { value: 'desbaste', label: t('visiColorStandards.desbasteLabel') },
  { value: 'wire_edm', label: t('visiColorStandards.wireEdmLabel') },
  { value: 'rosca', label: t('visiColorStandards.roscasLabel') },
  { value: 'referencia', label: t('visiColorStandards.referenciaLabel') },
  { value: 'libre', label: t('visiColorStandards.libreLabel') },
]

export default function VisiColorStandards() {
  const { t } = useTranslation()
  const { data: colorsRaw, isLoading } = useVisiColorStandards()
  const [filter, setFilter] = useState<FilterType>('all')
  const [showVdwfOnly, setShowVdwfOnly] = useState(false)

  const machiningBadge = useMemo(() => getMachiningBadgeTranslations(t), [t])
  const filterOptions = useMemo(() => getFilterOptions(t), [t])

  const colors = useMemo(() => {
    const list = normalizeApiList<ColorStandard>(colorsRaw)
    return list.filter(c => {
      // Defense in depth: filter inactive colors defensively (V4)
      if (c.is_active === false || c.is_active === 0) return false
      if (filter !== 'all') {
        // Group rosca types under 'rosca' filter
        if (filter === 'rosca') {
          if (!c.machining_type.startsWith('rosca')) return false
        } else if (c.machining_type !== filter) {
          return false
        }
      }
      if (showVdwfOnly && !c.vdwf_compatible) return false
      return true
    })
  }, [colorsRaw, filter, showVdwfOnly])

  // Stats
  const stats = useMemo(() => {
    const all = normalizeApiList<ColorStandard>(colorsRaw)
    return {
      total: all.length,
      precision: all.filter(c => c.machining_type === 'acabado_preciso').length,
      standard: all.filter(c => c.machining_type === 'acabado_standard' || c.machining_type === 'desbaste').length,
      wireEdm: all.filter(c => c.machining_type === 'wire_edm').length,
      threads: all.filter(c => c.machining_type.startsWith('rosca')).length,
      vdwf: all.filter(c => c.vdwf_compatible).length,
    }
  }, [colorsRaw])

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex items-center gap-3">
        <Palette className="text-[#c8a96e]" size={28} />
        <h1 className="text-2xl font-bold text-gray-100">{t('visiColors.title')}</h1>
        <span className="px-2.5 py-0.5 rounded-full bg-[#c8a96e]/10 text-[#c8a96e] text-sm font-semibold">
          {stats.total} colores
        </span>
      </div>

      {/* Stats cards */}
      <div className="grid grid-cols-2 md:grid-cols-3 lg:grid-cols-6 gap-3">
        {[
          { label: t('visiColorStandards.precisoLabel'), value: stats.precision, color: 'text-orange-400' },
          { label: t('visiColorStandards.standardLabel'), value: stats.standard, color: 'text-green-400' },
          { label: t('visiColorStandards.wireEdmLabel'), value: stats.wireEdm, color: 'text-blue-400' },
          { label: t('visiColorStandards.roscasLabel'), value: stats.threads, color: 'text-yellow-400' },
          { label: t('visiColorStandards.vdwfCompatLabel'), value: stats.vdwf, color: 'text-purple-400' },
          { label: t('visiColorStandards.totalLabel'), value: stats.total, color: 'text-[#c8a96e]' },
        ].map(s => (
          <div key={s.label} className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-4 text-center">
            <div className={clsx('text-2xl font-bold', s.color)}>{s.value}</div>
            <div className="text-xs text-gray-600 dark:text-gray-300 mt-1">{s.label}</div>
          </div>
        ))}
      </div>

      {/* Filters */}
      <div className="flex flex-wrap items-center gap-2">
        {filterOptions.map(opt => (
          <button
            key={opt.value}
            onClick={() => setFilter(opt.value)}
            className={clsx(
              'px-3 py-1.5 rounded-lg text-xs font-medium transition-colors',
              filter === opt.value
                ? 'bg-[#c8a96e] text-gray-900'
                : 'bg-gray-800 text-gray-500 dark:text-gray-400 hover:bg-gray-700 hover:text-gray-200'
            )}
          >
            {opt.label}
          </button>
        ))}
        <div className="ml-auto">
          <button
            onClick={() => setShowVdwfOnly(!showVdwfOnly)}
            className={clsx(
              'flex items-center gap-1.5 px-3 py-1.5 rounded-lg text-xs font-medium transition-colors',
              showVdwfOnly
                ? 'bg-purple-900/60 text-purple-300'
                : 'bg-gray-800 text-gray-500 dark:text-gray-400 hover:bg-gray-700'
            )}
          >
            {showVdwfOnly ? <Eye size={12} /> : <EyeOff size={12} />}
            {t('visiColors.onlyVdwf')}
          </button>
        </div>
      </div>

      {/* Color table */}
      <Card title={t('visiColorStandards.colorsTableTitle', { count: colors.length })} icon={<Palette size={18} />}>
        {isLoading ? (
          <div className="flex items-center justify-center py-8">
            <svg className="animate-spin h-6 w-6 text-[#c8a96e]" viewBox="0 0 24 24">
              <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" fill="none" />
              <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8v4a4 4 0 00-4 4H4z" />
            </svg>
          </div>
        ) : colors.length === 0 ? (
          <p className="text-sm text-gray-600 dark:text-gray-300 text-center py-6">{t('visiColors.noColorsToShow')}</p>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="border-b border-gray-700/50">
                  <th className="text-left px-3 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('visiColorStandards.columnId')}</th>
                  <th className="text-left px-3 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('visiColorStandards.columnColor')}</th>
                  <th className="text-left px-3 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('visiColorStandards.columnRgb')}</th>
                  <th className="text-left px-3 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('visiColorStandards.columnTolerance')}</th>
                  <th className="text-left px-3 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('visiColorStandards.columnInner')}</th>
                  <th className="text-left px-3 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('visiColorStandards.columnOuter')}</th>
                  <th className="text-left px-3 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('visiColorStandards.columnSurfaceFinish')}</th>
                  <th className="text-left px-3 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('visiColorStandards.columnType')}</th>
                  <th className="text-left px-3 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('visiColorStandards.columnVdwf')}</th>
                  <th className="text-left px-3 py-2 text-gray-600 dark:text-gray-300 font-medium text-xs">{t('visiColorStandards.columnDescription')}</th>
                </tr>
              </thead>
              <tbody>
                {colors.map((c) => {
                  const badge = machiningBadge[c.machining_type] || machiningBadge.libre
                  const BadgeIcon = badge.icon
                  return (
                    <tr
                      key={c.color_id}
                      className="border-b border-gray-700/20 hover:bg-gray-700/20 transition-colors"
                    >
                      <td className="px-3 py-2 font-mono text-gray-500 dark:text-gray-400 text-xs">{c.color_id}</td>
                      <td className="px-3 py-2">
                        <div
                          className="w-8 h-8 rounded-md border border-gray-600 shadow-inner"
                          style={{ backgroundColor: `rgb(${c.r}, ${c.g}, ${c.b})` }}
                          title={`RGB(${c.r}, ${c.g}, ${c.b})`}
                        />
                      </td>
                      <td className="px-3 py-2 font-mono text-gray-300 text-xs">
                        {c.r}, {c.g}, {c.b}
                      </td>
                      <td className="px-3 py-2 font-mono text-gray-200 text-xs font-semibold">
                        {c.tolerance_type}
                      </td>
                      <td className="px-3 py-2 font-mono text-gray-500 dark:text-gray-400 text-xs">
                        {c.tolerance_inner || '-'}
                      </td>
                      <td className="px-3 py-2 font-mono text-gray-500 dark:text-gray-400 text-xs">
                        {c.tolerance_outer || '-'}
                      </td>
                      <td className="px-3 py-2 text-gray-500 dark:text-gray-400 text-xs">
                        {c.surface_finish || '-'}
                      </td>
                      <td className="px-3 py-2">
                        <span className={clsx(
                          'inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-xs font-medium',
                          badge.bg, badge.text
                        )}>
                          <BadgeIcon size={10} />
                          {badge.label}
                        </span>
                      </td>
                      <td className="px-3 py-2 text-center">
                        {c.vdwf_compatible ? (
                          <span className="inline-flex w-5 h-5 items-center justify-center rounded-full bg-green-900/60 text-green-400 text-xs font-bold">V</span>
                        ) : (
                          <span className="text-gray-600 text-xs">-</span>
                        )}
                      </td>
                      <td className="px-3 py-2 text-gray-500 dark:text-gray-400 text-xs max-w-[200px] truncate" title={c.description_es || ''}>
                        {c.description_es || '-'}
                      </td>
                    </tr>
                  )
                })}
              </tbody>
            </table>
          </div>
        )}
      </Card>

      {/* Legend */}
      <div className="bg-gray-800/30 rounded-xl border border-gray-700/30 p-4">
        <h3 className="text-sm font-semibold text-gray-300 mb-3">{t('visiColorStandards.legendTitle')}</h3>
        <div className="grid grid-cols-2 md:grid-cols-4 gap-3">
          {Object.entries(machiningBadge).filter(([key]) =>
            ['acabado_preciso', 'acabado_standard', 'desbaste', 'wire_edm', 'rosca', 'referencia', 'libre'].includes(key)
          ).map(([key, badge]) => {
            const BadgeIcon = badge.icon
            return (
              <div key={key} className="flex items-center gap-2">
                <span className={clsx(
                  'inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-xs font-medium',
                  badge.bg, badge.text
                )}>
                  <BadgeIcon size={10} />
                  {badge.label}
                </span>
                <span className="text-xs text-gray-600 dark:text-gray-300">{key}</span>
              </div>
            )
          })}
        </div>
        <p className="text-xs text-gray-600 mt-3">
          {t('visiColors.legendText')}
        </p>
      </div>
    </div>
  )
}
