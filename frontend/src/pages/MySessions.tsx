/**
 * MySessions — Historial de sesiones del usuario autenticado
 * GDPR Art. 14 + TISAX L4 — NM2-2 (2026-05-29)
 * PaverOS dark theme
 */
import { useEffect, useState } from 'react'
import { Shield, Globe, CheckCircle2, XCircle, ArrowLeft, RefreshCw } from 'lucide-react'
import { useAuth } from '../contexts/AuthContext'
import { useNavigate } from 'react-router-dom'

interface SessionEntry {
  id: number
  email: string
  ip_address: string
  user_agent: string | null
  success: boolean
  failure_reason: string | null
  attempted_at: string | null
}

interface SessionsResponse {
  sessions: SessionEntry[]
  total: number
}

function formatDate(iso: string | null): string {
  if (!iso) return '—'
  try {
    const d = new Date(iso)
    return d.toLocaleString('es-ES', {
      year: 'numeric',
      month: '2-digit',
      day: '2-digit',
      hour: '2-digit',
      minute: '2-digit',
      second: '2-digit',
    })
  } catch {
    return iso
  }
}

function parseDevice(ua: string | null): string {
  if (!ua) return '—'
  if (/mobile/i.test(ua)) return 'Movil'
  if (/tablet/i.test(ua)) return 'Tablet'
  if (/windows/i.test(ua)) return 'Windows'
  if (/mac/i.test(ua)) return 'Mac'
  if (/linux/i.test(ua)) return 'Linux'
  return ua.slice(0, 40)
}

export default function MySessions() {
  const { user } = useAuth()
  const navigate = useNavigate()
  const [data, setData] = useState<SessionsResponse | null>(null)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)

  const fetchSessions = async () => {
    setLoading(true)
    setError(null)
    try {
      const res = await fetch('/api/v1/auth/my-sessions', {
        credentials: 'include',
      })
      if (!res.ok) {
        const body = await res.json().catch(() => ({}))
        throw new Error(body?.detail || `Error ${res.status}`)
      }
      const json: SessionsResponse = await res.json()
      setData(json)
    } catch (err: unknown) {
      setError(err instanceof Error ? err.message : 'Error desconocido')
    } finally {
      setLoading(false)
    }
  }

  useEffect(() => {
    fetchSessions()
  }, [])

  return (
    <div className="min-h-screen bg-gray-950 text-gray-100 p-6">
      {/* Cabecera */}
      <div className="max-w-5xl mx-auto">
        <div className="flex items-center gap-3 mb-6">
          <button
            onClick={() => navigate(-1)}
            className="p-2 rounded-lg bg-gray-800 hover:bg-gray-700 transition-colors"
            title="Volver"
          >
            <ArrowLeft className="w-5 h-5 text-gray-300" />
          </button>
          <Shield className="w-7 h-7 text-blue-400" />
          <div>
            <h1 className="text-xl font-bold text-white">Mis sesiones</h1>
            <p className="text-xs text-gray-400">
              Historial de accesos — GDPR Art. 14 · TISAX L4
            </p>
          </div>
          <div className="ml-auto flex items-center gap-2">
            <span className="text-xs text-gray-500">{user?.email}</span>
            <button
              onClick={fetchSessions}
              disabled={loading}
              className="p-2 rounded-lg bg-gray-800 hover:bg-gray-700 transition-colors disabled:opacity-50"
              title="Actualizar"
            >
              <RefreshCw className={`w-4 h-4 text-gray-300 ${loading ? 'animate-spin' : ''}`} />
            </button>
          </div>
        </div>

        {/* Error */}
        {error && (
          <div className="mb-4 px-4 py-3 bg-red-900/40 border border-red-700 rounded-lg text-red-300 text-sm">
            {error}
          </div>
        )}

        {/* Loading skeleton */}
        {loading && !data && (
          <div className="space-y-2">
            {[...Array(5)].map((_, i) => (
              <div key={i} className="h-12 bg-gray-800 rounded-lg animate-pulse" />
            ))}
          </div>
        )}

        {/* Tabla de sesiones */}
        {data && (
          <>
            <div className="mb-3 text-xs text-gray-500">
              Mostrando {data.total} acceso{data.total !== 1 ? 's' : ''} (max. 30)
            </div>
            <div className="overflow-x-auto rounded-xl border border-gray-800">
              <table className="w-full text-sm">
                <thead>
                  <tr className="bg-gray-900 text-gray-400 text-xs uppercase tracking-wider">
                    <th className="px-4 py-3 text-left">Fecha y hora</th>
                    <th className="px-4 py-3 text-left">
                      <span className="flex items-center gap-1">
                        <Globe className="w-3.5 h-3.5" />
                        IP
                      </span>
                    </th>
                    <th className="px-4 py-3 text-left">Dispositivo / Navegador</th>
                    <th className="px-4 py-3 text-center">Estado</th>
                    <th className="px-4 py-3 text-left">Detalle</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-gray-800">
                  {data.sessions.length === 0 && (
                    <tr>
                      <td colSpan={5} className="px-4 py-8 text-center text-gray-500">
                        No hay registros de acceso todavia
                      </td>
                    </tr>
                  )}
                  {data.sessions.map((s) => (
                    <tr
                      key={s.id}
                      className={`transition-colors hover:bg-gray-800/50 ${
                        s.success ? '' : 'bg-red-950/20'
                      }`}
                    >
                      <td className="px-4 py-3 text-gray-300 whitespace-nowrap font-mono text-xs">
                        {formatDate(s.attempted_at)}
                      </td>
                      <td className="px-4 py-3 text-gray-300 font-mono text-xs whitespace-nowrap">
                        {s.ip_address}
                      </td>
                      <td className="px-4 py-3 text-gray-400 text-xs">
                        {parseDevice(s.user_agent)}
                      </td>
                      <td className="px-4 py-3 text-center">
                        {s.success ? (
                          <span className="inline-flex items-center gap-1 text-emerald-400 text-xs font-medium">
                            <CheckCircle2 className="w-4 h-4" />
                            OK
                          </span>
                        ) : (
                          <span className="inline-flex items-center gap-1 text-red-400 text-xs font-medium">
                            <XCircle className="w-4 h-4" />
                            Fallo
                          </span>
                        )}
                      </td>
                      <td className="px-4 py-3 text-gray-500 text-xs">
                        {s.failure_reason || '—'}
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>

            {/* Nota GDPR */}
            <p className="mt-4 text-xs text-gray-600 text-center">
              Datos retenidos conforme a la politica de retenccion PaverOS · GDPR Art. 17 · TISAX L4.
              Si detectas un acceso no autorizado, contacta con el administrador del sistema.
            </p>
          </>
        )}
      </div>
    </div>
  )
}
