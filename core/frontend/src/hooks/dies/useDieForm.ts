/**
 * useDieForm Hook
 *
 * Form state management for die creation/editing with validation,
 * status transitions, and submission handling.
 *
 * Location: F:\PaverOS\GrupoPaver\core\frontend\src\hooks\dies\useDieForm.ts
 */

import { useCallback, useState } from 'react'
import type { DieCreate, DieUpdate } from '../../api/dies/types'
import { diesApi } from '../../api/dies/diesApi'

/**
 * Valid die status transitions (state machine)
 */
const VALID_DIE_TRANSITIONS: Record<string, string[]> = {
  NEW: ['ACTIVE', 'ARCHIVED'],
  ACTIVE: ['MAINTENANCE', 'INACTIVE', 'ARCHIVED'],
  MAINTENANCE: ['ACTIVE', 'INACTIVE', 'ARCHIVED'],
  INACTIVE: ['ACTIVE', 'ARCHIVED'],
  ARCHIVED: [], // Terminal state
}

/**
 * Validation rules for die fields
 */
const DIES_VALIDATION_RULES: Record<string, (value: unknown) => string | null> = {
  die_number: (value) => {
    if (!value || typeof value !== 'string') {
      return 'Die number is required'
    }
    if (!/^[MC]-\d{4,5}$/.test(value)) {
      return 'Die number must match format M/C-NNNN[N]'
    }
    return null
  },
}

export interface UseDieFormReturn {
  formData: DieCreate
  errors: Record<string, string>
  validating: boolean
  touched: Set<string>
  currentStatus: string
  setField(field: string, value: unknown): void
  validate(field?: string): boolean
  validateForm(): boolean
  canTransitionTo(newStatus: string): boolean
  submit(): Promise<DieCreate | null>
}

/**
 * useDieForm Hook
 * Manages form state, validation, and submission for dies
 *
 * @param initialData - Initial form data
 * @param onSuccess - Callback on successful submission
 * @returns Object with form state and methods
 */
export function useDieForm(
  initialData?: Partial<DieCreate>,
  onSuccess?: () => void
): UseDieFormReturn {
  // State
  const [formData, setFormData] = useState<DieCreate>({
    company_id: initialData?.company_id || '',
    process_type_id: initialData?.process_type_id || '',
    die_number: initialData?.die_number || '',
    ...initialData,
  } as DieCreate)

  const [errors, setErrors] = useState<Record<string, string>>({})
  const [validating, setValidating] = useState(false)
  const [touched, setTouched] = useState<Set<string>>(new Set())
  const [currentStatus] = useState('NEW')

  /**
   * Set a single form field
   */
  const setField = useCallback((field: string, value: unknown) => {
    setFormData((prev) => ({
      ...prev,
      [field]: value,
    }))

    // Mark field as touched
    setTouched((prev) => new Set([...prev, field]))

    // Clear error for this field if value is provided
    if (value !== undefined && value !== null && value !== '') {
      setErrors((prev) => {
        const newErrors = { ...prev }
        delete newErrors[field]
        return newErrors
      })
    }
  }, [])

  /**
   * Validate a single field or entire form
   */
  const validate = useCallback((field?: string) => {
    setValidating(true)

    try {
      const fieldsToValidate = field ? [field] : Object.keys(DIES_VALIDATION_RULES)
      const newErrors: Record<string, string> = {}

      for (const fieldName of fieldsToValidate) {
        const validator = DIES_VALIDATION_RULES[fieldName]
        if (validator) {
          const value = formData[fieldName as keyof DieCreate]
          const error = validator(value)
          if (error) {
            newErrors[fieldName] = error
          }
        }
      }

      setErrors((prev) => ({
        ...prev,
        ...newErrors,
      }))

      return Object.keys(newErrors).length === 0
    } finally {
      setValidating(false)
    }
  }, [formData])

  /**
   * Validate entire form
   */
  const validateForm = useCallback((): boolean => {
    const isValid = validate()
    return isValid
  }, [validate])

  /**
   * Check if status transition is valid
   */
  const canTransitionTo = useCallback((newStatus: string): boolean => {
    const validTransitions = VALID_DIE_TRANSITIONS[currentStatus] || []
    return validTransitions.includes(newStatus)
  }, [currentStatus])

  /**
   * Submit form (POST for create, PUT for update)
   */
  const submit = useCallback(
    async (): Promise<DieCreate | null> => {
      // Validate form first
      if (!validateForm()) {
        return null
      }

      setValidating(true)

      try {
        // Determine if creating or updating based on presence of id
        const hasId = 'id' in formData && formData.id
        let result

        if (hasId) {
          // Update
          const { id, ...updateData } = formData
          result = await diesApi.update(id as string, updateData as DieUpdate)
        } else {
          // Create
          result = await diesApi.create(formData)
        }

        // Call success callback if provided
        if (onSuccess) {
          onSuccess()
        }

        return result as unknown as DieCreate
      } catch (err) {
        const errorMsg = err instanceof Error ? err.message : String(err)

        // Extract field-level errors if available
        if (errorMsg.includes('validation')) {
          setErrors((prev) => ({
            ...prev,
            _form: `Validation error: ${errorMsg}`,
          }))
        } else {
          setErrors((prev) => ({
            ...prev,
            _form: `Submit error: ${errorMsg}`,
          }))
        }

        return null
      } finally {
        setValidating(false)
      }
    },
    [formData, validateForm, onSuccess]
  )

  return {
    formData,
    errors,
    validating,
    touched,
    currentStatus,
    setField,
    validate,
    validateForm,
    canTransitionTo,
    submit,
  }
}
