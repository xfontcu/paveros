/**
 * PageHeader — patrón ergonomía visual unificado PaverOS.
 * Director 2026-05-29: "aplica la misma ergonomía visual a las demás páginas".
 *
 * Layout: [← volver] [foto izquierda] [info: título+subtítulo+badges] [acciones]
 *
 * Convenciones por experto ergonomía visual:
 * - Foto cuadrada h-24 md:h-32 (componentes/recambios) o h-32 md:h-40 (troqueles/máquinas).
 * - flex-start vertical alignment, gap-4 horizontal.
 * - Info usa min-w-0 + flex-1 para truncar correctamente.
 * - Acciones flex-shrink-0 + gap-2.
 * - Backwards-compatible: si no se pasa entityType/entityId no muestra foto.
 */
import { ReactNode } from 'react'
import { useNavigate } from 'react-router-dom'
import { ArrowLeft } from 'lucide-react'
import { EntityImageHero } from './EntityImageHero'

export interface PageHeaderProps {
  /** Ruta al hacer click en volver. Si null → no muestra back. */
  backTo?: string | null
  /** Custom handler back (overrides backTo). */
  onBack?: () => void
  /** Tipo entidad para foto (troquel, componente, máquina, pieza, instancia). */
  entityType?: string
  /** UUID entidad para foto. */
  entityId?: string
  /** Texto alt foto. */
  imageAlt?: string
  /** Tamaño foto: 'sm' (h-24/32) | 'md' (h-32/40 default) | 'lg' (h-40/48). */
  imageSize?: 'sm' | 'md' | 'lg'
  /** Título principal (h1). Suele ser código/nombre. */
  title: ReactNode
  /** Subtítulo bajo título. */
  subtitle?: ReactNode
  /** Badges al lado del título. */
  badges?: ReactNode
  /** Acciones lado derecho (Button etc.). */
  actions?: ReactNode
  /** Clase extra contenedor (para temas dark page). */
  className?: string
}

const IMAGE_SIZES: Record<NonNullable<PageHeaderProps['imageSize']>, string> = {
  sm: 'w-24 h-24 md:w-32 md:h-32',
  md: 'w-32 h-32 md:w-40 md:h-40',
  lg: 'w-40 h-40 md:w-48 md:h-48',
}

export function PageHeader({
  backTo,
  onBack,
  entityType,
  entityId,
  imageAlt,
  imageSize = 'md',
  title,
  subtitle,
  badges,
  actions,
  className = '',
}: PageHeaderProps) {
  const navigate = useNavigate()
  const handleBack = () => {
    if (onBack) return onBack()
    if (backTo) navigate(backTo)
  }
  const showBack = onBack !== undefined || (backTo !== null && backTo !== undefined)
  const showImage = Boolean(entityType && entityId)

  return (
    <div className={`flex items-start gap-4 ${className}`}>
      {showBack && (
        <button
          onClick={handleBack}
          className="mt-2 inline-flex items-center gap-1 text-sm text-gray-600 dark:text-gray-300 hover:text-gray-700 transition-colors"
          aria-label="Volver"
        >
          <ArrowLeft className="w-4 h-4" />
          <span className="hidden sm:inline">Volver</span>
        </button>
      )}

      {showImage && (
        <div className={`${IMAGE_SIZES[imageSize]} flex-shrink-0`}>
          <EntityImageHero
            entityType={entityType!}
            entityId={entityId!}
            alt={imageAlt}
            heightClass="h-full"
          />
        </div>
      )}

      <div className="flex-1 min-w-0">
        <div className="flex items-center gap-2 flex-wrap">
          {typeof title === 'string' ? (
            <h1 className="text-2xl font-bold text-gray-800 font-mono truncate">{title}</h1>
          ) : title}
          {badges}
        </div>
        {subtitle && (
          <div className="text-sm text-gray-600 dark:text-gray-300 mt-1 flex items-center gap-1 flex-wrap">
            {subtitle}
          </div>
        )}
      </div>

      {actions && (
        <div className="flex gap-2 flex-shrink-0 items-start">
          {actions}
        </div>
      )}
    </div>
  )
}

export default PageHeader
