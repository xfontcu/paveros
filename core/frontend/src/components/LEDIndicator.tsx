/**
 * LEDIndicator — Visualización de baliza LED con animación
 * Sprint 2 — PaverBD
 *
 * Representa visualmente el estado de una baliza industrial mediante
 * un SVG estilo semáforo de torre con el color actual encendido.
 *
 * Uso:
 *   <LEDIndicator color="green" pattern="solid" label="Máquina 01" />
 */

interface LEDIndicatorProps {
  color: string          // red | green | yellow | blue | white | off
  pattern?: string       // solid | blink | pulse | rotate
  label?: string
  size?: 'sm' | 'md' | 'lg'
  showLabel?: boolean
}

// Mapa de color semántico → clases Tailwind
const COLOR_MAP: Record<string, { on: string; glow: string; hex: string }> = {
  red:    { on: 'fill-red-500',    glow: 'rgba(239,68,68,0.8)',    hex: '#ef4444' },
  green:  { on: 'fill-green-500',  glow: 'rgba(34,197,94,0.8)',    hex: '#22c55e' },
  yellow: { on: 'fill-yellow-400', glow: 'rgba(250,204,21,0.8)',   hex: '#facc15' },
  blue:   { on: 'fill-blue-500',   glow: 'rgba(59,130,246,0.8)',   hex: '#3b82f6' },
  white:  { on: 'fill-white',      glow: 'rgba(255,255,255,0.8)',  hex: '#ffffff' },
  off:    { on: 'fill-gray-700',   glow: 'transparent',            hex: '#374151' },
}

const SIZE_MAP = {
  sm: { width: 32,  height: 80  },
  md: { width: 48,  height: 120 },
  lg: { width: 64,  height: 160 },
}

function getAnimationClass(pattern: string): string {
  switch (pattern) {
    case 'blink':  return 'animate-[blink_1s_step-end_infinite]'
    case 'pulse':  return 'animate-pulse'
    case 'rotate': return 'animate-spin'
    default:       return ''
  }
}

export default function LEDIndicator({
  color,
  pattern = 'solid',
  label,
  size = 'md',
  showLabel = true,
}: LEDIndicatorProps) {
  const colorKey = (color ?? 'off').toLowerCase()
  const colorConf = COLOR_MAP[colorKey] ?? COLOR_MAP.off
  const { width, height } = SIZE_MAP[size]
  const animClass = getAnimationClass(pattern)

  // Radio de cada círculo proporcional al tamaño
  const r = Math.floor(width * 0.36)
  const cx = width / 2

  // Posiciones de las 3 luces: rojo arriba, amarillo centro, verde abajo
  const lights = [
    { id: 'red',    y: height * 0.18 },
    { id: 'yellow', y: height * 0.50 },
    { id: 'green',  y: height * 0.82 },
  ]

  return (
    <div className="flex flex-col items-center gap-1">
      <svg
        width={width}
        height={height}
        viewBox={`0 0 ${width} ${height}`}
        className={animClass}
        role="img"
        aria-label={`Baliza ${label ?? ''}: ${colorKey}`}
      >
        {/* Cuerpo de la torre */}
        <rect
          x={width * 0.2}
          y={0}
          width={width * 0.6}
          height={height}
          rx={width * 0.15}
          className="fill-gray-800 stroke-gray-600"
          strokeWidth={1}
        />

        {/* Base */}
        <rect
          x={0}
          y={height * 0.9}
          width={width}
          height={height * 0.1}
          rx={4}
          className="fill-gray-700"
        />

        {/* Las 3 luces */}
        {lights.map(({ id, y }) => {
          const isActive = colorKey === id
          return (
            <g key={id}>
              {/* Halo si está activa */}
              {isActive && (
                <circle
                  cx={cx}
                  cy={y}
                  r={r + 4}
                  fill={colorConf.glow}
                  opacity={0.4}
                />
              )}
              {/* Círculo principal */}
              <circle
                cx={cx}
                cy={y}
                r={r}
                className={isActive ? colorConf.on : 'fill-gray-700'}
                stroke={isActive ? colorConf.hex : '#4b5563'}
                strokeWidth={1.5}
              />
            </g>
          )
        })}
      </svg>

      {showLabel && label && (
        <span className="text-xs uppercase tracking-wide text-gray-300 text-center font-mono">
          {label}
        </span>
      )}
    </div>
  )
}
