/**
 * IncidentList - NodeTree (recursive RCA node rendering)
 */
import clsx from 'clsx'
import { CheckCircle, Plus, Target } from 'lucide-react'
import { type RCANode, ishikawaBranchLabels } from './types'

export default function NodeTree({
  node, getChildren, onToggleRoot, onAddChild, isEditable, isToggling, depth = 0,
}: {
  node: RCANode
  getChildren: (parentId: string) => RCANode[]
  onToggleRoot: (node: RCANode) => void
  onAddChild: (parentId: string) => void
  isEditable: boolean
  isToggling: boolean
  depth?: number
}) {
  const children = getChildren(node.id)

  return (
    <div>
      <div
        className={clsx(
          'flex items-start gap-1.5 px-2 py-1.5 rounded transition-colors group',
          node.is_root_cause ? 'bg-red-50 border border-red-200' : 'hover:bg-gray-50',
        )}
        style={{ marginLeft: depth * 16 }}
      >
        {/* Indent connector */}
        {depth > 0 && (
          <div className="flex-shrink-0 w-3 h-4 border-l-2 border-b-2 border-gray-300 rounded-bl mt-1" />
        )}

        {/* Node content */}
        <div className="flex-1 min-w-0">
          <div className="flex items-center gap-1.5">
            {node.is_root_cause && (
              <Target size={11} className="text-red-600 flex-shrink-0" />
            )}
            <p className={clsx('text-xs', node.is_root_cause ? 'font-semibold text-red-800' : 'text-gray-700')}>
              {node.description}
            </p>
          </div>
          <div className="flex items-center gap-2 mt-0.5">
            {node.ishikawa_branch && (
              <span className="text-[9px] px-1.5 py-0.5 rounded bg-purple-50 text-purple-600 font-medium">
                {ishikawaBranchLabels[node.ishikawa_branch] || node.ishikawa_branch}
              </span>
            )}
            {node.evidence && (
              <span className="text-[9px] text-gray-500 dark:text-gray-400" title={node.evidence}>
                [{node.evidence_type || 'evidencia'}]
              </span>
            )}
            {node.verified_by_name && (
              <span className="text-[9px] text-green-600 flex items-center gap-0.5">
                <CheckCircle size={8} /> {node.verified_by_name}
              </span>
            )}
          </div>
        </div>

        {/* Actions */}
        {isEditable && (
          <div className="flex items-center gap-0.5 opacity-0 group-hover:opacity-100 transition-opacity flex-shrink-0">
            <button
              onClick={() => onToggleRoot(node)}
              disabled={isToggling}
              title={node.is_root_cause ? 'Desmarcar causa raíz' : 'Marcar como causa raíz'}
              className={clsx(
                'p-1 rounded transition-colors',
                node.is_root_cause
                  ? 'text-red-500 hover:bg-red-100'
                  : 'text-gray-500 dark:text-gray-400 hover:bg-gray-200 hover:text-red-500'
              )}
            >
              <Target size={12} />
            </button>
            <button
              onClick={() => onAddChild(node.id)}
              title="Agregar nodo hijo"
              className="p-1 rounded text-gray-500 dark:text-gray-400 hover:bg-gray-200 hover:text-paver-blue transition-colors"
            >
              <Plus size={12} />
            </button>
          </div>
        )}
      </div>

      {/* Children */}
      {children.length > 0 && (
        <div>
          {children.map(child => (
            <NodeTree
              key={child.id}
              node={child}
              getChildren={getChildren}
              onToggleRoot={onToggleRoot}
              onAddChild={onAddChild}
              isEditable={isEditable}
              isToggling={isToggling}
              depth={depth + 1}
            />
          ))}
        </div>
      )}
    </div>
  )
}
