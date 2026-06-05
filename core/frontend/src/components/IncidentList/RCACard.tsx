/**
 * IncidentList - RCA Card component
 */
import clsx from 'clsx'
import { ChevronDown, ChevronRight, GitBranch, Target } from 'lucide-react'
import RCADetail from './RCADetail'
import { type RCAAnalysis, rcaMethodologyLabels, rcaStatusLabels } from './types'

export default function RCACard({
  rca, incidentId, isExpanded, onToggle, onValidate, isValidating,
}: {
  rca: RCAAnalysis
  incidentId: string
  isExpanded: boolean
  onToggle: () => void
  onValidate: () => void
  isValidating: boolean
}) {
  const methodCfg = rcaMethodologyLabels[rca.methodology] || { label: rca.methodology, color: 'bg-gray-100 text-gray-600' }
  const statusCfg = rcaStatusLabels[rca.analysis_status] || rcaStatusLabels.draft

  return (
    <div className="border border-gray-200 rounded-lg overflow-hidden">
      {/* RCA header — clickable to expand */}
      <button
        onClick={onToggle}
        className="w-full flex items-center gap-2 px-3 py-2.5 hover:bg-gray-50 transition-colors text-left"
      >
        {isExpanded ? <ChevronDown size={14} className="text-gray-500 dark:text-gray-400" /> : <ChevronRight size={14} className="text-gray-500 dark:text-gray-400" />}
        <span className={clsx('px-2 py-0.5 rounded text-[10px] font-medium', methodCfg.color)}>
          {methodCfg.label}
        </span>
        <span className={clsx('px-2 py-0.5 rounded text-[10px] font-medium', statusCfg.color)}>
          {statusCfg.label}
        </span>
        <span className="flex-1" />
        <span className="text-[10px] text-gray-500 dark:text-gray-400 flex items-center gap-1">
          <GitBranch size={10} />
          {rca.node_count} nodos
        </span>
        {rca.root_cause_count > 0 && (
          <span className="text-[10px] text-red-600 flex items-center gap-0.5 font-medium">
            <Target size={10} />
            {rca.root_cause_count} causa{rca.root_cause_count > 1 ? 's' : ''}
          </span>
        )}
      </button>

      {/* Expanded content */}
      {isExpanded && (
        <RCADetail
          rca={rca}
          incidentId={incidentId}
          onValidate={onValidate}
          isValidating={isValidating}
        />
      )}
    </div>
  )
}
