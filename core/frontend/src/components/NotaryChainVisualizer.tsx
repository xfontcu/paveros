/**
 * NotaryChainVisualizer — Visualización de la cadena de hash del notario RFC 3161
 * Muestra el encadenamiento prev_hash → curr_hash con indicadores de integridad.
 * Sprint 3 ERS Fractal 4.0
 */
import { useState } from 'react'
import { Shield, ShieldAlert, Link, ChevronDown, ChevronRight, Copy } from 'lucide-react'

export interface NotaryValidation {
  id: string
  entity_type: string
  entity_id: string
  validation_type: string
  validation_result: string
  validation_method: string
  prev_hash: string | null
  curr_hash: string
  created_by: string
  created_at: string
  level_scope?: string
  scope_id?: string
}

interface NotaryChainVisualizerProps {
  validations: NotaryValidation[]
  chainStatus?: string
}

function resultColor(result: string): string {
  switch (result?.toUpperCase()) {
    case 'PASS':
      return 'text-green-600 bg-green-50 border-green-200'
    case 'FAIL':
      return 'text-red-600 bg-red-50 border-red-200'
    case 'WARNING':
      return 'text-yellow-600 bg-yellow-50 border-yellow-200'
    default:
      return 'text-gray-600 bg-gray-50 border-gray-200'
  }
}

function truncHash(hash: string | null, len = 12): string {
  if (!hash) return '∅ (origen)'
  return `${hash.slice(0, len)}…${hash.slice(-4)}`
}

function ChainRow({ validation, idx }: { validation: NotaryValidation; idx: number }) {
  const [expanded, setExpanded] = useState(false)

  function copyHash(hash: string | null) {
    if (hash) navigator.clipboard.writeText(hash).catch(() => {})
  }

  return (
    <div className="border-b border-gray-100 last:border-0">
      {/* Fila principal */}
      <div
        role="button"
        tabIndex={0}
        onClick={() => setExpanded(v => !v)}
        onKeyDown={e => e.key === 'Enter' && setExpanded(v => !v)}
        className="flex items-center gap-3 px-4 py-2.5 hover:bg-gray-50 cursor-pointer text-sm"
      >
        {/* Índice */}
        <span className="text-xs text-gray-500 dark:text-gray-400 w-6 text-right shrink-0">#{idx + 1}</span>

        {/* Tipo entidad + validación */}
        <div className="flex-1 min-w-0">
          <span className="font-medium text-gray-800">{validation.entity_type}</span>
          <span className="text-gray-500 dark:text-gray-400 mx-1">/</span>
          <span className="text-gray-600">{validation.validation_type}</span>
        </div>

        {/* Resultado */}
        <span className={`px-2 py-0.5 rounded text-xs font-semibold border ${resultColor(validation.validation_result)}`}>
          {validation.validation_result}
        </span>

        {/* Enlace cadena */}
        <span className="flex items-center gap-1 text-xs text-blue-500 font-mono shrink-0">
          <Link size={11} />
          {truncHash(validation.curr_hash)}
        </span>

        {/* Expandir */}
        <span className="text-gray-500 dark:text-gray-400 shrink-0">
          {expanded ? <ChevronDown size={14} /> : <ChevronRight size={14} />}
        </span>
      </div>

      {/* Detalle expandido */}
      {expanded && (
        <div className="px-6 pb-3 bg-gray-50 text-xs text-gray-600 space-y-1.5">
          <div className="flex items-center gap-2">
            <span className="text-gray-500 dark:text-gray-400 w-20 shrink-0">prev_hash</span>
            <span className="font-mono bg-white border border-gray-200 rounded px-2 py-0.5 flex-1 truncate">
              {validation.prev_hash || '∅ (origen de cadena)'}
            </span>
            {validation.prev_hash && (
              <button
                onClick={() => copyHash(validation.prev_hash)}
                className="text-gray-500 dark:text-gray-400 hover:text-blue-500"
                title="Copiar hash"
              >
                <Copy size={12} />
              </button>
            )}
          </div>
          <div className="flex items-center gap-2">
            <span className="text-gray-500 dark:text-gray-400 w-20 shrink-0">curr_hash</span>
            <span className="font-mono bg-white border border-green-200 rounded px-2 py-0.5 flex-1 truncate text-green-700">
              {validation.curr_hash}
            </span>
            <button
              onClick={() => copyHash(validation.curr_hash)}
              className="text-gray-500 dark:text-gray-400 hover:text-blue-500"
              title="Copiar hash"
            >
              <Copy size={12} />
            </button>
          </div>
          <div className="flex gap-4 text-gray-500 dark:text-gray-400 pt-0.5">
            <span>Método: <span className="text-gray-600">{validation.validation_method}</span></span>
            <span>Por: <span className="text-gray-600">{validation.created_by.slice(0, 12)}</span></span>
            <span>
              {new Date(validation.created_at).toLocaleString('es-ES', {
                dateStyle: 'short',
                timeStyle: 'short',
              })}
            </span>
          </div>
        </div>
      )}
    </div>
  )
}

export default function NotaryChainVisualizer({
  validations,
  chainStatus,
}: NotaryChainVisualizerProps) {
  const isOk = chainStatus === 'CHAIN_INTEGRITY_OK'
  const isTamper = chainStatus === 'CHAIN_TAMPER_DETECTED'

  return (
    <div className="bg-white border border-gray-200 rounded-xl overflow-hidden">
      {/* Cabecera estado cadena */}
      {chainStatus && (
        <div
          className={`flex items-center gap-2 px-4 py-2.5 text-sm font-semibold border-b ${
            isOk
              ? 'bg-green-50 text-green-700 border-green-100'
              : isTamper
              ? 'bg-red-50 text-red-700 border-red-100'
              : 'bg-gray-50 text-gray-600 border-gray-100'
          }`}
        >
          {isOk ? <Shield size={16} /> : <ShieldAlert size={16} />}
          <span>
            {isOk
              ? 'Cadena de hash integra'
              : isTamper
              ? 'ADVERTENCIA: Manipulacion detectada en la cadena'
              : chainStatus}
          </span>
        </div>
      )}

      {/* Lista de entradas */}
      {validations.length === 0 ? (
        <div className="px-4 py-8 text-center text-sm text-gray-500 dark:text-gray-400">
          Sin validaciones registradas
        </div>
      ) : (
        <div>
          {validations.map((v, i) => (
            <ChainRow key={v.id} validation={v} idx={i} />
          ))}
        </div>
      )}
    </div>
  )
}
