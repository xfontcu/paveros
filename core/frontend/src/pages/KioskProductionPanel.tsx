/**
 * KioskProductionPanel — Control de Producción en Kiosco
 * Migration 104 — Kiosk Production Controls
 *
 * Flujo de 4 fases:
 *   1. Setup — Selecciónar OF, revisar troquel/maquina/plan control
 *   2. Inicio Serie — 5 piezas medidas, aprobación jefe turno
 *   3. Producción — Golpes, controles dimensionales, paradas
 *   4. Informe Turno — Resumen Automático, imprimible
 *
 * Diseño kiosco: botones grandes, alto contraste, touch-friendly.
 */
import { useState, useEffect, useCallback } from 'react'
import { normalizeApiList } from '../utils/normalizeApiList'
import {
  Play, Square, AlertTriangle, CheckCircle, XCircle,
  Pause, RotateCcw, Printer, ArrowLeft, Gauge, Clock,
  Hammer, Shield, Package
} from 'lucide-react'
import { productionKioskApi, getErrorMessage } from '../services/api'
import { useAuth } from '../contexts/AuthContext'
import api from '../services/api'
import KioskSpareCheck from '../components/KioskSpareCheck'
import SectionErrorBoundary from '../components/ui/SectionErrorBoundary'
import { EmptyDropdownNotice } from '../components/ui/EmptyDropdownNotice'
import { MasterDataSelect } from '../components/ui/MasterDataSelect'
import { VoiceInputField } from '../components/ui/VoiceInputField'
import { useTranslation } from 'react-i18next'

// ── Types ────────────────────────────────────────────────────────

interface ControlPlanItem {
  item_id: number
  characteristic: string
  specification: string
  upper_tolerance: number | null
  lower_tolerance: number | null
  measurement_method: string
  control_frequency: string
}

interface RunStatus {
  run_id: string
  of_number: string
  die_name: string
  machine_name: string
  operator_name: string
  status: string
  total_strokes: number
  good_pieces: number
  bad_pieces: number
  oee_current: number
  cadence: number
  time_running_minutes: number
  next_control_at_stroke: number | null
  initial_series_approved: boolean
  shift: string
  started_at: string
  stops_count: number
  stops_minutes: number
  stops: StopRecord[]
}

interface StopRecord {
  id: string
  stop_code: string
  stop_reason: string
  stop_type: string
  started_at: string
  ended_at: string | null
  duration_minutes: number
}

interface OfOption {
  id: string
  order_number: string
  die_code: string
  machine_name: string
  status: string
}

interface MeasurementResult {
  item_id: number
  characteristic: string
  value: number
  ok: boolean
  upper_tolerance: number | null
  lower_tolerance: number | null
  alert?: boolean
  action?: string
}

interface InitialPieceResult {
  piece: number
  value: number
  ok: boolean
}

interface InitialItemResult {
  item_id: number
  characteristic: string
  specification: string
  upper_tolerance: number | null
  lower_tolerance: number | null
  pieces: InitialPieceResult[]
  all_ok: boolean
}

interface ShiftReport {
  run_id: string
  of_number: string
  die_name: string
  machine_name: string
  shift: string
  total_strokes: number
  good_pieces: number
  bad_pieces: number
  oee_percent: number
  total_minutes: number
  controls_done: number
  controls_nok: number
  stops_count: number
  stops_total_minutes: number
  operator_name: string
  stops_detail: StopRecord[]
  controls_timeline: ControlRecord[]
}

interface ControlRecord {
  plan_item_id: number
  characteristic: string
  stroke_number: number
  measured_value: number
  result: string
  source: string
  measured_at: string
}

type Phase = 'setup' | 'inicio_serie' | 'Producción' | 'report'

// ── Component ────────────────────────────────────────────────────

export default function KioskProductionPanel() {
  const { t } = useTranslation()
  const { user } = useAuth()
  const [phase, setPhase] = useState<Phase>('setup')
  const [error, setError] = useState('')
  const [loading, setLoading] = useState(false)

  // Setup
  const [ofs, setOfs] = useState<OfOption[]>([])
  const [selectedOfId, setSelectedOfId] = useState('')
  const [shift, setShift] = useState('M')

  // Run state
  const [runId, setRunId] = useState('')
  const [cpItems, setCpItems] = useState<ControlPlanItem[]>([])
  const [initialCount, setInitialCount] = useState(5)
  const [runStatus, setRunStatus] = useState<RunStatus | null>(null)

  // Initial series
  const [initialValues, setInitialValues] = useState<Record<number, number[]>>({})
  const [initialResults, setInitialResults] = useState<InitialItemResult[]>([])
  const [initialSubmitted, setInitialSubmitted] = useState(false)
  const [initialAllOk, setInitialAllOk] = useState(false)

  // Production
  const [strokeInput, setStrokeInput] = useState('')
  const [badInput, setBadInput] = useState('')
  const [needsControl, setNeedsControl] = useState(false)
  const [controlItems, setControlItems] = useState<ControlPlanItem[]>([])
  const [controlValues, setControlValues] = useState<Record<number, string>>({})
  const [controlResults, setControlResults] = useState<MeasurementResult[]>([])
  const [showSpareCheck, setShowSpareCheck] = useState(false)
  const [showStopModal, setShowStopModal] = useState(false)
  const [stopReason, setStopReason] = useState('')
  const [stopType, setStopType] = useState('planificada')
  const [autoStopAlert, setAutoStopAlert] = useState('')

  // Report
  const [report, setReport] = useState<ShiftReport | null>(null)

  const loadOfs = useCallback(async () => {
    try {
      const res = await api.get('/manufacturing-orders', {
        params: { status: 'en_proceso', limit: 50 }
      })
      const data = res.data
      const list = (data.orders || data.items || data || []) as OfOption[]
      setOfs(normalizeApiList(list))
    } catch {
      // Fallback: empty list
      setOfs([])
    }
  }, [])

  const refreshStatus = useCallback(async () => {
    if (!runId) return
    try {
      const data = await productionKioskApi.status(runId)
      setRunStatus(data)
    } catch {
      // ignore polling errors
    }
  }, [runId])

  // ── Load active OFs on mount ──
  useEffect(() => {
    loadOfs()
  }, [loadOfs])

  // ── Poll run status every 5s during production ──
  useEffect(() => {
    if (phase !== 'Producción' || !runId) return
    const interval = setInterval(() => refreshStatus(), 5000)
    return () => clearInterval(interval)
  }, [phase, runId, refreshStatus])

  // Carga el informe de turno al entrar en fase 'report' (movido desde renderReport para cumplir
  // reglas de hooks — useEffect no puede vivir dentro de una función inner que no es un componente)
  useEffect(() => {
    if (phase === 'report' && !report && runId) {
      handleLoadReport()
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [phase, runId])

  // ══════════════════════════════════════════════════════════════
  // Phase 1: SETUP
  // ══════════════════════════════════════════════════════════════

  const handleStartRun = async () => {
    if (!selectedOfId) {
      setError(t('kioskProductionPanel.selectOF'))
      return
    }
    setLoading(true)
    setError('')
    try {
      const data = await productionKioskApi.startRun({
        of_id: selectedOfId,
        shift,
        operator_id: user?.staff_id,
      })
      setRunId(data.run_id)
      setCpItems(data.control_plan_items || [])
      setInitialCount(data.initial_series_count || 5)

      // Initialize empty values for initial series
      const vals: Record<number, number[]> = {}
      for (const item of (data.control_plan_items || [])) {
        vals[item.item_id] = Array(data.initial_series_count || 5).fill(0)
      }
      setInitialValues(vals)

      if (data.control_plan_items && data.control_plan_items.length > 0) {
        setPhase('inicio_serie')
      } else {
        // No control plan → skip to Producción
        setPhase('Producción')
      }
      await refreshStatus()
    } catch (err) {
      setError(getErrorMessage(err))
    } finally {
      setLoading(false)
    }
  }

  // ══════════════════════════════════════════════════════════════
  // Phase 2: INITIAL SERIES
  // ══════════════════════════════════════════════════════════════

  const handleInitialValueChange = (itemId: number, pieceIdx: number, val: string) => {
    setInitialValues(prev => {
      const arr = [...(prev[itemId] || [])]
      arr[pieceIdx] = parseFloat(val) || 0
      return { ...prev, [itemId]: arr }
    })
  }

  const isValueOk = (val: number, upper: number | null, lower: number | null): boolean => {
    if (upper !== null && val > upper) return false
    if (lower !== null && val < lower) return false
    return true
  }

  const handleSubmitInitialSeries = async () => {
    setLoading(true)
    setError('')
    try {
      const measurements = Object.entries(initialValues).map(([itemId, values]) => ({
        item_id: parseInt(itemId),
        values,
      }))
      const data = await productionKioskApi.initialSeries(runId, { measurements })
      setInitialResults(data.items || [])
      setInitialSubmitted(true)
      setInitialAllOk(data.result === 'all_ok')
    } catch (err) {
      setError(getErrorMessage(err))
    } finally {
      setLoading(false)
    }
  }

  const handleApproveInitial = async () => {
    setLoading(true)
    setError('')
    try {
      await productionKioskApi.approveInitial(runId)
      setPhase('Producción')
      await refreshStatus()
    } catch (err) {
      setError(getErrorMessage(err))
    } finally {
      setLoading(false)
    }
  }

  // ══════════════════════════════════════════════════════════════
  // Phase 3: PRODUCTION
  // ══════════════════════════════════════════════════════════════

  const handleRecordStrokes = async () => {
    const strokes = parseInt(strokeInput) || 0
    const bad = parseInt(badInput) || 0
    if (strokes <= 0) { setError(t('kioskProductionPanel.enterStrokesGreater0')); return }
    const good = strokes - bad
    if (good < 0) { setError(t('kioskProductionPanel.badPiecesGreaterThanStrokes')); return }

    setLoading(true)
    setError('')
    try {
      const data = await productionKioskApi.recordStrokes(runId, { strokes, good, bad })
      setStrokeInput('')
      setBadInput('')
      if (data.needs_control) {
        setNeedsControl(true)
        setControlItems(data.control_items || [])
        const vals: Record<number, string> = {}
        for (const ci of (data.control_items || [])) {
          vals[ci.item_id] = ''
        }
        setControlValues(vals)
      }
      await refreshStatus()
    } catch (err) {
      setError(getErrorMessage(err))
    } finally {
      setLoading(false)
    }
  }

  const handleSubmitControl = async () => {
    setLoading(true)
    setError('')
    setAutoStopAlert('')
    try {
      const measurements = Object.entries(controlValues).map(([itemId, val]) => ({
        item_id: parseInt(itemId),
        value: parseFloat(val) || 0,
        stroke_number: runStatus?.total_strokes || 0,
      }))
      const data = await productionKioskApi.recordMeasurement(runId, { measurements })
      setControlResults(data.measurements || [])
      if (data.has_nok) {
        setAutoStopAlert(t('kioskProductionPanel.autoStopDimensionalNok'))
      }
      setNeedsControl(false)
      await refreshStatus()
    } catch (err) {
      setError(getErrorMessage(err))
    } finally {
      setLoading(false)
    }
  }

  const handleBadPiece = async () => {
    setLoading(true)
    try {
      await productionKioskApi.recordStrokes(runId, { strokes: 1, good: 0, bad: 1 })
      await refreshStatus()
    } catch (err) {
      setError(getErrorMessage(err))
    } finally {
      setLoading(false)
    }
  }

  const handleStop = async () => {
    setLoading(true)
    setError('')
    try {
      await productionKioskApi.stop(runId, {
        reason: stopReason,
        stop_type: stopType,
      })
      setShowStopModal(false)
      setStopReason('')
      await refreshStatus()
    } catch (err) {
      setError(getErrorMessage(err))
    } finally {
      setLoading(false)
    }
  }

  const handleResume = async () => {
    setLoading(true)
    setError('')
    setAutoStopAlert('')
    try {
      await productionKioskApi.resume(runId)
      await refreshStatus()
    } catch (err) {
      setError(getErrorMessage(err))
    } finally {
      setLoading(false)
    }
  }

  const handleFinish = async () => {
    setLoading(true)
    setError('')
    try {
      const data = await productionKioskApi.finish(runId)
      if (data.report) {
        setReport(data.report)
      }
      setPhase('report')
    } catch (err) {
      setError(getErrorMessage(err))
    } finally {
      setLoading(false)
    }
  }

  const handleLoadReport = async () => {
    if (!runId) return
    setLoading(true)
    try {
      const data = await productionKioskApi.shiftReport(runId)
      setReport(data)
    } catch (err) {
      setError(getErrorMessage(err))
    } finally {
      setLoading(false)
    }
  }

  const handleReset = () => {
    setPhase('setup')
    setRunId('')
    setCpItems([])
    setRunStatus(null)
    setInitialResults([])
    setInitialSubmitted(false)
    setInitialAllOk(false)
    setNeedsControl(false)
    setControlResults([])
    setAutoStopAlert('')
    setReport(null)
    setError('')
  }

  // ══════════════════════════════════════════════════════════════
  // RENDER
  // ══════════════════════════════════════════════════════════════

  return (
    <div className="min-h-screen bg-gray-950 text-white p-4">
      {/* Header */}
      <div className="flex items-center justify-between mb-6">
        <h1 className="text-2xl font-bold flex items-center gap-2">
          <Hammer className="w-7 h-7 text-orange-400" />
          {t('kioskProduction.title')}
        </h1>
        <div className="flex items-center gap-4 text-sm text-gray-500 dark:text-gray-400">
          <span>{user?.full_name}</span>
          <span className="bg-gray-800 px-3 py-1 rounded">{t('kioskProductionPanel.shift')}: {shift}</span>
          {phase !== 'setup' && (
            <button onClick={handleReset} className="text-gray-500 dark:text-gray-400 hover:text-white flex items-center gap-1">
              <ArrowLeft className="w-4 h-4" /> {t('kioskProductionPanel.back')}
            </button>
          )}
        </div>
      </div>

      {/* Error banner */}
      {error && (
        <div className="bg-red-900/80 border border-red-500 text-red-100 px-4 py-3 rounded-lg mb-4 text-lg">
          {error}
          <button onClick={() => setError('')} className="ml-4 text-red-300 hover:text-white">[X]</button>
        </div>
      )}

      {/* Auto-stop alert */}
      {autoStopAlert && (
        <div className="bg-red-700 border-4 border-red-400 text-white px-6 py-6 rounded-xl mb-4 text-center animate-pulse">
          <XCircle className="w-16 h-16 mx-auto mb-2" />
          <p className="text-3xl font-black">{autoStopAlert}</p>
          <button
            onClick={handleResume}
            className="mt-4 bg-green-600 hover:bg-green-500 text-white font-bold py-3 px-8 rounded-xl text-xl"
          >
            {t('kioskProductionPanel.resumeProduction')}
          </button>
        </div>
      )}

      {/* Phase content */}
      <div data-tour="kiosk-phases">
        {phase === 'setup' && <SectionErrorBoundary fallbackTitle={t('kioskProductionPanel.errorSetup')}>{renderSetup()}</SectionErrorBoundary>}
        {phase === 'inicio_serie' && <SectionErrorBoundary fallbackTitle={t('kioskProductionPanel.errorInitialSeries')}>{renderInitialSeries()}</SectionErrorBoundary>}
        {phase === 'Producción' && <SectionErrorBoundary fallbackTitle={t('kioskProductionPanel.errorProduction')}>{renderProduction()}</SectionErrorBoundary>}
        {phase === 'report' && <SectionErrorBoundary fallbackTitle={t('kioskProductionPanel.errorReport')}>{renderReport()}</SectionErrorBoundary>}
      </div>
    </div>
  )

  // ── Phase 1: Setup ─────────────────────────────────────────────

  function renderSetup() {
    return (
      <div className="max-w-2xl mx-auto space-y-6">
        <div className="bg-gray-900 rounded-xl p-6 border border-gray-700">
          <h2 className="text-xl font-bold mb-4 flex items-center gap-2">
            <Play className="w-6 h-6 text-green-400" />
            {t('kioskProductionPanel.startProduction')}
          </h2>

          {/* OF selector */}
          <div className="mb-4">
            <label className="block text-gray-300 text-lg mb-2">{t('kioskProductionPanel.manufacturingOrder')}</label>
            {ofs.length === 0 ? (
              <EmptyDropdownNotice
                entity="órdenes de fabricación activas"
                masterPath="/manufacturing-orders"
                hint="Crea y activa una orden de fabricación antes de iniciar producción en el kiosco"
              />
            ) : (
              <select
                data-tour="kiosk-machine-select"
                className="w-full bg-gray-800 border border-gray-600 rounded-lg px-4 py-3 text-lg text-white"
                value={selectedOfId}
                onChange={e => setSelectedOfId(e.target.value)}
              >
                <option value="">{t('kioskProductionPanel.selectOF')}</option>
                {ofs.map(of => (
                  <option key={of.id} value={of.id}>
                    {of.order_number} — {of.die_code || t('kioskProductionPanel.noDieSelected')} — {of.machine_name || t('kioskProductionPanel.noMachineSelected')}
                  </option>
                ))}
              </select>
            )}
          </div>

          {/* Shift selector */}
          <div className="mb-6">
            <label className="block text-gray-300 text-lg mb-2">{t('kioskProductionPanel.shift')}</label>
            <div className="flex gap-3">
              {['M', 'T', 'N'].map(s => (
                <button
                  key={s}
                  className={`flex-1 py-3 rounded-lg text-xl font-bold border-2 transition-colors
                    ${shift === s
                      ? 'bg-blue-600 border-blue-400 text-white'
                      : 'bg-gray-800 border-gray-600 text-gray-500 dark:text-gray-400 hover:border-gray-400'}`}
                  onClick={() => setShift(s)}
                  title={s === 'M' ? t('kioskProductionPanel.morningShift') : s === 'T' ? t('kioskProductionPanel.afternoonShift') : t('kioskProductionPanel.nightShift')}
                >
                  {s}
                </button>
              ))}
            </div>
          </div>

          {/* Start button */}
          <button
            onClick={handleStartRun}
            disabled={loading || !selectedOfId}
            className="w-full bg-green-600 hover:bg-green-500 disabled:bg-gray-700 disabled:text-gray-500
                       text-white font-black text-2xl py-5 rounded-xl transition-colors
                       flex items-center justify-center gap-3 min-h-[72px]"
          >
            <Play className="w-8 h-8" />
            {loading ? t('kioskProductionPanel.starting') : t('kioskProductionPanel.startProductionBtn')}
          </button>
        </div>
      </div>
    )
  }

  // ── Phase 2: Initial Series ────────────────────────────────────

  function renderInitialSeries() {
    return (
      <div className="max-w-4xl mx-auto space-y-4">
        <div className="bg-gray-900 rounded-xl p-6 border border-gray-700">
          <h2 className="text-xl font-bold mb-4 flex items-center gap-2">
            <Shield className="w-6 h-6 text-yellow-400" />
            {t('kioskProductionPanel.initialSeriesTitle')} — {initialCount} {t('kioskProductionPanel.piecesLabel')}
          </h2>

          {!initialSubmitted ? (
            <>
              {cpItems.map(item => (
                <div key={item.item_id} className="mb-6 bg-gray-800 rounded-lg p-4">
                  <div className="flex items-center justify-between mb-3">
                    <div>
                      <span className="text-lg font-bold text-blue-300">{item.characteristic}</span>
                      <span className="ml-3 text-gray-500 dark:text-gray-400">{item.specification}</span>
                    </div>
                    <div className="text-sm text-gray-500 dark:text-gray-400">
                      {t('kioskProductionPanel.tolerance')}: [{item.lower_tolerance ?? '-'} , {item.upper_tolerance ?? '-'}]
                    </div>
                  </div>
                  <div className="grid grid-cols-5 gap-2">
                    {Array.from({ length: initialCount }).map((_, i) => {
                      const val = (initialValues[item.item_id] || [])[i] || 0
                      const ok = val === 0 || isValueOk(val, item.upper_tolerance, item.lower_tolerance)
                      return (
                        <div key={i} className="text-center">
                          <label className="block text-xs text-gray-500 dark:text-gray-400 mb-1">{t('kioskProductionPanel.pieceNum', { num: i + 1 })}</label>
                          <input
                            type="number"
                            step="0.001"
                            className={`w-full text-center text-xl font-bold py-3 rounded-lg border-2
                              ${val === 0 ? 'bg-gray-700 border-gray-600 text-white' :
                                ok ? 'bg-green-900/50 border-green-500 text-green-300' :
                                'bg-red-900/50 border-red-500 text-red-300'}`}
                            value={val || ''}
                            onChange={e => handleInitialValueChange(item.item_id, i, e.target.value)}
                          />
                        </div>
                      )
                    })}
                  </div>
                </div>
              ))}
              <button
                onClick={handleSubmitInitialSeries}
                disabled={loading}
                className="w-full bg-blue-600 hover:bg-blue-500 disabled:bg-gray-700
                           text-white font-bold text-xl py-4 rounded-xl min-h-[64px]"
              >
                {loading ? t('kioskProductionPanel.sending') : t('kioskProductionPanel.sendMeasurements')}
              </button>
            </>
          ) : (
            <>
              {/* Results */}
              {initialResults.map(item => (
                <div key={item.item_id} className={`mb-4 rounded-lg p-4 border-2
                  ${item.all_ok ? 'bg-green-900/30 border-green-600' : 'bg-red-900/30 border-red-600'}`}>
                  <div className="flex items-center gap-2 mb-2">
                    {item.all_ok ? <CheckCircle className="w-6 h-6 text-green-400" /> : <XCircle className="w-6 h-6 text-red-400" />}
                    <span className="text-lg font-bold">{item.characteristic}</span>
                    <span className="text-gray-500 dark:text-gray-400">{item.specification}</span>
                  </div>
                  <div className="grid grid-cols-5 gap-2">
                    {item.pieces.map(p => (
                      <div key={p.piece} className={`text-center py-2 rounded-lg font-bold text-lg
                        ${p.ok ? 'bg-green-800/50 text-green-300' : 'bg-red-800/50 text-red-300'}`}>
                        {p.value}
                      </div>
                    ))}
                  </div>
                </div>
              ))}

              {initialAllOk ? (
                <div className="space-y-3">
                  <div className="bg-green-900/50 border border-green-500 rounded-xl p-4 text-center">
                    <CheckCircle className="w-12 h-12 text-green-400 mx-auto mb-2" />
                    <p className="text-xl font-bold text-green-300">{t('kioskProductionPanel.allOk')}</p>
                  </div>
                  <button
                    onClick={handleApproveInitial}
                    disabled={loading}
                    className="w-full bg-green-600 hover:bg-green-500 disabled:bg-gray-700
                               text-white font-black text-xl py-4 rounded-xl min-h-[64px]"
                  >
                    {loading ? t('kioskProductionPanel.approving') : t('kioskProductionPanel.approveInitialSeries')}
                  </button>
                </div>
              ) : (
                <div className="bg-red-700 border-4 border-red-400 rounded-xl p-6 text-center animate-pulse">
                  <XCircle className="w-16 h-16 text-white mx-auto mb-3" />
                  <p className="text-3xl font-black">{t('kioskProductionPanel.halt')}</p>
                  <p className="text-xl mt-2">{t('kioskProductionPanel.outOfTolerance')}</p>
                  <button
                    onClick={() => { setInitialSubmitted(false); setInitialResults([]) }}
                    className="mt-4 bg-yellow-600 hover:bg-yellow-500 text-white font-bold py-3 px-6 rounded-xl text-lg"
                  >
                    {t('kioskProductionPanel.retry')}
                  </button>
                </div>
              )}
            </>
          )}
        </div>
      </div>
    )
  }

  // ── Phase 3: Production ────────────────────────────────────────

  function renderProduction() {
    const rs = runStatus
    const isPaused = rs?.status === 'parada'

    return (
      <div data-tour="kiosk-active-of" className="max-w-5xl mx-auto space-y-4">
        {/* Live counters */}
        <div data-tour="kiosk-piece-count" className="grid grid-cols-4 gap-3">
          <CounterCard label={t('kioskProductionPanel.strokes')} value={rs?.total_strokes ?? 0} icon={<Hammer className="w-6 h-6" />} color="text-blue-400" />
          <CounterCard label={t('kioskProductionPanel.goodPieces')} value={rs?.good_pieces ?? 0} icon={<CheckCircle className="w-6 h-6" />} color="text-green-400" />
          <CounterCard label={t('kioskProductionPanel.badPieces')} value={rs?.bad_pieces ?? 0} icon={<XCircle className="w-6 h-6" />} color="text-red-400" />
          <CounterCard
            label={t('kioskProductionPanel.oee')}
            value={`${rs?.oee_current?.toFixed(1) ?? '0.0'}%`}
            icon={<Gauge className="w-6 h-6" />}
            color={(rs?.oee_current ?? 0) >= 75 ? 'text-green-400' : (rs?.oee_current ?? 0) >= 50 ? 'text-yellow-400' : 'text-red-400'}
          />
        </div>

        {/* Cadence and time */}
        <div className="grid grid-cols-3 gap-3">
          <div className="bg-gray-900 rounded-xl p-4 border border-gray-700 text-center">
            <p className="text-gray-500 dark:text-gray-400 text-sm">{t('kioskProductionPanel.rateLabel')}</p>
            <p className="text-2xl font-bold text-orange-400">{rs?.cadence?.toFixed(1) ?? '-'} {t('kioskProductionPanel.gpm')}</p>
          </div>
          <div className="bg-gray-900 rounded-xl p-4 border border-gray-700 text-center">
            <p className="text-gray-500 dark:text-gray-400 text-sm">{t('kioskProductionPanel.elapsedTime')}</p>
            <p className="text-2xl font-bold text-blue-300">
              <Clock className="w-5 h-5 inline mr-1" />
              {rs?.time_running_minutes ?? 0} {t('kioskProductionPanel.minutes')}
            </p>
          </div>
          <div className="bg-gray-900 rounded-xl p-4 border border-gray-700 text-center">
            <p className="text-gray-500 dark:text-gray-400 text-sm">{t('kioskProductionPanel.nextCheckAt')}</p>
            <p className="text-2xl font-bold text-yellow-300">
              {t('kioskProductionPanel.strokeNum')} {rs?.next_control_at_stroke ?? '-'}
            </p>
          </div>
        </div>

        {/* Control needed banner */}
        {needsControl && (
          <div className="bg-yellow-800 border-4 border-yellow-400 rounded-xl p-4">
            <div className="flex items-center gap-2 mb-3">
              <AlertTriangle className="w-8 h-8 text-yellow-300" />
              <span className="text-2xl font-black text-yellow-200">{t('kioskProductionPanel.measurementNeeded')}</span>
            </div>
            <div className="space-y-3">
              {controlItems.map(ci => (
                <div key={ci.item_id} className="flex items-center gap-3 bg-gray-800 rounded-lg p-3">
                  <span className="text-lg font-bold text-blue-300 w-48">{ci.characteristic}</span>
                  <span className="text-gray-500 dark:text-gray-400 w-32">[{ci.lower_tolerance ?? '-'}, {ci.upper_tolerance ?? '-'}]</span>
                  <input
                    type="number"
                    step="0.001"
                    className="flex-1 bg-gray-700 border-2 border-gray-500 rounded-lg px-4 py-3 text-xl font-bold text-center text-white"
                    placeholder={t('kioskProductionPanel.measuredValue')}
                    value={controlValues[ci.item_id] || ''}
                    onChange={e => setControlValues(prev => ({ ...prev, [ci.item_id]: e.target.value }))}
                  />
                </div>
              ))}
              <button
                onClick={handleSubmitControl}
                disabled={loading}
                className="w-full bg-blue-600 hover:bg-blue-500 disabled:bg-gray-700
                           text-white font-bold text-xl py-3 rounded-xl min-h-[56px]"
              >
                {loading ? t('kioskProductionPanel.sending') : t('kioskProductionPanel.sendControl')}
              </button>
            </div>
          </div>
        )}

        {/* Control results */}
        {controlResults.length > 0 && (
          <div className="bg-gray-900 rounded-xl p-4 border border-gray-700">
            <h3 className="text-lg font-bold mb-2">{t('kioskProductionPanel.measurementResult')}</h3>
            <div className="grid grid-cols-1 gap-2">
              {controlResults.map(cr => (
                <div key={cr.item_id} className={`flex items-center justify-between p-3 rounded-lg
                  ${cr.ok ? 'bg-green-900/30 border border-green-600' : 'bg-red-900/30 border border-red-600'}`}>
                  <span className="font-bold">{cr.characteristic}</span>
                  <span className="text-lg font-bold">{cr.value}</span>
                  <span className={`font-bold ${cr.ok ? 'text-green-400' : 'text-red-400'}`}>
                    {cr.ok ? t('common.ok') : t('common.nok')}
                  </span>
                </div>
              ))}
            </div>
            <button
              onClick={() => setControlResults([])}
              className="mt-2 text-gray-500 dark:text-gray-400 hover:text-white text-sm"
            >
              {t('kioskProductionPanel.closeResults')}
            </button>
          </div>
        )}

        {/* Action buttons */}
        <div className="grid grid-cols-2 gap-3">
          {/* Record strokes */}
          <div className="bg-gray-900 rounded-xl p-4 border border-gray-700 space-y-3">
            <h3 className="text-lg font-bold flex items-center gap-2">
              <Hammer className="w-5 h-5 text-blue-400" />
              {t('kioskProductionPanel.recordStrokesTitle')}
            </h3>
            <div className="flex gap-2">
              <div className="flex-1">
                <label className="block text-sm text-gray-500 dark:text-gray-400 mb-1">{t('kioskProductionPanel.strokesCount')}</label>
                <input
                  type="number"
                  className="w-full bg-gray-800 border border-gray-600 rounded-lg px-3 py-3 text-xl font-bold text-center text-white"
                  value={strokeInput}
                  onChange={e => setStrokeInput(e.target.value)}
                  placeholder="100"
                />
              </div>
              <div className="w-28">
                <label className="block text-sm text-gray-500 dark:text-gray-400 mb-1">{t('kioskProductionPanel.bad')}</label>
                <input
                  type="number"
                  className="w-full bg-gray-800 border border-gray-600 rounded-lg px-3 py-3 text-xl font-bold text-center text-white"
                  value={badInput}
                  onChange={e => setBadInput(e.target.value)}
                  placeholder="0"
                />
              </div>
            </div>
            <button
              onClick={handleRecordStrokes}
              disabled={loading || isPaused}
              className="w-full bg-blue-600 hover:bg-blue-500 disabled:bg-gray-700
                         text-white font-bold text-lg py-3 rounded-xl min-h-[52px]"
            >
              {t('kioskProductionPanel.recordStrokesBtn')}
            </button>
          </div>

          {/* Quick actions */}
          <div className="space-y-3">
            <button
              onClick={handleBadPiece}
              disabled={loading || isPaused}
              className="w-full bg-red-700 hover:bg-red-600 disabled:bg-gray-700
                         text-white font-bold text-xl py-4 rounded-xl min-h-[64px]
                         flex items-center justify-center gap-2"
            >
              <XCircle className="w-7 h-7" />
              {t('kioskProductionPanel.badPiece')}
            </button>

            {isPaused ? (
              <button
                onClick={handleResume}
                disabled={loading}
                className="w-full bg-green-600 hover:bg-green-500 disabled:bg-gray-700
                           text-white font-bold text-xl py-4 rounded-xl min-h-[64px]
                           flex items-center justify-center gap-2"
              >
                <RotateCcw className="w-7 h-7" />
                {t('kioskProductionPanel.resume')}
              </button>
            ) : (
              <button
                data-tour="kiosk-incident"
                onClick={() => setShowStopModal(true)}
                disabled={loading}
                className="w-full bg-yellow-600 hover:bg-yellow-500 disabled:bg-gray-700
                           text-white font-bold text-xl py-4 rounded-xl min-h-[64px]
                           flex items-center justify-center gap-2"
              >
                <Pause className="w-7 h-7" />
                {t('kioskProductionPanel.stop')}
              </button>
            )}

            <button
              onClick={handleFinish}
              disabled={loading}
              className="w-full bg-gray-700 hover:bg-gray-600
                         text-white font-bold text-lg py-3 rounded-xl min-h-[52px]
                         flex items-center justify-center gap-2"
            >
              <Square className="w-5 h-5" />
              {t('kioskProductionPanel.finishProduction')}
            </button>

            {/* A8: Spare check button */}
            <button
              onClick={() => setShowSpareCheck(true)}
              className="w-full bg-purple-700 hover:bg-purple-600
                         text-white font-bold text-lg py-3 rounded-xl min-h-[52px]
                         flex items-center justify-center gap-2"
            >
              <Package className="w-5 h-5" />
              {t('kioskProductionPanel.spare')}
            </button>
          </div>

          {/* A8: KioskSpareCheck modal */}
          {showSpareCheck && rs && (
            <KioskSpareCheck
              dieId={selectedOfId}
              dieName={rs.die_name || ''}
              onClose={() => setShowSpareCheck(false)}
            />
          )}
        </div>

        {/* Stops list */}
        {(rs?.stops?.length ?? 0) > 0 && (
          <div className="bg-gray-900 rounded-xl p-4 border border-gray-700">
            <h3 className="text-lg font-bold mb-2">{t('kioskProductionPanel.stops')} ({rs?.stops_count})</h3>
            <div className="space-y-1">
              {rs?.stops?.map(s => (
                <div key={s.id} className="flex items-center justify-between bg-gray-800 rounded-lg px-3 py-2 text-sm">
                  <span className="font-bold text-yellow-300">{s.stop_type}</span>
                  <span className="text-gray-300">{s.stop_reason || '-'}</span>
                  <span className="text-gray-500 dark:text-gray-400">{s.duration_minutes} min</span>
                </div>
              ))}
            </div>
          </div>
        )}

        {/* Stop modal */}
        {showStopModal && (
          <div className="fixed inset-0 bg-black/70 flex items-center justify-center z-50">
            <div className="bg-gray-900 rounded-xl p-6 border border-gray-600 w-full max-w-md">
              <h3 className="text-xl font-bold mb-4">{t('kioskProductionPanel.registerStop')}</h3>
              <div className="mb-4">
                <label className="block text-gray-300 mb-2">{t('kioskProductionPanel.type')}</label>
                {/* Pilar 2 Zero-Typing: tipo de parada desde tabla maestra master.stop_types
                    (V713b creo tabla + 5 seeds: planificada, no_planificada, cambio_operario,
                    control, averia). */}
                <MasterDataSelect
                  endpoint="stop_types"
                  value={stopType}
                  onChange={(v) => setStopType(String(v ?? ''))}
                  placeholder={t('kioskProductionPanel.selectStopType')}
                  required
                  data-testid="kiosk-stop-type-select"
                  className="w-full"
                />
              </div>
              <div className="mb-4">
                <label className="block text-gray-300 mb-2">{t('kioskProductionPanel.reason')}</label>
                {/* Pilar 2 Zero-Typing CRITICO kiosko (operario planta 8h/dia, guantes, touchscreen):
                    motivo de parada desde tabla maestra master.reject_reasons
                    (V713b creo tabla + 5 categorias seed: tooling_wear, material_defect,
                    machine_failure, operator_error, other).
                    VoiceInputField como fallback HITL si selecciona "Otro". */}
                <MasterDataSelect
                  endpoint="reject_reasons"
                  value={stopReason}
                  onChange={(v) => setStopReason(String(v ?? ''))}
                  placeholder={t('kioskProductionPanel.selectRejectReason')}
                  required
                  data-testid="reject-reason-select"
                  className="w-full mb-3"
                />
                <VoiceInputField
                  value={stopReason}
                  onChange={setStopReason}
                  language="es"
                  rows={2}
                  placeholder={t('kioskProductionPanel.describeReason')}
                  data-testid="kiosk-stop-reason-voice"
                />
              </div>
              <div className="flex gap-3">
                <button
                  onClick={handleStop}
                  disabled={loading}
                  className="flex-1 bg-yellow-600 hover:bg-yellow-500 text-white font-bold py-3 rounded-xl text-lg"
                >
                  {t('kioskProductionPanel.register')}
                </button>
                <button
                  onClick={() => setShowStopModal(false)}
                  className="flex-1 bg-gray-700 hover:bg-gray-600 text-white font-bold py-3 rounded-xl text-lg"
                >
                  {t('kioskProductionPanel.cancel')}
                </button>
              </div>
            </div>
          </div>
        )}
      </div>
    )
  }

  // ── Phase 4: Shift Report ──────────────────────────────────────

  function renderReport() {
    if (!report) {
      return (
        <div className="text-center py-12 text-gray-500 dark:text-gray-400 text-xl">
          {t('kioskProductionPanel.loadingReport')}
        </div>
      )
    }

    return (
      <div className="max-w-4xl mx-auto space-y-4 print:text-black print:bg-white">
        {/* Print button */}
        <div className="flex justify-end print:hidden">
          <button
            onClick={() => window.print()}
            className="bg-blue-600 hover:bg-blue-500 text-white font-bold py-2 px-6 rounded-lg flex items-center gap-2"
          >
            <Printer className="w-5 h-5" /> {t('kioskProductionPanel.print')}
          </button>
        </div>

        {/* Summary */}
        <div className="bg-gray-900 print:bg-white print:border rounded-xl p-6 border border-gray-700">
          <h2 className="text-2xl font-bold mb-4">{t('kioskProductionPanel.shiftReport')}</h2>
          <div className="grid grid-cols-2 gap-4 text-lg">
            <div><span className="text-gray-500 dark:text-gray-400">{t('kioskProductionPanel.of')}:</span> <span className="font-bold">{report.of_number}</span></div>
            <div><span className="text-gray-500 dark:text-gray-400">{t('kioskProductionPanel.die')}:</span> <span className="font-bold">{report.die_name}</span></div>
            <div><span className="text-gray-500 dark:text-gray-400">{t('kioskProductionPanel.machine')}:</span> <span className="font-bold">{report.machine_name}</span></div>
            <div><span className="text-gray-500 dark:text-gray-400">{t('kioskProductionPanel.shift')}:</span> <span className="font-bold">{report.shift}</span></div>
            <div><span className="text-gray-500 dark:text-gray-400">{t('kioskProductionPanel.operator')}:</span> <span className="font-bold">{report.operator_name}</span></div>
            <div><span className="text-gray-500 dark:text-gray-400">{t('kioskProductionPanel.totalTime')}:</span> <span className="font-bold">{report.total_minutes} min</span></div>
          </div>
        </div>

        {/* Counters */}
        <div className="grid grid-cols-4 gap-3">
          <ReportCard label={t('kioskProductionPanel.strokes')} value={report.total_strokes} />
          <ReportCard label={t('kioskProductionPanel.piecesOk')} value={report.good_pieces} color="text-green-400" />
          <ReportCard label={t('kioskProductionPanel.piecesNok')} value={report.bad_pieces} color="text-red-400" />
          <ReportCard label={t('kioskProductionPanel.oee')} value={`${report.oee_percent?.toFixed(1)}%`}
            color={report.oee_percent >= 75 ? 'text-green-400' : report.oee_percent >= 50 ? 'text-yellow-400' : 'text-red-400'} />
        </div>

        {/* Controls summary */}
        <div className="bg-gray-900 print:bg-white print:border rounded-xl p-4 border border-gray-700">
          <h3 className="text-lg font-bold mb-2">{t('kioskProductionPanel.controls')}</h3>
          <div className="grid grid-cols-2 gap-4">
            <div>
              <span className="text-gray-500 dark:text-gray-400">{t('kioskProductionPanel.performed')}:</span>{' '}
              <span className="font-bold text-lg">{report.controls_done}</span>
            </div>
            <div>
              <span className="text-gray-500 dark:text-gray-400">{t('kioskProductionPanel.nok')}:</span>{' '}
              <span className={`font-bold text-lg ${report.controls_nok > 0 ? 'text-red-400' : 'text-green-400'}`}>
                {report.controls_nok}
              </span>
            </div>
          </div>

          {/* Timeline */}
          {report.controls_timeline && report.controls_timeline.length > 0 && (
            <div className="mt-3">
              <h4 className="text-sm font-bold text-gray-500 dark:text-gray-400 mb-1">{t('kioskProductionPanel.timeline')}</h4>
              <div className="space-y-1 max-h-48 overflow-y-auto">
                {report.controls_timeline.map((c, i) => (
                  <div key={i} className="flex items-center justify-between text-sm bg-gray-800 print:bg-gray-100 rounded px-3 py-1">
                    <span className="text-gray-500 dark:text-gray-400">{new Date(c.measured_at).toLocaleTimeString()}</span>
                    <span className="font-bold">{c.characteristic}</span>
                    <span>{c.measured_value}</span>
                    <span className={c.result === 'OK' ? 'text-green-400' : 'text-red-400'}>{c.result}</span>
                    <span className="text-gray-600 dark:text-gray-300">@{c.stroke_number}</span>
                  </div>
                ))}
              </div>
            </div>
          )}
        </div>

        {/* Stops */}
        <div className="bg-gray-900 print:bg-white print:border rounded-xl p-4 border border-gray-700">
          <h3 className="text-lg font-bold mb-2">
            {t('kioskProductionPanel.stops')} ({report.stops_count}) — {report.stops_total_minutes} min {t('kioskProductionPanel.total')}
          </h3>
          {report.stops_detail && report.stops_detail.length > 0 ? (
            <div className="space-y-1">
              {report.stops_detail.map((s, i) => (
                <div key={i} className="flex items-center justify-between bg-gray-800 print:bg-gray-100 rounded px-3 py-2 text-sm">
                  <span className="font-bold text-yellow-300 print:text-yellow-700">{s.stop_type}</span>
                  <span>{s.stop_reason || '-'}</span>
                  <span className="text-gray-500 dark:text-gray-400">{s.duration_minutes} min</span>
                </div>
              ))}
            </div>
          ) : (
            <p className="text-gray-500 dark:text-gray-400">{t('kioskProductionPanel.noStopsRecorded')}</p>
          )}
        </div>

        {/* New run button */}
        <div className="print:hidden">
          <button
            onClick={handleReset}
            className="w-full bg-green-600 hover:bg-green-500 text-white font-bold text-xl py-4 rounded-xl"
          >
            {t('kioskProductionPanel.newProduction')}
          </button>
        </div>
      </div>
    )
  }
}

// ── Sub-components ───────────────────────────────────────────────

function CounterCard({ label, value, icon, color }: {
  label: string
  value: number | string
  icon: React.ReactNode
  color: string
}) {
  return (
    <div className="bg-gray-900 rounded-xl p-4 border border-gray-700 text-center">
      <div className={`flex items-center justify-center gap-1 ${color} mb-1`}>{icon}</div>
      <p className={`text-3xl font-black ${color}`}>{typeof value === 'number' ? value.toLocaleString() : value}</p>
      <p className="text-sm text-gray-500 dark:text-gray-400">{label}</p>
    </div>
  )
}

function ReportCard({ label, value, color = 'text-white' }: {
  label: string
  value: number | string
  color?: string
}) {
  return (
    <div className="bg-gray-900 print:bg-white print:border rounded-xl p-4 border border-gray-700 text-center">
      <p className={`text-2xl font-black ${color}`}>{typeof value === 'number' ? value.toLocaleString() : value}</p>
      <p className="text-sm text-gray-500 dark:text-gray-400">{label}</p>
    </div>
  )
}
