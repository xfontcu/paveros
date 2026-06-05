/**
 * ChatInput — Input multilinea + boton send para chat departamental.
 *
 * EXCEPCION CONSTITUCIONAL ZERO-TYPING (documentada):
 * El chat con la IA es la UNICA excepcion al principio Zero-Typing: para
 * preguntar a una IA tecnicamente es imprescindible escribir lenguaje natural.
 * Esta excepcion esta limitada al input de chat con IA local; el resto de
 * formularios operativos siguen Zero-Typing (dropdowns + maestros).
 *
 * @see feedback_zero_typing_constitutional.md (seccion "Excepciones limitadas")
 *
 * Caracteristicas:
 *  - Textarea autoresize hasta 200px
 *  - Enter envia, Shift+Enter nueva linea
 *  - Disabled cuando loading o offline
 *  - Placeholder configurable + locale
 *  - Boton send accesible (aria-label)
 *  - Contador de caracteres opcional
 */
import { useCallback, useEffect, useRef } from 'react'
import { useTranslation } from 'react-i18next'
import { Send, Loader2 } from 'lucide-react'

interface ChatInputProps {
  value: string
  onChange: (value: string) => void
  onSubmit: () => void
  loading?: boolean
  disabled?: boolean
  placeholder?: string
  maxLength?: number
  /** When true, autofocus textarea on mount (e.g. when tab becomes active). */
  autoFocus?: boolean
}

const MIN_HEIGHT = 40
const MAX_HEIGHT = 200

export default function ChatInput({
  value,
  onChange,
  onSubmit,
  loading = false,
  disabled = false,
  placeholder,
  maxLength = 4000,
  autoFocus = false,
}: ChatInputProps) {
  const { t } = useTranslation()
  const textareaRef = useRef<HTMLTextAreaElement>(null)

  // Autoresize textarea based on content
  useEffect(() => {
    const el = textareaRef.current
    if (!el) return
    el.style.height = 'auto'
    el.style.height = `${Math.min(Math.max(el.scrollHeight, MIN_HEIGHT), MAX_HEIGHT)}px`
  }, [value])

  // Initial focus
  useEffect(() => {
    if (autoFocus) {
      const t = setTimeout(() => textareaRef.current?.focus(), 100)
      return () => clearTimeout(t)
    }
  }, [autoFocus])

  const handleKeyDown = useCallback(
    (e: React.KeyboardEvent<HTMLTextAreaElement>) => {
      if (e.key === 'Enter' && !e.shiftKey) {
        e.preventDefault()
        if (!loading && !disabled && value.trim().length > 0) {
          onSubmit()
        }
      }
    },
    [loading, disabled, value, onSubmit],
  )

  const handleSubmit = useCallback(
    (e: React.FormEvent) => {
      e.preventDefault()
      if (loading || disabled || value.trim().length === 0) return
      onSubmit()
    },
    [loading, disabled, value, onSubmit],
  )

  const isOffline = disabled && !loading
  const canSend = !loading && !disabled && value.trim().length > 0
  const placeholderText =
    placeholder ??
    (isOffline ? t('deptChat.input.offlinePlaceholder') : t('deptChat.input.placeholder'))

  return (
    <form
      onSubmit={handleSubmit}
      className="flex-shrink-0 border-t border-gray-200 dark:border-gray-700 bg-white dark:bg-gray-900 px-3 py-2"
      data-testid="chat-input-form"
    >
      <div className="flex items-end gap-2">
        <textarea
          ref={textareaRef}
          value={value}
          onChange={(e) => onChange(e.target.value)}
          onKeyDown={handleKeyDown}
          placeholder={placeholderText}
          disabled={disabled || loading}
          rows={1}
          maxLength={maxLength}
          aria-label={t('deptChat.input.ariaLabel')}
          className="flex-1 resize-none text-[12px] border border-gray-300 dark:border-gray-600 rounded-lg px-3 py-2 bg-white dark:bg-gray-800 text-gray-800 dark:text-gray-100 placeholder:text-gray-400 focus:outline-none focus:ring-1 focus:ring-amber-500 focus:border-amber-500 disabled:bg-gray-50 dark:disabled:bg-gray-900 disabled:text-gray-400 overflow-y-auto leading-snug"
          style={{ minHeight: `${MIN_HEIGHT}px`, maxHeight: `${MAX_HEIGHT}px` }}
          data-testid="chat-input-textarea"
        />
        <button
          type="submit"
          disabled={!canSend}
          aria-label={t('deptChat.input.sendAria')}
          title={t('deptChat.input.sendTitle')}
          className="flex-shrink-0 w-9 h-9 rounded-lg bg-amber-600 text-white flex items-center justify-center hover:bg-amber-700 disabled:opacity-40 disabled:cursor-not-allowed transition-colors"
          data-testid="chat-input-send"
        >
          {loading ? (
            <Loader2 size={16} className="animate-spin" />
          ) : (
            <Send size={16} />
          )}
        </button>
      </div>
      <div className="mt-1 flex items-center justify-between text-[10px] text-gray-400 dark:text-gray-500">
        <span>{t('deptChat.input.hint')}</span>
        <span aria-hidden="true" className={value.length > maxLength * 0.9 ? 'text-amber-600' : ''}>
          {value.length}/{maxLength}
        </span>
      </div>
    </form>
  )
}
