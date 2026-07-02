/**
 * useDieNumber Hook
 *
 * Manages die number generation, validation, and availability checking.
 * Supports smart code format validation and AJAX debouncing.
 *
 * Location: F:\PaverOS\GrupoPaver\core\frontend\src\hooks\dies\useDieNumber.ts
 */

import { useCallback, useRef, useState } from 'react'
import { diesApi } from '../../api/dies/diesApi'

/**
 * Regex pattern for die number validation: M/C-NNNN[N]
 * Examples: M-1234, C-12345, M-0001
 */
const DIE_NUMBER_REGEX = /^[MC]-\d{4,5}$/

export interface UseDieNumberReturn {
  generatedNumber: string
  isAvailable: boolean
  loading: boolean
  checkAvailability(number: string): Promise<boolean>
  generateNumber(): Promise<string>
}

/**
 * useDieNumber Hook
 * Manages die number generation and availability checking with debouncing
 *
 * @param companyId - Company ID for generating numbers (RLS context)
 * @param debounceMs - Debounce delay for availability check (default: 500ms)
 * @returns Object with generated number, availability status, and methods
 */
export function useDieNumber(companyId: string, debounceMs = 500): UseDieNumberReturn {
  // State
  const [generatedNumber, setGeneratedNumber] = useState('')
  const [isAvailable, setIsAvailable] = useState(false)
  const [loading, setLoading] = useState(false)

  // Debounce timer ref
  const debounceTimerRef = useRef<ReturnType<typeof setTimeout> | null>(null)
  const lastCheckedRef = useRef<string>('')

  /**
   * Validate die number format
   */
  const isValidFormat = (number: string): boolean => {
    return DIE_NUMBER_REGEX.test(number)
  }

  /**
   * Check availability of a die number with debouncing
   */
  const checkAvailability = useCallback(
    async (number: string): Promise<boolean> => {
      // Validate format first
      if (!isValidFormat(number)) {
        setIsAvailable(false)
        return false
      }

      // Skip if already checked this number
      if (lastCheckedRef.current === number) {
        return isAvailable
      }

      // Clear previous debounce timer
      if (debounceTimerRef.current) {
        clearTimeout(debounceTimerRef.current)
      }

      setLoading(true)

      // Debounce the actual API call
      return new Promise<boolean>((resolve) => {
        debounceTimerRef.current = setTimeout(async () => {
          try {
            const result = await diesApi.checkNumber(number)

            // If exists is false, the number is available
            const available = !result.exists
            setIsAvailable(available)
            lastCheckedRef.current = number

            resolve(available)
          } catch (err) {
            // On error, assume number is not available for safety
            setIsAvailable(false)
            lastCheckedRef.current = number
            resolve(false)
          } finally {
            setLoading(false)
          }
        }, debounceMs)
      })
    },
    [isAvailable, debounceMs]
  )

  /**
   * Generate a new die number
   */
  const generateNumber = useCallback(async (): Promise<string> => {
    if (!companyId) {
      throw new Error('Company ID is required')
    }

    setLoading(true)

    try {
      // Request next available number from backend
      const result = await diesApi.nextNumber('M')

      if (!result || !result.die_number) {
        throw new Error('Failed to generate die number')
      }

      const newNumber = result.die_number

      // Validate format
      if (!isValidFormat(newNumber)) {
        throw new Error(`Generated number ${newNumber} does not match expected format`)
      }

      setGeneratedNumber(newNumber)

      // Check availability of newly generated number
      const available = await checkAvailability(newNumber)

      if (!available) {
        throw new Error('Generated number is already in use')
      }

      setIsAvailable(true)
      return newNumber
    } catch (err) {
      const errorMsg = err instanceof Error ? err.message : String(err)
      setIsAvailable(false)
      throw new Error(`Failed to generate die number: ${errorMsg}`)
    } finally {
      setLoading(false)
    }
  }, [companyId, checkAvailability])

  return {
    generatedNumber,
    isAvailable,
    loading,
    checkAvailability,
    generateNumber,
  }
}
