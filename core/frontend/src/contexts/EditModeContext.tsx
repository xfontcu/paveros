/**
 * EditModeContext — Toggle global de "Modo Edición" para labels in-place
 * ══════════════════════════════════════════════════════════════════════
 *
 * Cuando está activo (y el usuario es L5+), todos los <EditableLabel>
 * responden a doble clic y permiten editar el texto. Respeta el idioma
 * activo (ver useI18nOverrides).
 *
 * Persiste en localStorage para sobrevivir recargas.
 */
import { createContext, useContext, useState, useCallback, useEffect, type ReactNode } from 'react'
import { useAuth } from './AuthContext'

interface EditModeState {
  editMode: boolean
  canEdit: boolean       // L5+
  toggleEditMode: () => void
  setEditMode: (v: boolean) => void
}

const EditModeContext = createContext<EditModeState | null>(null)
const STORAGE_KEY = 'paver_edit_mode'

export function EditModeProvider({ children }: { children: ReactNode }) {
  const { user } = useAuth()
  const canEdit = (user?.security_level ?? 0) >= 5

  const [editMode, setEditModeState] = useState<boolean>(() => {
    try {
      return localStorage.getItem(STORAGE_KEY) === '1'
    } catch {
      return false
    }
  })

  // Si el usuario pierde permisos, apagar
  useEffect(() => {
    if (!canEdit && editMode) setEditModeState(false)
  }, [canEdit, editMode])

  const setEditMode = useCallback((v: boolean) => {
    setEditModeState(v)
    try {
      localStorage.setItem(STORAGE_KEY, v ? '1' : '0')
    } catch {
      /* noop */
    }
  }, [])

  const toggleEditMode = useCallback(() => {
    setEditMode(!editMode)
  }, [editMode, setEditMode])

  return (
    <EditModeContext.Provider value={{ editMode, canEdit, toggleEditMode, setEditMode }}>
      {children}
    </EditModeContext.Provider>
  )
}

export function useEditMode(): EditModeState {
  const ctx = useContext(EditModeContext)
  if (!ctx) {
    // Fallback si se usa fuera del provider: nunca editable
    return {
      editMode: false,
      canEdit: false,
      toggleEditMode: () => {},
      setEditMode: () => {},
    }
  }
  return ctx
}
