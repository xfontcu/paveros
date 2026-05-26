/**
 * AiPanel - Chat logic hook (handleSend, file analysis, navigation)
 */
import { useState, useEffect, type FormEvent, type ChangeEvent } from 'react'
import { useLocation, useNavigate } from 'react-router-dom'
import { useAuth } from '../../contexts/AuthContext'
import api from '../../services/api'
import type { Message, AttachedFile } from './types'
import { routeModuleMap } from './types'
import { detectNavigation, getSmartSuggestions } from './navigation'

export default function useAiChat() {
  const { user: authUser } = useAuth()
  const [messages, setMessages] = useState<Message[]>([])
  const [input, setInput] = useState('')
  const [loading, setLoading] = useState(false)
  const [aiStatus, setAiStatus] = useState<'unknown' | 'ready' | 'offline' | 'error'>('unknown')
  const [ragMode, setRagMode] = useState(true)
  const [expandedSources, setExpandedSources] = useState<Record<number, boolean>>({})
  const [expandedSql, setExpandedSql] = useState<Record<number, boolean>>({})
  const [attachedFile, setAttachedFile] = useState<AttachedFile | null>(null)
  const [attachedFiles, setAttachedFiles] = useState<AttachedFile[]>([])
  const [fileModel, setFileModel] = useState<string>('auto')
  const [analysisStep, setAnalysisStep] = useState<string>('')
  const location = useLocation()
  const navigate = useNavigate()

  const userLevel = authUser?.security_level ?? 1
  const currentPath = location.pathname
  const currentModule = Object.entries(routeModuleMap).find(
    ([path]) => currentPath === path || (path !== '/' && currentPath.startsWith(path))
  )?.[1] || 'general'

  useEffect(() => {
    api.get('/ai/status')
      .then(res => {
        setAiStatus(res.data.status === 'ready' ? 'ready' : res.data.ollama_running ? 'error' : 'offline')
      })
      .catch(() => setAiStatus('offline'))
  }, [])

  function toggleSources(idx: number) {
    setExpandedSources(prev => ({ ...prev, [idx]: !prev[idx] }))
  }

  function toggleSql(idx: number) {
    setExpandedSql(prev => ({ ...prev, [idx]: !prev[idx] }))
  }

  function handleFileSelect(e: ChangeEvent<HTMLInputElement>) {
    const fileList = e.target.files
    if (!fileList || fileList.length === 0) return

    if (fileList.length === 1) {
      const f = fileList[0]
      setAttachedFile({ file: f, name: f.name, size: f.size, type: f.type })
      setAttachedFiles([])
    } else {
      const files: AttachedFile[] = Array.from(fileList).map(f => ({
        file: f, name: f.name, size: f.size, type: f.type
      }))
      setAttachedFiles(files)
      setAttachedFile(null)
    }
    setFileModel('auto')
  }

  function removeAttachedFile() {
    setAttachedFile(null)
    setAttachedFiles([])
    setFileModel('auto')
  }

  function clearChat() {
    setMessages([])
    setExpandedSources({})
    setExpandedSql({})
  }

  async function handleSend(e: FormEvent) {
    e.preventDefault()
    const text = input.trim()
    if ((!text && !attachedFile && attachedFiles.length === 0) || loading) return

    const navAction = detectNavigation(text, userLevel)
    if (navAction && !attachedFile && attachedFiles.length === 0) {
      const userMsg: Message = { role: 'user', content: text, timestamp: new Date() }

      if (navAction.type === 'denied') {
        const alternatives = getSmartSuggestions(text, userLevel, currentPath)
        const botMsg: Message = {
          role: 'assistant',
          content: `No tienes permisos para acceder a **${navAction.label}**. Se requiere nivel de seguridad **${navAction.minLevel}** (tu nivel actual es **${userLevel}**).`,
          timestamp: new Date(),
          permissionDenied: { label: navAction.label, minLevel: navAction.minLevel },
          smartSuggestions: alternatives.length > 0 ? alternatives : undefined,
        }
        setMessages(prev => [...prev, userMsg, botMsg])
        setInput('')
        return
      }

      const botMsg: Message = {
        role: 'assistant',
        content: `Abriendo **${navAction.label}**...`,
        timestamp: new Date(),
        navigationAction: navAction.route,
      }
      setMessages(prev => [...prev, userMsg, botMsg])
      setInput('')
      setTimeout(() => navigate(navAction.route), 500)
      return
    }

    const hasFiles = attachedFile || attachedFiles.length > 0
    if (hasFiles) {
      const isMulti = attachedFiles.length > 1
      const fileNames = isMulti
        ? attachedFiles.map(f => f.name).join(', ')
        : (attachedFile?.name || attachedFiles[0]?.name || '')

      const userMsg: Message = {
        role: 'user',
        content: text || (isMulti ? `Analiza estos ${attachedFiles.length} archivos` : 'Analiza este archivo'),
        timestamp: new Date(),
        fileName: fileNames,
        fileCount: isMulti ? attachedFiles.length : 1,
      }
      setMessages(prev => [...prev, userMsg])
      setInput('')

      const currentFiles = isMulti ? [...attachedFiles] : [attachedFile!]
      const currentModel = fileModel
      setAttachedFile(null)
      setAttachedFiles([])
      setLoading(true)
      setAnalysisStep('Preparando archivos...')

      try {
        if (isMulti) {
          setAnalysisStep(`Enviando ${currentFiles.length} archivos...`)
          const formData = new FormData()
          for (const cf of currentFiles) {
            formData.append('files', cf.file)
          }
          formData.append('question', text || 'Analiza estos archivos y dame un resumen detallado')
          formData.append('model', currentModel)

          const res = await api.post('/ai/analyze-files', formData, {
            headers: { 'Content-Type': 'multipart/form-data' },
            timeout: 600000,
          })

          const dieInfo = res.data.unified_die ? ` (Troquel ${res.data.unified_die})` : ''
          let combinedAnswer = `**Análisis de ${res.data.file_count} archivos${dieInfo}**\n\n`
          for (const r of (res.data.results || [])) {
            combinedAnswer += `### ${r.file_name || 'Archivo'}\n${r.answer || r.error || 'Sin respuesta'}\n\n`
          }

          const aiMsg: Message = {
            role: 'assistant',
            content: combinedAnswer,
            timestamp: new Date(),
            modelUsed: 'multi-file',
            dieNumber: res.data.unified_die || undefined,
            steps: res.data.steps,
            fileCount: res.data.file_count,
          }
          setMessages(prev => [...prev, aiMsg])
        } else {
          const currentFile = currentFiles[0]
          setAnalysisStep('Enviando archivo...')
          const formData = new FormData()
          formData.append('file', currentFile.file)
          formData.append('question', text || 'Analiza este archivo y dame un resumen detallado')
          formData.append('model', currentModel)

          const res = await api.post('/ai/analyze-file', formData, {
            headers: { 'Content-Type': 'multipart/form-data' },
            timeout: 300000,
          })

          if (res.data.steps?.length) {
            setAnalysisStep(res.data.steps[res.data.steps.length - 1])
          }

          let answerPrefix = ''
          if (res.data.from_cache) {
            answerPrefix = '*(resultado desde cache — archivo analizado previamente)*\n\n'
          }
          if (res.data.die_number && res.data.die_context) {
            answerPrefix += `**Troquel detectado: ${res.data.die_number}** (${res.data.die_context?.status || ''})\n\n`
          }

          const aiMsg: Message = {
            role: 'assistant',
            content: answerPrefix + res.data.answer,
            timestamp: new Date(),
            modelUsed: res.data.model_used,
            analysisDurationMs: res.data.analysis_duration_ms,
            fileName: res.data.file_name,
            dieNumber: res.data.die_number || undefined,
            fromCache: res.data.from_cache || false,
            steps: res.data.steps,
          }
          setMessages(prev => [...prev, aiMsg])
        }
        setAiStatus('ready')
      } catch (err: unknown) {
        const axiosErr = err as { response?: { data?: { detail?: string }; status?: number } }
        const errorContent = axiosErr?.response?.data?.detail || 'Error al analizar el archivo.'
        setMessages(prev => [...prev, {
          role: 'system',
          content: errorContent,
          timestamp: new Date(),
        }])
        if (axiosErr?.response?.status === 503) setAiStatus('offline')
      } finally {
        setLoading(false)
        setAnalysisStep('')
      }
      return
    }

    if (!text) return

    const userMsg: Message = { role: 'user', content: text, timestamp: new Date() }
    setMessages(prev => [...prev, userMsg])
    setInput('')
    setLoading(true)

    try {
      if (ragMode) {
        const history = [...messages, userMsg]
          .filter(m => m.role !== 'system')
          .slice(-10)
          .map(m => ({ role: m.role, content: m.content }))

        const res = await api.post('/ai/chat-rag', {
          question: text,
          conversation_history: history,
        })
        const ragSuggestions = getSmartSuggestions(text + ' ' + (res.data.answer || ''), userLevel, currentPath)

        const aiMsg: Message = {
          role: 'assistant',
          content: res.data.answer,
          timestamp: new Date(),
          sources: res.data.context_sources || [],
          entities: res.data.entities_detected || {},
          restrictedTopics: res.data.restricted_topics || [],
          sqlQuery: res.data.sql_query || undefined,
          sqlResult: res.data.sql_result || undefined,
          intent: res.data.intent || undefined,
          latencyMs: res.data.latency_ms || undefined,
          modelUsed: res.data.model || undefined,
          navigation: res.data.navigation || undefined,
          steps: res.data.steps || undefined,
          tutorial: res.data.tutorial || undefined,
          relatedTutorials: res.data.related_tutorials || undefined,
          schemaData: res.data.schema_data || undefined,
          smartSuggestions: ragSuggestions.length > 0 ? ragSuggestions : undefined,
          chartConfig: res.data.chart_config || undefined,
        }
        setMessages(prev => [...prev, aiMsg])
      } else {
        const chatHistory = [...messages, userMsg]
          .filter(m => m.role !== 'system')
          .map(m => ({ role: m.role, content: m.content }))

        const res = await api.post('/ai/chat', {
          messages: chatHistory,
          context_module: currentModule,
        })

        const aiMsg: Message = {
          role: 'assistant',
          content: res.data.content,
          timestamp: new Date(),
          module: res.data.module_context,
        }
        setMessages(prev => [...prev, aiMsg])
      }
      setAiStatus('ready')
    } catch (err: unknown) {
      const axiosErr = err as { response?: { data?: { detail?: string }; status?: number } }
      const errorContent = axiosErr?.response?.data?.detail || 'Error al conectar con IA. Verifica que Ollama esta activo.'
      setMessages(prev => [...prev, {
        role: 'system',
        content: errorContent,
        timestamp: new Date(),
      }])
      if (axiosErr?.response?.status === 503) setAiStatus('offline')
    } finally {
      setLoading(false)
    }
  }

  return {
    messages, input, setInput, loading, aiStatus,
    ragMode, setRagMode, expandedSources, expandedSql,
    attachedFile, attachedFiles, fileModel, setFileModel,
    analysisStep, currentModule,
    toggleSources, toggleSql, handleFileSelect, removeAttachedFile,
    clearChat, handleSend,
  }
}
