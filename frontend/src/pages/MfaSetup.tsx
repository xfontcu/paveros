/**
 * MfaSetup — Configuracion de Autenticacion de Dos Factores (2FA)
 * PaverBD
 *
 * Permite al usuario activar/desactivar MFA (TOTP).
 * Endpoints: GET /api/v1/auth/mfa/status, POST /api/v1/auth/mfa/enroll/start, POST /api/v1/auth/mfa/enroll/confirm, POST /api/v1/auth/mfa/disable
 */
import { useState, useEffect, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import { Shield, ShieldCheck, ShieldOff, Smartphone, Mail, MessageSquare, CheckCircle2, XCircle, Clock, RefreshCw, AlertTriangle } from 'lucide-react'
import { useAuth } from '../contexts/AuthContext'
import { PageHeader } from '../components/ui/PageHeader'
import axios from 'axios'

// ---------------------------------------------------------------------------
// Types
// ---------------------------------------------------------------------------

type MfaMethod = 'totp' | 'email' | 'sms'

interface MfaStatus {
  enabled: boolean
  method: MfaMethod | null
  last_verified_at: string | null
  enrolled_at: string | null
}

interface ChallengeLog {
  id: string
  method: MfaMethod
  success: boolean
  ip_address: string | null
  created_at: string
  failure_reason: string | null
}

interface EnrollResponse {
  success: boolean
  qr_uri?: string
  secret?: string
  message?: string
}

// ---------------------------------------------------------------------------
// API MFA TOTP real (backend: /api/v1/auth/mfa/*). Sin datos simulados:
// cualquier fallo se propaga o se muestra al usuario.
// ---------------------------------------------------------------------------

const MFA_API = '/api/v1/auth/mfa'

function apiErrorMessage(err: unknown, fallback: string): string {
  const detail = (err as { response?: { data?: { detail?: unknown } } })?.response?.data?.detail
  return typeof detail === 'string' ? detail : fallback
}

async function fetchMfaStatus(): Promise<MfaStatus> {
  const res = await axios.get<MfaStatus>(`${MFA_API}/status`)
  return res.data
}

// Aún no existe endpoint de historial de desafíos: se devuelve vacío, nunca datos falsos.
async function fetchChallengeLogs(): Promise<ChallengeLog[]> {
  return []
}

async function enrollMfa(): Promise<EnrollResponse> {
  const res = await axios.post<{ secret: string; otpauth_uri: string }>(`${MFA_API}/enroll/start`, {})
  return { success: true, qr_uri: res.data.otpauth_uri, secret: res.data.secret }
}

async function verifyMfa(code: string): Promise<{ success: boolean; message?: string }> {
  try {
    await axios.post(`${MFA_API}/enroll/confirm`, { code })
    return { success: true }
  } catch (err) {
    return { success: false, message: apiErrorMessage(err, 'Código incorrecto') }
  }
}

async function disableMfa(code: string): Promise<{ success: boolean; message?: string }> {
  try {
    await axios.post(`${MFA_API}/disable`, { code })
    return { success: true }
  } catch (err) {
    return { success: false, message: apiErrorMessage(err, 'No se pudo desactivar MFA') }
  }
}

// ---------------------------------------------------------------------------
// Sub-components
// ---------------------------------------------------------------------------

function MethodBadge({ method }: { method: MfaMethod }) {
  const labels: Record<MfaMethod, string> = { totp: 'TOTP', email: 'Email', sms: 'SMS' }
  const colors: Record<MfaMethod, string> = {
    totp: 'bg-purple-100 text-purple-700',
    email: 'bg-blue-100 text-blue-700',
    sms: 'bg-green-100 text-green-700',
  }
  return (
    <span className={`inline-flex items-center px-2 py-0.5 rounded-full text-xs font-medium ${colors[method]}`}>
      {labels[method]}
    </span>
  )
}

function StatusBadge({ enabled }: { enabled: boolean }) {
  const { t } = useTranslation('mfaSetup')
  return enabled ? (
    <span className="inline-flex items-center gap-1.5 px-3 py-1 rounded-full text-sm font-medium bg-green-100 text-green-700">
      <ShieldCheck size={14} />
      {t('status.active')}
    </span>
  ) : (
    <span className="inline-flex items-center gap-1.5 px-3 py-1 rounded-full text-sm font-medium bg-gray-100 text-gray-600 dark:text-gray-300">
      <ShieldOff size={14} />
      {t('status.inactive')}
    </span>
  )
}

function QrPlaceholder({ qrUri, secret }: { qrUri: string; secret?: string }) {
  const { t } = useTranslation()
  // Genera un QR visual de placeholder (texto descriptivo sin libreria externa)
  return (
    <div className="flex flex-col items-center gap-3 p-4 border-2 border-dashed border-gray-300 rounded-xl bg-gray-50">
      <div className="w-40 h-40 bg-white border border-gray-200 rounded-lg flex items-center justify-center shadow-inner">
        <div className="text-center p-3">
          <Smartphone size={32} className="mx-auto mb-2 text-gray-500 dark:text-gray-400" />
          <p className="text-[10px] text-gray-600 dark:text-gray-300 leading-tight">{t('mfaSetup.scanWithApp')}</p>
          <p className="text-[9px] text-gray-500 dark:text-gray-400 mt-1 break-all">(QR se mostrara cuando el backend este activo)</p>
        </div>
      </div>
      {secret && (
        <div className="text-center">
          <p className="text-xs text-gray-600 dark:text-gray-300 mb-1">O introduce manualmente la clave:</p>
          <code className="text-xs bg-gray-100 border border-gray-200 px-3 py-1 rounded font-mono tracking-wider">
            {secret}
          </code>
        </div>
      )}
      <p className="text-[10px] text-gray-500 dark:text-gray-400 text-center max-w-xs break-all">
        URI: <span className="font-mono">{qrUri.slice(0, 60)}...</span>
      </p>
    </div>
  )
}

// ---------------------------------------------------------------------------
// Main Component
// ---------------------------------------------------------------------------

export default function MfaSetup() {
  const { t } = useTranslation('mfaSetup')
  const { user } = useAuth()

  // Estado general
  const [status, setStatus] = useState<MfaStatus | null>(null)
  const [logs, setLogs] = useState<ChallengeLog[]>([])
  const [loading, setLoading] = useState(true)
  const [logsLoading, setLogsLoading] = useState(true)
  const [loadError, setLoadError] = useState('')
  const [disableCode, setDisableCode] = useState('')
  const [disableError, setDisableError] = useState('')

  // Enrolamiento
  const [selectedMethod, setSelectedMethod] = useState<MfaMethod>('totp')
  const [enrollStep, setEnrollStep] = useState<'idle' | 'scan' | 'verify' | 'done'>('idle')
  const [enrollData, setEnrollData] = useState<EnrollResponse | null>(null)
  const [verifyCode, setVerifyCode] = useState('')
  const [enrollError, setEnrollError] = useState('')
  const [enrollLoading, setEnrollLoading] = useState(false)

  // Desactivacion
  const [disabling, setDisabling] = useState(false)

  const loadData = useCallback(async () => {
    setLoading(true)
    setLogsLoading(true)
    try {
      const [s, l] = await Promise.all([fetchMfaStatus(), fetchChallengeLogs()])
      setStatus(s)
      setLogs(l)
      setLoadError('')
    } catch (err) {
      setStatus(null)
      setLoadError(apiErrorMessage(err, 'No se pudo cargar el estado de MFA'))
    } finally {
      setLoading(false)
      setLogsLoading(false)
    }
  }, [])

  useEffect(() => {
    loadData()
  }, [loadData])

  const handleStartEnroll = async () => {
    setEnrollLoading(true)
    setEnrollError('')
    try {
      const data = await enrollMfa()
      setEnrollData(data)
      setEnrollStep('scan')
    } catch (err) {
      setEnrollError(apiErrorMessage(err, 'No se pudo iniciar el enrolamiento'))
    } finally {
      setEnrollLoading(false)
    }
  }

  const handleVerify = async () => {
    if (verifyCode.trim().length !== 6) {
      setEnrollError('Introduce un codigo de 6 digitos')
      return
    }
    setEnrollLoading(true)
    setEnrollError('')
    const result = await verifyMfa(verifyCode)
    if (result.success) {
      setEnrollStep('done')
      await loadData()
    } else {
      setEnrollError(result.message || 'Codigo incorrecto')
    }
    setEnrollLoading(false)
  }

  const handleDisable = async () => {
    if (disableCode.length !== 6) {
      setDisableError('Introduce el código de 6 dígitos de tu app')
      return
    }
    if (!window.confirm('¿Seguro que quieres desactivar el 2FA? Tu cuenta quedara menos protegida.')) return
    setDisabling(true)
    setDisableError('')
    const result = await disableMfa(disableCode)
    setDisabling(false)
    if (!result.success) {
      setDisableError(result.message || 'No se pudo desactivar MFA')
      return
    }
    setDisableCode('')
    setEnrollStep('idle')
    setEnrollData(null)
    setVerifyCode('')
    await loadData()
  }

  const handleReset = () => {
    setEnrollStep('idle')
    setEnrollData(null)
    setVerifyCode('')
    setEnrollError('')
  }

  const formatDate = (iso: string | null) => {
    if (!iso) return '—'
    return new Date(iso).toLocaleString('es-ES', { dateStyle: 'short', timeStyle: 'short' })
  }

  // Solo TOTP: email y SMS no están implementados en el backend.
  const methodOptions: { value: MfaMethod; label: string; icon: React.ReactNode; desc: string }[] = [
    { value: 'totp', label: t('methods.totp.label'), icon: <Smartphone size={18} />, desc: t('methods.totp.desc') },
  ]

  return (
    <div className="max-w-4xl mx-auto space-y-6 pb-10">
      {/* Header */}
      <PageHeader
        title={t('header.title')}
        subtitle={t('header.subtitle')}
      />

      {/* KPI Row */}
      {loading ? (
        <div className="grid grid-cols-3 gap-4">
          {[1, 2, 3].map(i => (
            <div key={i} className="bg-white border border-gray-200 rounded-xl p-4 animate-pulse">
              <div className="h-4 bg-gray-200 rounded w-1/2 mb-2" />
              <div className="h-6 bg-gray-100 rounded w-3/4" />
            </div>
          ))}
        </div>
      ) : (
        <div className="grid grid-cols-1 sm:grid-cols-3 gap-4">
          <div className="bg-white border border-gray-200 rounded-xl p-4">
            <p className="text-xs text-gray-600 dark:text-gray-300 uppercase tracking-wide mb-1">{t('kpi.status')}</p>
            <StatusBadge enabled={status?.enabled ?? false} />
          </div>
          <div className="bg-white border border-gray-200 rounded-xl p-4">
            <p className="text-xs text-gray-600 dark:text-gray-300 uppercase tracking-wide mb-1">{t('kpi.method')}</p>
            {status?.method ? (
              <MethodBadge method={status.method} />
            ) : (
              <span className="text-sm text-gray-500 dark:text-gray-400">{t('kpi.notConfigured')}</span>
            )}
          </div>
          <div className="bg-white border border-gray-200 rounded-xl p-4">
            <p className="text-xs text-gray-600 dark:text-gray-300 uppercase tracking-wide mb-1">{t('kpi.lastVerification')}</p>
            <p className="text-sm font-medium text-gray-700 flex items-center gap-1">
              <Clock size={14} className="text-gray-500 dark:text-gray-400" />
              {formatDate(status?.last_verified_at ?? null)}
            </p>
          </div>
        </div>
      )}

      {/* Enrolamiento / Desactivacion */}
      <div className="bg-white border border-gray-200 rounded-xl p-6 space-y-5">
        <h2 className="text-base font-semibold text-gray-800">
          {status?.enabled ? t('setup.manage') : t('setup.activate')}
        </h2>

        {loadError && (
          <div role="alert" className="mb-4 text-sm text-red-700 bg-red-50 border border-red-200 px-4 py-3 rounded-lg">
            {loadError}
          </div>
        )}

        {status?.enabled && enrollStep === 'idle' ? (
          <div className="flex flex-col sm:flex-row items-start sm:items-center gap-4">
            <div className="flex items-center gap-2 text-green-700 bg-green-50 border border-green-200 px-4 py-3 rounded-lg">
              <ShieldCheck size={18} />
              <span className="text-sm font-medium">{t('setup.enabled', { method: status.method?.toUpperCase() })}</span>
            </div>
            <div className="flex flex-col gap-1">
              <input
                inputMode="numeric"
                maxLength={6}
                value={disableCode}
                onChange={e => setDisableCode(e.target.value.replace(/\D/g, ''))}
                placeholder="Código actual (6 dígitos)"
                aria-label="Código TOTP para desactivar"
                className="w-48 px-3 py-2 border border-gray-300 rounded-lg text-sm tracking-widest"
              />
              <button
                onClick={handleDisable}
                disabled={disabling}
                className="inline-flex items-center gap-2 px-4 py-2 bg-red-50 text-red-700 border border-red-200 rounded-lg text-sm font-medium hover:bg-red-100 transition-colors disabled:opacity-50"
              >
                <ShieldOff size={16} />
                {disabling ? t('setup.disabling') : t('setup.disable')}
              </button>
              {disableError && <p className="text-xs text-red-600">{disableError}</p>}
            </div>
          </div>
        ) : null}

        {!status?.enabled || enrollStep !== 'idle' ? (
          <>
            {/* Paso 1: Seleccion de metodo */}
            {enrollStep === 'idle' && (
              <div className="space-y-4">
                <p className="text-sm text-gray-600">{t('steps.selectMethod')}</p>
                <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
                  {methodOptions.map(opt => (
                    <button
                      key={opt.value}
                      onClick={() => setSelectedMethod(opt.value)}
                      className={`flex items-start gap-3 p-3 border-2 rounded-xl text-left transition-all ${
                        selectedMethod === opt.value
                          ? 'border-blue-500 bg-blue-50'
                          : 'border-gray-200 hover:border-gray-300'
                      }`}
                    >
                      <span className={`mt-0.5 ${selectedMethod === opt.value ? 'text-blue-600' : 'text-gray-500 dark:text-gray-400'}`}>
                        {opt.icon}
                      </span>
                      <div>
                        <p className={`text-sm font-medium ${selectedMethod === opt.value ? 'text-blue-700' : 'text-gray-700'}`}>
                          {opt.label}
                        </p>
                        <p className="text-xs text-gray-600 dark:text-gray-300 mt-0.5">{opt.desc}</p>
                      </div>
                    </button>
                  ))}
                </div>

                {selectedMethod === 'email' && (
                  <div className="flex items-start gap-2 p-3 bg-blue-50 border border-blue-200 rounded-lg">
                    <Mail size={16} className="text-blue-500 mt-0.5 flex-shrink-0" />
                    <p className="text-sm text-blue-700">
                      {t('steps.emailWarning', { email: user?.email ?? t('common.yourEmail') })}
                    </p>
                  </div>
                )}
                {selectedMethod === 'sms' && (
                  <div className="flex items-start gap-2 p-3 bg-green-50 border border-green-200 rounded-lg">
                    <MessageSquare size={16} className="text-green-500 mt-0.5 flex-shrink-0" />
                    <p className="text-sm text-green-700">
                      {t('steps.smsWarning')}
                    </p>
                  </div>
                )}

                <button
                  onClick={handleStartEnroll}
                  disabled={enrollLoading}
                  className="inline-flex items-center gap-2 px-5 py-2.5 bg-blue-600 text-white rounded-lg text-sm font-medium hover:bg-blue-700 transition-colors disabled:opacity-50"
                >
                  <Shield size={16} />
                  {enrollLoading ? t('steps.initiating') : t('steps.startSetup')}
                </button>
              </div>
            )}

            {/* Paso 2 (TOTP): Escanear QR */}
            {enrollStep === 'scan' && enrollData && (
              <div className="space-y-4">
                <div className="flex items-start gap-2 p-3 bg-yellow-50 border border-yellow-200 rounded-lg">
                  <AlertTriangle size={16} className="text-yellow-600 mt-0.5 flex-shrink-0" />
                  <p className="text-sm text-yellow-700">
                    {t('steps.scanQrWarning')}
                  </p>
                </div>
                {enrollData.qr_uri && (
                  <QrPlaceholder qrUri={enrollData.qr_uri} secret={enrollData.secret} />
                )}
                <button
                  onClick={() => setEnrollStep('verify')}
                  className="inline-flex items-center gap-2 px-5 py-2.5 bg-blue-600 text-white rounded-lg text-sm font-medium hover:bg-blue-700 transition-colors"
                >
                  {t('steps.scannedQr')}
                </button>
              </div>
            )}

            {/* Paso 2/3: Verificar codigo */}
            {enrollStep === 'verify' && (
              <div className="space-y-4">
                <p className="text-sm text-gray-600">
                  {selectedMethod === 'totp'
                    ? t('steps.enterCodeTotp')
                    : selectedMethod === 'email'
                    ? t('steps.enterCodeEmail')
                    : t('steps.enterCodeSms')}
                </p>
                <div className="flex gap-3 items-start">
                  <input
                    type="text"
                    inputMode="numeric"
                    maxLength={6}
                    value={verifyCode}
                    onChange={e => setVerifyCode(e.target.value.replace(/\D/g, ''))}
                    placeholder="000000"
                    className="w-36 px-4 py-2.5 border-2 border-gray-300 rounded-lg text-center text-xl font-mono tracking-[0.3em] focus:outline-none focus:border-blue-500"
                  />
                  <button
                    onClick={handleVerify}
                    disabled={enrollLoading || verifyCode.length !== 6}
                    className="px-5 py-2.5 bg-green-600 text-white rounded-lg text-sm font-medium hover:bg-green-700 transition-colors disabled:opacity-50"
                  >
                    {enrollLoading ? t('steps.verifying') : t('steps.verifyActivate')}
                  </button>
                </div>
                {enrollError && (
                  <div className="flex items-center gap-2 text-red-600 text-sm">
                    <XCircle size={16} />
                    {enrollError}
                  </div>
                )}
                <p className="text-xs text-gray-500 dark:text-gray-400">
                  {t('steps.testCodeHint')}
                </p>
                <button onClick={handleReset} className="text-sm text-gray-500 dark:text-gray-400 hover:text-gray-600 underline">
                  {t('steps.cancel')}
                </button>
              </div>
            )}

            {/* Exito */}
            {enrollStep === 'done' && (
              <div className="flex items-center gap-3 p-4 bg-green-50 border border-green-200 rounded-xl">
                <CheckCircle2 size={24} className="text-green-600 flex-shrink-0" />
                <div>
                  <p className="text-sm font-semibold text-green-700">{t('steps.success')}</p>
                  <p className="text-xs text-green-600">{t('steps.successMessage')}</p>
                </div>
              </div>
            )}
          </>
        ) : null}
      </div>

      {/* Historial de intentos */}
      <div className="bg-white border border-gray-200 rounded-xl p-6">
        <div className="flex items-center justify-between mb-4">
          <h2 className="text-base font-semibold text-gray-800">{t('history.title')}</h2>
          <button
            onClick={loadData}
            className="p-1.5 text-gray-500 dark:text-gray-400 hover:text-gray-600 hover:bg-gray-100 rounded-lg transition-colors"
            title={t('mfaSetup.refreshTitle')}
          >
            <RefreshCw size={15} />
          </button>
        </div>

        {logsLoading ? (
          <div className="space-y-2">
            {[1, 2, 3].map(i => (
              <div key={i} className="h-10 bg-gray-100 animate-pulse rounded-lg" />
            ))}
          </div>
        ) : logs.length === 0 ? (
          <p className="text-sm text-gray-500 dark:text-gray-400 text-center py-6">{t('history.empty')}</p>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="border-b border-gray-100">
                  <th className="text-left py-2 pr-4 text-xs text-gray-600 dark:text-gray-300 font-medium">{t('history.date')}</th>
                  <th className="text-left py-2 pr-4 text-xs text-gray-600 dark:text-gray-300 font-medium">{t('history.method')}</th>
                  <th className="text-left py-2 pr-4 text-xs text-gray-600 dark:text-gray-300 font-medium">{t('history.result')}</th>
                  <th className="text-left py-2 pr-4 text-xs text-gray-600 dark:text-gray-300 font-medium">{t('history.ip')}</th>
                  <th className="text-left py-2 text-xs text-gray-600 dark:text-gray-300 font-medium">{t('history.detail')}</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-gray-50">
                {logs.map(log => (
                  <tr key={log.id} className="hover:bg-gray-50 transition-colors">
                    <td className="py-2.5 pr-4 text-gray-600 whitespace-nowrap">
                      {formatDate(log.created_at)}
                    </td>
                    <td className="py-2.5 pr-4">
                      <MethodBadge method={log.method} />
                    </td>
                    <td className="py-2.5 pr-4">
                      {log.success ? (
                        <span className="inline-flex items-center gap-1 text-green-600">
                          <CheckCircle2 size={13} />
                          <span className="text-xs">OK</span>
                        </span>
                      ) : (
                        <span className="inline-flex items-center gap-1 text-red-500">
                          <XCircle size={13} />
                          <span className="text-xs">{t('history.failed')}</span>
                        </span>
                      )}
                    </td>
                    <td className="py-2.5 pr-4 text-gray-600 dark:text-gray-300 font-mono text-xs">
                      {log.ip_address ?? '—'}
                    </td>
                    <td className="py-2.5 text-gray-500 dark:text-gray-400 text-xs">
                      {log.failure_reason ?? '—'}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </div>

      {/* Info adicional */}
      <div className="bg-blue-50 border border-blue-200 rounded-xl p-4 flex items-start gap-3">
        <Shield size={18} className="text-blue-500 mt-0.5 flex-shrink-0" />
        <div className="text-sm text-blue-700">
          <p className="font-medium mb-1">{t('info.title')}</p>
          <ul className="list-disc list-inside space-y-0.5 text-xs text-blue-600">
            <li>{t('info.totpExpiry')}</li>
            <li>{t('info.emailSmsExpiry')}</li>
            <li>{t('info.failedAttempts')}</li>
            <li>{t('info.changeMethod')}</li>
          </ul>
        </div>
      </div>
    </div>
  )
}
