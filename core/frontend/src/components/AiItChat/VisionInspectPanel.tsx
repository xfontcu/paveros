/**
 * VisionInspectPanel - AiItChat
 * Image upload, inspection type selector, analyze button,
 * verdict display, and recent inspections list.
 */
import { useState, useRef, useCallback } from 'react'
import {
  Upload, Camera, Eye, Loader2,
  CheckCircle2, AlertTriangle, XCircle, ChevronDown,
} from 'lucide-react'
import { useVisionInspect, useVisionInspections, type VisionInspection } from '../../hooks/useAiApi'

interface Props {
  modelId?: string
}

const inspectionTypes = [
  { value: 'surface_defect', label: 'Defecto superficial' },
  { value: 'dimensional', label: 'Control dimensional' },
  { value: 'color_match', label: 'Coincidencia color' },
  { value: 'crack_detection', label: 'Deteccion grietas' },
  { value: 'wear_analysis', label: 'Análisis desgaste' },
  { value: 'assembly_check', label: 'Verificación montaje' },
  { value: 'general', label: 'Inspección general' },
]

const verdictConfig: Record<string, { icon: typeof CheckCircle2; color: string; bg: string; border: string }> = {
  OK:      { icon: CheckCircle2, color: 'text-green-400',  bg: 'bg-green-900/40',  border: 'border-green-700' },
  WARNING: { icon: AlertTriangle, color: 'text-yellow-400', bg: 'bg-yellow-900/40', border: 'border-yellow-700' },
  REJECT:  { icon: XCircle,      color: 'text-red-400',    bg: 'bg-red-900/40',    border: 'border-red-700' },
}

export default function VisionInspectPanel({ modelId }: Props) {
  const [selectedFile, setSelectedFile] = useState<File | null>(null)
  const [preview, setPreview] = useState<string | null>(null)
  const [inspectionType, setInspectionType] = useState('general')
  const [result, setResult] = useState<VisionInspection | null>(null)
  const [dragOver, setDragOver] = useState(false)
  const fileInputRef = useRef<HTMLInputElement>(null)

  const inspectMutation = useVisionInspect()
  const { data: recentInspections } = useVisionInspections(10)

  const handleFileSelect = useCallback((file: File) => {
    setSelectedFile(file)
    setResult(null)
    const reader = new FileReader()
    reader.onload = (e) => setPreview(e.target?.result as string)
    reader.readAsDataURL(file)
  }, [])

  const handleDrop = useCallback((e: React.DragEvent) => {
    e.preventDefault()
    setDragOver(false)
    const file = e.dataTransfer.files[0]
    if (file && file.type.startsWith('image/')) {
      handleFileSelect(file)
    }
  }, [handleFileSelect])

  const handleAnalyze = async () => {
    if (!selectedFile) return
    try {
      const data = await inspectMutation.mutateAsync({
        image: selectedFile,
        inspection_type: inspectionType,
        model_id: modelId,
      })
      setResult(data)
    } catch {
      // handled by mutation
    }
  }

  return (
    <div className="h-full flex flex-col bg-gray-900 overflow-y-auto">
      <div className="p-4 space-y-4">
        {/* Header */}
        <div className="flex items-center gap-2">
          <Eye size={16} className="text-amber-400" />
          <span className="text-sm font-semibold text-white">Vision Inspector</span>
        </div>

        {/* Drop zone / image preview */}
        <div
          onDragOver={(e) => { e.preventDefault(); setDragOver(true) }}
          onDragLeave={() => setDragOver(false)}
          onDrop={handleDrop}
          onClick={() => fileInputRef.current?.click()}
          className={`relative cursor-pointer border-2 border-dashed rounded-xl p-4 text-center transition-colors ${
            dragOver
              ? 'border-amber-400 bg-amber-900/20'
              : 'border-gray-700 hover:border-gray-500 bg-gray-800/50'
          }`}
        >
          <input
            ref={fileInputRef}
            type="file"
            accept="image/*"
            className="hidden"
            onChange={(e) => {
              const file = e.target.files?.[0]
              if (file) handleFileSelect(file)
            }}
          />
          {preview ? (
            <img
              src={preview}
              alt="Preview"
              className="max-h-48 mx-auto rounded-lg object-contain"
            />
          ) : (
            <div className="py-6">
              <Upload size={32} className="mx-auto text-gray-600 dark:text-gray-300 mb-2" />
              <p className="text-xs text-gray-500 dark:text-gray-400">Arrastra una imagen o haz clic para selecciónar</p>
              <p className="text-[10px] text-gray-600 mt-1">PNG, JPG, BMP, TIFF</p>
            </div>
          )}
        </div>

        {/* Inspection type selector */}
        <div>
          <label className="block text-xs text-gray-500 dark:text-gray-400 mb-1">Tipo de Inspección</label>
          <div className="relative">
            <select
              value={inspectionType}
              onChange={(e) => setInspectionType(e.target.value)}
              className="w-full appearance-none bg-gray-800 border border-gray-700 text-gray-200 text-sm rounded-lg px-3 py-2 pr-8 focus:outline-none focus:border-amber-500"
            >
              {inspectionTypes.map(t => (
                <option key={t.value} value={t.value}>{t.label}</option>
              ))}
            </select>
            <ChevronDown size={14} className="absolute right-2.5 top-1/2 -translate-y-1/2 text-gray-600 dark:text-gray-300 pointer-events-none" />
          </div>
        </div>

        {/* Analyze button */}
        <button
          onClick={handleAnalyze}
          disabled={!selectedFile || inspectMutation.isPending}
          className="w-full flex items-center justify-center gap-2 px-4 py-2.5 bg-amber-700 hover:bg-amber-600 text-white rounded-lg text-sm font-medium transition-colors disabled:opacity-50 disabled:cursor-not-allowed"
        >
          {inspectMutation.isPending ? (
            <Loader2 size={16} className="animate-spin" />
          ) : (
            <Camera size={16} />
          )}
          Analizar
        </button>

        {/* Inspection error */}
        {inspectMutation.isError && (
          <div className="p-3 bg-red-900/30 border border-red-800 rounded-lg text-xs text-red-300">
            Error al analizar imagen. Intenta de nuevo.
          </div>
        )}

        {/* Result */}
        {result && (
          <div className="space-y-3">
            {/* Verdict badge */}
            {(() => {
              const v = verdictConfig[result.verdict] || verdictConfig.OK
              const Icon = v.icon
              return (
                <div className={`flex items-center justify-between p-3 rounded-lg border ${v.bg} ${v.border}`}>
                  <div className="flex items-center gap-2">
                    <Icon size={20} className={v.color} />
                    <span className={`text-sm font-bold ${v.color}`}>{result.verdict}</span>
                  </div>
                  <span className={`text-lg font-bold ${v.color}`}>
                    {(result.confidence * 100).toFixed(1)}%
                  </span>
                </div>
              )
            })()}

            {/* Defects list */}
            {result.defects.length > 0 && (
              <div>
                <h4 className="text-xs font-semibold text-gray-500 dark:text-gray-400 mb-2">Defectos detectados</h4>
                <div className="space-y-1.5">
                  {result.defects.map((d, i) => (
                    <div key={i} className="flex items-center justify-between px-3 py-1.5 bg-gray-800 rounded-lg text-xs">
                      <span className="text-gray-200">{d.name}</span>
                      <div className="flex items-center gap-2">
                        {d.location && (
                          <span className="text-gray-600 dark:text-gray-300">{d.location}</span>
                        )}
                        <span className={
                          d.severity === 'critical' ? 'text-red-400' :
                          d.severity === 'major' ? 'text-orange-400' :
                          d.severity === 'minor' ? 'text-yellow-400' : 'text-gray-500 dark:text-gray-400'
                        }>
                          {d.severity}
                        </span>
                      </div>
                    </div>
                  ))}
                </div>
              </div>
            )}
          </div>
        )}

        {/* Recent inspections */}
        {recentInspections && recentInspections.length > 0 && (
          <div>
            <h4 className="text-xs font-semibold text-gray-500 dark:text-gray-400 mb-2 mt-4">Inspecciónes recientes</h4>
            <div className="space-y-1.5 max-h-48 overflow-y-auto">
              {recentInspections.map(insp => {
                const v = verdictConfig[insp.verdict] || verdictConfig.OK
                const Icon = v.icon
                return (
                  <div key={insp.id} className="flex items-center gap-2 px-3 py-2 bg-gray-800 rounded-lg text-xs">
                    <Icon size={14} className={v.color} />
                    <div className="flex-1 min-w-0">
                      <span className="text-gray-300 truncate block">
                        {inspectionTypes.find(t => t.value === insp.inspection_type)?.label || insp.inspection_type}
                      </span>
                      <span className="text-[10px] text-gray-600 dark:text-gray-300">
                        {new Date(insp.created_at).toLocaleString('es-ES', { day: '2-digit', month: '2-digit', hour: '2-digit', minute: '2-digit' })}
                      </span>
                    </div>
                    <span className={`font-bold ${v.color}`}>
                      {(insp.confidence * 100).toFixed(0)}%
                    </span>
                  </div>
                )
              })}
            </div>
          </div>
        )}
      </div>
    </div>
  )
}
