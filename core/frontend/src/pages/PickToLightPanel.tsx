/**
 * PickToLightPanel — Picking guiado por luz LED
 * Sprint 2 — PaverBD
 *
 * Lista órdenes de picking pendientes/activas.
 * Al confirmar un pick: actualiza la BD y apaga la baliza LED del hueco.
 *
 * Diseño kiosco: letras grandes, touch-friendly.
 */
import { useState, useCallback } from 'react'
import { PackageOpen, CheckCircle, Loader2, AlertTriangle, RefreshCw, Zap } from 'lucide-react'
import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query'
import { getErrorMessage } from '../services/api'
import { visualManagement } from '../services/api'
import { logger } from '../utils/logger'

// ── Tipos ────────────────────────────────────────────────────────────────────

interface PickOrder {
  id: string
  order_number: string
  material_code: string
  material_name: string
  quantity: number
  unit: string
  location_code: string
  led_device_id: string | null
  status: 'pending' | 'active' | 'confirmed' | 'cancelled'
  requested_at: string
  confirmed_at?: string | null
}

// ── Tarjeta de orden ─────────────────────────────────────────────────────────

function PickOrderCard({
  order,
  onConfirm,
  isConfirming,
}: {
  order: PickOrder
  onConfirm: (orderId: string, deviceId: string | null) => void
  isConfirming: boolean
}) {
  const isActive = order.status === 'active'
  const isConfirmed = order.status === 'confirmed'

  return (
    <div
      className={`rounded-2xl border-2 p-5 flex flex-col gap-4 transition-all ${
        isConfirmed
          ? 'border-green-700 bg-green-900/20 opacity-70'
          : isActive
          ? 'border-yellow-500 bg-yellow-900/20 shadow-[0_0_16px_2px_rgba(250,204,21,0.2)]'
          : 'border-gray-700 bg-gray-900'
      }`}
    >
      {/* Cabecera */}
      <div className="flex items-start justify-between">
        <div>
          <p className="text-white font-black text-xl uppercase tracking-wide">
            {order.order_number}
          </p>
          <p className="text-gray-500 dark:text-gray-400 text-sm">{order.material_code}</p>
        </div>
        <span
          className={`text-xs px-3 py-1.5 rounded-full font-bold uppercase ${
            isConfirmed
              ? 'bg-green-900 text-green-400'
              : isActive
              ? 'bg-yellow-900 text-yellow-300'
              : 'bg-gray-800 text-gray-500 dark:text-gray-400'
          }`}
        >
          {order.status === 'pending'   ? 'PENDIENTE' :
           order.status === 'active'    ? 'ACTIVO'    :
           order.status === 'confirmed' ? 'CONFIRMADO': 'CANCELADO'}
        </span>
      </div>

      {/* Detalle material */}
      <div className="bg-gray-800/60 rounded-xl p-3">
        <p className="text-white font-bold text-lg">{order.material_name}</p>
        <div className="flex gap-6 mt-2">
          <div>
            <p className="text-gray-600 dark:text-gray-300 text-xs uppercase">CANTIDAD</p>
            <p className="text-yellow-400 font-black text-2xl">
              {order.quantity} <span className="text-sm text-gray-500 dark:text-gray-400">{order.unit}</span>
            </p>
          </div>
          <div>
            <p className="text-gray-600 dark:text-gray-300 text-xs uppercase">UBICACIÓN</p>
            <p className="text-blue-400 font-black text-2xl font-mono">{order.location_code}</p>
          </div>
        </div>
      </div>

      {/* Botón confirmar pick */}
      {!isConfirmed && (
        <button
          onClick={() => onConfirm(order.id, order.led_device_id)}
          disabled={isConfirming || order.status === 'cancelled'}
          className="bg-green-600 hover:bg-green-500 disabled:bg-gray-700 disabled:text-gray-500
                     text-white text-xl font-black uppercase tracking-widest
                     py-4 rounded-xl transition-all active:scale-95
                     flex items-center justify-center gap-3"
        >
          {isConfirming ? (
            <><Loader2 className="w-6 h-6 animate-spin" />CONFIRMANDO…</>
          ) : (
            <><CheckCircle className="w-6 h-6" />CONFIRMAR PICK</>
          )}
        </button>
      )}

      {isConfirmed && order.confirmed_at && (
        <p className="text-green-500 text-sm text-center font-mono">
          CONFIRMADO: {new Date(order.confirmed_at).toLocaleTimeString('es-ES')}
        </p>
      )}
    </div>
  )
}

// ── Panel Principal ──────────────────────────────────────────────────────────

export default function PickToLightPanel() {
  const queryClient = useQueryClient()
  const [confirmingId, setConfirmingId] = useState<string | null>(null)
  const [error, setError] = useState('')
  const [statusFilter, setStatusFilter] = useState<'all' | 'pending' | 'active'>('active')

  // Cargar órdenes de picking
  const {
    data: orders = [],
    isLoading,
    isError,
    error: fetchError,
    refetch,
    isRefetching,
  } = useQuery<PickOrder[]>({
    queryKey: ['pick-to-light', 'orders', statusFilter],
    queryFn: () =>
      fetch(
        `/api/v1/production-kiosk/pick-orders?${statusFilter !== 'all' ? `status=${statusFilter}` : ''}`,
        { credentials: 'include' }
      ).then(r => r.json()).then(d => Array.isArray(d) ? d : (d.items ?? [])),
    refetchInterval: 5_000,
    staleTime: 2_000,
  })

  // Mutation: confirmar pick + apagar baliza LED
  const confirmMutation = useMutation<unknown, Error, { orderId: string; deviceId: string | null }>({
    mutationFn: async ({ orderId, deviceId }) => {
      // 1. Confirmar pick en BD
      const res = await fetch(`/api/v1/production-kiosk/pick-orders/${orderId}/confirm`, {
        method: 'POST',
        credentials: 'include',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ confirmed: true }),
      })
      if (!res.ok) {
        const data = await res.json().catch(() => ({}))
        throw new Error(data.detail ?? 'Error al confirmar pick')
      }

      // 2. Apagar baliza LED si tiene asignada
      if (deviceId) {
        await visualManagement.publishLEDCommand({
          device_id: deviceId,
          color: 'off',
          pattern: 'solid',
        }).catch(err => {
          // No bloquear el pick por fallo en LED
          logger.warn('[PickToLight] LED apagado falló:', err)
        })
      }

      return await res.json()
    },
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['pick-to-light'] })
      setConfirmingId(null)
      setError('')
    },
    onError: (err) => {
      setConfirmingId(null)
      setError(getErrorMessage(err))
    },
  })

  const handleConfirm = useCallback((orderId: string, deviceId: string | null) => {
    setConfirmingId(orderId)
    setError('')
    confirmMutation.mutate({ orderId, deviceId })
  }, [confirmMutation])

  const pending = orders.filter(o => o.status === 'pending').length
  const active  = orders.filter(o => o.status === 'active').length

  return (
    <div className="min-h-screen bg-gray-950 text-white flex flex-col p-4 gap-6">

      {/* Cabecera */}
      <header className="flex items-center justify-between border-b border-gray-700 pb-4">
        <div className="flex items-center gap-4">
          <PackageOpen className="w-9 h-9 text-blue-400" />
          <div>
            <h1 className="text-3xl font-black uppercase tracking-widest text-white">
              PICK TO LIGHT
            </h1>
            <p className="text-gray-500 dark:text-gray-400 text-sm uppercase tracking-wide">
              Picking guiado por baliza LED
            </p>
          </div>
        </div>

        <button
          onClick={() => refetch()}
          disabled={isRefetching}
          className="bg-gray-800 hover:bg-gray-700 text-gray-300 px-4 py-2 rounded-xl
                     flex items-center gap-2 text-sm font-bold uppercase"
        >
          <RefreshCw className={`w-4 h-4 ${isRefetching ? 'animate-spin' : ''}`} />
          ACTUALIZAR
        </button>
      </header>

      {/* KPIs rápidos */}
      <div className="grid grid-cols-2 gap-4">
        <div className="bg-yellow-900/30 border border-yellow-700 rounded-xl p-4 text-center">
          <p className="text-yellow-500 text-xs uppercase font-bold">ACTIVOS</p>
          <p className="text-yellow-400 text-4xl font-black">{active}</p>
        </div>
        <div className="bg-gray-800 border border-gray-700 rounded-xl p-4 text-center">
          <p className="text-gray-500 dark:text-gray-400 text-xs uppercase font-bold">PENDIENTES</p>
          <p className="text-gray-300 text-4xl font-black">{pending}</p>
        </div>
      </div>

      {/* Filtro estado */}
      <div className="flex gap-2">
        {(['active', 'pending', 'all'] as const).map(f => (
          <button
            key={f}
            onClick={() => setStatusFilter(f)}
            className={`px-4 py-2 rounded-xl text-sm font-bold uppercase transition-all ${
              statusFilter === f
                ? 'bg-blue-600 text-white'
                : 'bg-gray-800 text-gray-500 dark:text-gray-400 hover:bg-gray-700'
            }`}
          >
            {f === 'active' ? 'ACTIVOS' : f === 'pending' ? 'PENDIENTES' : 'TODOS'}
          </button>
        ))}
      </div>

      {/* Error */}
      {error && (
        <div className="bg-red-900/50 border border-red-600 rounded-xl p-4 flex items-center gap-3">
          <AlertTriangle className="w-5 h-5 text-red-400 flex-shrink-0" />
          <span className="text-red-300 font-bold">{error}</span>
        </div>
      )}

      {/* Lista órdenes */}
      {isLoading && (
        <div className="flex-1 flex items-center justify-center">
          <Loader2 className="w-12 h-12 animate-spin text-blue-400" />
        </div>
      )}

      {isError && (
        <div className="bg-red-900/40 border border-red-600 rounded-xl p-4 flex items-center gap-3">
          <AlertTriangle className="w-5 h-5 text-red-400" />
          <span className="text-red-300">{getErrorMessage(fetchError)}</span>
        </div>
      )}

      {!isLoading && !isError && orders.length === 0 && (
        <div className="flex-1 flex flex-col items-center justify-center text-center gap-4">
          <Zap className="w-16 h-16 text-gray-700" />
          <p className="text-gray-600 dark:text-gray-300 text-2xl font-bold uppercase">SIN ÓRDENES</p>
          <p className="text-gray-600 text-sm">No hay órdenes de picking en este estado.</p>
        </div>
      )}

      {!isLoading && orders.length > 0 && (
        <div className="grid grid-cols-1 md:grid-cols-2 xl:grid-cols-3 gap-4">
          {orders.map(order => (
            <PickOrderCard
              key={order.id}
              order={order}
              onConfirm={handleConfirm}
              isConfirming={confirmingId === order.id && confirmMutation.isPending}
            />
          ))}
        </div>
      )}
    </div>
  )
}
