/**
 * ClaimDetail - PaverBD Migration 106
 * Client claim with reverse traceability: OF -> lot -> controls -> operator -> die.
 * Link to NC and 8D, response form.
 */
import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useParams, useNavigate } from 'react-router-dom'
import {
  ArrowLeft, AlertTriangle, FileText, Link2, Send,
  CheckCircle, Search, Package, Factory, Wrench, User,
} from 'lucide-react'
import { Card, Button } from '../components/ui'
import EntityLink from '../components/ui/EntityLink'
import { useClaim } from '../hooks/useApi'
import { commercialV2 } from '../services/api'

const severityConfig: Record<string, { label: string; css: string }> = {
  menor: { label: 'Menor', css: 'bg-blue-100 text-blue-800' },
  mayor: { label: 'Mayor', css: 'bg-yellow-100 text-yellow-800' },
  critica: { label: 'Critica', css: 'bg-red-100 text-red-800' },
}

const statusConfig: Record<string, { label: string; css: string }> = {
  recibida: { label: 'Recibida', css: 'bg-blue-100 text-blue-800' },
  Investigación: { label: 'Investigación', css: 'bg-yellow-100 text-yellow-800' },
  respuesta: { label: 'Respuesta', css: 'bg-green-100 text-green-800' },
  cerrada: { label: 'Cerrada', css: 'bg-green-100 text-green-800' },
}

function fmtEur(n: unknown): string {
  if (n == null) return '-'
  const v = Number(n)
  return isNaN(v) ? '-' : v.toLocaleString('es-ES', { style: 'currency', currency: 'EUR', maximumFractionDigits: 2 })
}

function fmtDate(d: unknown): string {
  if (!d) return '-'
  try { return new Date(d as string).toLocaleDateString('es-ES') } catch { return String(d) }
}

export default function ClaimDetail() {
  const { t } = useTranslation()
  const { id } = useParams<{ id: string }>()
  const navigate = useNavigate()
  const { data: claim, isLoading, refetch } = useClaim(id || '')
  const [responseText, setResponseText] = useState('')
  const [rootCause, setRootCause] = useState('')
  const [correctiveAction, setCorrectiveAction] = useState('')
  const [ncId, setNcId] = useState('')
  const [sending, setSending] = useState(false)

  if (isLoading) {
    return <div className="text-gray-400 text-center py-12">{t('claimDetail.loading')}</div>
  }
  if (!claim) {
    return <div className="text-red-500 text-center py-12">{t('claimDetail.notFound')}</div>
  }

  const sevCfg = severityConfig[claim.severity] || severityConfig.menor
  const stCfg = statusConfig[claim.claim_status] || statusConfig.recibida

  const handleRespond = async () => {
    if (!responseText.trim() || !id) return
    setSending(true)
    try {
      await commercialV2.respondClaim(id, responseText)
      setResponseText('')
      refetch()
    } catch {
      // silently handled
    } finally {
      setSending(false)
    }
  }

  const handleLinkNc = async () => {
    if (!ncId.trim() || !id) return
    try {
      await commercialV2.linkClaimToNc(id, ncId)
      setNcId('')
      refetch()
    } catch {
      // silently handled
    }
  }

  const handleClose = async () => {
    if (!id) return
    try {
      await commercialV2.closeClaim(id, rootCause || undefined, correctiveAction || undefined)
      refetch()
    } catch {
      // silently handled
    }
  }

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex items-center gap-3">
        <button onClick={() => navigate(-1)} className="p-2 hover:bg-gray-100 rounded-lg">
          <ArrowLeft className="w-5 h-5" />
        </button>
        <div>
          <h1 className="text-2xl font-bold text-gray-900 flex items-center gap-2">
            <AlertTriangle className="w-6 h-6 text-red-500" />
            {t('claimDetail.claimTitle')} {claim.claim_code}
          </h1>
          <div className="flex items-center gap-2 mt-1">
            <span className={`inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium ${sevCfg.css}`}>{sevCfg.label}</span>
            <span className={`inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium ${stCfg.css}`}>{stCfg.label}</span>
          </div>
        </div>
      </div>

      {/* Claim Info */}
      <Card>
        <div className="p-4">
          <h3 className="font-semibold text-gray-800 mb-3">{claim.claim_title}</h3>
          <div className="grid grid-cols-1 md:grid-cols-3 gap-4 text-sm">
            <div>
              <span className="text-gray-500">{t('claimDetail.customer')}:</span>
              <span className="ml-2 font-medium">{claim.customer_name} ({claim.customer_code})</span>
            </div>
            <div>
              <span className="text-gray-500">{t('claimDetail.defectType')}:</span>
              <span className="ml-2 font-medium">{claim.defect_type || '-'}</span>
            </div>
            <div>
              <span className="text-gray-500">{t('claimDetail.quantityAffected')}:</span>
              <span className="ml-2 font-medium">{claim.quantity_affected?.toLocaleString() || '-'}</span>
            </div>
            <div>
              <span className="text-gray-500">{t('claimDetail.totalCost')}:</span>
              <span className="ml-2 font-medium text-red-600">{fmtEur(claim.claim_cost_eur)}</span>
            </div>
            <div>
              <span className="text-gray-500">{t('claimDetail.date')}:</span>
              <span className="ml-2 font-medium">{fmtDate(claim.created_at)}</span>
            </div>
            <div>
              <span className="text-gray-500">{t('claimDetail.response')}:</span>
              <span className="ml-2 font-medium">{fmtDate(claim.response_date)}</span>
            </div>
          </div>
        </div>
      </Card>

      {/* Traceability Chain */}
      <Card>
        <div className="p-4">
          <h3 className="font-semibold text-gray-800 mb-4 flex items-center gap-2">
            <Search className="w-4 h-4 text-indigo-600" /> {t('claimDetail.reverseTraceability')}
          </h3>
          <div className="flex flex-wrap items-center gap-2">
            {/* Customer */}
            <div className="flex items-center gap-1 px-3 py-2 bg-blue-50 rounded-lg border border-blue-200">
              <User className="w-4 h-4 text-blue-600" />
              <span className="text-xs font-medium">{claim.customer_name}</span>
            </div>
            <span className="text-gray-400">→</span>
            {/* Order */}
            <div className="flex items-center gap-1 px-3 py-2 bg-indigo-50 rounded-lg border border-indigo-200">
              <Package className="w-4 h-4 text-indigo-600" />
              <span className="text-xs font-medium">{claim.order_code || t('claimDetail.noOrder')}</span>
            </div>
            <span className="text-gray-400">→</span>
            {/* Delivery */}
            <div className="flex items-center gap-1 px-3 py-2 bg-yellow-50 rounded-lg border border-yellow-200">
              <FileText className="w-4 h-4 text-yellow-600" />
              <span className="text-xs font-medium">{claim.delivery_code || t('claimDetail.noDelivery')}</span>
              {claim.lot_code && <span className="text-xs text-gray-500 ml-1">({t('claimDetail.lot')}: {claim.lot_code})</span>}
            </div>
            <span className="text-gray-400">→</span>
            {/* Manufacturing Order */}
            <div className="flex items-center gap-1 px-3 py-2 bg-green-50 rounded-lg border border-green-200">
              <Factory className="w-4 h-4 text-green-600" />
              <EntityLink type="manufacturing-order" id={claim.of_id} label={claim.of_number} fallback={t('claimDetail.noOf')} className="text-xs font-medium text-green-700" />
            </div>
            {claim.die_id && (
              <>
                <span className="text-gray-400">→</span>
                <div className="flex items-center gap-1 px-3 py-2 bg-purple-50 rounded-lg border border-purple-200">
                  <Wrench className="w-4 h-4 text-purple-600" />
                  <EntityLink type="die" id={claim.die_id} label={claim.die_number || t('claimDetail.die')} className="text-xs font-medium text-purple-700" />
                </div>
              </>
            )}
          </div>
          {/* Production data */}
          {claim.of_number && (
            <div className="mt-4 grid grid-cols-3 gap-4 text-sm">
              <div className="p-2 bg-gray-50 rounded">
                <div className="text-xs text-gray-500">{t('claimDetail.partsProduced')}</div>
                <div className="font-bold">{claim.parts_produced?.toLocaleString() || '-'}</div>
              </div>
              <div className="p-2 bg-gray-50 rounded">
                <div className="text-xs text-gray-500">{t('claimDetail.partsOk')}</div>
                <div className="font-bold text-green-600">{claim.parts_ok?.toLocaleString() || '-'}</div>
              </div>
              <div className="p-2 bg-gray-50 rounded">
                <div className="text-xs text-gray-500">{t('claimDetail.partsNok')}</div>
                <div className="font-bold text-red-600">{claim.parts_nok?.toLocaleString() || '-'}</div>
              </div>
            </div>
          )}
        </div>
      </Card>

      {/* NC & 8D Links */}
      <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
        <Card>
          <div className="p-4">
            <h3 className="font-semibold text-gray-800 mb-3 flex items-center gap-2">
              <Link2 className="w-4 h-4" /> {t('claimDetail.nonConformance')}
            </h3>
            {claim.nc_id ? (
              <div className="p-3 bg-orange-50 rounded-lg border border-orange-200">
                <span className="text-sm font-medium text-orange-700">{t('claimDetail.ncLinked')}: </span>
                <EntityLink type="manufacturing-order" id={claim.nc_id} label={claim.nc_code || String(claim.nc_id).slice(0, 8) + '...'} className="text-sm font-medium text-orange-700 hover:text-orange-900" />
              </div>
            ) : (
              <div className="space-y-2">
                <input
                  type="text"
                  className="w-full px-3 py-2 border border-gray-300 rounded-lg text-sm"
                  placeholder={t('claimDetail.ncIdPlaceholder')}
                  value={ncId}
                  onChange={e => setNcId(e.target.value)}
                />
                <Button onClick={handleLinkNc} disabled={!ncId.trim()}>
                  <Link2 className="w-4 h-4 mr-1" /> {t('claimDetail.linkNc')}
                </Button>
              </div>
            )}
          </div>
        </Card>

        <Card>
          <div className="p-4">
            <h3 className="font-semibold text-gray-800 mb-3 flex items-center gap-2">
              <FileText className="w-4 h-4" /> {t('claimDetail.eightDReport')}
            </h3>
            {claim.eight_d_id ? (
              <div className="p-3 bg-blue-50 rounded-lg border border-blue-200">
                <span className="text-sm font-medium text-blue-700">{t('claimDetail.eightDLinked')}: </span>
                <button onClick={() => navigate(`/quality/reactive/8d/${claim.eight_d_id}`)} className="text-sm font-medium text-blue-700 hover:text-blue-900 underline decoration-dotted">
                  {String(claim.eight_d_id).slice(0, 8)}...
                </button>
              </div>
            ) : (
              <div className="text-sm text-gray-400">{t('claimDetail.no8d')}</div>
            )}
          </div>
        </Card>
      </div>

      {/* Root Cause & Corrective Action */}
      {(claim.root_cause || claim.corrective_action) && (
        <Card>
          <div className="p-4 space-y-3">
            {claim.root_cause && (
              <div>
                <h4 className="text-sm font-semibold text-gray-600">{t('claimDetail.rootCause')}</h4>
                <p className="text-sm text-gray-800 mt-1">{claim.root_cause}</p>
              </div>
            )}
            {claim.corrective_action && (
              <div>
                <h4 className="text-sm font-semibold text-gray-600">{t('claimDetail.correctiveAction')}</h4>
                <p className="text-sm text-gray-800 mt-1">{claim.corrective_action}</p>
              </div>
            )}
          </div>
        </Card>
      )}

      {/* Response Form */}
      {claim.claim_status !== 'cerrada' && (
        <Card>
          <div className="p-4 space-y-4">
            <h3 className="font-semibold text-gray-800">{t('claimDetail.respondClient')}</h3>
            <textarea
              className="w-full px-3 py-2 border border-gray-300 rounded-lg text-sm focus:ring-2 focus:ring-blue-500"
              rows={4}
              placeholder={t('claimDetail.responsePlaceholder')}
              value={responseText}
              onChange={e => setResponseText(e.target.value)}
            />
            <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
              <div>
                <label className="block text-sm font-medium text-gray-700 mb-1">{t('claimDetail.rootCause')}</label>
                <input
                  type="text"
                  className="w-full px-3 py-2 border border-gray-300 rounded-lg text-sm"
                  placeholder={t('claimDetail.rootCausePlaceholder')}
                  value={rootCause}
                  onChange={e => setRootCause(e.target.value)}
                />
              </div>
              <div>
                <label className="block text-sm font-medium text-gray-700 mb-1">{t('claimDetail.correctiveAction')}</label>
                <input
                  type="text"
                  className="w-full px-3 py-2 border border-gray-300 rounded-lg text-sm"
                  placeholder={t('claimDetail.correctiveActionPlaceholder')}
                  value={correctiveAction}
                  onChange={e => setCorrectiveAction(e.target.value)}
                />
              </div>
            </div>
            <div className="flex gap-2">
              <Button onClick={handleRespond} disabled={sending || !responseText.trim()}>
                <Send className="w-4 h-4 mr-1" />
                {sending ? t('claimDetail.sending') : t('claimDetail.sendResponse')}
              </Button>
              {claim.claim_status === 'respuesta' && (
                <Button onClick={handleClose}>
                  <CheckCircle className="w-4 h-4 mr-1" />
                  {t('claimDetail.closeClaim')}
                </Button>
              )}
            </div>
          </div>
        </Card>
      )}
    </div>
  )
}
