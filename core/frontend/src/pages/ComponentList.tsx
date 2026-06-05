import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { logger } from '../utils/logger'
import { useSearchParams, Link } from 'react-router-dom'
import { Search, ChevronDown, ChevronRight, ExternalLink } from 'lucide-react'
import { Badge, Input } from '../components/ui'
import { useComponents } from '../hooks/useApi'
import { useAuth } from '../contexts/AuthContext'
import type { ComponentDef } from '../services/types'
import PhaseTemplateEditor from '../components/PhaseTemplateEditor'
import DocumentPanel from '../components/DocumentPanel'
import EntityLink from '../components/ui/EntityLink'
import { MdctCodificationPanel } from '../components/ui/MdctCodificationPanel'

export default function ComponentList() {
  const { t } = useTranslation()
  const { user } = useAuth()

  const categoryOptions = [
    { value: '', label: t('componentList.all') },
    { value: 'punch', label: t('componentList.punch') },
    { value: 'die', label: t('componentList.dieMatrix') },
    { value: 'spring', label: t('componentList.spring') },
    { value: 'guide', label: t('componentList.guide') },
    { value: 'cutting_edge', label: t('componentList.cuttingEdge') },
    { value: 'ejector', label: t('componentList.ejector') },
    { value: 'stripper', label: t('componentList.stripper') },
    { value: 'other', label: t('componentList.other') },
  ]

  const [searchParams, setSearchParams] = useSearchParams()
  const category = searchParams.get('category') || ''
  const search = searchParams.get('q') || ''
  const [expandedId, setExpandedId] = useState<string | null>(null)

  const updateParam = (key: string, value: string | null) => {
    const next = new URLSearchParams(searchParams)
    if (value === null || value === '') {
      next.delete(key)
    } else {
      next.set(key, value)
    }
    setSearchParams(next, { replace: true })
  }

  const { data, isLoading } = useComponents({ category: category || undefined, search: search || undefined })
  // Defense in depth: filter deleted_at + company_id defensively (V4 + V1)
  const items = (() => {
    const list = (data as (ComponentDef & Record<string, unknown>)[]) || []
    const originalLength = list.length
    const currentCompanyId = user?.company_id
    const filtered = list.filter(c => !c.deleted_at && (!c.company_id || c.company_id === currentCompanyId))
    if (filtered.length < originalLength) {
      logger.warn(`[SECURITY] Backend devolvió ${originalLength - filtered.length} registros deleted en ComponentList`)
    }
    return filtered as ComponentDef[]
  })()

  return (
    <div className="space-y-4">
      <h1 className="text-2xl font-bold text-gray-800">{t('componentList.title')}</h1>

      <div className="flex flex-col sm:flex-row gap-3">
        <div className="relative flex-1">
          <Search size={16} className="absolute left-3 top-1/2 -translate-y-1/2 text-gray-500 dark:text-gray-400" />
          <input
            className="w-full pl-9 pr-3 py-2 text-sm border border-gray-300 rounded-lg focus:outline-none focus:ring-2 focus:ring-paver-blue/30"
            placeholder={t('componentList.searchPlaceholder')}
            value={search}
            onChange={e => updateParam('q', e.target.value)}
          />
        </div>
        <Input variant="select" options={categoryOptions} value={category}
          onChange={e => updateParam('category', e.target.value)} className="w-full sm:w-44" />
      </div>

      <div className="bg-white rounded-xl shadow-sm border border-gray-100 overflow-hidden">
        {isLoading ? (
          <div className="animate-pulse h-40 bg-gray-50" />
        ) : items.length === 0 ? (
          <p className="text-sm text-gray-500 dark:text-gray-400 py-8 text-center">{t('componentList.empty')}</p>
        ) : (
          <table className="w-full text-sm">
            <thead>
              <tr className="text-left text-gray-600 dark:text-gray-300 border-b bg-gray-50/50">
                <th className="py-2 px-3 w-6"></th>
                <th className="py-2 px-3">{t('componentList.smartCode')}</th>
                <th className="py-2 px-3">{t('componentList.category')}</th>
                <th className="py-2 px-3">{t('componentList.material')}</th>
                <th className="py-2 px-3">{t('componentList.die')}</th>
                <th className="py-2 px-3">{t('componentList.stock')}</th>
                <th className="py-2 px-3">{t('componentList.cost')}</th>
              </tr>
            </thead>
            <tbody>
              {items.map(c => (<>
                <tr
                  key={c.id}
                  className="border-b border-gray-50 hover:bg-gray-50/50 transition-colors cursor-pointer"
                  onClick={() => setExpandedId(expandedId === c.id ? null : c.id)}
                >
                  <td className="py-2 px-3 text-gray-500 dark:text-gray-400">
                    {expandedId === c.id ? <ChevronDown size={14} /> : <ChevronRight size={14} />}
                  </td>
                  <td className="py-2 px-3 font-mono font-semibold">
                    <Link
                      to={`/components/${c.id}`}
                      onClick={(e) => e.stopPropagation()}
                      className="text-blue-600 hover:text-blue-800 hover:underline flex items-center gap-1"
                    >
                      {c.position_code}-{c.revisión_code}
                      <ExternalLink size={11} className="inline opacity-50" />
                    </Link>
                    {(c as any).paver_internal_code && (
                      <div className="text-[10px] font-mono text-paver-blue mt-0.5">
                        {(c as any).paver_internal_code}
                      </div>
                    )}
                    <div className="mt-0.5">
                      <MdctCodificationPanel positionCode={c.position_code} compact />
                    </div>
                  </td>
                  <td className="py-2 px-3">
                    <Badge value={(c as any).mdct_component_type_name_es || c.component_category} />
                  </td>
                  <td className="py-2 px-3">{c.material_name}</td>
                  <td className="py-2 px-3 font-mono"><EntityLink type="die" id={c.die_id} label={c.die_number || ''} /></td>
                  <td className="py-2 px-3">
                    <span className={(c.instances_count || 0) >= c.min_stock_level ? 'text-paver-green font-medium' : 'text-paver-red font-bold'}>
                      {c.instances_count} / {c.min_stock_level}
                    </span>
                  </td>
                  <td className="py-2 px-3">{Number(c.unit_cost_eur).toFixed(2)} {t('common.eur')}</td>
                </tr>
                {expandedId === c.id && (
                  <tr key={`${c.id}-exp`} className="bg-gray-50/30">
                    <td colSpan={7} className="px-6 py-4">
                      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
                        <PhaseTemplateEditor componentId={c.id} />
                        <DocumentPanel entityType="component_def" entityId={c.id} />
                      </div>
                    </td>
                  </tr>
                )}
              </>))}
            </tbody>
          </table>
        )}
      </div>
    </div>
  )
}


