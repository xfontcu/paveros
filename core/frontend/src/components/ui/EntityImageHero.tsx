/**
 * EntityImageHero — Banner foto principal entidad (troquel, componente, máquina…).
 * Director 2026-05-29 solicitud: mostrar foto en parte superior de la ficha.
 *
 * Comportamiento:
 * - Fetch GET /images/{entity_type}/{entity_id}
 * - Si hay is_primary → la muestra grande
 * - Si no hay primary pero sí hay imágenes → primera
 * - Si NO hay imágenes → placeholder discreto con botón "Añadir foto"
 *
 * Reusa endpoint /images existente. Usa httpOnly cookies + Bearer → image src
 * usa data URL via blob para respetar auth.
 */
import { useQuery } from '@tanstack/react-query'
import { ImageIcon, Camera } from 'lucide-react'
import api from '../../services/api'

interface EntityImage {
  id: string
  entity_type: string
  entity_id: string
  image_type: string
  file_name: string
  file_path: string
  mime_type: string
  is_primary: boolean
  alt_text: string | null
  sort_order: number
}

interface Props {
  entityType: string
  entityId: string
  alt?: string
  /** Altura tailwind (default h-48 md:h-64) */
  heightClass?: string
  /** Cuando hace click sobre la imagen */
  onClick?: () => void
}

export function EntityImageHero({
  entityType,
  entityId,
  alt,
  heightClass = 'h-48 md:h-64',
  onClick,
}: Props) {
  const { data, isLoading } = useQuery<EntityImage[] | { items: EntityImage[] }>({
    queryKey: ['entity-image-hero', entityType, entityId],
    queryFn: () => api.get(`/images/${entityType}/${entityId}`).then(r => r.data),
    enabled: Boolean(entityType && entityId),
    staleTime: 5 * 60 * 1000,
  })

  const images: EntityImage[] = Array.isArray(data) ? data : (data?.items ?? [])
  const primary = images.find(i => i.is_primary) ?? images[0]

  if (isLoading) {
    return (
      <div className={`w-full ${heightClass} bg-gray-100 rounded-lg animate-pulse flex items-center justify-center`}>
        <ImageIcon className="w-12 h-12 text-gray-300" />
      </div>
    )
  }

  if (!primary) {
    return (
      <div className={`w-full ${heightClass} bg-gray-50 border border-dashed border-gray-300 rounded-lg flex flex-col items-center justify-center text-gray-500 dark:text-gray-400`}>
        <Camera className="w-10 h-10 mb-2 opacity-50" />
        <span className="text-sm">Sin imagen</span>
      </div>
    )
  }

  const imageUrl = `/api/v1/images/file/${primary.id}`

  return (
    <div className={`w-full ${heightClass} rounded-lg overflow-hidden bg-gray-900 ${onClick ? 'cursor-pointer hover:opacity-95' : ''}`} onClick={onClick}>
      <img
        src={imageUrl}
        alt={alt ?? primary.alt_text ?? primary.file_name}
        className="w-full h-full object-contain"
        loading="lazy"
      />
    </div>
  )
}

export default EntityImageHero
