import { clsx } from 'clsx'
import type { ReactNode } from 'react'

interface Props {
  title?: ReactNode
  subtitle?: string
  icon?: ReactNode
  children: ReactNode
  footer?: ReactNode
  onClick?: () => void
  className?: string
  variant?: 'default' | 'elevated' | 'outlined'
}

export default function Card({
  title,
  subtitle,
  icon,
  children,
  footer,
  onClick,
  className,
  variant = 'default',
}: Props) {
  const baseStyles = clsx(
    'bg-white dark:bg-dark-surface rounded-lg transition-all duration-300',
    'animate-fade-in',
    variant === 'default' && clsx(
      'border border-corp-pale dark:border-dark-border',
      'shadow-sm dark:shadow-dark-sm',
    ),
    variant === 'elevated' && clsx(
      'border border-corp-pale dark:border-dark-border',
      'shadow-md dark:shadow-dark-md',
      'hover:shadow-lg dark:hover:shadow-[0_10px_20px_rgba(0,0,0,0.5)]',
    ),
    variant === 'outlined' && clsx(
      'border-2 border-corp-light/30 dark:border-dark-border',
    ),
    onClick && 'cursor-pointer hover:border-steel-accent/20 dark:hover:border-steel-accent/40',
  )

  return (
    <div
      className={clsx(baseStyles, className)}
      onClick={onClick}
      role={onClick ? 'button' : undefined}
      tabIndex={onClick ? 0 : undefined}
    >
      {(title || icon) && (
        <div className="flex items-center gap-3 px-6 py-5 border-b border-corp-pale dark:border-dark-border">
          {icon && (
            <span className="text-steel-blue dark:text-steel-blue-dark text-lg flex-shrink-0">
              {icon}
            </span>
          )}
          <div className="min-w-0 flex-1">
            {title && (
              <h3 className="font-semibold text-corp-dark dark:text-dark-text text-base">
                {title}
              </h3>
            )}
            {subtitle && (
              <p className="text-xs text-corp-light dark:text-dark-muted mt-1">{subtitle}</p>
            )}
          </div>
        </div>
      )}
      <div className="px-6 py-5">{children}</div>
      {footer && (
        <div className="px-6 py-4 bg-corp-white dark:bg-dark-elevated rounded-b-lg border-t border-corp-pale dark:border-dark-border">
          {footer}
        </div>
      )}
    </div>
  )
}
