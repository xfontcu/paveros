/**
 * DocumentTraceability - PaverBD Migration 103 + 111
 * Shows the full document chain tree for any document/WO/OF.
 * Tree visualization with connecting lines, expandable nodes, detail panel.
 * Migration 111: Cascade generation, progress bar, status colors, Word generation.
 */
import { useState, useEffect, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import { useSearchParams } from 'react-router-dom'
import {
  FileText, ChevronRight, ChevronDown, Search, Loader2,
  ArrowUpRight, GitBranch, Eye, Play, CheckCircle2,
  RefreshCw, Lock
} from 'lucide-react'
import { getErrorMessage } from '../services/api'
import { documentChainApi } from '../services/api'

interface ChainNode {
  id: string
  document_code: string
  document_type: string
  title: string
  status: string
  parent_id: string | null
  chain_root_id: string
  chain_level: number
  chain_position: number
  wo_id?: string | null
  of_id?: string | null
  die_id?: string | null
  product_id?: string | null
  customer_id?: string | null
  header_snapshot?: Record<string, unknown> | null
  body_data?: Record<string, unknown> | null
  revisión?: number
  created_at?: string
  [key: string]: unknown
}

interface CascadeProgress {
  chain_root_id: string
  root_code: string
  root_type: string
  root_title: string
  total_documents: number
  completed_documents: number
  active_documents: number
  draft_documents: number
  pending_gates: number
  progress_pct: number
  cascade_started_at: string
  last_activity_at: string
  wo_id?: string
  of_id?: string
}

const statusColors: Record<string, { bg: string; text: string; label: string; ring: string }> = {
  borrador: { bg: 'bg-gray-600', text: 'text-gray-200', label: 'Borrador', ring: 'ring-gray-500' },
  activo:   { bg: 'bg-blue-700', text: 'text-blue-200', label: 'Activo', ring: 'ring-blue-500' },
  aprobado: { bg: 'bg-green-700', text: 'text-green-200', label: 'Aprobado', ring: 'ring-green-500' },
  cerrado:  { bg: 'bg-purple-700', text: 'text-purple-200', label: 'Cerrado', ring: 'ring-purple-500' },
  anulado:  { bg: 'bg-red-800', text: 'text-red-200', label: 'Anulado', ring: 'ring-red-500' },
}

const typeIcons: Record<string, string> = {
  ot_mecanizado: 'OT', hoja_ruta: 'HR', programa_cnc: 'CNC', pedido_material: 'PM',
  albaran_recepción: 'AR', certificado_material: 'CM', of_Producción: 'OF',
  pauta_control: 'PC', control_dimensional: 'CD', certificado_lote: 'CL',
  no_conformidad: 'NC', informe_8d: '8D', oferta_comercial: 'OC', orden_compra: 'OC',
  plano_2d: '2D', programa_cam: 'CAM', amfe: 'AMFE', dossier_troquel: 'DT',
  pedido_subcontratacion: 'SUB', albaran_salida: 'AS', albaran_entrada: 'AE',
  certificado_tt: 'CTT', certificado_dimensional: 'CDI', parte_trabajo: 'PTR',
  informe_costes_ot: 'ICO', ot_mantenimiento: 'OTM', checklist_mantenimiento: 'CHK',
  instruccion_afilado: 'IAF', control_inicio_serie: 'CIS', registro_Producción: 'RP',
  control_dimensional_serie: 'CDS', parte_turno: 'PT', control_final_lote: 'CFL',
  certificado_calibración: 'CAL', informe_oee: 'OEE', informe_costes_Producción: 'ICP',
  estudio_factibilidad: 'EF', estudio_banda: 'EB', bom_troquel: 'BOM',
  plan_control: 'PLC', presupuesto_troquel: 'PRE', proyecto_troquel: 'PT',
  pedido_cliente: 'PED', albaran_entrega: 'ALE', factura: 'FAC',
  informe_rentabilidad: 'REN', reclamacion_cliente: 'RCL', ppap_dossier: 'PPAP',
  orden_compra_mp: 'OMP',
}

function TreeNode({
  node, children, onSelect, selectedId, depth = 0, onGenerateChildren, t
}: {
  node: ChainNode
  children: ChainNode[]
  onSelect: (n: ChainNode) => void
  selectedId: string | null
  depth?: number
  onGenerateChildren: (docId: string) => void
  t: (key: string) => string
}) {
  const [expanded, setExpanded] = useState(depth < 2)
  const directChildren = children.filter(c => c.parent_id === node.id)
  const hasChildren = directChildren.length > 0
  const sc = statusColors[node.status] || statusColors.borrador
  const typeIcon = typeIcons[node.document_type] || node.document_type.slice(0, 3).toUpperCase()
  const isSelected = selectedId === node.id

  return (
    <div className="ml-4">
      <div
        className={`flex items-center gap-2 py-1.5 px-2 rounded-lg cursor-pointer transition-colors group
          ${isSelected ? 'bg-blue-900/40 ring-1 ring-blue-500' : 'hover:bg-gray-800/60'}`}
        onClick={() => onSelect(node)}
      >
        <button
          onClick={(e) => { e.stopPropagation(); setExpanded(!expanded) }}
          className="w-5 h-5 flex items-center justify-center text-gray-500 dark:text-gray-400"
        >
          {hasChildren ? (expanded ? <ChevronDown size={14} /> : <ChevronRight size={14} />) : <span className="w-3.5" />}
        </button>

        <span className={`flex items-center justify-center w-9 h-6 rounded text-[10px] font-bold flex-shrink-0
          ${node.status === 'aprobado' ? 'bg-green-800 text-green-200' :
            node.status === 'cerrado' ? 'bg-purple-800 text-purple-200' :
            node.status === 'activo' ? 'bg-blue-800 text-blue-200' :
            'bg-gray-700 text-gray-300'}`}>
          {typeIcon}
        </span>

        <div className="flex-1 min-w-0">
          <span className="text-xs font-mono text-blue-400 mr-2">{node.document_code}</span>
          <span className="text-sm text-gray-200 truncate">{node.title}</span>
        </div>

        <span className={`px-2 py-0.5 rounded-full text-[10px] font-semibold ${sc.bg} ${sc.text}`}>
          {sc.label}
        </span>

        {/* Generate children button */}
        {!hasChildren && node.status !== 'cerrado' && node.status !== 'anulado' && (
          <button
            onClick={(e) => { e.stopPropagation(); onGenerateChildren(node.id) }}
            className="opacity-0 group-hover:opacity-100 p-1 rounded hover:bg-gray-700 text-gray-500 dark:text-gray-400 hover:text-blue-400 transition-all"
            title={t('generateChildren')}
          >
            <Play size={12} />
          </button>
        )}
      </div>

      {expanded && hasChildren && (
        <div className="border-l border-gray-700/50 ml-2.5">
          {directChildren.map(child => (
            <TreeNode
              key={child.id}
              node={child}
              children={children}
              onSelect={onSelect}
              selectedId={selectedId}
              depth={depth + 1}
              onGenerateChildren={onGenerateChildren}
              t={t}
            />
          ))}
        </div>
      )}
    </div>
  )
}

export default function DocumentTraceability() {
  const { t } = useTranslation('documentTraceability')
  const [searchParams] = useSearchParams()
  const [rootId, setRootId] = useState(searchParams.get('root') || '')
  const [searchInput, setSearchInput] = useState(rootId)
  const [tree, setTree] = useState<ChainNode[]>([])
  const [loading, setLoading] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [selectedNode, setSelectedNode] = useState<ChainNode | null>(null)
  const [cascadeProgress, setCascadeProgress] = useState<CascadeProgress[]>([])
  const [generating, setGenerating] = useState(false)
  const [, setPreview] = useState<{parent_type: string; potential_children: Array<{document_type: string; display_name: string; will_generate: boolean; condition: string | null}>} | null>(null)

  const loadTree = useCallback(async (id: string) => {
    if (!id) return
    setLoading(true)
    setError(null)
    try {
      const data = await documentChainApi.tree(id)
      setTree(data)
      if (data.length > 0) setSelectedNode(data[0])
    } catch (err) {
      setError(getErrorMessage(err))
      setTree([])
    } finally {
      setLoading(false)
    }
  }, [])

  const loadProgress = useCallback(async () => {
    try {
      const data = await documentChainApi.progress()
      setCascadeProgress(data)
    } catch { /* ignore */ }
  }, [])

  useEffect(() => {
    if (rootId) loadTree(rootId)
    loadProgress()
  }, [rootId, loadTree, loadProgress])

  const rootNodes = tree.filter(n => n.parent_id === null || n.chain_level === 0)

  const handleSearch = (e: React.FormEvent) => {
    e.preventDefault()
    setRootId(searchInput)
  }

  const handleGenerateChildren = async (docId: string) => {
    setGenerating(true)
    try {
      const prev = await documentChainApi.cascadePreview(docId)
      setPreview(prev)
      // Auto-generate if there are children
      if (prev.potential_children?.length > 0) {
        await documentChainApi.generateChildren(docId)
        if (rootId) await loadTree(rootId)
        await loadProgress()
      }
    } catch (err) {
      setError(getErrorMessage(err))
    } finally {
      setGenerating(false)
      setPreview(null)
    }
  }

  const handleStatusChange = async (docId: string, newStatus: string) => {
    try {
      await documentChainApi.updateStatus(docId, newStatus)
      if (rootId) await loadTree(rootId)
      await loadProgress()
    } catch (err) {
      setError(getErrorMessage(err))
    }
  }

  // Count statistics
  const totalDocs = tree.length
  const completedDocs = tree.filter(n => n.status === 'aprobado' || n.status === 'cerrado').length
  const progressPct = totalDocs > 0 ? Math.round((completedDocs / totalDocs) * 100) : 0

  return (
    <div className="min-h-screen bg-gray-950 text-gray-100 p-6">
      {/* Header */}
      <div className="flex items-center justify-between mb-6">
        <div className="flex items-center gap-3">
          <GitBranch className="w-7 h-7 text-blue-400" />
          <div>
            <h1 className="text-2xl font-bold">{t('title')}</h1>
            <p className="text-sm text-gray-500 dark:text-gray-400">{t('subtitle')}</p>
          </div>
        </div>
        <button
          onClick={loadProgress}
          className="flex items-center gap-2 px-3 py-2 bg-gray-800 hover:bg-gray-700 rounded-lg text-sm text-gray-300 transition-colors"
        >
          <RefreshCw size={14} />
          {t('refresh')}
        </button>
      </div>

      {/* Progress overview */}
      {cascadeProgress.length > 0 && !rootId && (
        <div className="mb-6 grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
          {cascadeProgress.slice(0, 6).map(cp => (
            <button
              key={cp.chain_root_id}
              onClick={() => { setRootId(cp.chain_root_id); setSearchInput(cp.chain_root_id) }}
              className="bg-gray-900 border border-gray-800 rounded-xl p-4 text-left hover:border-blue-600 transition-colors"
            >
              <div className="flex items-center justify-between mb-2">
                <span className="text-xs font-mono text-blue-400">{cp.root_code}</span>
                <span className="text-xs text-gray-600 dark:text-gray-300">
                  {cp.completed_documents}/{cp.total_documents}
                </span>
              </div>
              <p className="text-sm font-medium text-gray-200 truncate mb-2">{cp.root_title}</p>
              <div className="w-full bg-gray-800 rounded-full h-2">
                <div
                  className={`h-2 rounded-full transition-all ${
                    cp.progress_pct >= 100 ? 'bg-green-500' :
                    cp.progress_pct >= 50 ? 'bg-blue-500' : 'bg-orange-500'
                  }`}
                  style={{ width: `${Math.min(cp.progress_pct, 100)}%` }}
                />
              </div>
              <div className="flex items-center gap-2 mt-2 text-[10px] text-gray-600 dark:text-gray-300">
                <span>{cp.progress_pct}%</span>
                {cp.pending_gates > 0 && (
                  <span className="flex items-center gap-1 text-orange-400">
                    <Lock size={8} /> {cp.pending_gates} gates
                  </span>
                )}
              </div>
            </button>
          ))}
        </div>
      )}

      {/* Search bar */}
      <form onSubmit={handleSearch} className="flex items-center gap-3 mb-6 max-w-xl">
        <div className="relative flex-1">
          <Search className="absolute left-3 top-1/2 -translate-y-1/2 w-4 h-4 text-gray-600 dark:text-gray-300" />
          <input
            type="text"
            placeholder={t('searchPlaceholder')}
            value={searchInput}
            onChange={e => setSearchInput(e.target.value)}
            className="w-full pl-10 pr-4 py-2.5 bg-gray-900 border border-gray-700 rounded-xl text-sm text-gray-200 focus:outline-none focus:ring-2 focus:ring-blue-500"
          />
        </div>
        <button
          type="submit"
          className="px-5 py-2.5 bg-blue-600 hover:bg-blue-500 text-white rounded-xl text-sm font-medium transition-colors"
        >
          {t('search')}
        </button>
      </form>

      {error && (
        <div className="mb-4 px-4 py-3 bg-red-900/30 border border-red-800 rounded-xl text-red-300 text-sm">
          {error}
        </div>
      )}

      {(loading || generating) && (
        <div className="flex items-center justify-center py-20">
          <Loader2 className="w-8 h-8 animate-spin text-blue-400" />
          {generating && <span className="ml-3 text-gray-500 dark:text-gray-400">{t('generatingCascade')}</span>}
        </div>
      )}

      {!loading && !generating && tree.length > 0 && (
        <>
          {/* Progress bar for current tree */}
          <div className="mb-4 flex items-center gap-4">
            <div className="flex-1 bg-gray-800 rounded-full h-3">
              <div
                className={`h-3 rounded-full transition-all ${
                  progressPct >= 100 ? 'bg-green-500' :
                  progressPct >= 50 ? 'bg-blue-500' : 'bg-orange-500'
                }`}
                style={{ width: `${progressPct}%` }}
              />
            </div>
            <span className="text-sm text-gray-500 dark:text-gray-400 whitespace-nowrap">
              {t('progressBar', { completed: completedDocs, total: totalDocs, percent: progressPct })}
            </span>
          </div>

          <div className="grid grid-cols-1 lg:grid-cols-3 gap-6">
            {/* Tree panel */}
            <div className="lg:col-span-2 bg-gray-900 rounded-xl border border-gray-800 p-4">
              <h2 className="text-sm font-semibold text-gray-500 dark:text-gray-400 mb-3 flex items-center gap-2">
                <GitBranch size={14} /> {t('treeTitle', { count: tree.length })}
              </h2>
              <div className="max-h-[70vh] overflow-y-auto">
                {rootNodes.map(root => (
                  <TreeNode
                    key={root.id}
                    node={root}
                    children={tree}
                    onSelect={setSelectedNode}
                    selectedId={selectedNode?.id || null}
                    onGenerateChildren={handleGenerateChildren}
                    t={t}
                  />
                ))}
              </div>
            </div>

            {/* Detail panel */}
            <div className="bg-gray-900 rounded-xl border border-gray-800 p-4">
              <h2 className="text-sm font-semibold text-gray-500 dark:text-gray-400 mb-3 flex items-center gap-2">
                <Eye size={14} /> {t('detail')}
              </h2>
              {selectedNode ? (
                <div className="space-y-4">
                  <div>
                    <p className="text-xs text-gray-600 dark:text-gray-300 mb-1">{t('code')}</p>
                    <p className="font-mono text-blue-400">{selectedNode.document_code}</p>
                  </div>
                  <div>
                    <p className="text-xs text-gray-600 dark:text-gray-300 mb-1">{t('type')}</p>
                    <p className="text-sm">{selectedNode.document_type.replace(/_/g, ' ')}</p>
                  </div>
                  <div>
                    <p className="text-xs text-gray-600 dark:text-gray-300 mb-1">{t('title')}</p>
                    <p className="text-sm">{selectedNode.title}</p>
                  </div>
                  <div>
                    <p className="text-xs text-gray-600 dark:text-gray-300 mb-1">{t('status')}</p>
                    <div className="flex items-center gap-2">
                      {(() => {
                        const sc = statusColors[selectedNode.status] || statusColors.borrador
                        return <span className={`px-2 py-0.5 rounded-full text-xs font-semibold ${sc.bg} ${sc.text}`}>{sc.label}</span>
                      })()}
                    </div>
                  </div>

                  {/* Status change buttons */}
                  <div className="flex flex-wrap gap-2">
                    {selectedNode.status === 'borrador' && (
                      <button
                        onClick={() => handleStatusChange(selectedNode.id, 'activo')}
                        className="flex items-center gap-1 px-3 py-1.5 bg-blue-700 hover:bg-blue-600 rounded-lg text-xs text-white transition-colors"
                      >
                        <Play size={10} /> {t('activate')}
                      </button>
                    )}
                    {selectedNode.status === 'activo' && (
                      <button
                        onClick={() => handleStatusChange(selectedNode.id, 'aprobado')}
                        className="flex items-center gap-1 px-3 py-1.5 bg-green-700 hover:bg-green-600 rounded-lg text-xs text-white transition-colors"
                      >
                        <CheckCircle2 size={10} /> {t('approve')}
                      </button>
                    )}
                    {(selectedNode.status === 'activo' || selectedNode.status === 'aprobado') && (
                      <button
                        onClick={() => handleStatusChange(selectedNode.id, 'cerrado')}
                        className="flex items-center gap-1 px-3 py-1.5 bg-purple-700 hover:bg-purple-600 rounded-lg text-xs text-white transition-colors"
                      >
                        <Lock size={10} /> {t('close')}
                      </button>
                    )}
                  </div>

                  <div>
                    <p className="text-xs text-gray-600 dark:text-gray-300 mb-1">{t('levelPosition')}</p>
                    <p className="text-sm">{t('levelPositionValue', { level: selectedNode.chain_level, pos: selectedNode.chain_position })}</p>
                  </div>
                  {selectedNode.revisión != null && (
                    <div>
                      <p className="text-xs text-gray-600 dark:text-gray-300 mb-1">{t('revision')}</p>
                      <p className="text-sm">{t('revisionValue', { rev: selectedNode.revisión })}</p>
                    </div>
                  )}
                  {selectedNode.created_at && (
                    <div>
                      <p className="text-xs text-gray-600 dark:text-gray-300 mb-1">{t('created')}</p>
                      <p className="text-sm">{new Date(selectedNode.created_at).toLocaleString('es-ES')}</p>
                    </div>
                  )}

                  {/* Header Snapshot */}
                  {selectedNode.header_snapshot && Object.keys(selectedNode.header_snapshot).length > 0 && (
                    <div>
                      <p className="text-xs text-gray-600 dark:text-gray-300 mb-1">{t('headerSnapshot')}</p>
                      <pre className="text-xs bg-gray-800 rounded p-2 overflow-x-auto max-h-40 text-gray-300">
                        {JSON.stringify(selectedNode.header_snapshot, null, 2)}
                      </pre>
                    </div>
                  )}

                  {/* Body Data */}
                  {selectedNode.body_data && Object.keys(selectedNode.body_data).length > 0 && (
                    <div>
                      <p className="text-xs text-gray-600 dark:text-gray-300 mb-1">{t('bodyData')}</p>
                      <pre className="text-xs bg-gray-800 rounded p-2 overflow-x-auto max-h-40 text-gray-300">
                        {JSON.stringify(selectedNode.body_data, null, 2)}
                      </pre>
                    </div>
                  )}

                  {/* Entity references */}
                  <div className="flex flex-wrap gap-2">
                    {selectedNode.wo_id && (
                      <span className="text-xs bg-gray-800 rounded px-2 py-1 text-gray-500 dark:text-gray-400 flex items-center gap-1">
                        <ArrowUpRight size={10} /> {t('wo')}
                      </span>
                    )}
                    {selectedNode.of_id && (
                      <span className="text-xs bg-gray-800 rounded px-2 py-1 text-gray-500 dark:text-gray-400 flex items-center gap-1">
                        <ArrowUpRight size={10} /> {t('of')}
                      </span>
                    )}
                    {selectedNode.die_id && (
                      <span className="text-xs bg-gray-800 rounded px-2 py-1 text-gray-500 dark:text-gray-400 flex items-center gap-1">
                        <ArrowUpRight size={10} /> {t('die')}
                      </span>
                    )}
                    {selectedNode.product_id && (
                      <span className="text-xs bg-gray-800 rounded px-2 py-1 text-gray-500 dark:text-gray-400 flex items-center gap-1">
                        <ArrowUpRight size={10} /> {t('product')}
                      </span>
                    )}
                  </div>
                </div>
              ) : (
                <p className="text-sm text-gray-600 dark:text-gray-300">{t('selectDocument')}</p>
              )}
            </div>
          </div>
        </>
      )}

      {!loading && !generating && tree.length === 0 && rootId && !error && (
        <div className="text-center py-20 text-gray-600 dark:text-gray-300">
          <FileText className="w-12 h-12 mx-auto mb-3 opacity-50" />
          <p>{t('noDocuments')}</p>
        </div>
      )}

      {!loading && !generating && !rootId && cascadeProgress.length === 0 && (
        <div className="text-center py-20 text-gray-600 dark:text-gray-300">
          <GitBranch className="w-12 h-12 mx-auto mb-3 opacity-50" />
          <p>{t('emptyState')}</p>
          <p className="text-xs mt-2">{t('emptyStateHint')}</p>
        </div>
      )}
    </div>
  )
}
