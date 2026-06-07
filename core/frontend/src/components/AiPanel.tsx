/**
 * AiPanel - Panel IA lateral siempre visible
 * PaverBD - Rediseño frontend
 *
 * Panel lateral derecho que reemplaza el botón flotante.
 * Siempre visible (colapsable). Chat con IA local + RAG.
 */
import { useRef, useEffect } from 'react'
import { clsx } from 'clsx'
import { useApp } from '../contexts/AppContext'
import {
  Send, Loader2, Sparkles, Trash2,
  Brain, Database, Paperclip, FileText, XCircle,
  PanelRightClose, PanelRightOpen,
  Files,
} from 'lucide-react'

import { FILE_ACCEPT, formatFileSize, moduleLabels } from './AiPanel/types'
import MessageBubble from './AiPanel/MessageBubble'
import useAiChat from './AiPanel/useAiChat'
import PreAuditCard from './AiPanel/PreAuditCard'

export default function AiPanel() {
  const { aiPanelOpen, setAiPanelOpen } = useApp()
  const messagesEndRef = useRef<HTMLDivElement>(null)
  const inputRef = useRef<HTMLTextAreaElement>(null)
  const fileInputRef = useRef<HTMLInputElement>(null)

  const {
    messages, input, setInput, loading, aiStatus,
    ragMode, setRagMode, expandedSources, expandedSql,
    attachedFile, attachedFiles, fileModel, setFileModel,
    analysisStep, currentModule,
    toggleSources, toggleSql, handleFileSelect, removeAttachedFile,
    clearChat, handleSend,
  } = useAiChat()

  useEffect(() => {
    messagesEndRef.current?.scrollIntoView({ behavior: 'smooth' })
  }, [messages])

  useEffect(() => {
    if (aiPanelOpen) {
      setTimeout(() => inputRef.current?.focus(), 200)
    }
  }, [aiPanelOpen])

  const quickActions = ragMode ? [
    { label: 'Troqueles activos', query: '¿Cuántos troqueles activos tenemos?' },
    { label: 'Top 5 costes Fabricación', query: 'Top 5 troqueles por coste total de Fabricación' },
    { label: 'HIMs abiertos', query: '¿Cuántos HIMs hay abiertos y de qué tipo?' },
    { label: 'Stock bajo componentes', query: '¿Qué componentes tienen stock bajo mínimo?' },
    { label: 'Tutorial: Visión general', query: 'Quiero aprender qué módulos tiene PaverBD' },
    { label: 'Esquema: engineering.dies', query: '¿Qué campos tiene engineering.dies?' },
    { label: '¿Listos para auditoría?', query: '¿Cómo vamos de preparación para auditoría? Muestra el cumplimiento declarado vs real por norma desde compliance.v_preaudit_real (standard_code, declared_pct, real_pct) donde checks_total > 0' },
  ] : [
    { label: 'Resumen general', query: 'Dame un resumen del estado actual del sistema' },
    { label: 'Alertas activas', query: '¿Hay alertas o problemas que requieran atención?' },
    { label: 'Recomendaciones', query: '¿Qué acciones recomiendas basándote en los datos actuales?' },
  ]

  // --- Panel colapsado ---
  if (!aiPanelOpen) {
    return (
      <>
      <button
        onClick={() => setAiPanelOpen(true)}
        className="lg:hidden fixed bottom-4 right-4 z-50 w-14 h-14 rounded-full bg-gradient-to-br from-slate-800 to-slate-900 shadow-lg flex items-center justify-center"
        title="Abrir IA"
      >
        <Brain size={24} className="text-paver-gold" />
      </button>
      <button
        onClick={() => setAiPanelOpen(true)}
        className="hidden lg:flex w-10 bg-gradient-to-b from-slate-800 to-slate-900 border-l border-slate-700 flex-col items-center justify-center gap-2 hover:from-slate-700 hover:to-slate-800 transition-colors group"
        title="Abrir IA Local"
      >
        <PanelRightOpen size={16} className="text-slate-400 group-hover:text-paver-gold transition-colors" />
        <Brain size={18} className="text-paver-gold" />
        <span className={clsx(
          'w-2.5 h-2.5 rounded-full border-2 border-slate-700',
          aiStatus === 'ready' ? 'bg-green-500' :
          aiStatus === 'offline' ? 'bg-red-500' :
          'bg-yellow-500'
        )} />
        <span className="text-[9px] text-slate-500 writing-mode-vertical font-medium tracking-widest"
          style={{ writingMode: 'vertical-lr' }}>
          IA LOCAL
        </span>
      </button>
      </>
    )
  }

  // --- Panel abierto ---
  return (
    <div data-tutorial="ai-panel" className="fixed inset-0 z-50 bg-white flex flex-col lg:static lg:inset-auto lg:z-auto lg:w-80 xl:w-96 lg:border-l lg:border-gray-200 lg:flex-shrink-0">
      {/* Header */}
      <div className="bg-gradient-to-r from-slate-800 to-slate-900 text-white px-3 py-2.5 flex items-center justify-between flex-shrink-0">
        <div className="flex items-center gap-2">
          <div className="w-7 h-7 bg-paver-gold/20 rounded-lg flex items-center justify-center">
            <Brain size={15} className="text-paver-gold" />
          </div>
          <div>
            <h3 className="font-semibold text-xs leading-none">IA Local PaverBD</h3>
            <div className="flex items-center gap-1.5 mt-0.5">
              <span className={clsx(
                'w-1.5 h-1.5 rounded-full',
                aiStatus === 'ready' ? 'bg-green-400' : aiStatus === 'offline' ? 'bg-red-400' : 'bg-yellow-400'
              )} />
              <span className="text-[9px] text-white/60">
                {aiStatus === 'ready' ? (ragMode ? 'RAG activo' : 'Qwen2.5') :
                 aiStatus === 'offline' ? 'Desconectado' : 'Verificando...'}
              </span>
              <span className="text-[9px] text-white/30">|</span>
              <span className="text-[9px] text-paver-gold">{moduleLabels[currentModule] || currentModule}</span>
            </div>
          </div>
        </div>
        <div className="flex items-center gap-0.5">
          <button
            onClick={() => setRagMode(!ragMode)}
            className={clsx(
              'p-1 rounded flex items-center gap-1 text-[9px] font-medium transition-colors',
              ragMode ? 'bg-white/15 text-white' : 'hover:bg-white/10 text-white/50'
            )}
            title={ragMode ? 'RAG activo: consulta BD real' : 'Modo clasico'}
          >
            <Database size={10} />
            <span>RAG</span>
          </button>
          {messages.length > 0 && (
            <button onClick={clearChat} className="p-1 hover:bg-white/10 rounded" title="Limpiar" aria-label="Limpiar">
              <Trash2 size={12} className="text-white/60" />
            </button>
          )}
          <button
            onClick={() => setAiPanelOpen(false)}
            className="p-1 hover:bg-white/10 rounded"
            title="Colapsar panel IA"
            aria-label="Colapsar panel IA"
          >
            <PanelRightClose size={14} className="text-white/60" />
          </button>
        </div>
      </div>

      {/* Preparacion auditoria (compacta, solo L5+) */}
      <PreAuditCard />

      {/* Messages area */}
      <div className="flex-1 overflow-y-auto px-3 py-2.5 space-y-2.5 bg-gray-50/50">
        {messages.length === 0 ? (
          <div className="flex flex-col items-center justify-center h-full text-center py-6">
            <div className="w-14 h-14 bg-slate-800/5 rounded-2xl flex items-center justify-center mb-3">
              {ragMode ? <Database size={24} className="text-slate-600" /> : <Sparkles size={24} className="text-paver-gold" />}
            </div>
            <h4 className="font-semibold text-gray-600 text-sm mb-1">
              {ragMode ? 'IA + Datos Reales' : 'IA Local'}
            </h4>
            <p className="text-[11px] text-gray-500 dark:text-gray-400 mb-4 max-w-[220px]">
              {ragMode
                ? 'Pregunta sobre troqueles, OTs, OEE, costes... Consulta BD real.'
                : 'Preguntame sobre cualquier dato del GMAO.'}
            </p>
            <div className="space-y-1.5 w-full">
              {quickActions.map(qa => (
                <button
                  key={qa.label}
                  onClick={() => { setInput(qa.query); setTimeout(() => inputRef.current?.form?.requestSubmit(), 50) }}
                  className="w-full text-left px-3 py-2 bg-white rounded-lg border border-gray-100 text-[11px] text-gray-600 dark:text-gray-300 hover:border-paver-gold/30 hover:bg-paver-gold/5 transition-colors"
                >
                  {ragMode
                    ? <Database size={10} className="inline mr-1.5 text-slate-500" />
                    : <Sparkles size={10} className="inline mr-1.5 text-paver-gold" />}
                  {qa.label}
                </button>
              ))}
            </div>
          </div>
        ) : (
          messages.map((msg, i) => (
            <MessageBubble
              key={i}
              msg={msg}
              index={i}
              expandedSources={expandedSources}
              expandedSql={expandedSql}
              toggleSources={toggleSources}
              toggleSql={toggleSql}
              setInput={setInput}
              inputRef={inputRef}
            />
          ))
        )}
        {loading && (
          <div className="flex justify-start">
            <div className="bg-white border border-gray-100 rounded-xl rounded-bl-sm px-3 py-2 shadow-sm">
              <div className="flex items-center gap-2">
                <Loader2 size={12} className="animate-spin text-paver-gold" />
                <span className="text-[11px] text-gray-500 dark:text-gray-400">
                  {analysisStep || (ragMode ? 'Consultando BD...' : 'Pensando...')}
                </span>
              </div>
              {analysisStep && (
                <div className="mt-1.5 w-full bg-gray-100 rounded-full h-1 overflow-hidden">
                  <div className="bg-paver-gold h-1 rounded-full animate-pulse" style={{ width: '60%' }} />
                </div>
              )}
            </div>
          </div>
        )}
        <input
          ref={fileInputRef}
          type="file"
          accept={FILE_ACCEPT}
          onChange={handleFileSelect}
          className="hidden"
          multiple
        />
        <div ref={messagesEndRef} />
      </div>

      {/* Input area */}
      <form onSubmit={handleSend} className="flex-shrink-0 border-t border-gray-100 bg-white px-2.5 py-2">
        {(attachedFile || attachedFiles.length > 0) && (
          <div className="mb-1.5 p-1.5 bg-blue-50 border border-blue-100 rounded-lg flex items-center gap-2">
            {attachedFiles.length > 1 ? (
              <Files size={12} className="text-slate-600 flex-shrink-0" />
            ) : (
              <FileText size={12} className="text-slate-600 flex-shrink-0" />
            )}
            <div className="flex-1 min-w-0">
              {attachedFiles.length > 1 ? (
                <>
                  <p className="text-[10px] font-medium text-gray-700">
                    {attachedFiles.length} archivos selecciónados
                  </p>
                  <p className="text-[9px] text-gray-500 dark:text-gray-400 truncate">
                    {attachedFiles.map(f => f.name).join(', ')}
                  </p>
                  <p className="text-[9px] text-gray-500 dark:text-gray-400">
                    {formatFileSize(attachedFiles.reduce((s, f) => s + f.size, 0))} total
                  </p>
                </>
              ) : (
                <>
                  <p className="text-[10px] font-medium text-gray-700 truncate">
                    {attachedFile?.name || attachedFiles[0]?.name}
                  </p>
                  <p className="text-[9px] text-gray-500 dark:text-gray-400">
                    {formatFileSize(attachedFile?.size || attachedFiles[0]?.size || 0)}
                  </p>
                </>
              )}
            </div>
            <select
              value={fileModel}
              onChange={e => setFileModel(e.target.value)}
              className="text-[9px] border border-gray-200 rounded px-1 py-0.5 bg-white text-gray-600"
            >
              <option value="auto">Auto</option>
              <option value="7b">7B</option>
              <option value="32b">32B</option>
              <option value="vision">Vision</option>
            </select>
            <button type="button" onClick={removeAttachedFile} className="text-gray-500 dark:text-gray-400 hover:text-red-500" aria-label="Eliminar adjunto">
              <XCircle size={12} />
            </button>
          </div>
        )}
        <div className="flex items-center gap-1.5">
          <button
            type="button"
            onClick={() => fileInputRef.current?.click()}
            disabled={loading || aiStatus === 'offline'}
            className="w-8 h-8 text-gray-500 dark:text-gray-400 hover:text-paver-gold hover:bg-paver-gold/5 rounded-lg flex items-center justify-center disabled:opacity-40 transition-colors flex-shrink-0"
            title="Adjuntar archivo"
          >
            <Paperclip size={14} />
          </button>
          <textarea
            ref={inputRef}
            value={input}
            onChange={e => {
              setInput(e.target.value)
              const el = e.currentTarget
              el.style.height = 'auto'
              el.style.height = `${Math.min(el.scrollHeight, 200)}px`
            }}
            onKeyDown={e => {
              if (e.key === 'Enter' && !e.shiftKey) {
                e.preventDefault()
                e.currentTarget.form?.requestSubmit()
              }
            }}
            rows={1}
            placeholder={
              (attachedFile || attachedFiles.length > 0)
                ? (attachedFiles.length > 1 ? `Pregunta sobre los ${attachedFiles.length} archivos...` : 'Pregunta sobre el archivo...')
                : aiStatus === 'offline' ? 'IA desconectada...'
                : ragMode ? 'Pregunta con datos reales...' : 'Pregunta algo... (Shift+Enter nueva linea)'
            }
            disabled={loading || aiStatus === 'offline'}
            className="flex-1 text-[12px] border border-gray-200 rounded-lg px-3 py-2 focus:outline-none focus:ring-1 focus:ring-paver-gold/30 focus:border-paver-gold/40 disabled:bg-gray-50 disabled:text-gray-400 placeholder:text-gray-300 resize-none overflow-y-auto leading-snug"
          />
          <button
            type="submit"
            disabled={loading || (!input.trim() && !attachedFile && attachedFiles.length === 0) || aiStatus === 'offline'}
            className="w-8 h-8 bg-slate-800 text-white rounded-lg flex items-center justify-center hover:bg-slate-700 disabled:opacity-40 transition-colors flex-shrink-0"
          >
            {loading ? <Loader2 size={14} className="animate-spin" /> : <Send size={14} />}
          </button>
        </div>
        <p className="text-[8px] text-gray-300 text-center mt-1">
          {(attachedFile || attachedFiles.length > 0)
            ? `${attachedFiles.length > 1 ? `${attachedFiles.length} archivos` : 'Archivo'} · ${fileModel === 'auto' ? 'auto' : fileModel}`
            : ragMode ? 'paverbd-experts:7b + RAG' : `Qwen2.5 · ${moduleLabels[currentModule]}`}
        </p>
      </form>
    </div>
  )
}
