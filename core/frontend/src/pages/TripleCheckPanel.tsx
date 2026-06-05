/**
 * TripleCheckPanel — Panel Pre-Arranque Triple Check
 * Sprint 2 — PaverBD
 *
 * Flujo:
 *  1. Operario selecciona la OF (manufacturing_order)
 *  2. Pulsa "EVALUAR TRIPLE CHECK"
 *  3. Se muestran los 3 indicadores (Mantenimiento / Material / Recambios)
 *  4. Si TODO VERDE → botón "AUTORIZAR PRENSA" → llama plc-arm-request
 *  5. Si hay fallos → razones + botón "REVISAR"
 *
 * Diseño kiosco: letras grandes, alto contraste, touch-friendly.
 */
import { useState, useCallback } from 'react'
import { Shield, AlertTriangle, CheckCircle, Loader2, RotateCcw, Unlock } from 'lucide-react'
import { useQuery, useMutation } from '@tanstack/react-query'
import { plc } from '../services/api'
import { getErrorMessage } from '../services/api'
import TripleCheckIndicator from '../components/TripleCheckIndicator'
import { EmptyDropdownNotice } from '../components/ui/EmptyDropdownNotice'
import type { CheckStatus } from '../hooks/useTripleCheckEvaluation'

// ── Tipos internos ───────────────────────────────────────────────────────────

interface OFOption {
  id: string
  order_number: string
  die_code?: string
  machine_name?: string
  machine_id?: string
  status?: string
}

interface TripleCheckState {
  maintenance: CheckStatus
  material: CheckStatus
  spare_parts: CheckStatus
  maintenance_reason?: string | null
  material_reason?: string | null
  spare_parts_reason?: string | null
  all_green: boolean
  notary_summary?: string | null
  evaluated_at?: string | null
  arm_token?: string | null
}

// ── Panel Principal ──────────────────────────────────────────────────────────

export default function TripleCheckPanel() {
  const [selectedOfId, setSelectedOfId] = useState('')
  const [selectedMachineId, setSelectedMachineId] = useState('')
  const [checkState, setCheckState] = useState<TripleCheckState | null>(null)
  const [authorized, setAuthorized] = useState(false)
  const [armToken, setArmToken] = useState<string | null>(null)
  const [error, setError] = useState('')

  // Cargar OFs activas o en espera
  const { data: ofs = [], isLoading: loadingOfs } = useQuery<OFOption[]>({
    queryKey: ['triple-check', 'of-list'],
    queryFn: () =>
      fetch('/api/v1/manufacturing-orders/?status=pending&status=active&page_size=100', {
        credentials: 'include',
      }).then(r => r.json()).then(d => Array.isArray(d) ? d : (d.items ?? [])),
    staleTime: 30_000,
  })

  // Mutation: Evaluar Triple Check (sin armar, solo preview)
  const evaluateMutation = useMutation<unknown, Error, { machine_id: string; entity_type: string; entity_id: string }>({
    mutationFn: (params) => plc.armRequest(params),
    onSuccess: (result: unknown) => {
      const r = result as Record<string, unknown>
      setCheckState({
        maintenance:          (r.maintenance_ok      ? 'ok' : 'fail') as CheckStatus,
        material:             (r.material_ok          ? 'ok' : 'fail') as CheckStatus,
        spare_parts:          (r.spare_parts_ok       ? 'ok' : 'fail') as CheckStatus,
        maintenance_reason:   r.maintenance_reason as string | null ?? null,
        material_reason:      r.material_reason as string | null ?? null,
        spare_parts_reason:   r.spare_parts_reason as string | null ?? null,
        all_green:            Boolean(r.arm_authorized),
        notary_summary:       r.reason as string | null ?? null,
        arm_token:            r.arm_token as string | null ?? null,
        evaluated_at:         new Date().toISOString(),
      })
      setError('')
    },
    onError: (err) => {
      setError(getErrorMessage(err))
    },
  })

  // Mutation: Autorizar prensa (confirmación final)
  const armMutation = useMutation<unknown, Error, { machine_id: string; entity_type: string; entity_id: string }>({
    mutationFn: (params) => plc.armRequest(params),
    onSuccess: (result: unknown) => {
      const r = result as Record<string, unknown>
      if (r.arm_authorized) {
        setAuthorized(true)
        setArmToken(r.arm_token as string | null ?? null)
      } else {
        setError('Autorización denegada: ' + (r.reason as string ?? 'Sin detalles'))
      }
    },
    onError: (err) => {
      setError(getErrorMessage(err))
    },
  })

  const selectedOf = ofs.find(o => o.id === selectedOfId)

  const handleEvaluar = useCallback(() => {
    if (!selectedOfId || !selectedMachineId) {
      setError('SELECCIONE UNA OF Y UNA MÁQUINA PRIMERO')
      return
    }
    setCheckState(null)
    setAuthorized(false)
    setArmToken(null)
    setError('')
    evaluateMutation.mutate({
      machine_id: selectedMachineId,
      entity_type: 'manufacturing_order',
      entity_id: selectedOfId,
    })
  }, [selectedOfId, selectedMachineId, evaluateMutation])

  const handleAutorizar = useCallback(() => {
    if (!checkState?.all_green) return
    armMutation.mutate({
      machine_id: selectedMachineId,
      entity_type: 'manufacturing_order',
      entity_id: selectedOfId,
    })
  }, [checkState, selectedMachineId, selectedOfId, armMutation])

  const handleReset = useCallback(() => {
    setCheckState(null)
    setAuthorized(false)
    setArmToken(null)
    setError('')
    setSelectedOfId('')
    setSelectedMachineId('')
  }, [])

  const isEvaluating = evaluateMutation.isPending
  const isArming = armMutation.isPending

  return (
    <div className="min-h-screen bg-gray-950 text-white flex flex-col p-4 gap-6">

      {/* Cabecera */}
      <header className="flex items-center gap-4 border-b border-gray-700 pb-4">
        <Shield className="w-10 h-10 text-blue-400 flex-shrink-0" />
        <div>
          <h1 className="text-3xl font-black uppercase tracking-widest text-white">
            TRIPLE CHECK — PRE-ARRANQUE
          </h1>
          <p className="text-gray-500 dark:text-gray-400 text-sm uppercase tracking-wide">
            Verificación obligatoria antes de arrancar la prensa
          </p>
        </div>
      </header>

      {/* Selección OF */}
      <section className="bg-gray-900 rounded-2xl p-6 flex flex-col gap-4">
        <h2 className="text-xl font-bold uppercase tracking-widest text-gray-300">
          1. SELECCIONAR ORDEN DE FABRICACIÓN
        </h2>

        {loadingOfs ? (
          <div className="flex items-center gap-2 text-gray-500 dark:text-gray-400">
            <Loader2 className="animate-spin w-5 h-5" />
            <span>CARGANDO OFs…</span>
          </div>
        ) : ofs.length === 0 ? (
          <EmptyDropdownNotice
            entity="órdenes de fabricación activas"
            masterPath="/manufacturing-orders"
            hint="Crea una OF antes de ejecutar Triple Check pre-arranque"
            compact={false}
          />
        ) : (
          <select
            className="bg-gray-800 border-2 border-gray-600 text-white text-xl font-bold uppercase
                       rounded-xl px-4 py-3 w-full focus:border-blue-500 focus:outline-none"
            value={selectedOfId}
            onChange={e => {
              setSelectedOfId(e.target.value)
              const of = ofs.find(o => o.id === e.target.value)
              setSelectedMachineId(of?.machine_id ?? '')
              setCheckState(null)
              setAuthorized(false)
            }}
          >
            <option value="">-- SELECCIONAR OF --</option>
            {ofs.map(of => (
              <option key={of.id} value={of.id}>
                {of.order_number} — {of.die_code ?? '?'} — {of.machine_name ?? '?'}
              </option>
            ))}
          </select>
        )}

        {selectedOf && (
          <div className="grid grid-cols-3 gap-4 text-center mt-2">
            <div className="bg-gray-800 rounded-xl p-3">
              <p className="text-gray-600 dark:text-gray-300 text-xs uppercase">OF</p>
              <p className="text-white font-bold text-lg">{selectedOf.order_number}</p>
            </div>
            <div className="bg-gray-800 rounded-xl p-3">
              <p className="text-gray-600 dark:text-gray-300 text-xs uppercase">TROQUEL</p>
              <p className="text-white font-bold text-lg">{selectedOf.die_code ?? '—'}</p>
            </div>
            <div className="bg-gray-800 rounded-xl p-3">
              <p className="text-gray-600 dark:text-gray-300 text-xs uppercase">MÁQUINA</p>
              <p className="text-white font-bold text-lg">{selectedOf.machine_name ?? '—'}</p>
            </div>
          </div>
        )}
      </section>

      {/* Botón EVALUAR */}
      <section className="flex justify-center">
        <button
          onClick={handleEvaluar}
          disabled={!selectedOfId || isEvaluating || authorized}
          className="bg-blue-600 hover:bg-blue-500 disabled:bg-gray-700 disabled:text-gray-500
                     text-white text-2xl font-black uppercase tracking-widest
                     px-16 py-6 rounded-2xl transition-all active:scale-95
                     flex items-center gap-4 min-w-[360px] justify-center
                     shadow-[0_0_32px_4px_rgba(59,130,246,0.4)]"
        >
          {isEvaluating ? (
            <>
              <Loader2 className="animate-spin w-8 h-8" />
              EVALUANDO…
            </>
          ) : (
            <>
              <Shield className="w-8 h-8" />
              EVALUAR TRIPLE CHECK
            </>
          )}
        </button>
      </section>

      {/* Error global */}
      {error && (
        <div className="bg-red-900/60 border border-red-500 rounded-xl px-6 py-4 flex items-center gap-3">
          <AlertTriangle className="w-6 h-6 text-red-400 flex-shrink-0" />
          <span className="text-red-200 font-bold uppercase text-lg">{error}</span>
        </div>
      )}

      {/* Resultado Triple Check */}
      {checkState && !authorized && (
        <section className="bg-gray-900 rounded-2xl p-8 flex flex-col gap-8">
          <h2 className="text-xl font-bold uppercase tracking-widest text-gray-300 text-center">
            RESULTADO TRIPLE CHECK
          </h2>

          {/* Los 3 indicadores */}
          <div className="grid grid-cols-3 gap-8 justify-items-center">
            <TripleCheckIndicator
              label="Mantenimiento"
              status={checkState.maintenance}
              reason={checkState.maintenance_reason}
              size="lg"
            />
            <TripleCheckIndicator
              label="Material"
              status={checkState.material}
              reason={checkState.material_reason}
              size="lg"
            />
            <TripleCheckIndicator
              label="Recambios"
              status={checkState.spare_parts}
              reason={checkState.spare_parts_reason}
              size="lg"
            />
          </div>

          {/* Acciones según resultado */}
          <div className="flex justify-center gap-6 mt-4">
            {checkState.all_green ? (
              <button
                onClick={handleAutorizar}
                disabled={isArming}
                className="bg-green-600 hover:bg-green-500 disabled:bg-gray-700
                           text-white text-2xl font-black uppercase tracking-widest
                           px-16 py-6 rounded-2xl transition-all active:scale-95
                           flex items-center gap-4
                           shadow-[0_0_32px_4px_rgba(34,197,94,0.5)]"
              >
                {isArming ? (
                  <><Loader2 className="animate-spin w-8 h-8" />AUTORIZANDO…</>
                ) : (
                  <><Unlock className="w-8 h-8" />AUTORIZAR PRENSA</>
                )}
              </button>
            ) : (
              <button
                onClick={handleReset}
                className="bg-yellow-600 hover:bg-yellow-500 text-black text-2xl font-black
                           uppercase tracking-widest px-12 py-6 rounded-2xl
                           transition-all active:scale-95 flex items-center gap-4"
              >
                <RotateCcw className="w-8 h-8" />
                REVISAR
              </button>
            )}
          </div>

          {/* Auditoría notario */}
          {checkState.notary_summary && (
            <div className="bg-gray-800 rounded-xl p-4 text-center">
              <p className="text-xs uppercase text-gray-600 dark:text-gray-300 mb-1">ÚLTIMA VALIDACIÓN NOTARIO</p>
              <p className="text-gray-300 text-sm">{checkState.notary_summary}</p>
              {checkState.evaluated_at && (
                <p className="text-gray-600 text-xs mt-1">
                  {new Date(checkState.evaluated_at).toLocaleString('es-ES')}
                </p>
              )}
            </div>
          )}
        </section>
      )}

      {/* Autorización concedida */}
      {authorized && (
        <section className="bg-green-900/40 border-2 border-green-500 rounded-2xl p-8 text-center flex flex-col gap-4
                            shadow-[0_0_48px_8px_rgba(34,197,94,0.3)]">
          <CheckCircle className="w-20 h-20 text-green-400 mx-auto" />
          <h2 className="text-4xl font-black uppercase tracking-widest text-green-400">
            PRENSA AUTORIZADA
          </h2>
          {armToken && (
            <p className="text-gray-500 dark:text-gray-400 text-sm font-mono">
              TOKEN: <span className="text-green-300">{armToken}</span>
            </p>
          )}
          <button
            onClick={handleReset}
            className="mx-auto mt-4 bg-gray-700 hover:bg-gray-600 text-white
                       text-lg font-bold uppercase px-8 py-3 rounded-xl
                       transition-all flex items-center gap-2"
          >
            <RotateCcw className="w-5 h-5" />
            NUEVA EVALUACIÓN
          </button>
        </section>
      )}
    </div>
  )
}
