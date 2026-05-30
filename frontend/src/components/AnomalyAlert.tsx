/**
 * AnomalyAlert - Componente de alerta cuando se detecta comportamiento anomalía
 *
 * Muestra:
 * - ⚠️ Comportamiento inusual detectado (anomaly_score 70-84)
 * - 🔒 Sesión bloqueada por seguridad (anomaly_score >= 85)
 *
 * Acciones:
 * - Solicitar re-registro biométrico
 * - Bloquear sesión si es crítico
 */

import { useState, useEffect } from 'react'
import { useNavigate } from 'react-router-dom'
import api from '../services/api'
import { logger } from '../utils/logger'

interface AnomalyAlertProps {
  anomalyScore: number
  recommendation: 'continue' | 'verify' | 'block'
  visible?: boolean
}

export function AnomalyAlert({
  anomalyScore,
  recommendation,
  visible = true,
}: AnomalyAlertProps) {
  const [isOpen, setIsOpen] = useState(visible)
  const [isVerifying, setIsVerifying] = useState(false)
  const navigate = useNavigate()

  useEffect(() => {
    setIsOpen(visible)
  }, [visible])

  if (!isOpen || recommendation === 'continue') {
    return null
  }

  const isCritical = recommendation === 'block'

  const handleVerifyIdentity = async () => {
    setIsVerifying(true)
    try {
      // Navegar a página de verificación biométrica
      navigate('/biometric-verify')
      setIsOpen(false)
    } finally {
      setIsVerifying(false)
    }
  }

  const handleLogout = async () => {
    try {
      await api.post('/auth/logout')
      localStorage.clear()
      navigate('/login')
    } catch (error) {
      logger.error('Error en logout:', error)
      navigate('/login')
    }
  }

  return (
    <div
      className={`fixed top-4 right-4 z-50 rounded-lg shadow-lg p-6 max-w-md ${
        isCritical
          ? 'bg-red-50 border-l-4 border-paver-red'
          : 'bg-yellow-50 border-l-4 border-paver-orange'
      }`}
    >
      {/* Header */}
      <div className="flex items-start gap-3">
        <div className={`text-2xl ${isCritical ? 'text-paver-red' : 'text-paver-orange'}`}>
          {isCritical ? '🔒' : '⚠️'}
        </div>

        <div className="flex-1">
          <h3
            className={`font-bold text-lg ${
              isCritical ? 'text-paver-red' : 'text-paver-orange'
            }`}
          >
            {isCritical
              ? 'Sesión bloqueada por seguridad'
              : 'Comportamiento inusual detectado'}
          </h3>

          {/* Score */}
          <div className="mt-1 text-sm text-gray-600">
            Score de riesgo: <span className="font-mono font-bold">{anomalyScore}/100</span>
          </div>
        </div>

        {/* Close button (solo si es warning) */}
        {!isCritical && (
          <button
            onClick={() => setIsOpen(false)}
            className="text-gray-500 dark:text-gray-400 hover:text-gray-600"
          >
            ×
          </button>
        )}
      </div>

      {/* Message */}
      <div className="mt-4 text-sm text-gray-700 space-y-2">
        {isCritical ? (
          <>
            <p>Se ha detectado acceso desde un dispositivo o con patrones desconocidos.</p>
            <p className="font-semibold">
              Tu sesión ha sido bloqueada por razones de seguridad.
            </p>
            <p className="text-xs text-gray-600 mt-2">
              Para proteger tu cuenta, necesitamos que confirmes tu identidad.
            </p>
          </>
        ) : (
          <>
            <p>Hemos detectado un comportamiento ligeramente inusual en tu sesión.</p>
            <p className="text-xs text-gray-600">
              Esto puede ser normal si estás en un dispositivo diferente o usando el navegador
              de forma inusual.
            </p>
          </>
        )}
      </div>

      {/* Details */}
      <details className="mt-3 text-xs">
        <summary className="cursor-pointer text-gray-600 hover:text-gray-800">
          Ver detalles técnicos
        </summary>
        <div className="mt-2 bg-white rounded p-2 text-gray-700 font-mono space-y-1">
          <div>• Anomaly Score: {anomalyScore}</div>
          <div>• Recommendation: {recommendation}</div>
          <div>• Timestamp: {new Date().toISOString()}</div>
        </div>
      </details>

      {/* Actions */}
      <div className="mt-4 flex gap-3">
        {isCritical ? (
          <button
            onClick={handleLogout}
            className="flex-1 bg-paver-red text-white py-2 rounded font-semibold hover:bg-red-600 transition"
          >
            Cerrar sesión
          </button>
        ) : (
          <>
            <button
              onClick={() => setIsOpen(false)}
              className="flex-1 bg-gray-200 text-gray-800 py-2 rounded font-semibold hover:bg-gray-300 transition"
            >
              Continuar
            </button>
            <button
              onClick={handleVerifyIdentity}
              disabled={isVerifying}
              className="flex-1 bg-paver-orange text-white py-2 rounded font-semibold hover:bg-orange-600 transition disabled:opacity-50"
            >
              {isVerifying ? '⏳ Verificando...' : '✓ Verificar identidad'}
            </button>
          </>
        )}
      </div>

      {/* Info Footer */}
      <div className="mt-3 text-xs text-gray-600 border-t border-gray-200 pt-2">
        {isCritical ? (
          <>
            <p className="font-semibold mb-1">¿Por qué se bloqueó?</p>
            <ul className="list-disc list-inside space-y-1">
              <li>Acceso desde un dispositivo no registrado</li>
              <li>Patrones de comportamiento muy diferentes al habitual</li>
              <li>Múltiples intentos de acceso fallidos</li>
            </ul>
          </>
        ) : (
          <>
            <p className="font-semibold mb-1">Posibles razones:</p>
            <ul className="list-disc list-inside space-y-1">
              <li>Usando la aplicación desde un dispositivo diferente</li>
              <li>Cambios temporales en tu ritmo de tecleo o movimiento del ratón</li>
              <li>Red o conexión inusual</li>
            </ul>
          </>
        )}
      </div>
    </div>
  )
}

// Hook para usar el componente
export function useAnomalyAlert() {
  const [anomalyAlert, setAnomalyAlert] = useState<{
    visible: boolean
    score: number
    recommendation: 'continue' | 'verify' | 'block'
  }>({
    visible: false,
    score: 0,
    recommendation: 'continue',
  })

  const checkAnomalyStatus = async () => {
    try {
      const response = await api.get('/security/behavioral-status')
      const { anomaly_score, recommendation } = response.data

      if (recommendation !== 'continue') {
        setAnomalyAlert({
          visible: true,
          score: anomaly_score,
          recommendation,
        })
      }
    } catch (error) {
      logger.warn('Error verificando estado de anomalía:', error)
    }
  }

  return {
    anomalyAlert,
    checkAnomalyStatus,
    setAnomalyAlert,
  }
}
