import { clsx } from 'clsx'
import type { ButtonHTMLAttributes, ReactNode } from 'react'

interface Props extends ButtonHTMLAttributes<HTMLButtonElement> {
  variant?: 'primary' | 'secondary' | 'success' | 'danger' | 'warning' | 'ghost' | 'outline'
  size?: 'sm' | 'md' | 'lg' | 'xl'
  loading?: boolean
  icon?: ReactNode
  fullWidth?: boolean
}

const variants = {
  primary: clsx(
    'bg-steel-blue dark:bg-steel-blue-dark text-white',
    'hover:bg-steel-accent dark:hover:bg-steel-accent-dark',
    'shadow-sm hover:shadow-md dark:shadow-dark-sm dark:hover:shadow-dark-md',
    'border border-steel-blue/20 dark:border-steel-blue/30',
  ),
  secondary: clsx(
    'bg-corp-pale dark:bg-dark-elevated text-corp-dark dark:text-dark-text',
    'hover:bg-corp-light/20 dark:hover:bg-dark-border',
    'border border-corp-light/30 dark:border-dark-border',
  ),
  success: clsx(
    'bg-success-muted dark:bg-success-dark text-white',
    'hover:bg-success-muted/90 dark:hover:bg-success-dark/90',
    'shadow-sm hover:shadow-md dark:shadow-dark-sm dark:hover:shadow-dark-md',
    'border border-success-muted/20 dark:border-success-dark/30',
  ),
  danger: clsx(
    'bg-danger-muted dark:bg-danger-dark text-white',
    'hover:bg-danger-muted/90 dark:hover:bg-danger-dark/90',
    'shadow-sm hover:shadow-md dark:shadow-dark-sm dark:hover:shadow-dark-md',
    'border border-danger-muted/20 dark:border-danger-dark/30',
  ),
  warning: clsx(
    'bg-warning-muted dark:bg-warning-dark text-white',
    'hover:bg-warning-muted/90 dark:hover:bg-warning-dark/90',
    'shadow-sm hover:shadow-md dark:shadow-dark-sm dark:hover:shadow-dark-md',
    'border border-warning-muted/20 dark:border-warning-dark/30',
  ),
  outline: clsx(
    'bg-white dark:bg-dark-surface text-corp-dark dark:text-dark-text',
    'border border-corp-light dark:border-dark-border',
    'hover:border-corp-medium dark:hover:border-dark-muted',
    'hover:bg-corp-white dark:hover:bg-dark-elevated transition-all',
  ),
  ghost: clsx(
    'bg-transparent text-corp-medium dark:text-dark-muted',
    'hover:bg-corp-pale dark:hover:bg-dark-elevated',
    'border border-transparent',
  ),
}

const sizes = {
  sm: 'px-3 py-1.5 text-xs font-medium',
  md: 'px-4 py-2.5 text-sm font-medium',
  lg: 'px-6 py-3.5 text-base font-semibold',
  xl: 'px-8 py-4 text-lg font-semibold',
}

export default function Button({
  variant = 'primary',
  size = 'lg',
  loading,
  icon,
  fullWidth,
  children,
  className,
  disabled,
  ...props
}: Props) {
  return (
    <button
      className={clsx(
        'inline-flex items-center justify-center gap-2.5 rounded-lg font-medium',
        'transition-all duration-200 animate-fade-in',
        'focus:outline-none focus:ring-2 focus:ring-offset-2 dark:focus:ring-offset-dark-surface',
        'focus:ring-steel-blue/50 dark:focus:ring-steel-blue-dark/50',
        'active:scale-95 transition-transform',
        variants[variant],
        sizes[size],
        fullWidth && 'w-full',
        (disabled || loading) && 'opacity-60 cursor-not-allowed pointer-events-none',
        className,
      )}
      disabled={disabled || loading}
      {...props}
    >
      {loading ? (
        <svg className="animate-spin h-5 w-5" viewBox="0 0 24 24">
          <circle className="opacity-20" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" fill="none" />
          <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8v4a4 4 0 00-4 4H4z" />
        </svg>
      ) : icon}
      {children}
    </button>
  )
}
