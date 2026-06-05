/**
 * EditableLabel — Label con edición in-place por doble clic
 * ══════════════════════════════════════════════════════════
 *
 * Uso:
 *   <EditableLabel
 *     entityType="crud.suppliers.column"
 *     fieldKey="name"
 *     fallback="Nombre"
 *   />
 *
 * Comportamiento:
 *   - Lectura: muestra el override del idioma activo o el fallback.
 *   - Doble clic (si editMode && L5+): convierte en <input>.
 *   - Enter: guarda via PUT /i18n/overrides con language_code actual.
 *   - Esc: cancela.
 *   - Click fuera: cancela (no guarda — evitar cambios accidentales).
 *
 * NO escribe en los JSON de react-i18next. Escribe en nexus.i18n_overrides.
 * El idioma activo lo detecta useI18nOverrides automáticamente.
 */
import { useState, useRef, useEffect, type KeyboardEvent } from 'react'
import { useI18nOverrides } from '../hooks/useI18nOverrides'
import { useEditMode } from '../contexts/EditModeContext'
import { getErrorMessage } from '../services/api/core'

interface Props {
  entityType: string
  fieldKey: string
  fallback: string
  className?: string
  as?: 'span' | 'div' | 'h1' | 'h2' | 'h3' | 'h4' | 'label' | 'th'
}

export default function EditableLabel({
  entityType,
  fieldKey,
  fallback,
  className = '',
  as: Tag = 'span',
}: Props) {
  const { resolveLabel, saveOverride, languageCode } = useI18nOverrides()
  const { editMode, canEdit } = useEditMode()

  const currentValue = resolveLabel(entityType, fieldKey, fallback)
  const [isEditing, setIsEditing] = useState(false)
  const [draft, setDraft] = useState(currentValue)
  const [saving, setSaving] = useState(false)
  const inputRef = useRef<HTMLInputElement>(null)

  // Sincronizar draft cuando cambia el value resuelto (otro usuario editó)
  useEffect(() => {
    if (!isEditing) setDraft(currentValue)
  }, [currentValue, isEditing])

  // Autofocus al entrar en edición
  useEffect(() => {
    if (isEditing && inputRef.current) {
      inputRef.current.focus()
      inputRef.current.select()
    }
  }, [isEditing])

  const canInteract = editMode && canEdit

  const startEdit = () => {
    if (!canInteract) return
    setDraft(currentValue)
    setIsEditing(true)
  }

  const cancelEdit = () => {
    setIsEditing(false)
    setDraft(currentValue)
  }

  const commitEdit = async () => {
    const trimmed = draft.trim()
    if (!trimmed || trimmed === currentValue) {
      cancelEdit()
      return
    }
    setSaving(true)
    try {
      await saveOverride(entityType, fieldKey, trimmed)
      setIsEditing(false)
    } catch (err) {
      alert(`Error guardando: ${getErrorMessage(err)}`)
    } finally {
      setSaving(false)
    }
  }

  const handleKey = (e: KeyboardEvent<HTMLInputElement>) => {
    if (e.key === 'Enter') {
      e.preventDefault()
      void commitEdit()
    } else if (e.key === 'Escape') {
      e.preventDefault()
      cancelEdit()
    }
  }

  if (isEditing) {
    // EXEMPT Pilar 2 Zero-Typing: edicion in-place de traducciones i18n
    // (nexus.i18n_overrides). Solo accesible con editMode=true Y canEdit=L5+
    // (admin/director). NO es input de operario en planta — es admin traduciendo
    // labels de la UI a su idioma. Texto libre por definicion (traduccion).
    // Audit Pilar 2 §2 contempla i18n overrides como EXEMPT (admin only).
    return (
      <input
        ref={inputRef}
        type="text"
        data-zerotyping-exempt="i18n-translation-override"
        value={draft}
        onChange={(e) => setDraft(e.target.value)}
        onKeyDown={handleKey}
        onBlur={cancelEdit}
        disabled={saving}
        className={`${className} px-1 py-0.5 border-2 border-blue-500 rounded bg-yellow-50 text-black font-medium focus:outline-none`}
        title={`Editando en [${languageCode.toUpperCase()}] — Enter guarda · Esc cancela`}
        // Evita que el onBlur cierre antes de que reaccione el input (doble clic en el contenedor padre)
        onMouseDown={(e) => e.stopPropagation()}
      />
    )
  }

  const editableClass = canInteract
    ? 'cursor-text hover:bg-yellow-100 hover:outline hover:outline-1 hover:outline-yellow-400 rounded px-0.5 transition-colors'
    : ''

  return (
    <Tag
      className={`${className} ${editableClass}`}
      onDoubleClick={startEdit}
      title={canInteract ? `Doble clic para editar (${languageCode.toUpperCase()})` : undefined}
    >
      {currentValue}
    </Tag>
  )
}
