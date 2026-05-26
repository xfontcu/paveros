/**
 * AiDbAdmin - PaverBD
 * Interfaz dedicada para hablar con la IA 32B (qwen2.5-coder:32b)
 * que puede analizar y modificar la base de datos.
 * Solo accesible nivel 3+. Ejecución de modificaciónes nivel 5.
 */
import { useState, useRef, useEffect, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import {
  Brain, Send, Loader2, Database, Play, Check, X, AlertTriangle,
  Table2, Trash2, Terminal, ChevronDown, ChevronRight,
  Shield, Zap, Clock, Copy, CheckCircle,
} from 'lucide-react'
import api from '../services/api'
import clsx from 'clsx'

interface SqlBlock {
  sql: string
  success?: boolean
  blocked?: boolean
  requires_confirmation?: boolean
  type?: string
  reason?: string
  columns?: string[]
  data?: Record<string, unknown>[]
  rows_count?: number
  execution_time_ms?: number
  error?: string
}

interface ChatMessage {
  role: 'user' | 'assistant' | 'system'
  content: string
  sql_blocks?: SqlBlock[]
  auto_executed?: SqlBlock[]
  timestamp?: string
}

interface DbContext {
  context: string
  tables_count: number
  model: string
}

function SqlResultTable({ block }: { block: SqlBlock }) {
  const [expanded, setExpanded] = useState(true)
  if (!block.data || block.data.length === 0) return null

  return (
    <div className="mt-2 border border-gray-700 rounded-lg overflow-hidden">
      <button
        onClick={() => setExpanded(!expanded)}
        className="w-full flex items-center justify-between px-3 py-1.5 bg-gray-800 text-xs text-gray-300 hover:bg-gray-700"
      >
        <span className="flex items-center gap-2">
          <Table2 size={12} className="text-[#c8a96e]" />
          {block.rows_count} fila{block.rows_count !== 1 ? 's' : ''} &middot; {block.execution_time_ms}ms
        </span>
        {expanded ? <ChevronDown size={12} /> : <ChevronRight size={12} />}
      </button>
      {expanded && (
        <div className="overflow-x-auto max-h-64">
          <table className="w-full text-[10px] font-mono">
            <thead>
              <tr className="bg-gray-900">
                {block.columns?.map(col => (
                  <th key={col} className="px-2 py-1 text-left text-[#c8a96e] font-semibold border-b border-gray-700 whitespace-nowrap">
                    {col}
                  </th>
                ))}
              </tr>
            </thead>
            <tbody>
              {block.data.slice(0, 50).map((row, i) => (
                <tr key={i} className={i % 2 === 0 ? 'bg-gray-900/50' : 'bg-gray-800/50'}>
                  {block.columns?.map(col => (
                    <td key={col} className="px-2 py-0.5 text-gray-300 border-b border-gray-800/50 whitespace-nowrap max-w-48 truncate">
                      {row[col] == null ? <span className="text-gray-600 italic">NULL</span> : String(row[col])}
                    </td>
                  ))}
                </tr>
              ))}
            </tbody>
          </table>
          {(block.rows_count ?? 0) > 50 && (
            <div className="px-3 py-1 bg-gray-900 text-[10px] text-gray-500 text-center">
              Mostrando 50 de {block.rows_count} filas
            </div>
          )}
        </div>
      )}
    </div>
  )
}

function SqlBlockView({ block, onExecute }: { block: SqlBlock; onExecute: (sql: string) => void }) {
  const { t } = useTranslation()
  const [copied, setCopied] = useState(false)

  const handleCopy = () => {
    navigator.clipboard.writeText(block.sql)
    setCopied(true)
    setTimeout(() => setCopied(false), 2000)
  }

  return (
    <div className="mt-2 rounded-lg border border-gray-700 overflow-hidden">
      {/* SQL header */}
      <div className="flex items-center justify-between px-3 py-1.5 bg-gray-800">
        <span className="text-[10px] font-mono text-[#c8a96e] uppercase font-bold">
          {block.type || 'SQL'}
        </span>
        <div className="flex items-center gap-1">
          <button onClick={handleCopy} className="p-1 hover:bg-gray-700 rounded" title={t('aiDbAdmin.copyTitle')}>
            {copied ? <CheckCircle size={12} className="text-green-400" /> : <Copy size={12} className="text-gray-400" />}
          </button>
          {block.requires_confirmation && (
            <button
              onClick={() => onExecute(block.sql)}
              className="flex items-center gap-1 px-2 py-0.5 bg-amber-600 hover:bg-amber-500 rounded text-[10px] text-white font-bold"
            >
              <Play size={10} /> Ejecutar
            </button>
          )}
          {block.blocked && (
            <span className="flex items-center gap-1 px-2 py-0.5 bg-red-600/20 rounded text-[10px] text-red-400 font-bold">
              <Shield size={10} /> BLOQUEADO
            </span>
          )}
          {block.success === true && (
            <span className="flex items-center gap-1 px-2 py-0.5 bg-green-600/20 rounded text-[10px] text-green-400">
              <Check size={10} /> OK {block.execution_time_ms}ms
            </span>
          )}
          {block.success === false && (
            <span className="flex items-center gap-1 px-2 py-0.5 bg-red-600/20 rounded text-[10px] text-red-400">
              <X size={10} /> Error
            </span>
          )}
        </div>
      </div>
      {/* SQL code */}
      <pre className="px-3 py-2 bg-gray-900 text-xs text-green-300 font-mono overflow-x-auto max-h-32 whitespace-pre-wrap">
        {block.sql}
      </pre>
      {/* Error */}
      {block.error && (
        <div className="px-3 py-1.5 bg-red-900/20 text-xs text-red-400 font-mono">
          {block.error}
        </div>
      )}
      {/* Result table */}
      {block.success && block.data && <SqlResultTable block={block} />}
    </div>
  )
}

function formatAiText(text: string): string {
  // Remove SQL blocks (they are rendered separately)
  return text.replace(/```sql[\s\S]*?```/gi, '').replace(/```[\s\S]*?```/g, '').trim()
}

export default function AiDbAdmin() {
  const { t } = useTranslation()
  const [messages, setMessages] = useState<ChatMessage[]>([])
  const [input, setInput] = useState('')
  const [sending, setSending] = useState(false)
  const [sessionId, setSessionId] = useState<string>('')
  const [dbContext, setDbContext] = useState<DbContext | null>(null)
  const [loadingCtx, setLoadingCtx] = useState(true)
  const [autoExec, setAutoExec] = useState(true)
  const chatEndRef = useRef<HTMLDivElement>(null)
  const inputRef = useRef<HTMLTextAreaElement>(null)

  // Cargar contexto BD
  useEffect(() => {
    api.get('/ai/db-admin/context').then(r => {
      setDbContext(r.data)
      setLoadingCtx(false)
    }).catch(() => setLoadingCtx(false))
  }, [])

  // Scroll al final
  useEffect(() => {
    chatEndRef.current?.scrollIntoView({ behavior: 'smooth' })
  }, [messages])

  const sendMessage = useCallback(async () => {
    const msg = input.trim()
    if (!msg || sending) return

    const userMsg: ChatMessage = {
      role: 'user', content: msg,
      timestamp: new Date().toISOString()
    }
    setMessages(prev => [...prev, userMsg])
    setInput('')
    setSending(true)

    try {
      const resp = await api.post('/ai/db-admin/chat', {
        message: msg,
        session_id: sessionId || undefined,
        auto_execute: autoExec,
      }, { timeout: 360000 })

      const data = resp.data
      if (!sessionId && data.session_id) setSessionId(data.session_id)

      const assistantMsg: ChatMessage = {
        role: 'assistant',
        content: data.response,
        sql_blocks: data.sql_blocks?.map((sql: string) => ({ sql })) || [],
        auto_executed: data.auto_executed || [],
        timestamp: new Date().toISOString(),
      }
      setMessages(prev => [...prev, assistantMsg])
    } catch (err: unknown) {
      const error = err as { response?: { data?: { detail?: string } } }
      setMessages(prev => [...prev, {
        role: 'assistant',
        content: `Error: ${error?.response?.data?.detail || t('aiDbAdmin.noSePudoConectar')}`,
        timestamp: new Date().toISOString(),
      }])
    }
    setSending(false)
    inputRef.current?.focus()
  }, [input, sending, sessionId, autoExec, t])

  const executeConfirmedSql = async (sql: string) => {
    if (!confirm(`¿Ejecutar este SQL contra la BD?\n\n${sql.substring(0, 200)}...`)) return

    try {
      const resp = await api.post('/ai/db-admin/execute', {
        session_id: sessionId,
        sql,
        confirm: true,
      })
      const result = resp.data
      const resultMsg: ChatMessage = {
        role: 'assistant',
        content: result.success
          ? `✅ SQL ejecutado correctamente. ${result.rows_affected} filas afectadas (${result.execution_time_ms}ms)`
          : `❌ Error: ${result.error}`,
        auto_executed: result.success && result.columns ? [{
          sql, success: true, columns: result.columns, data: result.data,
          rows_count: result.rows_affected, execution_time_ms: result.execution_time_ms,
        }] : undefined,
        timestamp: new Date().toISOString(),
      }
      setMessages(prev => [...prev, resultMsg])
    } catch (err: unknown) {
      const error = err as { response?: { data?: { detail?: string } } }
      setMessages(prev => [...prev, {
        role: 'assistant',
        content: `❌ Error ejecutando: ${error?.response?.data?.detail || t('aiDbAdmin.errorEjecutando')}`,
        timestamp: new Date().toISOString(),
      }])
    }
  }

  const clearSession = () => {
    if (sessionId) {
      api.delete(`/ai/db-admin/session/${sessionId}`).catch(() => { /* session cleanup - fire and forget */ })
    }
    setMessages([])
    setSessionId('')
  }

  const handleKeyDown = (e: React.KeyboardEvent) => {
    if (e.key === 'Enter' && !e.shiftKey) {
      e.preventDefault()
      sendMessage()
    }
  }

  return (
    <div className="h-[calc(100vh-120px)] flex flex-col">
      {/* ═══ Header ═══ */}
      <div className="bg-gradient-to-r from-gray-900 via-gray-800 to-gray-900 rounded-xl border border-[#c8a96e]/30 p-4 mb-4">
        <div className="flex items-center justify-between">
          <div className="flex items-center gap-3">
            <div className="w-12 h-12 bg-gradient-to-br from-[#c8a96e] to-amber-600 rounded-xl flex items-center justify-center shadow-lg shadow-[#c8a96e]/20">
              <Brain size={26} className="text-white" />
            </div>
            <div>
              <h1 className="text-lg font-bold text-gray-100 flex items-center gap-2">
                IA Administrador de BD
                <span className="text-[10px] bg-[#c8a96e]/20 text-[#c8a96e] px-2 py-0.5 rounded-full font-mono">
                  qwen2.5-coder:32b
                </span>
              </h1>
              <p className="text-xs text-gray-400">
                {loadingCtx ? t('aiDbAdmin.cargandoContexto') :
                  dbContext ? `${dbContext.tables_count} ${t('aiDbAdmin.tablasSchema')} cargados en contexto` : t('aiDbAdmin.sinContexto')}
                {sessionId && <span className="ml-2 text-gray-500">Session: {sessionId.slice(-8)}</span>}
              </p>
            </div>
          </div>
          <div className="flex items-center gap-2">
            {/* Auto-execute toggle */}
            <label className="flex items-center gap-1.5 cursor-pointer">
              <span className="text-[10px] text-gray-400">Auto SELECT</span>
              <div className="relative">
                <input
                  type="checkbox" checked={autoExec} onChange={e => setAutoExec(e.target.checked)}
                  className="sr-only"
                />
                <div className={clsx('w-8 h-4 rounded-full transition-colors', autoExec ? 'bg-[#c8a96e]' : 'bg-gray-600')}>
                  <div className={clsx('w-3 h-3 bg-white rounded-full transition-transform mt-0.5', autoExec ? 'translate-x-4.5 ml-0.5' : 'translate-x-0.5')} />
                </div>
              </div>
            </label>
            <button onClick={clearSession} className="p-2 hover:bg-gray-700 rounded-lg text-gray-400 hover:text-red-400 transition-colors" title={t('aiDbAdmin.nuevaSesion')} aria-label={t('aiDbAdmin.nuevaSesion')}>
              <Trash2 size={16} />
            </button>
          </div>
        </div>

        {/* Quick actions */}
        <div className="flex flex-wrap gap-2 mt-3">
          {[
            { label: t('aiDbAdmin.resumenBd'), msg: 'Dame un resumen completo de la base de datos: schemas, tablas con datos, tablas vacias y estado general.' },
            { label: t('aiDbAdmin.tablasVacias'), msg: 'Lista todas las tablas que tienen 0 registros, agrupadas por schema. Indica cuales deberian tener datos.' },
            { label: t('aiDbAdmin.ultimosCambios'), msg: 'Muestra los Últimos 20 registros del audit_ledger de maintenance para ver la actividad reciente.' },
            { label: t('aiDbAdmin.healthCheck'), msg: 'Ejecuta un health check: verifica integridad referencial, triggers rotos, indices fragmentados y espacio.' },
            { label: t('hardcoded.createTable'), msg: t('hardcoded.aiDbPrompt') },
          ].map(q => (
            <button
              key={q.label}
              onClick={() => { setInput(q.msg); setTimeout(() => sendMessage(), 100) }}
              className="px-2.5 py-1 bg-gray-700/50 hover:bg-gray-700 border border-gray-600/50 rounded-lg text-[10px] text-gray-300 hover:text-[#c8a96e] transition-colors"
            >
              <Zap size={10} className="inline mr-1" />{q.label}
            </button>
          ))}
        </div>
      </div>

      {/* ═══ Chat messages ═══ */}
      <div className="flex-1 overflow-y-auto bg-gray-50 dark:bg-gray-950 rounded-xl border border-gray-200 dark:border-gray-800 p-4 space-y-4">
        {messages.length === 0 && (
          <div className="flex flex-col items-center justify-center h-full text-center">
            <div className="w-20 h-20 bg-gradient-to-br from-[#c8a96e]/20 to-amber-600/10 rounded-2xl flex items-center justify-center mb-4">
              <Database size={36} className="text-[#c8a96e]" />
            </div>
            <h2 className="text-lg font-bold text-gray-700 dark:text-gray-300 mb-2">
              {t('aiDbAdmin.dbaInteligente')}
            </h2>
            <p className="text-sm text-gray-500 max-w-md">
              {t('aiDbAdmin.hablaConIa32b')}
            </p>
            <div className="flex items-center gap-4 mt-4 text-xs text-gray-400">
              <span className="flex items-center gap-1"><Terminal size={12} /> {t('aiDbAdmin.sqlServer2022')}</span>
              <span className="flex items-center gap-1"><Database size={12} /> {dbContext?.tables_count || '...'} {t('aiDbAdmin.tablasSchema')}</span>
              <span className="flex items-center gap-1"><Shield size={12} /> {t('aiDbAdmin.auditado')}</span>
            </div>
          </div>
        )}

        {messages.map((msg, i) => (
          <div key={i} className={clsx('flex', msg.role === 'user' ? 'justify-end' : 'justify-start')}>
            <div className={clsx(
              'max-w-[85%] rounded-xl px-4 py-3',
              msg.role === 'user'
                ? 'bg-[#c8a96e] text-white'
                : 'bg-white dark:bg-gray-900 border border-gray-200 dark:border-gray-700'
            )}>
              {/* Avatar */}
              <div className="flex items-center gap-2 mb-1">
                {msg.role === 'assistant' ? (
                  <Brain size={14} className="text-[#c8a96e]" />
                ) : (
                  <Terminal size={14} />
                )}
                <span className="text-[10px] font-bold uppercase opacity-60">
                  {msg.role === 'user' ? t('aiDbAdmin.tuAbr') : t('aiDbAdmin.ia32bAbr')}
                </span>
                {msg.timestamp && (
                  <span className="text-[9px] opacity-40 ml-auto">
                    {new Date(msg.timestamp).toLocaleTimeString('es-ES', { hour: '2-digit', minute: '2-digit' })}
                  </span>
                )}
              </div>

              {/* Content */}
              <div className={clsx(
                'text-sm whitespace-pre-wrap leading-relaxed',
                msg.role === 'assistant' ? 'text-gray-700 dark:text-gray-300' : ''
              )}>
                {formatAiText(msg.content)}
              </div>

              {/* SQL blocks from auto_executed */}
              {msg.auto_executed?.map((block, j) => (
                <SqlBlockView key={j} block={block} onExecute={executeConfirmedSql} />
              ))}
            </div>
          </div>
        ))}

        {sending && (
          <div className="flex justify-start">
            <div className="bg-white dark:bg-gray-900 border border-gray-200 dark:border-gray-700 rounded-xl px-4 py-3 flex items-center gap-2">
              <Loader2 size={16} className="text-[#c8a96e] animate-spin" />
              <span className="text-sm text-gray-500">{t('aiDbAdmin.ia32bPensando')}</span>
              <span className="text-[10px] text-gray-400">{t('aiDbAdmin.puedeItarSeg')}</span>
            </div>
          </div>
        )}

        <div ref={chatEndRef} />
      </div>

      {/* ═══ Input ═══ */}
      <div className="mt-3 flex gap-2">
        <textarea
          ref={inputRef}
          value={input}
          onChange={e => setInput(e.target.value)}
          onKeyDown={handleKeyDown}
          placeholder={t('aiDbAdmin.preguntaSobreLaBdPideConsultasSqlProponC')}
          rows={2}
          className="flex-1 border border-gray-300 dark:border-gray-700 rounded-xl px-4 py-3 text-sm
                     bg-white dark:bg-gray-900 text-gray-800 dark:text-gray-200
                     placeholder-gray-400 resize-none
                     focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/40 focus:border-[#c8a96e]"
        />
        <button
          onClick={sendMessage}
          disabled={!input.trim() || sending}
          className={clsx(
            'px-5 rounded-xl font-medium text-white transition-all',
            input.trim() && !sending
              ? 'bg-[#c8a96e] hover:bg-[#b89a5e] shadow-lg shadow-[#c8a96e]/20'
              : 'bg-gray-300 dark:bg-gray-700 cursor-not-allowed'
          )}
        >
          {sending ? <Loader2 size={20} className="animate-spin" /> : <Send size={20} />}
        </button>
      </div>

      {/* Footer */}
      <div className="flex items-center justify-between mt-2 text-[10px] text-gray-400">
        <span className="flex items-center gap-1">
          <AlertTriangle size={10} />
          {t('aiDbAdmin.modificacionesRequierenConfirmacion')}
        </span>
        <span className="flex items-center gap-1">
          <Clock size={10} />
          {t('aiDbAdmin.respuestasEnSegundos')}
        </span>
      </div>
    </div>
  )
}
