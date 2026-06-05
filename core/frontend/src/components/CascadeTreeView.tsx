/**
 * CascadeTreeView - PaverBD
 * Reusable tree visualization for the document cascade chain.
 * Shows the full 5.5-level cascade for any entity (wo, of, die, po).
 */
import { useState } from 'react'
import { useQuery } from '@tanstack/react-query'
import {
  ChevronDown, ChevronRight, CheckCircle2, Shield, Clock,
  FileText, AlertTriangle, Loader2, GitBranch, Lock,
} from 'lucide-react'
import { cascadeApi } from '../services/api'
import { Badge } from './ui'

type CascadeDocument = {
  id: string
  document_code: string
  title: string
  cascade_level: number
  cascade_level_name: string
  status: string
  is_gate: boolean
  gate_status?: string
  approved_at?: string
  approved_by_name?: string
  created_at: string
  body_data?: Record<string, unknown>
  children?: CascadeDocument[]
}

type CascadeChain = {
  entity_type: string
  entity_id: string
  documents: CascadeDocument[]
  progress: {
    total: number
    completed: number
    gates_total: number
    gates_passed: number
  }
}

const LEVEL_COLORS: Record<number, string> = {
  0: 'border-l-purple-500',
  1: 'border-l-blue-500',
  2: 'border-l-cyan-500',
  3: 'border-l-green-500',
  4: 'border-l-yellow-500',
  5: 'border-l-orange-500',
}

const LEVEL_LABELS: Record<number, string> = {
  0: 'OT Mecanizado',
  1: 'Mantenimiento',
  2: 'Ingeniería',
  3: 'Producción',
  4: 'Calidad',
  5: 'Comercial',
}

const STATUS_STYLES: Record<string, { bg: string; text: string }> = {
  draft:    { bg: 'bg-gray-700',       text: 'text-gray-300' },
  pending:  { bg: 'bg-yellow-900/60',  text: 'text-yellow-300' },
  approved: { bg: 'bg-green-900/60',   text: 'text-green-300' },
  rejected: { bg: 'bg-red-900/60',     text: 'text-red-300' },
  active:   { bg: 'bg-blue-900/60',    text: 'text-blue-300' },
  closed:   { bg: 'bg-emerald-900/60', text: 'text-emerald-300' },
}

function GateIcon({ status }: { status?: string }) {
  if (status === 'passed') return <Shield size={14} className="text-green-400" />
  if (status === 'blocked') return <Lock size={14} className="text-red-400" />
  return <Shield size={14} className="text-yellow-400" />
}

function DocStatusIcon({ status }: { status: string }) {
  if (status === 'approved') return <CheckCircle2 size={14} className="text-green-400" />
  if (status === 'rejected') return <AlertTriangle size={14} className="text-red-400" />
  if (status === 'pending') return <Clock size={14} className="text-yellow-400" />
  return <FileText size={14} className="text-gray-600 dark:text-gray-300" />
}

function TreeNode({ doc, depth = 0 }: { doc: CascadeDocument; depth?: number }) {
  const [expanded, setExpanded] = useState(depth < 2)
  const [showBody, setShowBody] = useState(false)
  const hasChildren = doc.children && doc.children.length > 0
  const levelColor = LEVEL_COLORS[doc.cascade_level] || 'border-l-gray-500'
  const sts = STATUS_STYLES[doc.status] || STATUS_STYLES.draft

  return (
    <div className={`ml-${depth > 0 ? '4' : '0'}`}>
      <div
        className={`flex items-center gap-2 px-3 py-2 rounded-lg border-l-2 ${levelColor} bg-gray-800/50 border border-gray-700/50 hover:bg-gray-700/40 transition-colors cursor-pointer mb-1`}
        style={{ marginLeft: depth * 16 }}
      >
        {/* Expand toggle */}
        <button
          onClick={() => setExpanded(!expanded)}
          className="text-gray-500 dark:text-gray-400 hover:text-gray-200 flex-shrink-0"
        >
          {hasChildren ? (
            expanded ? <ChevronDown size={14} /> : <ChevronRight size={14} />
          ) : (
            <span className="w-3.5 inline-block" />
          )}
        </button>

        {/* Gate or doc icon */}
        {doc.is_gate ? <GateIcon status={doc.gate_status} /> : <DocStatusIcon status={doc.status} />}

        {/* Code */}
        <span className="font-mono text-xs text-[#c8a96e] flex-shrink-0">{doc.document_code}</span>

        {/* Title */}
        <button
          onClick={() => setShowBody(!showBody)}
          className="text-sm text-gray-200 truncate hover:text-white text-left flex-1"
          title={doc.title}
        >
          {doc.title}
        </button>

        {/* Level badge */}
        <span className="text-[10px] px-1.5 py-0.5 rounded bg-gray-700 text-gray-500 dark:text-gray-400 flex-shrink-0">
          L{doc.cascade_level}
        </span>

        {/* Status badge */}
        <span className={`text-[10px] px-1.5 py-0.5 rounded font-medium flex-shrink-0 ${sts.bg} ${sts.text}`}>
          {doc.status}
        </span>

        {/* Approved info */}
        {doc.approved_at && (
          <span className="text-[10px] text-gray-600 dark:text-gray-300 flex-shrink-0">
            {new Date(doc.approved_at).toLocaleDateString('es-ES')}
          </span>
        )}
      </div>

      {/* Body data expansion */}
      {showBody && doc.body_data && (
        <div
          className="bg-gray-900/60 border border-gray-700/40 rounded-lg p-3 mb-1 text-xs text-gray-500 dark:text-gray-400 font-mono overflow-x-auto"
          style={{ marginLeft: depth * 16 + 16 }}
        >
          <pre className="whitespace-pre-wrap">{JSON.stringify(doc.body_data, null, 2)}</pre>
        </div>
      )}

      {/* Children */}
      {expanded && hasChildren && doc.children?.map(child => (
        <TreeNode key={child.id} doc={child} depth={depth + 1} />
      ))}
    </div>
  )
}

function ProgressBar({ label, current, total }: { label: string; current: number; total: number }) {
  const pct = total > 0 ? Math.round((current / total) * 100) : 0
  return (
    <div className="flex-1">
      <div className="flex justify-between text-xs mb-1">
        <span className="text-gray-500 dark:text-gray-400">{label}</span>
        <span className="text-gray-300 font-medium">{current}/{total} ({pct}%)</span>
      </div>
      <div className="h-1.5 bg-gray-700 rounded-full overflow-hidden">
        <div
          className="h-full bg-[#c8a96e] rounded-full transition-all duration-500"
          style={{ width: `${pct}%` }}
        />
      </div>
    </div>
  )
}

export default function CascadeTreeView({ entityType, entityId }: { entityType: string; entityId: string }) {
  const { data, isLoading, error } = useQuery<CascadeChain>({
    queryKey: ['cascade-chain', entityType, entityId],
    queryFn: () => cascadeApi.getChain(entityType, entityId),
    enabled: !!entityId,
  })

  if (isLoading) {
    return (
      <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-8 flex items-center justify-center">
        <Loader2 className="animate-spin text-[#c8a96e]" size={24} />
        <span className="ml-2 text-sm text-gray-500 dark:text-gray-400">Cargando cascada documental...</span>
      </div>
    )
  }

  if (error || !data) {
    return (
      <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-8 text-center">
        <GitBranch size={40} className="mx-auto mb-3 text-gray-600" />
        <p className="text-gray-600 dark:text-gray-300 text-sm">Sin cadena documental para esta entidad</p>
      </div>
    )
  }

  const { documents, progress } = data
  const flatDocs = documents || []

  return (
    <div className="space-y-4">
      {/* Progress header */}
      <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-4">
        <div className="flex items-center gap-2 mb-3">
          <GitBranch size={16} className="text-[#c8a96e]" />
          <h3 className="text-sm font-semibold text-gray-200">Cascada Documental</h3>
          <Badge value={entityType.toUpperCase()} />
        </div>
        <div className="flex gap-6">
          <ProgressBar
            label="Documentos completados"
            current={progress?.completed ?? 0}
            total={progress?.total ?? 0}
          />
          <ProgressBar
            label="Gates superados"
            current={progress?.gates_passed ?? 0}
            total={progress?.gates_total ?? 0}
          />
        </div>
      </div>

      {/* Level legend */}
      <div className="flex flex-wrap gap-2">
        {Object.entries(LEVEL_LABELS).map(([lvl, label]) => (
          <span
            key={lvl}
            className={`text-[10px] px-2 py-0.5 rounded border-l-2 ${LEVEL_COLORS[Number(lvl)]} bg-gray-800/50 border border-gray-700/50 text-gray-500 dark:text-gray-400`}
          >
            L{lvl}: {label}
          </span>
        ))}
      </div>

      {/* Tree */}
      <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-4 space-y-1">
        {flatDocs.length === 0 ? (
          <p className="text-center text-sm text-gray-600 dark:text-gray-300 py-4">Sin documentos en la cascada</p>
        ) : (
          flatDocs.map(doc => <TreeNode key={doc.id} doc={doc} />)
        )}
      </div>
    </div>
  )
}
