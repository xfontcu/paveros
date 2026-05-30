/**
 * SupplierContracts — Migration 127
 * Supplier Framework Contracts: Contract list, create, detail with price list.
 */
import { useState, useEffect, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import {
  FileText, Search, RefreshCw, Plus, X, AlertTriangle,
  CheckCircle, Calendar, DollarSign, Clock,
} from 'lucide-react'
import api, { getErrorMessage } from '../services/api'

 
type R = Record<string, any>

const STATUS_COLORS: Record<string, string> = {
  borrador: 'bg-gray-500/20 text-gray-300 border-gray-500/30',
  activo: 'bg-green-500/20 text-green-300 border-green-500/30',
  vencido: 'bg-red-500/20 text-red-300 border-red-500/30',
  cancelado: 'bg-orange-500/20 text-orange-300 border-orange-500/30',
}

const getStatusLabels = (t: (key: string) => string): Record<string, string> => ({
  borrador: t('supplierContracts.statusDraft'),
  activo: t('supplierContracts.statusActive'),
  vencido: t('supplierContracts.statusExpired'),
  cancelado: t('supplierContracts.statusCancelled'),
})

const getTypeLabels = (t: (key: string) => string): Record<string, string> => ({
  marco: t('supplierContracts.typeFramework'),
  puntual: t('supplierContracts.typeSpot'),
  anual: t('supplierContracts.typeAnnual'),
})

function StatCard({ icon: Icon, label, value, suffix, color }: {
  icon: typeof FileText; label: string; value: string | number; suffix?: string; color: string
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

export default function SupplierContracts() {
  const { t } = useTranslation()
  useTranslation()
  const statusLabels = getStatusLabels(t)
  const typeLabels = getTypeLabels(t)
  const [items, setItems] = useState<R[]>([])
  const [kpis, setKpis] = useState<R>({})
  const [loading, setLoading] = useState(false)
  const [error, setError] = useState('')
  const [search, setSearch] = useState('')
  const [filterStatus, setFilterStatus] = useState('')
  const [showCreate, setShowCreate] = useState(false)
  const [detail, setDetail] = useState<R | null>(null)
  const [priceList, setPriceList] = useState<R[]>([])

  const [form, setForm] = useState({
    supplier_id: '', title: '', contract_type: 'marco',
    start_date: '', end_date: '', total_value_eur: 0, payment_terms_days: 30, notes: '',
  })

  const load = useCallback(async () => {
    setLoading(true)
    setError('')
    try {
      const params = new URLSearchParams()
      if (search) params.set('search', search)
      if (filterStatus) params.set('status', filterStatus)
      const [dashRes, listRes] = await Promise.all([
        api.get('/procurement/contracts/dashboard'),
        api.get(`/procurement/contracts/?${params.toString()}`),
      ])
      setKpis(dashRes.data.kpis || {})
      setItems(listRes.data.items || [])
    } catch (e) { setError(getErrorMessage(e)) }
    finally { setLoading(false) }
  }, [search, filterStatus])

  useEffect(() => { load() }, [load])

  const openDetail = async (item: R) => {
    try {
      const res = await api.get(`/procurement/contracts/${item.id}`)
      setDetail(res.data.contract)
      setPriceList(res.data.price_list || [])
    } catch (e) { setError(getErrorMessage(e)) }
  }

  const createContract = async () => {
    try {
      await api.post('/procurement/contracts/', {
        ...form,
        supplier_id: form.supplier_id || undefined,
        total_value_eur: form.total_value_eur || null,
      })
      setShowCreate(false)
      load()
    } catch (e) { setError(getErrorMessage(e)) }
  }

  const fmtEur = (v: number | null | undefined) => {
    if (v == null) return '—'
    return new Intl.NumberFormat('es-ES', { style: 'currency', currency: 'EUR' }).format(v)
  }

  return (
    <div className="min-h-screen bg-[#0a0a0f] text-white p-6 space-y-6">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-2xl font-bold flex items-center gap-3">
            <FileText className="text-purple-400" size={28} />
            {t('supplierContracts.title')}
          </h1>
          <p className="text-gray-600 dark:text-gray-300 text-sm mt-1">{t('supplierContracts.subtitle')}</p>
        </div>
        <div className="flex gap-2">
          <button onClick={load} className="p-2 rounded-lg bg-gray-800 hover:bg-gray-700 transition-colors" aria-label={t('supplierContracts.refresh')}>
            <RefreshCw size={16} className={loading ? 'animate-spin' : ''} />
          </button>
          <button onClick={() => setShowCreate(true)} className="flex items-center gap-2 px-4 py-2 bg-purple-600 hover:bg-purple-500 rounded-lg text-sm font-medium transition-colors">
            <Plus size={16} /> {t('supplierContracts.newContract')}
          </button>
        </div>
      </div>

      {error && <div className="bg-red-500/20 border border-red-500/30 text-red-300 rounded-lg p-3 text-sm">{error}</div>}

      {/* KPIs */}
      <div className="grid grid-cols-2 md:grid-cols-5 gap-4">
        <StatCard icon={CheckCircle} label={t('supplierContracts.kpiActive')} value={kpis.active ?? 0} color="green" />
        <StatCard icon={AlertTriangle} label={t('supplierContracts.kpiExpiringSoon')} value={kpis.expiring_soon ?? 0} color="yellow" />
        <StatCard icon={Calendar} label={t('supplierContracts.kpiExpired')} value={kpis.expired ?? 0} color="red" />
        <StatCard icon={DollarSign} label={t('supplierContracts.kpiTotalValue')} value={fmtEur(kpis.total_value_eur)} color="blue" />
        <StatCard icon={DollarSign} label={t('supplierContracts.kpiConsumed')} value={fmtEur(kpis.consumed_value_eur)} color="purple" />
      </div>

      {/* Detail */}
      {detail ? (
        <div className="space-y-4">
          <button onClick={() => setDetail(null)} className="text-sm text-blue-400 hover:text-blue-300">
            &larr; {t('supplierContracts.backToList')}
          </button>
          <div className="bg-gray-900/50 rounded-xl border border-gray-800 p-6">
            <div className="flex justify-between items-start mb-4">
              <div>
                <span className="text-gray-600 dark:text-gray-300 text-xs">{detail.contract_code}</span>
                <h2 className="text-xl font-bold">{detail.title}</h2>
              </div>
              <span className={`px-3 py-1 rounded-full text-xs border ${STATUS_COLORS[detail.status] || ''}`}>
                {statusLabels[detail.status] || detail.status}
              </span>
            </div>
            <div className="grid grid-cols-2 md:grid-cols-4 gap-4 text-sm mb-6">
              <div><span className="text-gray-600 dark:text-gray-300">{t('supplierContracts.detailSupplier')}:</span> {detail.supplier_name || '—'}</div>
              <div><span className="text-gray-600 dark:text-gray-300">{t('supplierContracts.detailType')}:</span> {typeLabels[detail.contract_type] || detail.contract_type}</div>
              <div><span className="text-gray-600 dark:text-gray-300">{t('supplierContracts.detailStartDate')}:</span> {detail.start_date || '—'}</div>
              <div><span className="text-gray-600 dark:text-gray-300">{t('supplierContracts.detailEndDate')}:</span> {detail.end_date || '—'}</div>
              <div><span className="text-gray-600 dark:text-gray-300">{t('supplierContracts.detailTotalValue')}:</span> {fmtEur(detail.total_value_eur)}</div>
              <div><span className="text-gray-600 dark:text-gray-300">{t('supplierContracts.detailConsumed')}:</span> {fmtEur(detail.consumed_value_eur)}</div>
              <div><span className="text-gray-600 dark:text-gray-300">{t('supplierContracts.detailConsumedPercent')}:</span> {detail.consumed_pct != null ? Number(detail.consumed_pct).toFixed(1) + '%' : '—'}</div>
              <div><span className="text-gray-600 dark:text-gray-300">{t('supplierContracts.detailDaysToExpiry')}:</span> <span className={detail.days_to_expiry <= 30 ? 'text-yellow-400' : ''}>{detail.days_to_expiry ?? '—'}</span></div>
            </div>

            {/* Consumed bar */}
            {detail.total_value_eur > 0 && (
              <div className="mb-6">
                <div className="flex justify-between text-xs text-gray-600 dark:text-gray-300 mb-1">
                  <span>{t('supplierContracts.consumed')}</span>
                  <span>{Number(detail.consumed_pct || 0).toFixed(1)}%</span>
                </div>
                <div className="h-3 bg-gray-800 rounded-full overflow-hidden">
                  <div
                    className={`h-full rounded-full transition-all ${Number(detail.consumed_pct || 0) > 90 ? 'bg-red-500' : Number(detail.consumed_pct || 0) > 70 ? 'bg-yellow-500' : 'bg-green-500'}`}
                    style={{ width: `${Math.min(100, Number(detail.consumed_pct || 0))}%` }}
                  />
                </div>
              </div>
            )}

            {/* Price list */}
            {priceList.length > 0 && (
              <>
                <h3 className="text-sm font-semibold mb-2">{t('supplierContracts.priceListTitle')} ({priceList.length})</h3>
                <table className="w-full text-sm">
                  <thead><tr className="border-b border-gray-800 text-gray-600 dark:text-gray-300 text-xs">
                    <th className="text-left p-2">{t('supplierContracts.tableCode')}</th><th className="text-left p-2">{t('supplierContracts.tableService')}</th><th className="p-2">{t('supplierContracts.tablePrice')}</th><th className="p-2">{t('supplierContracts.tableUnit')}</th><th className="p-2">{t('supplierContracts.tableMinQty')}</th>
                  </tr></thead>
                  <tbody>
                    {priceList.map((p: R, i: number) => (
                      <tr key={i} className="border-b border-gray-800/30">
                        <td className="p-2 font-mono text-xs text-gray-500 dark:text-gray-400">{p.service_code || '—'}</td>
                        <td className="p-2">{p.service_name}</td>
                        <td className="p-2 text-center">{fmtEur(p.unit_price_eur)}</td>
                        <td className="p-2 text-center">{p.price_unit}</td>
                        <td className="p-2 text-center">{p.min_quantity ?? '—'}</td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </>
            )}
          </div>
        </div>
      ) : (
        <>
          {/* Filters */}
          <div className="flex flex-wrap gap-3">
            <div className="relative flex-1 min-w-[200px]">
              <Search size={16} className="absolute left-3 top-2.5 text-gray-600 dark:text-gray-300" />
              <input value={search} onChange={(e) => setSearch(e.target.value)} placeholder={t('supplierContracts.buscarPorTituloCodigoOProveedor')} className="w-full bg-gray-900/50 border border-gray-800 rounded-lg pl-9 pr-3 py-2 text-sm focus:outline-none focus:border-blue-500" />
            </div>
            <select value={filterStatus} onChange={(e) => setFilterStatus(e.target.value)} className="bg-gray-900/50 border border-gray-800 rounded-lg px-3 py-2 text-sm">
              <option value="">{t('supplierContracts.allStatuses')}</option>
              {Object.entries(statusLabels).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
            </select>
          </div>

          {/* Table */}
          <div className="bg-gray-900/50 rounded-xl border border-gray-800 overflow-hidden">
            <table className="w-full text-sm">
              <thead>
                <tr className="border-b border-gray-800 text-gray-600 dark:text-gray-300 text-xs uppercase">
                  <th className="text-left p-3">{t('supplierContracts.tableCode')}</th>
                  <th className="text-left p-3">{t('supplierContracts.tableTitle')}</th>
                  <th className="text-left p-3">{t('supplierContracts.tableSupplier')}</th>
                  <th className="text-left p-3">{t('supplierContracts.tableType')}</th>
                  <th className="text-left p-3">{t('supplierContracts.tableStatus')}</th>
                  <th className="text-right p-3">{t('supplierContracts.tableValue')}</th>
                  <th className="text-center p-3">{t('supplierContracts.tablePercentConsumed')}</th>
                  <th className="text-center p-3">{t('supplierContracts.tableExpiry')}</th>
                </tr>
              </thead>
              <tbody>
                {items.map((item: R) => (
                  <tr key={item.id} onClick={() => openDetail(item)} className="border-b border-gray-800/50 hover:bg-gray-800/30 cursor-pointer transition-colors">
                    <td className="p-3 font-mono text-purple-400 text-xs">{item.contract_code}</td>
                    <td className="p-3 font-medium">{item.title}</td>
                    <td className="p-3 text-gray-500 dark:text-gray-400">{item.supplier_name || '—'}</td>
                    <td className="p-3">{typeLabels[item.contract_type] || item.contract_type}</td>
                    <td className="p-3"><span className={`px-2 py-0.5 rounded-full text-xs border ${STATUS_COLORS[item.status] || ''}`}>{statusLabels[item.status] || item.status}</span></td>
                    <td className="p-3 text-right">{fmtEur(item.total_value_eur)}</td>
                    <td className="p-3 text-center">{item.consumed_pct != null ? Number(item.consumed_pct).toFixed(0) + '%' : '—'}</td>
                    <td className="p-3 text-center">
                      {item.expiring_soon ? (
                        <span className="flex items-center justify-center gap-1 text-yellow-400 text-xs"><Clock size={12} /> {item.days_to_expiry}d</span>
                      ) : (
                        <span className="text-gray-600 dark:text-gray-300 text-xs">{item.end_date || '—'}</span>
                      )}
                    </td>
                  </tr>
                ))}
                {!items.length && !loading && (
                  <tr><td colSpan={8} className="p-8 text-center text-gray-600 dark:text-gray-300">{t('supplierContracts.noContracts')}</td></tr>
                )}
              </tbody>
            </table>
          </div>
        </>
      )}

      {/* Create Modal */}
      {showCreate && (
        <div className="fixed inset-0 bg-black/60 flex items-center justify-center z-50 p-4">
          <div className="bg-gray-900 rounded-2xl border border-gray-700 w-full max-w-lg p-6 space-y-4">
            <div className="flex justify-between items-center">
              <h3 className="text-lg font-bold">{t('supplierContracts.createModalTitle')}</h3>
              <button onClick={() => setShowCreate(false)}><X size={18} /></button>
            </div>
            <input value={form.title} onChange={(e) => setForm({ ...form, title: e.target.value })} placeholder={t('supplierContracts.titlePlaceholder')} className="w-full bg-gray-800 border border-gray-700 rounded-lg px-3 py-2 text-sm" />
            <div className="grid grid-cols-2 gap-3">
              <select value={form.contract_type} onChange={(e) => setForm({ ...form, contract_type: e.target.value })} className="bg-gray-800 border border-gray-700 rounded-lg px-3 py-2 text-sm">
                {Object.entries(typeLabels).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
              </select>
              <input type="number" value={form.payment_terms_days} onChange={(e) => setForm({ ...form, payment_terms_days: Number(e.target.value) })} placeholder={t('supplierContracts.paymentTermsDaysPlaceholder')} className="bg-gray-800 border border-gray-700 rounded-lg px-3 py-2 text-sm" />
              <input type="date" value={form.start_date} onChange={(e) => setForm({ ...form, start_date: e.target.value })} className="bg-gray-800 border border-gray-700 rounded-lg px-3 py-2 text-sm" />
              <input type="date" value={form.end_date} onChange={(e) => setForm({ ...form, end_date: e.target.value })} className="bg-gray-800 border border-gray-700 rounded-lg px-3 py-2 text-sm" />
              <input type="number" value={form.total_value_eur || ''} onChange={(e) => setForm({ ...form, total_value_eur: Number(e.target.value) })} placeholder={t('supplierContracts.totalValueEurPlaceholder')} className="bg-gray-800 border border-gray-700 rounded-lg px-3 py-2 text-sm" />
            </div>
            <textarea value={form.notes} onChange={(e) => setForm({ ...form, notes: e.target.value })} placeholder={t('supplierContracts.notesPlaceholder')} rows={2} className="w-full bg-gray-800 border border-gray-700 rounded-lg px-3 py-2 text-sm" />
            <button onClick={createContract} disabled={!form.title || !form.start_date || !form.end_date} className="w-full py-2 bg-purple-600 hover:bg-purple-500 disabled:bg-gray-700 rounded-lg text-sm font-medium transition-colors">
              {t('supplierContracts.createButton')}
            </button>
          </div>
        </div>
      )}
    </div>
  )
}
