/**
 * useBiometricAPI - Hook para integración FIDO2 WebAuthn
 * NORM 5: Passwordless Authentication
 */
import { useState, useCallback } from 'react'
import api from '../services/api'

export interface BiometricEnrollmentRequest {
  biometricType: 'face' | 'iris' | 'fingerprint'
  enrollmentHash: string
  qualityScore: number
}

export interface BiometricVerificationRequest {
  enrollmentId: string
  verificationHash: string
  matchConfidence: number
}

export interface WebAuthnLoginRequest {
  webauthnId: string
  credentialSignature: string
  signCount: number
}

export interface BiometricResponse {
  success: boolean
  message: string
  enrollmentId?: string
  jwt?: string
  error?: string
}

export function useBiometricAPI() {
  const [loading, setLoading] = useState(false)
  const [error, setError] = useState<string | null>(null)

  /**
   * Register biometric enrollment
   * POST /api/auth/fido2/register
   */
  const register = useCallback(
    async (data: BiometricEnrollmentRequest): Promise<BiometricResponse> => {
      setLoading(true)
      setError(null)
      try {
        const response = await api.post('/auth/fido2/register', {
          biometricType: data.biometricType,
          enrollmentHash: data.enrollmentHash,
          qualityScore: data.qualityScore,
        })
        return {
          success: true,
          message: 'Biometric enrolled successfully',
          enrollmentId: response.data.enrollmentId,
        }
      } catch (err: any) {
        const errorMsg = err.response?.data?.detail || 'Enrollment failed'
        setError(errorMsg)
        return {
          success: false,
          message: errorMsg,
          error: errorMsg,
        }
      } finally {
        setLoading(false)
      }
    },
    []
  )

  /**
   * Verify biometric match
   * POST /api/auth/fido2/verify
   */
  const verify = useCallback(
    async (data: BiometricVerificationRequest): Promise<BiometricResponse> => {
      setLoading(true)
      setError(null)
      try {
        const response = await api.post('/auth/fido2/verify', {
          enrollmentId: data.enrollmentId,
          verificationHash: data.verificationHash,
          matchConfidence: data.matchConfidence,
        })
        return {
          success: response.data.match === true,
          message: response.data.match ? 'Match verified' : 'No match',
        }
      } catch (err: any) {
        const errorMsg = err.response?.data?.detail || 'Verification failed'
        setError(errorMsg)
        return {
          success: false,
          message: errorMsg,
          error: errorMsg,
        }
      } finally {
        setLoading(false)
      }
    },
    []
  )

  /**
   * Passwordless login with WebAuthn
   * POST /api/auth/fido2/login
   */
  const login = useCallback(
    async (data: WebAuthnLoginRequest): Promise<BiometricResponse> => {
      setLoading(true)
      setError(null)
      try {
        const response = await api.post('/auth/fido2/login', {
          webauthnId: data.webauthnId,
          credentialSignature: data.credentialSignature,
          signCount: data.signCount,
        })

        // JWT ya guardado en httpOnly cookie por backend (auth.py:1503).
        // NO duplicar en sessionStorage — XSS-vulnerable y rompe SameSite.
        return {
          success: true,
          message: 'Login successful',
          jwt: response.data.jwt,
        }
      } catch (err: any) {
        const errorMsg = err.response?.data?.detail || 'Login failed'
        setError(errorMsg)
        return {
          success: false,
          message: errorMsg,
          error: errorMsg,
        }
      } finally {
        setLoading(false)
      }
    },
    []
  )

  return {
    register,
    verify,
    login,
    loading,
    error,
  }
}
