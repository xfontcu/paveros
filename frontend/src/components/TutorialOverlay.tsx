/**
 * TutorialOverlay.tsx - PaverBD
 * Interactive tutorial system with element highlighting, spotlights,
 * and click-to-advance. Guides the user through real UI interactions.
 */
import { useState, useEffect, useCallback, useRef } from 'react'
import { useNavigate, useLocation } from 'react-router-dom'
import { X, ChevronLeft, ChevronRight, SkipForward, CheckCircle, BookOpen, MousePointerClick, Eye } from 'lucide-react'
import api from '../services/api'

interface TutorialStep {
  title: string
  description: string
  /** CSS selector to highlight (e.g. "[data-tour='sidebar-ots']") */
  highlight?: string
  /** Route to navigate to before showing this step */
  navigate?: string
  /** "click" = user must click the element, "observe" = just look (default) */
  action?: 'click' | 'observe'
  /** Position of the tooltip relative to highlighted element */
  position?: 'top' | 'bottom' | 'left' | 'right' | 'center'
  /** Optional delay in ms before showing step (wait for navigation/render) */
  delay?: number
}

interface TutorialData {
  id: number
  tutorial_key: string
  title: string
  description: string
  steps: TutorialStep[]
  total_steps: number
  current_step: number
  is_completed: boolean
}

interface TutorialOverlayProps {
  tutorial: TutorialData
  onClose: () => void
  onComplete: () => void
}

/** Calculate tooltip position relative to highlighted element */
function calcTooltipPos(rect: DOMRect, pos: string, tooltipW: number, tooltipH: number) {
  const gap = 16
  const vw = window.innerWidth
  const vh = window.innerHeight

  let top = 0, left = 0

  switch (pos) {
    case 'bottom':
      top = rect.bottom + gap
      left = rect.left + rect.width / 2 - tooltipW / 2
      break
    case 'top':
      top = rect.top - tooltipH - gap
      left = rect.left + rect.width / 2 - tooltipW / 2
      break
    case 'left':
      top = rect.top + rect.height / 2 - tooltipH / 2
      left = rect.left - tooltipW - gap
      break
    case 'right':
      top = rect.top + rect.height / 2 - tooltipH / 2
      left = rect.right + gap
      break
    default: // center fallback
      top = vh / 2 - tooltipH / 2
      left = vw / 2 - tooltipW / 2
  }

  // Clamp within viewport
  top = Math.max(8, Math.min(top, vh - tooltipH - 8))
  left = Math.max(8, Math.min(left, vw - tooltipW - 8))

  return { top, left }
}

/** Best auto-position based on available space */
function autoBestPosition(rect: DOMRect): string {
  const spaceBottom = window.innerHeight - rect.bottom
  const spaceTop = rect.top
  const spaceRight = window.innerWidth - rect.right
  const spaceLeft = rect.left

  const max = Math.max(spaceBottom, spaceTop, spaceRight, spaceLeft)
  if (max === spaceBottom) return 'bottom'
  if (max === spaceTop) return 'top'
  if (max === spaceRight) return 'right'
  return 'left'
}

export default function TutorialOverlay({ tutorial, onClose, onComplete }: TutorialOverlayProps) {
  const [step, setStep] = useState(tutorial.current_step || 0)
  const [highlightRect, setHighlightRect] = useState<DOMRect | null>(null)
  const [tooltipPos, setTooltipPos] = useState<{ top: number; left: number } | null>(null)
  const [waitingForClick, setWaitingForClick] = useState(false)
  const [showPulse, setShowPulse] = useState(false)
  const [stepReady, setStepReady] = useState(false)
  const tooltipRef = useRef<HTMLDivElement>(null)
  const navigate = useNavigate()
  const location = useLocation()
  const totalSteps = tutorial.steps.length
  const currentStep = tutorial.steps[step]

  const saveProgress = useCallback(async (stepIdx: number) => {
    try {
      await api.put(`/tutorials/${tutorial.id}/progress`, { current_step: stepIdx })
    } catch { /* silent */ }
  }, [tutorial.id])

  // Highlight the target element and position tooltip
  const updateHighlight = useCallback(() => {
    if (!currentStep) return
    const selector = currentStep.highlight
    if (!selector) {
      setHighlightRect(null)
      setTooltipPos(null)
      setStepReady(true)
      return
    }

    const el = document.querySelector(selector) as HTMLElement | null
    if (!el) {
      // Element not found — show centered tooltip
      setHighlightRect(null)
      setTooltipPos(null)
      setStepReady(true)
      return
    }

    // Scroll element into view
    el.scrollIntoView({ behavior: 'smooth', block: 'nearest' })

    setTimeout(() => {
      const rect = el.getBoundingClientRect()
      setHighlightRect(rect)

      // Calculate tooltip position
      const tooltipW = 380
      const tooltipH = 200
      const pos = currentStep.position || autoBestPosition(rect)
      const tp = calcTooltipPos(rect, pos, tooltipW, tooltipH)
      setTooltipPos(tp)
      setStepReady(true)

      // If action is "click", set up click listener on element
      if (currentStep.action === 'click') {
        setWaitingForClick(true)
        setShowPulse(true)
        el.style.cursor = 'pointer'
        el.setAttribute('data-tutorial-target', 'true')
      } else {
        setWaitingForClick(false)
        setShowPulse(false)
      }
    }, 100)
  }, [currentStep])

  // Navigate + highlight on step change
  useEffect(() => {
    setStepReady(false)
    setHighlightRect(null)
    setTooltipPos(null)
    setWaitingForClick(false)
    setShowPulse(false)

    if (!currentStep) return

    const delay = currentStep.delay || 0

    if (currentStep.navigate && location.pathname !== currentStep.navigate) {
      navigate(currentStep.navigate)
      // Wait for navigation + render
      setTimeout(() => updateHighlight(), Math.max(delay, 600))
    } else {
      setTimeout(() => updateHighlight(), Math.max(delay, 200))
    }
  }, [step, currentStep, navigate, location.pathname, updateHighlight])

  // Recalculate on resize/scroll
  useEffect(() => {
    if (!stepReady) return
    const recalc = () => updateHighlight()
    window.addEventListener('resize', recalc)
    window.addEventListener('scroll', recalc, true)
    return () => {
      window.removeEventListener('resize', recalc)
      window.removeEventListener('scroll', recalc, true)
    }
  }, [stepReady, updateHighlight])

  // Listen for clicks on highlighted element
  useEffect(() => {
    if (!waitingForClick || !currentStep?.highlight) return

    const handler = (e: MouseEvent) => {
      const el = document.querySelector(currentStep.highlight!) as HTMLElement | null
      if (!el) return
      if (el.contains(e.target as Node) || el === e.target) {
        e.preventDefault()
        e.stopPropagation()
        // Advance to next step
        advanceStep()
      }
    }

    // Use capture phase to intercept before the element's own handlers
    document.addEventListener('click', handler, true)
    return () => document.removeEventListener('click', handler, true)
  }, [waitingForClick, currentStep]) // eslint-disable-line react-hooks/exhaustive-deps

  const advanceStep = useCallback(() => {
    // Clean up current highlighted element
    if (currentStep?.highlight) {
      const el = document.querySelector(currentStep.highlight) as HTMLElement | null
      if (el) {
        el.style.cursor = ''
        el.removeAttribute('data-tutorial-target')
      }
    }

    if (step < totalSteps - 1) {
      const nextStep = step + 1
      setStep(nextStep)
      saveProgress(nextStep)
    } else {
      saveProgress(step)
      onComplete()
    }
  }, [step, totalSteps, currentStep, saveProgress, onComplete])

  const handleNext = useCallback(() => {
    // Allow "Next" even on click steps if the target element wasn't found
    // (prevents user from getting stuck when selectors don't match)
    if (waitingForClick && highlightRect) return // Must click the element (only if found)
    advanceStep()
  }, [waitingForClick, highlightRect, advanceStep])

  const handlePrev = useCallback(() => {
    if (step > 0) {
      // Clean up
      if (currentStep?.highlight) {
        const el = document.querySelector(currentStep.highlight) as HTMLElement | null
        if (el) {
          el.style.cursor = ''
          el.removeAttribute('data-tutorial-target')
        }
      }
      const prevStep = step - 1
      setStep(prevStep)
      saveProgress(prevStep)
    }
  }, [step, currentStep, saveProgress])

  const handleSkip = useCallback(() => {
    // Clean up
    if (currentStep?.highlight) {
      const el = document.querySelector(currentStep.highlight) as HTMLElement | null
      if (el) {
        el.style.cursor = ''
        el.removeAttribute('data-tutorial-target')
      }
    }
    saveProgress(totalSteps - 1)
    onClose()
  }, [totalSteps, currentStep, saveProgress, onClose])

  // Keyboard navigation
  useEffect(() => {
    const handleKey = (e: KeyboardEvent) => {
      if (e.key === 'ArrowRight' || e.key === 'Enter') handleNext()
      else if (e.key === 'ArrowLeft') handlePrev()
      else if (e.key === 'Escape') handleSkip()
    }
    window.addEventListener('keydown', handleKey)
    return () => window.removeEventListener('keydown', handleKey)
  }, [handleNext, handlePrev, handleSkip])

  if (!currentStep) return null

  const progress = ((step + 1) / totalSteps) * 100
  const isLastStep = step === totalSteps - 1
  const isClickStep = currentStep.action === 'click'
  const pad = 8 // padding around highlighted element

  return (
    <>
      {/* SVG overlay with spotlight cutout */}
      <svg
        className="fixed inset-0 z-[9997] pointer-events-none"
        width="100%"
        height="100%"
        style={{ transition: 'all 0.3s ease' }}
      >
        <defs>
          <mask id="tutorial-spotlight">
            <rect width="100%" height="100%" fill="white" />
            {highlightRect && (
              <rect
                x={highlightRect.left - pad}
                y={highlightRect.top - pad}
                width={highlightRect.width + pad * 2}
                height={highlightRect.height + pad * 2}
                rx="8"
                fill="black"
              />
            )}
          </mask>
        </defs>
        <rect
          width="100%"
          height="100%"
          fill="rgba(0,0,0,0.6)"
          mask="url(#tutorial-spotlight)"
        />
      </svg>

      {/* Clickable overlay areas (blocks clicks outside highlighted element) */}
      <div
        className="fixed inset-0 z-[9997]"
        style={{ pointerEvents: highlightRect ? 'none' : 'auto' }}
        onClick={(e) => {
          // Only close if clicking the dark overlay, not the tooltip
          if (!highlightRect) {
            e.stopPropagation()
          }
        }}
      />

      {/* Highlight border + pulse around target element */}
      {highlightRect && (
        <div
          className="fixed z-[9998] pointer-events-none"
          style={{
            top: highlightRect.top - pad,
            left: highlightRect.left - pad,
            width: highlightRect.width + pad * 2,
            height: highlightRect.height + pad * 2,
            borderRadius: 8,
            border: '2px solid #c8a96e',
            boxShadow: showPulse
              ? '0 0 0 4px rgba(200,169,110,0.3), 0 0 20px rgba(200,169,110,0.2)'
              : '0 0 0 2px rgba(200,169,110,0.2)',
            transition: 'all 0.3s ease',
            animation: showPulse ? 'tutorialPulse 2s infinite' : 'none',
          }}
        />
      )}

      {/* Make highlighted element clickable above overlay */}
      {highlightRect && (
        <div
          className="fixed z-[9998]"
          style={{
            top: highlightRect.top - pad,
            left: highlightRect.left - pad,
            width: highlightRect.width + pad * 2,
            height: highlightRect.height + pad * 2,
            pointerEvents: isClickStep ? 'auto' : 'none',
            cursor: isClickStep ? 'pointer' : 'default',
          }}
        />
      )}

      {/* Tooltip card */}
      <div
        ref={tooltipRef}
        className="fixed z-[9999] w-[380px] animate-in fade-in slide-in-from-bottom-2 duration-300"
        style={
          tooltipPos
            ? { top: tooltipPos.top, left: tooltipPos.left }
            : {
                top: '50%',
                left: '50%',
                transform: 'translate(-50%, -50%)',
              }
        }
      >
        <div className="bg-white rounded-2xl shadow-2xl border border-gray-200 overflow-hidden">
          {/* Progress bar */}
          <div className="h-1 bg-gray-100">
            <div
              className="h-full bg-gradient-to-r from-[#c8a96e] to-amber-500 transition-all duration-500 ease-out"
              style={{ width: `${progress}%` }}
            />
          </div>

          {/* Header */}
          <div className="flex items-center justify-between px-5 pt-4 pb-2">
            <div className="flex items-center gap-2">
              <div className="w-8 h-8 bg-[#c8a96e]/10 rounded-lg flex items-center justify-center">
                <BookOpen size={16} className="text-[#c8a96e]" />
              </div>
              <div>
                <p className="text-[10px] text-[#c8a96e] font-semibold uppercase tracking-wider">
                  {tutorial.title}
                </p>
                <p className="text-[10px] text-gray-500 dark:text-gray-400">
                  Paso {step + 1} de {totalSteps}
                </p>
              </div>
            </div>
            <button
              onClick={handleSkip}
              className="p-1.5 hover:bg-gray-100 rounded-lg transition-colors"
              title="Cerrar tutorial"
              aria-label="Cerrar tutorial"
            >
              <X size={16} className="text-gray-500 dark:text-gray-400" />
            </button>
          </div>

          {/* Content */}
          <div className="px-5 py-4">
            <h3 className="text-lg font-bold text-gray-900 mb-2">{currentStep.title}</h3>
            <p className="text-sm text-gray-600 leading-relaxed">{currentStep.description}</p>

            {/* Action indicator */}
            {isClickStep && highlightRect && (
              <div className="mt-3 flex items-center gap-2 text-xs text-amber-600 bg-amber-50 px-3 py-2 rounded-lg">
                <MousePointerClick size={14} className="animate-bounce" />
                <span className="font-medium">Haz clic en el elemento destacado para continuar</span>
              </div>
            )}
            {isClickStep && !highlightRect && (
              <div className="mt-3 flex items-center gap-2 text-xs text-gray-600 dark:text-gray-300 bg-gray-50 px-3 py-2 rounded-lg">
                <Eye size={14} />
                <span className="font-medium">Elemento no visible en esta vista. Pulsa Siguiente para continuar.</span>
              </div>
            )}
            {!isClickStep && highlightRect && (
              <div className="mt-3 flex items-center gap-2 text-xs text-blue-600 bg-blue-50 px-3 py-2 rounded-lg">
                <Eye size={14} />
                <span className="font-medium">Observa el elemento destacado</span>
              </div>
            )}
          </div>

          {/* Step dots */}
          <div className="flex items-center justify-center gap-1.5 px-5 pb-3">
            {tutorial.steps.map((_, i) => (
              <div
                key={i}
                className={`h-1.5 rounded-full transition-all duration-300 ${
                  i === step
                    ? 'w-6 bg-[#c8a96e]'
                    : i < step
                    ? 'w-1.5 bg-[#c8a96e]/40'
                    : 'w-1.5 bg-gray-200'
                }`}
              />
            ))}
          </div>

          {/* Actions */}
          <div className="flex items-center justify-between px-5 py-3 bg-gray-50 border-t border-gray-100">
            <button
              onClick={handleSkip}
              className="text-xs text-gray-500 dark:text-gray-400 hover:text-gray-600 transition-colors flex items-center gap-1"
            >
              <SkipForward size={12} />
              Saltar
            </button>

            <div className="flex items-center gap-2">
              {step > 0 && (
                <button
                  onClick={handlePrev}
                  className="flex items-center gap-1 px-3 py-1.5 text-xs text-gray-600 bg-white border border-gray-200 rounded-lg hover:bg-gray-50 transition-colors"
                >
                  <ChevronLeft size={14} />
                  Anterior
                </button>
              )}
              {/* Show Next/Complete button: always on observe steps,
                  and on click steps when target element wasn't found (so user isn't stuck) */}
              {(!isClickStep || !highlightRect) && (
                <button
                  onClick={handleNext}
                  className={`flex items-center gap-1 px-4 py-1.5 text-xs font-medium text-white rounded-lg transition-colors ${
                    isLastStep
                      ? 'bg-green-500 hover:bg-green-600'
                      : 'bg-[#c8a96e] hover:bg-[#b89a5e]'
                  }`}
                >
                  {isLastStep ? (
                    <>
                      <CheckCircle size={14} />
                      Completar
                    </>
                  ) : (
                    <>
                      Siguiente
                      <ChevronRight size={14} />
                    </>
                  )}
                </button>
              )}
            </div>
          </div>
        </div>
      </div>

      {/* Pulse animation keyframes */}
      <style>{`
        @keyframes tutorialPulse {
          0%, 100% { box-shadow: 0 0 0 4px rgba(200,169,110,0.3), 0 0 20px rgba(200,169,110,0.15); }
          50% { box-shadow: 0 0 0 8px rgba(200,169,110,0.15), 0 0 30px rgba(200,169,110,0.1); }
        }
      `}</style>
    </>
  )
}
