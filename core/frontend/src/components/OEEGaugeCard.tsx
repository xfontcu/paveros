/**
 * OEEGaugeCard — Tarjeta con gauge circular de OEE.
 * Muestra los 3 componentes (Availability, Performance, Quality) + OEE total.
 * Verde >85%, Amarillo 60-85%, Rojo <60%.
 */

interface GaugeProps {
  value: number | null
  target?: number | null
  label: string
  size?: 'sm' | 'lg'
}

function CircularGauge({ value, target, label, size = 'sm' }: GaugeProps) {
  const isLarge = size === 'lg'
  const r = isLarge ? 50 : 30
  const strokeWidth = isLarge ? 8 : 5
  const svgSize = (r + strokeWidth) * 2
  const circumference = 2 * Math.PI * r
  const pct = value !== null && value !== undefined ? Math.min(value, 100) : 0
  const offset = circumference - (pct / 100) * circumference

  const color = pct >= 85 ? '#22c55e' : pct >= 60 ? '#eab308' : '#ef4444'
  const textColor = pct >= 85 ? 'text-green-400' : pct >= 60 ? 'text-yellow-400' : 'text-red-400'

  return (
    <div className="flex flex-col items-center">
      <div className="relative" style={{ width: svgSize, height: svgSize }}>
        <svg width={svgSize} height={svgSize} className="-rotate-90">
          <circle
            cx={r + strokeWidth}
            cy={r + strokeWidth}
            r={r}
            fill="none"
            stroke="#374151"
            strokeWidth={strokeWidth}
          />
          <circle
            cx={r + strokeWidth}
            cy={r + strokeWidth}
            r={r}
            fill="none"
            stroke={color}
            strokeWidth={strokeWidth}
            strokeLinecap="round"
            strokeDasharray={circumference}
            strokeDashoffset={offset}
            className="transition-all duration-1000"
          />
          {/* Target marker */}
          {target && (
            <circle
              cx={r + strokeWidth}
              cy={r + strokeWidth}
              r={r}
              fill="none"
              stroke="rgba(255,255,255,0.3)"
              strokeWidth={1}
              strokeDasharray={`2 ${circumference - 2}`}
              strokeDashoffset={circumference - (target / 100) * circumference}
            />
          )}
        </svg>
        <div className="absolute inset-0 flex items-center justify-center">
          <span className={`font-mono font-black ${textColor} ${isLarge ? 'text-2xl' : 'text-sm'}`}>
            {value !== null && value !== undefined ? `${value.toFixed(1)}` : '—'}
          </span>
        </div>
      </div>
      <span className={`text-gray-500 dark:text-gray-400 font-bold mt-1 ${isLarge ? 'text-xs' : 'text-[10px]'} uppercase tracking-wider`}>
        {label}
      </span>
    </div>
  )
}

interface Props {
  availability: number | null
  performance: number | null
  quality: number | null
  oee?: number | null
  targetOEE?: number | null
  targetAvailability?: number | null
  targetPerformance?: number | null
  targetQuality?: number | null
}

export default function OEEGaugeCard({
  availability, performance, quality, oee,
  targetOEE, targetAvailability, targetPerformance, targetQuality,
}: Props) {
  // Calcular OEE si no viene dado
  const computedOEE = oee ?? (
    availability !== null && performance !== null && quality !== null
      ? (availability * performance * quality) / 10000
      : null
  )

  return (
    <div className="bg-gray-800 border border-gray-700 rounded-2xl p-5">
      <h3 className="text-sm font-bold text-gray-500 dark:text-gray-400 uppercase tracking-wider mb-4">OEE</h3>

      <div className="flex items-center justify-center gap-6">
        {/* OEE Total (grande) */}
        <CircularGauge value={computedOEE} target={targetOEE} label="OEE" size="lg" />

        {/* Componentes (pequeños) */}
        <div className="flex flex-col gap-3">
          <CircularGauge value={availability} target={targetAvailability} label="Disp." size="sm" />
          <CircularGauge value={performance} target={targetPerformance} label="Rend." size="sm" />
          <CircularGauge value={quality} target={targetQuality} label="Cal." size="sm" />
        </div>
      </div>

      {/* Sin datos */}
      {computedOEE === null && (
        <p className="text-center text-xs text-gray-600 dark:text-gray-300 mt-3">Sin datos OEE disponibles</p>
      )}
    </div>
  )
}
