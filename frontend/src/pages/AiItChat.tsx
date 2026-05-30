/**
 * AiItChat - PaverBD
 * Full-page AI IT Chat interface for database administration via 32B model
 * and image inspection via vision model.
 *
 * Layout:
 * ┌──────────┬───────────────────────┬──────────────┐
 * │ Sidebar  │     Chat Messages     │ SQL Sandbox / │
 * │ Convos   │                       │ Vision Panel  │
 * │          │  [input + send + img] │               │
 * └──────────┴───────────────────────┴──────────────┘
 *
 * Access: security_level >= 3
 */
import { useState, useRef, useEffect, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import {
  Brain, Send, Loader2, Plus, MessageSquare, ChevronDown,
  PanelRightClose, Database, Eye,
  Image as ImageIcon, X, Terminal,
} from 'lucide-react'
import MessageBubble from '../components/AiItChat/MessageBubble'
import SqlSandboxPanel from '../components/AiItChat/SqlSandboxPanel'
import VisionInspectPanel from '../components/AiItChat/VisionInspectPanel'
import M365ConnectButton from '../components/AiItChat/M365ConnectButton'
import {
  useAiModels,
  useAiConversations,
  useAiMessages,
  useSendAiMessage,
  useCreateAiConversation,
  type AiConversation,
  type SqlGeneration,
} from '../hooks/useAiApi'

type RightPanel = 'sql' | 'vision' | null

export default function AiItChat() {
  const { t } = useTranslation()
  // ---- State ----
  const [activeConvoId, setActiveConvoId] = useState<number | null>(null)
  const [selectedModel, setSelectedModel] = useState<string>('')
  const [input, setInput] = useState('')
  const [imageFile, setImageFile] = useState<File | null>(null)
  const [imagePreview, setImagePreview] = useState<string | null>(null)
  const [rightPanel, setRightPanel] = useState<RightPanel>(null)
  const [activeSql, setActiveSql] = useState<SqlGeneration | null>(null)
  const [chartConfigs, setChartConfigs] = useState<Record<number, Record<string, unknown>>>({})  // msg_id → chart_config

  const messagesEndRef = useRef<HTMLDivElement>(null)
  const inputRef = useRef<HTMLTextAreaElement>(null)
  const fileInputRef = useRef<HTMLInputElement>(null)

  // ---- Queries ----
  const { data: models } = useAiModels()
  const { data: conversations } = useAiConversations('it_sql')
  const { data: messages, isLoading: messagesLoading } = useAiMessages(activeConvoId)
  const sendMutation = useSendAiMessage()
  const createConvoMutation = useCreateAiConversation()

  // Auto-select model
  useEffect(() => {
    if (models && models.length > 0 && !selectedModel) {
      const codeModel = models.find(m => m.type === 'code' && m.available)
      setSelectedModel(codeModel?.id || models[0].id)
    }
  }, [models, selectedModel])

  // Auto-select first conversation
  useEffect(() => {
    if (conversations && conversations.length > 0 && activeConvoId === null) {
      setActiveConvoId(conversations[0].id)
    }
  }, [conversations, activeConvoId])

  // Scroll to bottom on new messages
  useEffect(() => {
    messagesEndRef.current?.scrollIntoView({ behavior: 'smooth' })
  }, [messages])

  // ---- Handlers ----
  const handleNewConversation = async () => {
    try {
      const convo = await createConvoMutation.mutateAsync({
        title: `${t('aiItChat.itChatLabel')} ${new Date().toLocaleDateString('es-ES')}`,
        context_type: 'it_sql',
        model_id: selectedModel,
      })
      setActiveConvoId(convo.id)
    } catch {
      // handled by mutation
    }
  }

  const handleSend = async () => {
    const text = input.trim()
    if (!text && !imageFile) return
    if (!activeConvoId) return

    setInput('')
    const img = imageFile
    setImageFile(null)
    setImagePreview(null)

    try {
      const result = await sendMutation.mutateAsync({
        conversation_id: activeConvoId,
        content: text || t('aiItChat.attachedImage'),
        model_id: selectedModel,
        image: img || undefined,
      })
      // Si la respuesta contiene chart_config, guardarla por assistant_message_id
      if (result?.chart_config && result?.assistant_message_id) {
        setChartConfigs(prev => ({
          ...prev,
          [result.assistant_message_id]: result.chart_config,
        }))
      }
    } catch {
      // error handled by mutation state
    }
  }

  const handleKeyDown = (e: React.KeyboardEvent) => {
    if (e.key === 'Enter' && !e.shiftKey) {
      e.preventDefault()
      handleSend()
    }
  }

  const handleImageSelect = useCallback((file: File) => {
    setImageFile(file)
    const reader = new FileReader()
    reader.onload = (ev) => setImagePreview(ev.target?.result as string)
    reader.readAsDataURL(file)
  }, [])

  const handleOpenSql = (sql: string, sqlId?: number) => {
    setActiveSql({
      id: sqlId || 0,
      sql,
      risk_level: 'medium',
      explanation: '',
      approved: false,
      executed: false,
    })
    setRightPanel('sql')
  }

  const togglePanel = (panel: RightPanel) => {
    setRightPanel(prev => prev === panel ? null : panel)
  }

  // ---- Render ----
  return (
    <div className="h-[calc(100vh-64px)] flex bg-[#0f172a]">
      {/* ========== LEFT SIDEBAR: Conversations ========== */}
      <div className="w-64 flex-shrink-0 flex flex-col border-r border-gray-700 bg-gray-900/80">
        {/* New conversation */}
        <div className="p-3 border-b border-gray-700">
          <button
            onClick={handleNewConversation}
            disabled={createConvoMutation.isPending}
            className="w-full flex items-center justify-center gap-2 px-3 py-2 bg-amber-700 hover:bg-amber-600 text-white rounded-lg text-sm font-medium transition-colors disabled:opacity-50"
          >
            {createConvoMutation.isPending ? (
              <Loader2 size={14} className="animate-spin" />
            ) : (
              <Plus size={14} />
            )}
            {t('aiItChat.newConversation')}
          </button>
        </div>

        {/* Conversation list */}
        <div className="flex-1 overflow-y-auto">
          {conversations?.map((convo: AiConversation) => (
            <button
              key={convo.id}
              onClick={() => setActiveConvoId(convo.id)}
              className={`w-full text-left px-3 py-2.5 border-b border-gray-800 transition-colors ${
                activeConvoId === convo.id
                  ? 'bg-amber-900/30 border-l-2 border-l-amber-500'
                  : 'hover:bg-gray-800/60'
              }`}
            >
              <div className="flex items-center gap-2">
                <MessageSquare size={14} className={activeConvoId === convo.id ? 'text-amber-400' : 'text-gray-600 dark:text-gray-300'} />
                <span className="text-sm text-gray-200 truncate flex-1">{convo.title}</span>
              </div>
              <div className="flex items-center gap-2 mt-0.5 ml-5">
                <span className="text-[10px] text-gray-600 dark:text-gray-300">
                  {new Date(convo.updated_at).toLocaleDateString('es-ES', { day: '2-digit', month: '2-digit' })}
                </span>
                <span className="text-[10px] text-gray-600">{convo.message_count} msg</span>
              </div>
            </button>
          ))}
          {(!conversations || conversations.length === 0) && (
            <div className="p-4 text-center text-xs text-gray-600 dark:text-gray-300">
              {t('aiItChat.noConversations')}
            </div>
          )}
        </div>
      </div>

      {/* ========== CENTER: Chat ========== */}
      <div className="flex-1 flex flex-col min-w-0">
        {/* Top bar: model selector + panel toggles */}
        <div className="flex items-center justify-between px-4 py-2.5 border-b border-gray-700 bg-gray-900/60">
          <div className="flex items-center gap-3">
            <Brain size={18} className="text-amber-400" />
            <span className="text-sm font-semibold text-white">AI IT Chat</span>

            {/* Model selector */}
            <div className="relative ml-2">
              <select
                value={selectedModel}
                onChange={(e) => setSelectedModel(e.target.value)}
                className="appearance-none bg-gray-800 border border-gray-700 text-gray-200 text-xs rounded-lg pl-3 pr-7 py-1.5 focus:outline-none focus:border-amber-500"
              >
                {models?.map(m => (
                  <option key={m.id} value={m.id} disabled={!m.available}>
                    {m.name} ({m.size}) {!m.available ? '- offline' : ''}
                  </option>
                ))}
                {(!models || models.length === 0) && (
                  <option key="__loading__" value="">{t('aiItChat.loadingModels')}</option>
                )}
              </select>
              <ChevronDown size={12} className="absolute right-2 top-1/2 -translate-y-1/2 text-gray-600 dark:text-gray-300 pointer-events-none" />
            </div>
          </div>

          {/* M365 connect + Panel toggles */}
          <div className="flex items-center gap-2">
            <M365ConnectButton />
          </div>

          {/* Panel toggles */}
          <div className="flex items-center gap-1">
            <button
              onClick={() => togglePanel('sql')}
              className={`p-2 rounded-lg transition-colors ${
                rightPanel === 'sql' ? 'bg-amber-700 text-white' : 'text-gray-500 dark:text-gray-400 hover:text-white hover:bg-gray-800'
              }`}
              title="SQL Sandbox"
            >
              <Database size={16} />
            </button>
            <button
              onClick={() => togglePanel('vision')}
              className={`p-2 rounded-lg transition-colors ${
                rightPanel === 'vision' ? 'bg-amber-700 text-white' : 'text-gray-500 dark:text-gray-400 hover:text-white hover:bg-gray-800'
              }`}
              title={t('aiItChat.visionInspectorTitle')}
            >
              <Eye size={16} />
            </button>
            {rightPanel && (
              <button
                onClick={() => setRightPanel(null)}
                className="p-2 text-gray-500 dark:text-gray-400 hover:text-white hover:bg-gray-800 rounded-lg transition-colors"
                title={t('aiItChat.closePanel')}
              >
                <PanelRightClose size={16} />
              </button>
            )}
          </div>
        </div>

        {/* Messages area */}
        <div className="flex-1 overflow-y-auto px-4 py-4">
          {!activeConvoId && (
            <div className="h-full flex flex-col items-center justify-center text-gray-600 dark:text-gray-300">
              <Terminal size={48} className="mb-4 opacity-20" />
              <p className="text-sm">{t('aiItChat.selectOrCreate')}</p>
            </div>
          )}

          {activeConvoId && messagesLoading && (
            <div className="h-full flex items-center justify-center">
              <Loader2 size={24} className="animate-spin text-amber-400" />
            </div>
          )}

          {activeConvoId && messages && messages.length === 0 && !messagesLoading && (
            <div className="h-full flex flex-col items-center justify-center text-gray-600 dark:text-gray-300">
              <Brain size={48} className="mb-4 opacity-20" />
              <p className="text-sm mb-1">{t('aiItChat.emptyConversation')}</p>
              <p className="text-xs text-gray-600">{t('aiItChat.writeMessage')}</p>
            </div>
          )}

          {messages?.map(msg => (
            <MessageBubble
              key={msg.id}
              message={msg}
              conversationId={activeConvoId!}
              onOpenSql={handleOpenSql}
              chartConfig={chartConfigs[msg.id]}
            />
          ))}

          {/* Loading indicator while sending */}
          {sendMutation.isPending && (
            <div className="flex justify-start mb-3">
              <div className="bg-gray-800 border border-gray-700 rounded-2xl rounded-bl-md px-4 py-3">
                <div className="flex items-center gap-2 text-gray-500 dark:text-gray-400 text-sm">
                  <Loader2 size={14} className="animate-spin" />
                  <span>{t('aiItChat.thinking')}</span>
                </div>
              </div>
            </div>
          )}

          <div ref={messagesEndRef} />
        </div>

        {/* Image preview strip */}
        {imagePreview && (
          <div className="px-4 pb-1">
            <div className="inline-flex items-center gap-2 bg-gray-800 border border-gray-700 rounded-lg p-1.5">
              <img src={imagePreview} alt={t('aiItChat.attachment')} className="h-12 rounded object-contain" />
              <button
                onClick={() => { setImageFile(null); setImagePreview(null) }}
                className="p-1 text-gray-500 dark:text-gray-400 hover:text-red-400 transition-colors"
              >
                <X size={14} />
              </button>
            </div>
          </div>
        )}

        {/* Input area */}
        <div className="px-4 pb-4 pt-2 border-t border-gray-700 bg-gray-900/40">
          {sendMutation.isError && (
            <div className="mb-2 p-2 bg-red-900/30 border border-red-800 rounded-lg text-xs text-red-300">
              {t('aiItChat.sendError')}
            </div>
          )}
          <div className="flex items-end gap-2">
            {/* Image upload button */}
            <button
              onClick={() => fileInputRef.current?.click()}
              className="p-2.5 text-gray-500 dark:text-gray-400 hover:text-amber-400 hover:bg-gray-800 rounded-lg transition-colors flex-shrink-0"
              title={t('aiItChat.attachImageTitle')}
            >
              <ImageIcon size={18} />
            </button>
            <input
              ref={fileInputRef}
              type="file"
              accept="image/*"
              className="hidden"
              onChange={(e) => {
                const f = e.target.files?.[0]
                if (f) handleImageSelect(f)
                e.target.value = ''
              }}
            />

            {/* Text input */}
            <textarea
              ref={inputRef}
              value={input}
              onChange={(e) => setInput(e.target.value)}
              onKeyDown={handleKeyDown}
              placeholder={activeConvoId ? t('aiItChat.messagePlaceholder') : t('aiItChat.createConversationFirst')}
              disabled={!activeConvoId || sendMutation.isPending}
              rows={1}
              className="flex-1 resize-none bg-gray-800 border border-gray-700 text-gray-100 text-sm rounded-xl px-4 py-2.5 focus:outline-none focus:border-amber-500 placeholder-gray-500 disabled:opacity-50 max-h-32 overflow-y-auto"
              style={{ minHeight: '42px' }}
            />

            {/* Send button */}
            <button
              onClick={handleSend}
              disabled={!activeConvoId || sendMutation.isPending || (!input.trim() && !imageFile)}
              className="p-2.5 bg-amber-700 hover:bg-amber-600 text-white rounded-xl transition-colors disabled:opacity-40 disabled:cursor-not-allowed flex-shrink-0"
              title={t('aiItChat.sendTitle')}
            >
              {sendMutation.isPending ? (
                <Loader2 size={18} className="animate-spin" />
              ) : (
                <Send size={18} />
              )}
            </button>
          </div>
        </div>
      </div>

      {/* ========== RIGHT PANEL ========== */}
      {rightPanel && (
        <div className="w-80 flex-shrink-0 border-l border-gray-700">
          {rightPanel === 'sql' && (
            <SqlSandboxPanel
              sqlData={activeSql}
              onUpdate={(updated) => setActiveSql(updated)}
              onClose={() => setRightPanel(null)}
            />
          )}
          {rightPanel === 'vision' && (
            <VisionInspectPanel modelId={selectedModel} />
          )}
        </div>
      )}
    </div>
  )
}
