/**
 * BiometricVerify - Página de verificación cuando IA detecta anomalía
 *
 * Contexto: El sistema detectó comportamiento inusual
 * Acción: Solicitar re-captura de biométrico para confirmar identidad
 *
 * Flujo:
 * 1. Usuario ve alerta de anomalía
 * 2. Hace click en "Verificar identidad"
 * 3. Se abre esta página
 * 4. Captura biométrico nuevamente
 * 5. Si coincide: sesión continúa
 * 6. Si no coincide: sesión bloqueada
 */

import { useState } from 'react'
import { useNavigate } from 'react-router-dom'
import api from '../services/api'

type VerificationStep = 'instructions' | 'capturing' | 'processing' | 'success' | 'failed'

export default function BiometricVerify() {
  const navigate = useNavigate()
  const [step, setStep] = useState<VerificationStep>('instructions')
  const [biometricType, setBiometricType] = useState<'face' | 'iris' | 'fingerprint'>('face')
  const [error, setError] = useState<string | null>(null)
  const [matchScore, setMatchScore] = useState<number>(0)

  const handleStartVerification = (type: 'face' | 'iris' | 'fingerprint') => {
    setBiometricType(type)
    setStep('capturing')
    setError(null)
  }

  const handleCaptureBiometric = async () => {
    setStep('processing')
    try {
      // Simular captura de biométrico
      const enrollmentHash = await captureBiometric(biometricType)
      const qualityScore = 85 // Simulado

      // Enviar a verificación
      const response = await api.post('/api/v1/auth/fido2/verify', {
        enrollmentId: 'current-user-id', // Se obtendría del contexto
        verificationHash: enrollmentHash,
        matchConfidence: qualityScore,
      })

      if (response.data.match) {
        setMatchScore(response.data.matchConfidence)
        setStep('success')
        // Después de 2 segundos, volver al dashboard
        setTimeout(() => {
          navigate(-1)
        }, 2000)
      } else {
        setError('Biométrico no coincide. Por favor, intenta nuevamente.')
        setStep('failed')
      }
    } catch (err: any) {
      setError(err.response?.data?.error || 'Error al procesar biométrico')
      setStep('failed')
    }
  }

  return (
    <div className="min-h-screen bg-paver-dark flex items-center justify-center p-4">
      <div className="w-full max-w-md bg-white rounded-lg shadow-2xl overflow-hidden">
        {/* Header */}
        <div className="bg-paver-blue text-white p-6">
          <h1 className="text-2xl font-bold">Verificación de Identidad</h1>
          <p className="text-blue-100 text-sm mt-1">
            Necesitamos confirmar que eres tú mismo
          </p>
        </div>

        {/* Content */}
        <div className="p-6">
          {step === 'instructions' && (
            <div className="space-y-6">
              <div className="bg-yellow-50 border border-paver-orange rounded-lg p-4">
                <h2 className="font-semibold text-paver-orange mb-2">
                  ⚠️ Se detectó acceso inusual
                </h2>
                <p className="text-sm text-gray-700">
                  Por razones de seguridad, hemos detectado patrones de comportamiento
                  diferentes al habitual. Por favor, verifica tu identidad capturando tu
                  biométrico nuevamente.
                </p>
              </div>

              <div>
                <h3 className="font-semibold text-gray-800 mb-3">
                  Elige el tipo de verificación:
                </h3>
                <div className="space-y-2">
                  <button
                    onClick={() => handleStartVerification('face')}
                    className="w-full p-4 border-2 border-gray-200 rounded-lg hover:border-paver-blue hover:bg-blue-50 transition text-left"
                  >
                    <div className="font-semibold text-paver-blue">👤 Reconocimiento Facial</div>
                    <p className="text-xs text-gray-600 mt-1">
                      Captura tu cara con la cámara web
                    </p>
                  </button>

                  <button
                    onClick={() => handleStartVerification('iris')}
                    className="w-full p-4 border-2 border-gray-200 rounded-lg hover:border-paver-blue hover:bg-blue-50 transition text-left"
                  >
                    <div className="font-semibold text-paver-blue">👁️ Escaneo de Iris</div>
                    <p className="text-xs text-gray-600 mt-1">
                      Requiere escáner de iris
                    </p>
                  </button>

                  <button
                    onClick={() => handleStartVerification('fingerprint')}
                    className="w-full p-4 border-2 border-gray-200 rounded-lg hover:border-paver-blue hover:bg-blue-50 transition text-left"
                  >
                    <div className="font-semibold text-paver-blue">👆 Huella Dactilar</div>
                    <p className="text-xs text-gray-600 mt-1">
                      Requiere lector de huella
                    </p>
                  </button>
                </div>
              </div>

              <button
                onClick={() => navigate(-1)}
                className="w-full py-2 text-gray-600 hover:text-gray-800 border border-gray-300 rounded-lg transition"
              >
                Cancelar
              </button>
            </div>
          )}

          {step === 'capturing' && (
            <div className="space-y-6">
              <div className="bg-blue-50 rounded-lg p-8 text-center">
                <div className="text-6xl mb-4">
                  {biometricType === 'face' && '📷'}
                  {biometricType === 'iris' && '👁️'}
                  {biometricType === 'fingerprint' && '👆'}
                </div>
                <p className="text-gray-700 font-semibold mb-4">
                  {biometricType === 'face' && 'Mirá a la cámara'}
                  {biometricType === 'iris' && 'Coloca tu ojo en el escáner'}
                  {biometricType === 'fingerprint' && 'Coloca tu dedo en el lector'}
                </p>
                <div className="w-24 h-24 mx-auto bg-paver-blue rounded-full animate-pulse"></div>
              </div>

              <button
                onClick={handleCaptureBiometric}
                className="w-full bg-paver-blue text-white font-semibold py-3 rounded-lg hover:bg-blue-800 transition"
              >
                Capturar
              </button>

              <button
                onClick={() => setStep('instructions')}
                className="w-full py-2 text-gray-600 hover:text-gray-800 border border-gray-300 rounded-lg transition"
              >
                Atrás
              </button>
            </div>
          )}

          {step === 'processing' && (
            <div className="space-y-6 text-center py-8">
              <div className="flex justify-center mb-4">
                <div className="relative w-16 h-16">
                  <div className="absolute inset-0 rounded-full border-4 border-gray-200"></div>
                  <div className="absolute inset-0 rounded-full border-4 border-transparent border-t-paver-blue animate-spin"></div>
                </div>
              </div>
              <p className="text-gray-700">Procesando biométrico...</p>
              <p className="text-xs text-gray-600 dark:text-gray-300">
                Esto puede tomar unos segundos
              </p>
            </div>
          )}

          {step === 'success' && (
            <div className="space-y-6">
              <div className="bg-green-50 rounded-lg p-8 text-center">
                <div className="text-6xl mb-4">✅</div>
                <h2 className="font-bold text-green-700 text-lg mb-2">
                  Verificación exitosa
                </h2>
                <p className="text-gray-600 text-sm">
                  Tu identidad ha sido confirmada. Match score: <span className="font-bold">{matchScore}%</span>
                </p>
              </div>

              <div className="bg-blue-50 rounded-lg p-4 text-sm text-gray-700">
                <p className="font-semibold mb-2">✓ Tu sesión está protegida</p>
                <p>
                  El sistema ha confirmado que eres el usuario legítimo. Continuando...
                </p>
              </div>
            </div>
          )}

          {step === 'failed' && (
            <div className="space-y-6">
              <div className="bg-red-50 rounded-lg p-8 text-center">
                <div className="text-6xl mb-4">❌</div>
                <h2 className="font-bold text-paver-red text-lg mb-2">
                  Verificación fallida
                </h2>
                <p className="text-gray-600 text-sm">
                  El biométrico no coincide con el registrado
                </p>
              </div>

              {error && (
                <div className="bg-red-50 border border-paver-red rounded-lg p-4">
                  <p className="text-sm text-paver-red">{error}</p>
                </div>
              )}

              <div className="space-y-2">
                <button
                  onClick={() => setStep('instructions')}
                  className="w-full bg-paver-orange text-white font-semibold py-3 rounded-lg hover:bg-orange-600 transition"
                >
                  Intentar nuevamente
                </button>

                <button
                  onClick={async () => {
                    await api.post('/auth/logout')
                    navigate('/login')
                  }}
                  className="w-full bg-paver-red text-white font-semibold py-3 rounded-lg hover:bg-red-600 transition"
                >
                  Cerrar sesión
                </button>
              </div>
            </div>
          )}
        </div>
      </div>
    </div>
  )
}

// Mock function - en producción usaría WebAuthn/FIDO2
async function captureBiometric(type: 'face' | 'iris' | 'fingerprint'): Promise<string> {
  // Simular delay de captura
  await new Promise(resolve => setTimeout(resolve, 2000))

  // Retornar hash simulado (en producción sería hash real del biométrico)
  const hashes = {
    face: 'f1a9e8d7c5b3a2f8e7d6c5b4a3f2e1d0c9b8a7f6e5d4c3b2a1f0e9d8c7b6',
    iris: 'a2b3c4d5e6f7g8h9i0j1k2l3m4n5o6p7q8r9s0t1u2v3w4x5y6z7a8b9c0d1',
    fingerprint: 'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
  }

  return hashes[type]
}
