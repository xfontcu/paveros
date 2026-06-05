/**
 * Isa95EquipmentTree — PaverBD
 * Jerarquía ISA-95 de Equipamiento: árbol expandible/colapsable.
 */
import { useState, useCallback, useEffect } from 'react'
import { useTranslation } from 'react-i18next'
import {
  Network,
  Building2,
  MapPin,
  LayoutGrid,
  Cpu,
  Cog,
  ChevronRight,
  ChevronDown,
  ChevronsDownUp,
  ChevronsUpDown,
  RefreshCw,
} from 'lucide-react'
import api, { getErrorMessage } from '../services/api'

 
type R = Record<string, any>

type Level = 'enterprise' | 'site' | 'area' | 'work_center' | 'work_unit'

const LEVEL_ICON: Record<Level, React.ReactNode> = {
  enterprise: <Building2 className="w-4 h-4 text-blue-400 flex-shrink-0" />,
  site: <MapPin className="w-4 h-4 text-green-400 flex-shrink-0" />,
  area: <LayoutGrid className="w-4 h-4 text-amber-400 flex-shrink-0" />,
  work_center: <Cpu className="w-4 h-4 text-purple-400 flex-shrink-0" />,
  work_unit: <Cog className="w-4 h-4 text-slate-400 flex-shrink-0" />,
}

const LEVEL_LABEL: Record<Level, string> = {
  enterprise: 'Enterprise',
  site: 'Site',
  area: 'Area',
  work_center: 'Work Center',
  work_unit: 'Work Unit',
}

const LEVEL_COLOR: Record<Level, string> = {
  enterprise: 'text-blue-300',
  site: 'text-green-300',
  area: 'text-amber-300',
  work_center: 'text-purple-300',
  work_unit: 'text-slate-300',
}

interface EquipmentNode extends R {
  id: number
  parent_id: number | null
  level: Level
  name: string
  description: string | null
  isa95_code: string | null
  is_active: boolean
  children?: EquipmentNode[]
}

function buildTree(flat: EquipmentNode[]): EquipmentNode[] {
  const byId: Record<number, EquipmentNode> = {}
  flat.forEach(n => { byId[n.id] = { ...n, children: [] } })
  const roots: EquipmentNode[] = []
  flat.forEach(n => {
    if (n.parent_id == null) {
      roots.push(byId[n.id])
    } else if (byId[n.parent_id]) {
      byId[n.parent_id].children!.push(byId[n.id])
    }
  })
  return roots
}

function collectIds(nodes: EquipmentNode[]): Set<number> {
  const ids = new Set<number>()
  function walk(list: EquipmentNode[]) {
    list.forEach(n => {
      ids.add(n.id)
      if (n.children?.length) walk(n.children)
    })
  }
  walk(nodes)
  return ids
}

interface TreeNodeProps {
  node: EquipmentNode
  expanded: Set<number>
  onToggle: (id: number) => void
  depth: number
}

function TreeNode({ node, expanded, onToggle, depth }: TreeNodeProps) {
  const { t } = useTranslation()
  const hasChildren = (node.children?.length ?? 0) > 0
  const isExpanded = expanded.has(node.id)

  return (
    <div>
      <div
        className={`flex items-start gap-2 py-2 px-3 rounded-lg hover:bg-slate-700/40 transition-colors group ${!node.is_active ? 'opacity-50' : ''}`}
        style={{ paddingLeft: `${12 + depth * 24}px` }}
      >
        {/* Toggle button */}
        <button
          onClick={() => hasChildren && onToggle(node.id)}
          className={`flex-shrink-0 w-5 h-5 flex items-center justify-center rounded transition-colors ${hasChildren ? 'hover:bg-slate-600 cursor-pointer' : 'cursor-default opacity-0'}`}
        >
          {hasChildren && (isExpanded
            ? <ChevronDown className="w-3.5 h-3.5 text-slate-400" />
            : <ChevronRight className="w-3.5 h-3.5 text-slate-400" />
          )}
        </button>

        {/* Level icon */}
        {LEVEL_ICON[node.level] ?? <Cog className="w-4 h-4 text-slate-400 flex-shrink-0" />}

        {/* Node info */}
        <div className="flex-1 min-w-0">
          <div className="flex items-center gap-2 flex-wrap">
            <span className="font-medium text-slate-100 text-sm">{node.name}</span>
            {node.isa95_code && (
              <span className="text-xs font-mono bg-slate-700 text-slate-300 px-1.5 py-0.5 rounded">
                {node.isa95_code}
              </span>
            )}
            <span className={`text-xs ${LEVEL_COLOR[node.level] ?? 'text-slate-400'}`}>
              {LEVEL_LABEL[node.level] ?? node.level}
            </span>
            {!node.is_active && (
              <span className="text-xs bg-red-900/40 text-red-300 px-1.5 py-0.5 rounded">{t('isa95EquipmentTree.inactive')}</span>
            )}
          </div>
          {node.description && (
            <p className="text-xs text-slate-400 mt-0.5 line-clamp-1">{node.description}</p>
          )}
        </div>
      </div>

      {/* Children */}
      {hasChildren && isExpanded && (
        <div>
          {node.children!.map(child => (
            <TreeNode
              key={child.id}
              node={child}
              expanded={expanded}
              onToggle={onToggle}
              depth={depth + 1}
            />
          ))}
        </div>
      )}
    </div>
  )
}

export default function Isa95EquipmentTree() {
  const { t } = useTranslation()
  const [nodes, setNodes] = useState<EquipmentNode[]>([])
  const [tree, setTree] = useState<EquipmentNode[]>([])
  const [expanded, setExpanded] = useState<Set<number>>(new Set())
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')
  const [allIds, setAllIds] = useState<Set<number>>(new Set())

  const load = useCallback(async () => {
    try {
      setLoading(true)
      setError('')
      const res = await api.get('/api/v2/isa95/equipment-hierarchy')
      const data: EquipmentNode[] = Array.isArray(res.data)
        ? res.data
        : (res.data?.items ?? res.data?.data ?? [])
      setNodes(data)
      const built = buildTree(data)
      setTree(built)
      const ids = collectIds(built)
      setAllIds(ids)
      // Por defecto: expandir el primer nivel (raíces)
      const rootIds = new Set(built.map(n => n.id))
      setExpanded(rootIds)
    } catch (e) {
      setError(getErrorMessage(e))
    } finally {
      setLoading(false)
    }
  }, [])

  useEffect(() => { load() }, [load])

  const toggle = useCallback((id: number) => {
    setExpanded(prev => {
      const next = new Set(prev)
      if (next.has(id)) next.delete(id)
      else next.add(id)
      return next
    })
  }, [])

  const expandAll = () => setExpanded(new Set(allIds))
  const collapseAll = () => setExpanded(new Set())

  const levelCounts: Partial<Record<Level, number>> = {}
  nodes.forEach(n => {
    levelCounts[n.level] = (levelCounts[n.level] ?? 0) + 1
  })

  return (
    <div className="space-y-6 p-1">
      {/* Header */}
      <div className="flex items-center justify-between flex-wrap gap-3">
        <div className="flex items-center gap-3">
          <Network className="text-[#c8a96e]" size={28} />
          <div>
            <h1 className="text-2xl font-bold text-gray-100">
              {t('isa95.title', 'Jerarquia ISA-95 de Equipamiento')}
            </h1>
            <p className="text-sm text-slate-400 mt-0.5">
              {t('isa95.subtitle', 'Estructura jerárquica de equipos según norma ISA-95')}
            </p>
          </div>
        </div>

        <div className="flex items-center gap-2">
          <button
            onClick={expandAll}
            className="flex items-center gap-1.5 px-3 py-1.5 text-sm bg-slate-700 hover:bg-slate-600 text-slate-200 rounded-lg transition-colors"
          >
            <ChevronsUpDown size={14} />
            {t('isa95.expandAll', 'Expandir todo')}
          </button>
          <button
            onClick={collapseAll}
            className="flex items-center gap-1.5 px-3 py-1.5 text-sm bg-slate-700 hover:bg-slate-600 text-slate-200 rounded-lg transition-colors"
          >
            <ChevronsDownUp size={14} />
            {t('isa95.collapseAll', 'Colapsar todo')}
          </button>
          <button
            onClick={load}
            disabled={loading}
            className="flex items-center gap-1.5 px-3 py-1.5 text-sm bg-slate-700 hover:bg-slate-600 text-slate-200 rounded-lg transition-colors disabled:opacity-50"
          >
            <RefreshCw size={14} className={loading ? 'animate-spin' : ''} />
            {t('common.refresh', 'Actualizar')}
          </button>
        </div>
      </div>

      {/* Stats */}
      {nodes.length > 0 && (
        <div className="flex flex-wrap gap-3">
          {(Object.entries(levelCounts) as [Level, number][]).map(([level, count]) => (
            <div key={level} className="flex items-center gap-1.5 bg-slate-800/60 rounded-lg px-3 py-1.5">
              {LEVEL_ICON[level]}
              <span className="text-xs text-slate-300">{LEVEL_LABEL[level]}</span>
              <span className="text-xs font-bold text-white">{count}</span>
            </div>
          ))}
          <div className="flex items-center gap-1.5 bg-slate-800/60 rounded-lg px-3 py-1.5">
            <Network className="w-4 h-4 text-[#c8a96e]" />
            <span className="text-xs text-slate-300">{t('isa95EquipmentTree.totalLabel')}</span>
            <span className="text-xs font-bold text-white">{nodes.length}</span>
          </div>
        </div>
      )}

      {/* Error */}
      {error && (
        <div className="bg-red-500/20 border border-red-500/30 text-red-300 p-4 rounded-lg text-sm">
          {error}
        </div>
      )}

      {/* Tree */}
      <div className="bg-slate-800/50 rounded-xl border border-slate-700/50 overflow-hidden">
        {loading ? (
          <div className="flex items-center justify-center py-16">
            <RefreshCw className="animate-spin text-[#c8a96e]" size={28} />
          </div>
        ) : tree.length === 0 && !error ? (
          <div className="text-center py-16 text-slate-400">
            <Network size={40} className="mx-auto mb-3 opacity-40" />
            <p>{t('isa95.noData', 'No se encontraron nodos de equipamiento')}</p>
          </div>
        ) : (
          <div className="p-3">
            {tree.map(node => (
              <TreeNode
                key={node.id}
                node={node}
                expanded={expanded}
                onToggle={toggle}
                depth={0}
              />
            ))}
          </div>
        )}
      </div>

      {/* Legend */}
      {!loading && nodes.length > 0 && (
        <div className="bg-slate-800/30 rounded-lg p-4 border border-slate-700/30">
          <p className="text-xs text-slate-400 font-medium mb-2">{t('isa95.legend', 'Leyenda de niveles ISA-95')}</p>
          <div className="flex flex-wrap gap-4">
            {(Object.entries(LEVEL_ICON) as [Level, React.ReactNode][]).map(([level, icon]) => (
              <div key={level} className="flex items-center gap-1.5">
                {icon}
                <span className="text-xs text-slate-300">{LEVEL_LABEL[level]}</span>
              </div>
            ))}
          </div>
        </div>
      )}
    </div>
  )
}
