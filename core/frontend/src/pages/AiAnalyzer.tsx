/**
 * AiAnalyzer - Página dedicada de análisis de archivos con IA
 * PaverBD
 *
 * Soporta drag & drop, selección de modelo, historial local,
 * y preview de archivos CSV/imágenes.
 */
import { useState, useRef, useCallback, useEffect, type DragEvent, type ChangeEvent } from 'react'
import { useTranslation } from 'react-i18next'
import { clsx } from 'clsx'
import api from '../services/api'
import {
  Brain, Upload, FileText, Image, Table2, Loader2, Send, Trash2,
  Clock, Zap, Eye, Cpu, RotateCcw, X,
} from 'lucide-react'
import { PageHeader } from '../components/ui/PageHeader'

// ── Types ──────────────────────────────────────────────────────────────

interface AnalysisResult {
  id: string
  fileName: string
  fileType: string
  fileSizeBytes: number
  question: string
  answer: string
  modelUsed: string
  analysisDurationMs: number
  timestamp: string
}

interface AiModel {
  name: string
  size_gb: number
  modified_at: string
}

// ── Constants ──────────────────────────────────────────────────────────

const FILE_ACCEPT = '.csv,.xlsx,.xls,.docx,.doc,.pdf,.png,.jpg,.jpeg,.bmp,.gif,.txt,.sql,.json,.xml,.py,.md,.log'
const MAX_FILE_SIZE = 50 * 1024 * 1024 // 50 MB
const HISTORY_KEY = 'paver_ai_analysis_history'
const MAX_HISTORY = 20

const MODEL_OPTIONS = [
  { value: 'auto', label: 'Auto (recomendado)', desc: 'El sistema elige el mejor modelo', icon: Zap },
  { value: '7b', label: '7B Rapido', desc: 'paverbd-experts:7b — rapido, conoce PaverBD', icon: Zap },
  { value: '32b', label: '32B Potente', desc: 'qwen2.5-coder:32b — analiza archivos complejos', icon: Cpu },
  { value: 'vision', label: 'Vision', desc: 'llama3.2-vision — analiza imagenes y fotos de piezas', icon: Eye },
]

// ── Helpers ────────────────────────────────────────────────────────────

function formatFileSize(bytes: number): string {
  if (bytes < 1024) return `${bytes} B`
  if (bytes < 1024 * 1024) return `${(bytes / 1024).toFixed(1)} KB`
  return `${(bytes / (1024 * 1024)).toFixed(1)} MB`
}

function formatDuration(ms: number): string {
  if (ms < 1000) return `${ms} ms`
  return `${(ms / 1000).toFixed(1)} s`
}

function getFileIcon(ext: string) {
  if (['.png', '.jpg', '.jpeg', '.bmp', '.gif', '.webp'].includes(ext)) return Image
  if (['.csv', '.xlsx', '.xls'].includes(ext)) return Table2
  return FileText
}

function loadHistory(): AnalysisResult[] {
  try {
    const raw = localStorage.getItem(HISTORY_KEY)
    return raw ? JSON.parse(raw) : []
  } catch {
    return []
  }
}

function saveHistory(history: AnalysisResult[]) {
  try {
    localStorage.setItem(HISTORY_KEY, JSON.stringify(history.slice(0, MAX_HISTORY)))
  } catch { /* ignore quota errors */ }
}

// ── Component ──────────────────────────────────────────────────────────

export default function AiAnalyzer() {
  const { t } = useTranslation()
  const [selectedFile, setSelectedFile] = useState<File | null>(null)
  const [filePreview, setFilePreview] = useState<string | null>(null)
  const [question, setQuestion] = useState('')
  const [model, setModel] = useState('auto')
  const [loading, setLoading] = useState(false)
  const [result, setResult] = useState<AnalysisResult | null>(null)
  const [error, setError] = useState<string | null>(null)
  const [history, setHistory] = useState<AnalysisResult[]>(loadHistory)
  const [showHistory, setShowHistory] = useState(false)
  const [dragOver, setDragOver] = useState(false)
  const [models, setModels] = useState<AiModel[]>([])
  const fileInputRef = useRef<HTMLInputElement>(null)

  // Cargar modelos disponibles
  useEffect(() => {
    api.get('/ai/models')
      .then(res => setModels(res.data))
      .catch(() => { /* silencioso */ })
  }, [])

  // Generar preview del archivo
  useEffect(() => {
    if (!selectedFile) {
      setFilePreview(null)
      return
    }
    const ext = selectedFile.name.split('.').pop()?.toLowerCase() || ''
    if (['png', 'jpg', 'jpeg', 'gif', 'bmp', 'webp'].includes(ext)) {
      const url = URL.createObjectURL(selectedFile)
      setFilePreview(url)
      return () => URL.revokeObjectURL(url)
    } else if (['csv', 'txt', 'sql', 'json', 'xml', 'py', 'md', 'log'].includes(ext)) {
      const reader = new FileReader()
      reader.onload = (e) => {
        const text = e.target?.result as string
        setFilePreview(text.slice(0, 2000))
      }
      reader.readAsText(selectedFile)
    } else {
      setFilePreview(null)
    }
  }, [selectedFile])

  const handleFileSelect = useCallback((file: File) => {
    if (file.size > MAX_FILE_SIZE) {
      setError(t('aiAnalyzer.fileTooLarge', { size: formatFileSize(file.size) }))
      return
    }
    setSelectedFile(file)
    setResult(null)
    setError(null)
  }, [t])

  function onFileInput(e: ChangeEvent<HTMLInputElement>) {
    const f = e.target.files?.[0]
    if (f) handleFileSelect(f)
    if (fileInputRef.current) fileInputRef.current.value = ''
  }

  function onDragOver(e: DragEvent) {
    e.preventDefault()
    setDragOver(true)
  }

  function onDragLeave(e: DragEvent) {
    e.preventDefault()
    setDragOver(false)
  }

  function onDrop(e: DragEvent) {
    e.preventDefault()
    setDragOver(false)
    const f = e.dataTransfer.files?.[0]
    if (f) handleFileSelect(f)
  }

  async function handleAnalyze() {
    if (!selectedFile || loading) return
    setLoading(true)
    setError(null)
    setResult(null)

    try {
      const formData = new FormData()
      formData.append('file', selectedFile)
      formData.append('question', question || 'Analiza este archivo y dame un resumen detallado')
      formData.append('model', model)

      const res = await api.post('/ai/analyze-file', formData, {
        headers: { 'Content-Type': 'multipart/form-data' },
        timeout: 300000,
      })

      const analysisResult: AnalysisResult = {
        id: `${Date.now()}-${Math.random().toString(36).slice(2, 8)}`,
        fileName: res.data.file_name,
        fileType: res.data.file_type,
        fileSizeBytes: res.data.file_size_bytes,
        question: question || 'Analiza este archivo y dame un resumen detallado',
        answer: res.data.answer,
        modelUsed: res.data.model_used,
        analysisDurationMs: res.data.analysis_duration_ms,
        timestamp: new Date().toISOString(),
      }

      setResult(analysisResult)

      // Guardar en historial
      const newHistory = [analysisResult, ...history].slice(0, MAX_HISTORY)
      setHistory(newHistory)
      saveHistory(newHistory)
    } catch (err: unknown) {
      const axiosErr = err as { response?: { data?: { detail?: string } } }
      setError(axiosErr?.response?.data?.detail || 'Error al analizar el archivo. Verifica que Ollama esta activo.')
    } finally {
      setLoading(false)
    }
  }

  function clearAll() {
    setSelectedFile(null)
    setFilePreview(null)
    setQuestion('')
    setResult(null)
    setError(null)
  }

  function loadFromHistory(item: AnalysisResult) {
    setResult(item)
    setShowHistory(false)
  }

  function clearHistory() {
    setHistory([])
    saveHistory([])
  }

  const ext = selectedFile ? ('.' + (selectedFile.name.split('.').pop()?.toLowerCase() || '')) : ''
  const FileIcon = ext ? getFileIcon(ext) : FileText
  const isImage = ['.png', '.jpg', '.jpeg', '.bmp', '.gif', '.webp'].includes(ext)

  return (
    <div className="space-y-6">
      {/* Header */}
      <PageHeader
        title={t('aiAnalyzer.title')}
        subtitle={t('aiAnalyzer.subtitle')}
        actions={<div className="flex items-center gap-2">
          <button
            onClick={() => setShowHistory(!showHistory)}
            className={clsx(
              'flex items-center gap-1.5 px-3 py-2 rounded-lg text-sm transition-colors',
              showHistory ? 'bg-paver-blue text-white' : 'bg-gray-100 text-gray-600 hover:bg-gray-200'
            )}
          >
            <Clock size={14} />
            {t('aiAnalyzer.history')} ({history.length})
          </button>
          {models.length > 0 && (
            <div className="hidden sm:flex items-center gap-1 text-[10px] text-gray-500 dark:text-gray-400">
              <span className="w-1.5 h-1.5 rounded-full bg-green-500" />
              {models.length} {t('aiAnalyzer.models')}
            </div>
          )}
        </div>}
      />

      <div className="grid grid-cols-1 lg:grid-cols-3 gap-6">
        {/* Panel izquierdo: Upload + Config */}
        <div className="lg:col-span-1 space-y-4">
          {/* Zona de drop */}
          <div
            onDragOver={onDragOver}
            onDragLeave={onDragLeave}
            onDrop={onDrop}
            onClick={() => !selectedFile && fileInputRef.current?.click()}
            className={clsx(
              'border-2 border-dashed rounded-xl p-6 text-center transition-all cursor-pointer',
              dragOver
                ? 'border-paver-blue bg-paver-blue/5 scale-[1.02]'
                : selectedFile
                ? 'border-green-300 bg-green-50/50'
                : 'border-gray-200 bg-white hover:border-paver-blue/40 hover:bg-gray-50'
            )}
          >
            <input
              ref={fileInputRef}
              type="file"
              accept={FILE_ACCEPT}
              onChange={onFileInput}
              className="hidden"
            />

            {selectedFile ? (
              <div className="space-y-2">
                <div className="w-12 h-12 bg-green-100 rounded-xl flex items-center justify-center mx-auto">
                  <FileIcon size={24} className="text-green-600" />
                </div>
                <p className="text-sm font-medium text-gray-700 truncate">{selectedFile.name}</p>
                <p className="text-xs text-gray-500 dark:text-gray-400">
                  {formatFileSize(selectedFile.size)} &middot; {ext.replace('.', '').toUpperCase()}
                </p>
                <button
                  onClick={(e) => { e.stopPropagation(); clearAll() }}
                  className="text-xs text-red-500 hover:text-red-700 flex items-center gap-1 mx-auto"
                >
                  <X size={12} /> {t('aiAnalyzer.removeFile')}
                </button>
              </div>
            ) : (
              <div className="space-y-2">
                <div className="w-12 h-12 bg-gray-100 rounded-xl flex items-center justify-center mx-auto">
                  <Upload size={24} className="text-gray-500 dark:text-gray-400" />
                </div>
                <p className="text-sm font-medium text-gray-600">{t('aiAnalyzer.dragHere')}</p>
                <p className="text-xs text-gray-500 dark:text-gray-400">
                  {t('aiAnalyzer.clickToSelect')}
                </p>
                <p className="text-[10px] text-gray-300">
                  {t('aiAnalyzer.supportedFormats')}
                </p>
              </div>
            )}
          </div>

          {/* Preview del archivo */}
          {filePreview && selectedFile && (
            <div className="bg-white border border-gray-200 rounded-xl overflow-hidden">
              <div className="px-3 py-2 bg-gray-50 border-b border-gray-100">
                <span className="text-[10px] font-medium text-gray-600 dark:text-gray-300 uppercase">{t('aiAnalyzer.preview')}</span>
              </div>
              {isImage ? (
                <div className="p-2">
                  <img
                    src={filePreview}
                    alt={selectedFile.name}
                    className="w-full h-auto max-h-48 object-contain rounded"
                  />
                </div>
              ) : (
                <pre className="p-3 text-[11px] text-gray-600 overflow-x-auto max-h-48 overflow-y-auto font-mono leading-relaxed">
                  {filePreview}
                </pre>
              )}
            </div>
          )}

          {/* Selector de modelo */}
          <div className="bg-white border border-gray-200 rounded-xl p-4 space-y-3">
            <h3 className="text-sm font-semibold text-gray-700">{t('aiAnalyzer.aiModel')}</h3>
            <div className="space-y-2">
              {MODEL_OPTIONS.map(opt => (
                <label
                  key={opt.value}
                  className={clsx(
                    'flex items-start gap-3 p-2.5 rounded-lg border cursor-pointer transition-all',
                    model === opt.value
                      ? 'border-paver-blue bg-paver-blue/5'
                      : 'border-gray-100 hover:border-gray-200'
                  )}
                >
                  <input
                    type="radio"
                    name="model"
                    value={opt.value}
                    checked={model === opt.value}
                    onChange={e => setModel(e.target.value)}
                    className="mt-0.5 accent-paver-blue"
                  />
                  <div className="flex-1 min-w-0">
                    <div className="flex items-center gap-1.5">
                      <opt.icon size={12} className="text-paver-blue" />
                      <span className="text-xs font-medium text-gray-700">{opt.label}</span>
                    </div>
                    <p className="text-[10px] text-gray-500 dark:text-gray-400 mt-0.5">{opt.desc}</p>
                  </div>
                </label>
              ))}
            </div>
          </div>
        </div>

        {/* Panel derecho: Pregunta + Resultado */}
        <div className="lg:col-span-2 space-y-4">
          {/* Campo de pregunta + boton analizar */}
          <div className="bg-white border border-gray-200 rounded-xl p-4 space-y-3">
            <h3 className="text-sm font-semibold text-gray-700">{t('aiAnalyzer.questionOptional')}</h3>
            <textarea
              value={question}
              onChange={e => setQuestion(e.target.value)}
              placeholder={t('aiAnalyzer.analizaEsteArchivoYDameUnResumenDetallad')}
              rows={3}
              className="w-full text-sm border border-gray-200 rounded-lg px-3 py-2.5 focus:outline-none focus:ring-2 focus:ring-paver-blue/30 resize-none placeholder:text-gray-300"
            />
            <div className="flex items-center justify-between">
              <p className="text-[10px] text-gray-500 dark:text-gray-400">
                {selectedFile
                  ? t('aiAnalyzer.readyToAnalyze', { name: selectedFile.name })
                  : t('aiAnalyzer.selectFileFirst')}
              </p>
              <button
                onClick={handleAnalyze}
                disabled={!selectedFile || loading}
                className={clsx(
                  'flex items-center gap-2 px-5 py-2.5 rounded-lg text-sm font-medium transition-all',
                  selectedFile && !loading
                    ? 'bg-paver-blue text-white hover:bg-paver-blue/90 shadow-sm'
                    : 'bg-gray-100 text-gray-500 dark:text-gray-400 cursor-not-allowed'
                )}
              >
                {loading ? (
                  <>
                    <Loader2 size={14} className="animate-spin" />
                    {t('aiAnalyzer.analyzing')}
                  </>
                ) : (
                  <>
                    <Send size={14} />
                    {t('aiAnalyzer.analyze')}
                  </>
                )}
              </button>
            </div>
          </div>

          {/* Loading state */}
          {loading && (
            <div className="bg-blue-50 border border-blue-100 rounded-xl p-6 text-center">
              <Loader2 size={28} className="animate-spin text-paver-blue mx-auto mb-3" />
              <p className="text-sm font-medium text-gray-700">
                {t('aiAnalyzer.analyzing')} {selectedFile?.name}...
              </p>
              <p className="text-xs text-gray-500 dark:text-gray-400 mt-1">
                {t('aiAnalyzer.model')}: {MODEL_OPTIONS.find(o => o.value === model)?.label || model}
                {model === '32b' && ` — ${t('aiAnalyzer.mayTakeSeveral')}`}
              </p>
            </div>
          )}

          {/* Error */}
          {error && (
            <div className="bg-red-50 border border-red-100 rounded-xl p-4">
              <p className="text-sm text-red-600">{error}</p>
              <button
                onClick={() => setError(null)}
                className="mt-2 text-xs text-red-500 hover:text-red-700 underline"
              >
                {t('aiAnalyzer.close')}
              </button>
            </div>
          )}

          {/* Resultado */}
          {result && !loading && (
            <div className="bg-white border border-gray-200 rounded-xl overflow-hidden">
              <div className="px-4 py-3 bg-gradient-to-r from-paver-blue/5 to-transparent border-b border-gray-100 flex items-center justify-between">
                <div className="flex items-center gap-2">
                  <Brain size={16} className="text-paver-blue" />
                  <span className="text-sm font-semibold text-gray-700">{t('aiAnalyzer.result')}</span>
                </div>
                <div className="flex items-center gap-3 text-[10px] text-gray-500 dark:text-gray-400">
                  <span className="bg-paver-blue/10 text-paver-blue px-2 py-0.5 rounded font-medium">
                    {result.modelUsed}
                  </span>
                  {result.analysisDurationMs > 0 && (
                    <span>{t('aiAnalyzer.duration')}: {formatDuration(result.analysisDurationMs)}</span>
                  )}
                  <span>{formatFileSize(result.fileSizeBytes)}</span>
                </div>
              </div>
              <div className="p-4">
                <div className="prose prose-sm max-w-none">
                  <pre className="whitespace-pre-wrap text-sm text-gray-700 leading-relaxed font-sans">
                    {result.answer}
                  </pre>
                </div>
              </div>
              <div className="px-4 py-2 bg-gray-50 border-t border-gray-100 flex items-center justify-between">
                <span className="text-[10px] text-gray-500 dark:text-gray-400">
                  {result.fileName} &middot; {new Date(result.timestamp).toLocaleString('es-ES')}
                </span>
                <button
                  onClick={clearAll}
                  className="text-xs text-gray-600 dark:text-gray-300 hover:text-paver-blue flex items-center gap-1"
                >
                  <RotateCcw size={10} />
                  {t('aiAnalyzer.newAnalysis')}
                </button>
              </div>
            </div>
          )}

          {/* Historial */}
          {showHistory && (
            <div className="bg-white border border-gray-200 rounded-xl overflow-hidden">
              <div className="px-4 py-3 bg-gray-50 border-b border-gray-100 flex items-center justify-between">
                <div className="flex items-center gap-2">
                  <Clock size={14} className="text-gray-600 dark:text-gray-300" />
                  <span className="text-sm font-semibold text-gray-700">{t('aiAnalyzer.historyTitle')}</span>
                </div>
                {history.length > 0 && (
                  <button
                    onClick={clearHistory}
                    className="text-xs text-red-500 hover:text-red-700 flex items-center gap-1"
                  >
                    <Trash2 size={10} />
                    {t('aiAnalyzer.clear')}
                  </button>
                )}
              </div>
              {history.length === 0 ? (
                <div className="p-6 text-center text-sm text-gray-500 dark:text-gray-400">
                  {t('aiAnalyzer.noHistory')}
                </div>
              ) : (
                <div className="divide-y divide-gray-50 max-h-80 overflow-y-auto">
                  {history.map(item => (
                    <button
                      key={item.id}
                      onClick={() => loadFromHistory(item)}
                      className="w-full text-left px-4 py-3 hover:bg-gray-50 transition-colors"
                    >
                      <div className="flex items-center justify-between">
                        <span className="text-sm font-medium text-gray-700 truncate">{item.fileName}</span>
                        <span className="text-[10px] text-gray-500 dark:text-gray-400 flex-shrink-0 ml-2">
                          {new Date(item.timestamp).toLocaleDateString('es-ES')}
                        </span>
                      </div>
                      <div className="flex items-center gap-2 mt-1">
                        <span className="text-[10px] bg-gray-100 text-gray-600 dark:text-gray-300 px-1.5 py-0.5 rounded">
                          {item.modelUsed}
                        </span>
                        <span className="text-[10px] text-gray-500 dark:text-gray-400 truncate">{item.question}</span>
                      </div>
                    </button>
                  ))}
                </div>
              )}
            </div>
          )}

          {/* Placeholder cuando no hay archivo ni resultado */}
          {!selectedFile && !result && !showHistory && (
            <div className="bg-white border border-gray-200 rounded-xl p-12 text-center">
              <div className="w-16 h-16 bg-gray-100 rounded-2xl flex items-center justify-center mx-auto mb-4">
                <Brain size={32} className="text-gray-300" />
              </div>
              <h3 className="text-lg font-semibold text-gray-600 mb-2">{t('aiAnalyzer.placeholder')}</h3>
              <p className="text-sm text-gray-500 dark:text-gray-400 max-w-md mx-auto mb-6">
                {t('aiAnalyzer.placeholderText')}
              </p>
              <div className="grid grid-cols-2 sm:grid-cols-4 gap-3 max-w-lg mx-auto">
                {[
                  { ext: 'CSV', desc: t('aiAnalyzer.formatCsv') },
                  { ext: 'PDF', desc: t('aiAnalyzer.formatPdf') },
                  { ext: 'XLSX', desc: t('aiAnalyzer.formatXlsx') },
                  { ext: 'IMG', desc: t('aiAnalyzer.formatImg') },
                ].map((item) => (
                  <div key={item.ext} className="bg-gray-50 rounded-lg p-3 text-center">
                    <span className="text-xs font-bold text-paver-blue">{item.ext}</span>
                    <p className="text-[10px] text-gray-500 dark:text-gray-400 mt-0.5">{item.desc}</p>
                  </div>
                ))}
              </div>
            </div>
          )}
        </div>
      </div>
    </div>
  )
}
