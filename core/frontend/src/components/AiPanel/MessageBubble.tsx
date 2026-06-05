/**
 * AiPanel - Message bubble rendering
 */
import { lazy, Suspense } from 'react'
import { clsx } from 'clsx'
import { useNavigate } from 'react-router-dom'
import {
  Bot, Sparkles, AlertCircle,
  Database, ChevronDown, ChevronUp, Paperclip,
  Code2, Table2, Clock, BarChart3,
  Zap, Files, BookOpen, GitBranch, ShieldAlert, ArrowRight,
} from 'lucide-react'
import type { Message } from './types'
import SpeakButton from '../SpeakButton'
import { toChartConfig } from '../../utils/typeAdapters'

const DynamicChart = lazy(() => import('../AiItChat/DynamicChart'))

interface MessageBubbleProps {
  msg: Message
  index: number
  expandedSources: Record<number, boolean>
  expandedSql: Record<number, boolean>
  toggleSources: (idx: number) => void
  toggleSql: (idx: number) => void
  setInput: (val: string) => void
  inputRef: React.RefObject<HTMLTextAreaElement | null>
}

export default function MessageBubble({
  msg, index, expandedSources, expandedSql,
  toggleSources, toggleSql, setInput, inputRef,
}: MessageBubbleProps) {
  const navigate = useNavigate()
  const i = index

  return (
    <div className={clsx('flex', msg.role === 'user' ? 'justify-end' : 'justify-start')}>
      <div className={clsx(
        'relative max-w-[90%] rounded-xl px-3 py-2 text-[12px]',
        msg.role === 'user'
          ? 'bg-slate-800 text-white rounded-br-sm'
          : msg.role === 'system'
          ? 'bg-red-50 text-red-600 border border-red-100 rounded-bl-sm'
          : 'bg-white border border-gray-100 text-gray-700 rounded-bl-sm shadow-sm'
      )}>
        {/* Icono reproducir audio — solo en respuestas assistant, top-right
            con fondo discreto para destacar sobre fondo blanco del bubble. */}
        {msg.role === 'assistant' && msg.content && msg.content.trim().length > 0 && (
          <SpeakButton
            variant="icon"
            size={14}
            text={msg.content}
            options={{ contextType: 'ai_chat', triggeredBy: 'assistant' }}
            className="absolute top-1.5 right-1.5 bg-gray-50 hover:bg-paver-gold/10 rounded-full p-1 shadow-sm border border-gray-200 transition-all"
          />
        )}
        {msg.role === 'user' && msg.fileName && (
          <div className="flex items-center gap-1 mb-1 text-white/70">
            {msg.fileCount && msg.fileCount > 1 ? <Files size={9} /> : <Paperclip size={9} />}
            <span className="text-[9px]">
              {msg.fileCount && msg.fileCount > 1
                ? `${msg.fileCount} archivos`
                : msg.fileName}
            </span>
          </div>
        )}
        {msg.role === 'assistant' && (
          <div className="flex items-center gap-1 mb-1">
            <Bot size={10} className="text-paver-gold" />
            <span className="text-[9px] text-paver-gold font-medium">
              {msg.sqlQuery
                ? 'IA + SQL'
                : msg.modelUsed
                ? msg.modelUsed.split(':')[0]
                : msg.sources && msg.sources.length > 0 ? 'IA + RAG' : 'IA PaverBD'}
            </span>
            {msg.latencyMs != null && msg.latencyMs > 0 && (
              <span className="text-[8px] text-gray-300 ml-1">
                ({(msg.latencyMs / 1000).toFixed(1)}s)
              </span>
            )}
            {msg.analysisDurationMs != null && msg.analysisDurationMs > 0 && !msg.latencyMs && (
              <span className="text-[8px] text-gray-300 ml-1">
                ({(msg.analysisDurationMs / 1000).toFixed(1)}s)
              </span>
            )}
            {msg.fromCache && (
              <span className="text-[8px] text-emerald-500 ml-1 flex items-center gap-0.5">
                <Zap size={7} />cache
              </span>
            )}
            {msg.dieNumber && (
              <span className="text-[8px] bg-blue-100 text-blue-700 px-1 rounded ml-1">
                {msg.dieNumber}
              </span>
            )}
          </div>
        )}
        {msg.role === 'system' && (
          <div className="flex items-center gap-1 mb-1">
            <AlertCircle size={10} />
            <span className="text-[9px] font-medium">Error</span>
          </div>
        )}
        <div className="whitespace-pre-wrap leading-relaxed">{msg.content}</div>

        {/* Dynamic Chart (si viene chart_config del backend) */}
        {msg.chartConfig && msg.role === 'assistant' && (
          <Suspense fallback={
            <div className="flex items-center gap-2 text-[10px] text-gray-500 dark:text-gray-400 my-2">
              <BarChart3 size={12} className="animate-pulse" /> Generando gráfico...
            </div>
          }>
            <DynamicChart
              config={toChartConfig(msg.chartConfig)}
              variant="light"
            />
          </Suspense>
        )}

        {msg.restrictedTopics && msg.restrictedTopics.length > 0 && (
          <div className="mt-1.5 pt-1.5 border-t border-gray-100">
            <div className="flex items-center gap-1 text-[9px] text-amber-600 font-medium">
              <AlertCircle size={9} />
              <span>Temas restringidos para tu perfil</span>
            </div>
          </div>
        )}

        {/* SQL Query collapsible section */}
        {msg.sqlQuery && (
          <div className="mt-1.5 pt-1.5 border-t border-gray-100">
            <button
              onClick={() => toggleSql(i)}
              className="flex items-center gap-1 text-[9px] text-blue-600 hover:text-blue-800 font-medium"
            >
              <Code2 size={9} />
              <span>Ver consulta SQL</span>
              {expandedSql[i] ? <ChevronUp size={9} /> : <ChevronDown size={9} />}
            </button>
            {expandedSql[i] && (
              <pre className="mt-1 p-1.5 bg-slate-50 border border-slate-200 rounded text-[9px] text-slate-700 overflow-x-auto whitespace-pre-wrap font-mono">
                {msg.sqlQuery}
              </pre>
            )}
          </div>
        )}

        {/* SQL Results table */}
        {msg.sqlResult?.success && msg.sqlResult.data && msg.sqlResult.data.length > 0 && (
          <div className="mt-1.5 pt-1.5 border-t border-gray-100">
            <div className="flex items-center gap-1 text-[9px] text-green-700 font-medium mb-1">
              <Table2 size={9} />
              <span>{msg.sqlResult.row_count} filas</span>
              <Clock size={8} className="ml-1 text-gray-500 dark:text-gray-400" />
              <span className="text-gray-500 dark:text-gray-400">{msg.sqlResult.execution_time_ms}ms</span>
            </div>
            <div className="overflow-x-auto max-h-40">
              <table className="text-[9px] border-collapse w-full">
                <thead>
                  <tr>
                    {msg.sqlResult.columns.map(col => (
                      <th key={col} className="px-1.5 py-0.5 bg-slate-100 border border-slate-200 text-left font-semibold text-slate-600 whitespace-nowrap">
                        {col}
                      </th>
                    ))}
                  </tr>
                </thead>
                <tbody>
                  {msg.sqlResult.data.slice(0, 15).map((row, ri) => (
                    <tr key={ri} className={ri % 2 === 0 ? 'bg-white' : 'bg-slate-50/50'}>
                      {msg.sqlResult!.columns.map(col => (
                        <td key={col} className="px-1.5 py-0.5 border border-slate-200 text-gray-600 whitespace-nowrap max-w-[120px] truncate">
                          {row[col] == null ? '-' : String(row[col])}
                        </td>
                      ))}
                    </tr>
                  ))}
                </tbody>
              </table>
              {msg.sqlResult.data.length > 15 && (
                <div className="text-[8px] text-gray-500 dark:text-gray-400 mt-0.5 text-center">
                  Mostrando 15 de {msg.sqlResult.row_count} filas
                </div>
              )}
            </div>
          </div>
        )}

        {msg.sources && msg.sources.length > 0 && (
          <div className="mt-1.5 pt-1.5 border-t border-gray-100">
            <button
              onClick={() => toggleSources(i)}
              className="flex items-center gap-1 text-[9px] text-slate-500 hover:text-slate-700 font-medium"
            >
              <Database size={9} />
              <span>Fuentes ({msg.sources.length})</span>
              {expandedSources[i] ? <ChevronUp size={9} /> : <ChevronDown size={9} />}
            </button>
            {expandedSources[i] && (
              <div className="mt-1 space-y-0.5">
                {msg.sources.map((src, si) => (
                  <div key={si} className="text-[9px] text-gray-500 dark:text-gray-400 pl-3 flex items-center gap-1">
                    <span className="w-1 h-1 rounded-full bg-slate-400/40 flex-shrink-0" />
                    {src}
                  </div>
                ))}
              </div>
            )}
          </div>
        )}

        {/* Permission denied warning */}
        {msg.permissionDenied && (
          <div className="mt-2 pt-2 border-t border-red-100">
            <div className="flex items-center gap-1.5 px-2.5 py-2 bg-red-50 border border-red-200 rounded-lg">
              <ShieldAlert size={14} className="text-red-500 flex-shrink-0" />
              <div className="text-[10px] text-red-700">
                <span className="font-semibold">Acceso denegado</span>
                <span className="text-red-500 ml-1">(requiere nivel {msg.permissionDenied.minLevel})</span>
              </div>
            </div>
          </div>
        )}

        {/* Smart suggestions for accessible pages */}
        {msg.smartSuggestions && msg.smartSuggestions.length > 0 && (
          <div className="mt-2 pt-2 border-t border-gray-100">
            <p className="text-[9px] text-gray-500 dark:text-gray-400 font-medium mb-1">Páginas relacionadas que puedes ver:</p>
            <div className="flex flex-wrap gap-1">
              {msg.smartSuggestions.map(s => (
                <button
                  key={s.route}
                  onClick={() => navigate(s.route)}
                  className="flex items-center gap-1 text-[9px] px-2 py-1 bg-paver-gold/5 border border-paver-gold/20 text-paver-gold rounded-md hover:bg-paver-gold/15 transition-colors font-medium"
                >
                  <ArrowRight size={8} />
                  {s.label}
                </button>
              ))}
            </div>
          </div>
        )}

        {/* Guided Action navigation button */}
        {msg.navigation && (
          <div className="mt-2 pt-2 border-t border-gray-100">
            <button
              onClick={() => navigate(msg.navigation!.route)}
              className="w-full flex items-center justify-center gap-2 px-3 py-2 bg-paver-gold/10 border border-paver-gold/30 text-paver-gold rounded-lg text-[11px] font-semibold hover:bg-paver-gold/20 transition-colors"
            >
              <Sparkles size={12} />
              Abrir {msg.navigation.label}
            </button>
          </div>
        )}

        {/* TUTORIAL card rendering */}
        {msg.intent === 'TUTORIAL' && msg.tutorial && (
          <div className="mt-2 pt-2 border-t border-blue-100">
            <div className="bg-blue-50 rounded-lg p-2.5 border border-blue-100">
              <div className="flex items-center gap-1.5 mb-2">
                <BookOpen size={12} className="text-blue-600" />
                <span className="text-[11px] font-bold text-blue-800">{msg.tutorial.title}</span>
              </div>
              <div className="space-y-2">
                {msg.tutorial.sections.map((sec, si) => (
                  <div key={si} className="bg-white rounded p-1.5 border border-blue-50">
                    <div className="text-[10px] font-semibold text-blue-700 mb-0.5">{sec.heading}</div>
                    <div className="text-[10px] text-gray-600 leading-relaxed">{sec.content}</div>
                  </div>
                ))}
              </div>
            </div>
            {msg.relatedTutorials && msg.relatedTutorials.length > 0 && (
              <div className="mt-1.5 flex flex-wrap gap-1">
                {msg.relatedTutorials.map(rt => (
                  <button
                    key={rt.key}
                    onClick={() => {
                      setInput(`tutorial ${rt.title.toLowerCase()}`)
                      setTimeout(() => inputRef.current?.form?.requestSubmit(), 50)
                    }}
                    className="text-[8px] px-1.5 py-0.5 bg-blue-50 text-blue-600 rounded border border-blue-100 hover:bg-blue-100 transition-colors"
                  >
                    {rt.title}
                  </button>
                ))}
              </div>
            )}
          </div>
        )}

        {/* SCHEMA_QUERY rendering */}
        {msg.intent === 'SCHEMA_QUERY' && msg.schemaData && (
          <div className="mt-2 pt-2 border-t border-purple-100">
            <div className="bg-purple-50 rounded-lg p-2.5 border border-purple-100">
              <div className="flex items-center gap-1.5 mb-2">
                <GitBranch size={12} className="text-purple-600" />
                <span className="text-[11px] font-bold text-purple-800">
                  Esquema: {msg.schemaData.table_pattern}
                </span>
              </div>
              {msg.schemaData.relationships.length > 0 && (
                <div className="mb-1.5">
                  <div className="text-[9px] font-semibold text-purple-700 mb-0.5">
                    Relaciones FK ({msg.schemaData.relationships.length})
                  </div>
                  <div className="max-h-24 overflow-y-auto space-y-0.5">
                    {msg.schemaData.relationships.slice(0, 15).map((r: Record<string, unknown>, ri: number) => (
                      <div key={ri} className="text-[8px] text-gray-600 bg-white rounded px-1.5 py-0.5 border border-purple-50 font-mono">
                        {String(r.source_table)}.{String(r.source_column)} → {String(r.target_table)}.{String(r.target_column)}
                      </div>
                    ))}
                  </div>
                </div>
              )}
            </div>
          </div>
        )}

        <div className={clsx(
          'text-[8px] mt-1',
          msg.role === 'user' ? 'text-white/40 text-right' : 'text-gray-300'
        )}>
          {msg.timestamp.toLocaleTimeString('es-ES', { hour: '2-digit', minute: '2-digit' })}
        </div>
      </div>
    </div>
  )
}
