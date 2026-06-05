/**
 * ThreeButtonKiosk — Filosofía 3 Botones para el taller.
 *
 * El operario solo necesita 3 acciónes:
 *   START (verde)   — Iniciar sesión de produccion
 *   END (rojo)      — Finalizar sesión, registrar piezas
 *   INCIDENT (ámbar) — Reportar incidencia
 *
 * Diseño industrial: fondo oscuro, botones >120px, legible a 2m con guantes.
 * Auto-rellena operario, máquina, troquel y turno desde AuthContext.
 */
import { useState, useEffect, useCallback, useRef } from 'react'
import { useTranslation } from 'react-i18next'
import { normalizeApiList } from '../utils/normalizeApiList'
import { Play, Square, AlertTriangle, Clock, Settings, User, Wrench } from 'lucide-react'
import { lifecycleAPI } from '../services/api'
import { useAuth } from '../contexts/AuthContext'
import { useQualityFlags, useAcknowledgeFlag } from '../hooks/useApi'
import CriticalAlarmBanner from '../components/CriticalAlarmBanner'

// ---------------------------------------------------------------------------
// Types
// ---------------------------------------------------------------------------
type KioskState = 'IDLE' | 'RUNNING' | 'INCIDENT'

type IncidentCategory = 'material' | 'machine' | 'tooling' | 'quality' | 'safety' | 'other'
type Severity = 'low' | 'medium' | 'high' | 'critical'

interface ActiveSession {
  session_id: string
  started_at: string
  machine_id: number | null
  die_id: number | null
  manufacturing_order_id: number | null
  operator_name?: string
  machine_name?: string
  die_code?: string
  shift_name?: string
  strokes?: number
  parts_count?: number
}

interface IncidentForm {
  incident_category: IncidentCategory
  severity: Severity
  description: string
  machine_stopped: boolean
}

const getIncidentCategories = (t: ReturnType<typeof useTranslation>['t']): { value: IncidentCategory; label: string }[] => [
  { value: 'material', label: t('threeButtonKiosk.categoryMaterial') },
  { value: 'machine', label: t('threeButtonKiosk.categoryMachine') },
  { value: 'tooling', label: t('threeButtonKiosk.categoryTooling') },
  { value: 'quality', label: t('threeButtonKiosk.categoryQuality') },
  { value: 'safety', label: t('threeButtonKiosk.categorySafety') },
  { value: 'other', label: t('threeButtonKiosk.categoryOther') },
]

const getSeverities = (t: ReturnType<typeof useTranslation>['t']): { value: Severity; label: string; color: string }[] => [
  { value: 'low', label: t('threeButtonKiosk.severityLow'), color: 'bg-blue-600 hover:bg-blue-500 border-blue-400' },
  { value: 'medium', label: t('threeButtonKiosk.severityMedium'), color: 'bg-yellow-600 hover:bg-yellow-500 border-yellow-400' },
  { value: 'high', label: t('threeButtonKiosk.severityHigh'), color: 'bg-orange-600 hover:bg-orange-500 border-orange-400' },
  { value: 'critical', label: t('threeButtonKiosk.severityCritical'), color: 'bg-red-700 hover:bg-red-600 border-red-500' },
]

const EMPTY_INCIDENT: IncidentForm = {
  incident_category: 'machine',
  severity: 'medium',
  description: '',
  machine_stopped: false,
}

// ---------------------------------------------------------------------------
// Elapsed Timer
// ---------------------------------------------------------------------------
function ElapsedTimer({ startedAt }: { startedAt: string }) {
  const [elapsed, setElapsed] = useState(0)

  useEffect(() => {
    const base = new Date(startedAt).getTime()
    const tick = () => setElapsed(Math.floor((Date.now() - base) / 1000))
    tick()
    const id = setInterval(tick, 1000)
    return () => clearInterval(id)
  }, [startedAt])

  const h = Math.floor(elapsed / 3600)
  const m = Math.floor((elapsed % 3600) / 60)
  const s = elapsed % 60
  const pad = (n: number) => String(n).padStart(2, '0')

  return (
    <span className="font-mono text-4xl text-white tracking-wider">
      {pad(h)}:{pad(m)}:{pad(s)}
    </span>
  )
}

// ---------------------------------------------------------------------------
// Main Component
// ---------------------------------------------------------------------------
export default function ThreeButtonKiosk() {
  const { t } = useTranslation()
  const { user } = useAuth()

  // Critical alarms — poll every 30s for plant floor awareness
  const { data: flagsData } = useQualityFlags({ severity: 'critical', is_acknowledged: 0 })
  const ackFlag = useAcknowledgeFlag()
   
  const criticalAlarms = normalizeApiList<any>(flagsData)

  const INCIDENT_CATEGORIES = getIncidentCategories(t)
  const SEVERITIES = getSeverities(t)

  const [state, setState] = useState<KioskState>('IDLE')
  const [session, setSession] = useState<ActiveSession | null>(null)
  const [partsCount, setPartsCount] = useState<number>(0)
  const [loading, setLoading] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [incidentForm, setIncidentForm] = useState<IncidentForm>({ ...EMPTY_INCIDENT })

  // Context defaults — in production these come from kiosk config / query params
  const [machineId] = useState<number>(1)
  const [dieId] = useState<number>(1)
  const [shiftId] = useState<number>(1)
  const [moId] = useState<number>(1)

  const partsRef = useRef<HTMLInputElement>(null)

  // ------ Check for active session on mount ------
  const checkActive = useCallback(async () => {
    try {
      const data = await lifecycleAPI.activeSessions()
      const sessions = Array.isArray(data) ? data : data?.sessions ?? data?.items ?? []
      if (sessions.length > 0) {
        setSession(sessions[0])
        setPartsCount(sessions[0].parts_count ?? 0)
        setState('RUNNING')
      }
    } catch {
      // No active session — stay IDLE
    }
  }, [])

  useEffect(() => {
    checkActive()
  }, [checkActive])

  // ------ Handlers ------
  const handleStart = async () => {
    if (!user) return
    setLoading(true)
    setError(null)
    try {
      const result = await lifecycleAPI.threeButtonStart({
        company_id: user.company_id,
        operator_id: user.staff_id,
        machine_id: machineId,
        die_id: dieId,
        manufacturing_order_id: moId,
        shift_id: shiftId,
      })
      setSession(result)
      setPartsCount(0)
      setState('RUNNING')
    } catch (err: unknown) {
      const msg = err instanceof Error ? err.message : t('threeButtonKiosk.errorStarting')
      setError(msg)
    } finally {
      setLoading(false)
    }
  }

  const handleEnd = async () => {
    if (!session) return
    setLoading(true)
    setError(null)
    try {
      await lifecycleAPI.threeButtonEnd(session.session_id, partsCount || undefined)
      setSession(null)
      setPartsCount(0)
      setState('IDLE')
    } catch (err: unknown) {
      const msg = err instanceof Error ? err.message : t('threeButtonKiosk.errorEnding')
      setError(msg)
    } finally {
      setLoading(false)
    }
  }

  const handleIncidentSubmit = async () => {
    if (!user || !incidentForm.description.trim()) return
    setLoading(true)
    setError(null)
    try {
      await lifecycleAPI.threeButtonIncident({
        company_id: user.company_id,
        operator_id: user.staff_id,
        machine_id: machineId,
        die_id: dieId,
        incident_category: incidentForm.incident_category,
        severity: incidentForm.severity,
        description: incidentForm.description.trim(),
        machine_stopped: incidentForm.machine_stopped,
      })
      setIncidentForm({ ...EMPTY_INCIDENT })
      // Return to previous state
      setState(session ? 'RUNNING' : 'IDLE')
    } catch (err: unknown) {
      const msg = err instanceof Error ? err.message : t('threeButtonKiosk.errorReporting')
      setError(msg)
    } finally {
      setLoading(false)
    }
  }

  const handleIncidentCancel = () => {
    setIncidentForm({ ...EMPTY_INCIDENT })
    setState(session ? 'RUNNING' : 'IDLE')
  }

  // ------ Render helpers ------
  const headerInfo = [
    { icon: User, label: t('threeButtonKiosk.operator'), value: user?.full_name ?? '—' },
    { icon: Settings, label: t('threeButtonKiosk.machine'), value: session?.machine_name ?? `#${machineId}` },
    { icon: Wrench, label: t('threeButtonKiosk.die'), value: session?.die_code ?? `#${dieId}` },
    { icon: Clock, label: t('threeButtonKiosk.shift'), value: session?.shift_name ?? `T${shiftId}` },
  ]

  return (
    <div className="min-h-screen bg-slate-900 text-white flex flex-col select-none">
      {/* Critical Alarm Banner — fixed at top, impossible to miss (Expert #11) */}
      <CriticalAlarmBanner
        alarms={criticalAlarms}
        onAcknowledge={(flagId) => ackFlag.mutate(flagId)}
        isAcknowledging={ackFlag.isPending}
      />
      {/* Spacer when banner is visible */}
      {criticalAlarms.length > 0 && <div style={{ height: 96 }} />}

      {/* ============ HEADER ============ */}
      <header className="bg-slate-800 border-b border-slate-700 px-6 py-4">
        <div className="flex items-center justify-between">
          <h1 className="text-xl font-bold tracking-wide uppercase text-slate-300">
            {t('threeButtonKiosk.title')}
          </h1>
          <div className="flex items-center gap-1.5">
            <span
              className={`inline-block w-3 h-3 rounded-full ${
                state === 'RUNNING' ? 'bg-green-500 animate-pulse' : state === 'INCIDENT' ? 'bg-amber-500 animate-pulse' : 'bg-slate-500'
              }`}
            />
            <span className="text-sm text-slate-400 uppercase font-medium">
              {state === 'IDLE' ? t('threeButtonKiosk.idle') : state === 'RUNNING' ? t('threeButtonKiosk.running') : t('threeButtonKiosk.incident')}
            </span>
          </div>
        </div>

        {/* Context bar */}
        <div className="mt-3 grid grid-cols-2 md:grid-cols-4 gap-3">
          {headerInfo.map(({ icon: Icon, label, value }) => (
            <div key={label} className="flex items-center gap-2 bg-slate-700/50 rounded-lg px-3 py-2">
              <Icon size={18} className="text-slate-400 shrink-0" />
              <div className="min-w-0">
                <div className="text-[10px] uppercase tracking-wider text-slate-500">{label}</div>
                <div className="text-sm font-semibold truncate">{value}</div>
              </div>
            </div>
          ))}
        </div>
      </header>

      {/* ============ ERROR BANNER ============ */}
      {error && (
        <div className="mx-6 mt-4 bg-red-900/60 border border-red-700 text-red-200 rounded-lg px-4 py-3 text-sm flex items-center gap-2">
          <AlertTriangle size={18} className="shrink-0" />
          <span>{error}</span>
          <button onClick={() => setError(null)} className="ml-auto text-red-300 hover:text-white font-bold text-lg leading-none">&times;</button>
        </div>
      )}

      {/* ============ MAIN CONTENT ============ */}
      <main className="flex-1 flex flex-col items-center justify-center px-6 py-8 gap-8">
        {/* ---------- IDLE STATE ---------- */}
        {state === 'IDLE' && (
          <div className="flex flex-col items-center gap-8 w-full max-w-lg">
            <div className="text-center">
              <p className="text-slate-400 text-lg mb-2">{t('threeButtonKiosk.noSession')}</p>
              <p className="text-slate-500 text-sm">{t('threeButtonKiosk.pressStart')}</p>
            </div>

            <button
              onClick={handleStart}
              disabled={loading}
              className="w-full bg-green-600 hover:bg-green-500 active:bg-green-700 disabled:bg-green-800 disabled:opacity-50
                         text-white font-bold text-2xl uppercase tracking-widest
                         rounded-2xl shadow-lg shadow-green-900/40
                         flex items-center justify-center gap-4
                         transition-colors duration-150"
              style={{ minHeight: 120 }}
            >
              <Play size={48} strokeWidth={2.5} />
              {loading ? t('threeButtonKiosk.starting') : t('threeButtonKiosk.start')}
            </button>
          </div>
        )}

        {/* ---------- RUNNING STATE ---------- */}
        {state === 'RUNNING' && session && (
          <div className="flex flex-col items-center gap-8 w-full max-w-2xl">
            {/* Session info row */}
            <div className="w-full grid grid-cols-3 gap-4 text-center">
              {/* Elapsed */}
              <div className="bg-slate-800 rounded-xl p-4 border border-slate-700">
                <div className="text-[10px] uppercase tracking-wider text-slate-500 mb-1">{t('threeButtonKiosk.time')}</div>
                <ElapsedTimer startedAt={session.started_at} />
              </div>
              {/* Parts */}
              <div className="bg-slate-800 rounded-xl p-4 border border-slate-700">
                <div className="text-[10px] uppercase tracking-wider text-slate-500 mb-1">{t('threeButtonKiosk.parts')}</div>
                <input
                  ref={partsRef}
                  type="number"
                  min={0}
                  value={partsCount}
                  onChange={(e) => setPartsCount(Math.max(0, parseInt(e.target.value) || 0))}
                  className="bg-transparent text-center text-4xl font-mono text-white w-full outline-none
                             border-b-2 border-slate-600 focus:border-green-500 transition-colors"
                />
              </div>
              {/* Strokes */}
              <div className="bg-slate-800 rounded-xl p-4 border border-slate-700">
                <div className="text-[10px] uppercase tracking-wider text-slate-500 mb-1">{t('threeButtonKiosk.strokes')}</div>
                <span className="font-mono text-4xl text-white">
                  {session.strokes?.toLocaleString() ?? '—'}
                </span>
              </div>
            </div>

            {/* Action buttons */}
            <div className="w-full grid grid-cols-2 gap-6">
              <button
                onClick={handleEnd}
                disabled={loading}
                className="bg-red-600 hover:bg-red-500 active:bg-red-700 disabled:bg-red-800 disabled:opacity-50
                           text-white font-bold text-2xl uppercase tracking-widest
                           rounded-2xl shadow-lg shadow-red-900/40
                           flex items-center justify-center gap-4
                           transition-colors duration-150"
                style={{ minHeight: 120 }}
              >
                <Square size={44} strokeWidth={2.5} />
                {loading ? t('threeButtonKiosk.ending') : t('threeButtonKiosk.end')}
              </button>

              <button
                onClick={() => setState('INCIDENT')}
                disabled={loading}
                className="bg-amber-600 hover:bg-amber-500 active:bg-amber-700 disabled:bg-amber-800 disabled:opacity-50
                           text-white font-bold text-2xl uppercase tracking-widest
                           rounded-2xl shadow-lg shadow-amber-900/40
                           flex items-center justify-center gap-4
                           transition-colors duration-150"
                style={{ minHeight: 120 }}
              >
                <AlertTriangle size={44} strokeWidth={2.5} />
                {t('threeButtonKiosk.reportIncident')}
              </button>
            </div>

            {/* Instructions panel */}
            <div className="w-full bg-slate-800 border border-slate-700 rounded-xl p-5">
              <h3 className="text-xs uppercase tracking-wider text-slate-500 mb-2">{t('threeButtonKiosk.instructions')}</h3>
              <p className="text-slate-300 text-sm leading-relaxed">
                {t('threeButtonKiosk.instructionsText')}
              </p>
            </div>
          </div>
        )}

        {/* ---------- INCIDENT STATE ---------- */}
        {state === 'INCIDENT' && (
          <div className="w-full max-w-lg flex flex-col gap-6">
            <h2 className="text-xl font-bold text-amber-400 uppercase tracking-wide flex items-center gap-2">
              <AlertTriangle size={24} />
              {t('threeButtonKiosk.reportIncidentTitle')}
            </h2>

            {/* Category */}
            <div>
              <label className="block text-xs uppercase tracking-wider text-slate-500 mb-2">{t('threeButtonKiosk.category')}</label>
              <div className="grid grid-cols-3 gap-2">
                {INCIDENT_CATEGORIES.map((cat) => (
                  <button
                    key={cat.value}
                    onClick={() => setIncidentForm((f) => ({ ...f, incident_category: cat.value }))}
                    className={`py-3 rounded-lg text-sm font-semibold uppercase transition-colors
                      ${incidentForm.incident_category === cat.value
                        ? 'bg-amber-600 text-white ring-2 ring-amber-400'
                        : 'bg-slate-700 text-slate-300 hover:bg-slate-600'
                      }`}
                  >
                    {cat.label}
                  </button>
                ))}
              </div>
            </div>

            {/* Severity */}
            <div>
              <label className="block text-xs uppercase tracking-wider text-slate-500 mb-2">{t('threeButtonKiosk.severity')}</label>
              <div className="grid grid-cols-4 gap-2">
                {SEVERITIES.map((sev) => (
                  <button
                    key={sev.value}
                    onClick={() => setIncidentForm((f) => ({ ...f, severity: sev.value }))}
                    className={`py-3 rounded-lg text-sm font-bold uppercase transition-colors border
                      ${incidentForm.severity === sev.value
                        ? `${sev.color} ring-2 ring-white/30`
                        : 'bg-slate-700 border-slate-600 text-slate-300 hover:bg-slate-600'
                      }`}
                  >
                    {sev.label}
                  </button>
                ))}
              </div>
            </div>

            {/* Description */}
            <div>
              <label className="block text-xs uppercase tracking-wider text-slate-500 mb-2">{t('threeButtonKiosk.description')}</label>
              <textarea
                rows={3}
                value={incidentForm.description}
                onChange={(e) => setIncidentForm((f) => ({ ...f, description: e.target.value }))}
                placeholder={t('threeButtonKiosk.describePlaceholder')}
                className="w-full bg-slate-800 border border-slate-600 rounded-lg px-4 py-3 text-white text-base
                           placeholder-slate-500 focus:outline-none focus:ring-2 focus:ring-amber-500 resize-none"
              />
            </div>

            {/* Machine stopped */}
            <label className="flex items-center gap-3 cursor-pointer">
              <input
                type="checkbox"
                checked={incidentForm.machine_stopped}
                onChange={(e) => setIncidentForm((f) => ({ ...f, machine_stopped: e.target.checked }))}
                className="w-6 h-6 rounded bg-slate-700 border-slate-500 text-red-500 focus:ring-red-500 cursor-pointer"
              />
              <span className="text-base font-semibold text-red-400 uppercase">{t('threeButtonKiosk.machineStop')}</span>
            </label>

            {/* Action buttons */}
            <div className="grid grid-cols-2 gap-4 pt-2">
              <button
                onClick={handleIncidentCancel}
                disabled={loading}
                className="bg-slate-700 hover:bg-slate-600 active:bg-slate-800
                           text-slate-300 font-bold text-lg uppercase tracking-wide
                           rounded-xl py-4 transition-colors"
              >
                {t('threeButtonKiosk.cancel')}
              </button>
              <button
                onClick={handleIncidentSubmit}
                disabled={loading || !incidentForm.description.trim()}
                className="bg-amber-600 hover:bg-amber-500 active:bg-amber-700
                           disabled:bg-amber-800 disabled:opacity-50
                           text-white font-bold text-lg uppercase tracking-wide
                           rounded-xl py-4 transition-colors"
              >
                {loading ? t('threeButtonKiosk.sending') : t('threeButtonKiosk.send')}
              </button>
            </div>
          </div>
        )}
      </main>

      {/* ============ FOOTER ============ */}
      <footer className="bg-slate-800 border-t border-slate-700 px-6 py-3 text-center">
        <span className="text-xs text-slate-500">{t('threeButtonKiosk.footerText')}</span>
      </footer>
    </div>
  )
}
