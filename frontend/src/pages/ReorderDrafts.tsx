/**
 * ReorderDrafts — Migration 144
 * Borradores automáticos de pedidos de reaprovisionamiento.
 * Generados por sp_generate_reorder_drafts cuando stock < min_stock.
 */
import { useState, useEffect, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import { normalizeApiList } from '../utils/normalizeApiList'
import { ShoppingCart, RefreshCw, Send, Check, Package, AlertTriangle } from 'lucide-react'
import { spareParts, getErrorMessage } from '../services/api'

 
type R = Record<string, any>

const URGENCY_COLORS: Record<string, string> = {
  critical: 'bg-red-500/20 text-red-300',
  high: 'bg-orange-500/20 text-orange-300',
  normal: 'bg-blue-500/20 text-blue-300',
  low: 'bg-gray-500/20 text-gray-400',
}

const STATUS_COLORS: Record<string, string> = {
  draft: 'bg-slate-500/20 text-slate-300',
  sent: 'bg-blue-500/20 text-blue-300',
  confirmed: 'bg-amber-500/20 text-amber-300',
  received: 'bg-green-500/20 text-green-300',
  cancelled: 'bg-red-500/20 text-red-400',
}

export default function ReorderDrafts() {
  const { t } = useTranslation()
  const [drafts, setDrafts] = useState<R[]>([])
  const [loading, setLoading] = useState(true)
  const [generating, setGenerating] = useState(false)
  const [filter, setFilter] = useState<string>('')
  const [error, setError] = useState('')

  const load = useCallback(async () => {
    try {
      setLoading(true)
      const data = await spareParts.reorderDrafts(filter ? { status: filter } : undefined)
      setDrafts(normalizeApiList(data))
    } catch (e) { setError(getErrorMessage(e)) }
    finally { setLoading(false) }
  }, [filter])

  useEffect(() => { load() }, [load])

  const handleGenerate = async () => {
    try {
      setGenerating(true)
      const result = await spareParts.generateReorderDrafts()
      alert(`Generados ${result.generated_count} borradores de pedido`)
      load()
    } catch (e) { setError(getErrorMessage(e)) }
    finally { setGenerating(false) }
  }

  const handleStatusChange = async (id: string, status: string) => {
    try {
      await spareParts.updateDraftStatus(id, status)
      load()
    } catch (e) { setError(getErrorMessage(e)) }
  }

  return (
    <div className="p-6 space-y-6">
      <div className="flex items-center justify-between">
        <div className="flex items-center gap-3">
          <ShoppingCart className="w-6 h-6 text-blue-400" />
          <h1 className="text-2xl font-bold text-white">{t('reorderDrafts.title')}</h1>
        </div>
        <div className="flex gap-2">
          <select
            className="bg-slate-700 text-white rounded px-3 py-2 text-sm"
            value={filter}
            onChange={e => setFilter(e.target.value)}
          >
            <option value="">{t('common.all')}</option>
            <option value="draft">{t('reorderDrafts.statusDraft')}</option>
            <option value="sent">{t('reorderDrafts.statusSent')}</option>
            <option value="confirmed">{t('reorderDrafts.statusConfirmed')}</option>
            <option value="received">{t('reorderDrafts.statusReceived')}</option>
          </select>
          <button
            onClick={handleGenerate}
            disabled={generating}
            className="flex items-center gap-2 bg-blue-600 hover:bg-blue-500 text-white px-4 py-2 rounded text-sm disabled:opacity-50"
          >
            <RefreshCw className={`w-4 h-4 ${generating ? 'animate-spin' : ''}`} />
            {t('reorderDrafts.generateOrders')}
          </button>
        </div>
      </div>

      {error && (
        <div className="bg-red-500/20 text-red-300 p-3 rounded text-sm flex items-center justify-between">
          <span>{error}</span>
          <button onClick={() => { setError(''); load() }} className="text-xs underline hover:text-red-200">{t('certificatesList.retry')}</button>
        </div>
      )}

      {/* Stats */}
      <div className="grid grid-cols-4 gap-4">
        {['draft', 'sent', 'confirmed', 'received'].map(s => {
          const count = drafts.filter(d => d.status === s).length
          const total = drafts.filter(d => d.status === s).reduce((acc, d) => acc + (d.total_cost_eur || 0), 0)
          return (
            <div key={s} className="bg-slate-800 rounded-lg p-4">
              <div className="text-sm text-slate-400 capitalize">{s === 'draft' ? t('reorderDrafts.statusDraft') : s === 'sent' ? t('reorderDrafts.statusSent') : s === 'confirmed' ? t('reorderDrafts.statusConfirmed') : t('reorderDrafts.statusReceived')}</div>
              <div className="text-2xl font-bold text-white">{count}</div>
              <div className="text-xs text-slate-500">{total.toFixed(0)} EUR</div>
            </div>
          )
        })}
      </div>

      {/* Table */}
      <div className="bg-slate-800 rounded-lg overflow-hidden">
        <table className="w-full text-sm">
          <thead className="bg-slate-700 text-slate-300">
            <tr>
              <th className="px-4 py-3 text-left">{t('reorderDrafts.component')}</th>
              <th className="px-4 py-3 text-left">{t('reorderDrafts.supplier')}</th>
              <th className="px-4 py-3 text-center">{t('reorderDrafts.quantity')}</th>
              <th className="px-4 py-3 text-center">{t('reorderDrafts.currentStock')}</th>
              <th className="px-4 py-3 text-center">Min</th>
              <th className="px-4 py-3 text-right">{t('reorderDrafts.estimatedCost')}</th>
              <th className="px-4 py-3 text-center">{t('reorderDrafts.urgency')}</th>
              <th className="px-4 py-3 text-center">{t('common.status')}</th>
              <th className="px-4 py-3 text-center">{t('common.actions')}</th>
            </tr>
          </thead>
          <tbody>
            {loading ? (
              <tr><td colSpan={9} className="text-center py-8 text-slate-400">{t('common.loading')}</td></tr>
            ) : drafts.length === 0 ? (
              <tr><td colSpan={9} className="text-center py-8 text-slate-500">
                <Package className="w-8 h-8 mx-auto mb-2 opacity-50" />
                {t('reorderDrafts.noDrafts')}
              </td></tr>
            ) : drafts.map((d: R) => (
              <tr key={d.id} className="border-t border-slate-700 hover:bg-slate-700/50">
                <td className="px-4 py-3 text-white">{d.component_name || d.component_def_id?.slice(0, 8)}</td>
                <td className="px-4 py-3 text-slate-300">{d.supplier_name || '—'}</td>
                <td className="px-4 py-3 text-center text-white font-mono">{d.quantity_needed}</td>
                <td className="px-4 py-3 text-center">
                  <span className={d.current_stock === 0 ? 'text-red-400 font-bold' : 'text-yellow-300'}>
                    {d.current_stock}
                  </span>
                </td>
                <td className="px-4 py-3 text-center text-slate-400">{d.min_stock_level}</td>
                <td className="px-4 py-3 text-right text-white">
                  {d.total_cost_eur ? `${d.total_cost_eur.toFixed(2)} EUR` : '—'}
                </td>
                <td className="px-4 py-3 text-center">
                  <span className={`px-2 py-1 rounded text-xs ${URGENCY_COLORS[d.urgency] || ''}`}>
                    {d.urgency === 'critical' ? t('reorderDrafts.urgencyCritical') : d.urgency === 'high' ? t('reorderDrafts.urgencyHigh') : d.urgency === 'normal' ? t('reorderDrafts.urgencyNormal') : t('reorderDrafts.urgencyLow')}
                  </span>
                </td>
                <td className="px-4 py-3 text-center">
                  <span className={`px-2 py-1 rounded text-xs ${STATUS_COLORS[d.status] || ''}`}>
                    {d.status}
                  </span>
                </td>
                <td className="px-4 py-3 text-center">
                  <div className="flex gap-1 justify-center">
                    {d.status === 'draft' && (
                      <button onClick={() => handleStatusChange(d.id, 'sent')}
                        className="p-1 hover:bg-blue-500/20 rounded" title={t('reorderDrafts.sendTitle')} aria-label={t('reorderDrafts.sendTitle')}>
                        <Send className="w-4 h-4 text-blue-400" />
                      </button>
                    )}
                    {d.status === 'sent' && (
                      <button onClick={() => handleStatusChange(d.id, 'confirmed')}
                        className="p-1 hover:bg-amber-500/20 rounded" title={t('reorderDrafts.confirmar')} aria-label={t('reorderDrafts.confirmar')}>
                        <Check className="w-4 h-4 text-amber-400" />
                      </button>
                    )}
                    {d.status === 'confirmed' && (
                      <button onClick={() => handleStatusChange(d.id, 'received')}
                        className="p-1 hover:bg-green-500/20 rounded" title={t('reorderDrafts.recibido')} aria-label={t('reorderDrafts.recibido')}>
                        <Package className="w-4 h-4 text-green-400" />
                      </button>
                    )}
                    {['draft', 'sent'].includes(d.status) && (
                      <button onClick={() => handleStatusChange(d.id, 'cancelled')}
                        className="p-1 hover:bg-red-500/20 rounded" title={t('reorderDrafts.cancelar')} aria-label={t('reorderDrafts.cancelar')}>
                        <AlertTriangle className="w-4 h-4 text-red-400" />
                      </button>
                    )}
                  </div>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </div>
  )
}
