/**
 * useWebAuthnRegister.ts — Sprint 4
 * Hook para registro WebAuthn REAL usando navigator.credentials.create().
 * Gestiona el flujo completo: challenge → autenticador → attestation → backend.
 */
import { useState, useCallback } from 'react'
import { webauthnApi } from '../services/api'

interface RegisterResult {
  success: boolean
  credentialId?: string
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

export function useWebAuthnRegister() {
  const [loading, setLoading] = useState(false)
  const [error, setError] = useState<string | null>(null)

  const registerCredential = useCallback(
    async (staffId: string, deviceName?: string): Promise<RegisterResult> => {
      setLoading(true)
      setError(null)

      try {
        // Paso 1: Obtener challenge del backend
        const beginData = await webauthnApi.registerBegin(staffId)

        // Construir PublicKeyCredentialCreationOptions correctamente tipado
        const creationOptions: PublicKeyCredentialCreationOptions = {
          challenge: b64urlToUint8Array(beginData.challenge) as BufferSource,
          rp: {
            id: beginData.rp.id,
            name: beginData.rp.name,
          },
          user: {
            id: b64urlToUint8Array(beginData.user.id) as BufferSource,
            name: beginData.user.name,
            displayName: beginData.user.displayName,
          },
          pubKeyCredParams: beginData.pubKeyCredParams as PublicKeyCredentialParameters[],
          timeout: beginData.timeout ?? 60000,
          attestation: (beginData.attestation as AttestationConveyancePreference) ?? 'none',
          authenticatorSelection: {
            authenticatorAttachment: 'platform',
            userVerification: 'required',
            residentKey: 'preferred',
          },
          extensions: { credProps: true },
        }

        // Paso 2: Activar autenticador del dispositivo (huella/cara/PIN)
        const credential = await navigator.credentials.create({
          publicKey: creationOptions,
        }) as PublicKeyCredential | null

        if (!credential) {
          throw new Error('El autenticador no devolvió credencial')
        }

        const response = credential.response as AuthenticatorAttestationResponse

        // Extraer attestationObject y clientDataJSON
        const clientDataJSON = b64urlEncode(response.clientDataJSON)
        const attestationObject = b64urlEncode(response.attestationObject)
        const credentialId = b64urlEncode(credential.rawId)

        // Extraer authenticatorData (disponible en browsers modernos)
        let authenticatorDataB64 = ''
        let publicKeyCoseB64 = ''

        if (typeof response.getAuthenticatorData === 'function') {
          authenticatorDataB64 = b64urlEncode(response.getAuthenticatorData())
        }

        if (typeof response.getPublicKey === 'function') {
          const pubKeyDer = response.getPublicKey()
          if (pubKeyDer) {
            // Convertir DER a COSE es complejo; usamos la representación DER como fallback
            publicKeyCoseB64 = b64urlEncode(pubKeyDer)
          }
        }

        // Paso 3: Enviar attestation al backend
        const completeResult = await webauthnApi.registerComplete({
          staff_id: staffId,
          credential_id: credentialId,
          client_data_json: clientDataJSON,
          attestation_object: attestationObject,
          public_key_cose: publicKeyCoseB64,
          authenticator_data: authenticatorDataB64,
          device_name: deviceName,
        })

        if (completeResult.success) {
          return { success: true, credentialId: completeResult.credential_id }
        } else {
          const msg = completeResult.detail ?? 'Error al completar el registro'
          setError(msg)
          return { success: false, error: msg }
        }
      } catch (err: unknown) {
        // Re-lanzar errores WebAuthn conocidos para que BiometricEnrollment los maneje
        if (err instanceof DOMException) {
          throw err
        }
        const msg = err instanceof Error ? err.message : 'Error inesperado en el registro'
        setError(msg)
        return { success: false, error: msg }
      } finally {
        setLoading(false)
      }
    },
    [],
  )

  return { registerCredential, loading, error }
}
