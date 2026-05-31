/**
 * ComponentAttachmentsPanel — Panel IATF §8.3.5.2 de documentación técnica de componente.
 *
 * Gestiona 3 slots fijos (plano, visi, step) vinculados a engineering.die_components
 * mediante el endpoint /components/{id}/attachments.
 *
 * Director 2026-05-31: aparece en ComponentDetail después de MdctCodificationPanel.
 * - Modo lectura (readonly=true): solo botón descargar, sin replace/delete.
 * - Modo escritura: upload inline con progress + confirm delete.
 *
 * Endpoints requeridos (backend Sonnet implementa en components.py):
 *   POST   /components/{id}/attachments           FormData: attachment_type, file, notes
 *   GET    /components/{id}/attachments?current_only=true
 *   GET    /components/{id}/attachments/{att_id}/download
 *   DELETE /components/{id}/attachments/{att_id}  soft-delete
 */

import { useState, useRef, useCallback, useEffect } from 'react'
import { useTranslation } from 'react-i18next'
import {
  FileText, Box, Layers, Download, RefreshCw, Trash2,
  UploadCloud, AlertTriangle, CheckCircle, Loader2, X,
} from 'lucide-react'
import clsx from 'clsx'
import api, { getErrorMessage } from '../services/api'

// ---------------------------------------------------------------------------
// Tipos
// ---------------------------------------------------------------------------

type AttachmentType = 'drawing' | 'visi' | 'step'

interface Attachment {
  id: string
  attachment_type: AttachmentType
  file_name: string
  file_ext: string
  file_size_bytes: number
  sha256_hash: string
  mime_type: string
  version: number
  is_current: boolean
  uploaded_at: string
  uploaded_by: string   // staff_id
  notes: string | null
}

interface Props {
  componentId: string
  /** Si true, oculta botones replace/delete (vista operario zero-typing) */
  readonly?: boolean
}

// ---------------------------------------------------------------------------
// Configuración de slots
// ---------------------------------------------------------------------------

interface SlotConfig {
  type: AttachmentType
  label: string
  accept: string
  hint: string
  icon: React.ReactNode
}

const SLOTS: SlotConfig[] = [
  {
    type: 'drawing',
    label: 'Plano técnico',
    accept: 'application/pdf,.dwg,.dxf',
    hint: 'PDF · DWG · DXF',
    icon: <FileText className="w-5 h-5" />,
  },
  {
    type: 'visi',
    label: 'Modelo VISI',
    accept: '.wkf',
    hint: 'WKF',
    icon: <Box className="w-5 h-5" />,
  },
  {
    type: 'step',
    label: 'Modelo STEP/STP',
    accept: '.step,.stp',
    hint: 'STEP · STP',
    icon: <Layers className="w-5 h-5" />,
  },
]

const MAX_FILE_BYTES = 50 * 1024 * 1024   // 50 MB
const API_BASE = (import.meta.env.VITE_API_BASE as string | undefined) || '/api/v1'

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

function formatSize(bytes: number): string {
  if (bytes < 1024) return `${bytes} B`
  if (bytes < 1024 * 1024) return `${(bytes / 1024).toFixed(1)} KB`
  return `${(bytes / (1024 * 1024)).toFixed(1)} MB`
}

function formatRelative(iso: string): string {
  try {
    const diff = Date.now() - new Date(iso).getTime()
    const mins = Math.floor(diff / 60_000)
    if (mins < 1) return 'hace un momento'
    if (mins < 60) return `hace ${mins} min`
    const hrs = Math.floor(mins / 60)
    if (hrs < 24) return `hace ${hrs} h`
    const days = Math.floor(hrs / 24)
    if (days === 1) return 'ayer'
    if (days < 30) return `hace ${days} días`
    const months = Math.floor(days / 30)
    if (months < 12) return `hace ${months} meses`
    return `hace ${Math.floor(months / 12)} años`
  } catch {
    return iso
  }
}

function shortHash(hash: string): string {
  return hash.slice(0, 8)
}

function extBadgeColor(ext: string): string {
  const e = ext.toLowerCase().replace('.', '')
  if (e === 'pdf') return 'bg-red-100 text-red-700 dark:bg-red-900/40 dark:text-red-300'
  if (e === 'wkf') return 'bg-purple-100 text-purple-700 dark:bg-purple-900/40 dark:text-purple-300'
  if (e === 'dwg' || e === 'dxf') return 'bg-blue-100 text-blue-700 dark:bg-blue-900/40 dark:text-blue-300'
  if (e === 'step' || e === 'stp') return 'bg-emerald-100 text-emerald-700 dark:bg-emerald-900/40 dark:text-emerald-300'
  return 'bg-gray-100 text-gray-600 dark:bg-gray-700 dark:text-gray-300'
}

// ---------------------------------------------------------------------------
// Sub-componente: estado vacío de un slot
// ---------------------------------------------------------------------------

interface EmptySlotProps {
  slot: SlotConfig
  onUpload: (file: File, notes: string) => void
  uploading: boolean
  uploadProgress: number
  uploadError: string | null
}

function EmptySlot({ slot, onUpload, uploading, uploadProgress, uploadError }: EmptySlotProps) {
  const fileRef = useRef<HTMLInputElement>(null)
  const [pendingFile, setPendingFile] = useState<File | null>(null)
  const [notes, setNotes] = useState('')
  const [sizeError, setSizeError] = useState<string | null>(null)

  const handleFileChange = (e: React.ChangeEvent<HTMLInputElement>) => {
    const f = e.target.files?.[0] ?? null
    setSizeError(null)
    if (f && f.size > MAX_FILE_BYTES) {
      setSizeError(`El archivo supera el límite de 50 MB (${formatSize(f.size)})`)
      if (fileRef.current) fileRef.current.value = ''
      return
    }
    setPendingFile(f)
  }

  const handleSubmit = () => {
    if (!pendingFile) return
    onUpload(pendingFile, notes)
  }

  const handleCancel = () => {
    setPendingFile(null)
    setNotes('')
    setSizeError(null)
    if (fileRef.current) fileRef.current.value = ''
  }

  return (
    <div className="flex flex-col items-center gap-3">
      {!pendingFile ? (
        <>
          {/* Empty state */}
          <button
            type="button"
            onClick={() => fileRef.current?.click()}
            disabled={uploading}
            className={clsx(
              'w-full flex flex-col items-center justify-center gap-2 py-6',
              'border-2 border-dashed border-gray-300 dark:border-gray-600',
              'hover:border-paver-gold dark:hover:border-paver-gold',
              'rounded-lg text-gray-400 dark:text-gray-500',
              'hover:text-paver-gold dark:hover:text-paver-gold',
              'transition-colors disabled:opacity-50 disabled:cursor-not-allowed',
            )}
            aria-label={`Subir ${slot.label}`}
          >
            <UploadCloud className="w-7 h-7" />
            <span className="text-sm font-medium">Subir {slot.label}</span>
            <span className="text-xs text-gray-400 dark:text-gray-500">{slot.hint}</span>
          </button>

          {sizeError && (
            <p className="text-xs text-red-600 dark:text-red-400 flex items-center gap-1">
              <AlertTriangle className="w-3 h-3 flex-shrink-0" />
              {sizeError}
            </p>
          )}
        </>
      ) : (
        /* Preview + notas + confirmar */
        <div className="w-full space-y-2 bg-gray-50 dark:bg-gray-800/50 rounded-lg p-3 border border-gray-200 dark:border-gray-700">
          <div className="flex items-center gap-2 text-sm">
            <CheckCircle className="w-4 h-4 text-green-500 flex-shrink-0" />
            <span className="font-medium truncate">{pendingFile.name}</span>
            <span className="text-xs text-gray-500 dark:text-gray-400 ml-auto flex-shrink-0">
              {formatSize(pendingFile.size)}
            </span>
            <button
              type="button"
              onClick={handleCancel}
              disabled={uploading}
              className="ml-1 text-gray-400 hover:text-gray-600 disabled:opacity-50"
              aria-label="Quitar archivo seleccionado"
            >
              <X className="w-4 h-4" />
            </button>
          </div>

          <textarea
            placeholder="Notas (opcional)"
            value={notes}
            onChange={e => setNotes(e.target.value)}
            disabled={uploading}
            rows={2}
            className={clsx(
              'w-full text-sm rounded border border-gray-300 dark:border-gray-600',
              'bg-white dark:bg-gray-800 text-gray-900 dark:text-gray-100',
              'px-2 py-1.5 resize-none',
              'focus:outline-none focus:ring-1 focus:ring-paver-gold',
              'disabled:opacity-50',
            )}
          />

          {/* Progress bar */}
          {uploading && (
            <div className="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-1.5">
              <div
                className="bg-paver-gold h-1.5 rounded-full transition-all duration-300"
                style={{ width: `${uploadProgress}%` }}
              />
            </div>
          )}

          {uploadError && (
            <p className="text-xs text-red-600 dark:text-red-400 flex items-center gap-1">
              <AlertTriangle className="w-3 h-3 flex-shrink-0" />
              {uploadError}
            </p>
          )}

          <div className="flex justify-end gap-2">
            <button
              type="button"
              onClick={handleCancel}
              disabled={uploading}
              className="text-xs px-3 py-1.5 text-gray-600 dark:text-gray-300 hover:text-gray-900 disabled:opacity-50"
            >
              Cancelar
            </button>
            <button
              type="button"
              onClick={handleSubmit}
              disabled={uploading}
              className={clsx(
                'inline-flex items-center gap-1.5 text-xs px-3 py-1.5 rounded',
                'bg-paver-gold hover:bg-paver-gold/90 text-white font-semibold',
                'disabled:opacity-60 disabled:cursor-not-allowed',
              )}
            >
              {uploading
                ? <><Loader2 className="w-3 h-3 animate-spin" /> Subiendo…</>
                : <><UploadCloud className="w-3 h-3" /> Subir</>
              }
            </button>
          </div>
        </div>
      )}

      <input
        ref={fileRef}
        type="file"
        accept={slot.accept}
        onChange={handleFileChange}
        className="hidden"
        aria-hidden="true"
      />
    </div>
  )
}

// ---------------------------------------------------------------------------
// Sub-componente: slot con attachment existente
// ---------------------------------------------------------------------------

interface FilledSlotProps {
  attachment: Attachment
  componentId: string
  slot: SlotConfig
  readonly: boolean
  onReplace: (file: File, notes: string) => void
  onDelete: () => void
  uploading: boolean
  uploadProgress: number
  uploadError: string | null
}

function FilledSlot({
  attachment, componentId, slot, readonly,
  onReplace, onDelete, uploading, uploadProgress, uploadError,
}: FilledSlotProps) {
  const fileRef = useRef<HTMLInputElement>(null)
  const [pendingReplace, setPendingReplace] = useState<File | null>(null)
  const [replaceNotes, setReplaceNotes] = useState('')
  const [confirmDelete, setConfirmDelete] = useState(false)
  const [sizeError, setSizeError] = useState<string | null>(null)

  const downloadUrl = `${API_BASE}/components/${componentId}/attachments/${attachment.id}/download`

  const handleReplaceFileChange = (e: React.ChangeEvent<HTMLInputElement>) => {
    const f = e.target.files?.[0] ?? null
    setSizeError(null)
    if (f && f.size > MAX_FILE_BYTES) {
      setSizeError(`El archivo supera el límite de 50 MB (${formatSize(f.size)})`)
      if (fileRef.current) fileRef.current.value = ''
      return
    }
    setPendingReplace(f)
  }

  const handleReplaceSubmit = () => {
    if (!pendingReplace) return
    onReplace(pendingReplace, replaceNotes)
    setPendingReplace(null)
    setReplaceNotes('')
    if (fileRef.current) fileRef.current.value = ''
  }

  const handleReplaceCancelFile = () => {
    setPendingReplace(null)
    setReplaceNotes('')
    setSizeError(null)
    if (fileRef.current) fileRef.current.value = ''
  }

  return (
    <div className="space-y-3">
      {/* Nombre + extensión */}
      <div className="flex items-start gap-2">
        <div className="flex-1 min-w-0">
          <p className="text-sm font-semibold text-gray-900 dark:text-gray-100 truncate" title={attachment.file_name}>
            {attachment.file_name}
          </p>
          <div className="flex items-center gap-2 flex-wrap mt-1">
            <span className={clsx('text-[11px] px-1.5 py-0.5 rounded font-mono font-medium uppercase', extBadgeColor(attachment.file_ext))}>
              {attachment.file_ext.replace('.', '')}
            </span>
            <span className="text-xs text-gray-500 dark:text-gray-400">
              v{attachment.version}
            </span>
            <span className="text-xs text-gray-500 dark:text-gray-400">
              {formatSize(attachment.file_size_bytes)}
            </span>
          </div>
        </div>
      </div>

      {/* Metadatos */}
      <div className="text-xs text-gray-500 dark:text-gray-400 space-y-0.5">
        <div className="flex items-center gap-1">
          <span className="text-gray-400 dark:text-gray-500">Subido:</span>
          <span>{formatRelative(attachment.uploaded_at)}</span>
          <span className="text-gray-400 dark:text-gray-500">por</span>
          <span className="font-mono">{attachment.uploaded_by}</span>
        </div>
        <div className="flex items-center gap-1 font-mono" title={`SHA-256: ${attachment.sha256_hash}`}>
          <span className="text-gray-400 dark:text-gray-500">SHA-256:</span>
          <span className="text-[11px]">{shortHash(attachment.sha256_hash)}…</span>
        </div>
        {attachment.notes && (
          <div className="text-gray-600 dark:text-gray-300 italic mt-0.5">{attachment.notes}</div>
        )}
      </div>

      {/* Botones de acción */}
      {!pendingReplace && (
        <div className="flex items-center gap-2 flex-wrap">
          {/* Descargar — siempre visible */}
          <a
            href={downloadUrl}
            target="_blank"
            rel="noopener noreferrer"
            className={clsx(
              'inline-flex items-center gap-1.5 text-xs px-2.5 py-1.5 rounded',
              'border border-gray-300 dark:border-gray-600',
              'text-gray-700 dark:text-gray-200 hover:bg-gray-50 dark:hover:bg-gray-700',
              'transition-colors',
            )}
            aria-label={`Descargar ${attachment.file_name}`}
          >
            <Download className="w-3.5 h-3.5" />
            Descargar
          </a>

          {!readonly && (
            <>
              {/* Reemplazar */}
              <button
                type="button"
                onClick={() => fileRef.current?.click()}
                disabled={uploading}
                className={clsx(
                  'inline-flex items-center gap-1.5 text-xs px-2.5 py-1.5 rounded',
                  'border border-blue-300 dark:border-blue-700',
                  'text-blue-700 dark:text-blue-300 hover:bg-blue-50 dark:hover:bg-blue-900/20',
                  'transition-colors disabled:opacity-50',
                )}
                aria-label={`Reemplazar ${slot.label}`}
              >
                <RefreshCw className="w-3.5 h-3.5" />
                Reemplazar
              </button>

              {/* Borrar */}
              {!confirmDelete ? (
                <button
                  type="button"
                  onClick={() => setConfirmDelete(true)}
                  disabled={uploading}
                  className={clsx(
                    'inline-flex items-center gap-1.5 text-xs px-2.5 py-1.5 rounded',
                    'border border-red-200 dark:border-red-800',
                    'text-red-600 dark:text-red-400 hover:bg-red-50 dark:hover:bg-red-900/20',
                    'transition-colors disabled:opacity-50',
                  )}
                  aria-label={`Borrar ${slot.label}`}
                >
                  <Trash2 className="w-3.5 h-3.5" />
                  Borrar
                </button>
              ) : (
                /* Confirmación de borrado inline */
                <div className="flex items-center gap-1.5 border border-red-300 dark:border-red-700 rounded px-2 py-1 bg-red-50 dark:bg-red-900/20">
                  <span className="text-xs text-red-700 dark:text-red-300">¿Confirmar?</span>
                  <button
                    type="button"
                    onClick={() => { setConfirmDelete(false); onDelete() }}
                    className="text-xs font-semibold text-red-700 dark:text-red-300 hover:text-red-900 px-1"
                  >
                    Sí
                  </button>
                  <button
                    type="button"
                    onClick={() => setConfirmDelete(false)}
                    className="text-xs text-gray-500 dark:text-gray-400 hover:text-gray-700 px-1"
                  >
                    No
                  </button>
                </div>
              )}
            </>
          )}
        </div>
      )}

      {/* Form de reemplazar archivo */}
      {pendingReplace && (
        <div className="w-full space-y-2 bg-blue-50 dark:bg-blue-900/20 rounded-lg p-3 border border-blue-200 dark:border-blue-800">
          <div className="flex items-center gap-2 text-sm">
            <RefreshCw className="w-4 h-4 text-blue-500 flex-shrink-0" />
            <span className="font-medium truncate">{pendingReplace.name}</span>
            <span className="text-xs text-gray-500 dark:text-gray-400 ml-auto flex-shrink-0">
              {formatSize(pendingReplace.size)}
            </span>
            <button
              type="button"
              onClick={handleReplaceCancelFile}
              disabled={uploading}
              className="ml-1 text-gray-400 hover:text-gray-600 disabled:opacity-50"
              aria-label="Cancelar reemplazo"
            >
              <X className="w-4 h-4" />
            </button>
          </div>

          <textarea
            placeholder="Notas del cambio (opcional)"
            value={replaceNotes}
            onChange={e => setReplaceNotes(e.target.value)}
            disabled={uploading}
            rows={2}
            className={clsx(
              'w-full text-sm rounded border border-gray-300 dark:border-gray-600',
              'bg-white dark:bg-gray-800 text-gray-900 dark:text-gray-100',
              'px-2 py-1.5 resize-none',
              'focus:outline-none focus:ring-1 focus:ring-paver-gold',
              'disabled:opacity-50',
            )}
          />

          {uploading && (
            <div className="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-1.5">
              <div
                className="bg-paver-gold h-1.5 rounded-full transition-all duration-300"
                style={{ width: `${uploadProgress}%` }}
              />
            </div>
          )}

          {(uploadError || sizeError) && (
            <p className="text-xs text-red-600 dark:text-red-400 flex items-center gap-1">
              <AlertTriangle className="w-3 h-3 flex-shrink-0" />
              {sizeError || uploadError}
            </p>
          )}

          <div className="flex justify-end gap-2">
            <button
              type="button"
              onClick={handleReplaceCancelFile}
              disabled={uploading}
              className="text-xs px-3 py-1.5 text-gray-600 dark:text-gray-300 hover:text-gray-900 disabled:opacity-50"
            >
              Cancelar
            </button>
            <button
              type="button"
              onClick={handleReplaceSubmit}
              disabled={uploading}
              className={clsx(
                'inline-flex items-center gap-1.5 text-xs px-3 py-1.5 rounded',
                'bg-blue-600 hover:bg-blue-700 text-white font-semibold',
                'disabled:opacity-60 disabled:cursor-not-allowed',
              )}
            >
              {uploading
                ? <><Loader2 className="w-3 h-3 animate-spin" /> Subiendo…</>
                : <><RefreshCw className="w-3 h-3" /> Confirmar reemplazo</>
              }
            </button>
          </div>
        </div>
      )}

      <input
        ref={fileRef}
        type="file"
        accept={slot.accept}
        onChange={handleReplaceFileChange}
        className="hidden"
        aria-hidden="true"
      />
    </div>
  )
}

// ---------------------------------------------------------------------------
// Toast mínimo inline (no importa librería externa)
// ---------------------------------------------------------------------------

interface ToastMsg {
  id: number
  type: 'success' | 'error'
  text: string
}

// ---------------------------------------------------------------------------
// Componente principal
// ---------------------------------------------------------------------------

export default function ComponentAttachmentsPanel({ componentId, readonly = false }: Props) {
  useTranslation()

  // Mapa tipo → attachment actual
  const [attachments, setAttachments] = useState<Partial<Record<AttachmentType, Attachment>>>({})
  const [loading, setLoading] = useState(true)
  const [fetchError, setFetchError] = useState<string | null>(null)

  // Estado de upload por slot
  const [uploading, setUploading] = useState<Partial<Record<AttachmentType, boolean>>>({})
  const [uploadProgress, setUploadProgress] = useState<Partial<Record<AttachmentType, number>>>({})
  const [uploadError, setUploadError] = useState<Partial<Record<AttachmentType, string>>>({})

  // Toasts
  const [toasts, setToasts] = useState<ToastMsg[]>([])
  const toastCounter = useRef(0)

  const addToast = useCallback((type: 'success' | 'error', text: string) => {
    const id = ++toastCounter.current
    setToasts(prev => [...prev, { id, type, text }])
    setTimeout(() => setToasts(prev => prev.filter(t => t.id !== id)), 4000)
  }, [])

  // ---------------------------------------------------------------------------
  // Carga inicial
  // ---------------------------------------------------------------------------

  const fetchAttachments = useCallback(() => {
    setFetchError(null)
    api.get(`/components/${componentId}/attachments`, { params: { current_only: true } })
      .then(r => {
        const items: Attachment[] = Array.isArray(r.data)
          ? r.data
          : (r.data?.items ?? [])
        const map: Partial<Record<AttachmentType, Attachment>> = {}
        for (const att of items) {
          if (att.is_current) map[att.attachment_type] = att
        }
        setAttachments(map)
      })
      .catch(err => setFetchError(getErrorMessage(err, 'Error al cargar adjuntos')))
      .finally(() => setLoading(false))
  }, [componentId])

  useEffect(() => {
    fetchAttachments()
  }, [fetchAttachments])

  // ---------------------------------------------------------------------------
  // Upload (nueva subida o reemplazo)
  // ---------------------------------------------------------------------------

  const handleUpload = useCallback(async (
    slotType: AttachmentType,
    file: File,
    notes: string,
  ) => {
    setUploading(prev => ({ ...prev, [slotType]: true }))
    setUploadProgress(prev => ({ ...prev, [slotType]: 0 }))
    setUploadError(prev => ({ ...prev, [slotType]: '' }))

    const formData = new FormData()
    formData.append('attachment_type', slotType)
    formData.append('file', file)
    if (notes.trim()) formData.append('notes', notes.trim())

    try {
      await api.post(`/components/${componentId}/attachments`, formData, {
        headers: { 'Content-Type': 'multipart/form-data' },
        onUploadProgress: (evt) => {
          if (evt.total) {
            const pct = Math.round((evt.loaded * 100) / evt.total)
            setUploadProgress(prev => ({ ...prev, [slotType]: pct }))
          }
        },
      })
      addToast('success', `${file.name} subido correctamente`)
      fetchAttachments()
    } catch (err) {
      const msg = getErrorMessage(err, 'Error al subir archivo')
      setUploadError(prev => ({ ...prev, [slotType]: msg }))
      addToast('error', msg)
    } finally {
      setUploading(prev => ({ ...prev, [slotType]: false }))
      setUploadProgress(prev => ({ ...prev, [slotType]: 0 }))
    }
  }, [componentId, fetchAttachments, addToast])

  // ---------------------------------------------------------------------------
  // Delete
  // ---------------------------------------------------------------------------

  const handleDelete = useCallback(async (slotType: AttachmentType, attachmentId: string) => {
    try {
      await api.delete(`/components/${componentId}/attachments/${attachmentId}`)
      addToast('success', 'Adjunto eliminado')
      setAttachments(prev => {
        const next = { ...prev }
        delete next[slotType]
        return next
      })
    } catch (err) {
      addToast('error', getErrorMessage(err, 'Error al eliminar adjunto'))
    }
  }, [componentId, addToast])

  // ---------------------------------------------------------------------------
  // Render
  // ---------------------------------------------------------------------------

  return (
    <div className="relative">
      {/* Card principal */}
      <div className="border border-paver-gold/30 dark:border-paver-gold/20 rounded-lg shadow-sm bg-white dark:bg-dark-surface">

        {/* Header IATF */}
        <div className="flex items-center gap-3 px-5 py-4 border-b border-paver-gold/20 dark:border-paver-gold/10 bg-paver-gold/5 dark:bg-paver-gold/10 rounded-t-lg">
          <FileText className="w-5 h-5 text-paver-gold flex-shrink-0" />
          <div>
            <h3 className="text-sm font-bold text-paver-gold-dark dark:text-paver-gold">
              Documentación técnica
            </h3>
            <p className="text-[11px] text-gray-500 dark:text-gray-400">
              IATF 16949 §8.3.5.2 — plano + modelo CAD + STEP requeridos
            </p>
          </div>
          {!loading && !fetchError && (
            <button
              type="button"
              onClick={fetchAttachments}
              className="ml-auto text-gray-400 hover:text-paver-gold transition-colors"
              aria-label="Recargar adjuntos"
              title="Recargar"
            >
              <RefreshCw className="w-4 h-4" />
            </button>
          )}
        </div>

        {/* Cuerpo */}
        <div className="p-5">
          {loading ? (
            <div className="flex items-center justify-center py-8 text-gray-400">
              <Loader2 className="w-5 h-5 animate-spin mr-2" />
              <span className="text-sm">Cargando adjuntos…</span>
            </div>
          ) : fetchError ? (
            <div className="flex items-center gap-2 p-3 bg-red-50 dark:bg-red-900/20 border border-red-200 dark:border-red-800 rounded text-sm text-red-700 dark:text-red-300">
              <AlertTriangle className="w-4 h-4 flex-shrink-0" />
              {fetchError}
              <button
                type="button"
                onClick={fetchAttachments}
                className="ml-auto underline text-xs"
              >
                Reintentar
              </button>
            </div>
          ) : (
            <div className="grid grid-cols-1 lg:grid-cols-3 gap-4">
              {SLOTS.map(slot => {
                const att = attachments[slot.type]
                const isUploading = uploading[slot.type] ?? false
                const progress = uploadProgress[slot.type] ?? 0
                const errMsg = uploadError[slot.type] ?? null
                const isEmpty = !att

                return (
                  <div
                    key={slot.type}
                    className={clsx(
                      'rounded-lg border p-4 space-y-3 transition-colors',
                      isEmpty
                        ? 'border-dashed border-gray-300 dark:border-gray-600 bg-gray-50/50 dark:bg-gray-800/20'
                        : 'border-gray-200 dark:border-gray-700 bg-white dark:bg-gray-800/30',
                    )}
                  >
                    {/* Sub-cabecera del slot */}
                    <div className="flex items-center gap-2">
                      <span className={clsx(
                        'flex-shrink-0',
                        isEmpty ? 'text-gray-400 dark:text-gray-500' : 'text-paver-gold',
                      )}>
                        {slot.icon}
                      </span>
                      <span className="text-sm font-semibold text-gray-700 dark:text-gray-200">
                        {slot.label}
                      </span>
                      {isEmpty && (
                        <span className="ml-auto inline-flex items-center gap-0.5 text-[10px] font-bold uppercase tracking-wide px-1.5 py-0.5 rounded bg-amber-100 text-amber-700 dark:bg-amber-900/40 dark:text-amber-300">
                          <AlertTriangle className="w-2.5 h-2.5" />
                          Pendiente
                        </span>
                      )}
                      {!isEmpty && (
                        <span className="ml-auto inline-flex items-center gap-0.5 text-[10px] font-bold uppercase tracking-wide px-1.5 py-0.5 rounded bg-green-100 text-green-700 dark:bg-green-900/40 dark:text-green-300">
                          <CheckCircle className="w-2.5 h-2.5" />
                          OK
                        </span>
                      )}
                    </div>

                    {/* Contenido del slot */}
                    {isEmpty ? (
                      readonly ? (
                        /* Vista operario: solo mensaje vacío */
                        <div className="flex flex-col items-center py-4 text-gray-400 dark:text-gray-500 text-xs gap-1">
                          <UploadCloud className="w-6 h-6" />
                          <span>Sin adjunto</span>
                          <span className="text-[11px]">{slot.hint}</span>
                        </div>
                      ) : (
                        <EmptySlot
                          slot={slot}
                          onUpload={(file, notes) => handleUpload(slot.type, file, notes)}
                          uploading={isUploading}
                          uploadProgress={progress}
                          uploadError={errMsg}
                        />
                      )
                    ) : (
                      <FilledSlot
                        attachment={att}
                        componentId={componentId}
                        slot={slot}
                        readonly={readonly}
                        onReplace={(file, notes) => handleUpload(slot.type, file, notes)}
                        onDelete={() => handleDelete(slot.type, att.id)}
                        uploading={isUploading}
                        uploadProgress={progress}
                        uploadError={errMsg}
                      />
                    )}
                  </div>
                )
              })}
            </div>
          )}
        </div>
      </div>

      {/* Toasts — posición fija respecto al panel usando portal-like fixed */}
      <div className="fixed bottom-4 right-4 z-50 flex flex-col gap-2 pointer-events-none">
        {toasts.map(t => (
          <div
            key={t.id}
            className={clsx(
              'pointer-events-auto flex items-center gap-2 px-4 py-2.5 rounded-lg shadow-lg text-sm font-medium',
              'animate-fade-in max-w-sm',
              t.type === 'success'
                ? 'bg-green-600 text-white'
                : 'bg-red-600 text-white',
            )}
            role="alert"
          >
            {t.type === 'success'
              ? <CheckCircle className="w-4 h-4 flex-shrink-0" />
              : <AlertTriangle className="w-4 h-4 flex-shrink-0" />
            }
            {t.text}
          </div>
        ))}
      </div>
    </div>
  )
}
