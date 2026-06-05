/**
 * IncidentRCAPanel - RCA analysis panel + RCA Card + RCA Detail + Node Tree
 * Full RCA workflow for an incident.
 */
import { useState, useMemo } from 'react'
import { useTranslation } from 'react-i18next'
import {
  GitBranch, ChevronRight, ChevronDown, Shield, Target, Plus, X,
  AlertTriangle, CheckCircle,
} from 'lucide-react'
import clsx from 'clsx'
import {
  useIncidentRCA, useCreateRCA, useUpdateRCA, useValidateRCA,
  useRCANodes, useCreateRCANode, useUpdateRCANode,
} from '../../hooks/useApi'
import { SeverityBadge, StatusBadge } from './IncidentBadges'
import {
  Incident, RCAAnalysis, RCANode,
  incidentTypeLabels, rcaMethodologyLabels, rcaStatusLabels, ishikawaBranchLabels,
} from './shared'

// ── RCA Panel (top-level) ──
interface RCAPanelProps {
  incident: Incident
  onClose: () => void
}

export default function IncidentRCAPanel({ incident, onClose }: RCAPanelProps) {
  const { t } = useTranslation()
  const { data: rcaRaw, isLoading: rcaLoading } = useIncidentRCA(incident.id)
  const createRCA = useCreateRCA()
  const validateRCA = useValidateRCA()
  const [showCreateRCA, setShowCreateRCA] = useState(false)
  const [newMethodology, setNewMethodology] = useState('5_whys')
  const [expandedRCA, setExpandedRCA] = useState<string | null>(null)

  const rcaList = useMemo(() => {
    return (Array.isArray(rcaRaw) ? rcaRaw : (rcaRaw as { items?: RCAAnalysis[] })?.items ?? []) as RCAAnalysis[]
  }, [rcaRaw])

  const handleCreateRCA = () => {
    createRCA.mutate(
      { incidentId: incident.id, data: { methodology: newMethodology } },
      { onSuccess: () => { setShowCreateRCA(false); setNewMethodology('5_whys') } }
    )
  }

  return (
    <div className="bg-white rounded-xl shadow-sm border border-gray-100 overflow-hidden">
      <div className="flex items-center justify-between px-4 py-3 border-b border-gray-100 bg-gray-50/50">
        <div className="flex items-center gap-2">
          <GitBranch size={18} className="text-paver-blue" />
          <div>
            <h3 className="text-sm font-bold text-gray-800">{t('incidents.rootCauseAnalysis')}</h3>
            <p className="text-[11px] text-gray-600 dark:text-gray-300 font-mono">{incident.incident_number}</p>
          </div>
        </div>
        <button onClick={onClose} className="p-1 hover:bg-gray-200 rounded transition-colors" aria-label={t('common.close')}>
          <X size={16} className="text-gray-600 dark:text-gray-300" />
        </button>
      </div>

      <div className="px-4 py-3 border-b border-gray-100 space-y-1.5">
        <div className="flex items-center gap-2">
          <SeverityBadge severity={incident.severity} />
          <StatusBadge status={incident.status} />
        </div>
        {incident.description && <p className="text-xs text-gray-600 line-clamp-2">{incident.description}</p>}
        <div className="flex items-center gap-3 text-[11px] text-gray-600 dark:text-gray-300">
          <span>Tipo: {incidentTypeLabels[incident.incident_type] || incident.incident_type}</span>
          {incident.downtime_minutes != null && <span>Downtime: {incident.downtime_minutes} min</span>}
        </div>
      </div>

      <div className="p-4 space-y-3 max-h-[60vh] overflow-y-auto">
        {rcaLoading ? (
          <div className="flex justify-center py-8">
            <svg className="animate-spin h-6 w-6 text-paver-blue" viewBox="0 0 24 24">
              <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" fill="none" />
              <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8v4a4 4 0 00-4 4H4z" />
            </svg>
          </div>
        ) : rcaList.length === 0 ? (
          <div className="text-center py-6 text-gray-500 dark:text-gray-400">
            <GitBranch size={32} className="mx-auto mb-2 opacity-40" />
            <p className="text-sm">{t('incidents.noRcaAnalysis')}</p>
            <p className="text-[11px]">{t('incidents.createRcaHint')}</p>
          </div>
        ) : (
          rcaList.map(rca => (
            <RCACard
              key={rca.id} rca={rca} incidentId={incident.id}
              isExpanded={expandedRCA === rca.id}
              onToggle={() => setExpandedRCA(expandedRCA === rca.id ? null : rca.id)}
              onValidate={() => validateRCA.mutate(rca.id)}
              isValidating={validateRCA.isPending}
            />
          ))
        )}

        {!showCreateRCA ? (
          <button onClick={() => setShowCreateRCA(true)}
            className="w-full flex items-center justify-center gap-2 px-3 py-2.5 border-2 border-dashed border-gray-200 rounded-lg text-sm text-gray-600 dark:text-gray-300 hover:border-paver-blue hover:text-paver-blue transition-colors"
          >
            <Plus size={16} /> {t('incidents.newRcaAnalysis')}
          </button>
        ) : (
          <div className="border border-gray-200 rounded-lg p-3 space-y-3 bg-gray-50">
            <p className="text-sm font-medium text-gray-700">{t('incidents.newRcaInvestigation')}</p>
            <div>
              <label className="block text-xs text-gray-600 dark:text-gray-300 mb-1">{t('incidents.methodologyLabel')}</label>
              <select value={newMethodology} onChange={e => setNewMethodology(e.target.value)}
                className="w-full px-2 py-1.5 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
              >
                {Object.entries(rcaMethodologyLabels).map(([val, { label }]) => (
                  <option key={val} value={val}>{label}</option>
                ))}
              </select>
            </div>
            <div className="flex justify-end gap-2">
              <button onClick={() => setShowCreateRCA(false)} className="px-3 py-1.5 text-xs text-gray-600 dark:text-gray-300 hover:bg-gray-200 rounded transition-colors">{t('common.cancel')}</button>
              <button onClick={handleCreateRCA} disabled={createRCA.isPending}
                className="flex items-center gap-1.5 px-3 py-1.5 bg-paver-blue text-white rounded text-xs font-medium hover:bg-paver-blue/90 transition-colors disabled:opacity-50"
              >
                {createRCA.isPending ? (
                  <svg className="animate-spin h-3 w-3" viewBox="0 0 24 24">
                    <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" fill="none" />
                    <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8v4a4 4 0 00-4 4H4z" />
                  </svg>
                ) : <Plus size={12} />}
                {t('common.create')}
              </button>
            </div>
            {createRCA.isError && (
              <p className="text-xs text-red-600 flex items-center gap-1"><AlertTriangle size={11} /> {t('incidents.createRcaError')}</p>
            )}
          </div>
        )}
      </div>
    </div>
  )
}

// ── RCA Card ──
function RCACard({ rca, incidentId, isExpanded, onToggle, onValidate, isValidating }: {
  rca: RCAAnalysis; incidentId: string; isExpanded: boolean;
  onToggle: () => void; onValidate: () => void; isValidating: boolean;
}) {
  const { t } = useTranslation()
  const methodCfg = rcaMethodologyLabels[rca.methodology] || { label: rca.methodology, color: 'bg-gray-100 text-gray-600' }
  const statusCfg = rcaStatusLabels[rca.analysis_status] || rcaStatusLabels.draft

  return (
    <div className="border border-gray-200 rounded-lg overflow-hidden">
      <button onClick={onToggle} className="w-full flex items-center gap-2 px-3 py-2.5 hover:bg-gray-50 transition-colors text-left">
        {isExpanded ? <ChevronDown size={14} className="text-gray-500 dark:text-gray-400" /> : <ChevronRight size={14} className="text-gray-500 dark:text-gray-400" />}
        <span className={clsx('px-2 py-0.5 rounded text-[10px] font-medium', methodCfg.color)}>{methodCfg.label}</span>
        <span className={clsx('px-2 py-0.5 rounded text-[10px] font-medium', statusCfg.color)}>{statusCfg.label}</span>
        <span className="flex-1" />
        <span className="text-[10px] text-gray-500 dark:text-gray-400 flex items-center gap-1"><GitBranch size={10} />{rca.node_count} {t('incidents.nodes')}</span>
        {rca.root_cause_count > 0 && (
          <span className="text-[10px] text-red-600 flex items-center gap-0.5 font-medium"><Target size={10} />{rca.root_cause_count} {rca.root_cause_count > 1 ? t('incidents.roots') + 's' : t('incidents.roots')}</span>
        )}
      </button>
      {isExpanded && <RCADetail rca={rca} incidentId={incidentId} onValidate={onValidate} isValidating={isValidating} />}
    </div>
  )
}

// ── RCA Detail ──
function RCADetail({ rca, onValidate, isValidating }: {
  rca: RCAAnalysis; incidentId: string; onValidate: () => void; isValidating: boolean;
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

  const nodes = useMemo(() => (Array.isArray(nodesRaw) ? nodesRaw : (nodesRaw as { items?: RCANode[] })?.items ?? []) as RCANode[], [nodesRaw])
  const rootNodes = useMemo(() => nodes.filter(n => !n.parent_node_id), [nodes])
  const getChildren = (parentId: string): RCANode[] => nodes.filter(n => n.parent_node_id === parentId)

  const handleAddNode = () => {
    if (!newNodeDesc.trim()) return
    const data: Record<string, unknown> = { description: newNodeDesc.trim() }
    if (addNodeParent) data.parent_node_id = addNodeParent
    if (newNodeBranch) data.ishikawa_branch = newNodeBranch
    createNode.mutate({ rcaId: rca.id, data }, {
      onSuccess: () => { setShowAddNode(false); setAddNodeParent(null); setNewNodeDesc(''); setNewNodeBranch('') }
    })
  }

  const handleToggleRootCause = (node: RCANode) => {
    updateNode.mutate({ nodeId: node.id, data: { is_root_cause: !node.is_root_cause } })
  }

  const handleSaveConclusion = () => {
    updateRCA.mutate({ rcaId: rca.id, data: { conclusion: conclusionText.trim() || null } }, { onSuccess: () => setEditConclusión(false) })
  }

  const canValidate = rca.analysis_status === 'in_progress' || rca.analysis_status === 'draft'

  return (
    <div className="border-t border-gray-200 px-3 py-3 space-y-3 bg-white">
      <div className="flex flex-wrap gap-x-4 gap-y-1 text-[11px] text-gray-600 dark:text-gray-300">
        {rca.lead_analyst_name && <span>Analista: {rca.lead_analyst_name}</span>}
        <span>Creado: {new Date(rca.created_at).toLocaleDateString('es-ES')}</span>
        {rca.validated_by_name && (
          <span className="text-green-600 flex items-center gap-0.5"><Shield size={10} /> Validado por {rca.validated_by_name}</span>
        )}
      </div>

      {/* Conclusión */}
      <div>
        <div className="flex items-center justify-between mb-1">
          <p className="text-xs font-semibold text-gray-700">{t('incidents.conclusion')}</p>
          {rca.analysis_status !== 'validated' && rca.analysis_status !== 'closed' && (
            <button onClick={() => { setEditConclusión(!editConclusión); setConclusiónText(rca.conclusion || '') }} className="text-[10px] text-paver-blue hover:underline">
              {editConclusión ? t('common.cancel') : t('common.edit')}
            </button>
          )}
        </div>
        {editConclusión ? (
          <div className="space-y-2">
            <textarea value={conclusionText} onChange={e => setConclusiónText(e.target.value)} rows={3}
              className="w-full px-2 py-1.5 border border-gray-200 rounded text-xs focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue resize-none"
              placeholder={t('incidents.conclusionPlaceholder')}
            />
            <button onClick={handleSaveConclusion} disabled={updateRCA.isPending}
              className="px-2.5 py-1 bg-paver-blue text-white rounded text-[10px] font-medium hover:bg-paver-blue/90 disabled:opacity-50"
            >{t('common.save')}</button>
          </div>
        ) : (
          <p className="text-xs text-gray-600 bg-gray-50 rounded px-2 py-1.5 min-h-[24px]">
            {rca.conclusion || <span className="text-gray-500 dark:text-gray-400 italic">{t('incidents.noConclusion')}</span>}
          </p>
        )}
      </div>

      {/* Nodes tree */}
      <div>
        <div className="flex items-center justify-between mb-2">
          <p className="text-xs font-semibold text-gray-700">{t('incidents.causeTree')} ({nodes.length} {t('incidents.nodes')})</p>
          {rca.analysis_status !== 'validated' && rca.analysis_status !== 'closed' && (
            <button onClick={() => { setShowAddNode(true); setAddNodeParent(null) }}
              className="text-[10px] text-paver-blue hover:underline flex items-center gap-0.5"
            ><Plus size={10} /> {t('incidents.rootNode')}</button>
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
          <p className="text-[11px] text-gray-500 dark:text-gray-400 text-center py-3">{t('incidents.noNodes')}</p>
        ) : (
          <div className="space-y-1">
            {rootNodes.map(node => (
              <NodeTree key={node.id} node={node} getChildren={getChildren} onToggleRoot={handleToggleRootCause}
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
          <p className="text-[11px] font-medium text-gray-600">{addNodeParent ? t('incidents.addChildNode') : t('incidents.addRootNode')}</p>
          <input type="text" value={newNodeDesc} onChange={e => setNewNodeDesc(e.target.value)} placeholder={t('incidents.nodeDescPlaceholder')}
            className="w-full px-2 py-1.5 border border-gray-200 rounded text-xs focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
          />
          {rca.methodology === 'ishikawa' && (
            <select value={newNodeBranch} onChange={e => setNewNodeBranch(e.target.value)}
              className="w-full px-2 py-1.5 border border-gray-200 rounded text-xs focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
            >
              <option value="">{t('incidents.ishikawaBranch')}</option>
              {Object.entries(ishikawaBranchLabels).map(([val, label]) => (<option key={val} value={val}>{label}</option>))}
            </select>
          )}
          <div className="flex justify-end gap-2">
            <button onClick={() => { setShowAddNode(false); setAddNodeParent(null); setNewNodeDesc('') }} className="px-2 py-1 text-[10px] text-gray-600 dark:text-gray-300 hover:bg-gray-200 rounded transition-colors">{t('common.cancel')}</button>
            <button onClick={handleAddNode} disabled={createNode.isPending || !newNodeDesc.trim()}
              className="px-2.5 py-1 bg-paver-blue text-white rounded text-[10px] font-medium hover:bg-paver-blue/90 disabled:opacity-50"
            >{createNode.isPending ? t('incidents.creating') : t('incidents.add')}</button>
          </div>
        </div>
      )}

      {/* Validate */}
      {canValidate && rca.root_cause_count > 0 && (
        <button onClick={onValidate} disabled={isValidating}
          className="w-full flex items-center justify-center gap-2 px-3 py-2 bg-green-600 text-white rounded-lg text-xs font-medium hover:bg-green-700 transition-colors disabled:opacity-50"
        >
          {isValidating ? (
            <svg className="animate-spin h-3.5 w-3.5" viewBox="0 0 24 24">
              <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" fill="none" />
              <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8v4a4 4 0 00-4 4H4z" />
            </svg>
          ) : <Shield size={14} />}
          {t('incidents.validateRca')}
        </button>
      )}
      {canValidate && rca.root_cause_count === 0 && nodes.length > 0 && (
        <p className="text-[10px] text-amber-600 text-center flex items-center justify-center gap-1">
          <AlertTriangle size={10} /> {t('incidents.markRootCauseFirst')}
        </p>
      )}
    </div>
  )
}

// ── Node Tree (recursive) ──
function NodeTree({ node, getChildren, onToggleRoot, onAddChild, isEditable, isToggling, depth = 0 }: {
  node: RCANode; getChildren: (parentId: string) => RCANode[];
  onToggleRoot: (node: RCANode) => void; onAddChild: (parentId: string) => void;
  isEditable: boolean; isToggling: boolean; depth?: number;
}) {
  const { t } = useTranslation()
  const children = getChildren(node.id)
  return (
    <div>
      <div className={clsx('flex items-start gap-1.5 px-2 py-1.5 rounded transition-colors group',
        node.is_root_cause ? 'bg-red-50 border border-red-200' : 'hover:bg-gray-50',
      )} style={{ marginLeft: depth * 16 }}>
        {depth > 0 && <div className="flex-shrink-0 w-3 h-4 border-l-2 border-b-2 border-gray-300 rounded-bl mt-1" />}
        <div className="flex-1 min-w-0">
          <div className="flex items-center gap-1.5">
            {node.is_root_cause && <Target size={11} className="text-red-600 flex-shrink-0" />}
            <p className={clsx('text-xs', node.is_root_cause ? 'font-semibold text-red-800' : 'text-gray-700')}>{node.description}</p>
          </div>
          <div className="flex items-center gap-2 mt-0.5">
            {node.ishikawa_branch && <span className="text-[9px] px-1.5 py-0.5 rounded bg-purple-50 text-purple-600 font-medium">{ishikawaBranchLabels[node.ishikawa_branch] || node.ishikawa_branch}</span>}
            {node.evidence && <span className="text-[9px] text-gray-500 dark:text-gray-400" title={node.evidence}>[{node.evidence_type || 'evidencia'}]</span>}
            {node.verified_by_name && <span className="text-[9px] text-green-600 flex items-center gap-0.5"><CheckCircle size={8} /> {node.verified_by_name}</span>}
          </div>
        </div>
        {isEditable && (
          <div className="flex items-center gap-0.5 opacity-0 group-hover:opacity-100 transition-opacity flex-shrink-0">
            <button onClick={() => onToggleRoot(node)} disabled={isToggling}
              title={node.is_root_cause ? t('incidents.unmarkRootCause') : t('incidents.markRootCause')}
              className={clsx('p-1 rounded transition-colors', node.is_root_cause ? 'text-red-500 hover:bg-red-100' : 'text-gray-500 dark:text-gray-400 hover:bg-gray-200 hover:text-red-500')}
            ><Target size={12} /></button>
            <button onClick={() => onAddChild(node.id)} title={t('incidents.addChildNode')} className="p-1 rounded text-gray-500 dark:text-gray-400 hover:bg-gray-200 hover:text-paver-blue transition-colors"><Plus size={12} /></button>
          </div>
        )}
      </div>
      {children.length > 0 && <div>{children.map(child => (
        <NodeTree key={child.id} node={child} getChildren={getChildren} onToggleRoot={onToggleRoot} onAddChild={onAddChild} isEditable={isEditable} isToggling={isToggling} depth={depth + 1} />
      ))}</div>}
    </div>
  )
}
