/**
 * ComponentImageGallery — Galeria de imagenes por componente de troquel
 * Permite ver, subir, eliminar y marcar como principal imagenes de componentes.
 * Tipos: foto, render_3d, plano, esquema, miniatura
 */
import { useState, useCallback, useRef } from 'react'
import { useTranslation } from 'react-i18next'
import { Image, Upload, Trash2, Star, X, ZoomIn, Camera, FileImage, Maximize2 } from 'lucide-react'
import { Button, Badge } from './ui'
import { imagesApi } from '../services/api'

interface EntityImage {
  id: string
  entity_type: string
  entity_id: string
  image_type: string
  file_name: string
  file_path: string
  file_size_bytes: number
  mime_type: string
  sha256_hash: string
  is_primary: boolean
  alt_text: string | null
  sort_order: number
  created_at: string
  uploaded_by_name: string | null
}

interface Props {
  entityType: 'componente' | 'troquel' | 'pieza' | 'maquina' | 'instancia' | 'componente_normalizado'
  entityId: string
  entityLabel?: string
  readOnly?: boolean
}

const imageTypeLabels: Record<string, string> = {
  foto: 'Foto',
  render_3d: 'Render 3D',
  plano: 'Plano',
  esquema: 'Esquema',
  miniatura: 'Miniatura',
}

const imageTypeIcons: Record<string, typeof Image> = {
  foto: Camera,
  render_3d: Maximize2,
  plano: FileImage,
  esquema: FileImage,
  miniatura: Image,
}

export default function ComponentImageGallery({ entityType, entityId, entityLabel, readOnly = false }: Props) {
  const { t } = useTranslation()
  const [images, setImages] = useState<EntityImage[]>([])
  const [loading, setLoading] = useState(true)
  const [uploading, setUploading] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [lightboxImage, setLightboxImage] = useState<EntityImage | null>(null)
  const [uploadType, setUploadType] = useState('foto')
  const [showUploadForm, setShowUploadForm] = useState(false)
  const fileInputRef = useRef<HTMLInputElement>(null)

  // Cargar imagenes
  const loadImages = useCallback(async () => {
    try {
      setLoading(true)
      setError(null)
      const data = await imagesApi.list(entityType, entityId)
      setImages(Array.isArray(data) ? data : [])
    } catch {
      setError(t('images.errorLoading', 'Error al cargar imagenes'))
      setImages([])
    } finally {
      setLoading(false)
    }
  }, [entityType, entityId])

  // Cargar al montar
  useState(() => { loadImages() })

  // Subir imagen
  const handleUpload = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0]
    if (!file) return

    try {
      setUploading(true)
      setError(null)
      await imagesApi.upload(entityType, entityId, file, {
        image_type: uploadType,
        is_primary: images.length === 0,
      })
      await loadImages()
      setShowUploadForm(false)
    } catch (err: unknown) {
      const detail = (err as { response?: { data?: { detail?: string } } })?.response?.data?.detail
      setError(detail || t('images.errorUploading', 'Error al subir imagen'))
    } finally {
      setUploading(false)
      if (fileInputRef.current) fileInputRef.current.value = ''
    }
  }

  // Eliminar imagen
  const handleDelete = async (imageId: string) => {
    if (!confirm(t('common.confirmDelete', 'Eliminar esta imagen?'))) return
    try {
      await imagesApi.delete(imageId)
      await loadImages()
      if (lightboxImage?.id === imageId) setLightboxImage(null)
    } catch {
      setError(t('images.errorDeleting', 'Error al eliminar'))
    }
  }

  // Marcar como principal
  const handleSetPrimary = async (imageId: string) => {
    try {
      await imagesApi.setPrimary(imageId)
      await loadImages()
    } catch {
      setError(t('images.errorSetPrimary', 'Error al marcar como principal'))
    }
  }

  return (
    <div className="space-y-3">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div className="flex items-center gap-2">
          <Image size={16} className="text-paver-blue" />
          <span className="text-sm font-semibold text-gray-700">
            {t('images.gallery', 'Imagenes')}
            {entityLabel && <span className="ml-1 font-normal text-gray-600 dark:text-gray-300">({entityLabel})</span>}
          </span>
          <Badge value={String(images.length)} />
        </div>
        {!readOnly && (
          <Button
            size="sm"
            variant="secondary"
            onClick={() => setShowUploadForm(!showUploadForm)}
          >
            <Upload size={14} className="mr-1" />
            {t('images.upload', 'Subir')}
          </Button>
        )}
      </div>

      {/* Error */}
      {error && (
        <div className="text-xs text-red-600 bg-red-50 px-3 py-2 rounded-lg">
          {error}
        </div>
      )}

      {/* Upload form */}
      {showUploadForm && !readOnly && (
        <div className="bg-blue-50 rounded-lg p-3 border border-blue-200 space-y-2">
          <div className="flex items-center gap-3">
            <select
              value={uploadType}
              onChange={e => setUploadType(e.target.value)}
              className="text-sm border rounded px-2 py-1 bg-white"
            >
              {Object.entries(imageTypeLabels).map(([k, v]) => (
                <option key={k} value={k}>{v}</option>
              ))}
            </select>
            <input
              ref={fileInputRef}
              type="file"
              accept=".jpg,.jpeg,.png,.gif,.webp,.bmp,.tiff,.svg"
              onChange={handleUpload}
              disabled={uploading}
              className="text-sm file:mr-2 file:py-1 file:px-3 file:rounded file:border-0 file:bg-paver-blue file:text-white file:cursor-pointer file:text-xs"
            />
            {uploading && <span className="text-xs text-blue-600 animate-pulse">{t('common.uploading', 'Subiendo...')}</span>}
          </div>
          <p className="text-xs text-gray-600 dark:text-gray-300">
            {t('images.formats', 'JPG, PNG, GIF, WebP, SVG. Max 20MB. SHA-256 anti-duplicados.')}
          </p>
        </div>
      )}

      {/* Loading */}
      {loading && (
        <div className="text-center py-6 text-gray-500 dark:text-gray-400 text-sm">
          <div className="animate-spin w-5 h-5 border-2 border-gray-300 border-t-paver-blue rounded-full mx-auto mb-2" />
          {t('common.loading', 'Cargando...')}
        </div>
      )}

      {/* Empty state */}
      {!loading && images.length === 0 && (
        <div className="text-center py-8 text-gray-500 dark:text-gray-400">
          <Camera size={32} className="mx-auto mb-2 opacity-40" />
          <p className="text-sm">{t('images.noImages', 'Sin imagenes')}</p>
          {!readOnly && (
            <p className="text-xs mt-1">{t('images.uploadHint', 'Sube fotos, planos o renders 3D')}</p>
          )}
        </div>
      )}

      {/* Image grid */}
      {!loading && images.length > 0 && (
        <div className="grid grid-cols-2 sm:grid-cols-3 md:grid-cols-4 gap-3">
          {images.map(img => {
            const TypeIcon = imageTypeIcons[img.image_type] || Image
            const imgUrl = imagesApi.fileUrl(img.id)
            return (
              <div
                key={img.id}
                className={`group relative rounded-lg overflow-hidden border-2 transition-all cursor-pointer hover:shadow-md ${
                  img.is_primary ? 'border-yellow-400 shadow-sm' : 'border-gray-200'
                }`}
                onClick={() => setLightboxImage(img)}
              >
                {/* Thumbnail */}
                <div className="aspect-square bg-gray-100 flex items-center justify-center overflow-hidden">
                  <img
                    src={imgUrl}
                    alt={img.alt_text || img.file_name}
                    className="w-full h-full object-cover"
                    loading="lazy"
                    onError={e => {
                      (e.target as HTMLImageElement).style.display = 'none';
                      (e.target as HTMLImageElement).parentElement!.innerHTML =
                        '<div class="flex flex-col items-center text-gray-300"><svg width="32" height="32" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5"><rect x="3" y="3" width="18" height="18" rx="2"/><circle cx="8.5" cy="8.5" r="1.5"/><path d="m21 15-5-5L5 21"/></svg><span class="text-xs mt-1">Sin preview</span></div>'
                    }}
                  />
                </div>

                {/* Overlay info */}
                <div className="absolute bottom-0 left-0 right-0 bg-gradient-to-t from-black/70 to-transparent p-2">
                  <div className="flex items-center gap-1">
                    <TypeIcon size={12} className="text-white/80" />
                    <span className="text-xs text-white/90 truncate">{imageTypeLabels[img.image_type] || img.image_type}</span>
                  </div>
                </div>

                {/* Primary badge */}
                {img.is_primary && (
                  <div className="absolute top-1.5 left-1.5">
                    <span className="inline-flex items-center gap-0.5 bg-yellow-400 text-yellow-900 text-[10px] font-bold px-1.5 py-0.5 rounded-full shadow">
                      <Star size={10} fill="currentColor" />
                      {t('images.primary', 'Principal')}
                    </span>
                  </div>
                )}

                {/* Zoom icon on hover */}
                <div className="absolute top-1.5 right-1.5 opacity-0 group-hover:opacity-100 transition-opacity">
                  <span className="bg-white/90 rounded-full p-1 shadow">
                    <ZoomIn size={14} className="text-gray-700" />
                  </span>
                </div>

                {/* Actions on hover */}
                {!readOnly && (
                  <div className="absolute top-1.5 right-1.5 opacity-0 group-hover:opacity-100 transition-opacity flex gap-1">
                    {!img.is_primary && (
                      <button
                        onClick={e => { e.stopPropagation(); handleSetPrimary(img.id) }}
                        className="bg-yellow-400/90 hover:bg-yellow-400 rounded-full p-1 shadow"
                        title={t('images.setPrimary', 'Marcar como principal')}
                      >
                        <Star size={12} className="text-yellow-900" />
                      </button>
                    )}
                    <button
                      onClick={e => { e.stopPropagation(); handleDelete(img.id) }}
                      className="bg-red-500/90 hover:bg-red-500 rounded-full p-1 shadow"
                      title={t('common.delete')}
                    >
                      <Trash2 size={12} className="text-white" />
                    </button>
                  </div>
                )}
              </div>
            )
          })}
        </div>
      )}

      {/* Lightbox */}
      {lightboxImage && (
        <div
          className="fixed inset-0 z-50 bg-black/80 flex items-center justify-center p-4"
          onClick={() => setLightboxImage(null)}
        >
          <div
            className="relative max-w-4xl max-h-[90vh] bg-white rounded-xl overflow-hidden shadow-2xl"
            onClick={e => e.stopPropagation()}
          >
            {/* Close */}
            <button
              onClick={() => setLightboxImage(null)}
              className="absolute top-3 right-3 z-10 bg-black/50 hover:bg-black/70 text-white rounded-full p-2 transition-colors"
            >
              <X size={18} />
            </button>

            {/* Image */}
            <div className="flex items-center justify-center bg-gray-900 min-h-[300px]">
              <img
                src={imagesApi.fileUrl(lightboxImage.id)}
                alt={lightboxImage.alt_text || lightboxImage.file_name}
                className="max-w-full max-h-[70vh] object-contain"
              />
            </div>

            {/* Info bar */}
            <div className="p-4 bg-white border-t">
              <div className="flex items-center justify-between">
                <div>
                  <p className="font-medium text-gray-800">{lightboxImage.file_name}</p>
                  <div className="flex items-center gap-3 mt-1 text-xs text-gray-600 dark:text-gray-300">
                    <Badge value={imageTypeLabels[lightboxImage.image_type] || lightboxImage.image_type} />
                    <span>{(lightboxImage.file_size_bytes / 1024).toFixed(0)} KB</span>
                    <span>{lightboxImage.mime_type}</span>
                    {lightboxImage.uploaded_by_name && <span>Por: {lightboxImage.uploaded_by_name}</span>}
                    <span>{new Date(lightboxImage.created_at).toLocaleDateString()}</span>
                  </div>
                </div>
                <div className="flex gap-2">
                  {!readOnly && !lightboxImage.is_primary && (
                    <Button size="sm" variant="secondary" onClick={() => { handleSetPrimary(lightboxImage.id); setLightboxImage(null) }}>
                      <Star size={14} className="mr-1" />
                      {t('images.primary', 'Principal')}
                    </Button>
                  )}
                  {!readOnly && (
                    <Button size="sm" variant="danger" onClick={() => { handleDelete(lightboxImage.id); setLightboxImage(null) }}>
                      <Trash2 size={14} className="mr-1" />
                      {t('common.delete')}
                    </Button>
                  )}
                </div>
              </div>
            </div>
          </div>
        </div>
      )}
    </div>
  )
}
