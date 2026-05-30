/**
 * SqlSandboxPanel - AiItChat
 * Right sidebar for SQL preview, approval, execution, and commit/rollback.
 * Shows generated SQL with syntax-highlighted <pre>, risk badge,
 * preview results table, and action buttons gated by security level.
 */
import { useState } from 'react'
import {
  Play, Check, X, Database, Shield, AlertTriangle,
  Table2, ChevronDown, ChevronRight, RotateCcw, CheckCircle2,
  Loader2, XCircle, Copy, CheckCheck,
} from 'lucide-react'
import { usePermissions } from '../../hooks/usePermissions'
import {
  usePreviewSql, useApproveSql, useExecuteSql, useCommitSql, useRollbackSql,
  type SqlGeneration,
} from '../../hooks/useAiApi'

interface Props {
  sqlData: SqlGeneration | null
  onUpdate?: (updated: SqlGeneration) => void
  onClose?: () => void
}

const riskColors: Record<string, { bg: string; text: string; border: string }> = {
  low:      { bg: 'bg-green-900/40',  text: 'text-green-400',  border: 'border-green-700' },
  medium:   { bg: 'bg-yellow-900/40', text: 'text-yellow-400', border: 'border-yellow-700' },
  high:     { bg: 'bg-orange-900/40', text: 'text-orange-400', border: 'border-orange-700' },
  critical: { bg: 'bg-red-900/40',    text: 'text-red-400',    border: 'border-red-700' },
}

export default function SqlSandboxPanel({ sqlData, onUpdate, onClose }: Props) {
  const { securityLevel } = usePermissions()
  const [previewExpanded, setPreviewExpanded] = useState(true)
  const [copied, setCopied] = useState(false)

  const previewMutation = usePreviewSql()
  const approveMutation = useApproveSql()
  const executeMutation = useExecuteSql()
  const commitMutation = useCommitSql()
  const rollbackMutation = useRollbackSql()

  const isLoading =
    previewMutation.isPending || approveMutation.isPending ||
    executeMutation.isPending || commitMutation.isPending || rollbackMutation.isPending

  if (!sqlData) {
    return (
      <div className="h-full flex flex-col items-center justify-center text-gray-600 dark:text-gray-300 p-6">
        <Database size={40} className="mb-3 opacity-30" />
        <p className="text-sm text-center">Seleccióna un mensaje con SQL o genera una consulta para abrir el sandbox.</p>
      </div>
    )
  }

  const risk = riskColors[sqlData.risk_level] || riskColors.low

  const handleAction = async (
    mutation: typeof previewMutation,
    id: number,
  ) => {
    try {
      const result = await mutation.mutateAsync(id)
      onUpdate?.(result as SqlGeneration)
    } catch {
      // error handled by mutation state
    }
  }

  const handleCopy = () => {
    navigator.clipboard.writeText(sqlData.sql)
    setCopied(true)
    setTimeout(() => setCopied(false), 2000)
  }

  return (
    <div className="h-full flex flex-col bg-gray-900 border-l border-gray-700">
      {/* Header */}
      <div className="flex items-center justify-between px-4 py-3 border-b border-gray-700">
        <div className="flex items-center gap-2">
          <Database size={16} className="text-amber-400" />
          <span className="text-sm font-semibold text-white">SQL Sandbox</span>
        </div>
        {onClose && (
          <button onClick={onClose} className="text-gray-500 dark:text-gray-400 hover:text-white transition-colors" aria-label="Cerrar">
            <X size={16} />
          </button>
        )}
      </div>

      <div className="flex-1 overflow-y-auto p-4 space-y-4">
        {/* Risk badge */}
        <div className={`inline-flex items-center gap-1.5 px-2.5 py-1 rounded-full text-xs font-medium border ${risk.bg} ${risk.text} ${risk.border}`}>
          {sqlData.risk_level === 'critical' ? <AlertTriangle size={12} /> : <Shield size={12} />}
          Riesgo: {sqlData.risk_level.toUpperCase()}
        </div>

        {/* Explanation */}
        {sqlData.explanation && (
          <p className="text-xs text-gray-500 dark:text-gray-400 leading-relaxed">{sqlData.explanation}</p>
        )}

        {/* SQL code */}
        <div className="relative">
          <button
            onClick={handleCopy}
            className="absolute top-2 right-2 text-gray-600 dark:text-gray-300 hover:text-gray-300 transition-colors"
            title="Copiar SQL"
          >
            {copied ? <CheckCheck size={14} className="text-green-400" /> : <Copy size={14} />}
          </button>
          <pre className="p-3 bg-gray-950 border border-gray-700 rounded-lg overflow-x-auto text-xs font-mono text-green-300 whitespace-pre-wrap leading-relaxed">
            {sqlData.sql}
          </pre>
        </div>

        {/* Status badges */}
        <div className="flex flex-wrap gap-2 text-xs">
          {sqlData.approved && (
            <span className="inline-flex items-center gap-1 px-2 py-0.5 bg-green-900/40 text-green-400 rounded-full border border-green-800">
              <CheckCircle2 size={10} /> Aprobado
              {sqlData.approved_by && <span className="opacity-60">por {sqlData.approved_by}</span>}
            </span>
          )}
          {sqlData.executed && (
            <span className="inline-flex items-center gap-1 px-2 py-0.5 bg-blue-900/40 text-blue-400 rounded-full border border-blue-800">
              <Play size={10} /> Ejecutado
            </span>
          )}
          {sqlData.committed && (
            <span className="inline-flex items-center gap-1 px-2 py-0.5 bg-emerald-900/40 text-emerald-400 rounded-full border border-emerald-800">
              <Check size={10} /> Committed
            </span>
          )}
          {sqlData.rows_affected != null && (
            <span className="inline-flex items-center gap-1 px-2 py-0.5 bg-gray-800 text-gray-300 rounded-full border border-gray-700">
              <Table2 size={10} /> {sqlData.rows_affected} filas afectadas
            </span>
          )}
        </div>

        {/* Error */}
        {sqlData.error_message && (
          <div className="p-3 bg-red-900/30 border border-red-800 rounded-lg text-xs text-red-300 flex items-start gap-2">
            <XCircle size={14} className="mt-0.5 flex-shrink-0" />
            <span>{sqlData.error_message}</span>
          </div>
        )}

        {/* Preview results table */}
        {sqlData.preview_data && sqlData.preview_data.rows.length > 0 && (
          <div className="border border-gray-700 rounded-lg overflow-hidden">
            <button
              onClick={() => setPreviewExpanded(!previewExpanded)}
              className="w-full flex items-center justify-between px-3 py-2 bg-gray-800 text-xs text-gray-300 hover:bg-gray-750"
            >
              <span className="flex items-center gap-2">
                <Table2 size={12} className="text-amber-400" />
                Preview: {sqlData.preview_data.rows.length} filas
              </span>
              {previewExpanded ? <ChevronDown size={12} /> : <ChevronRight size={12} />}
            </button>
            {previewExpanded && (
              <div className="overflow-x-auto max-h-64">
                <table className="w-full text-[11px] font-mono">
                  <thead>
                    <tr className="bg-gray-900">
                      {sqlData.preview_data.columns.map(col => (
                        <th key={col} className="px-2 py-1 text-left text-amber-400 font-semibold border-b border-gray-700 whitespace-nowrap">
                          {col}
                        </th>
                      ))}
                    </tr>
                  </thead>
                  <tbody>
                    {sqlData.preview_data.rows.slice(0, 100).map((row, i) => (
                      <tr key={i} className={i % 2 === 0 ? 'bg-gray-900/50' : 'bg-gray-800/50'}>
                        {sqlData.preview_data!.columns.map(col => (
                          <td key={col} className="px-2 py-0.5 text-gray-300 border-b border-gray-800/50 whitespace-nowrap max-w-48 truncate">
                            {row[col] == null ? <span className="text-gray-600 italic">NULL</span> : String(row[col])}
                          </td>
                        ))}
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            )}
          </div>
        )}

        {/* Action buttons */}
        <div className="space-y-2 pt-2">
          {/* Preview */}
          {!sqlData.executed && (
            <button
              onClick={() => handleAction(previewMutation, sqlData.id)}
              disabled={isLoading}
              className="w-full flex items-center justify-center gap-2 px-3 py-2 bg-gray-800 hover:bg-gray-700 text-gray-200 rounded-lg text-sm font-medium transition-colors disabled:opacity-50"
            >
              {previewMutation.isPending ? <Loader2 size={14} className="animate-spin" /> : <Play size={14} />}
              Preview
            </button>
          )}

          {/* Approve (L4+) */}
          {!sqlData.approved && !sqlData.executed && securityLevel >= 4 && (
            <button
              onClick={() => handleAction(approveMutation, sqlData.id)}
              disabled={isLoading}
              className="w-full flex items-center justify-center gap-2 px-3 py-2 bg-amber-700 hover:bg-amber-600 text-white rounded-lg text-sm font-medium transition-colors disabled:opacity-50"
            >
              {approveMutation.isPending ? <Loader2 size={14} className="animate-spin" /> : <Check size={14} />}
              Aprobar
            </button>
          )}

          {/* Execute (L5, must be approved) */}
          {sqlData.approved && !sqlData.executed && securityLevel >= 5 && (
            <button
              onClick={() => handleAction(executeMutation, sqlData.id)}
              disabled={isLoading}
              className="w-full flex items-center justify-center gap-2 px-3 py-2 bg-red-700 hover:bg-red-600 text-white rounded-lg text-sm font-medium transition-colors disabled:opacity-50"
            >
              {executeMutation.isPending ? <Loader2 size={14} className="animate-spin" /> : <Database size={14} />}
              Ejecutar
            </button>
          )}

          {/* Commit / Rollback (post-execution) */}
          {sqlData.executed && !sqlData.committed && !sqlData.error_message && (
            <div className="grid grid-cols-2 gap-2">
              <button
                onClick={() => handleAction(commitMutation, sqlData.id)}
                disabled={isLoading}
                className="flex items-center justify-center gap-1.5 px-3 py-2 bg-green-700 hover:bg-green-600 text-white rounded-lg text-sm font-medium transition-colors disabled:opacity-50"
              >
                {commitMutation.isPending ? <Loader2 size={14} className="animate-spin" /> : <CheckCircle2 size={14} />}
                Commit
              </button>
              <button
                onClick={() => handleAction(rollbackMutation, sqlData.id)}
                disabled={isLoading}
                className="flex items-center justify-center gap-1.5 px-3 py-2 bg-orange-700 hover:bg-orange-600 text-white rounded-lg text-sm font-medium transition-colors disabled:opacity-50"
              >
                {rollbackMutation.isPending ? <Loader2 size={14} className="animate-spin" /> : <RotateCcw size={14} />}
                Rollback
              </button>
            </div>
          )}
        </div>

        {/* Permission note */}
        {securityLevel < 4 && !sqlData.approved && !sqlData.executed && (
          <p className="text-[10px] text-gray-600 dark:text-gray-300 text-center mt-2">
            Se requiere nivel 4+ para aprobar y nivel 5 para ejecutar.
          </p>
        )}
      </div>
    </div>
  )
}
