/**
 * ProductionReadinessCheck — Modal de Validación de preparación de Producción
 *
 * Llama a POST /api/v1/production/validate-readiness/{order_id}
 * y muestra resultado con acciones aprobables por humano.
 * NUNCA auto-crea OTs: requiere clic explícito del usuario.
 */
import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import {
  CheckCircle, XCircle, AlertTriangle, Loader2, X,
  Cog, Wrench, UserCheck, Package, ClipboardList, Shield,
} from 'lucide-react'
import { productionModule } from '../services/api'

interface ReadinessCheck {
  check_id: string
  category: string
  label: string
  status: 'ok' | 'missing' | 'expired' | 'warning'
  detail?: string
  proposed_action?: string
}

interface ReadinessResult {
  order_id: string
  ready: boolean
  checks: ReadinessCheck[]
  summary?: string
}

interface Props {
  orderId: string
  onClose?: () => void
  onActionApproved?: (checkId: string, action: string) => void
}

const categoryIcons: Record<string, typeof Cog> = {
  machine: Cog,
  die: Wrench,
  operator: UserCheck,
  material: Package,
  quality_plan: ClipboardList,
  tooling: Shield,
}

export default function ProductionReadinessCheck({ orderId, onClose, onActionApproved }: Props) {
  const { t } = useTranslation()
  const [result, setResult] = useState<ReadinessResult | null>(null)
  const [loading, setLoading] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [approving, setApproving] = useState<Record<string, boolean>>({})
  const [approved, setApproved] = useState<Record<string, boolean>>({})

  async function handleCheck() {
    setLoading(true)
    setError(null)
    setResult(null)
    try {
      const data = await productionModule.validateReadiness(orderId)
      setResult(data)
    } catch (err: unknown) {
      const msg = (err as { response?: { data?: { detail?: string } } })?.response?.data?.detail
      setError(msg || t('common.error'))
    } finally {
      setLoading(false)
    }
  }

  async function handleApprove(check: ReadinessCheck) {
    if (!check.proposed_action) return
    setApproving(prev => ({ ...prev, [check.check_id]: true }))
    try {
      await productionModule.approveAction(orderId, check.check_id, check.proposed_action)
      setApproved(prev => ({ ...prev, [check.check_id]: true }))
      onActionApproved?.(check.check_id, check.proposed_action)
    } catch (err: unknown) {
      const msg = (err as { response?: { data?: { detail?: string } } })?.response?.data?.detail
      setError(msg || t('common.error'))
    } finally {
      setApproving(prev => ({ ...prev, [check.check_id]: false }))
    }
  }

  function statusIcon(status: string) {
    switch (status) {
      case 'ok': return <CheckCircle size={18} className="text-green-500" />
      case 'missing': return <XCircle size={18} className="text-red-500" />
      case 'expired': return <XCircle size={18} className="text-red-500" />
      case 'warning': return <AlertTriangle size={18} className="text-amber-500" />
      default: return <AlertTriangle size={18} className="text-gray-500 dark:text-gray-400" />
    }
  }

  function statusLabel(status: string) {
    switch (status) {
      case 'ok': return t('production.readiness.ok')
      case 'missing': return t('production.readiness.missing')
      case 'expired': return t('production.readiness.expired')
      case 'warning': return t('production.readiness.needsAction')
      default: return status
    }
  }

  return (
    <div className="bg-white rounded-xl border border-gray-200 shadow-lg overflow-hidden">
      {/* Header */}
      <div className="flex items-center justify-between px-5 py-4 border-b border-gray-100 bg-gray-50">
        <div className="flex items-center gap-3">
          <div className="w-9 h-9 rounded-lg bg-blue-100 flex items-center justify-center">
            <ClipboardList size={18} className="text-blue-600" />
          </div>
          <div>
            <h3 className="text-sm font-bold text-gray-800">{t('production.readiness.title')}</h3>
            <p className="text-xs text-gray-600 dark:text-gray-300">Order #{orderId}</p>
          </div>
        </div>
        <div className="flex items-center gap-2">
          {!result && (
            <button
              onClick={handleCheck}
              disabled={loading}
              className="flex items-center gap-2 px-4 py-2 text-xs font-semibold rounded-lg bg-blue-600 text-white hover:bg-blue-700 disabled:opacity-50 transition-colors"
            >
              {loading ? (
                <Loader2 size={14} className="animate-spin" />
              ) : (
                <Shield size={14} />
              )}
              {loading ? t('common.loading') : t('production.readiness.check')}
            </button>
          )}
          {onClose && (
            <button onClick={onClose} className="p-1.5 hover:bg-gray-200 rounded-lg transition-colors" aria-label="Cerrar">
              <X size={16} className="text-gray-600 dark:text-gray-300" />
            </button>
          )}
        </div>
      </div>

      {/* Error */}
      {error && (
        <div className="mx-5 mt-4 flex items-center gap-2 bg-red-50 border border-red-200 text-red-700 text-xs rounded-lg px-4 py-3">
          <XCircle size={14} />
          <span>{error}</span>
        </div>
      )}

      {/* Result */}
      {result && (
        <div className="p-5 space-y-4">
          {/* Status banner */}
          <div className={`flex items-center gap-3 p-4 rounded-lg border ${
            result.ready
              ? 'bg-green-50 border-green-200'
              : 'bg-amber-50 border-amber-200'
          }`}>
            {result.ready
              ? <CheckCircle size={24} className="text-green-600" />
              : <AlertTriangle size={24} className="text-amber-600" />
            }
            <div>
              <h4 className={`text-sm font-bold ${result.ready ? 'text-green-800' : 'text-amber-800'}`}>
                {result.ready ? t('production.readiness.ready') : t('production.readiness.notReady')}
              </h4>
              <p className={`text-xs mt-0.5 ${result.ready ? 'text-green-600' : 'text-amber-600'}`}>
                {result.ready ? t('production.readiness.allChecksOk') : t('production.readiness.issuesFound')}
              </p>
            </div>
          </div>

          {/* Checks list */}
          <div className="space-y-2">
            {result.checks.map(check => {
              const Icon = categoryIcons[check.category] || ClipboardList
              const isApproved = approved[check.check_id]
              const isApproving = approving[check.check_id]
              return (
                <div key={check.check_id} className={`flex items-start gap-3 p-3 rounded-lg border ${
                  check.status === 'ok' || isApproved
                    ? 'bg-green-50/50 border-green-100'
                    : check.status === 'warning'
                    ? 'bg-amber-50/50 border-amber-100'
                    : 'bg-red-50/50 border-red-100'
                }`}>
                  <div className="flex-shrink-0 mt-0.5">
                    {isApproved ? <CheckCircle size={18} className="text-green-500" /> : statusIcon(check.status)}
                  </div>
                  <div className="flex-1 min-w-0">
                    <div className="flex items-center gap-2">
                      <Icon size={14} className="text-gray-500 dark:text-gray-400 flex-shrink-0" />
                      <span className="text-sm font-medium text-gray-800">{check.label}</span>
                      <span className={`px-1.5 py-0.5 rounded text-[10px] font-bold uppercase ${
                        check.status === 'ok' || isApproved ? 'bg-green-100 text-green-700'
                        : check.status === 'warning' ? 'bg-amber-100 text-amber-700'
                        : 'bg-red-100 text-red-700'
                      }`}>
                        {isApproved ? t('production.readiness.ok') : statusLabel(check.status)}
                      </span>
                    </div>
                    {check.detail && (
                      <p className="text-xs text-gray-600 dark:text-gray-300 mt-1">{check.detail}</p>
                    )}
                    {check.proposed_action && check.status !== 'ok' && !isApproved && (
                      <div className="mt-2 flex items-center gap-2">
                        <span className="text-xs text-gray-600 dark:text-gray-300 italic">
                          {t('production.readiness.proposedAction')}: {check.proposed_action}
                        </span>
                        <button
                          onClick={() => handleApprove(check)}
                          disabled={isApproving}
                          className="flex items-center gap-1 px-3 py-1 text-[11px] font-semibold rounded-md bg-paver-gold text-paver-dark hover:bg-paver-gold/90 disabled:opacity-50 transition-colors"
                        >
                          {isApproving ? (
                            <Loader2 size={12} className="animate-spin" />
                          ) : (
                            <CheckCircle size={12} />
                          )}
                          {t('production.readiness.approve')}
                        </button>
                      </div>
                    )}
                  </div>
                </div>
              )
            })}
          </div>

          {/* Re-check button */}
          <div className="flex justify-end pt-2">
            <button
              onClick={handleCheck}
              disabled={loading}
              className="flex items-center gap-2 px-4 py-2 text-xs font-medium rounded-lg border border-gray-200 text-gray-600 hover:bg-gray-50 disabled:opacity-50 transition-colors"
            >
              {loading ? <Loader2 size={14} className="animate-spin" /> : <Shield size={14} />}
              {t('common.refresh')}
            </button>
          </div>
        </div>
      )}

      {/* Initial state (no result yet and no loading) */}
      {!result && !loading && !error && (
        <div className="p-8 text-center text-gray-500 dark:text-gray-400">
          <Shield size={32} className="mx-auto mb-3 opacity-40" />
          <p className="text-sm">{t('production.readiness.check')}</p>
        </div>
      )}
    </div>
  )
}
