/**
 * PasswordlessLogin.tsx - NORM 5 FIDO2 Passwordless Login
 * Login sin contraseña usando WebAuthn
 */
import { useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { useBiometricAPI } from '../hooks/useBiometricAPI'
import { CheckCircle, AlertCircle, Key } from 'lucide-react'

export default function PasswordlessLogin() {
  const navigate = useNavigate()
  const { login, loading, error } = useBiometricAPI()

  const [webauthnId, setWebauthnId] = useState('')
  const [credentialSignature, setCredentialSignature] = useState('')
  const [signCount, setSignCount] = useState(0)
  const [success, setSuccess] = useState(false)

  // Simular captura WebAuthn
  const handleCaptureWebAuthn = () => {
    // Simular generación de credenciales WebAuthn
    const signature = btoa(
      JSON.stringify({
        challenge: Math.random().toString(36),
        timestamp: Date.now(),
        origin: window.location.origin,
      })
    )

    setCredentialSignature(signature)
    setSignCount((prev) => prev + 1) // Incrementar sign_count para detección de cloning
  }

  const handleWebAuthnLogin = async () => {
    if (!webauthnId || !credentialSignature) {
      alert('Ingresa tu WebAuthn ID y captura el dispositivo')
      return
    }

    const result = await login({
      webauthnId,
      credentialSignature,
      signCount,
    })

    if (result.success && result.jwt) {
      setSuccess(true)
      // Guardar JWT en sessionStorage
      sessionStorage.setItem('authToken', result.jwt)
      // Redirigir al dashboard
      setTimeout(() => {
        navigate('/dashboard', { replace: true })
      }, 1500)
    }
  }

  return (
    <div className="min-h-screen flex items-center justify-center bg-paver-dark p-4">
      <div className="w-full max-w-md">
        <div className="bg-white/5 backdrop-blur-xl rounded-2xl border border-white/10 p-8">
          <h1 className="text-2xl font-bold text-white mb-6 flex items-center gap-2">
            <Key size={24} className="text-paver-gold" />
            Login sin Contraseña
          </h1>

          {error && (
            <div className="flex items-center gap-2 bg-red-500/10 border border-red-500/20 text-red-400 text-sm rounded-lg px-4 py-3 mb-5">
              <AlertCircle size={16} />
              {error}
            </div>
          )}

          {success && (
            <div className="flex items-center gap-2 bg-green-500/10 border border-green-500/20 text-green-400 text-sm rounded-lg px-4 py-3 mb-5">
              <CheckCircle size={16} />
              ✓ Login exitoso - Redirigiendo...
            </div>
          )}

          {!success && (
            <>
              {/* WebAuthn ID Input */}
              <div className="mb-6">
                <label className="block text-sm font-medium text-gray-300 mb-2">
                  WebAuthn ID
                </label>
                <input
                  type="text"
                  value={webauthnId}
                  onChange={(e) => setWebauthnId(e.target.value)}
                  placeholder="Tu identificador WebAuthn"
                  className="w-full rounded-lg border border-white/10 bg-white/5 px-4 py-2.5 text-sm text-white placeholder-gray-500 focus:outline-none focus:ring-2 focus:ring-paver-gold/50"
                />
              </div>

              {/* Security Info */}
              <div className="mb-6 p-4 bg-paver-blue/10 border border-paver-blue/20 rounded-lg">
                <p className="text-xs text-gray-300 mb-2">
                  <span className="font-semibold">🔒 Seguridad:</span>
                </p>
                <ul className="text-xs text-gray-500 dark:text-gray-400 space-y-1">
                  <li>• Usa tu dispositivo biométrico registrado</li>
                  <li>• Sign count: {signCount} (detección de cloning)</li>
                  <li>• No se transmiten contraseñas</li>
                </ul>
              </div>

              {/* Capture WebAuthn */}
              <button
                onClick={handleCaptureWebAuthn}
                disabled={loading}
                className="w-full flex items-center justify-center gap-2 rounded-lg bg-paver-blue px-4 py-3 text-sm font-semibold text-white mb-4 hover:bg-paver-blue/90 disabled:opacity-50"
              >
                {credentialSignature ? '✓' : '📱'}{' '}
                {credentialSignature ? 'Autenticación Capturada' : 'Capturar Dispositivo'}
              </button>

              {/* Sign Count Display */}
              {credentialSignature && (
                <div className="mb-4 p-3 bg-white/5 rounded-lg border border-white/10">
                  <p className="text-xs text-gray-500 dark:text-gray-400">
                    Sign Count: <span className="text-paver-gold font-semibold">{signCount}</span>
                  </p>
                </div>
              )}

              {/* Login Button */}
              <button
                onClick={handleWebAuthnLogin}
                disabled={!webauthnId || !credentialSignature || loading}
                className="w-full flex items-center justify-center gap-2 rounded-lg bg-paver-gold px-4 py-3 text-sm font-semibold text-paver-dark hover:bg-paver-gold/90 disabled:opacity-50 mb-4"
              >
                {loading ? 'Autenticando...' : 'Login con WebAuthn'}
              </button>

              <button
                onClick={() => navigate('/login')}
                className="w-full text-xs text-gray-600 dark:text-gray-300 hover:text-gray-400"
              >
                Volver a login tradicional
              </button>
            </>
          )}
        </div>
      </div>
    </div>
  )
}
