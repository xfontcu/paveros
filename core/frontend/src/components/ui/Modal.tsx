import { clsx } from 'clsx'
import { X } from 'lucide-react'
import { useEffect, type ReactNode } from 'react'

interface Props {
  // API unificada: aceptar tanto `isOpen` (legacy custom) como `open` (antd-compat)
  isOpen?: boolean
  open?: boolean
  onClose: () => void
  title?: string
  children: ReactNode
  footer?: ReactNode
  size?: 'sm' | 'md' | 'lg' | 'xl'
  closeButton?: boolean
}

const sizes = {
  sm: 'max-w-sm',
  md: 'max-w-md',
  lg: 'max-w-lg',
  xl: 'max-w-xl',
}

export default function Modal({
  isOpen,
  open,
  onClose,
  title,
  children,
  footer,
  size = 'md',
  closeButton = true,
}: Props) {
  const visible = isOpen ?? open ?? false
  useEffect(() => {
    if (visible) {
      document.body.style.overflow = 'hidden'
    }
    return () => {
      document.body.style.overflow = 'unset'
    }
  }, [visible])

  if (!visible) return null

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center p-4 animate-fade-in">
      <div
        className="absolute inset-0 bg-black/50 dark:bg-black/70 backdrop-blur-sm"
        onClick={onClose}
      />

      <div
        className={clsx(
          'relative w-full rounded-xl shadow-xl dark:shadow-dark-md',
          'bg-white dark:bg-dark-surface',
          'border border-corp-pale dark:border-dark-border',
          'animate-scale-in overflow-hidden',
          sizes[size],
        )}
        onClick={(e) => e.stopPropagation()}
      >
        {(title || closeButton) && (
          <div className="flex items-center justify-between px-6 py-4 border-b border-corp-pale dark:border-dark-border">
            {title && (
              <h2 className="text-lg font-semibold text-corp-charcoal dark:text-dark-text">
                {title}
              </h2>
            )}
            {closeButton && (
              <button
                onClick={onClose}
                className="ml-auto p-1 text-corp-light dark:text-dark-muted hover:bg-corp-pale dark:hover:bg-dark-elevated rounded-lg transition-colors"
                aria-label="Cerrar"
              >
                <X size={20} />
              </button>
            )}
          </div>
        )}

        <div className="px-6 py-4 max-h-[60vh] overflow-y-auto">{children}</div>

        {footer && (
          <div className="px-6 py-4 border-t border-corp-pale dark:border-dark-border bg-corp-white dark:bg-dark-elevated">
            {footer}
          </div>
        )}
      </div>
    </div>
  )
}
