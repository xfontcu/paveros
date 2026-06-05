/**
 * TutorialContext.tsx - PaverBD
 * Global context for interactive tutorials.
 * Mounts TutorialOverlay at MainLayout level so it survives route navigation.
 */
import { createContext, useContext, useState, useCallback, type ReactNode } from 'react'
import TutorialOverlay from '../components/TutorialOverlay'
import { useQueryClient } from '@tanstack/react-query'

interface TutorialStep {
  title: string
  description: string
  highlight?: string
  navigate?: string
  action?: 'click' | 'observe'
  position?: 'top' | 'bottom' | 'left' | 'right' | 'center'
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

interface TutorialContextType {
  startTutorial: (tutorial: TutorialData) => void
  stopTutorial: () => void
  isActive: boolean
}

const TutorialCtx = createContext<TutorialContextType>({
  startTutorial: () => {},
  stopTutorial: () => {},
  isActive: false,
})

export function useTutorial() {
  return useContext(TutorialCtx)
}

export function TutorialProvider({ children }: { children: ReactNode }) {
  const [activeTutorial, setActiveTutorial] = useState<TutorialData | null>(null)
  const queryClient = useQueryClient()

  const startTutorial = useCallback((tutorial: TutorialData) => {
    setActiveTutorial(tutorial)
  }, [])

  const stopTutorial = useCallback(() => {
    setActiveTutorial(null)
    queryClient.invalidateQueries({ queryKey: ['tutorials'] })
  }, [queryClient])

  const handleComplete = useCallback(() => {
    setActiveTutorial(null)
    queryClient.invalidateQueries({ queryKey: ['tutorials'] })
  }, [queryClient])

  return (
    <TutorialCtx.Provider value={{ startTutorial, stopTutorial, isActive: !!activeTutorial }}>
      {children}
      {activeTutorial && (
        <TutorialOverlay
          tutorial={activeTutorial}
          onClose={stopTutorial}
          onComplete={handleComplete}
        />
      )}
    </TutorialCtx.Provider>
  )
}
