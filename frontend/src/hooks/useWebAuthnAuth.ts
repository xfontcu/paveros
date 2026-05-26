/**
 * useWebAuthnAuth.ts — Sprint 4
 * Hook para autenticación WebAuthn REAL usando navigator.credentials.get().
 * Gestiona: challenge → autenticador → assertion → backend.
 */
import { useState, useCallback } from 'react'
import { webauthnApi } from '../services/api'

interface StaffAuthData {
  staff_id: string
  employee_code: string | null
  display_name: string
  sign_count: number
  role_code?: string
}

interface AuthResult {
  success: boolean
  staffData?: StaffAuthData
  error?: string
}

function b64urlEncode(buffer: ArrayBuffer): string {
  const bytes = new Uint8Array(buffer)
  let binary = ''
  bytes.forEach(b => (binary += String.fromCharCode(b)))
  return btoa(binary)
    .replace(/\+/g, '-')
    .replace(/\//g, '_')
    .replace(/=+$/, '')
}

function b64urlToUint8Array(b64url: string): Uint8Array {
  const padding = 4 - (b64url.length % 4)
  const b64 = b64url + (padding !== 4 ? '='.repeat(padding) : '')
  const binary = atob(b64.replace(/-/g, '+').replace(/_/g, '/'))
  return Uint8Array.from(binary, c => c.charCodeAt(0))
}

export function useWebAuthnAuth() {
  const [loading, setLoading] = useState(false)
  const [error, setError] = useState<string | null>(null)

  const authenticateWithBiometric = useCallback(
    async (staffId?: string): Promise<AuthResult> => {
      setLoading(true)
      setError(null)

      try {
        // Paso 1: Obtener challenge de autenticación del backend
        const beginData = await webauthnApi.authenticateBegin(staffId)

        // Construir PublicKeyCredentialRequestOptions
        const requestOptions: PublicKeyCredentialRequestOptions = {
          challenge: b64urlToUint8Array(beginData.challenge) as BufferSource,
          rpId: beginData.rpId,
          timeout: beginData.timeout ?? 60000,
          userVerification: 'required',
          allowCredentials: (beginData.allowCredentials ?? []).map(
            (c: { type: string; id: string }) => ({
              type: c.type as PublicKeyCredentialType,
              id: b64urlToUint8Array(c.id) as BufferSource,
            }),
          ),
        }

        // Paso 2: Pedir aserción al autenticador del dispositivo
        const credential = await navigator.credentials.get({
          publicKey: requestOptions,
        }) as PublicKeyCredential | null

        if (!credential) {
          throw new Error('El autenticador no devolvió aserción')
        }

        const response = credential.response as AuthenticatorAssertionResponse

        const credentialId = b64urlEncode(credential.rawId)
        const clientDataJSON = b64urlEncode(response.clientDataJSON)
        const authenticatorData = b64urlEncode(response.authenticatorData)
        const signature = b64urlEncode(response.signature)
        const userHandle = response.userHandle ? b64urlEncode(response.userHandle) : undefined

        // Paso 3: Enviar assertion al backend para verificación
        const completeResult = await webauthnApi.authenticateComplete({
          credential_id: credentialId,
          client_data_json: clientDataJSON,
          authenticator_data: authenticatorData,
          signature,
          user_handle: userHandle,
        })

        if (completeResult.success) {
          return {
            success: true,
            staffData: {
              staff_id: completeResult.staff_id,
              employee_code: completeResult.employee_code ?? null,
              display_name: completeResult.display_name ?? '',
              sign_count: completeResult.sign_count ?? 0,
              role_code: completeResult.role_code,
            },
          }
        } else {
          const msg = completeResult.detail ?? 'Autenticación fallida'
          setError(msg)
          return { success: false, error: msg }
        }
      } catch (err: unknown) {
        if (err instanceof DOMException) {
          throw err
        }
        const msg = err instanceof Error ? err.message : 'Error en la autenticación biométrica'
        setError(msg)
        return { success: false, error: msg }
      } finally {
        setLoading(false)
      }
    },
    [],
  )

  return { authenticateWithBiometric, loading, error }
}
