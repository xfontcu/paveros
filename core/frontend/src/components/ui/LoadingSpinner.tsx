/**
 * LoadingSpinner + SkeletonLoader - PaverBD
 *
 * Componentes reutilizables de indicador de carga:
 * - LoadingSpinner: spinner animado con texto "Cargando..."
 * - SkeletonLoader: placeholder animado tipo skeleton
 */

interface LoadingSpinnerProps {
  /** Texto a mostrar debajo del spinner */
  text?: string
  /** Tamaño del spinner: sm (16px), md (32px), lg (48px) */
  size?: 'sm' | 'md' | 'lg'
  /** Mostrar a pantalla completa centrado */
  fullScreen?: boolean
}

const sizeMap = {
  sm: 'h-4 w-4',
  md: 'h-8 w-8',
  lg: 'h-12 w-12',
}

export default function LoadingSpinner({
  text = 'Cargando...',
  size = 'md',
  fullScreen = false,
}: LoadingSpinnerProps) {
  const spinner = (
    <div className="flex flex-col items-center justify-center gap-3">
      <svg
        className={`animate-spin text-paver-blue ${sizeMap[size]}`}
        viewBox="0 0 24 24"
        fill="none"
      >
        <circle
          className="opacity-25"
          cx="12"
          cy="12"
          r="10"
          stroke="currentColor"
          strokeWidth="4"
        />
        <path
          className="opacity-75"
          fill="currentColor"
          d="M4 12a8 8 0 018-8v4a4 4 0 00-4 4H4z"
        />
      </svg>
      {text && (
        <p className={`text-gray-600 dark:text-gray-300 ${size === 'sm' ? 'text-xs' : 'text-sm'}`}>
          {text}
        </p>
      )}
    </div>
  )

  if (fullScreen) {
    return (
      <div className="flex items-center justify-center h-full min-h-[200px]">
        {spinner}
      </div>
    )
  }

  return spinner
}


// ── Skeleton Loader ──────────────────────────────────────────────────────────

interface SkeletonProps {
  /** Número de lineas skeleton a renderizar */
  lines?: number
  /** Mostrar un bloque tipo tarjeta */
  variant?: 'lines' | 'card' | 'table'
}

export function SkeletonLoader({ lines = 3, variant = 'lines' }: SkeletonProps) {
  if (variant === 'card') {
    return (
      <div className="animate-pulse bg-white rounded-xl border border-gray-200 p-6 space-y-4">
        <div className="h-5 bg-gray-200 rounded w-1/3" />
        <div className="space-y-2">
          <div className="h-4 bg-gray-200 rounded w-full" />
          <div className="h-4 bg-gray-200 rounded w-5/6" />
          <div className="h-4 bg-gray-200 rounded w-2/3" />
        </div>
        <div className="flex gap-3 pt-2">
          <div className="h-8 bg-gray-200 rounded w-20" />
          <div className="h-8 bg-gray-200 rounded w-20" />
        </div>
      </div>
    )
  }

  if (variant === 'table') {
    return (
      <div className="animate-pulse space-y-3">
        {/* Header */}
        <div className="flex gap-4 pb-2 border-b border-gray-200">
          {[1, 2, 3, 4].map(i => (
            <div key={i} className="h-4 bg-gray-200 rounded flex-1" />
          ))}
        </div>
        {/* Rows */}
        {Array.from({ length: lines }).map((_, i) => (
          <div key={i} className="flex gap-4 py-2">
            {[1, 2, 3, 4].map(j => (
              <div key={j} className="h-4 bg-gray-100 rounded flex-1" />
            ))}
          </div>
        ))}
      </div>
    )
  }

  // Default: lines
  return (
    <div className="animate-pulse space-y-3">
      {Array.from({ length: lines }).map((_, i) => (
        <div
          key={i}
          className="h-4 bg-gray-200 rounded"
          style={{ width: `${85 - i * 10}%` }}
        />
      ))}
    </div>
  )
}
