import { useState, useRef, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import { useNavigate } from 'react-router-dom'
import { ArrowLeft, Save, Upload, Layers, Brain, CheckCircle, Loader2, MessageSquare, Send, FileText, Image, File as FileIcon, AlertCircle, XCircle } from 'lucide-react'
import { Button, Input } from '../components/ui'
import { useCreateStripDesign, useDies } from '../hooks/useApi'
import { stripDesigns } from '../services/api'
import api from '../services/api'

type IAStatus = 'idle' | 'analyzing' | 'done' | 'error'
type ConfidenceLevel = 'high' | 'medium' | 'low'

interface ExtractedData {
  Descripcion_pieza?: string
  referencia_pieza?: string
  cliente?: string
  material_grade?: string
  material_thickness_mm?: number
  num_stages?: number
  strip_width_mm?: number
  progression_mm?: number
  components_count?: number
  components_summary?: string
  wire_edm_perimeter_mm?: number
  die_reference?: string
}

interface AnalysisResult {
  extracted_data: ExtractedData
  source_files: string[]
  file_details: { name: string; size_bytes: number; type: string; analysis?: string }[]
  confidence: Record<string, ConfidenceLevel>
  ia_status: string
  ia_errors: string[]
  analysis_duration_ms: number
}

function ConfidenceBadge({ level }: { level?: ConfidenceLevel }) {
  const { t } = useTranslation()
  if (!level) return null
  const config = {
    high: { bg: 'bg-green-900/30', text: 'text-green-400', border: 'border-green-500/40', label: t('stripDesignCreate.high') },
    medium: { bg: 'bg-yellow-900/30', text: 'text-yellow-400', border: 'border-yellow-500/40', label: t('stripDesignCreate.medium') },
    low: { bg: 'bg-red-900/30', text: 'text-red-400', border: 'border-red-500/40', label: t('stripDesignCreate.low') },
  }
  const c = config[level]
  return (
    <span className={`inline-flex items-center gap-1 text-[9px] font-bold px-1.5 py-0.5 rounded border ${c.bg} ${c.text} ${c.border} ml-1`}>
      IA: {c.label}
    </span>
  )
}

function FileTypeIcon({ ext }: { ext: string }) {
  if (['.tif', '.tiff', '.png', '.jpg', '.jpeg'].includes(ext)) return <Image size={14} className="text-blue-400" />
  if (['.csv'].includes(ext)) return <FileText size={14} className="text-green-400" />
  if (['.pdf'].includes(ext)) return <FileText size={14} className="text-red-400" />
  if (['.wkf'].includes(ext)) return <FileIcon size={14} className="text-purple-400" />
  return <FileIcon size={14} className="text-gray-500 dark:text-gray-400" />
}

export default function StripDesignCreate() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const createMut = useCreateStripDesign()
  const fileRef = useRef<HTMLInputElement>(null)
  const [uploading, setUploading] = useState(false)
  const [selectedFiles, setSelectedFiles] = useState<File[]>([])
  const [dragOver, setDragOver] = useState(false)

  // IA
  const [iaStatus, setIAStatus] = useState<IAStatus>('idle')
  const [iaProgress, setIAProgress] = useState('')
  const [analysisResult, setAnalysisResult] = useState<AnalysisResult | null>(null)
  const [confidence, setConfidence] = useState<Record<string, ConfidenceLevel>>({})
  const [chatMessages, setChatMessages] = useState<{ role: string; text: string }[]>([])
  const [chatInput, setChatInput] = useState('')
  const [chatLoading, setChatLoading] = useState(false)

  const { data: diesData } = useDies({ page_size: 200 })
  const diesList = (diesData as { items: Record<string, unknown>[] })?.items || []

  const [form, setForm] = useState({
    die_id: '',
    part_description: '',
    part_reference: '',
    customer_name: '',
    material_grade: '',
    material_thickness_mm: '',
    num_stages: '',
    strip_width_mm: '',
    progression_mm: '',
    material_utilization_pct: '',
    scrap_pct: '',
    parts_per_stroke: '1',
    press_force_kn: '',
    press_speed_spm: '',
    cutting_perimeter_mm: '',
    num_cutting_punches: '',
    cutting_force_kn: '',
    strip_length_per_part_mm: '',
    based_on_design_id: '',
    design_rationale: '',
  })

  const [dieSearch, setDieSearch] = useState('')
  const [showDieDropdown, setShowDieDropdown] = useState(false)
  const [selectedDieNumber, setSelectedDieNumber] = useState('')

  const filteredDies = diesList.filter(d =>
    String(d.die_number || '').toLowerCase().includes(dieSearch.toLowerCase())
  ).slice(0, 20)

  const handleChange = (field: string, value: string) => {
    setForm(f => ({ ...f, [field]: value }))
  }

  const ACCEPTED_EXTENSIONS = '.csv,.tif,.tiff,.png,.jpg,.jpeg,.pdf,.wkf'

  const handleFilesSelected = useCallback((fileList: File[]) => {
    if (fileList.length > 5) {
      alert(t('stripDesignCreate.maxFilesAlert', 'Maximo 5 archivos'))
      return
    }
    setSelectedFiles(fileList)
    setIAStatus('idle')
    setAnalysisResult(null)
    setConfidence({})
  }, [t])

  const handleDrop = useCallback((e: React.DragEvent) => {
    e.preventDefault()
    setDragOver(false)
    const files = Array.from(e.dataTransfer.files)
    handleFilesSelected(files)
  }, [handleFilesSelected])

  // IA analiza los archivos con el endpoint dedicado
  const handleAnalyze = async () => {
    if (selectedFiles.length === 0) return
    setIAStatus('analyzing')
    setIAProgress(t('stripDesignCreate.analyzingProgress', 'Enviando archivos al servidor para analisis IA... (puede tardar 2-3 minutos)'))
    setAnalysisResult(null)
    setChatMessages([])

    try {
      const result: AnalysisResult = await stripDesigns.analyzeFiles(selectedFiles)
      setAnalysisResult(result)
      setConfidence(result.confidence || {})

      // Rellenar formulario con datos extraidos
      const data = result.extracted_data
      setForm(f => ({
        ...f,
        part_description: data.Descripcion_pieza || f.part_description,
        part_reference: data.referencia_pieza || f.part_reference,
        customer_name: data.cliente || f.customer_name,
        material_grade: data.material_grade || f.material_grade,
        material_thickness_mm: data.material_thickness_mm != null ? String(data.material_thickness_mm) : f.material_thickness_mm,
        num_stages: data.num_stages != null ? String(data.num_stages) : f.num_stages,
        strip_width_mm: data.strip_width_mm != null ? String(data.strip_width_mm) : f.strip_width_mm,
        progression_mm: data.progression_mm != null ? String(data.progression_mm) : f.progression_mm,
        cutting_perimeter_mm: data.wire_edm_perimeter_mm != null ? String(data.wire_edm_perimeter_mm) : f.cutting_perimeter_mm,
        num_cutting_punches: data.components_count != null ? String(data.components_count) : f.num_cutting_punches,
      }))

      // Auto-selecciónar troquel si se detecto M-XXXX
      if (data.die_reference) {
        const matchedDie = diesList.find(d =>
          String(d.die_number || '').toUpperCase() === data.die_reference?.toUpperCase()
        )
        if (matchedDie) {
          setForm(f => ({ ...f, die_id: String(matchedDie.id) }))
          setSelectedDieNumber(String(matchedDie.die_number))
        }
      }

      setIAStatus('done')
      setIAProgress('')

      const fieldsExtracted = Object.keys(result.extracted_data).length
      const errorsCount = result.ia_errors?.length || 0
      const durationSec = ((result.analysis_duration_ms || 0) / 1000).toFixed(1)
      setChatMessages([{
        role: 'ia',
        text: `He analizado ${result.source_files.length} archivo(s) en ${durationSec}s y he extraido ${fieldsExtracted} campos. `
          + (errorsCount > 0 ? `Hubo ${errorsCount} advertencia(s). ` : '')
          + 'Revisa los campos y corrige lo que necesites. Puedes preguntarme sobre el diseno.'
      }])
    } catch (err) {
      setIAStatus('error')
      setIAProgress('')
      const msg = err instanceof Error ? err.message : 'Error desconocido'
      setChatMessages([{ role: 'ia', text: `Error al analizar: ${msg}. Verifica que Ollama esta activo.` }])
    }
  }

  // Chat con la IA sobre los archivos analizados
  const handleChat = async () => {
    if (!chatInput.trim()) return
    const question = chatInput.trim()
    setChatInput('')
    setChatMessages(prev => [...prev, { role: 'user', text: question }])
    setChatLoading(true)

    try {
      const fullContext = `CONTEXTO IMPORTANTE:
Estoy disenando una banda para troquel de estampacion progresivo.
Datos del diseno actual:
- Pieza: ${form.part_description || 'no especificada'}
- Referencia pieza: ${form.part_reference || 'no especificada'}
- Cliente: ${form.customer_name || 'no especificado'}
- Material: ${form.material_grade || 'no especificado'}
- Espesor: ${form.material_thickness_mm || '?'}mm
- Etapas: ${form.num_stages || '?'}
- Ancho banda: ${form.strip_width_mm || '?'}mm
- Paso: ${form.progression_mm || '?'}mm
- Perimetro corte: ${form.cutting_perimeter_mm || '?'}mm
- Componentes: ${analysisResult?.extracted_data?.components_summary || '?'}

PREGUNTA: ${question}`

      const resp = await api.post('/ai/chat-rag', { question: fullContext }, { timeout: 180000 })
      setChatMessages(prev => [...prev, { role: 'ia', text: resp.data?.answer || 'Sin respuesta' }])
    } catch {
      setChatMessages(prev => [...prev, { role: 'ia', text: 'Error al consultar la IA. Intentalo de nuevo.' }])
    }
    setChatLoading(false)
  }

  const handleSubmit = async () => {
    if (!form.die_id) {
      alert(t('stripDesignCreate.selectDieAlert', 'Seleccióna un troquel'))
      return
    }

    const body: Record<string, unknown> = {
      die_id: form.die_id,
      num_stages: parseInt(form.num_stages) || 1,
      strip_width_mm: parseFloat(form.strip_width_mm) || 0,
      progression_mm: parseFloat(form.progression_mm) || 0,
      material_thickness_mm: parseFloat(form.material_thickness_mm) || 0,
      parts_per_stroke: parseInt(form.parts_per_stroke) || 1,
    }

    if (form.material_grade) body.material_grade = form.material_grade
    if (form.material_utilization_pct) body.material_utilization_pct = parseFloat(form.material_utilization_pct)
    if (form.scrap_pct) body.scrap_pct = parseFloat(form.scrap_pct)
    if (form.press_force_kn) body.press_force_kn = parseFloat(form.press_force_kn)
    if (form.press_speed_spm) body.press_speed_spm = parseInt(form.press_speed_spm)
    if (form.based_on_design_id) body.based_on_design_id = form.based_on_design_id
    if (form.design_rationale) body.design_rationale = form.design_rationale

    createMut.mutate(body as never, {
      onSuccess: async (result: { id: string }) => {
        if (selectedFiles.length > 0 && result?.id) {
          setUploading(true)
          try {
            for (let i = 0; i < Math.min(selectedFiles.length, 5); i++) {
              await stripDesigns.uploadImage(result.id, selectedFiles[i])
            }
          } catch { /* archivos fallaron pero diseno se creo */ }
          setUploading(false)
        }
        navigate(`/strip-designs/${result?.id || ''}`)
      },
    })
  }

  const iaStatusConfig = {
    idle: { color: 'text-gray-500', bg: 'bg-gray-800', label: 'Esperando archivos para analizar', border: 'border-gray-700', icon: 'idle' as const },
    analyzing: { color: 'text-[#c8a96e]', bg: 'bg-amber-900/20', label: 'Analizando... (puede tardar 2-3 minutos)', border: 'border-[#c8a96e]/30', icon: 'spin' as const },
    done: { color: 'text-green-400', bg: 'bg-green-900/20', label: t('stripDesignCreate.analisisCompletado'), border: 'border-green-500/30', icon: 'done' as const },
    error: { color: 'text-red-400', bg: 'bg-red-900/20', label: t('stripDesignCreate.errorEnElAnalisis'), border: 'border-red-500/30', icon: 'error' as const },
  }
  const stCfg = iaStatusConfig[iaStatus]

  const StatusIcon = stCfg.icon === 'spin' ? Loader2 : stCfg.icon === 'done' ? CheckCircle : stCfg.icon === 'error' ? XCircle : AlertCircle

  return (
    <div className="space-y-6 max-w-6xl">
      {/* Header */}
      <div className="flex items-center gap-3">
        <button onClick={() => navigate('/strip-designs')} className="p-2 hover:bg-gray-700 rounded-lg">
          <ArrowLeft size={20} className="text-gray-600 dark:text-gray-300" />
        </button>
        <Layers size={24} className="text-blue-400" />
        <h1 className="text-2xl font-bold text-gray-100">{t('stripDesignCreate.title')}</h1>
      </div>

      {/* ZONA DE UPLOAD - Prominente arriba */}
      <div
        className={`rounded-xl border-2 border-dashed p-6 transition-colors ${
          dragOver
            ? 'border-[#c8a96e] bg-[#c8a96e]/10'
            : 'border-gray-600 bg-gray-800/50 hover:border-gray-500'
        }`}
        onDragOver={(e) => { e.preventDefault(); setDragOver(true) }}
        onDragLeave={() => setDragOver(false)}
        onDrop={handleDrop}
      >
        <div className="flex flex-col md:flex-row items-center gap-4">
          <div className="flex-shrink-0 w-16 h-16 bg-[#c8a96e]/20 rounded-xl flex items-center justify-center">
            <Brain size={32} className="text-[#c8a96e]" />
          </div>
          <div className="flex-1 text-center md:text-left">
            <h2 className="text-lg font-bold text-gray-100">{t('stripDesignCreate.uploadTitle', 'Sube archivos para analisis IA')}</h2>
            <p className="text-sm text-gray-500 dark:text-gray-400 mt-1">
              {t('stripDesignCreate.uploadDescription', 'Arrastra aqui o seleccióna hasta 5 archivos: CSV (componentes VISI), TIF/PNG/JPG (planos), PDF, WKF')}
            </p>
            <p className="text-xs text-gray-600 dark:text-gray-300 mt-0.5">
              {t('stripDesignCreate.uploadHint', 'La IA leera el cajetin del plano, parseara los componentes del CSV y rellenara los campos automaticamente')}
            </p>
          </div>
          <div className="flex flex-col gap-2">
            <input
              ref={fileRef}
              type="file"
              multiple
              accept={ACCEPTED_EXTENSIONS}
              onChange={(e) => {
                const files = e.target.files
                if (files) handleFilesSelected(Array.from(files))
              }}
              className="hidden"
            />
            <button
              onClick={() => fileRef.current?.click()}
              className="px-5 py-2.5 bg-gray-700 hover:bg-gray-600 rounded-lg text-sm text-gray-200 flex items-center gap-2 transition-colors"
            >
              <Upload size={16} className="text-[#c8a96e]" />
              {t('stripDesignCreate.selectFiles', 'Selecciónar archivos')}
            </button>
          </div>
        </div>

        {/* Lista de archivos selecciónados */}
        {selectedFiles.length > 0 && (
          <div className="mt-4 pt-4 border-t border-gray-700">
            <div className="flex flex-wrap gap-2 mb-3">
              {selectedFiles.map((f, i) => {
                const ext = '.' + (f.name.split('.').pop()?.toLowerCase() || '')
                return (
                  <div key={i} className="flex items-center gap-2 bg-gray-700/50 rounded-lg px-3 py-1.5 text-xs text-gray-300">
                    <FileTypeIcon ext={ext} />
                    <span className="font-mono truncate max-w-[200px]">{f.name}</span>
                    <span className="text-gray-600 dark:text-gray-300 whitespace-nowrap">({(f.size / 1024).toFixed(0)} KB)</span>
                  </div>
                )
              })}
            </div>
            <Button
              className="w-full bg-gradient-to-r from-[#c8a96e] to-[#b89a5e] hover:from-[#b89a5e] hover:to-[#a88a4e] text-white border-0 text-base py-3 font-bold"
              onClick={handleAnalyze}
              loading={iaStatus === 'analyzing'}
              disabled={iaStatus === 'analyzing'}
              icon={<Brain size={20} />}
            >
              {iaStatus === 'analyzing' ? t('stripDesignCreate.analyzing', 'Analizando...') : t('stripDesignCreate.analyzeWithAI', 'Analizar con IA')}
            </Button>
          </div>
        )}
      </div>

      {/* Estado IA */}
      <div className={`rounded-xl border ${stCfg.border} ${stCfg.bg} p-4`}>
        <div className="flex items-center gap-3">
          <StatusIcon size={24} className={`${stCfg.color} ${iaStatus === 'analyzing' ? 'animate-spin' : ''}`} />
          <div className="flex-1">
            <p className={`font-semibold text-sm ${stCfg.color}`}>{stCfg.label}</p>
            {iaProgress && <p className="text-xs text-gray-500 dark:text-gray-400 mt-0.5">{iaProgress}</p>}
          </div>
          {analysisResult && (
            <span className="text-xs text-gray-600 dark:text-gray-300">
              {((analysisResult.analysis_duration_ms || 0) / 1000).toFixed(1)}s
            </span>
          )}
        </div>
        {/* Errores/advertencias del analisis */}
        {analysisResult?.ia_errors && analysisResult.ia_errors.length > 0 && (
          <div className="mt-2 space-y-1">
            {analysisResult.ia_errors.map((err, i) => (
              <p key={i} className="text-xs text-yellow-400 flex items-center gap-1">
                <AlertCircle size={10} /> {err}
              </p>
            ))}
          </div>
        )}
      </div>

      <div className="grid grid-cols-1 lg:grid-cols-3 gap-6">
        {/* COLUMNA IZQUIERDA: Chat con IA */}
        <div className="lg:col-span-1 space-y-4">
          {/* Resumen de archivos analizados */}
          {analysisResult && analysisResult.file_details.length > 0 && (
            <div className="bg-gray-800 rounded-xl border border-gray-700 p-4 space-y-2">
              <p className="text-xs font-semibold text-gray-300 uppercase tracking-wider">{t('stripDesignCreate.analyzedFiles', 'Archivos analizados')}</p>
              {analysisResult.file_details.map((fd, i) => (
                <div key={i} className="flex items-center gap-2 text-xs text-gray-500 dark:text-gray-400">
                  <FileTypeIcon ext={fd.type} />
                  <span className="font-mono truncate">{fd.name}</span>
                  <span className="text-gray-600">({(fd.size_bytes / 1024).toFixed(0)}KB)</span>
                  {fd.analysis && (
                    <span className={`px-1.5 py-0.5 rounded text-[9px] font-medium ${
                      fd.analysis.includes('completed') || fd.analysis.includes('parsed') || fd.analysis.includes('analyzed')
                        ? 'bg-green-900/30 text-green-400'
                        : fd.analysis === 'wkf_reference_only'
                        ? 'bg-purple-900/30 text-purple-400'
                        : 'bg-yellow-900/30 text-yellow-400'
                    }`}>
                      {fd.analysis === 'csv_parsed' ? 'CSV parseado' :
                       fd.analysis === 'vision_completed' ? 'Vision OK' :
                       fd.analysis === 'vision_no_data' ? 'Sin datos' :
                       fd.analysis === 'pdf_analyzed' ? 'PDF OK' :
                       fd.analysis === 'pdf_no_data' ? 'Sin datos' :
                       fd.analysis === 'wkf_reference_only' ? 'Referencia' :
                       fd.analysis}
                    </span>
                  )}
                </div>
              ))}
              {/* Resumen componentes */}
              {analysisResult.extracted_data.components_summary && (
                <div className="mt-2 pt-2 border-t border-gray-700">
                  <p className="text-[10px] text-gray-600 dark:text-gray-300 uppercase">{t('stripDesignCreate.detectedComponents', 'Componentes detectados')}</p>
                  <p className="text-xs text-gray-300">{analysisResult.extracted_data.components_summary}</p>
                </div>
              )}
            </div>
          )}

          {/* Chat con la IA */}
          {iaStatus === 'done' && (
            <div className="bg-gray-800 rounded-xl border border-gray-700 p-4 space-y-3">
              <p className="text-sm font-semibold text-gray-200">
                <MessageSquare size={16} className="inline mr-2 text-[#c8a96e]" />
                {t('stripDesignCreate.designQuestions', 'Preguntas sobre el diseno')}
              </p>
              <div className="max-h-64 overflow-y-auto space-y-2">
                {chatMessages.map((msg, i) => (
                  <div key={i} className={`text-xs p-2 rounded-lg ${msg.role === 'user' ? 'bg-blue-900/30 text-blue-200 ml-4' : 'bg-gray-700 text-gray-300 mr-4'}`}>
                    {msg.text}
                  </div>
                ))}
                {chatLoading && (
                  <div className="text-xs p-2 rounded-lg bg-gray-700 text-gray-500 dark:text-gray-400 mr-4 flex items-center gap-2">
                    <Loader2 size={12} className="animate-spin" /> {t('stripDesignCreate.thinking', 'Pensando...')}
                  </div>
                )}
              </div>
              <div className="flex gap-2">
                <input
                  type="text"
                  className="flex-1 border rounded-lg px-3 py-2 text-sm bg-gray-900 border-gray-600 text-gray-200 placeholder-gray-500"
                  placeholder={t('stripDesignCreate.designQuestionPlaceholder', 'Pregunta sobre la banda...')}
                  value={chatInput}
                  onChange={(e) => setChatInput(e.target.value)}
                  onKeyDown={(e) => e.key === 'Enter' && handleChat()}
                />
                <button onClick={handleChat} disabled={chatLoading} className="p-2 bg-[#c8a96e] rounded-lg hover:bg-[#b89a5e] disabled:opacity-50">
                  <Send size={16} className="text-white" />
                </button>
              </div>
            </div>
          )}
        </div>

        {/* COLUMNA DERECHA: Formulario (rellenado por IA) */}
        <div className="lg:col-span-2 bg-gray-800 rounded-xl border border-gray-700 p-6 space-y-5">
          <p className="text-sm text-gray-500 dark:text-gray-400">
            {iaStatus === 'done'
              ? t('stripDesignCreate.fieldsFilledByAI', 'Campos rellenados por la IA. Revisa y modifica lo que necesites.')
              : t('stripDesignCreate.fieldsWillBeFilled', 'Los campos se rellenaran automaticamente cuando la IA analice los archivos')}
          </p>

          {/* Troquel */}
          <div>
            <label className="block text-sm font-medium text-gray-300 mb-1">
              {t('stripDesignCreate.die', 'Troquel')}
              {confidence.die_reference && <ConfidenceBadge level={confidence.die_reference} />}
            </label>
            <div className="relative">
              <input
                type="text"
                className="w-full border rounded-lg px-3 py-2 text-sm bg-gray-900 border-gray-600 text-gray-200"
                placeholder={t('stripDesignCreate.searchDiePlaceholder', 'Buscar troquel...')}
                value={dieSearch || selectedDieNumber}
                onChange={(e) => { setDieSearch(e.target.value); setSelectedDieNumber(''); setShowDieDropdown(true); if (!e.target.value) handleChange('die_id', '') }}
                onFocus={() => setShowDieDropdown(true)}
              />
              {showDieDropdown && filteredDies.length > 0 && (
                <div className="absolute z-10 w-full mt-1 bg-gray-800 border border-gray-600 rounded-lg shadow-lg max-h-48 overflow-y-auto">
                  {filteredDies.map(d => (
                    <button key={String(d.id)} className="w-full text-left px-3 py-2 text-sm hover:bg-gray-700 text-gray-200"
                      onClick={() => { handleChange('die_id', String(d.id)); setSelectedDieNumber(String(d.die_number)); setDieSearch(''); setShowDieDropdown(false) }}>
                      <span className="font-mono font-semibold">{String(d.die_number)}</span>
                      <span className="text-xs text-gray-600 dark:text-gray-300 ml-2">{String(d.status || '')}</span>
                    </button>
                  ))}
                </div>
              )}
            </div>
          </div>

          {/* Pieza + Cliente (del cajetin) */}
          <div className="grid grid-cols-3 gap-3">
            <div>
              <label className="block text-xs text-gray-500 dark:text-gray-400 mb-1">
                Descripción Pieza
                <ConfidenceBadge level={confidence.Descripcion_pieza} />
              </label>
              <Input placeholder={t('stripDesignCreate.partDescPlaceholder')} value={form.part_description} onChange={(e) => handleChange('part_description', e.target.value)} />
            </div>
            <div>
              <label className="block text-xs text-gray-500 dark:text-gray-400 mb-1">
                Referencia / Código Pieza
                <ConfidenceBadge level={confidence.referencia_pieza} />
              </label>
              <Input placeholder={t('stripDesignCreate.partRefPlaceholder')} value={form.part_reference} onChange={(e) => handleChange('part_reference', e.target.value)} />
            </div>
            <div>
              <label className="block text-xs text-gray-500 dark:text-gray-400 mb-1">
                Cliente
                <ConfidenceBadge level={confidence.cliente} />
              </label>
              <Input placeholder={t('stripDesignCreate.customerPlaceholder')} value={form.customer_name} onChange={(e) => handleChange('customer_name', e.target.value)} />
            </div>
          </div>

          {/* Material + Espesor + Etapas */}
          <div className="grid grid-cols-3 gap-3">
            <div>
              <label className="block text-xs text-gray-500 dark:text-gray-400 mb-1">
                Material
                <ConfidenceBadge level={confidence.material_grade} />
              </label>
              <Input placeholder="DC01..." value={form.material_grade} onChange={(e) => handleChange('material_grade', e.target.value)} />
            </div>
            <div>
              <label className="block text-xs text-gray-500 dark:text-gray-400 mb-1">
                Espesor (mm)
                <ConfidenceBadge level={confidence.material_thickness_mm} />
              </label>
              <Input type="number" step="0.001" placeholder="1.500" value={form.material_thickness_mm} onChange={(e) => handleChange('material_thickness_mm', e.target.value)} />
            </div>
            <div>
              <label className="block text-xs text-gray-500 dark:text-gray-400 mb-1">
                N. Etapas
                <ConfidenceBadge level={confidence.num_stages} />
              </label>
              <Input type="number" min="1" placeholder="12" value={form.num_stages} onChange={(e) => handleChange('num_stages', e.target.value)} />
            </div>
          </div>

          {/* Banda */}
          <div className="grid grid-cols-3 gap-3">
            <div>
              <label className="block text-xs text-gray-500 dark:text-gray-400 mb-1">
                Ancho Banda (mm)
                <ConfidenceBadge level={confidence.strip_width_mm} />
              </label>
              <Input type="number" step="0.001" placeholder="250" value={form.strip_width_mm} onChange={(e) => handleChange('strip_width_mm', e.target.value)} />
            </div>
            <div>
              <label className="block text-xs text-gray-500 dark:text-gray-400 mb-1">
                Paso (mm)
                <ConfidenceBadge level={confidence.progression_mm} />
              </label>
              <Input type="number" step="0.001" placeholder="45" value={form.progression_mm} onChange={(e) => handleChange('progression_mm', e.target.value)} />
            </div>
            <div>
              <label className="block text-xs text-gray-500 dark:text-gray-400 mb-1">Piezas/Golpe</label>
              <Input type="number" min="1" value={form.parts_per_stroke} onChange={(e) => handleChange('parts_per_stroke', e.target.value)} />
            </div>
          </div>

          {/* Eficiencia */}
          <div className="grid grid-cols-2 gap-3">
            <div>
              <label className="block text-xs text-gray-500 dark:text-gray-400 mb-1">Aprovechamiento (%)</label>
              <Input type="number" step="0.01" placeholder="78.5" value={form.material_utilization_pct} onChange={(e) => handleChange('material_utilization_pct', e.target.value)} />
            </div>
            <div>
              <label className="block text-xs text-gray-500 dark:text-gray-400 mb-1">Scrap (%)</label>
              <Input type="number" step="0.01" placeholder="21.5" value={form.scrap_pct} onChange={(e) => handleChange('scrap_pct', e.target.value)} />
            </div>
          </div>

          {/* Prensa */}
          <div className="grid grid-cols-2 gap-3">
            <div>
              <label className="block text-xs text-gray-500 dark:text-gray-400 mb-1">Fuerza Prensa (kN)</label>
              <Input type="number" placeholder="2500" value={form.press_force_kn} onChange={(e) => handleChange('press_force_kn', e.target.value)} />
            </div>
            <div>
              <label className="block text-xs text-gray-500 dark:text-gray-400 mb-1">Velocidad (spm)</label>
              <Input type="number" placeholder="45" value={form.press_speed_spm} onChange={(e) => handleChange('press_speed_spm', e.target.value)} />
            </div>
          </div>

          {/* Perimetro de corte y punzones */}
          <div className="grid grid-cols-2 md:grid-cols-4 gap-3">
            <div>
              <label className="block text-xs text-gray-500 dark:text-gray-400 mb-1">
                Perimetro Corte Total (mm)
                <ConfidenceBadge level={confidence.wire_edm_perimeter_mm} />
              </label>
              <Input type="number" step="0.1" placeholder="850.5" value={form.cutting_perimeter_mm} onChange={(e) => handleChange('cutting_perimeter_mm', e.target.value)} />
            </div>
            <div>
              <label className="block text-xs text-gray-500 dark:text-gray-400 mb-1">
                N. Componentes
                <ConfidenceBadge level={confidence.components_count} />
              </label>
              <Input type="number" min="0" placeholder="44" value={form.num_cutting_punches} onChange={(e) => handleChange('num_cutting_punches', e.target.value)} />
            </div>
            <div>
              <label className="block text-xs text-gray-500 dark:text-gray-400 mb-1">Fuerza Corte (kN)</label>
              <Input type="number" step="0.1" placeholder="1200" value={form.cutting_force_kn} onChange={(e) => handleChange('cutting_force_kn', e.target.value)} />
            </div>
            <div>
              <label className="block text-xs text-gray-500 dark:text-gray-400 mb-1">Long. Banda/Pieza (mm)</label>
              <Input type="number" step="0.1" placeholder="45" value={form.strip_length_per_part_mm} onChange={(e) => handleChange('strip_length_per_part_mm', e.target.value)} />
            </div>
          </div>

          {/* Know-How */}
          <div>
            <label className="block text-xs text-gray-500 dark:text-gray-400 mb-1">{t('stripDesignCreate.designNotesLabel')}</label>
            <textarea
              className="w-full border rounded-lg px-3 py-2 text-sm bg-gray-900 border-gray-600 text-gray-200"
              rows={3}
              placeholder={t('stripDesignCreate.designNotesPlaceholder')}
              value={form.design_rationale}
              onChange={(e) => handleChange('design_rationale', e.target.value)}
            />
          </div>

          {/* Guardar */}
          <div className="flex justify-end gap-3 pt-3 border-t border-gray-700">
            <Button variant="secondary" onClick={() => navigate('/strip-designs')}>{t('stripDesignCreate.cancel', 'Cancelar')}</Button>
            <Button icon={<Save size={16} />} onClick={handleSubmit} loading={createMut.isPending || uploading}>
              {t('stripDesignCreate.saveDesign', 'Guardar Diseño')}
            </Button>
          </div>
        </div>
      </div>
    </div>
  )
}
