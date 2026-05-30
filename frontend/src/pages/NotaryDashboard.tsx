/**
 * NotaryDashboard — Dashboard del notario RFC 3161 para auditores
 * KPIs, tabla de validaciones con cadena de hash, verificación de integridad.
 * Sprint 3 ERS Fractal 4.0
 */
import { useState } from 'react'
import { Shield, ShieldAlert, ShieldCheck, RefreshCw, Filter, CheckCircle, AlertTriangle } from 'lucide-react'
import { useNotaryDashboard, useNotaryValidations, useNotaryVerifyChain } from '../hooks/useNotaryChain'
import NotaryChainVisualizer, { type NotaryValidation } from '../components/NotaryChainVisualizer'

function KpiCard({
  label,
  value,
  icon: Icon,
  color,
}: {
  label: string
  value: unknown
  icon: typeof Shield
  color: string
}) {
  return (
    <div className={`bg-white border rounded-xl p-4 flex items-center gap-4 ${color}`}>
      <div className={`p-2.5 rounded-lg ${color.replace('border-', 'bg-').replace('-200', '-100')}`}>
        <Icon size={22} className={color.replace('border-', 'text-').replace('-200', '-600')} />
      </div>
      <div>
        <div className="text-2xl font-bold text-gray-900">{String(value ?? '-')}</div>
        <div className="text-xs text-gray-600 dark:text-gray-300 mt-0.5">{label}</div>
      </div>
    </div>
  )
}

export default function NotaryDashboard() {
  const [entityType, setEntityType] = useState('')
  const [entityId, setEntityId] = useState('')
  const [chainResult, setChainResult] = useState<{
    chain_status?: string
    tamper_detected_at?: string
    records_checked?: number
  } | null>(null)

  // ── Datos ────────────────────────────────────────────────────────────────────
  const { data: kpis, isLoading: loadingKpis } = useNotaryDashboard()
  const { data: validations = [], isLoading: loadingValidations } = useNotaryValidations({
    entity_type: entityType || undefined,
    entity_id: entityId || undefined,
    limit: 50,
  })
  const verifyChain = useNotaryVerifyChain()

  function handleVerify() {
    verifyChain.mutate(
      { limit: 500 },
      {
        onSuccess: (data: unknown) => {
          setChainResult(data as typeof chainResult)
        },
      },
    )
  }

  const kpiRow = kpis as Record<string, unknown> | null

  return (
    <div className="p-6 space-y-6">
      {/* Título */}
      <div className="flex items-center gap-3">
        <Shield size={24} className="text-indigo-600" />
        <h1 className="text-2xl font-bold text-gray-900">Notario RFC 3161</h1>
        <span className="text-sm text-gray-500 dark:text-gray-400 ml-1">— cadena de hash inmutable</span>
      </div>

      {/* ── KPIs ── */}
      <div className="grid grid-cols-2 lg:grid-cols-4 gap-4">
        <KpiCard
          label="Total validaciones"
          value={loadingKpis ? '...' : kpiRow?.total_validations}
          icon={CheckCircle}
          color="border-blue-200"
        />
        <KpiCard
          label="Fallos últimas 24h"
          value={loadingKpis ? '...' : kpiRow?.failed_24h}
          icon={AlertTriangle}
          color="border-red-200"
        />
        <KpiCard
          label="ACR pendientes"
          value={loadingKpis ? '...' : kpiRow?.acr_pending}
          icon={ShieldAlert}
          color="border-orange-200"
        />
        <KpiCard
          label="Estado cadena"
          value={loadingKpis ? '...' : (kpiRow?.last_chain_status as string)?.replace('CHAIN_', '') ?? 'NO_DATA'}
          icon={ShieldCheck}
          color="border-green-200"
        />
      </div>

      {/* ── Verificar cadena ── */}
      <div className="flex items-center gap-4 flex-wrap">
        <button
          onClick={handleVerify}
          disabled={verifyChain.isPending}
          className="flex items-center gap-2 px-4 py-2.5 bg-indigo-600 text-white rounded-lg text-sm font-semibold hover:bg-indigo-700 disabled:opacity-50 transition-colors"
        >
          {verifyChain.isPending ? (
            <RefreshCw size={16} className="animate-spin" />
          ) : (
            <Shield size={16} />
          )}
          Verificar cadena ahora
        </button>

        {chainResult && (
          <div
            className={`flex items-center gap-2 px-4 py-2.5 rounded-lg text-sm font-semibold border ${
              chainResult.chain_status === 'CHAIN_INTEGRITY_OK'
                ? 'bg-green-50 border-green-200 text-green-700'
                : 'bg-red-50 border-red-200 text-red-700'
            }`}
          >
            {chainResult.chain_status === 'CHAIN_INTEGRITY_OK' ? (
              <ShieldCheck size={16} />
            ) : (
              <ShieldAlert size={16} />
            )}
            {chainResult.chain_status === 'CHAIN_INTEGRITY_OK'
              ? `Cadena OK — ${chainResult.records_checked} registros verificados`
              : `MANIPULACION DETECTADA — ${chainResult.tamper_detected_at ?? ''}`}
          </div>
        )}
      </div>

      {/* ── Filtros ── */}
      <div className="flex flex-wrap gap-3 items-end bg-gray-50 border border-gray-200 rounded-xl p-4">
        <Filter size={16} className="text-gray-500 dark:text-gray-400 mt-1" />
        <div>
          <label className="block text-xs text-gray-600 dark:text-gray-300 mb-1">Tipo entidad</label>
          <input
            type="text"
            value={entityType}
            onChange={e => setEntityType(e.target.value)}
            placeholder="machine, of, session…"
            className="border border-gray-300 rounded-lg px-3 py-1.5 text-sm w-44 focus:outline-none focus:ring-2 focus:ring-indigo-300"
          />
        </div>
        <div>
          <label className="block text-xs text-gray-600 dark:text-gray-300 mb-1">ID entidad</label>
          <input
            type="text"
            value={entityId}
            onChange={e => setEntityId(e.target.value)}
            placeholder="UUID o código"
            className="border border-gray-300 rounded-lg px-3 py-1.5 text-sm w-48 focus:outline-none focus:ring-2 focus:ring-indigo-300"
          />
        </div>
        {(entityType || entityId) && (
          <button
            onClick={() => { setEntityType(''); setEntityId('') }}
            className="px-3 py-1.5 text-xs bg-white border border-gray-300 rounded-lg text-gray-600 hover:bg-gray-100 transition-colors"
          >
            Limpiar filtros
          </button>
        )}
      </div>

      {/* ── Cadena de validaciones ── */}
      <div>
        <h2 className="text-lg font-semibold text-gray-800 mb-3">
          Últimas 50 validaciones
          {loadingValidations && (
            <RefreshCw size={14} className="inline ml-2 animate-spin text-gray-500 dark:text-gray-400" />
          )}
        </h2>
        <NotaryChainVisualizer
          validations={validations as NotaryValidation[]}
          chainStatus={chainResult?.chain_status}
        />
      </div>
    </div>
  )
}
