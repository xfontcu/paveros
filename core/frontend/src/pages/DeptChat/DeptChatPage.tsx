/**
 * DeptChatPage — Pantalla de chat con las IAs departamentales.
 *
 * Permite al usuario hablar con la IA de su departamento (RAG sobre el corpus
 * de Ingenieria) o, si tiene security_level >= 7, con la Security AI defensiva.
 *
 * Estructura:
 *  ┌─────────────────────────────────────────┐
 *  │  Tabs: [Ingenieria] [Security AI*]      │  *solo Director
 *  │─────────────────────────────────────────│
 *  │  Health banner (warning si offline)     │
 *  │─────────────────────────────────────────│
 *  │                                         │
 *  │  ChatMessage (assistant)                │
 *  │  ChatMessage (user)                     │
 *  │  ...                                    │
 *  │                                         │
 *  │─────────────────────────────────────────│
 *  │  ChatInput (textarea + send)            │
 *  └─────────────────────────────────────────┘
 *
 * Reglas de visibilidad:
 *  - Tab Ingenieria: solo si user.department_id corresponde a Ingenieria
 *    (codigo dept "ING" / "ENG" / contiene "ING") O security_level >= 7
 *    (Director ve todo).
 *  - Tab Security AI: solo si security_level >= 7.
 *
 * Si el usuario no tiene acceso a ningun canal -> mensaje "no access".
 *
 * @see ias_locales_bajo_ingenieria.md
 * @see ADR-025 Enjambre Hub-Cajas
 */
import { useEffect, useMemo, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { Bot, Shield, Trash2, RefreshCw, WifiOff, Sparkles } from 'lucide-react'
import { useAuth } from '../../contexts/AuthContext'
import ChatMessage from '../../components/ChatMessage'
import ChatInput from '../../components/ChatInput'
import { useDeptChat } from '../../hooks/useDeptChat'
import type { DeptChannel } from '../../services/deptChatService'

// ─── Helpers de visibilidad ───────────────────────────────────────────────

function isEngineeringDept(code: string | null | undefined): boolean {
  if (!code) return false
  const c = code.toUpperCase()
  return c.includes('ING') || c.includes('ENG')
}

const DIRECTOR_LEVEL = 7

interface ChannelDescriptor {
  id: DeptChannel
  labelKey: string
  icon: typeof Bot
  description: string
}

// ─── Componente ───────────────────────────────────────────────────────────

export default function DeptChatPage() {
  const { t } = useTranslation()
  const { user } = useAuth()

  // Channel visibility
  const canSeeIngenieria = useMemo(() => {
    if (!user) return false
    if (user.security_level >= DIRECTOR_LEVEL) return true
    return isEngineeringDept(user.department_code)
  }, [user])

  const canSeeSecurity = useMemo(() => {
    if (!user) return false
    return user.security_level >= DIRECTOR_LEVEL
  }, [user])

  const channels: ChannelDescriptor[] = useMemo(() => {
    const list: ChannelDescriptor[] = []
    if (canSeeIngenieria) {
      list.push({
        id: 'ingenieria',
        labelKey: 'deptChat.tabs.ingenieria',
        icon: Bot,
        description: t('deptChat.tabs.ingenieriaDesc'),
      })
    }
    if (canSeeSecurity) {
      list.push({
        id: 'security',
        labelKey: 'deptChat.tabs.security',
        icon: Shield,
        description: t('deptChat.tabs.securityDesc'),
      })
    }
    return list
  }, [canSeeIngenieria, canSeeSecurity, t])

  // Pick a default channel the user can actually see
  const initialChannel: DeptChannel = channels[0]?.id ?? 'ingenieria'
  const {
    channel,
    setChannel,
    messages,
    loading,
    errorI18nKey,
    health,
    sendMessage,
    clearMessages,
    refreshHealth,
    bottomRef,
  } = useDeptChat(initialChannel)

  // Sync active channel when permissions or list change (e.g. user has no
  // access to current channel — fall back to first available).
  useEffect(() => {
    if (channels.length === 0) return
    if (!channels.some((c) => c.id === channel)) {
      setChannel(channels[0].id)
    }
  }, [channels, channel, setChannel])

  const [input, setInput] = useState('')

  // ─── No access state ────────────────────────────────────────────────────
  if (channels.length === 0) {
    return (
      <div className="h-[calc(100vh-64px)] flex items-center justify-center bg-gray-50 dark:bg-gray-900 p-6">
        <div className="text-center max-w-md">
          <Shield size={48} className="mx-auto mb-4 text-gray-400" />
          <h2 className="text-lg font-semibold text-gray-700 dark:text-gray-200 mb-2">
            {t('deptChat.noAccess.title')}
          </h2>
          <p className="text-sm text-gray-500 dark:text-gray-400">
            {t('deptChat.noAccess.body')}
          </p>
        </div>
      </div>
    )
  }

  const activeDescriptor = channels.find((c) => c.id === channel) ?? channels[0]
  const offline = health != null && (!health.ok || !health.modelLoaded)

  const handleSend = async () => {
    const text = input
    setInput('')
    await sendMessage(text)
  }

  const handleQuickAction = async (text: string) => {
    setInput('')
    await sendMessage(text)
  }

  // Per-channel quick actions
  const quickActions: string[] =
    channel === 'ingenieria'
      ? [
          t('deptChat.quickActions.ingenieria.0'),
          t('deptChat.quickActions.ingenieria.1'),
          t('deptChat.quickActions.ingenieria.2'),
        ]
      : [
          t('deptChat.quickActions.security.0'),
          t('deptChat.quickActions.security.1'),
          t('deptChat.quickActions.security.2'),
        ]

  return (
    <div
      className="h-[calc(100vh-64px)] flex flex-col bg-gray-50 dark:bg-gray-900"
      data-testid="dept-chat-page"
    >
      {/* ─── Header: tabs + actions ─────────────────────────────────────── */}
      <div className="flex-shrink-0 border-b border-gray-200 dark:border-gray-700 bg-white dark:bg-gray-900">
        <div className="flex items-center justify-between px-4 py-2">
          <div className="flex items-center gap-2">
            <Bot size={16} className="text-amber-600" />
            <h1 className="text-sm font-semibold text-gray-800 dark:text-gray-100">
              {t('deptChat.title')}
            </h1>
          </div>
          <div className="flex items-center gap-1">
            <button
              type="button"
              onClick={() => void refreshHealth()}
              className="p-1.5 text-gray-500 dark:text-gray-400 hover:text-amber-600 hover:bg-gray-100 dark:hover:bg-gray-800 rounded-lg transition-colors"
              title={t('deptChat.actions.refreshHealth')}
              aria-label={t('deptChat.actions.refreshHealth')}
            >
              <RefreshCw size={14} />
            </button>
            {messages.length > 0 && (
              <button
                type="button"
                onClick={clearMessages}
                className="p-1.5 text-gray-500 dark:text-gray-400 hover:text-red-600 hover:bg-gray-100 dark:hover:bg-gray-800 rounded-lg transition-colors"
                title={t('deptChat.actions.clear')}
                aria-label={t('deptChat.actions.clear')}
                data-testid="dept-chat-clear"
              >
                <Trash2 size={14} />
              </button>
            )}
          </div>
        </div>

        {/* Tabs */}
        <div
          role="tablist"
          aria-label={t('deptChat.tabs.ariaLabel')}
          className="flex items-center px-4 gap-1"
        >
          {channels.map((c) => {
            const Icon = c.icon
            const selected = c.id === channel
            return (
              <button
                key={c.id}
                role="tab"
                aria-selected={selected}
                aria-controls={`dept-chat-panel-${c.id}`}
                id={`dept-chat-tab-${c.id}`}
                onClick={() => setChannel(c.id)}
                className={`flex items-center gap-1.5 px-3 py-2 text-xs font-medium border-b-2 transition-colors ${
                  selected
                    ? 'border-amber-600 text-amber-600'
                    : 'border-transparent text-gray-500 dark:text-gray-400 hover:text-gray-700 dark:hover:text-gray-200'
                }`}
                data-testid={`dept-chat-tab-${c.id}`}
              >
                <Icon size={14} />
                {t(c.labelKey)}
              </button>
            )
          })}
        </div>
      </div>

      {/* ─── Health banner (warning when offline) ───────────────────────── */}
      {offline && (
        <div
          role="alert"
          className="flex-shrink-0 bg-amber-50 dark:bg-amber-900/30 border-b border-amber-200 dark:border-amber-800 px-4 py-2 flex items-center gap-2"
          data-testid="dept-chat-offline-banner"
        >
          <WifiOff size={14} className="text-amber-600 dark:text-amber-400 flex-shrink-0" />
          <span className="text-[11px] text-amber-700 dark:text-amber-300 flex-1">
            {t('deptChat.health.offline', { channel: t(activeDescriptor.labelKey) })}
            {health?.lastError ? ` — ${health.lastError}` : ''}
          </span>
          <button
            type="button"
            onClick={() => void refreshHealth()}
            className="text-[11px] text-amber-700 dark:text-amber-300 underline hover:text-amber-800"
          >
            {t('deptChat.health.retry')}
          </button>
        </div>
      )}

      {/* ─── Messages area ──────────────────────────────────────────────── */}
      <div
        id={`dept-chat-panel-${channel}`}
        role="tabpanel"
        aria-labelledby={`dept-chat-tab-${channel}`}
        className="flex-1 overflow-y-auto px-4 py-3"
        data-testid="dept-chat-messages"
      >
        {messages.length === 0 ? (
          <div className="h-full flex flex-col items-center justify-center text-center text-gray-500 dark:text-gray-400">
            <activeDescriptor.icon size={36} className="mb-3 opacity-40" />
            <p className="text-sm mb-1 font-medium text-gray-700 dark:text-gray-200">
              {t(activeDescriptor.labelKey)}
            </p>
            <p className="text-xs max-w-md mb-4">{activeDescriptor.description}</p>
            <div className="space-y-1.5 w-full max-w-sm">
              {quickActions.map((qa, idx) => (
                <button
                  key={idx}
                  type="button"
                  onClick={() => void handleQuickAction(qa)}
                  disabled={loading || offline}
                  className="w-full text-left px-3 py-2 bg-white dark:bg-gray-800 rounded-lg border border-gray-200 dark:border-gray-700 text-[11px] text-gray-600 dark:text-gray-300 hover:border-amber-400 hover:bg-amber-50 dark:hover:bg-amber-900/10 transition-colors disabled:opacity-40"
                >
                  <Sparkles size={10} className="inline mr-1.5 text-amber-500" />
                  {qa}
                </button>
              ))}
            </div>
          </div>
        ) : (
          messages.map((msg) => <ChatMessage key={msg.id} message={msg} />)
        )}

        {loading && (
          <div className="flex justify-start" data-testid="dept-chat-typing">
            <div className="bg-white dark:bg-gray-800 border border-gray-200 dark:border-gray-700 rounded-2xl rounded-bl-md px-3 py-2 inline-flex items-center gap-1.5">
              <span className="w-1.5 h-1.5 rounded-full bg-amber-500 animate-pulse" />
              <span className="w-1.5 h-1.5 rounded-full bg-amber-500 animate-pulse" style={{ animationDelay: '0.15s' }} />
              <span className="w-1.5 h-1.5 rounded-full bg-amber-500 animate-pulse" style={{ animationDelay: '0.3s' }} />
              <span className="text-[10px] text-gray-500 dark:text-gray-400 ml-1">
                {t('deptChat.typing')}
              </span>
            </div>
          </div>
        )}

        <div ref={bottomRef} />
      </div>

      {/* ─── Input ──────────────────────────────────────────────────────── */}
      <ChatInput
        value={input}
        onChange={setInput}
        onSubmit={handleSend}
        loading={loading}
        disabled={offline}
        autoFocus
      />

      {/* Live region for non-visual error announcement */}
      <div className="sr-only" role="status" aria-live="polite">
        {errorI18nKey ? t(errorI18nKey) : ''}
      </div>
    </div>
  )
}
