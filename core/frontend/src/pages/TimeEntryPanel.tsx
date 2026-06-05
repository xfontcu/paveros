/**
 * TimeEntryPanel - PaverBD (Sprint 2 - M-09)
 * Panel kiosco de Producción mejorado para uso real en planta.
 * Botones GRANDES, colores claros, timer corriendo, scan barcode, sin teclado.
 * Dark theme #c8a96e, responsive, espanol.
 */
import { useState, useEffect, useRef, useCallback, useMemo } from 'react'
import { useTranslation } from 'react-i18next'
import { normalizeApiList } from '../utils/normalizeApiList'
import {
  Clock, CheckCircle, Coffee, Wrench, Package, Settings, Users,
  BookOpen, ScanBarcode, User, Sun, Moon, Sunset, Loader2,
} from 'lucide-react'
import { useProductionTimeEntries, useProductionActiveEntry, useCreateTimeEntry } from '../hooks/useApi'
import { useAuth } from '../contexts/AuthContext'
import clsx from 'clsx'

/* ── Get activity buttons with i18n ── */
const getActivityButtons = () => [
  { type: 'Producción',      label: 'Production',     icon: Package,     bg: 'bg-green-600',  border: 'border-green-400',  hover: 'hover:bg-green-500' },
  { type: 'mecanizado',      label: 'Machining',      icon: Settings,    bg: 'bg-blue-600',   border: 'border-blue-400',   hover: 'hover:bg-blue-500' },
  { type: 'montaje',         label: 'Assembly',       icon: Wrench,      bg: 'bg-indigo-600', border: 'border-indigo-400', hover: 'hover:bg-indigo-500' },
  { type: 'Inspección',      label: 'Inspection',     icon: CheckCircle, bg: 'bg-purple-600', border: 'border-purple-400', hover: 'hover:bg-purple-500' },
  { type: 'mantenimiento',   label: 'Maintenance',    icon: Wrench,      bg: 'bg-orange-600', border: 'border-orange-400', hover: 'hover:bg-orange-500' },
  { type: 'cambio_troquel',  label: 'Die change',      icon: Settings,    bg: 'bg-yellow-600', border: 'border-yellow-400', hover: 'hover:bg-yellow-500' },
  { type: 'preparacion',     label: 'Preparation',    icon: Settings,    bg: 'bg-cyan-600',   border: 'border-cyan-400',   hover: 'hover:bg-cyan-500' },
  { type: 'limpieza',        label: 'Cleaning',       icon: CheckCircle, bg: 'bg-teal-600',   border: 'border-teal-400',   hover: 'hover:bg-teal-500' },
  { type: 'Reunión',         label: 'Meeting',        icon: Users,       bg: 'bg-pink-600',   border: 'border-pink-400',   hover: 'hover:bg-pink-500' },
  { type: 'Formación',       label: 'Training',       icon: BookOpen,    bg: 'bg-violet-600', border: 'border-violet-400', hover: 'hover:bg-violet-500' },
  { type: 'descanso',        label: 'Break',          icon: Coffee,      bg: 'bg-gray-600',   border: 'border-gray-400',   hover: 'hover:bg-gray-500' },
  { type: 'espera',          label: 'Waiting',        icon: Clock,       bg: 'bg-red-600',    border: 'border-red-400',    hover: 'hover:bg-red-500' },
]

/* ── Deteccion automatica de turno ── */
function detectShift(): { name: string; icon: typeof Sun; color: string } {
  const hour = new Date().getHours()
  if (hour >= 6 && hour < 14) return { name: 'Morning shift', icon: Sun, color: 'text-yellow-400' }
  if (hour >= 14 && hour < 22) return { name: 'Afternoon shift', icon: Sunset, color: 'text-orange-400' }
  return { name: 'Night shift', icon: Moon, color: 'text-blue-400' }
}

/* ── Formatear segundos en HH:MM:SS ── */
function fmtDuration(startIso: string): string {
  const diffMs = Date.now() - new Date(startIso).getTime()
  if (diffMs < 0) return '00:00:00'
  const totalSec = Math.floor(diffMs / 1000)
  const h = Math.floor(totalSec / 3600)
  const m = Math.floor((totalSec % 3600) / 60)
  const s = totalSec % 60
  return `${String(h).padStart(2, '0')}:${String(m).padStart(2, '0')}:${String(s).padStart(2, '0')}`
}

export default function TimeEntryPanel() {
  const { t } = useTranslation()
  const [submitting, setSubmitting] = useState(false)
  const [scanMode, setScanMode] = useState(false)
  const [scanValue, setScanValue] = useState('')
  const [timer, setTimer] = useState('00:00:00')
  const scanRef = useRef<HTMLInputElement>(null)

  const { user } = useAuth()
  const { data: entries = [], isLoading: entriesLoading, refetch: refetchEntries } = useProductionTimeEntries()
  const { data: active, isLoading: activeLoading, refetch: refetchActive } = useProductionActiveEntry()
  const createEntry = useCreateTimeEntry()

  const entryList = normalizeApiList(entries)
  const shift = detectShift()
  const ShiftIcon = shift.icon
  // getActivityButtons devuelve un literal nuevo en cada render; memoizamos
  // para que `handleScanSubmit` (useCallback abajo) tenga referencia estable.
  const activityButtons = useMemo(() => getActivityButtons(), [])

  /* ── Timer corriendo para actividad activa ── */
  useEffect(() => {
    if (!active?.start_at) return
    const iv = setInterval(() => {
      setTimer(fmtDuration(active.start_at as string))
    }, 1000)
    setTimer(fmtDuration(active.start_at as string))
    return () => clearInterval(iv)
  }, [active?.start_at])

  /* ── Fichar actividad ── */
  const handleActivity = useCallback(async (activityType: string) => {
    if (submitting) return
    setSubmitting(true)
    try {
      await createEntry.mutateAsync({ activity_type: activityType })
      refetchEntries()
      refetchActive()
    } catch {
      // Error handled by react-query
    } finally {
      setSubmitting(false)
    }
  }, [submitting, createEntry, refetchEntries, refetchActive])

  /* ── Scan barcode submit ── */
  const handleScanSubmit = useCallback(() => {
    if (!scanValue.trim()) return
    // Barcode puede ser tipo de actividad o Código de OF
    const match = activityButtons.find(
      b => b.type === scanValue.trim().toLowerCase() || b.label.toLowerCase() === scanValue.trim().toLowerCase()
    )
    if (match) {
      handleActivity(match.type)
    }
    setScanValue('')
    setScanMode(false)
  }, [scanValue, handleActivity, activityButtons])

  /* ── Auto-focus en modo scan ── */
  useEffect(() => {
    if (scanMode && scanRef.current) {
      scanRef.current.focus()
    }
  }, [scanMode])

  if (entriesLoading && activeLoading) {
    return (
      <div className="flex flex-col items-center justify-center min-h-[60vh] gap-4">
        <Loader2 size={40} className="animate-spin text-[#c8a96e]" />
        <p className="text-gray-500 dark:text-gray-400 text-lg">{t('timeEntry.loading')}</p>
      </div>
    )
  }

  return (
    <div className="space-y-5 max-w-4xl mx-auto">
      {/* ── Header: Operario + Turno ── */}
      <div className="bg-gray-800/60 rounded-2xl border border-gray-700/50 p-5 flex flex-col sm:flex-row items-center justify-between gap-4">
        <div className="flex items-center gap-4">
          <div className="w-16 h-16 bg-[#c8a96e]/20 rounded-full flex items-center justify-center">
            <User size={36} className="text-[#c8a96e]" />
          </div>
          <div>
            <h1 className="text-3xl font-bold text-gray-100">
              {user?.full_name || 'Operario'}
            </h1>
            <div className="flex items-center gap-2 mt-1">
              <ShiftIcon size={18} className={shift.color} />
              <span className="text-sm font-medium text-gray-500 dark:text-gray-400">{shift.name}</span>
              <span className="text-xs text-gray-600 ml-2">
                {new Date().toLocaleDateString('es-ES', { weekday: 'long', day: 'numeric', month: 'long' })}
              </span>
            </div>
          </div>
        </div>
        <div className="flex items-center gap-3">
          <button
            onClick={() => setScanMode(!scanMode)}
            className={clsx(
              'flex items-center gap-2 px-5 py-3 rounded-xl font-semibold text-lg transition-all',
              scanMode
                ? 'bg-[#c8a96e] text-gray-900'
                : 'bg-gray-700 text-gray-300 hover:bg-gray-600'
            )}
          >
            <ScanBarcode size={24} />
            <span className="hidden sm:inline">{t('timeEntry.scan')}</span>
          </button>
        </div>
      </div>

      {/* ── Scanner input (oculto hasta activar) ── */}
      {scanMode && (
        <div className="bg-[#c8a96e]/10 border-2 border-[#c8a96e] rounded-2xl p-5">
          <p className="text-sm text-[#c8a96e] font-semibold mb-3">
            {t('timeEntry.scanBarcode')}
          </p>
          <div className="flex gap-3">
            <input
              ref={scanRef}
              type="text"
              value={scanValue}
              onChange={e => setScanValue(e.target.value)}
              onKeyDown={e => { if (e.key === 'Enter') handleScanSubmit() }}
              className="flex-1 bg-gray-900 border border-gray-600 rounded-xl px-5 py-4 text-2xl text-gray-100 focus:border-[#c8a96e] focus:outline-none"
              placeholder={t('timeEntry.scanCodePlaceholder')}
              autoComplete="off"
            />
            <button
              onClick={handleScanSubmit}
              className="px-6 py-4 bg-[#c8a96e] text-gray-900 font-bold text-lg rounded-xl hover:bg-[#b89a5e] transition-colors"
            >
              OK
            </button>
          </div>
        </div>
      )}

      {/* ── Actividad en curso (destacada) ── */}
      {active && (
        <div className="bg-green-900/30 border-3 border-green-500 rounded-2xl p-6 shadow-lg shadow-green-900/20">
          <div className="flex items-center gap-2 mb-3">
            <div className="w-3 h-3 bg-green-500 rounded-full animate-pulse" />
            <span className="text-sm font-bold text-green-400 uppercase tracking-wide">{t('timeEntry.ongoing')}</span>
          </div>
          <div className="flex flex-col sm:flex-row items-start sm:items-center justify-between gap-4">
            <div>
              <p className="text-2xl sm:text-3xl font-bold text-gray-100 capitalize">
                {(active.activity_type as string)?.replace(/_/g, ' ')}
              </p>
              {active.activity_description && (
                <p className="text-base text-gray-500 dark:text-gray-400 mt-1">{active.activity_description as string}</p>
              )}
              {active.workcenter_name && (
                <p className="text-sm text-gray-600 dark:text-gray-300 mt-1">WC: {active.workcenter_name as string}</p>
              )}
            </div>
            <div className="text-right">
              <p className="text-4xl sm:text-5xl font-mono font-bold text-[#c8a96e]">
                {timer}
              </p>
              <p className="text-sm text-gray-600 dark:text-gray-300 mt-1">
                {t('timeEntry.since')} {active.start_at
                  ? new Date(active.start_at as string).toLocaleTimeString('es-ES', { hour: '2-digit', minute: '2-digit' })
                  : '-'}
              </p>
            </div>
          </div>
        </div>
      )}

      {/* ── Botones de actividad (GRANDES) ── */}
      <div className="bg-gray-800/50 rounded-2xl border border-gray-700/50 p-5">
        <h2 className="text-base font-semibold text-gray-500 dark:text-gray-400 mb-4">{t('timeEntry.selectActivity')}</h2>
        <div className="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-4 gap-3">
          {activityButtons.map(btn => {
            const isActive = active && (active.activity_type as string) === btn.type
            const Icon = btn.icon
            return (
              <button
                key={btn.type}
                onClick={() => handleActivity(btn.type)}
                disabled={submitting}
                className={clsx(
                  'flex flex-col items-center justify-center gap-3 rounded-2xl text-white font-bold transition-all',
                  'min-h-[80px] text-xl sm:text-2xl p-4',
                  btn.bg, btn.hover,
                  isActive && `ring-4 ring-green-400 border-2 ${btn.border} scale-[0.97] shadow-lg shadow-green-900/30`,
                  submitting && 'opacity-50 cursor-not-allowed',
                )}
              >
                <Icon size={32} />
                <span className="leading-tight text-center">{btn.label}</span>
                {isActive && (
                  <span className="text-xs bg-green-500/30 text-green-300 px-3 py-0.5 rounded-full font-medium">
                    {t('timeEntry.ongoing')}
                  </span>
                )}
              </button>
            )
          })}
        </div>
        <p className="text-sm text-gray-600 mt-4 text-center">
          {t('timeEntry.autoClose')}
        </p>
      </div>

      {/* ── Historial de hoy ── */}
      <div className="bg-gray-800/50 rounded-2xl border border-gray-700/50 p-5">
        <h2 className="text-base font-semibold text-gray-500 dark:text-gray-400 mb-3">{t('timeEntry.todaysRecords')}</h2>
        {entryList.length === 0 ? (
          <p className="text-base text-gray-600 dark:text-gray-300 text-center py-8">{t('timeEntry.noRecords')}</p>
        ) : (
          <div className="space-y-2">
            {entryList.map((e: Record<string, unknown>) => (
              <div key={e.id as string} className={clsx(
                'flex items-center justify-between p-4 rounded-xl',
                (e.en_curso as number) === 1
                  ? 'bg-green-900/20 border-2 border-green-600/40'
                  : 'bg-gray-900/50 border border-gray-800',
              )}>
                <div className="min-w-0 flex-1">
                  <div className="flex items-center gap-3">
                    <span className="text-base font-semibold text-gray-200 capitalize">
                      {(e.activity_type as string)?.replace(/_/g, ' ')}
                    </span>
                    {(e.en_curso as number) === 1 && (
                      <span className="text-xs bg-green-600/30 text-green-400 px-2 py-0.5 rounded-full font-bold">
                        {t('timeEntry.ongoing')}
                      </span>
                    )}
                    {(e.auto_closed as number) === 1 && (
                      <span className="text-[10px] text-gray-600">auto</span>
                    )}
                  </div>
                  {(e.po_number as string) && (
                    <p className="text-sm text-gray-600 dark:text-gray-300 mt-0.5">OP: {String(e.po_number)}</p>
                  )}
                </div>
                <div className="text-right flex-shrink-0 ml-3">
                  <p className="text-base font-semibold text-gray-300">
                    {e.duration_minutes as number} min
                  </p>
                  <p className="text-xs text-gray-600">
                    {e.start_at
                      ? new Date(e.start_at as string).toLocaleTimeString('es-ES', { hour: '2-digit', minute: '2-digit' })
                      : ''}
                    {e.end_at
                      ? ` - ${new Date(e.end_at as string).toLocaleTimeString('es-ES', { hour: '2-digit', minute: '2-digit' })}`
                      : ''}
                  </p>
                </div>
              </div>
            ))}
          </div>
        )}
      </div>
    </div>
  )
}
