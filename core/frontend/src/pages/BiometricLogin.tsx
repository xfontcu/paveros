/**
 * BiometricLogin.tsx — Sprint 4
 * Login WebAuthn REAL con navigator.credentials.get()
 * Usa challenge del backend, envía assertion y redirige al dashboard del rol.
 */
import { useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { useWebAuthnAuth } from '../hooks/useWebAuthnAuth'
import { Fingerprint, AlertCircle, Loader2, LogIn } from 'lucide-react'

export default function BiometricLogin() {
  const navigate = useNavigate()
  const { authenticateWithBiometric, loading, error: hookError } = useWebAuthnAuth()

  const [staffId, setStaffId] = useState('')
  const [errorMsg, setErrorMsg] = useState<string | null>(null)
  const [authenticating, setAuthenticating] = useState(false)

  const handleLogin = async () => {
    setErrorMsg(null)
    setAuthenticating(true)

    try {
      const result = await authenticateWithBiometric(staffId || undefined)

      if (result.success && result.staffData) {
        // Redirigir según rol del operario
        const roleCode = result.staffData.role_code ?? 'ROL01'
        const destination = getRoleDashboard(roleCode)
        navigate(destination)
      } else {
        setErrorMsg(result.error ?? 'Autenticación biométrica fallida')
      }
    } catch (err: unknown) {
      const e = err as Error
      if (e?.name === 'NotAllowedError') {
        setErrorMsg('Operación cancelada o tiempo de espera agotado.')
      } else if (e?.name === 'NotSupportedError') {
        setErrorMsg('Este dispositivo no soporta WebAuthn.')
      } else {
        setErrorMsg(e?.message ?? 'Error durante la autenticación biométrica.')
      }
    } finally {
      setAuthenticating(false)
    }
  }

  const isLoading = loading || authenticating

  return (
    <div className="min-h-screen flex items-center justify-center bg-paver-dark p-4">
      <div className="w-full max-w-sm">
        <div className="bg-white/5 backdrop-blur-xl rounded-2xl border border-white/10 p-8">

          {/* Cabecera */}
          <div className="flex items-center gap-3 mb-6">
            <div className="p-2.5 bg-gradient-to-br from-paver-blue to-indigo-600 rounded-xl">
              <Fingerprint className="text-white" size={26} />
            </div>
            <div>
              <h1 className="text-xl font-bold text-white">Acceso Biométrico</h1>
              <p className="text-xs text-gray-500 dark:text-gray-400">WebAuthn sin contraseña</p>
            </div>
          </div>

          {/* Error */}
          {(errorMsg || hookError) && (
            <div className="flex items-start gap-2 bg-red-500/10 border border-red-500/20 text-red-400 text-sm rounded-lg px-4 py-3 mb-5">
              <AlertCircle size={16} className="flex-shrink-0 mt-0.5" />
              <span>{errorMsg || hookError}</span>
            </div>
          )}

          {/* ID operario (opcional si el autenticador tiene Resident Key) */}
          <div className="mb-5">
            <label className="block text-xs font-medium text-gray-500 dark:text-gray-400 mb-1.5">
              ID / Código de operario <span className="text-gray-600">(opcional)</span>
            </label>
            <input
              type="text"
              value={staffId}
              onChange={e => setStaffId(e.target.value)}
              placeholder="Dejar vacío si el dispositivo recuerda la cuenta"
              disabled={isLoading}
              className="w-full rounded-lg bg-white/10 border border-white/20 text-white text-sm px-3 py-2.5 placeholder-gray-500 focus:outline-none focus:border-paver-blue disabled:opacity-50"
            />
            <p className="text-[11px] text-gray-600 mt-1">
              Si registraste como Resident Key puedes dejar este campo vacío.
            </p>
          </div>

          {/* Botón login biométrico */}
          <button
            onClick={handleLogin}
            disabled={isLoading}
            className="w-full flex items-center justify-center gap-2 rounded-lg bg-paver-blue px-4 py-3 text-sm font-semibold text-white hover:bg-paver-blue/90 disabled:opacity-50 transition"
          >
            {isLoading ? (
              <>
                <Loader2 size={18} className="animate-spin" />
                Autenticando...
              </>
            ) : (
              <>
                <Fingerprint size={18} />
                Entrar con Biométrico
              </>
            )}
          </button>

          {/* Separador */}
          <div className="relative my-5">
            <div className="absolute inset-0 flex items-center">
              <div className="w-full border-t border-white/10" />
            </div>
            <div className="relative flex justify-center text-xs">
              <span className="bg-transparent text-gray-600 px-2">o bien</span>
            </div>
          </div>

          {/* Enlace a login con contraseña */}
          <button
            onClick={() => navigate('/login')}
            className="w-full flex items-center justify-center gap-2 rounded-lg bg-white/5 border border-white/10 px-4 py-2.5 text-sm text-gray-500 dark:text-gray-400 hover:bg-white/10 transition"
          >
            <LogIn size={16} />
            Iniciar sesión con contraseña
          </button>
        </div>
      </div>
    </div>
  )
}

function getRoleDashboard(roleCode: string): string {
  const map: Record<string, string> = {
    ROL01: '/kiosk',
    ROL02: '/dashboard',
    ROL03: '/dashboard',
    ROL04: '/dashboard',
    ROL05: '/dashboard',
    ROL10: '/rrhh',
    ROL20: '/quality',
  }
  return map[roleCode] ?? '/dashboard'
}
