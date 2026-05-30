/**
 * SupplierList — PaverBD
 * Listado de proveedores con filtros, dashboard KPIs y acceso a detalle.
 */
import { useState } from 'react'
import { useQuery } from '@tanstack/react-query'
import { useNavigate } from 'react-router-dom'
import { useTranslation } from 'react-i18next'
import { logger } from '../utils/logger'
import { suppliersApi } from '../services/api'
import {
  Building2, Search, Plus, Star, Shield, Filter,
  Users, Package, AlertTriangle, TrendingUp,
} from 'lucide-react'

const getSupplierTypes = (t: (key: string) => string) => [
  { value: '', label: t('supplierList.typesAll') },
  { value: 'manufacturer', label: t('supplierList.typesManufacturer') },
  { value: 'subcontractor', label: t('supplierList.typesSubcontractor') },
  { value: 'distributor', label: t('supplierList.typesDistributor') },
]

const typeBadge: Record<string, string> = {
  manufacturer: 'bg-blue-100 text-blue-700',
  subcontractor: 'bg-purple-100 text-purple-700',
  distributor: 'bg-amber-100 text-amber-700',
}

const countryFlags: Record<string, string> = {
  ES: '\u{1F1EA}\u{1F1F8}', DE: '\u{1F1E9}\u{1F1EA}', FR: '\u{1F1EB}\u{1F1F7}',
  IT: '\u{1F1EE}\u{1F1F9}', PT: '\u{1F1F5}\u{1F1F9}', US: '\u{1F1FA}\u{1F1F8}',
  GB: '\u{1F1EC}\u{1F1E7}', CN: '\u{1F1E8}\u{1F1F3}', JP: '\u{1F1EF}\u{1F1F5}',
  CH: '\u{1F1E8}\u{1F1ED}', AT: '\u{1F1E6}\u{1F1F9}',
}

function RatingStars({ score, t }: { score: number | null; t: (key: string) => string }) {
  if (!score) return <span className="text-gray-500 dark:text-gray-400 text-xs">{t('suppliers.unrated')}</span>
  const full = Math.floor(score)
  const half = score - full >= 0.5
  return (
    <span className="flex items-center gap-0.5" title={`${score.toFixed(1)}/5`}>
      {Array.from({ length: 5 }).map((_, i) => (
        <Star
          key={i}
          size={14}
          className={
            i < full ? 'text-yellow-500 fill-yellow-500' :
            i === full && half ? 'text-yellow-500 fill-yellow-200' :
            'text-gray-300'
          }
        />
      ))}
      <span className="ml-1 text-xs text-gray-600">{score.toFixed(1)}</span>
    </span>
  )
}

export default function SupplierList() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const [search, setSearch] = useState('')
  const [typeFilter, setTypeFilter] = useState('')
  const [homologatedFilter, setHomologatedFilter] = useState<string>('')
  const [activeFilter, setActiveFilter] = useState<string>('true')

  const params: Record<string, unknown> = {}
  if (search) params.search = search
  if (typeFilter) params.supplier_type = typeFilter
  if (homologatedFilter !== '') params.homologated = homologatedFilter === 'true'
  if (activeFilter !== '') params.active = activeFilter === 'true'

  const { data: rawSuppliers = [], isLoading } = useQuery({
    queryKey: ['suppliers', params],
    queryFn: () => suppliersApi.list(params),
  })

  // Defense in depth: filter deleted_at defensively
  const suppliers = (() => {
    const originalLength = rawSuppliers.length
    const filtered = rawSuppliers.filter((s: Record<string, unknown>) => !s.deleted_at)
    if (filtered.length < originalLength) {
      logger.warn(`[SECURITY] Backend devolvió ${originalLength - filtered.length} registros deleted en SupplierList`)
    }
    return filtered
  })()

  const { data: dashboard } = useQuery({
    queryKey: ['suppliers-dashboard'],
    queryFn: () => suppliersApi.dashboard(),
  })

  return (
    <div className="space-y-4">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div className="flex items-center gap-3">
          <Building2 className="text-blue-600" size={28} />
          <div>
            <h1 className="text-2xl font-bold text-gray-900">{t('suppliers.title')}</h1>
            <p className="text-sm text-gray-600 dark:text-gray-300">{t('suppliers.subtitle')}</p>
          </div>
        </div>
        <button
          onClick={() => navigate('/suppliers/new')}
          className="flex items-center gap-2 px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700 text-sm font-medium"
        >
          <Plus size={16} /> {t('common.new')}
        </button>
      </div>

      {/* KPI Cards */}
      {dashboard && (
        <div className="grid grid-cols-2 md:grid-cols-4 lg:grid-cols-6 gap-3">
          <div className="bg-white rounded-lg border p-3">
            <div className="flex items-center gap-2 text-gray-600 dark:text-gray-300 text-xs mb-1">
              <Users size={14} /> {t('suppliers.totalSuppliers')}
            </div>
            <div className="text-2xl font-bold text-gray-900">{dashboard.total_suppliers}</div>
          </div>
          <div className="bg-white rounded-lg border p-3">
            <div className="flex items-center gap-2 text-gray-600 dark:text-gray-300 text-xs mb-1">
              <Shield size={14} /> {t('suppliers.homologated')}
            </div>
            <div className="text-2xl font-bold text-green-600">{dashboard.homologated_count}</div>
          </div>
          <div className="bg-white rounded-lg border p-3">
            <div className="flex items-center gap-2 text-gray-600 dark:text-gray-300 text-xs mb-1">
              <Package size={14} /> {t('suppliers.services')}
            </div>
            <div className="text-2xl font-bold text-blue-600">{dashboard.services_count}</div>
          </div>
          <div className="bg-white rounded-lg border p-3">
            <div className="flex items-center gap-2 text-gray-600 dark:text-gray-300 text-xs mb-1">
              <TrendingUp size={14} /> {t('suppliers.avgRating')}
            </div>
            <div className="text-2xl font-bold text-yellow-600">
              {dashboard.avg_ratings?.avg_overall != null
                ? Number(dashboard.avg_ratings.avg_overall).toFixed(1)
                : '-'}
            </div>
          </div>
          <div className="bg-white rounded-lg border p-3">
            <div className="flex items-center gap-2 text-gray-600 dark:text-gray-300 text-xs mb-1">
              <AlertTriangle size={14} /> {t('suppliers.openIncidents')}
            </div>
            <div className="text-2xl font-bold text-red-600">{dashboard.incidents_open}</div>
          </div>
          <div className="bg-white rounded-lg border p-3">
            <div className="flex items-center gap-2 text-gray-600 dark:text-gray-300 text-xs mb-1">
              <Filter size={14} /> {t('suppliers.byType')}
            </div>
            <div className="text-xs space-y-0.5">
              {(dashboard.by_type || []).map((t: { supplier_type: string; cnt: number }) => (
                <div key={t.supplier_type} className="flex justify-between">
                  <span className="capitalize">{t.supplier_type}</span>
                  <span className="font-semibold">{t.cnt}</span>
                </div>
              ))}
            </div>
          </div>
        </div>
      )}

      {/* Filters */}
      <div className="bg-white rounded-lg border p-3 flex flex-wrap items-center gap-3">
        <div className="relative flex-1 min-w-[200px]">
          <Search size={16} className="absolute left-3 top-1/2 -translate-y-1/2 text-gray-500 dark:text-gray-400" />
          <input
            type="text"
            placeholder={t('suppliers.searchPlaceholder')}
            value={search}
            onChange={e => setSearch(e.target.value)}
            className="w-full pl-9 pr-3 py-2 border rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-blue-400"
          />
        </div>
        <select
          value={typeFilter}
          onChange={e => setTypeFilter(e.target.value)}
          className="border rounded-lg px-3 py-2 text-sm"
        >
          {getSupplierTypes(t).map(sup => (
            <option key={sup.value} value={sup.value}>{sup.label}</option>
          ))}
        </select>
        <select
          value={homologatedFilter}
          onChange={e => setHomologatedFilter(e.target.value)}
          className="border rounded-lg px-3 py-2 text-sm"
        >
          <option value="">{t('suppliers.homologatedAll')}</option>
          <option value="true">{t('suppliers.homologatedYes')}</option>
          <option value="false">{t('suppliers.homologatedNo')}</option>
        </select>
        <select
          value={activeFilter}
          onChange={e => setActiveFilter(e.target.value)}
          className="border rounded-lg px-3 py-2 text-sm"
        >
          <option value="true">{t('suppliers.active')}</option>
          <option value="false">{t('suppliers.inactive')}</option>
          <option value="">{t('suppliers.all')}</option>
        </select>
      </div>

      {/* Table */}
      <div className="bg-white rounded-lg border overflow-x-auto">
        {isLoading ? (
          <div className="p-8 text-center text-gray-500 dark:text-gray-400">{t('suppliers.loading')}</div>
        ) : suppliers.length === 0 ? (
          <div className="p-8 text-center text-gray-500 dark:text-gray-400">{t('suppliers.notFound')}</div>
        ) : (
          <table className="w-full text-sm">
            <thead className="bg-gray-50 text-gray-600 text-xs uppercase">
              <tr>
                <th className="px-4 py-3 text-left">{t('suppliers.code')}</th>
                <th className="px-4 py-3 text-left">{t('suppliers.name')}</th>
                <th className="px-4 py-3 text-left">{t('suppliers.type')}</th>
                <th className="px-4 py-3 text-center">{t('suppliers.country')}</th>
                <th className="px-4 py-3 text-center">{t('suppliers.rating')}</th>
                <th className="px-4 py-3 text-center">{t('suppliers.servicesCol')}</th>
                <th className="px-4 py-3 text-center">{t('suppliers.homologatedCol')}</th>
                <th className="px-4 py-3 text-left">{t('suppliers.contact')}</th>
              </tr>
            </thead>
            <tbody className="divide-y">
              {suppliers.map((s: Record<string, unknown>) => (
                <tr
                  key={s.id as string}
                  onClick={() => navigate(`/suppliers/${s.id}`)}
                  className="hover:bg-blue-50 cursor-pointer transition-colors"
                >
                  <td className="px-4 py-3 font-mono text-xs font-semibold text-blue-700">
                    {s.code as string}
                  </td>
                  <td className="px-4 py-3 font-medium text-gray-900">{s.name as string}</td>
                  <td className="px-4 py-3">
                    <span className={`px-2 py-0.5 rounded-full text-xs font-medium ${typeBadge[s.supplier_type as string] || 'bg-gray-100 text-gray-700'}`}>
                      {s.supplier_type as string}
                    </span>
                  </td>
                  <td className="px-4 py-3 text-center">
                    {s.country_code ? (
                      <span title={s.country_code as string}>
                        {countryFlags[s.country_code as string] || s.country_code as string}
                      </span>
                    ) : '-'}
                  </td>
                  <td className="px-4 py-3 text-center">
                    <RatingStars score={s.overall_score as number | null} t={t} />
                  </td>
                  <td className="px-4 py-3 text-center">
                    <span className="bg-gray-100 px-2 py-0.5 rounded-full text-xs">
                      {(s.services_count as number) || 0}
                    </span>
                  </td>
                  <td className="px-4 py-3 text-center">
                    {s.is_homologated ? (
                      <Shield size={16} className="text-green-600 inline" />
                    ) : (
                      <span className="text-gray-300">-</span>
                    )}
                  </td>
                  <td className="px-4 py-3 text-xs text-gray-600">
                    {s.contact_name as string || '-'}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </div>
    </div>
  )
}

