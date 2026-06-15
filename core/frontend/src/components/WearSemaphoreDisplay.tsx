/**
 * WearSemaphoreDisplay — Tarjeta semáforo de desgaste de troquel
 *
 * Consume GET /dies/{dieId}/wear-semaphore via useDieWearSemaphore.
 * Manejo 404/SIN_DATO: muestra aviso neutral (gris), nunca error rojo al usuario.
 *
 * Props: dieId (UUID string del troquel)
 */
import { useTranslation } from 'react-i18next'
import { AlertTriangle, Scissors, Activity, Package, Zap } from 'lucide-react'
import LEDIndicator from './LEDIndicator'
import { useDieWearSemaphore } from '../hooks/useDiesApi'
import type { WearSemaforoColor } from '../api/dies/types'

// ── Helpers ──────────────────────────────────────────────────────────────────

/** Convierte el semáforo backend (VERDE/AMARILLO/ROJO/SIN_DATO) al color que
 *  entiende LEDIndicator (green/yellow/red/off). */
function semaforoToLed(s: WearSemaforoColor): string {
  switch (s) {
    case 'VERDE':   return 'green'
    case 'AMARILLO': return 'yellow'
    case 'ROJO':    return 'red'
    default:        return 'off'
  }
}

/** Color de texto para el badge del semáforo. */
function semaforoBadgeClass(s: WearSemaforoColor): string {
  switch (s) {
    case 'VERDE':    return 'bg-green-100 text-green-800'
    case 'AMARILLO': return 'bg-yellow-100 text-yellow-800'
    case 'ROJO':     return 'bg-red-100 text-red-800'
    default:         return 'bg-gray-100 text-gray-600'
  }
}

/** Barra de progreso con color según valor. */
function ProgressBar({ pct, colorClass }: { pct: number; colorClass: string }) {
  const clamped = Math.min(100, Math.max(0, pct))
  return (
    <div className="w-full bg-gray-200 rounded-full h-2 overflow-hidden">
      <div
        className={`h-2 rounded-full transition-all ${colorClass}`}
        style={{ width: `${clamped}%` }}
      />
    </div>
  )
}

// ── Component ─────────────────────────────────────────────────────────────────

interface WearSemaphoreDisplayProps {
  dieId: string
}

export default function WearSemaphoreDisplay({ dieId }: WearSemaphoreDisplayProps) {
  const { t } = useTranslation()
  const { data, isLoading, isError } = useDieWearSemaphore(dieId)

  // ── Loading ──────────────────────────────────────────────────────────────
  if (isLoading) {
    return (
      <div className="animate-pulse space-y-3 p-4 bg-white rounded-xl border border-gray-100 shadow-sm">
        <div className="h-5 w-1/3 bg-gray-200 rounded" />
        <div className="h-16 bg-gray-100 rounded-lg" />
        <div className="h-3 w-2/3 bg-gray-200 rounded" />
      </div>
    )
  }

  // ── Error de red (no 404, eso ya se captura en el hook) ──────────────────
  if (isError) {
    return (
      <div className="flex items-center gap-3 p-4 bg-orange-50 border border-orange-200 rounded-xl text-sm text-orange-700">
        <AlertTriangle size={18} className="flex-shrink-0" />
        <span>{t('wearSemaphore.errorLoading', 'No se pudo cargar el semáforo de desgaste.')}</span>
      </div>
    )
  }

  // ── Sin datos (404 → null, o semaforo='SIN_DATO') ────────────────────────
  if (!data || data.semaforo === 'SIN_DATO') {
    return (
      <div className="flex items-center gap-3 p-4 bg-gray-50 border border-gray-200 rounded-xl text-sm text-gray-500">
        <Activity size={18} className="flex-shrink-0 text-gray-400" />
        <div>
          <p className="font-medium text-gray-600">
            {t('wearSemaphore.noData', 'Sin datos de desgaste')}
          </p>
          <p className="text-xs text-gray-400 mt-0.5">
            {t('wearSemaphore.noDataHint', 'Los índices se calculan cuando el troquel registra golpes y componentes instalados.')}
          </p>
        </div>
      </div>
    )
  }

  // ── Datos disponibles ────────────────────────────────────────────────────
  const {
    semaforo,
    semaforo_mensaje,
    life_index_pct,
    life_remaining_pct,
    total_sharpens,
    max_sharpens,
    components_installed,
    cmm_alert_count,
    total_hits,
    hits_since_sharpen,
    ultimo_afilado,
    avg_component_health,
  } = data

  const ledColor = semaforoToLed(semaforo)
  const badgeClass = semaforoBadgeClass(semaforo)

  // Color de la barra de vida consumida
  const lifeBarColor =
    semaforo === 'ROJO' ? 'bg-red-500' :
    semaforo === 'AMARILLO' ? 'bg-yellow-400' :
    'bg-green-500'

  return (
    <div className="bg-white rounded-xl border border-gray-100 shadow-sm overflow-hidden">
      {/* Header */}
      <div className="flex items-center justify-between px-4 py-3 border-b border-gray-100 bg-gray-50">
        <h3 className="text-sm font-semibold text-gray-700 flex items-center gap-2">
          <Activity size={16} className="text-paver-blue" />
          {t('wearSemaphore.title', 'Semáforo de Desgaste')}
        </h3>
        <span className={`text-xs font-bold px-2 py-0.5 rounded-full ${badgeClass}`}>
          {semaforo}
        </span>
      </div>

      <div className="p-4 space-y-4">
        {/* Semáforo + mensaje principal */}
        <div className="flex items-start gap-4">
          <div className="flex-shrink-0">
            <LEDIndicator
              color={ledColor}
              pattern={semaforo === 'ROJO' ? 'blink' : 'solid'}
              size="md"
              showLabel={false}
            />
          </div>
          <div className="flex-1 min-w-0">
            <p className="text-sm font-medium text-gray-800 leading-snug">
              {semaforo_mensaje}
            </p>
            {ultimo_afilado && (
              <p className="text-xs text-gray-500 mt-1">
                {t('wearSemaphore.lastSharpen', 'Último afilado')}:{' '}
                {new Date(ultimo_afilado).toLocaleDateString('es-ES')}
              </p>
            )}
          </div>
        </div>

        {/* Barra vida consumida / restante */}
        {life_index_pct != null && (
          <div className="space-y-1">
            <div className="flex justify-between text-xs text-gray-600">
              <span>{t('wearSemaphore.lifeConsumed', 'Vida consumida')}</span>
              <span className="font-mono font-semibold">
                {life_index_pct.toFixed(1)}%
                {life_remaining_pct != null && (
                  <span className="text-gray-400 font-normal">
                    {' '}({life_remaining_pct.toFixed(1)}% {t('wearSemaphore.remaining', 'restante')})
                  </span>
                )}
              </span>
            </div>
            <ProgressBar pct={life_index_pct} colorClass={lifeBarColor} />
          </div>
        )}

        {/* Métricas secundarias en grid */}
        <div className="grid grid-cols-2 sm:grid-cols-3 gap-3 text-xs">
          {/* Afilados */}
          <div className="flex items-start gap-1.5 p-2 bg-gray-50 rounded-lg">
            <Scissors size={13} className="text-gray-500 mt-0.5 flex-shrink-0" />
            <div>
              <p className="text-gray-500">{t('wearSemaphore.sharpens', 'Afilados')}</p>
              <p className="font-semibold text-gray-800">
                {total_sharpens ?? '—'}
                {max_sharpens != null && (
                  <span className="text-gray-400 font-normal"> / {max_sharpens}</span>
                )}
              </p>
            </div>
          </div>

          {/* Componentes instalados */}
          <div className="flex items-start gap-1.5 p-2 bg-gray-50 rounded-lg">
            <Package size={13} className="text-gray-500 mt-0.5 flex-shrink-0" />
            <div>
              <p className="text-gray-500">{t('wearSemaphore.components', 'Componentes')}</p>
              <p className="font-semibold text-gray-800">{components_installed ?? '—'}</p>
            </div>
          </div>

          {/* Golpes totales */}
          {total_hits != null && (
            <div className="flex items-start gap-1.5 p-2 bg-gray-50 rounded-lg">
              <Zap size={13} className="text-gray-500 mt-0.5 flex-shrink-0" />
              <div>
                <p className="text-gray-500">{t('wearSemaphore.totalHits', 'Golpes totales')}</p>
                <p className="font-semibold text-gray-800">
                  {Number(total_hits).toLocaleString()}
                  {hits_since_sharpen != null && (
                    <span className="block text-gray-400 font-normal">
                      +{Number(hits_since_sharpen).toLocaleString()} {t('wearSemaphore.sinceLastSharpen', 'desde afilado')}
                    </span>
                  )}
                </p>
              </div>
            </div>
          )}

          {/* Salud media componentes */}
          {avg_component_health != null && (
            <div className="flex items-start gap-1.5 p-2 bg-gray-50 rounded-lg col-span-2 sm:col-span-1">
              <Activity size={13} className="text-gray-500 mt-0.5 flex-shrink-0" />
              <div>
                <p className="text-gray-500">{t('wearSemaphore.avgHealth', 'Salud media componentes')}</p>
                <p className="font-semibold text-gray-800">{avg_component_health.toFixed(1)}%</p>
              </div>
            </div>
          )}
        </div>

        {/* Alerta CMM */}
        {cmm_alert_count != null && cmm_alert_count > 0 && (
          <div className="flex items-center gap-2 px-3 py-2 bg-red-50 border border-red-200 rounded-lg text-xs text-red-700">
            <AlertTriangle size={14} className="flex-shrink-0" />
            <span>
              <strong>{cmm_alert_count}</strong>{' '}
              {t('wearSemaphore.cmmAlerts', 'alerta(s) CMM activa(s) en este troquel')}
            </span>
          </div>
        )}
      </div>
    </div>
  )
}
