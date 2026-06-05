/**
 * EntityImageUpload — Componente reutilizable para subir imagenes asociadas
 * a cualquier entidad polimorfica (die, component, product, etc.).
 *
 * Arquitectura: usa master.entity_images (polimorfica) + endpoint backend
 * POST /api/v1/images/{entity_type}/{entity_id}.
 *
 * Soporta dos modos:
 *   1. uploadOnSelect=false (default) — el usuario selecciona archivo, se
 *      guarda en state pendingFile. El caller (form padre) llama
 *      onUploadRequested(file) cuando el entity_id este disponible (post
 *      creacion). Util para forms "Crear nuevo X" donde el id no existe
 *      hasta que se crea X.
 *
 *   2. uploadOnSelect=true — upload inmediato al endpoint (necesita
 *      entityType + entityId provistos). Util para forms "Editar X" donde
 *      la entidad ya existe.
 *
 * Director 2026-05-29 solicito: "Quiero poder insertar una imagen, datos
 * del troquel" en form Crear Troquel.
 */

import { useState, useRef, useEffect } from 'react'
import { ImagePlus, X, Loader2 } from 'lucide-react'

export interface EntityImageUploadProps {
  /** Tipo de entidad ('die', 'component', 'product', ...) — para upload directo */
  entityType?: string
  /** id de la entidad — para upload directo (vacio si todavia no existe) */
  entityId?: string
  /**
   * Si true: upload inmediato al seleccionar archivo. Requiere entityType + entityId.
   * Si false: guarda el File en pendingFile y notifica via onFileSelected.
   */
  uploadOnSelect?: boolean
  /**
   * Funcion para hacer el upload. El componente llama a esta funcion cuando
   * uploadOnSelect=true o cuando el caller invoca el handle expuesto.
   * Debe devolver Promise. Si falla, se muestra error.
   */
  onUpload?: (file: File, entityType: string, entityId: string, meta: { image_type: string; description?: string; is_primary: boolean }) => Promise<unknown>
  /**
   * Callback al seleccionar archivo (cuando uploadOnSelect=false). El caller
   * usa esto para enterarse del File y luego invocar el upload tras crear el
   * entity. El componente sigue manteniendo preview internamente.
   */
  onFileSelected?: (file: File | null) => void
  /** image_type por defecto (default "foto") */
  imageType?: string
  /** Texto del label */
  label?: string
  /** Permitir marcar como primaria (default true) */
  allowPrimary?: boolean
}

/**
 * Hook helper para forms "Crear nuevo X": expone el File pendiente y la
 * funcion para subirlo una vez se conozca el entity_id. Devuelve helpers
 * usables desde el handleCreate del form padre.
 */
export function useEntityImageUploader(uploadFn: NonNullable<EntityImageUploadProps['onUpload']>) {
  const [pendingFile, setPendingFile] = useState<File | null>(null)
  const [meta, setMeta] = useState<{ image_type: string; description?: string; is_primary: boolean }>({
    image_type: 'foto',
    is_primary: true,
  })

  const uploadAfterCreate = async (entityType: string, entityId: string) => {
    if (!pendingFile) return null
    return uploadFn(pendingFile, entityType, entityId, meta)
  }

  return {
    pendingFile,
    setPendingFile,
    meta,
    setMeta,
    uploadAfterCreate,
    hasPendingFile: pendingFile !== null,
  }
}

export function EntityImageUpload({
  entityType,
  entityId,
  uploadOnSelect = false,
  onUpload,
  onFileSelected,
  imageType = 'foto',
  label = 'Imagen',
  allowPrimary = true,
}: EntityImageUploadProps) {
  const inputRef = useRef<HTMLInputElement>(null)
  const [file, setFile] = useState<File | null>(null)
  const [previewUrl, setPreviewUrl] = useState<string | null>(null)
  const [uploading, setUploading] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [description, setDescription] = useState('')
  const [isPrimary, setIsPrimary] = useState(true)

  // Crea preview URL cuando hay file
  useEffect(() => {
    if (!file) {
      setPreviewUrl(null)
      return
    }
    const url = URL.createObjectURL(file)
    setPreviewUrl(url)
    return () => URL.revokeObjectURL(url)
  }, [file])

  const handleChange = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const selected = e.target.files?.[0] ?? null
    setError(null)

    if (selected && !selected.type.startsWith('image/')) {
      setError('El archivo debe ser una imagen.')
      return
    }

    setFile(selected)
    onFileSelected?.(selected)

    if (uploadOnSelect && selected && onUpload && entityType && entityId) {
      setUploading(true)
      try {
        await onUpload(selected, entityType, entityId, {
          image_type: imageType,
          description: description.trim() || undefined,
          is_primary: isPrimary,
        })
      } catch (err: unknown) {
        const message = err instanceof Error ? err.message : 'Error al subir imagen'
        setError(message)
      } finally {
        setUploading(false)
      }
    }
  }

  const handleRemove = () => {
    setFile(null)
    setError(null)
    onFileSelected?.(null)
    if (inputRef.current) inputRef.current.value = ''
  }

  return (
    <div className="space-y-2">
      <label className="block text-sm font-medium text-gray-300">{label}</label>

      {!previewUrl ? (
        <button
          type="button"
          onClick={() => inputRef.current?.click()}
          disabled={uploading}
          className="w-full flex flex-col items-center justify-center gap-2 py-6 border-2 border-dashed border-gray-600 hover:border-gray-500 rounded-lg text-gray-500 dark:text-gray-400 hover:text-gray-300 transition-colors disabled:opacity-50"
        >
          {uploading ? <Loader2 size={20} className="animate-spin" /> : <ImagePlus size={20} />}
          <span className="text-xs">{uploading ? 'Subiendo...' : 'Pulsa para seleccionar imagen'}</span>
        </button>
      ) : (
        <div className="relative w-full max-w-xs rounded-lg overflow-hidden border border-gray-600 bg-gray-800">
          <img src={previewUrl} alt="Preview" className="w-full h-auto max-h-48 object-contain" />
          <button
            type="button"
            onClick={handleRemove}
            disabled={uploading}
            className="absolute top-1 right-1 p-1 bg-red-600 hover:bg-red-500 text-white rounded transition-colors disabled:opacity-50"
            aria-label="Quitar imagen"
          >
            <X size={14} />
          </button>
          {file && (
            <p className="px-2 py-1 text-xs text-gray-300 truncate">
              {file.name} ({Math.round(file.size / 1024)} KB)
            </p>
          )}
        </div>
      )}

      <input
        ref={inputRef}
        type="file"
        accept="image/*"
        onChange={handleChange}
        className="hidden"
      />

      {file && (
        <div className="space-y-2 pt-1">
          <input
            type="text"
            placeholder="Descripcion (opcional)"
            value={description}
            onChange={(e) => setDescription(e.target.value)}
            disabled={uploading}
            className="w-full bg-gray-700 border border-gray-600 text-gray-100 rounded-lg px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-blue-500 disabled:opacity-50"
          />
          {allowPrimary && (
            <label className="flex items-center gap-2 text-sm text-gray-300 cursor-pointer">
              <input
                type="checkbox"
                checked={isPrimary}
                onChange={(e) => setIsPrimary(e.target.checked)}
                disabled={uploading}
                className="cursor-pointer"
              />
              Marcar como imagen principal
            </label>
          )}
        </div>
      )}

      {error && (
        <p className="text-xs text-red-400 bg-red-900/20 border border-red-800 rounded-lg px-3 py-2">
          {error}
        </p>
      )}
    </div>
  )
}

export default EntityImageUpload
