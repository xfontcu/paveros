/**
 * IngenieriaChat.tsx — Chat RAG departamento Ingeniería (Caja 15)
 *
 * Página dedicada al chat conversacional sobre el corpus técnico de Ingeniería:
 *   - Biblias de departamento (MDCT, Aceros, Tratamientos, VISI, CAM)
 *   - Manuales máquinas, hojas técnicas materiales/recubrimientos
 *   - ADRs Ingeniería + planos publicados
 *
 * Arquitectura:
 *   - Backend: endpoint /api/v1/ingenieria-chat/query (Sonnet AA)
 *   - Modelo: Ollama local en caja-ingenieria (ej. llama3.1:8b / qwen2.5:7b)
 *   - RAG: ChromaDB/Qdrant + nomic-embed-text → cita chunks fuente
 *
 * Constitución PaverOS §16 Caja 15 — Ingeniería compartida 3 empresas.
 * ADR-025 Enjambre Hub-Cajas (IA local por caja, propagada vía mesh).
 *
 * Auth: RequireAuth minLevel 2 + dept Ingeniería (filtrado backend).
 */
import { useCallback, useEffect, useMemo, useRef, useState } from 'react'
import {
  Send, Trash2, RefreshCw, AlertCircle, CheckCircle2, XCircle,
  Bot, User as UserIcon, FileText, ChevronDown, ChevronRight, Clock,
  Database, Cpu, Sparkles,
} from 'lucide-react'
import { clsx } from 'clsx'
import { Card } from '../../components/ui'
import { useAuth } from '../../contexts/AuthContext'
import {
  llmService,
  classifyLlmError,
  type ChatResponse,
  type ChatSource,
  type LlmHealthStatus,
  type ChatStats,
} from '../../services/llmService'

// ─── Tipos locales ─────────────────────────────────────────────────────────

interface ChatMessage {
  id: string
  role: 'user' | 'assistant'
  content: string
  timestamp: Date
  // Solo para assistant
  sources?: ChatSource[]
  model?: string
  msTotal?: number
}

// ─── Helpers ───────────────────────────────────────────────────────────────

function fmtBytes(bytes: number): string {
  if (bytes < 1024) return `${bytes} B`
  if (bytes < 1024 * 1024) return `${(bytes / 1024).toFixed(1)} KB`
  if (bytes < 1024 * 1024 * 1024) return `${(bytes / (1024 * 1024)).toFixed(1)} MB`
  return `${(bytes / (1024 * 1024 * 1024)).toFixed(2)} GB`
}

function fmtRelative(d: string | null | undefined): string {
  if (!d) return '-'
  try {
    const diff = Date.now() - new Date(d).getTime()
    const mins = Math.floor(diff / 60000)
    if (mins < 1) return 'ahora'
    if (mins < 60) return `hace ${mins}m`
    const hours = Math.floor(mins / 60)
    if (hours < 24) return `hace ${hours}h`
    return `hace ${Math.floor(hours / 24)}d`
  } catch {
    return d
  }
}

function fmtMs(ms: number): string {
  if (ms < 1000) return `${ms} ms`
  return `${(ms / 1000).toFixed(2)} s`
}

function genId(): string {
  return `${Date.now()}-${Math.random().toString(36).slice(2, 9)}`
}

// ─── Renderer markdown muy básico ──────────────────────────────────────────
// Sin librería externa para no añadir dependencia. Solo respeta saltos de línea
// y bloques ``` ``` y `inline`. Suficiente para respuestas de LLM en es.

function MarkdownLite({ text }: { text: string }) {
  // Split por bloques de código triple backtick
  const blocks = useMemo(() => {
    const parts: { type: 'code' | 'text'; content: string }[] = []
    const regex = /```([\s\S]*?)```/g
    let lastIdx = 0
    let m: RegExpExecArray | null
    while ((m = regex.exec(text)) !== null) {
      if (m.index > lastIdx) parts.push({ type: 'text', content: text.slice(lastIdx, m.index) })
      parts.push({ type: 'code', content: m[1].trim() })
      lastIdx = regex.lastIndex
    }
    if (lastIdx < text.length) parts.push({ type: 'text', content: text.slice(lastIdx) })
    return parts
  }, [text])

  return (
    <div className="space-y-2">
      {blocks.map((b, i) =>
        b.type === 'code' ? (
          <pre
            key={i}
            className="bg-gray-900 text-green-300 text-xs rounded-md p-3 overflow-x-auto font-mono"
          >
            <code>{b.content}</code>
          </pre>
        ) : (
          <div key={i} className="whitespace-pre-wrap leading-relaxed text-sm">
            {renderInline(b.content)}
          </div>
        ),
      )}
    </div>
  )
}

function renderInline(text: string): React.ReactNode {
  // Resalta `inline code` con span monoespaciado
  const parts = text.split(/(`[^`]+`)/g)
  return parts.map((p, i) => {
    if (p.startsWith('`') && p.endsWith('`')) {
      return (
        <code
          key={i}
          className="bg-gray-100 dark:bg-dark-elevated px-1.5 py-0.5 rounded text-xs font-mono text-purple-700 dark:text-purple-300"
        >
          {p.slice(1, -1)}
        </code>
      )
    }
    return <span key={i}>{p}</span>
  })
}

// ─── Subcomponente: badge health LLM ───────────────────────────────────────

function HealthBadge({ health, loading }: { health: LlmHealthStatus | null; loading: boolean }) {
  if (loading) {
    return (
      <span className="inline-flex items-center gap-1.5 px-2.5 py-1 text-xs bg-gray-100 dark:bg-dark-elevated text-gray-600 dark:text-gray-300 rounded-full border border-gray-200 dark:border-dark-border">
        <RefreshCw size={11} className="animate-spin" />
        Comprobando...
      </span>
    )
  }
  if (!health) {
    return (
      <span className="inline-flex items-center gap-1.5 px-2.5 py-1 text-xs bg-gray-100 dark:bg-dark-elevated text-gray-600 dark:text-gray-300 rounded-full border border-gray-200 dark:border-dark-border">
        <AlertCircle size={11} />
        Sin estado
      </span>
    )
  }
  if (health.ok) {
    return (
      <span className="inline-flex items-center gap-1.5 px-2.5 py-1 text-xs bg-green-50 dark:bg-green-900/20 text-green-700 dark:text-green-300 rounded-full border border-green-200 dark:border-green-800">
        <CheckCircle2 size={11} />
        LLM online {health.model && <span className="font-mono opacity-70">· {health.model}</span>}
      </span>
    )
  }
  return (
    <span className="inline-flex items-center gap-1.5 px-2.5 py-1 text-xs bg-red-50 dark:bg-red-900/20 text-red-700 dark:text-red-300 rounded-full border border-red-200 dark:border-red-800">
      <XCircle size={11} />
      LLM offline
    </span>
  )
}

// ─── Subcomponente: bubble mensaje ─────────────────────────────────────────

function MessageBubble({ msg }: { msg: ChatMessage }) {
  const [sourcesOpen, setSourcesOpen] = useState(false)
  const isUser = msg.role === 'user'

  return (
    <div className={clsx('flex gap-3', isUser ? 'justify-end' : 'justify-start')}>
      {!isUser && (
        <div className="flex-shrink-0 w-8 h-8 rounded-full bg-purple-100 dark:bg-purple-900/30 flex items-center justify-center">
          <Bot size={16} className="text-purple-600 dark:text-purple-300" />
        </div>
      )}
      <div
        className={clsx(
          'max-w-[80%] rounded-xl px-4 py-3 shadow-sm',
          isUser
            ? 'bg-steel-blue text-white rounded-br-sm'
            : 'bg-white dark:bg-dark-surface border border-gray-200 dark:border-dark-border text-gray-800 dark:text-dark-text rounded-bl-sm',
        )}
      >
        {isUser ? (
          <div className="whitespace-pre-wrap text-sm leading-relaxed">{msg.content}</div>
        ) : (
          <>
            <MarkdownLite text={msg.content} />

            {/* Metadatos: modelo + latencia */}
            {(msg.model || msg.msTotal != null) && (
              <div className="mt-3 pt-2 border-t border-gray-100 dark:border-dark-border flex items-center gap-3 text-xs text-gray-500 dark:text-gray-400 flex-wrap">
                {msg.model && (
                  <span className="inline-flex items-center gap-1">
                    <Cpu size={11} />
                    <span className="font-mono">{msg.model}</span>
                  </span>
                )}
                {msg.msTotal != null && (
                  <span className="inline-flex items-center gap-1">
                    <Clock size={11} />
                    {fmtMs(msg.msTotal)}
                  </span>
                )}
              </div>
            )}

            {/* Fuentes citadas (collapsible) */}
            {msg.sources && msg.sources.length > 0 && (
              <div className="mt-3">
                <button
                  onClick={() => setSourcesOpen((v) => !v)}
                  className="inline-flex items-center gap-1.5 text-xs text-purple-700 dark:text-purple-300 hover:underline"
                >
                  {sourcesOpen ? <ChevronDown size={12} /> : <ChevronRight size={12} />}
                  <FileText size={11} />
                  {msg.sources.length} fuente{msg.sources.length === 1 ? '' : 's'} citada{msg.sources.length === 1 ? '' : 's'}
                </button>
                {sourcesOpen && (
                  <ul className="mt-2 space-y-1.5">
                    {msg.sources.map((s, idx) => (
                      <li
                        key={idx}
                        className="text-xs bg-gray-50 dark:bg-dark-elevated rounded p-2 border border-gray-200 dark:border-dark-border"
                      >
                        <div className="font-mono text-gray-700 dark:text-gray-300 break-all">
                          {s.sourcePath}
                        </div>
                        <div className="flex items-center gap-3 mt-1 text-gray-500 dark:text-gray-400">
                          <span>chunk #{s.chunkIdx}</span>
                          <span>
                            similarity <span className="font-semibold">{(s.similarity * 100).toFixed(1)}%</span>
                          </span>
                        </div>
                      </li>
                    ))}
                  </ul>
                )}
              </div>
            )}
          </>
        )}
        <div
          className={clsx(
            'text-[10px] mt-1 opacity-60',
            isUser ? 'text-white text-right' : 'text-gray-500 dark:text-gray-400',
          )}
        >
          {msg.timestamp.toLocaleTimeString('es-ES', { hour: '2-digit', minute: '2-digit' })}
        </div>
      </div>
      {isUser && (
        <div className="flex-shrink-0 w-8 h-8 rounded-full bg-steel-blue/10 dark:bg-steel-blue-dark/20 flex items-center justify-center">
          <UserIcon size={16} className="text-steel-blue dark:text-steel-blue-dark" />
        </div>
      )}
    </div>
  )
}

// ─── Componente principal ──────────────────────────────────────────────────

export default function IngenieriaChat() {
  const { user } = useAuth()

  const [input, setInput] = useState('')
  const [messages, setMessages] = useState<ChatMessage[]>([])
  const [sending, setSending] = useState(false)
  const [error, setError] = useState<string | null>(null)

  const [health, setHealth] = useState<LlmHealthStatus | null>(null)
  const [healthLoading, setHealthLoading] = useState(true)

  const [stats, setStats] = useState<ChatStats | null>(null)
  const [statsLoading, setStatsLoading] = useState(true)

  const messagesEndRef = useRef<HTMLDivElement | null>(null)
  const textareaRef = useRef<HTMLTextAreaElement | null>(null)

  // ── Auto-scroll al fondo cuando llegan nuevos mensajes ──
  useEffect(() => {
    messagesEndRef.current?.scrollIntoView({ behavior: 'smooth' })
  }, [messages])

  // ── Carga inicial: health + stats ──
  const refreshHealth = useCallback(async () => {
    setHealthLoading(true)
    try {
      const h = await llmService.getLlmHealth()
      setHealth(h.ingenieriaChat)
    } catch {
      setHealth(null)
    } finally {
      setHealthLoading(false)
    }
  }, [])

  const refreshStats = useCallback(async () => {
    setStatsLoading(true)
    try {
      const s = await llmService.getChatStats()
      setStats(s)
    } catch {
      setStats(null)
    } finally {
      setStatsLoading(false)
    }
  }, [])

  useEffect(() => {
    refreshHealth()
    refreshStats()
  }, [refreshHealth, refreshStats])

  // ── Envío de pregunta ──
  const handleSend = useCallback(async () => {
    const text = input.trim()
    if (!text || sending) return

    const userMsg: ChatMessage = {
      id: genId(),
      role: 'user',
      content: text,
      timestamp: new Date(),
    }
    setMessages((prev) => [...prev, userMsg])
    setInput('')
    setSending(true)
    setError(null)

    try {
      const res: ChatResponse = await llmService.queryIngenieriaChat(text, 4)
      const botMsg: ChatMessage = {
        id: genId(),
        role: 'assistant',
        content: res.answer,
        timestamp: new Date(),
        sources: res.sources,
        model: res.model,
        msTotal: res.msTotal,
      }
      setMessages((prev) => [...prev, botMsg])
    } catch (e) {
      const info = classifyLlmError(e)
      setError(info.userMessage)
      // También insertamos un mensaje system para que el historial lo refleje
      const errMsg: ChatMessage = {
        id: genId(),
        role: 'assistant',
        content: `[ERROR] ${info.userMessage}`,
        timestamp: new Date(),
      }
      setMessages((prev) => [...prev, errMsg])
    } finally {
      setSending(false)
      // Focus de vuelta al textarea
      setTimeout(() => textareaRef.current?.focus(), 50)
    }
  }, [input, sending])

  // ── Atajos teclado: Ctrl+Enter envía, Enter solo nueva línea ──
  const handleKeyDown = (e: React.KeyboardEvent<HTMLTextAreaElement>) => {
    if (e.key === 'Enter' && (e.ctrlKey || e.metaKey)) {
      e.preventDefault()
      handleSend()
    }
  }

  const handleClear = () => {
    if (messages.length === 0) return
    if (window.confirm('¿Limpiar toda la conversación? Esta acción no es reversible.')) {
      setMessages([])
      setError(null)
    }
  }

  // ── Render ──
  return (
    <div className="space-y-4 p-4 sm:p-6">
      {/* Header */}
      <div className="flex items-center justify-between flex-wrap gap-3">
        <div>
          <h1 className="text-2xl font-bold text-gray-900 dark:text-dark-text flex items-center gap-2">
            <Sparkles size={22} className="text-purple-600" />
            Chat IA Ingeniería
          </h1>
          <p className="text-sm text-gray-600 dark:text-gray-300 mt-0.5">
            Consulta el corpus técnico de Ingeniería (Biblias, MDCT, planos, ADRs).
            Conectado a la IA local de la Caja 15.
          </p>
        </div>
        <div className="flex items-center gap-2 flex-wrap">
          <HealthBadge health={health} loading={healthLoading} />
          <button
            onClick={refreshHealth}
            disabled={healthLoading}
            className="flex items-center gap-1.5 px-2.5 py-1 text-xs bg-white dark:bg-dark-surface border border-gray-300 dark:border-dark-border rounded-lg hover:bg-gray-50 dark:hover:bg-dark-elevated transition-colors disabled:opacity-50 text-gray-700 dark:text-dark-text"
          >
            <RefreshCw size={11} className={healthLoading ? 'animate-spin' : ''} />
            Reintentar health
          </button>
        </div>
      </div>

      {/* Error banner */}
      {error && (
        <div className="flex items-center justify-between gap-2 px-4 py-3 bg-red-50 dark:bg-red-900/20 border border-red-200 dark:border-red-800 rounded-lg text-sm text-red-700 dark:text-red-300">
          <div className="flex items-center gap-2">
            <AlertCircle size={16} />
            {error}
          </div>
          <button
            onClick={() => setError(null)}
            className="text-red-600 dark:text-red-400 hover:text-red-800 text-xs"
            aria-label="Cerrar error"
          >
            cerrar
          </button>
        </div>
      )}

      {/* Layout grid: chat + sidebar */}
      <div className="grid grid-cols-1 lg:grid-cols-[1fr_280px] gap-4">
        {/* Columna chat */}
        <Card variant="default" className="flex flex-col min-h-[60vh] max-h-[78vh]">
          {/* Lista mensajes */}
          <div className="flex-1 overflow-y-auto px-1 py-2 space-y-4">
            {messages.length === 0 ? (
              <div className="flex flex-col items-center justify-center h-full text-center py-12 px-4 text-gray-500 dark:text-gray-400">
                <Bot size={42} className="text-purple-300 dark:text-purple-700 mb-3" />
                <p className="text-sm font-medium">Sin mensajes todavía.</p>
                <p className="text-xs mt-1 max-w-xs">
                  Escribe una consulta sobre troqueles, aceros, recubrimientos, programas CAM,
                  ADRs o cualquier documento del corpus de Ingeniería.
                </p>
                <p className="text-xs mt-3 text-gray-400">
                  Ctrl+Enter para enviar · Enter para nueva línea
                </p>
              </div>
            ) : (
              messages.map((m) => <MessageBubble key={m.id} msg={m} />)
            )}
            {sending && (
              <div className="flex items-center gap-2 text-xs text-gray-500 dark:text-gray-400 px-2">
                <RefreshCw size={12} className="animate-spin" />
                Consultando IA local...
              </div>
            )}
            <div ref={messagesEndRef} />
          </div>

          {/* Input */}
          <div className="border-t border-gray-200 dark:border-dark-border pt-3 mt-2 space-y-2">
            <textarea
              ref={textareaRef}
              value={input}
              onChange={(e) => setInput(e.target.value)}
              onKeyDown={handleKeyDown}
              disabled={sending}
              rows={3}
              placeholder="Pregunta sobre Ingeniería... (Ctrl+Enter para enviar)"
              className="w-full rounded-lg border border-gray-300 dark:border-dark-border bg-white dark:bg-dark-surface text-gray-800 dark:text-dark-text px-3 py-2 text-sm focus:outline-none focus:border-steel-blue focus:ring-2 focus:ring-steel-blue/20 transition-colors resize-none disabled:opacity-50"
            />
            <div className="flex items-center justify-between">
              <span className="text-[11px] text-gray-500 dark:text-gray-400">
                {user?.email ? `Usuario: ${user.email}` : 'Sesión sin autenticar'}
              </span>
              <div className="flex items-center gap-2">
                <button
                  onClick={handleClear}
                  disabled={sending || messages.length === 0}
                  className="inline-flex items-center gap-1.5 px-3 py-1.5 text-xs bg-white dark:bg-dark-surface border border-gray-300 dark:border-dark-border rounded-lg hover:bg-gray-50 dark:hover:bg-dark-elevated transition-colors disabled:opacity-50 text-gray-700 dark:text-dark-text"
                >
                  <Trash2 size={12} />
                  Limpiar conversación
                </button>
                <button
                  onClick={handleSend}
                  disabled={sending || !input.trim()}
                  className="inline-flex items-center gap-1.5 px-4 py-1.5 text-xs bg-steel-blue text-white rounded-lg hover:bg-steel-accent transition-colors disabled:opacity-50 disabled:cursor-not-allowed"
                >
                  {sending ? <RefreshCw size={12} className="animate-spin" /> : <Send size={12} />}
                  {sending ? 'Enviando...' : 'Enviar'}
                </button>
              </div>
            </div>
          </div>
        </Card>

        {/* Sidebar stats */}
        <div className="space-y-3">
          <Card
            title="Estado corpus"
            icon={<Database size={16} />}
            variant="default"
          >
            {statsLoading ? (
              <div className="flex items-center gap-2 text-xs text-gray-500 dark:text-gray-400 py-2">
                <RefreshCw size={12} className="animate-spin" />
                Cargando estadísticas...
              </div>
            ) : stats ? (
              <dl className="space-y-2 text-sm">
                <div className="flex justify-between gap-2">
                  <dt className="text-gray-600 dark:text-gray-400">Chunks indexados</dt>
                  <dd className="font-mono font-semibold text-gray-900 dark:text-dark-text">
                    {stats.chunksIndexed.toLocaleString('es-ES')}
                  </dd>
                </div>
                <div className="flex justify-between gap-2">
                  <dt className="text-gray-600 dark:text-gray-400">Tamaño DB</dt>
                  <dd className="font-mono text-gray-900 dark:text-dark-text">
                    {fmtBytes(stats.dbSizeBytes)}
                  </dd>
                </div>
                <div className="flex justify-between gap-2">
                  <dt className="text-gray-600 dark:text-gray-400">Colecciones</dt>
                  <dd className="font-mono text-gray-900 dark:text-dark-text">
                    {stats.collectionCount}
                  </dd>
                </div>
                <div className="flex justify-between gap-2">
                  <dt className="text-gray-600 dark:text-gray-400">Modelo embed</dt>
                  <dd className="font-mono text-xs text-gray-700 dark:text-gray-300 truncate" title={stats.embeddingModel}>
                    {stats.embeddingModel}
                  </dd>
                </div>
                <div className="flex justify-between gap-2 pt-2 border-t border-gray-200 dark:border-dark-border">
                  <dt className="text-gray-600 dark:text-gray-400">Último indexado</dt>
                  <dd className="text-xs text-gray-700 dark:text-gray-300">
                    {fmtRelative(stats.lastIndexedAt)}
                  </dd>
                </div>
              </dl>
            ) : (
              <p className="text-xs text-gray-500 dark:text-gray-400 py-2">
                Stats no disponibles. ¿Servicio activo?
              </p>
            )}
            <button
              onClick={refreshStats}
              disabled={statsLoading}
              className="mt-3 w-full inline-flex items-center justify-center gap-1.5 px-2.5 py-1.5 text-xs bg-white dark:bg-dark-surface border border-gray-300 dark:border-dark-border rounded-lg hover:bg-gray-50 dark:hover:bg-dark-elevated transition-colors disabled:opacity-50 text-gray-700 dark:text-dark-text"
            >
              <RefreshCw size={11} className={statsLoading ? 'animate-spin' : ''} />
              Actualizar
            </button>
          </Card>

          <Card title="Ayuda" icon={<Sparkles size={16} />} variant="outlined">
            <ul className="text-xs space-y-1.5 text-gray-600 dark:text-gray-400 list-disc pl-4">
              <li>Sé específico (citar troquel, material, ADR si aplica).</li>
              <li>Pregunta en castellano o inglés indistintamente.</li>
              <li>Las fuentes citadas son enlaces internos al corpus.</li>
              <li>Si la IA tarda &gt; 30s, reformula más corto.</li>
            </ul>
          </Card>
        </div>
      </div>
    </div>
  )
}
