import { clsx } from 'clsx'
import { X } from 'lucide-react'
import type { ReactNode } from 'react'

interface Props {
  variant?: 'primary' | 'success' | 'warning' | 'danger' | 'info' | 'secondary'
  icon?: ReactNode
  onRemove?: () => void
  children?: ReactNode
  size?: 'sm' | 'md' | 'lg'
  /** Value to display as text content (alternative to children) */
  value?: string
  /** Semantic type used to derive variant when value is provided */
  type?: 'wo-status' | 'priority' | string
}

const variants = {
  primary: 'bg-steel-blue/10 dark:bg-steel-blue-dark/20 text-steel-blue dark:text-steel-blue-dark border border-steel-blue/20 dark:border-steel-blue/30',
  success: 'bg-success-muted/10 dark:bg-success-dark/20 text-success-muted dark:text-success-dark border border-success-muted/20 dark:border-success-dark/30',
  warning: 'bg-warning-muted/10 dark:bg-warning-dark/20 text-warning-muted dark:text-warning-dark border border-warning-muted/20 dark:border-warning-dark/30',
  danger: 'bg-danger-muted/10 dark:bg-danger-dark/20 text-danger-muted dark:text-danger-dark border border-danger-muted/20 dark:border-danger-dark/30',
  info: 'bg-info-muted/10 dark:bg-info-dark/20 text-info-muted dark:text-info-dark border border-info-muted/20 dark:border-info-dark/30',
  secondary: 'bg-corp-pale dark:bg-dark-elevated text-corp-dark dark:text-dark-text border border-corp-light/30 dark:border-dark-border',
}

const sizes = {
  sm: 'px-2 py-1 text-xs',
  md: 'px-3 py-1.5 text-sm',
  lg: 'px-4 py-2 text-base',
}

const WO_STATUS_VARIANT: Record<string, 'success' | 'warning' | 'danger' | 'info' | 'secondary' | 'primary'> = {
  completed: 'success',
  in_progress: 'info',
  draft: 'secondary',
  pending: 'secondary',
  assigned: 'primary',
  on_hold: 'warning',
  cancelled: 'danger',
}

const PRIORITY_VARIANT: Record<string, 'danger' | 'warning' | 'info' | 'secondary' | 'primary'> = {
  '1': 'danger',
  '2': 'warning',
  '3': 'primary',
  '4': 'info',
  '5': 'secondary',
}

export default function Badge({
  variant,
  icon,
  onRemove,
  children,
  size = 'md',
  value,
  type,
}: Props) {
  // Derive variant from type+value when not explicitly provided
  let resolvedVariant = variant ?? 'primary'
  if (!variant && value !== undefined && type) {
    if (type === 'wo-status') resolvedVariant = WO_STATUS_VARIANT[value] ?? 'secondary'
    else if (type === 'priority') resolvedVariant = PRIORITY_VARIANT[value] ?? 'secondary'
  }

  const content = children ?? value ?? null

  return (
    <span
      className={clsx(
        'inline-flex items-center gap-1.5 rounded-full font-semibold',
        'border transition-colors animate-fade-in',
        variants[resolvedVariant],
        sizes[size],
      )}
    >
      {icon && <span className="flex-shrink-0">{icon}</span>}
      {content}
      {onRemove && (
        <button
          onClick={onRemove}
          className="flex-shrink-0 ml-0.5 hover:opacity-70 transition-opacity"
          aria-label="Remover"
        >
          <X size={14} />
        </button>
      )}
    </span>
  )
}
