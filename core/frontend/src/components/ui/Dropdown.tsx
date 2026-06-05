import { clsx } from 'clsx'
import { useEffect, useRef, useState, type ReactNode } from 'react'

interface MenuItem {
  label: string
  value?: string
  icon?: ReactNode
  onClick?: () => void
  divider?: boolean
  danger?: boolean
}

interface Props {
  trigger: ReactNode
  items: MenuItem[]
  align?: 'left' | 'right'
}

export default function Dropdown({ trigger, items, align = 'left' }: Props) {
  const [isOpen, setIsOpen] = useState(false)
  const ref = useRef<HTMLDivElement>(null)

  useEffect(() => {
    function handleClickOutside(event: MouseEvent) {
      if (ref.current && !ref.current.contains(event.target as Node)) {
        setIsOpen(false)
      }
    }

    document.addEventListener('mousedown', handleClickOutside)
    return () => document.removeEventListener('mousedown', handleClickOutside)
  }, [])

  return (
    <div ref={ref} className="relative inline-block">
      <button
        onClick={() => setIsOpen(!isOpen)}
        className="flex items-center gap-2 transition-colors"
      >
        {trigger}
      </button>

      {isOpen && (
        <div
          className={clsx(
            'absolute top-full mt-2 min-w-[200px] rounded-lg',
            'bg-white dark:bg-dark-surface',
            'border border-corp-pale dark:border-dark-border',
            'shadow-lg dark:shadow-dark-md',
            'animate-slide-up z-40',
            align === 'right' ? 'right-0' : 'left-0',
          )}
        >
          {items.map((item, idx) => (
            <div key={idx}>
              {item.divider ? (
                <div className="h-px bg-corp-pale dark:bg-dark-border my-1" />
              ) : (
                <button
                  onClick={() => {
                    item.onClick?.()
                    setIsOpen(false)
                  }}
                  className={clsx(
                    'w-full px-4 py-2.5 text-left flex items-center gap-2',
                    'hover:bg-corp-pale dark:hover:bg-dark-elevated',
                    'transition-colors text-sm',
                    item.danger
                      ? 'text-danger-muted dark:text-danger-dark'
                      : 'text-corp-dark dark:text-dark-text',
                  )}
                >
                  {item.icon && <span className="text-base">{item.icon}</span>}
                  {item.label}
                </button>
              )}
            </div>
          ))}
        </div>
      )}
    </div>
  )
}
