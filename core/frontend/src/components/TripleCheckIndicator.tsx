/**
 * TripleCheckIndicator — Semáforo reutilizable de 3 luces
 * Sprint 2 — PaverBD
 *
 * Muestra el estado visual de los tres checks pre-arranque:
 *   - Mantenimiento
 *   - Material
 *   - Recambios
 *
 * Uso:
 *   <TripleCheckIndicator
 *     label="Mantenimiento"
 *     status="ok" | "fail" | "pending"
 *     reason="Texto opcional de razón"
 *   />
 */

interface TripleCheckIndicatorProps {
  label: string
  status: 'ok' | 'fail' | 'pending'
  reason?: string | null
  size?: 'sm' | 'md' | 'lg'
}

const STATUS_CONFIG = {
  ok: {
    circle: 'bg-green-500 shadow-[0_0_16px_4px_rgba(34,197,94,0.6)]',
    text: 'TEXT-GREEN-400',
    border: 'border-green-500',
    label: 'OK',
  },
  fail: {
    circle: 'bg-red-500 shadow-[0_0_16px_4px_rgba(239,68,68,0.6)]',
    text: 'TEXT-RED-400',
    border: 'border-red-500',
    label: 'NOK',
  },
  pending: {
    circle: 'bg-yellow-400 shadow-[0_0_12px_2px_rgba(250,204,21,0.5)] animate-pulse',
    text: 'TEXT-YELLOW-400',
    border: 'border-yellow-400',
    label: '...',
  },
}

const SIZE_CONFIG = {
  sm: { circle: 'w-10 h-10', wrapper: 'gap-2', font: 'text-sm', badge: 'text-xs' },
  md: { circle: 'w-16 h-16', wrapper: 'gap-3', font: 'text-base', badge: 'text-sm' },
  lg: { circle: 'w-24 h-24', wrapper: 'gap-4', font: 'text-xl font-bold', badge: 'text-base' },
}

export default function TripleCheckIndicator({
  label,
  status,
  reason,
  size = 'lg',
}: TripleCheckIndicatorProps) {
  const sc = STATUS_CONFIG[status]
  const sz = SIZE_CONFIG[size]

  return (
    <div className={`flex flex-col items-center ${sz.wrapper}`}>
      {/* Semáforo — círculo iluminado */}
      <div
        className={`rounded-full ${sz.circle} ${sc.circle} flex items-center justify-center transition-all duration-300`}
        role="img"
        aria-label={`${label}: ${sc.label}`}
      >
        <span className="text-white font-black text-lg select-none">{sc.label}</span>
      </div>

      {/* Etiqueta */}
      <span className={`uppercase tracking-widest font-bold text-white ${sz.font} text-center`}>
        {label}
      </span>

      {/* Razón de bloqueo (solo si falla) */}
      {status === 'fail' && reason && (
        <span className={`${sz.badge} text-red-300 text-center max-w-[12rem] leading-tight`}>
          {reason}
        </span>
      )}
    </div>
  )
}
