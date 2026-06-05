/**
 * useDeptChat — Hook de estado para el chat departamental.
 *
 * Encapsula:
 *  - Lista de mensajes por canal (ingenieria | security)
 *  - Envio asincrono al backend con manejo de errores i18n-friendly
 *  - Health probe inicial + reintentos manuales
 *  - Helpers para limpiar conversacion y scrollear al final
 *
 * Pensado para usarse desde DeptChatPage. La pagina renderiza el canal activo
 * y este hook conserva un historial independiente por canal, asi cambiar de
 * pestaña no pierde el contexto.
 */
import { useCallback, useEffect, useMemo, useRef, useState } from 'react'
import {
  classifyDeptChatError,
  deptChatService,
  type DeptChannel,
  type DeptChatHealth,
  type DeptChatResponse,
  type DeptChatSource,
} from '../services/deptChatService'

export interface DeptChatMessage {
  /** Stable id for React keys. */
  id: string
  role: 'user' | 'assistant' | 'system'
  content: string
  /** Server timestamp (ms epoch) — assigned client-side at append time. */
  createdAt: number
  /** Sources cited by the assistant (RAG hits). */
  sources?: DeptChatSource[]
  /** Model that produced the message (assistant only). */
  model?: string
  /** Total backend latency in ms (assistant only). */
  msTotal?: number
  /** Defensive-AI metadata (security channel only, assistant only). */
  safetyChecked?: boolean
  classification?: string
  adrReferences?: string[]
  /** If the assistant turn ended in error, the i18n key for the toast/banner. */
  errorI18nKey?: string
}

interface SendOptions {
  context?: string
  topK?: number
}

interface ChannelState {
  messages: DeptChatMessage[]
  loading: boolean
  /** Latest error i18n key (null when last turn succeeded). */
  errorI18nKey: string | null
  health: DeptChatHealth | null
}

const EMPTY_STATE: ChannelState = {
  messages: [],
  loading: false,
  errorI18nKey: null,
  health: null,
}

function genId(): string {
  // crypto.randomUUID is ubiquitous in modern browsers; jsdom (tests) provides
  // it too via @testing-library setup. Falls back to Math.random for safety.
  try {
    return crypto.randomUUID()
  } catch {
    return `msg-${Date.now()}-${Math.random().toString(36).slice(2, 8)}`
  }
}

/** Max history turns to send to the backend (keeps prompt small). */
const MAX_HISTORY_TURNS = 10

export interface UseDeptChatResult {
  channel: DeptChannel
  setChannel: (channel: DeptChannel) => void

  messages: DeptChatMessage[]
  loading: boolean
  errorI18nKey: string | null
  health: DeptChatHealth | null

  sendMessage: (text: string, opts?: SendOptions) => Promise<void>
  clearMessages: () => void
  refreshHealth: () => Promise<void>

  /** Ref the page should attach to the scroll-bottom sentinel. */
  bottomRef: React.RefObject<HTMLDivElement>
}

export function useDeptChat(initialChannel: DeptChannel = 'ingenieria'): UseDeptChatResult {
  const [channel, setChannel] = useState<DeptChannel>(initialChannel)
  const [byChannel, setByChannel] = useState<Record<DeptChannel, ChannelState>>({
    ingenieria: { ...EMPTY_STATE },
    security: { ...EMPTY_STATE },
  })
  const bottomRef = useRef<HTMLDivElement>(null)

  // Health probe on mount + when channel changes (only if unknown)
  const refreshHealth = useCallback(async () => {
    const current = channel
    const health = await deptChatService.getHealth(current)
    setByChannel((prev) => ({
      ...prev,
      [current]: { ...prev[current], health },
    }))
  }, [channel])

  useEffect(() => {
    if (byChannel[channel].health == null) {
      void refreshHealth()
    }
  }, [channel, byChannel, refreshHealth])

  // Auto-scroll to bottom when messages or loading change in active channel
  const active = byChannel[channel]
  useEffect(() => {
    bottomRef.current?.scrollIntoView({ behavior: 'smooth' })
  }, [active.messages, active.loading])

  const sendMessage = useCallback(
    async (text: string, opts: SendOptions = {}) => {
      const trimmed = text.trim()
      if (!trimmed) return

      const userMsg: DeptChatMessage = {
        id: genId(),
        role: 'user',
        content: trimmed,
        createdAt: Date.now(),
      }

      // Snapshot history BEFORE adding the new user message (last N turns
      // already in state). Backend gets prior context + the new message.
      const priorHistory = byChannel[channel].messages
        .filter((m) => m.role === 'user' || m.role === 'assistant')
        .slice(-MAX_HISTORY_TURNS)
        .map((m) => ({ role: m.role as 'user' | 'assistant', content: m.content }))

      setByChannel((prev) => ({
        ...prev,
        [channel]: {
          ...prev[channel],
          messages: [...prev[channel].messages, userMsg],
          loading: true,
          errorI18nKey: null,
        },
      }))

      try {
        const res: DeptChatResponse = await deptChatService.sendMessage(channel, {
          message: trimmed,
          history: priorHistory,
          context: opts.context,
          topK: opts.topK,
        })

        const assistantMsg: DeptChatMessage = {
          id: genId(),
          role: 'assistant',
          content: res.answer,
          createdAt: Date.now(),
          sources: res.sources,
          model: res.model,
          msTotal: res.msTotal,
          safetyChecked: res.safetyChecked,
          classification: res.classification,
          adrReferences: res.adrReferences,
        }

        setByChannel((prev) => ({
          ...prev,
          [channel]: {
            ...prev[channel],
            messages: [...prev[channel].messages, assistantMsg],
            loading: false,
            errorI18nKey: null,
          },
        }))
      } catch (err) {
        const info = classifyDeptChatError(err)
        const errorMsg: DeptChatMessage = {
          id: genId(),
          role: 'system',
          content: info.message,
          createdAt: Date.now(),
          errorI18nKey: info.i18nKey,
        }
        setByChannel((prev) => ({
          ...prev,
          [channel]: {
            ...prev[channel],
            messages: [...prev[channel].messages, errorMsg],
            loading: false,
            errorI18nKey: info.i18nKey,
          },
        }))
      }
    },
    [channel, byChannel],
  )

  const clearMessages = useCallback(() => {
    setByChannel((prev) => ({
      ...prev,
      [channel]: { ...prev[channel], messages: [], errorI18nKey: null },
    }))
  }, [channel])

  return useMemo<UseDeptChatResult>(
    () => ({
      channel,
      setChannel,
      messages: active.messages,
      loading: active.loading,
      errorI18nKey: active.errorI18nKey,
      health: active.health,
      sendMessage,
      clearMessages,
      refreshHealth,
      bottomRef,
    }),
    [channel, active, sendMessage, clearMessages, refreshHealth],
  )
}
