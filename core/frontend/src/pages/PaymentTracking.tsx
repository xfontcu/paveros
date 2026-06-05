/**
 * PaymentTracking — Migration 122
 * Payment Tracking (Control de Cobros): Aging chart, overdue list, register payments.
 */
import { useState, useEffect, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import {
  Banknote, BarChart3, AlertTriangle, Clock, CheckCircle,
  RefreshCw, Plus, X, Bell, DollarSign,
} from 'lucide-react'
import api, { getErrorMessage } from '../services/api'

 
type R = Record<string, any>

// NOTE: BUCKET_LABELS values will be translated via t() in JSX only, not here
const BUCKET_LABELS: Record<string, string> = {
  cobrada: 'cobrada',
  al_dia: 'alDia',
  '30_60_dias': '30_60Dias',
  '60_90_dias': '60_90Dias',
  mas_90_dias: 'mas90Dias',
}

const BUCKET_COLORS: Record<string, string> = {
  cobrada: 'bg-green-500',
  al_dia: 'bg-blue-500',
  '30_60_dias': 'bg-yellow-500',
  '60_90_dias': 'bg-orange-500',
  mas_90_dias: 'bg-red-500',
}

const BUCKET_BADGE_COLORS: Record<string, string> = {
  cobrada: 'bg-green-500/20 text-green-300',
  al_dia: 'bg-blue-500/20 text-blue-300',
  '30_60_dias': 'bg-yellow-500/20 text-yellow-300',
  '60_90_dias': 'bg-orange-500/20 text-orange-300',
  mas_90_dias: 'bg-red-500/20 text-red-300',
}

function StatCard({ icon: Icon, label, value, suffix, color }: {
  icon: typeof Banknote; label: string; value: string | number; suffix?: string; color: string
}) {
  const colors: Record<string, string> = {
    blue: 'from-blue-500/20 to-blue-600/5 border-blue-500/30',
    green: 'from-green-500/20 to-green-600/5 border-green-500/30',
    yellow: 'from-yellow-500/20 to-yellow-600/5 border-yellow-500/30',
    red: 'from-red-500/20 to-red-600/5 border-red-500/30',
    purple: 'from-purple-500/20 to-purple-600/5 border-purple-500/30',
  }
  const iconColors: Record<string, string> = {
    blue: 'text-blue-400', green: 'text-green-400', yellow: 'text-yellow-400',
    red: 'text-red-400', purple: 'text-purple-400',
  }
  return (
    <div className={`rounded-xl border bg-gradient-to-br p-4 ${colors[color] || colors.blue}`}>
      <div className="flex items-center gap-3">
        <Icon size={20} className={iconColors[color] || 'text-gray-500 dark:text-gray-400'} />
        <span className="text-sm text-gray-500 dark:text-gray-400">{label}</span>
      </div>
      <p className="text-2xl font-bold text-white mt-2">
        {value}{suffix && <span className="text-sm text-gray-500 dark:text-gray-400 ml-1">{suffix}</span>}
      </p>
    </div>
  )
}


export default function PaymentTracking() {
  const { t } = useTranslation()
  const [tab, setTab] = useState<'aging' | 'overdue' | 'entries'>('aging')
  const [agingItems, setAgingItems] = useState<R[]>([])
  const [agingSummary, setAgingSummary] = useState<R[]>([])
  const [overdue, setOverdue] = useState<R[]>([])
  const [entries, setEntries] = useState<R[]>([])
  const [dashStats, setDashStats] = useState<R>({})
  const [loading, setLoading] = useState(true)
  const [showPaymentModal, setShowPaymentModal] = useState<R | null>(null)

  const fetchData = useCallback(async () => {
    setLoading(true)
    try {
      const [agingRes, summRes, overdueRes, entriesRes, statsRes] = await Promise.all([
        api.get('/payments/aging'),
        api.get('/payments/aging/summary'),
        api.get('/payments/overdue'),
        api.get('/payments/entries'),
        api.get('/payments/dashboard'),
      ])
      setAgingItems(agingRes.data?.items || [])
      setAgingSummary(summRes.data?.buckets || [])
      setOverdue(overdueRes.data?.items || [])
      setEntries(entriesRes.data?.items || [])
      setDashStats(statsRes.data || {})
    } catch {
      // handled by empty state
    } finally {
      setLoading(false)
    }
  }, [])

  useEffect(() => { fetchData() }, [fetchData])

  const sendReminder = async (invoiceId: string) => {
    try {
      await api.post('/payments/reminders', { invoice_id: invoiceId })
      fetchData()
    } catch {
      // silently handled
    }
  }

  const fmtEur = (v: number | null | undefined) =>
    v != null ? new Intl.NumberFormat('es-ES', { style: 'currency', currency: 'EUR' }).format(v) : '-'

  // Aging bar chart max
  const maxBucket = Math.max(...agingSummary.map(b => b.total_remaining_eur || 0), 1)

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-2xl font-bold text-white flex items-center gap-3">
            <Banknote className="text-emerald-400" size={28} />
            {t('paymentTracking.title', 'Control de Cobros')}
          </h1>
          <p className="text-sm text-gray-500 dark:text-gray-400 mt-1">
            {t('paymentTracking.subtitle')}
          </p>
        </div>
        <button onClick={fetchData} className="p-2 rounded-lg bg-gray-700 text-gray-500 dark:text-gray-400 hover:bg-gray-600" aria-label={t('paymentTracking.refreshButton')}>
          <RefreshCw size={18} className={loading ? 'animate-spin' : ''} />
        </button>
      </div>

      {/* Stats */}
      <div className="grid grid-cols-2 md:grid-cols-5 gap-4">
        <StatCard icon={Clock} label={t('paymentTracking.pendingCount')} value={dashStats.pending_count ?? 0} color="yellow" />
        <StatCard icon={DollarSign} label={t('paymentTracking.pendienteEur')} value={fmtEur(dashStats.total_pending_eur)} color="red" />
        <StatCard icon={CheckCircle} label={t('paymentTracking.cobradas')} value={dashStats.paid_count ?? 0} color="green" />
        <StatCard icon={Banknote} label={t('paymentTracking.cobradoEur')} value={fmtEur(dashStats.total_collected_eur)} color="blue" />
        <StatCard icon={AlertTriangle} label={t('paymentTracking.criticoOverdue')} value={dashStats.critical_overdue_count ?? 0} color="red" />
      </div>

      {/* Aging Chart */}
      <div className="bg-gray-800/50 border border-gray-700/50 rounded-xl p-6">
        <h3 className="text-sm font-semibold text-gray-300 mb-4 flex items-center gap-2">
          <BarChart3 size={16} /> {t('paymentTracking.agingByRange')}
        </h3>
        <div className="space-y-3">
          {agingSummary.map(bucket => {
            const bucketKey = BUCKET_LABELS[bucket.aging_bucket] || bucket.aging_bucket
            return (
              <div key={bucket.aging_bucket} className="flex items-center gap-3">
                <span className="w-24 text-xs text-gray-500 dark:text-gray-400 text-right">
                  {t(`paymentTracking.bucket_${bucketKey}`)}
                </span>
                <div className="flex-1 h-6 bg-gray-700/50 rounded-full overflow-hidden relative">
                  <div
                    className={`h-full rounded-full ${BUCKET_COLORS[bucket.aging_bucket] || 'bg-gray-500'}`}
                    style={{ width: `${((bucket.total_remaining_eur || 0) / maxBucket) * 100}%` }}
                  />
                  <span className="absolute right-2 top-1/2 -translate-y-1/2 text-xs text-white font-medium">
                    {fmtEur(bucket.total_remaining_eur)} ({bucket.invoice_count})
                  </span>
                </div>
              </div>
            )
          })}
          {agingSummary.length === 0 && (
            <p className="text-center text-gray-600 dark:text-gray-300 text-sm py-4">{t('paymentTracking.noAgingData')}</p>
          )}
        </div>
      </div>

      {/* Tabs */}
      <div className="flex gap-1 bg-gray-800 rounded-lg p-1 w-fit">
        {([
          { key: 'aging', label: t('paymentTracking.todasLasFacturas') },
          { key: 'overdue', label: t('paymentTracking.morosas') },
          { key: 'entries', label: t('paymentTracking.pagosRegistrados') },
        ] as const).map(item => (
          <button key={item.key} onClick={() => setTab(item.key)}
            className={`px-4 py-2 rounded-md text-sm font-medium transition-colors ${
              tab === item.key ? 'bg-gray-700 text-white' : 'text-gray-500 dark:text-gray-400 hover:text-white'
            }`}>
            {item.label}
          </button>
        ))}
      </div>

      {/* Aging / Overdue table */}
      {(tab === 'aging' || tab === 'overdue') && (
        <div className="bg-gray-800/50 border border-gray-700/50 rounded-xl overflow-hidden">
          <table className="w-full text-sm">
            <thead className="bg-gray-800/80 text-gray-500 dark:text-gray-400 text-xs uppercase">
              <tr>
                <th className="px-4 py-3 text-left">{t('paymentTracking.invoice')}</th>
                <th className="px-4 py-3 text-left">{t('paymentTracking.customer')}</th>
                <th className="px-4 py-3 text-right">{t('paymentTracking.totalEur')}</th>
                <th className="px-4 py-3 text-right">{t('paymentTracking.paidEur')}</th>
                <th className="px-4 py-3 text-right">{t('paymentTracking.pendienteEur')}</th>
                <th className="px-4 py-3 text-center">{t('paymentTracking.days')}</th>
                <th className="px-4 py-3 text-center">{t('paymentTracking.bucket')}</th>
                <th className="px-4 py-3 text-center">{t('paymentTracking.actions')}</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-gray-700/50">
              {(tab === 'overdue' ? overdue : agingItems).map(inv => {
                const bucketKey = BUCKET_LABELS[inv.aging_bucket] || inv.aging_bucket
                return (
                  <tr key={inv.id} className="hover:bg-gray-700/30 transition-colors">
                    <td className="px-4 py-3 text-white font-mono text-xs">{inv.invoice_code}</td>
                    <td className="px-4 py-3 text-gray-300">{inv.customer_name || '-'}</td>
                    <td className="px-4 py-3 text-right text-gray-300">{fmtEur(inv.total_eur)}</td>
                    <td className="px-4 py-3 text-right text-green-400">{fmtEur(inv.paid_amount_eur)}</td>
                    <td className="px-4 py-3 text-right text-white font-medium">{fmtEur(inv.remaining_eur)}</td>
                    <td className="px-4 py-3 text-center text-gray-500 dark:text-gray-400">{inv.days_since_invoice}d</td>
                    <td className="px-4 py-3 text-center">
                      <span className={`px-2 py-0.5 rounded-full text-xs font-medium ${BUCKET_BADGE_COLORS[inv.aging_bucket] || ''}`}>
                        {t(`paymentTracking.bucket_${bucketKey}`)}
                      </span>
                    </td>
                    <td className="px-4 py-3 text-center">
                      <div className="flex items-center justify-center gap-2">
                        {inv.remaining_eur > 0 && (
                          <>
                            <button
                              onClick={() => setShowPaymentModal(inv)}
                              className="p-1 text-green-400 hover:text-green-300"
                              title={t('paymentTracking.registerPayment')}
                            >
                              <Plus size={14} />
                            </button>
                            <button
                              onClick={() => sendReminder(inv.id)}
                              className="p-1 text-yellow-400 hover:text-yellow-300"
                              title={t('paymentTracking.sendReminder')}
                            >
                              <Bell size={14} />
                            </button>
                          </>
                        )}
                      </div>
                    </td>
                  </tr>
                )
              })}
            </tbody>
          </table>
          {(tab === 'overdue' ? overdue : agingItems).length === 0 && (
            <p className="text-center text-gray-600 dark:text-gray-300 py-8">{t('paymentTracking.noInvoices')}</p>
          )}
        </div>
      )}

      {/* Entries table */}
      {tab === 'entries' && (
        <div className="bg-gray-800/50 border border-gray-700/50 rounded-xl overflow-hidden">
          <table className="w-full text-sm">
            <thead className="bg-gray-800/80 text-gray-500 dark:text-gray-400 text-xs uppercase">
              <tr>
                <th className="px-4 py-3 text-left">{t('paymentTracking.invoice')}</th>
                <th className="px-4 py-3 text-right">{t('paymentTracking.amountEur')}</th>
                <th className="px-4 py-3 text-left">{t('paymentTracking.paymentDateColumn')}</th>
                <th className="px-4 py-3 text-left">{t('paymentTracking.method')}</th>
                <th className="px-4 py-3 text-left">{t('paymentTracking.referenceColumn')}</th>
                <th className="px-4 py-3 text-left">{t('paymentTracking.registeredByColumn')}</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-gray-700/50">
              {entries.map(item => (
                <tr key={item.id} className="hover:bg-gray-700/30 transition-colors">
                  <td className="px-4 py-3 text-white font-mono text-xs">{item.invoice_code}</td>
                  <td className="px-4 py-3 text-right text-green-400 font-medium">{fmtEur(item.amount_eur)}</td>
                  <td className="px-4 py-3 text-gray-300 text-xs">
                    {item.payment_date ? new Date(item.payment_date).toLocaleDateString('es-ES') : '-'}
                  </td>
                  <td className="px-4 py-3 text-gray-500 dark:text-gray-400 text-xs capitalize">{item.payment_method}</td>
                  <td className="px-4 py-3 text-gray-500 dark:text-gray-400 text-xs">{item.reference || '-'}</td>
                  <td className="px-4 py-3 text-gray-500 dark:text-gray-400 text-xs">{item.registered_by_name || '-'}</td>
                </tr>
              ))}
            </tbody>
          </table>
          {entries.length === 0 && (
            <p className="text-center text-gray-600 dark:text-gray-300 py-8">{t('paymentTracking.noPayments')}</p>
          )}
        </div>
      )}

      {/* Payment Modal */}
      {showPaymentModal && (
        <RegisterPaymentModal
          invoice={showPaymentModal}
          onClose={() => setShowPaymentModal(null)}
          onCreated={() => { setShowPaymentModal(null); fetchData() }}
        />
      )}
    </div>
  )
}

function RegisterPaymentModal({ invoice, onClose, onCreated }: { invoice: R; onClose: () => void; onCreated: () => void }) {
  const { t } = useTranslation()
  const [form, setForm] = useState({
    amount_eur: String(invoice.remaining_eur ?? ''),
    payment_date: new Date().toISOString().split('T')[0],
    payment_method: 'transferencia',
    reference: '',
    notes: '',
  })
  const [saving, setSaving] = useState(false)
  const [error, setError] = useState('')

  const handleSubmit = async () => {
    if (!form.amount_eur || parseFloat(form.amount_eur) <= 0) { setError(t('paymentTracking.invalidAmount')); return }
    setSaving(true)
    setError('')
    try {
      await api.post('/payments/entries', {
        invoice_id: invoice.id,
        amount_eur: parseFloat(form.amount_eur),
        payment_date: form.payment_date,
        payment_method: form.payment_method,
        reference: form.reference || undefined,
        notes: form.notes || undefined,
      })
      onCreated()
    } catch (e) {
      setError(getErrorMessage(e))
    } finally {
      setSaving(false)
    }
  }

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/60">
      <div className="bg-gray-900 border border-gray-700 rounded-xl p-6 w-full max-w-md shadow-2xl">
        <div className="flex items-center justify-between mb-4">
          <h2 className="text-lg font-bold text-white">{t('paymentTracking.registerPaymentTitle')}</h2>
          <button onClick={onClose} className="text-gray-500 dark:text-gray-400 hover:text-white" aria-label={t('paymentTracking.closeButton')}><X size={20} /></button>
        </div>
        <p className="text-sm text-gray-500 dark:text-gray-400 mb-4">
          {t('paymentTracking.invoice')}: <span className="text-white font-mono">{invoice.invoice_code}</span>
          {' '} | {t('paymentTracking.pendingAmount')}: <span className="text-yellow-400">
            {new Intl.NumberFormat('es-ES', { style: 'currency', currency: 'EUR' }).format(invoice.remaining_eur)}
          </span>
        </p>
        {error && <p className="text-red-400 text-sm mb-3">{error}</p>}
        <div className="space-y-4">
          <div>
            <label className="text-sm text-gray-500 dark:text-gray-400">{t('paymentTracking.amountEurRequired')}</label>
            <input type="number" step="0.01" value={form.amount_eur}
              onChange={e => setForm(f => ({ ...f, amount_eur: e.target.value }))}
              className="w-full mt-1 px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm focus:border-emerald-500 focus:outline-none" />
          </div>
          <div className="grid grid-cols-2 gap-4">
            <div>
              <label className="text-sm text-gray-500 dark:text-gray-400">{t('paymentTracking.paymentDateRequired')}</label>
              <input type="date" value={form.payment_date}
                onChange={e => setForm(f => ({ ...f, payment_date: e.target.value }))}
                className="w-full mt-1 px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm focus:border-emerald-500 focus:outline-none" />
            </div>
            <div>
              <label className="text-sm text-gray-500 dark:text-gray-400">{t('paymentTracking.method')}</label>
              <select value={form.payment_method} onChange={e => setForm(f => ({ ...f, payment_method: e.target.value }))}
                className="w-full mt-1 px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm focus:border-emerald-500 focus:outline-none">
                <option value="transferencia">{t('paymentTracking.transfer')}</option>
                <option value="cheque">{t('paymentTracking.check')}</option>
                <option value="pagare">{t('paymentTracking.promissoryNote')}</option>
                <option value="efectivo">{t('paymentTracking.cash')}</option>
                <option value="compensacion">{t('paymentTracking.compensation')}</option>
              </select>
            </div>
          </div>
          <div>
            <label className="text-sm text-gray-500 dark:text-gray-400">{t('paymentTracking.bankReference')}</label>
            <input value={form.reference} onChange={e => setForm(f => ({ ...f, reference: e.target.value }))}
              className="w-full mt-1 px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm focus:border-emerald-500 focus:outline-none" />
          </div>
          <div>
            <label className="text-sm text-gray-500 dark:text-gray-400">{t('paymentTracking.notes')}</label>
            <input value={form.notes} onChange={e => setForm(f => ({ ...f, notes: e.target.value }))}
              className="w-full mt-1 px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm focus:border-emerald-500 focus:outline-none" />
          </div>
        </div>
        <div className="flex justify-end gap-3 mt-6">
          <button onClick={onClose} className="px-4 py-2 text-gray-500 dark:text-gray-400 hover:text-white text-sm">{t('paymentTracking.cancel')}</button>
          <button onClick={handleSubmit} disabled={saving}
            className="px-4 py-2 bg-emerald-600 text-white rounded-lg hover:bg-emerald-500 text-sm font-medium disabled:opacity-50">
            {saving ? t('paymentTracking.saving') : t('paymentTracking.registerPaymentTitle')}
          </button>
        </div>
      </div>
    </div>
  )
}
