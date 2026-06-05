/**
 * LEDStatusPanel — Estado de balizas LED en tiempo real
 * Sprint 2 — PaverBD
 *
 * Grid de dispositivos con:
 *  - Color actual (visualización SVG semáforo via LEDIndicator)
 *  - Botones para enviar comando manual (test color)
 *  - Refresco automático cada 3s
 */
import { useState } from 'react'
import { RefreshCw, Zap, Loader2, AlertTriangle } from 'lucide-react'
import { useLEDDevices, usePublishLEDCommand } from '../hooks/useLEDStatus'
import type { LEDDevice } from '../hooks/useLEDStatus'
import LEDIndicator from '../components/LEDIndicator'
import { getErrorMessage } from '../services/api'

// Colores disponibles para prueba manual
const TEST_COLORS = ['red', 'yellow', 'green', 'blue', 'white', 'off'] as const
type TestColor = typeof TEST_COLORS[number]

const COLOR_BUTTON_CLASSES: Record<TestColor, string> = {
  red:    'bg-red-600 hover:bg-red-500 text-white',
  yellow: 'bg-yellow-500 hover:bg-yellow-400 text-black',
  green:  'bg-green-600 hover:bg-green-500 text-white',
  blue:   'bg-blue-600 hover:bg-blue-500 text-white',
  white:  'bg-gray-100 hover:bg-white text-black',
  off:    'bg-gray-700 hover:bg-gray-600 text-gray-200',
}

// ── Tarjeta de dispositivo ───────────────────────────────────────────────────

function LEDDeviceCard({ device }: { device: LEDDevice }) {
  const [activeColor, setActiveColor] = useState<TestColor | null>(null)
  const publishCmd = usePublishLEDCommand()

  const handleTest = (color: TestColor) => {
    setActiveColor(color)
    publishCmd.mutate(
      {
        device_id: device.id,
        color,
        pattern: 'solid',
        duration_ms: 5000,  // 5 segundos de prueba
      },
      {
        onSettled: () => setActiveColor(null),
      },
    )
  }

  const currentColor = device.current_color ?? 'off'
  const currentPattern = device.current_pattern ?? 'solid'

  return (
    <div className="bg-gray-900 border border-gray-700 rounded-2xl p-5 flex flex-col gap-4">
      {/* Cabecera tarjeta */}
      <div className="flex items-center justify-between">
        <div>
          <p className="text-white font-bold text-lg uppercase tracking-wide">
            {device.device_name ?? device.device_code}
          </p>
          {device.machine_name && (
            <p className="text-gray-500 dark:text-gray-400 text-sm">{device.machine_name}</p>
          )}
        </div>
        <span
          className={`text-xs px-2 py-1 rounded-full font-bold uppercase ${
            device.is_active ? 'bg-green-900 text-green-400' : 'bg-gray-800 text-gray-600 dark:text-gray-300'
          }`}
        >
          {device.is_active ? 'ACTIVA' : 'INACTIVA'}
        </span>
      </div>

      {/* Visualización baliza */}
      <div className="flex justify-center">
        <LEDIndicator
          color={currentColor}
          pattern={currentPattern}
          label={currentColor.toUpperCase()}
          size="lg"
        />
      </div>

      {/* Último comando */}
      {device.last_command_at && (
        <p className="text-gray-600 text-xs text-center font-mono">
          Último cmd: {new Date(device.last_command_at).toLocaleTimeString('es-ES')}
        </p>
      )}

      {/* Botones de test */}
      <div>
        <p className="text-gray-600 dark:text-gray-300 text-xs uppercase mb-2">TEST MANUAL</p>
        <div className="flex flex-wrap gap-2">
          {TEST_COLORS.map(color => (
            <button
              key={color}
              onClick={() => handleTest(color)}
              disabled={publishCmd.isPending}
              className={`px-3 py-1.5 rounded-lg text-xs font-bold uppercase transition-all
                         active:scale-95 disabled:opacity-50 ${COLOR_BUTTON_CLASSES[color]}`}
            >
              {activeColor === color && publishCmd.isPending ? (
                <Loader2 className="w-3 h-3 animate-spin inline" />
              ) : color}
            </button>
          ))}
        </div>
        {publishCmd.isError && (
          <p className="text-red-400 text-xs mt-1">{getErrorMessage(publishCmd.error)}</p>
        )}
      </div>
    </div>
  )
}

// ── Panel Principal ──────────────────────────────────────────────────────────

export default function LEDStatusPanel() {
  const [filterMachine, setFilterMachine] = useState('')

  const {
    data: devices = [],
    isLoading,
    isError,
    error,
    refetch,
    isRefetching,
  } = useLEDDevices(filterMachine ? { machine_id: filterMachine } : undefined)

  return (
    <div className="min-h-screen bg-gray-950 text-white flex flex-col p-4 gap-6">

      {/* Cabecera */}
      <header className="flex items-center justify-between border-b border-gray-700 pb-4">
        <div className="flex items-center gap-4">
          <Zap className="w-9 h-9 text-yellow-400" />
          <div>
            <h1 className="text-3xl font-black uppercase tracking-widest text-white">
              ESTADO BALIZAS LED
            </h1>
            <p className="text-gray-500 dark:text-gray-400 text-sm uppercase tracking-wide">
              Visual Management — Refresco cada 3s
            </p>
          </div>
        </div>

        <button
          onClick={() => refetch()}
          disabled={isRefetching}
          className="bg-gray-800 hover:bg-gray-700 text-gray-300 px-4 py-2 rounded-xl
                     flex items-center gap-2 text-sm font-bold uppercase transition-all"
        >
          <RefreshCw className={`w-4 h-4 ${isRefetching ? 'animate-spin' : ''}`} />
          ACTUALIZAR
        </button>
      </header>

      {/* Filtro por máquina */}
      <div className="flex gap-4 items-center">
        <label className="text-gray-500 dark:text-gray-400 text-sm uppercase font-bold">MÁQUINA:</label>
        <input
          type="text"
          value={filterMachine}
          onChange={e => setFilterMachine(e.target.value)}
          placeholder="Filtrar por ID de máquina…"
          className="bg-gray-800 border border-gray-600 text-white rounded-xl px-4 py-2
                     text-sm focus:border-blue-500 focus:outline-none w-64"
        />
        {filterMachine && (
          <button
            onClick={() => setFilterMachine('')}
            className="text-gray-500 dark:text-gray-400 hover:text-white text-sm"
          >
            LIMPIAR
          </button>
        )}
        <span className="text-gray-600 text-sm ml-auto">
          {devices.length} {devices.length === 1 ? 'dispositivo' : 'dispositivos'}
        </span>
      </div>

      {/* Estados */}
      {isLoading && (
        <div className="flex-1 flex items-center justify-center">
          <div className="flex flex-col items-center gap-4">
            <Loader2 className="w-12 h-12 animate-spin text-blue-400" />
            <p className="text-gray-500 dark:text-gray-400 uppercase text-lg">CARGANDO BALIZAS…</p>
          </div>
        </div>
      )}

      {isError && (
        <div className="bg-red-900/40 border border-red-600 rounded-xl p-6 flex items-center gap-3">
          <AlertTriangle className="w-6 h-6 text-red-400 flex-shrink-0" />
          <div>
            <p className="text-red-300 font-bold uppercase">ERROR AL CARGAR BALIZAS</p>
            <p className="text-red-400 text-sm">{getErrorMessage(error)}</p>
          </div>
        </div>
      )}

      {!isLoading && !isError && devices.length === 0 && (
        <div className="flex-1 flex items-center justify-center text-center">
          <div>
            <Zap className="w-16 h-16 text-gray-700 mx-auto mb-4" />
            <p className="text-gray-600 dark:text-gray-300 text-xl uppercase font-bold">SIN BALIZAS REGISTRADAS</p>
            <p className="text-gray-600 text-sm mt-2">
              Configure dispositivos LED en la base de datos.
            </p>
          </div>
        </div>
      )}

      {/* Grid de dispositivos */}
      {!isLoading && devices.length > 0 && (
        <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4 gap-4">
          {devices.map(device => (
            <LEDDeviceCard key={device.id} device={device} />
          ))}
        </div>
      )}
    </div>
  )
}
