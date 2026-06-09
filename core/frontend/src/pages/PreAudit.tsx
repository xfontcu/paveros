/**
 * PreAudit — Pre-auditoria de la verdad (PaverOS by Fontcu, 2026-06-07).
 *
 * Compara, por norma, el cumplimiento DECLARADO (estructura/matriz curada) con la
 * EVIDENCIA REAL viva (registros operativos is_demo_data=0). Permite ejecutar el
 * motor (compliance.sp_run_preaudit) y abrir el INFORME imprimible (logo en cada
 * pagina) por norma o global.
 *
 * Backend: /api/v1/preaudit/{summary,detail,run,report} (L5+).
 */
import { useState, useEffect, useCallback } from 'react'
import {
  ShieldCheck, FileText, RefreshCw, Play, Loader2, AlertTriangle, CheckCircle2,
} from 'lucide-react'
import { api } from '../api/common/httpClient'

interface StandardRow {
  standard_code: string
  standard_name: string | null
  certificate_number: string | null
  next_certification_date: string | null
  declared_pct: number | null
  declared_clauses: number | null
  checks_total: number | null
  checks_pass: number | null
  checks_gap: number | null
  checks_error: number | null
  real_pct: number | null
  last_run_at: string | null
}

const API_BASE = '/preaudit'  // httpClient ya prefija /api/v1
const REPORT_URL = '/api/v1/preaudit/report'  // window.open: URL absoluta del navegador

function pct(v: number | null): string {
  return v == null ? 'n/d' : `${Number(v).toFixed(1)}%`
}

function Certifiable({ real }: { real: number | null }) {
  // Directriz Director 2026-06-08: lo vacio NO es error, es "pendiente / falta informacion".
  if (real == null || real === 0) {
    return (
      <span className="inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-xs font-semibold bg-amber-100 text-amber-700">
        <AlertTriangle size={12} /> Pendiente · falta evidencia
      </span>
    )
  }
  const ok = real >= 80
  return (
    <span className={`inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-xs font-semibold ${ok ? 'bg-green-100 text-green-700' : 'bg-amber-100 text-amber-700'}`}>
      {ok ? <CheckCircle2 size={12} /> : <AlertTriangle size={12} />}
      {ok ? 'Certificable' : 'En progreso'}
    </span>
  )
}

export default function PreAudit() {
  const [rows, setRows] = useState<StandardRow[]>([])
  const [loading, setLoading] = useState(true)
  const [running, setRunning] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [lastRun, setLastRun] = useState<string | null>(null)

  const load = useCallback(async () => {
    setLoading(true)
    setError(null)
    try {
      const r = await api.get<{ standards: StandardRow[]; generated_at: string }>(`${API_BASE}/summary`)
      setRows(r.data.standards || [])
      const lr = (r.data.standards || []).map(s => s.last_run_at).filter(Boolean).sort().pop()
      setLastRun(lr || null)
    } catch (e: unknown) {
      const status = (e as { response?: { status?: number } })?.response?.status
      setError(status === 403 ? 'Requiere nivel L5+ (Director/Admin).' : 'No se pudo cargar la pre-auditoria.')
    } finally {
      setLoading(false)
    }
  }, [])

  useEffect(() => { void load() }, [load])

  const run = useCallback(async () => {
    setRunning(true)
    setError(null)
    try {
      await api.post(`${API_BASE}/run`)
      await load()
    } catch {
      setError('No se pudo ejecutar el motor de pre-auditoria.')
    } finally {
      setRunning(false)
    }
  }, [load])

  const openReport = (std?: string) => {
    window.open(std ? `${REPORT_URL}?standard=${encodeURIComponent(std)}` : REPORT_URL, '_blank')
  }

  const withChecks = rows.filter(r => (r.checks_total || 0) > 0)
  const declared = rows.filter(r => (r.checks_total || 0) === 0)
  const avgDecl = withChecks.length ? withChecks.reduce((a, r) => a + (r.declared_pct || 0), 0) / withChecks.length : 0
  const avgReal = withChecks.length ? withChecks.reduce((a, r) => a + (r.real_pct || 0), 0) / withChecks.length : 0

  return (
    <div className="p-6 max-w-7xl mx-auto">
      {/* Cabecera con logo */}
      <div className="flex items-center gap-3 mb-1">
        <img src="/logo-paver.jpg" alt="PaverOS" className="w-10 h-10 rounded-lg object-contain bg-white p-0.5 border border-gray-200" />
        <div>
          <div className="flex items-baseline gap-2">
            <span className="text-lg font-bold text-paver-gold leading-none">PaverOS</span>
            <span className="text-[10px] text-gray-500">by Fontcu</span>
          </div>
          <h1 className="text-xl font-bold text-gray-800 flex items-center gap-2">
            <ShieldCheck className="text-paver-gold" size={20} /> Pre-Auditoria de Normas
          </h1>
        </div>
        <div className="ml-auto flex gap-2">
          <button onClick={() => void load()} disabled={loading}
            className="inline-flex items-center gap-1.5 px-3 py-2 text-sm rounded-lg border border-gray-300 hover:bg-gray-50 disabled:opacity-50">
            <RefreshCw size={15} className={loading ? 'animate-spin' : ''} /> Recargar
          </button>
          <button onClick={() => void run()} disabled={running}
            className="inline-flex items-center gap-1.5 px-3 py-2 text-sm rounded-lg bg-paver-gold text-white hover:opacity-90 disabled:opacity-50">
            {running ? <Loader2 size={15} className="animate-spin" /> : <Play size={15} />} Ejecutar motor
          </button>
          <button onClick={() => openReport()}
            className="inline-flex items-center gap-1.5 px-3 py-2 text-sm rounded-lg border border-paver-gold text-paver-gold hover:bg-amber-50">
            <FileText size={15} /> Informe (todas)
          </button>
        </div>
      </div>

      <p className="text-sm text-gray-500 mb-4">
        Compara el cumplimiento <b className="text-blue-600">declarado</b> (estructura/matriz) con la{' '}
        <b className="text-red-600">evidencia real viva</b> (registros operativos, no demo).
        {lastRun && <span className="ml-2 text-gray-400">Ultima ejecucion: {new Date(lastRun).toLocaleString('es-ES')}</span>}
      </p>

      {error && (
        <div className="mb-4 flex items-center gap-2 p-3 rounded-lg bg-red-50 text-red-700 text-sm">
          <AlertTriangle size={16} /> {error}
        </div>
      )}

      {/* Resumen */}
      {!loading && withChecks.length > 0 && (
        <div className="grid grid-cols-2 gap-4 mb-5">
          <div className="rounded-xl border border-blue-100 bg-blue-50 p-4">
            <div className="text-xs uppercase tracking-wide text-blue-500">Promedio declarado (estructura)</div>
            <div className="text-3xl font-bold text-blue-700">{avgDecl.toFixed(1)}%</div>
          </div>
          <div className="rounded-xl border border-amber-100 bg-amber-50 p-4">
            <div className="text-xs uppercase tracking-wide text-amber-600">Evidencia REAL completada · resto pendiente</div>
            <div className="text-3xl font-bold text-amber-700">{avgReal.toFixed(1)}%</div>
          </div>
        </div>
      )}

      {loading ? (
        <div className="flex items-center gap-2 text-gray-400 py-12 justify-center">
          <Loader2 className="animate-spin" size={18} /> Cargando...
        </div>
      ) : (
        <>
          {/* Normas con verificacion viva */}
          <h2 className="text-sm font-semibold text-gray-600 mb-2 mt-2">Normas con verificacion de evidencia</h2>
          <div className="overflow-x-auto rounded-xl border border-gray-200 mb-6">
            <table className="w-full text-sm">
              <thead className="bg-gray-50 text-gray-500 text-xs uppercase">
                <tr>
                  <th className="text-left px-3 py-2">Norma</th>
                  <th className="text-right px-3 py-2 text-blue-600">Declarado</th>
                  <th className="text-right px-3 py-2 text-red-600">REAL</th>
                  <th className="text-center px-3 py-2">Conformes</th>
                  <th className="text-center px-3 py-2">Estado</th>
                  <th className="text-right px-3 py-2">Informe</th>
                </tr>
              </thead>
              <tbody>
                {withChecks.map(r => (
                  <tr key={r.standard_code} className="border-t border-gray-100 hover:bg-gray-50">
                    <td className="px-3 py-2">
                      <div className="font-medium text-gray-800">{r.standard_code}</div>
                      <div className="text-xs text-gray-400">{r.standard_name}</div>
                    </td>
                    <td className="px-3 py-2 text-right font-semibold text-blue-700">{pct(r.declared_pct)}</td>
                    <td className="px-3 py-2 text-right font-semibold text-red-700">{pct(r.real_pct)}</td>
                    <td className="px-3 py-2 text-center text-gray-600">{r.checks_pass || 0} / {r.checks_total || 0}</td>
                    <td className="px-3 py-2 text-center"><Certifiable real={r.real_pct} /></td>
                    <td className="px-3 py-2 text-right">
                      <button onClick={() => openReport(r.standard_code)}
                        className="inline-flex items-center gap-1 text-paver-gold hover:underline text-xs">
                        <FileText size={13} /> Ver
                      </button>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>

          {/* Normas solo declaradas (sin checks vivos todavia) */}
          {declared.length > 0 && (
            <>
              <h2 className="text-sm font-semibold text-gray-600 mb-2">
                Normas declaradas sin verificacion viva todavia ({declared.length})
              </h2>
              <div className="flex flex-wrap gap-2">
                {declared.map(r => (
                  <span key={r.standard_code}
                    className="inline-flex items-center gap-1 px-2.5 py-1 rounded-full bg-gray-100 text-gray-500 text-xs">
                    {r.standard_code}
                    <span className="text-blue-500">{pct(r.declared_pct)}</span>
                  </span>
                ))}
              </div>
              <p className="text-xs text-gray-400 mt-2">
                Estructura declarada sin motor de evidencia automatico. Se iran incorporando checks vivos por norma.
              </p>
            </>
          )}
        </>
      )}
    </div>
  )
}
