/**
 * AndonCallButton — Botón reutilizable para activar Andon desde cualquier panel.
 * Touch-friendly, contraste alto, texto en mayúsculas.
 */
import type { ReactNode } from 'react'
import { AlertTriangle, Loader2 } from 'lucide-react'

export type AndonUrgency = 'info' | 'low' | 'medium' | 'high' | 'critical'

interface Props {
  label: string
  urgency: AndonUrgency
  icon?: ReactNode
  onClick: () => void
  loading?: boolean
  disabled?: boolean
  className?: string
}

const URGENCY_STYLES: Record<AndonUrgency, string> = {
  info:     'bg-slate-600 hover:bg-slate-500 border-slate-400',
  low:      'bg-green-700  hover:bg-green-600  border-green-400',
  medium:   'bg-yellow-600 hover:bg-yellow-500 border-yellow-300',
  high:     'bg-orange-600 hover:bg-orange-500 border-orange-300',
  critical: 'bg-red-700    hover:bg-red-600    border-red-400 animate-pulse',
}

export default function AndonCallButton({
  label,
  urgency,
  icon,
  onClick,
  loading = false,
  disabled = false,
  className = '',
}: Props) {
  const baseStyles = URGENCY_STYLES[urgency]
  const isDisabled = disabled || loading

  return (
    <button
      type="button"
      onClick={onClick}
      disabled={isDisabled}
      className={[
        'flex flex-col items-center justify-center gap-2',
        'min-h-[120px] w-full rounded-xl border-2 p-4',
        'font-black uppercase tracking-widest text-white text-xl',
        'transition-all duration-150 select-none',
        'focus:outline-none focus:ring-4 focus:ring-white/30',
        baseStyles,
        isDisabled ? 'opacity-50 cursor-not-allowed' : 'active:scale-95 cursor-pointer',
        className,
      ].join(' ')}
    >
      {loading
        ? <Loader2 className="h-10 w-10 animate-spin" />
        : (icon ?? <AlertTriangle className="h-10 w-10" />)
      }
      <span>{label}</span>
    </button>
  )
}
