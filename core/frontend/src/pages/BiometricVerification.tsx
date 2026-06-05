/**
 * BiometricVerification.tsx - NORM 5 FIDO2 Verification
 * Verificación de datos biométricos capturados
 */
import { useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { useBiometricAPI } from '../hooks/useBiometricAPI'
import { CheckCircle, AlertCircle, XCircle } from 'lucide-react'
import { PageHeader } from '../components/ui/PageHeader'

export default function BiometricVerification() {
  const navigate = useNavigate()
  const { verify, loading, error } = useBiometricAPI()

  const [enrollmentId, setEnrollmentId] = useState('')
  const [verificationHash, setVerificationHash] = useState('')
  const [matchConfidence, setMatchConfidence] = useState(0)
  const [verificationResult, setVerificationResult] = useState<boolean | null>(null)

  // Simular captura y hash de verificación
  const handleCaptureForVerification = () => {
    const hash = btoa(
      JSON.stringify({
        timestamp: Date.now(),
        session: Math.random(),
        verification: true,
      })
    )
    setVerificationHash(hash)
    // Simular confidence score
    setMatchConfidence(Math.floor(Math.random() * 40) + 60) // 60-100%
  }

  const handleVerify = async () => {
    if (!enrollmentId || !verificationHash) {
      alert('Ingresa ID de enrollment y captura tu biométrico')
      return
    }

    const result = await verify({
      enrollmentId,
      verificationHash,
      matchConfidence,
    })

    setVerificationResult(result.success)
  }

  return (
    <div className="min-h-screen flex items-center justify-center bg-paver-dark p-4">
      <div className="w-full max-w-md">
        <div className="bg-white/5 backdrop-blur-xl rounded-2xl border border-white/10 p-8">
          <PageHeader
            onBack={() => navigate(-1)}
            title={<h1 className="text-2xl font-bold text-white">Verificación Biométrica</h1>}
            subtitle={<span className="text-xs text-gray-500 dark:text-gray-400">WebAuthn FIDO2 — Verificación de identidad</span>}
            className="mb-6"
          />

          {error && (
            <div className="flex items-center gap-2 bg-red-500/10 border border-red-500/20 text-red-400 text-sm rounded-lg px-4 py-3 mb-5">
              <AlertCircle size={16} />
              {error}
            </div>
          )}

          {verificationResult === true && (
            <div className="flex items-center gap-2 bg-green-500/10 border border-green-500/20 text-green-400 text-sm rounded-lg px-4 py-3 mb-5">
              <CheckCircle size={16} />
              ✓ Biométrico verificado - Coincidencia: {matchConfidence}%
            </div>
          )}

          {verificationResult === false && (
            <div className="flex items-center gap-2 bg-red-500/10 border border-red-500/20 text-red-400 text-sm rounded-lg px-4 py-3 mb-5">
              <XCircle size={16} />
              ✗ No coincide - Intenta nuevamente
            </div>
          )}

          {/* Enrollment ID input */}
          <div className="mb-6">
            <label className="block text-sm font-medium text-gray-300 mb-2">
              ID de Enrollment
            </label>
            <input
              type="text"
              value={enrollmentId}
              onChange={(e) => setEnrollmentId(e.target.value)}
              placeholder="ID del registro biométrico"
              className="w-full rounded-lg border border-white/10 bg-white/5 px-4 py-2.5 text-sm text-white placeholder-gray-500 focus:outline-none focus:ring-2 focus:ring-paver-gold/50"
            />
          </div>

          {/* Captura de verificación */}
          <button
            onClick={handleCaptureForVerification}
            disabled={loading}
            className="w-full flex items-center justify-center gap-2 rounded-lg bg-paver-blue px-4 py-3 text-sm font-semibold text-white mb-4 hover:bg-paver-blue/90 disabled:opacity-50"
          >
            {verificationHash ? '✓' : '📱'} {verificationHash ? 'Captura Realizada' : 'Capturar para Verificación'}
          </button>

          {/* Confidence display */}
          {verificationHash && (
            <div className="mb-6 p-4 bg-white/5 rounded-lg border border-white/10">
              <p className="text-sm text-gray-300 mb-2">
                Confianza de Coincidencia: {matchConfidence}%
              </p>
              <div className="w-full h-2 bg-white/20 rounded-full overflow-hidden">
                <div
                  className="h-full bg-gradient-to-r from-paver-blue to-paver-gold transition-all"
                  style={{ width: `${matchConfidence}%` }}
                />
              </div>
            </div>
          )}

          {/* Verify button */}
          <button
            onClick={handleVerify}
            disabled={!enrollmentId || !verificationHash || loading}
            className="w-full flex items-center justify-center gap-2 rounded-lg bg-paver-gold px-4 py-3 text-sm font-semibold text-paver-dark hover:bg-paver-gold/90 disabled:opacity-50 mb-4"
          >
            {loading ? 'Verificando...' : 'Verificar Biométrico'}
          </button>

          <button
            onClick={() => navigate('/login')}
            className="w-full text-xs text-gray-600 dark:text-gray-300 hover:text-gray-400"
          >
            Volver a login
          </button>
        </div>
      </div>
    </div>
  )
}
