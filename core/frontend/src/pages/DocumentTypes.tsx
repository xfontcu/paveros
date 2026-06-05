/**
 * DocumentTypes - PaverBD Migration 111
 * Admin page for document type definitions.
 * Table of all 50 types, edit cascade rules, toggle active/inactive.
 */
import { useState, useEffect, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import { normalizeApiList } from '../utils/normalizeApiList'
import {
  Settings2, Search, Loader2, ChevronDown, ChevronUp,
  Shield, Lock, FileDown,
  ArrowRight, ToggleLeft, ToggleRight
} from 'lucide-react'
import { getErrorMessage, documentChainApi } from '../services/api'

interface DocTypeDef {
  id: number
  document_type: string
  display_name: string
  description: string | null
  category: string
  auto_generate_from: string | null
  cascade_level: number
  header_fields: string[] | string | null
  body_template: Record<string, unknown> | string | null
  requires_approval: boolean
  is_gate: boolean
  generates_word: boolean
  is_active: boolean
  created_at: string
}

const categoryConfig: Record<string, { label: string; color: string; bg: string }> = {
  mecanizado:     { label: 'Mecanizado', color: 'text-blue-400', bg: 'bg-blue-900/30' },
  mantenimiento:  { label: 'Mantenimiento', color: 'text-orange-400', bg: 'bg-orange-900/30' },
  Ingeniería:     { label: 'Ingeniería', color: 'text-purple-400', bg: 'bg-purple-900/30' },
  Producción:     { label: 'Producción', color: 'text-green-400', bg: 'bg-green-900/30' },
  calidad:        { label: 'Calidad', color: 'text-red-400', bg: 'bg-red-900/30' },
  comercial:      { label: 'Comercial', color: 'text-yellow-400', bg: 'bg-yellow-900/30' },
}

export default function DocumentTypes() {
  const { t } = useTranslation()
  const [types, setTypes] = useState<DocTypeDef[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [searchTerm, setSearchTerm] = useState('')
  const [filterCategory, setFilterCategory] = useState<string>('')
  const [expandedId, setExpandedId] = useState<number | null>(null)
  const [saving, setSaving] = useState(false)

  const loadTypes = useCallback(async () => {
    setLoading(true)
    setError(null)
    try {
      const data = await documentChainApi.types()
      setTypes(data)
    } catch (err) {
      setError(getErrorMessage(err))
    } finally {
      setLoading(false)
    }
  }, [])

  useEffect(() => {
    loadTypes()
  }, [loadTypes])

  const toggleActive = async (typeId: number, currentActive: boolean) => {
    setSaving(true)
    try {
      await documentChainApi.updateType(typeId, { is_active: !currentActive })
      setTypes(prev => prev.map(t => t.id === typeId ? { ...t, is_active: !currentActive } : t))
    } catch (err) {
      setError(getErrorMessage(err))
    } finally {
      setSaving(false)
    }
  }

  const toggleFlag = async (typeId: number, flag: 'requires_approval' | 'is_gate' | 'generates_word', currentVal: boolean) => {
    setSaving(true)
    try {
      await documentChainApi.updateType(typeId, { [flag]: !currentVal })
      setTypes(prev => prev.map(t => t.id === typeId ? { ...t, [flag]: !currentVal } : t))
    } catch (err) {
      setError(getErrorMessage(err))
    } finally {
      setSaving(false)
    }
  }

  // Filter
  const filtered = types.filter(t => {
    if (filterCategory && t.category !== filterCategory) return false
    if (searchTerm) {
      const q = searchTerm.toLowerCase()
      return t.document_type.toLowerCase().includes(q) ||
             t.display_name.toLowerCase().includes(q) ||
             (t.description || '').toLowerCase().includes(q)
    }
    return true
  })

  // Group by category
  const categories = Array.from(new Set(filtered.map(t => t.category)))

  // Stats
  const activeCount = types.filter(t => t.is_active).length
  const gateCount = types.filter(t => t.is_gate).length
  const rootCount = types.filter(t => !t.auto_generate_from).length

  return (
    <div className="min-h-screen bg-gray-950 text-gray-100 p-6">
      {/* Header */}
      <div className="flex items-center justify-between mb-6">
        <div className="flex items-center gap-3">
          <Settings2 className="w-7 h-7 text-blue-400" />
          <div>
            <h1 className="text-2xl font-bold">{t('documentTypes.title')}</h1>
            <p className="text-sm text-gray-500 dark:text-gray-400">{t('documentTypes.subtitle')}</p>
          </div>
        </div>
      </div>

      {/* Stats */}
      <div className="grid grid-cols-2 md:grid-cols-4 gap-3 mb-6">
        <div className="bg-gray-900 border border-gray-800 rounded-xl p-3 text-center">
          <p className="text-2xl font-bold text-blue-400">{types.length}</p>
          <p className="text-xs text-gray-600 dark:text-gray-300">{t('documentTypes.totalTypes')}</p>
        </div>
        <div className="bg-gray-900 border border-gray-800 rounded-xl p-3 text-center">
          <p className="text-2xl font-bold text-green-400">{activeCount}</p>
          <p className="text-xs text-gray-600 dark:text-gray-300">{t('documentTypes.activeCount')}</p>
        </div>
        <div className="bg-gray-900 border border-gray-800 rounded-xl p-3 text-center">
          <p className="text-2xl font-bold text-orange-400">{gateCount}</p>
          <p className="text-xs text-gray-600 dark:text-gray-300">{t('documentTypes.gatesCount')}</p>
        </div>
        <div className="bg-gray-900 border border-gray-800 rounded-xl p-3 text-center">
          <p className="text-2xl font-bold text-purple-400">{rootCount}</p>
          <p className="text-xs text-gray-600 dark:text-gray-300">{t('documentTypes.rootCount')}</p>
        </div>
      </div>

      {/* Filters */}
      <div className="flex items-center gap-3 mb-6 flex-wrap">
        <div className="relative">
          <Search className="absolute left-3 top-1/2 -translate-y-1/2 w-4 h-4 text-gray-600 dark:text-gray-300" />
          <input
            type="text"
            placeholder={t('documentTypes.searchPlaceholder')}
            value={searchTerm}
            onChange={e => setSearchTerm(e.target.value)}
            className="pl-10 pr-4 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-blue-500 w-64"
          />
        </div>
        <select
          value={filterCategory}
          onChange={e => setFilterCategory(e.target.value)}
          className="px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-gray-200"
        >
          <option value="">{t('documentTypes.allCategories')}</option>
          {Object.entries(categoryConfig).map(([key, cfg]) => (
            <option key={key} value={key}>{cfg.label}</option>
          ))}
        </select>
        <span className="text-xs text-gray-600 dark:text-gray-300">{filtered.length} {t('documentTypes.results')}</span>
      </div>

      {error && (
        <div className="mb-4 px-4 py-3 bg-red-900/30 border border-red-800 rounded-xl text-red-300 text-sm">{error}</div>
      )}

      {loading ? (
        <div className="flex items-center justify-center py-20">
          <Loader2 className="w-8 h-8 animate-spin text-blue-400" />
        </div>
      ) : (
        <div className="space-y-6">
          {categories.map(cat => {
            const catConfig = categoryConfig[cat] || { label: cat, color: 'text-gray-400', bg: 'bg-gray-900/30' }
            const catTypes = filtered.filter(t => t.category === cat)

            return (
              <div key={cat}>
                <h3 className={`text-sm font-semibold ${catConfig.color} mb-2 flex items-center gap-2`}>
                  <span className={`w-2 h-2 rounded-full ${catConfig.bg.replace('/30', '')}`} />
                  {catConfig.label} ({catTypes.length})
                </h3>

                <div className="bg-gray-900 border border-gray-800 rounded-xl overflow-hidden">
                  <table className="w-full">
                    <thead>
                      <tr className="text-xs text-gray-600 dark:text-gray-300 border-b border-gray-800">
                        <th className="text-left px-4 py-2">{t('common.type')}</th>
                        <th className="text-left px-4 py-2">{t('common.name')}</th>
                        <th className="text-left px-4 py-2">{t('documentTypes.autoFrom')}</th>
                        <th className="text-center px-2 py-2">{t('documentTypes.level')}</th>
                        <th className="text-center px-2 py-2" title={t('documentTypes.requiresApproval')}>{t('documentTypes.approvalShort')}</th>
                        <th className="text-center px-2 py-2" title={t('documentTypes.isGate')}>{t('documentTypes.gateShort')}</th>
                        <th className="text-center px-2 py-2" title={t('documentTypes.generatesWord')}>Word</th>
                        <th className="text-center px-2 py-2">{t('common.active')}</th>
                      </tr>
                    </thead>
                    <tbody>
                      {catTypes.map(dt => {
                        const isExpanded = expandedId === dt.id
                        return (
                          <tr
                            key={dt.id}
                            className={`border-b border-gray-800/50 cursor-pointer transition-colors
                              ${!dt.is_active ? 'opacity-50' : ''}
                              ${isExpanded ? 'bg-gray-800/30' : 'hover:bg-gray-800/20'}`}
                          >
                            <td className="px-4 py-2">
                              <button
                                onClick={() => setExpandedId(isExpanded ? null : dt.id)}
                                className="text-xs font-mono text-blue-400 hover:underline flex items-center gap-1"
                              >
                                {dt.document_type}
                                {isExpanded ? <ChevronUp size={10} /> : <ChevronDown size={10} />}
                              </button>
                              {isExpanded && dt.description && (
                                <p className="text-[10px] text-gray-600 dark:text-gray-300 mt-1">{dt.description}</p>
                              )}
                              {isExpanded && dt.header_fields && (
                                <div className="mt-1 flex flex-wrap gap-1">
                                  {normalizeApiList<string>(dt.header_fields).map((f: string) => (
                                    <span key={f} className="text-[9px] bg-gray-700 rounded px-1 py-0.5 text-gray-500 dark:text-gray-400">{f}</span>
                                  ))}
                                </div>
                              )}
                            </td>
                            <td className="px-4 py-2 text-sm text-gray-200">{dt.display_name}</td>
                            <td className="px-4 py-2">
                              {dt.auto_generate_from ? (
                                <span className="text-xs text-gray-500 dark:text-gray-400 flex items-center gap-1">
                                  <ArrowRight size={10} className="text-green-500" />
                                  {dt.auto_generate_from}
                                </span>
                              ) : (
                                <span className="text-xs text-gray-600">{t('documentTypes.root')}</span>
                              )}
                            </td>
                            <td className="text-center px-2 py-2 text-xs text-gray-500 dark:text-gray-400">{dt.cascade_level}</td>
                            <td className="text-center px-2 py-2">
                              <button
                                onClick={(e) => { e.stopPropagation(); toggleFlag(dt.id, 'requires_approval', dt.requires_approval) }}
                                disabled={saving}
                                className="p-0.5"
                              >
                                {dt.requires_approval
                                  ? <Shield size={14} className="text-orange-400" />
                                  : <span className="text-gray-700">-</span>}
                              </button>
                            </td>
                            <td className="text-center px-2 py-2">
                              <button
                                onClick={(e) => { e.stopPropagation(); toggleFlag(dt.id, 'is_gate', dt.is_gate) }}
                                disabled={saving}
                                className="p-0.5"
                              >
                                {dt.is_gate
                                  ? <Lock size={14} className="text-red-400" />
                                  : <span className="text-gray-700">-</span>}
                              </button>
                            </td>
                            <td className="text-center px-2 py-2">
                              <button
                                onClick={(e) => { e.stopPropagation(); toggleFlag(dt.id, 'generates_word', dt.generates_word) }}
                                disabled={saving}
                                className="p-0.5"
                              >
                                {dt.generates_word
                                  ? <FileDown size={14} className="text-blue-400" />
                                  : <span className="text-gray-700">-</span>}
                              </button>
                            </td>
                            <td className="text-center px-2 py-2">
                              <button
                                onClick={(e) => { e.stopPropagation(); toggleActive(dt.id, dt.is_active) }}
                                disabled={saving}
                                className="p-0.5"
                              >
                                {dt.is_active
                                  ? <ToggleRight size={18} className="text-green-400" />
                                  : <ToggleLeft size={18} className="text-gray-600" />}
                              </button>
                            </td>
                          </tr>
                        )
                      })}
                    </tbody>
                  </table>
                </div>
              </div>
            )
          })}
        </div>
      )}
    </div>
  )
}
