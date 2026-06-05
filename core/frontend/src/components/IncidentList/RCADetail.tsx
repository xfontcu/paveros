/**
 * IncidentList - RCA Detail (expanded content with nodes tree)
 */
import { useState, useMemo } from 'react'
import { useTranslation } from 'react-i18next'
import {
  useRCANodes, useCreateRCANode, useUpdateRCANode, useUpdateRCA,
} from '../../hooks/useApi'
import { Plus, Shield, AlertTriangle } from 'lucide-react'
import NodeTree from './NodeTree'
import { type RCAAnalysis, type RCANode, ishikawaBranchLabels } from './types'
import { extractItems } from '../../services/api'

export default function RCADetail({
  rca, onValidate, isValidating,
}: {
  rca: RCAAnalysis
  incidentId: string
  onValidate: () => void
  isValidating: boolean
}) {
  const { t } = useTranslation()
  const { data: nodesRaw, isLoading: nodesLoading } = useRCANodes(rca.id)
  const createNode = useCreateRCANode()
  const updateNode = useUpdateRCANode()
  const updateRCA = useUpdateRCA()
  const [showAddNode, setShowAddNode] = useState(false)
  const [addNodeParent, setAddNodeParent] = useState<string | null>(null)
  const [newNodeDesc, setNewNodeDesc] = useState('')
  const [newNodeBranch, setNewNodeBranch] = useState('')
  const [editConclusión, setEditConclusión] = useState(false)
  const [conclusionText, setConclusiónText] = useState(rca.conclusion || '')

  const nodes = useMemo(() => {
    return extractItems<RCANode>(nodesRaw)
  }, [nodesRaw])

  // Build tree structure
  const rootNodes = useMemo(() => nodes.filter(n => !n.parent_node_id), [nodes])

  const getChildren = (parentId: string): RCANode[] =>
    nodes.filter(n => n.parent_node_id === parentId)

  const handleAddNode = () => {
    if (!newNodeDesc.trim()) return
    const data: Record<string, unknown> = {
      description: newNodeDesc.trim(),
    }
    if (addNodeParent) data.parent_node_id = addNodeParent
    if (newNodeBranch) data.ishikawa_branch = newNodeBranch
    createNode.mutate(
      { rcaId: rca.id, data },
      { onSuccess: () => { setShowAddNode(false); setAddNodeParent(null); setNewNodeDesc(''); setNewNodeBranch('') } }
    )
  }

  const handleToggleRootCause = (node: RCANode) => {
    updateNode.mutate({
      nodeId: node.id,
      data: { is_root_cause: !node.is_root_cause },
    })
  }

  const handleSaveConclusion = () => {
    updateRCA.mutate(
      { rcaId: rca.id, data: { conclusion: conclusionText.trim() || null } },
      { onSuccess: () => setEditConclusión(false) }
    )
  }

  const canValidate = rca.analysis_status === 'in_progress' || rca.analysis_status === 'draft'

  return (
    <div className="border-t border-gray-200 px-3 py-3 space-y-3 bg-white">
      {/* Meta info */}
      <div className="flex flex-wrap gap-x-4 gap-y-1 text-[11px] text-gray-600 dark:text-gray-300">
        {rca.lead_analyst_name && <span>Analista: {rca.lead_analyst_name}</span>}
        <span>Creado: {new Date(rca.created_at).toLocaleDateString('es-ES')}</span>
        {rca.validated_by_name && (
          <span className="text-green-600 flex items-center gap-0.5">
            <Shield size={10} /> Validado por {rca.validated_by_name}
          </span>
        )}
      </div>

      {/* Conclusión */}
      <div>
        <div className="flex items-center justify-between mb-1">
          <p className="text-xs font-semibold text-gray-700">Conclusión</p>
          {rca.analysis_status !== 'validated' && rca.analysis_status !== 'closed' && (
            <button
              onClick={() => { setEditConclusión(!editConclusión); setConclusiónText(rca.conclusion || '') }}
              className="text-[10px] text-paver-blue hover:underline"
            >
              {editConclusión ? t('common.cancel') : t('common.edit')}
            </button>
          )}
        </div>
        {editConclusión ? (
          <div className="space-y-2">
            <textarea
              value={conclusionText}
              onChange={e => setConclusiónText(e.target.value)}
              rows={3}
              className="w-full px-2 py-1.5 border border-gray-200 rounded text-xs focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue resize-none"
              placeholder="Conclusión del análisis..."
            />
            <button
              onClick={handleSaveConclusion}
              disabled={updateRCA.isPending}
              className="px-2.5 py-1 bg-paver-blue text-white rounded text-[10px] font-medium hover:bg-paver-blue/90 disabled:opacity-50"
            >
              {t('common.save')}
            </button>
          </div>
        ) : (
          <p className="text-xs text-gray-600 bg-gray-50 rounded px-2 py-1.5 min-h-[24px]">
            {rca.conclusion || <span className="text-gray-500 dark:text-gray-400 italic">Sin conclusion</span>}
          </p>
        )}
      </div>

      {/* Nodes tree */}
      <div>
        <div className="flex items-center justify-between mb-2">
          <p className="text-xs font-semibold text-gray-700">Arbol de Causas ({nodes.length} nodos)</p>
          {rca.analysis_status !== 'validated' && rca.analysis_status !== 'closed' && (
            <button
              onClick={() => { setShowAddNode(true); setAddNodeParent(null) }}
              className="text-[10px] text-paver-blue hover:underline flex items-center gap-0.5"
            >
              <Plus size={10} /> Nodo raíz
            </button>
          )}
        </div>

        {nodesLoading ? (
          <div className="flex justify-center py-4">
            <svg className="animate-spin h-5 w-5 text-paver-blue" viewBox="0 0 24 24">
              <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" fill="none" />
              <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8v4a4 4 0 00-4 4H4z" />
            </svg>
          </div>
        ) : rootNodes.length === 0 ? (
          <p className="text-[11px] text-gray-500 dark:text-gray-400 text-center py-3">Sin nodos. Agregue el primer nodo del arbol.</p>
        ) : (
          <div className="space-y-1">
            {rootNodes.map(node => (
              <NodeTree
                key={node.id}
                node={node}
                getChildren={getChildren}
                onToggleRoot={handleToggleRootCause}
                onAddChild={(parentId) => { setShowAddNode(true); setAddNodeParent(parentId) }}
                isEditable={rca.analysis_status !== 'validated' && rca.analysis_status !== 'closed'}
                isToggling={updateNode.isPending}
              />
            ))}
          </div>
        )}
      </div>

      {/* Add node form */}
      {showAddNode && (
        <div className="border border-gray-200 rounded p-2.5 space-y-2 bg-gray-50">
          <p className="text-[11px] font-medium text-gray-600">
            {addNodeParent ? 'Agregar nodo hijo' : 'Agregar nodo raíz'}
          </p>
          <input
            type="text"
            value={newNodeDesc}
            onChange={e => setNewNodeDesc(e.target.value)}
            placeholder="Descripción del nodo..."
            className="w-full px-2 py-1.5 border border-gray-200 rounded text-xs focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
          />
          {rca.methodology === 'ishikawa' && (
            <select
              value={newNodeBranch}
              onChange={e => setNewNodeBranch(e.target.value)}
              className="w-full px-2 py-1.5 border border-gray-200 rounded text-xs focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
            >
              <option value="">Rama Ishikawa (opcional)</option>
              {Object.entries(ishikawaBranchLabels).map(([val, label]) => (
                <option key={val} value={val}>{label}</option>
              ))}
            </select>
          )}
          <div className="flex justify-end gap-2">
            <button
              onClick={() => { setShowAddNode(false); setAddNodeParent(null); setNewNodeDesc('') }}
              className="px-2 py-1 text-[10px] text-gray-600 dark:text-gray-300 hover:bg-gray-200 rounded transition-colors"
            >
              {t('common.cancel')}
            </button>
            <button
              onClick={handleAddNode}
              disabled={createNode.isPending || !newNodeDesc.trim()}
              className="px-2.5 py-1 bg-paver-blue text-white rounded text-[10px] font-medium hover:bg-paver-blue/90 disabled:opacity-50"
            >
              {createNode.isPending ? 'Creando...' : 'Agregar'}
            </button>
          </div>
        </div>
      )}

      {/* Validate button */}
      {canValidate && rca.root_cause_count > 0 && (
        <button
          onClick={onValidate}
          disabled={isValidating}
          className="w-full flex items-center justify-center gap-2 px-3 py-2 bg-green-600 text-white rounded-lg text-xs font-medium hover:bg-green-700 transition-colors disabled:opacity-50"
        >
          {isValidating ? (
            <svg className="animate-spin h-3.5 w-3.5" viewBox="0 0 24 24">
              <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" fill="none" />
              <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8v4a4 4 0 00-4 4H4z" />
            </svg>
          ) : <Shield size={14} />}
          Validar Análisis RCA
        </button>
      )}
      {canValidate && rca.root_cause_count === 0 && nodes.length > 0 && (
        <p className="text-[10px] text-amber-600 text-center flex items-center justify-center gap-1">
          <AlertTriangle size={10} />
          Marque al menos un nodo como causa raíz antes de validar
        </p>
      )}
    </div>
  )
}
