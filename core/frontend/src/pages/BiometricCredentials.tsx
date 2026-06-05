/**
 * BiometricCredentials — GDPR Art. 7.3 derecho de revocación
 *
 * Lista credenciales WebAuthn/FIDO2 del usuario autenticado + permite revocar.
 * Cumple compromiso del consentimiento BiometricEnrollment 2026-05-30:
 *   "puedes revocar este consentimiento en cualquier momento desde
 *    MyAccount → Sesiones biométricas → Revocar credencial"
 *
 * Endpoints backend (ya existentes):
 *   GET  /webauthn/credentials/{staff_id}            → lista activas
 *   POST /webauthn/credentials/revoke/{credential_id} → revoca
 *   POST /gdpr/consent/revoke/{consent_id}            → revoca consent GDPR
 */
import { useState, useEffect } from 'react'
import { useNavigate } from 'react-router-dom'
import { Fingerprint, Trash2, Shield, AlertCircle, CheckCircle, Loader2 } from 'lucide-react'
import api from '../services/api'
import { useAuth } from '../contexts/AuthContext'
import { PageHeader } from '../components/ui/PageHeader'

interface Credential {
  credential_id: string
  device_name: string | null
  device_type: string | null
  created_at: string
  last_used_at: string | null
  sign_count: number
  is_active: boolean
}

export default function BiometricCredentials() {
  const navigate = useNavigate()
  const { user } = useAuth()
  const staffId = user?.staff_id

  const [credentials, setCredentials] = useState<Credential[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [revoking, setRevoking] = useState<string | null>(null)
  const [confirmingId, setConfirmingId] = useState<string | null>(null)
  const [successMsg, setSuccessMsg] = useState<string | null>(null)

  const fetchCredentials = async () => {
    if (!staffId) return
    setLoading(true)
    setError(null)
    try {
      const resp = await api.get(`/webauthn/credentials/${staffId}`)
      const items = (resp.data?.credentials ?? resp.data?.items ?? resp.data ?? []) as Credential[]
      setCredentials(items.filter(c => c.is_active !== false))
    } catch (e: any) {
      setError(e?.response?.data?.detail || 'Error cargando credenciales')
    } finally {
      setLoading(false)
    }
  }

  useEffect(() => { fetchCredentials() }, [staffId])

  const revokeCredential = async (credId: string) => {
    setRevoking(credId)
    setError(null)
    setSuccessMsg(null)
    try {
      await api.post(`/webauthn/credentials/revoke/${credId}`)
      setSuccessMsg('Credencial revocada correctamente. GDPR Art. 7.3 cumplido.')
      setConfirmingId(null)
      await fetchCredentials()
      // Limpia mensaje tras 4s
      setTimeout(() => setSuccessMsg(null), 4000)
    } catch (e: any) {
      setError(e?.response?.data?.detail || 'Error al revocar')
    } finally {
      setRevoking(null)
    }
  }

  return (
    <div className="container mx-auto p-6 max-w-3xl space-y-4">
      <PageHeader
        backTo="/dashboard"
        title="Credenciales biométricas"
        subtitle="Gestión FIDO2 + derecho revocación GDPR Art. 7.3"
        actions={
          <button
            onClick={() => navigate('/biometric-enrollment')}
            className="inline-flex items-center gap-2 px-3 py-2 bg-paver-gold text-paver-dark rounded-md text-sm font-semibold hover:bg-paver-gold/90"
          >
            <Fingerprint className="w-4 h-4" /> Registrar nueva
          </button>
        }
      />

      {/* Info GDPR */}
      <div className="bg-paver-blue/5 dark:bg-paver-blue/10 border border-paver-blue/30 rounded-lg p-4">
        <div className="flex items-start gap-2">
          <Shield size={18} className="text-paver-blue flex-shrink-0 mt-0.5" />
          <div className="text-sm">
            <div className="font-semibold text-gray-800 dark:text-gray-100 mb-1">
              Tus derechos GDPR
            </div>
            <p className="text-gray-600 dark:text-gray-300 text-xs">
              Puedes revocar tu consentimiento al tratamiento biométrico (GDPR Art. 7.3 + LOPDGDD 3/2018)
              en cualquier momento, sin perjuicio para tu relación laboral. La revocación:
            </p>
            <ul className="list-disc ml-5 mt-1 text-xs text-gray-600 dark:text-gray-300 space-y-0.5">
              <li>Marca la credencial inactiva en BD</li>
              <li>Tu dispositivo deja de poder autenticar PaverOS via WebAuthn</li>
              <li>Mantiene el log auditable (audit_ledger) por compliance</li>
              <li>Para borrado total escribe a dpo@paver.es (GDPR Art. 17 derecho olvido)</li>
            </ul>
          </div>
        </div>
      </div>

      {/* Feedback */}
      {error && (
        <div className="bg-red-50 dark:bg-red-900/20 border-l-4 border-red-500 p-3 text-sm text-red-700 dark:text-red-300 flex items-start gap-2">
          <AlertCircle size={16} className="flex-shrink-0 mt-0.5" /> {error}
        </div>
      )}
      {successMsg && (
        <div className="bg-emerald-50 dark:bg-emerald-900/20 border-l-4 border-emerald-500 p-3 text-sm text-emerald-700 dark:text-emerald-300 flex items-start gap-2">
          <CheckCircle size={16} className="flex-shrink-0 mt-0.5" /> {successMsg}
        </div>
      )}

      {/* Lista credenciales */}
      {loading ? (
        <div className="text-center py-12 text-gray-500 dark:text-gray-400">
          <Loader2 className="w-6 h-6 animate-spin mx-auto mb-2" />
          Cargando credenciales…
        </div>
      ) : credentials.length === 0 ? (
        <div className="text-center py-12 bg-white dark:bg-gray-800/50 rounded-lg border border-gray-200 dark:border-gray-700">
          <Fingerprint className="w-12 h-12 mx-auto mb-3 text-gray-400 opacity-50" />
          <p className="text-gray-600 dark:text-gray-300 text-sm mb-3">
            No tienes credenciales biométricas activas.
          </p>
          <button
            onClick={() => navigate('/biometric-enrollment')}
            className="inline-flex items-center gap-2 px-4 py-2 bg-paver-gold text-paver-dark rounded-md text-sm font-semibold"
          >
            <Fingerprint className="w-4 h-4" /> Registrar primera credencial
          </button>
        </div>
      ) : (
        <div className="space-y-2">
          {credentials.map(cred => (
            <div key={cred.credential_id}
              className="flex items-center justify-between p-4 bg-white dark:bg-gray-800/50 rounded-lg border border-gray-200 dark:border-gray-700"
            >
              <div className="flex items-center gap-3 flex-1 min-w-0">
                <Fingerprint className="w-5 h-5 text-paver-blue flex-shrink-0" />
                <div className="min-w-0 flex-1">
                  <div className="font-medium text-gray-800 dark:text-gray-100 truncate">
                    {cred.device_name || cred.device_type || 'Dispositivo sin nombre'}
                  </div>
                  <div className="text-xs text-gray-500 dark:text-gray-400 mt-0.5 space-y-0.5">
                    <div>
                      Registrado: {new Date(cred.created_at).toLocaleDateString('es-ES', {
                        day: '2-digit', month: 'short', year: 'numeric'
                      })}
                    </div>
                    <div>
                      Último uso: {cred.last_used_at
                        ? new Date(cred.last_used_at).toLocaleDateString('es-ES', {
                            day: '2-digit', month: 'short', year: 'numeric'
                          })
                        : 'Nunca'}
                      <span className="ml-3">· Verificaciones: {cred.sign_count}</span>
                    </div>
                    <div className="font-mono text-[10px] text-gray-400 dark:text-gray-500 break-all">
                      ID: {cred.credential_id.substring(0, 32)}…
                    </div>
                  </div>
                </div>
              </div>

              <div className="flex-shrink-0 ml-3">
                {confirmingId === cred.credential_id ? (
                  <div className="flex items-center gap-2">
                    <button
                      onClick={() => setConfirmingId(null)}
                      className="px-3 py-1.5 text-xs text-gray-600 dark:text-gray-300 hover:bg-gray-100 dark:hover:bg-gray-700 rounded"
                    >
                      Cancelar
                    </button>
                    <button
                      onClick={() => revokeCredential(cred.credential_id)}
                      disabled={revoking === cred.credential_id}
                      className="inline-flex items-center gap-1 px-3 py-1.5 text-xs bg-red-600 text-white rounded hover:bg-red-700 disabled:opacity-50"
                    >
                      {revoking === cred.credential_id ? (
                        <Loader2 className="w-3 h-3 animate-spin" />
                      ) : (
                        <Trash2 className="w-3 h-3" />
                      )}
                      Confirmar revocación
                    </button>
                  </div>
                ) : (
                  <button
                    onClick={() => setConfirmingId(cred.credential_id)}
                    className="inline-flex items-center gap-1 px-3 py-1.5 text-xs text-red-600 dark:text-red-400 border border-red-300 dark:border-red-700 rounded hover:bg-red-50 dark:hover:bg-red-900/20"
                  >
                    <Trash2 className="w-3 h-3" /> Revocar
                  </button>
                )}
              </div>
            </div>
          ))}
        </div>
      )}

      <div className="text-xs text-gray-500 dark:text-gray-400 text-center pt-2">
        Para borrado total + derecho al olvido GDPR Art. 17: <a href="mailto:dpo@paver.es" className="text-paver-blue hover:underline">dpo@paver.es</a>
      </div>
    </div>
  )
}
