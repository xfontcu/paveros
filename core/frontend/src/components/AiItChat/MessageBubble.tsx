/**
 * MessageBubble - AiItChat
 * Chat message bubble with markdown rendering, SQL code blocks, rating stars,
 * and "Open in Sandbox" button for SQL snippets.
 */
import { useState, lazy, Suspense } from 'react'
import { Star, Code2, Clock, BarChart3 } from 'lucide-react'
import type { AiMessage } from '../../hooks/useAiApi'
import { useRateAiMessage } from '../../hooks/useAiApi'
import { toChartConfig } from '../../utils/typeAdapters'

const DynamicChart = lazy(() => import('./DynamicChart'))

interface Props {
  message: AiMessage
  conversationId: number
  onOpenSql?: (sql: string, sqlId?: number) => void
  chartConfig?: Record<string, unknown>
}

/** Very simple markdown-to-JSX: handles ```code blocks```, **bold**, `inline code`, and newlines. */
function renderMarkdown(text: string): JSX.Element[] {
  const parts: JSX.Element[] = []
  const codeBlockRegex = /```(\w+)?\n([\s\S]*?)```/g
  let lastIndex = 0
  let match: RegExpExecArray | null
  let key = 0

  while ((match = codeBlockRegex.exec(text)) !== null) {
    // Text before code block
    if (match.index > lastIndex) {
      parts.push(
        <span key={key++}>{renderInline(text.slice(lastIndex, match.index))}</span>
      )
    }
    const lang = match[1] || ''
    const code = match[2]
    parts.push(
      <pre
        key={key++}
        className="my-2 p-3 bg-gray-950 border border-gray-700 rounded-lg overflow-x-auto text-xs font-mono text-green-300 whitespace-pre-wrap"
      >
        {lang && (
          <div className="text-[10px] text-gray-600 dark:text-gray-300 uppercase mb-1 select-none">{lang}</div>
        )}
        {code}
      </pre>
    )
    lastIndex = match.index + match[0].length
  }

  if (lastIndex < text.length) {
    parts.push(<span key={key++}>{renderInline(text.slice(lastIndex))}</span>)
  }

  return parts
}

function renderInline(text: string): JSX.Element[] {
  // Split by inline code, bold, and newlines
  const elements: JSX.Element[] = []
  const regex = /(`[^`]+`|\*\*[^*]+\*\*|\n)/g
  let lastIdx = 0
  let m: RegExpExecArray | null
  let k = 0

  while ((m = regex.exec(text)) !== null) {
    if (m.index > lastIdx) {
      elements.push(<span key={k++}>{text.slice(lastIdx, m.index)}</span>)
    }
    const token = m[0]
    if (token === '\n') {
      elements.push(<br key={k++} />)
    } else if (token.startsWith('`')) {
      elements.push(
        <code key={k++} className="px-1.5 py-0.5 bg-gray-800 text-amber-300 rounded text-xs font-mono">
          {token.slice(1, -1)}
        </code>
      )
    } else if (token.startsWith('**')) {
      elements.push(<strong key={k++} className="font-semibold">{token.slice(2, -2)}</strong>)
    }
    lastIdx = m.index + m[0].length
  }
  if (lastIdx < text.length) {
    elements.push(<span key={k++}>{text.slice(lastIdx)}</span>)
  }
  return elements
}

/** Extract SQL from message content (```sql blocks) */
function extractSql(content: string): string | null {
  const match = /```sql\n([\s\S]*?)```/.exec(content)
  return match ? match[1].trim() : null
}

export default function MessageBubble({ message, conversationId, onOpenSql, chartConfig }: Props) {
  const isUser = message.role === 'user'
  const isSystem = message.role === 'system'
  const [hoveredStar, setHoveredStar] = useState(0)
  const rateMutation = useRateAiMessage()
  const sql = message.sql_generated || extractSql(message.content)
  const time = message.created_at
    ? new Date(message.created_at).toLocaleTimeString('es-ES', { hour: '2-digit', minute: '2-digit' })
    : ''

  const handleRate = (rating: number) => {
    rateMutation.mutate({ messageId: message.id, rating, conversationId })
  }

  if (isSystem) {
    return (
      <div className="flex justify-center my-2">
        <div className="px-3 py-1 bg-gray-800/60 text-gray-500 dark:text-gray-400 text-xs rounded-full border border-gray-700">
          {message.content}
        </div>
      </div>
    )
  }

  return (
    <div className={`flex ${isUser ? 'justify-end' : 'justify-start'} mb-3 group`}>
      <div
        className={`max-w-[75%] rounded-2xl px-4 py-3 text-sm leading-relaxed ${
          isUser
            ? 'bg-amber-700/80 text-white rounded-br-md'
            : 'bg-gray-800 text-gray-100 border border-gray-700 rounded-bl-md'
        }`}
      >
        {/* Image attachment */}
        {message.image_url && (
          <div className="mb-2">
            <img
              src={message.image_url}
              alt="Adjunto"
              className="max-h-48 rounded-lg border border-gray-600 object-contain"
            />
          </div>
        )}

        {/* Content */}
        <div className="break-words">{renderMarkdown(message.content)}</div>

        {/* Dynamic Chart (si viene chart_config del backend) */}
        {chartConfig && !isUser && (
          <Suspense fallback={
            <div className="flex items-center gap-2 text-xs text-gray-500 dark:text-gray-400 my-2">
              <BarChart3 size={14} className="animate-pulse" /> Generando grafico...
            </div>
          }>
            <DynamicChart config={toChartConfig(chartConfig)} />
          </Suspense>
        )}

        {/* SQL + Open in Sandbox */}
        {sql && !isUser && onOpenSql && (
          <button
            onClick={() => onOpenSql(sql, message.sql_id ?? undefined)}
            className="mt-2 flex items-center gap-1.5 text-xs text-amber-400 hover:text-amber-300 transition-colors"
          >
            <Code2 size={12} />
            Abrir en Sandbox
          </button>
        )}

        {/* Footer: timestamp */}
        <div className={`flex items-center gap-2 mt-1.5 text-[10px] ${isUser ? 'text-amber-200/60' : 'text-gray-600 dark:text-gray-300'}`}>
          <Clock size={10} />
          {time}
          {message.model_id && !isUser && (
            <span className="ml-1 opacity-60">{message.model_id}</span>
          )}
        </div>

        {/* Rating stars (AI messages only) */}
        {!isUser && (
          <div className="flex items-center gap-0.5 mt-2 opacity-0 group-hover:opacity-100 transition-opacity">
            {[1, 2, 3, 4, 5].map(star => (
              <button
                key={star}
                onClick={() => handleRate(star)}
                onMouseEnter={() => setHoveredStar(star)}
                onMouseLeave={() => setHoveredStar(0)}
                className="p-0.5 transition-colors"
              >
                <Star
                  size={14}
                  className={
                    (hoveredStar >= star || (message.rating ?? 0) >= star)
                      ? 'fill-amber-400 text-amber-400'
                      : 'text-gray-600 hover:text-gray-400'
                  }
                />
              </button>
            ))}
          </div>
        )}
      </div>
    </div>
  )
}
