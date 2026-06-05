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
   * DEPRECATED 2026-05-27: endpoint /auth/fido2/register → 410 Gone.
   * V503 dropeó dome_biometric.biometric_enrollments. Migración a W3C standard:
   *   POST /webauthn/register/begin    → challenge
   *   POST /webauthn/register/complete → public key + sign count
   * Director #44 biometría sesión dedicada pendiente.
   */
  const register = useCallback(
    async (_data: BiometricEnrollmentRequest): Promise<BiometricResponse> => {
      const msg =
        'Registro biométrico W3C aún no implementado en frontend. ' +
        'Use credenciales tradicionales mientras se migra a /webauthn/register/*.'
      setError(msg)
      return { success: false, message: msg, error: 'endpoint_gone' }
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
   * DEPRECATED 2026-05-27: endpoint /auth/fido2/login → 410 Gone.
   * Pendiente migración a flujo W3C standard (webauthn_real.py):
   *   POST /webauthn/authenticate/begin   → challenge
   *   POST /webauthn/authenticate/complete → response signature
   * Director #44 biometría: sesión dedicada pendiente.
   */
  const login = useCallback(
    async (_data: WebAuthnLoginRequest): Promise<BiometricResponse> => {
      const msg =
        'Login biométrico W3C aún no implementado en frontend. ' +
        'Use login tradicional mientras se migra a /webauthn/authenticate/*.'
      setError(msg)
      return { success: false, message: msg, error: 'endpoint_gone' }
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
