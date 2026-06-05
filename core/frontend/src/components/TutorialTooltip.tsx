/**
 * TutorialTooltip.tsx - PaverBD
 * Lightweight first-time hint tooltip for each page.
 * Uses localStorage to remember dismissed tutorials.
 * Key format: tutorial_dismissed_{page}_{step}
 */
import { useState, useEffect } from 'react'
import { X, Lightbulb } from 'lucide-react'

interface TutorialTooltipProps {
  /** Unique page identifier (e.g. "dashboard", "spare-parts") */
  page: string
  /** Step number within the page (default 0) */
  step?: number
  /** The hint text to display */
  message: string
  /** Position of the tooltip: top-left, top-right, bottom-left, bottom-right, center */
  position?: 'top-left' | 'top-right' | 'bottom-left' | 'bottom-right' | 'center'
}

function getStorageKey(page: string, step: number): string {
  return `tutorial_dismissed_${page}_${step}`
}

export default function TutorialTooltip({
  page,
  step = 0,
  message,
  position = 'top-left',
}: TutorialTooltipProps) {
  const [visible, setVisible] = useState(false)

  useEffect(() => {
    const key = getStorageKey(page, step)
    const dismissed = localStorage.getItem(key)
    if (!dismissed) {
      // Small delay so the page renders first
      const timer = setTimeout(() => setVisible(true), 600)
      return () => clearTimeout(timer)
    }
  }, [page, step])

  const handleDismiss = () => {
    const key = getStorageKey(page, step)
    localStorage.setItem(key, '1')
    setVisible(false)
  }

  if (!visible) return null

  const positionClasses: Record<string, string> = {
    'top-left': 'top-20 left-6',
    'top-right': 'top-20 right-6',
    'bottom-left': 'bottom-6 left-6',
    'bottom-right': 'bottom-6 right-6',
    center: 'top-24 left-1/2 -translate-x-1/2',
  }

  return (
    <div
      className={`fixed z-[9990] ${positionClasses[position] || positionClasses['top-left']} max-w-sm animate-in fade-in slide-in-from-top-2 duration-300`}
    >
      <div className="bg-white rounded-xl shadow-xl border border-amber-200 overflow-hidden">
        {/* Amber accent bar */}
        <div className="h-1 bg-gradient-to-r from-amber-400 to-yellow-500" />

        <div className="p-4">
          <div className="flex items-start gap-3">
            <div className="w-8 h-8 rounded-lg bg-amber-100 flex items-center justify-center flex-shrink-0">
              <Lightbulb size={16} className="text-amber-600" />
            </div>
            <div className="flex-1 min-w-0">
              <p className="text-sm text-gray-700 leading-relaxed">{message}</p>
            </div>
            <button
              onClick={handleDismiss}
              className="p-1 hover:bg-gray-100 rounded-lg transition-colors flex-shrink-0"
              title="Cerrar"
              aria-label="Cerrar"
            >
              <X size={14} className="text-gray-500 dark:text-gray-400" />
            </button>
          </div>

          <div className="flex justify-end mt-3">
            <button
              onClick={handleDismiss}
              className="px-3 py-1.5 text-xs font-medium text-amber-700 bg-amber-100 hover:bg-amber-200 rounded-lg transition-colors"
            >
              Entendido
            </button>
          </div>
        </div>
      </div>
    </div>
  )
}
