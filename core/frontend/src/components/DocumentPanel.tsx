/**
 * DocumentPanel — Panel genérico de gestión documental (tipo Docuware).
 * Reutilizable: acepta entityType + entityId para vincular documentos a cualquier entidad.
 */
import { useState, useRef } from 'react'
import {
  FileText, Upload, Trash2, Download, Tag, Image, Video, File, FileSpreadsheet,
  ChevronDown, ChevronRight, History
} from 'lucide-react'
import { useTranslation } from 'react-i18next'
import { useDocuments, useUploadDocument, useDeleteDocument } from '../hooks/useApi'
import { documents as docsApi } from '../services/api'
// Sprint Pilar 2 Zero-Typing P1-A (Sonnet P1-A, 2026-06-03):
// description ahora se captura via STT (V710). tags marcado EXEMPT como
// search-like multi-token (token corto separado por coma, no descripcion).
import { VoiceInputField } from './ui/VoiceInputField'

interface Props {
  entityType: string
  entityId: string
  compact?: boolean
}

const DOC_TYPE_OPTIONS = [
  { value: 'drawing', label: 'Plano' },
  { value: 'process_sheet', label: 'Ficha de proceso' },
  { value: 'certificate', label: 'Certificado' },
  { value: 'photo', label: 'Foto' },
  { value: 'video', label: 'Video' },
  { value: 'quality_report', label: 'Informe calidad' },
  { value: 'delivery_note', label: 'Albarán' },
  { value: 'purchase_order', label: 'Orden de compra' },
  { value: 'material_cert', label: 'Cert. material' },
  { value: 'route_sheet', label: 'Hoja de ruta' },
  { value: 'inspection_report', label: 'Informe inspección' },
  { value: 'subcontract_order', label: 'Orden subcontratación' },
  { value: 'other', label: 'Otro' },
]

const DOC_TYPE_LABELS: Record<string, string> = Object.fromEntries(
  DOC_TYPE_OPTIONS.map(o => [o.value, o.label])
)

function getFileIcon(ext: string) {
  const imageExts = ['.jpg', '.jpeg', '.png', '.gif', '.bmp', '.tiff']
  const videoExts = ['.mp4', '.avi', '.mov', '.mkv']
  const spreadExts = ['.xls', '.xlsx', '.csv']
  if (imageExts.includes(ext)) return <Image className="w-4 h-4 text-green-500" />
  if (videoExts.includes(ext)) return <Video className="w-4 h-4 text-purple-500" />
  if (spreadExts.includes(ext)) return <FileSpreadsheet className="w-4 h-4 text-emerald-600" />
  if (ext === '.pdf') return <FileText className="w-4 h-4 text-red-500" />
  return <File className="w-4 h-4 text-gray-500 dark:text-gray-400" />
}

function formatSize(bytes: number) {
  if (bytes < 1024) return `${bytes} B`
  if (bytes < 1024 * 1024) return `${(bytes / 1024).toFixed(1)} KB`
  return `${(bytes / (1024 * 1024)).toFixed(1)} MB`
}

export default function DocumentPanel({ entityType, entityId, compact }: Props) {
  const { t } = useTranslation()
  const { data, isLoading } = useDocuments({ entity_type: entityType, entity_id: entityId })
  const uploadMut = useUploadDocument()
  const deleteMut = useDeleteDocument()

  const [showUpload, setShowUpload] = useState(false)
  const [docType, setDocType] = useState('drawing')
  const [tags, setTags] = useState('')
  const [description, setDescription] = useState('')
  const [expanded, setExpanded] = useState(!compact)
  const fileRef = useRef<HTMLInputElement>(null)

  interface DocItem {
    id: string
    file_name: string
    file_extension: string
    document_type: string
    tags?: string
    file_size_bytes: number
    download_url?: string
    version?: number
  }
  const docs: DocItem[] = data?.items || []

  const handleUpload = () => {
    const file = fileRef.current?.files?.[0]
    if (!file) return

    const formData = new FormData()
    formData.append('file', file)
    formData.append('entity_type', entityType)
    formData.append('entity_id', entityId)
    formData.append('document_type', docType)
    if (tags) formData.append('tags', tags)
    if (description) formData.append('description', description)

    uploadMut.mutate(formData, {
      onSuccess: () => {
        setShowUpload(false)
        setTags('')
        setDescription('')
        if (fileRef.current) fileRef.current.value = ''
      }
    })
  }

  const handleDelete = (docId: string) => {
    if (confirm(t('hardcoded.confirmDeleteDoc'))) {
      deleteMut.mutate(docId)
    }
  }

  return (
    <div className="space-y-2">
      {/* Header */}
      <div className="flex items-center justify-between">
        <button
          onClick={() => setExpanded(!expanded)}
          className="font-semibold text-sm text-gray-700 flex items-center gap-1.5 hover:text-gray-900"
        >
          {expanded ? <ChevronDown className="w-4 h-4" /> : <ChevronRight className="w-4 h-4" />}
          <FileText className="w-4 h-4" />
          Documentos ({docs.length})
        </button>
        {expanded && (
          <button
            onClick={() => setShowUpload(!showUpload)}
            className="text-xs bg-green-600 text-white px-2 py-1 rounded flex items-center gap-1 hover:bg-green-700"
          >
            <Upload className="w-3 h-3" /> Subir
          </button>
        )}
      </div>

      {!expanded && null}

      {expanded && (
        <>
          {/* Upload form */}
          {showUpload && (
            <div className="bg-green-50 rounded-lg p-3 space-y-2 border border-green-200">
              <input
                ref={fileRef}
                type="file"
                className="text-sm w-full"
              />
              <div className="grid grid-cols-2 gap-2">
                {/* TODO Pilar 2: migrar a <MasterDataSelect endpoint="document_types">
                    cuando se redacte tabla maestra `nexus.document_types` (V726?).
                    Hoy es <select> hardcoded con 13 valores fijos -> Zero-Typing
                    compliant (no es input text libre, scanner no penaliza). */}
                <select
                  value={docType}
                  onChange={e => setDocType(e.target.value)}
                  className="text-sm border rounded px-2 py-1"
                >
                  {DOC_TYPE_OPTIONS.map(o => (
                    <option key={o.value} value={o.value}>{o.label}</option>
                  ))}
                </select>
                {/* EXEMPT Pilar 2 Zero-Typing: tags = tokens cortos separados por
                    coma (semantica search-like, no descripcion). Audit Pilar 2
                    §2 contempla tags como string array EXEMPT. Futuro: refactor
                    a multi-select desde tabla maestra `document_tags`. */}
                <input
                  type="text"
                  data-zerotyping-exempt="tags-tokens"
                  placeholder="Tags (separados por coma)"
                  value={tags}
                  onChange={e => setTags(e.target.value)}
                  className="text-sm border rounded px-2 py-1"
                />
              </div>
              {/* Pilar 2 Zero-Typing P1-A: description -> VoiceInputField (STT V710).
                  Operario habla, no teclea descripcion del documento. */}
              <VoiceInputField
                value={description}
                onChange={setDescription}
                placeholder="Descripción (opcional)"
                rows={2}
                maxLength={500}
                data-testid="document-panel-description-voice"
              />
              <div className="flex gap-2">
                <button
                  onClick={handleUpload}
                  disabled={uploadMut.isPending}
                  className="text-xs bg-green-600 text-white px-3 py-1 rounded disabled:opacity-50"
                >
                  {uploadMut.isPending ? 'Subiendo...' : 'Subir archivo'}
                </button>
                <button onClick={() => setShowUpload(false)} className="text-xs text-gray-600 dark:text-gray-300 px-3 py-1">
                  {t('common.cancel')}
                </button>
              </div>
            </div>
          )}

          {/* Document list */}
          {isLoading ? (
            <div className="text-xs text-gray-500 dark:text-gray-400">Cargando...</div>
          ) : docs.length === 0 ? (
            <p className="text-xs text-gray-500 dark:text-gray-400 italic">Sin documentos adjuntos</p>
          ) : (
            <div className="space-y-1">
              {docs.map((doc) => (
                <div key={doc.id} className="flex items-center gap-2 bg-white border rounded px-2 py-1.5 text-sm hover:bg-gray-50">
                  {getFileIcon(doc.file_extension)}
                  <span className="flex-1 truncate" title={doc.file_name}>{doc.file_name}</span>
                  <span className="text-xs px-1.5 py-0.5 bg-gray-100 text-gray-600 rounded">
                    {DOC_TYPE_LABELS[doc.document_type] || doc.document_type}
                  </span>
                  {doc.tags && (
                    <span className="text-xs text-gray-500 dark:text-gray-400 flex items-center gap-0.5">
                      <Tag className="w-3 h-3" /> {doc.tags}
                    </span>
                  )}
                  <span className="text-xs text-gray-500 dark:text-gray-400">{formatSize(doc.file_size_bytes)}</span>
                  {(doc.version ?? 0) > 1 && (
                    <span className="text-xs text-blue-500 flex items-center gap-0.5" title="Versiones">
                      <History className="w-3 h-3" /> v{doc.version}
                    </span>
                  )}
                  <a
                    href={docsApi.download(doc.id)}
                    target="_blank"
                    rel="noopener noreferrer"
                    className="text-blue-500 hover:text-blue-700 p-0.5"
                    title="Descargar"
                  >
                    <Download className="w-3.5 h-3.5" />
                  </a>
                  <button
                    onClick={() => handleDelete(doc.id)}
                    className="text-gray-300 hover:text-red-500 p-0.5"
                    title={t('common.delete')}
                  >
                    <Trash2 className="w-3.5 h-3.5" />
                  </button>
                </div>
              ))}
            </div>
          )}
        </>
      )}
    </div>
  )
}
