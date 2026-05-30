/**
 * MTMComparisonBar — Barra visual de comparación tiempo real vs MTM estándar.
 * Verde = dentro de tolerancia, Amarillo = cerca del límite, Rojo = fuera.
 * Diseñado para integrarse en KioskPhasePanel y ManufacturingOrderDetail.
 */
import { Clock, TrendingUp, TrendingDown, CheckCircle2 } from 'lucide-react'

interface Props {
  actualMinutes: number | null
  standardMinutes: number | null
  tolerancePct?: number
  compact?: boolean  // modo compacto para kiosco
}

export default function MTMComparisonBar({
  actualMinutes,
  standardMinutes,
  tolerancePct = 15,
  compact = false,
}: Props) {
  if (!standardMinutes) {
    return compact ? null : (
      <div className="flex items-center gap-1.5 text-xs text-gray-600 dark:text-gray-300">
        <Clock className="w-3 h-3" />
        <span>Sin estándar MTM</span>
      </div>
    )
  }

  if (actualMinutes === null || actualMinutes === undefined) {
    return compact ? null : (
      <div className="flex items-center gap-1.5 text-xs text-gray-600 dark:text-gray-300">
        <Clock className="w-3 h-3" />
        <span>MTM: {standardMinutes} min (±{tolerancePct}%)</span>
      </div>
    )
  }

  const deviation = ((actualMinutes - standardMinutes) / standardMinutes) * 100
  const absDeviation = Math.abs(deviation)
  const lowerBound = standardMinutes * (1 - tolerancePct / 100)
  const upperBound = standardMinutes * (1 + tolerancePct / 100)

  // Determinar estado y color
  let color: string
  let bgColor: string
  let Icon: typeof CheckCircle2

  if (absDeviation <= tolerancePct * 0.7) {
    color = 'text-green-400'
    bgColor = 'bg-green-500'
    Icon = CheckCircle2
  } else if (absDeviation <= tolerancePct) {
    color = 'text-yellow-400'
    bgColor = 'bg-yellow-500'
    Icon = Clock
  } else if (deviation > 0) {
    color = 'text-red-400'
    bgColor = 'bg-red-500'
    Icon = TrendingUp
  } else {
    color = 'text-blue-400'
    bgColor = 'bg-blue-500'
    Icon = TrendingDown
  }

  // Calcular posición en la barra (normalizado al rango visible)
  const maxBar = upperBound * 1.5  // barra muestra hasta 150% del límite superior
  const barPct = Math.min((actualMinutes / maxBar) * 100, 100)
  const stdPct = (standardMinutes / maxBar) * 100
  const lowerPct = (lowerBound / maxBar) * 100
  const upperPct = (upperBound / maxBar) * 100

  const deviationSign = deviation >= 0 ? '+' : ''
  const deviationLabel = `${deviationSign}${deviation.toFixed(1)}%`

  if (compact) {
    return (
      <div className="flex items-center gap-2 mt-1">
        <Icon className={`w-3.5 h-3.5 ${color}`} />
        <span className={`text-xs font-bold ${color}`}>
          {actualMinutes} / {standardMinutes} min MTM ({deviationLabel})
        </span>
      </div>
    )
  }

  return (
    <div className="space-y-1">
      {/* Label */}
      <div className="flex items-center justify-between">
        <div className="flex items-center gap-1.5">
          <Icon className={`w-3.5 h-3.5 ${color}`} />
          <span className={`text-xs font-bold ${color}`}>
            {actualMinutes} min real / {standardMinutes} min MTM
          </span>
        </div>
        <span className={`text-xs font-mono font-bold ${color}`}>
          {deviationLabel}
        </span>
      </div>

      {/* Barra visual */}
      <div className="relative h-2.5 bg-gray-700 rounded-full overflow-hidden">
        {/* Zona tolerancia (verde sutil) */}
        <div
          className="absolute h-full bg-green-900/40"
          style={{ left: `${lowerPct}%`, width: `${upperPct - lowerPct}%` }}
        />
        {/* Barra de progreso real */}
        <div
          className={`h-full ${bgColor} rounded-full transition-all duration-700`}
          style={{ width: `${barPct}%` }}
        />
        {/* Marca del estándar */}
        <div
          className="absolute top-0 h-full w-0.5 bg-white/60"
          style={{ left: `${stdPct}%` }}
        />
      </div>

      {/* Leyenda */}
      <div className="flex items-center justify-between text-[10px] text-gray-600 dark:text-gray-300">
        <span>{Math.round(lowerBound)} min</span>
        <span className="text-gray-500 dark:text-gray-400 font-bold">{standardMinutes} min MTM</span>
        <span>{Math.round(upperBound)} min</span>
      </div>
    </div>
  )
}
