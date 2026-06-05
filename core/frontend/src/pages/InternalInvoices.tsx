/**
 * InternalInvoices.tsx - PaverBD Omega v27 (Migracion 130)
 * Lista de facturas internas interempresariales con workflow de estados.
 * borrador -> enviada -> aceptada -> pagada
 */
import { useState, useMemo } from 'react'
import { normalizeApiList } from '../utils/normalizeApiList'
import { EmptyDropdownNotice } from '../components/ui/EmptyDropdownNotice'
import {
  useInternalInvoices,
  useInterCompanyCompanies,
  useCreateInternalInvoice,
  useAutoGenerateInternalInvoice,
  useSendInternalInvoice,
  useAcceptInternalInvoice,
  usePayInternalInvoice,
} from '../hooks/useApi'
import {
  Receipt, Send, CheckCircle, CreditCard, Plus, Filter, X, Building2,
  ArrowRight, AlertTriangle, FileText, Zap,
} from 'lucide-react'
import { useTranslation } from 'react-i18next'
import clsx from 'clsx'

// ---- Types ----
interface InternalInvoice {
  id: string
  invoice_code: string
  from_company_id: string
  from_company_name: string
  to_company_id: string
  to_company_name: string
  of_id: string | null
  of_number: string | null
  concept: string
  description: string | null
  quantity: number | null
  unit_price_eur: number | null
  subtotal_eur: number
  tax_rate: number
  tax_eur: number
  total_eur: number
  status: string
  issued_at: string | null
  accepted_at: string | null
  paid_at: string | null
  created_at: string
}

interface Company {
  id: string
  name: string
}

// Note: statusConfig and conceptLabels labels are moved to component level for i18n access
// const statusConfig and const conceptLabels will be created inside the component function

export default function InternalInvoices() {
  const { t } = useTranslation()
  const [statusFilter, setStatusFilter] = useState('')
  const [conceptFilter, setConceptFilter] = useState('')
  const [showCreateModal, setShowCreateModal] = useState(false)
  const [autoGenOfId, setAutoGenOfId] = useState('')
  const [showAutoGenModal, setShowAutoGenModal] = useState(false)

  const conceptLabels: Record<string, string> = {
    'Producción': t('internalInvoices.conceptProduccion'),
    'materia_prima': t('internalInvoices.conceptMateriaPrima'),
    'subcontratacion': t('internalInvoices.conceptSubcontratacion'),
    'uso_troquel': t('internalInvoices.conceptUsoTroquel'),
  }

  const filters: Record<string, unknown> = {}
  if (statusFilter) filters.status = statusFilter
  if (conceptFilter) filters.concept = conceptFilter

  const { data: rawData, isLoading } = useInternalInvoices(filters)
  const sendInvoice = useSendInternalInvoice()
  const acceptInvoice = useAcceptInternalInvoice()
  const payInvoice = usePayInternalInvoice()
  const autoGenerate = useAutoGenerateInternalInvoice()

  const items = useMemo(() => {
    const d = rawData as { items?: InternalInvoice[] } | undefined
    return d?.items ?? []
  }, [rawData])

  const total = (rawData as { total?: number } | undefined)?.total ?? 0

  // Stats
  const stats = useMemo(() => {
    return {
      total,
      borrador: items.filter(i => i.status === 'borrador').length,
      enviada: items.filter(i => i.status === 'enviada').length,
      pendiente_pago: items.filter(i => i.status === 'aceptada').length,
      pagada: items.filter(i => i.status === 'pagada').length,
      total_eur: items.reduce((s, i) => s + (i.total_eur || 0), 0),
    }
  }, [items, total])

  const handleAutoGenerate = () => {
    if (!autoGenOfId.trim()) return
    autoGenerate.mutate(autoGenOfId.trim(), {
      onSuccess: () => { setShowAutoGenModal(false); setAutoGenOfId('') },
    })
  }

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-3">
        <div className="flex items-center gap-3">
          <Receipt className="text-paver-blue" size={28} />
          <h1 className="text-2xl font-bold text-gray-800">{t('internalInvoices.title')}</h1>
          <span className="px-2.5 py-0.5 rounded-full bg-paver-blue/10 text-paver-blue text-sm font-semibold">
            {total}
          </span>
        </div>
        <div className="flex items-center gap-2">
          <button
            onClick={() => setShowAutoGenModal(true)}
            className="flex items-center gap-2 px-3 py-2 bg-amber-500 text-white rounded-lg hover:bg-amber-600 transition-colors text-sm font-medium"
          >
            <Zap size={16} />
            {t('internalInvoices.autoGenerate', 'Auto-generar')}
          </button>
          <button
            onClick={() => setShowCreateModal(true)}
            className="flex items-center gap-2 px-4 py-2 bg-paver-blue text-white rounded-lg hover:bg-paver-blue/90 transition-colors text-sm font-medium"
          >
            <Plus size={16} />
            {t('internalInvoices.newInvoice', 'Nueva Factura')}
          </button>
        </div>
      </div>

      {/* Stats */}
      <div className="grid grid-cols-2 lg:grid-cols-5 gap-4">
        <StatCard label={t('internalInvoices.total', 'Total')} value={stats.total} color="blue" icon={Receipt} />
        <StatCard label={t('internalInvoices.drafts', 'Borradores')} value={stats.borrador} color="gray" icon={FileText} />
        <StatCard label={t('internalInvoices.sent', 'Enviadas')} value={stats.enviada} color="blue" icon={Send} />
        <StatCard label={t('internalInvoices.pendingPayment', 'Pdte. Pago')} value={stats.pendiente_pago} color="amber" icon={CreditCard} />
        <StatCard label={t('internalInvoices.totalAmount', 'Importe Total')} value={`${stats.total_eur.toLocaleString('es-ES', { minimumFractionDigits: 2 })} EUR`} color="green" icon={CreditCard} isText />
      </div>

      {/* Filters */}
      <div className="flex flex-col sm:flex-row gap-3 bg-white p-4 rounded-xl shadow-sm border border-gray-100">
        <div className="flex items-center gap-2 text-gray-600 dark:text-gray-300">
          <Filter size={16} />
          <span className="text-sm font-medium">{t('internalInvoices.filters', 'Filtros')}</span>
        </div>
        <select
          value={statusFilter}
          onChange={e => setStatusFilter(e.target.value)}
          className="px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
        >
          <option value="">{t('internalInvoices.allStatuses')}</option>
          <option value="borrador">{t('internalInvoices.statusBorrador')}</option>
          <option value="enviada">{t('internalInvoices.statusEnviada')}</option>
          <option value="aceptada">{t('internalInvoices.statusAceptada')}</option>
          <option value="pagada">{t('internalInvoices.statusPagada')}</option>
          <option value="anulada">{t('internalInvoices.statusAnulada')}</option>
        </select>
        <select
          value={conceptFilter}
          onChange={e => setConceptFilter(e.target.value)}
          className="px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
        >
          <option value="">{t('internalInvoices.allConcepts')}</option>
          <option value="Producción">{t('internalInvoices.conceptProduccion')}</option>
          <option value="materia_prima">{t('internalInvoices.conceptMateriaPrima')}</option>
          <option value="subcontratacion">{t('internalInvoices.conceptSubcontratacion')}</option>
          <option value="uso_troquel">{t('internalInvoices.conceptUsoTroquel')}</option>
        </select>
      </div>

      {/* Table */}
      <div className="bg-white rounded-xl shadow-sm border border-gray-100 overflow-x-auto">
        {isLoading ? (
          <div className="flex items-center justify-center py-16">
            <svg className="animate-spin h-8 w-8 text-paver-blue" viewBox="0 0 24 24">
              <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" fill="none" />
              <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8v4a4 4 0 00-4 4H4z" />
            </svg>
          </div>
        ) : items.length === 0 ? (
          <div className="flex flex-col items-center justify-center py-16 text-gray-500 dark:text-gray-400">
            <Receipt size={40} className="mb-3 opacity-50" />
            <p className="text-sm">{t('internalInvoices.noInvoices', 'Sin facturas internas')}</p>
          </div>
        ) : (
          <table className="w-full text-sm">
            <thead>
              <tr className="border-b border-gray-100 bg-gray-50/50">
                <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('internalInvoices.tableCode')}</th>
                <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('internalInvoices.tableFromTo')}</th>
                <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('internalInvoices.tableOF')}</th>
                <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('internalInvoices.tableConcept')}</th>
                <th className="text-right px-4 py-3 font-semibold text-gray-600">{t('internalInvoices.tableSubtotal')}</th>
                <th className="text-right px-4 py-3 font-semibold text-gray-600">{t('internalInvoices.tableTotal')}</th>
                <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('internalInvoices.tableStatus')}</th>
                <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('internalInvoices.tableActions')}</th>
              </tr>
            </thead>
            <tbody>
              {items.map(inv => (
                <tr key={inv.id} className="border-b border-gray-50 hover:bg-gray-50/50 transition-colors">
                  <td className="px-4 py-3 font-mono font-semibold text-gray-800">{inv.invoice_code}</td>
                  <td className="px-4 py-3">
                    <div className="flex items-center gap-1.5 text-xs">
                      <span className="px-2 py-0.5 bg-blue-50 text-blue-700 rounded-full font-medium">{inv.from_company_name}</span>
                      <ArrowRight size={12} className="text-gray-500 dark:text-gray-400" />
                      <span className="px-2 py-0.5 bg-purple-50 text-purple-700 rounded-full font-medium">{inv.to_company_name}</span>
                    </div>
                  </td>
                  <td className="px-4 py-3 font-mono text-gray-600 text-xs">{inv.of_number || '-'}</td>
                  <td className="px-4 py-3 text-gray-600">{conceptLabels[inv.concept] || inv.concept}</td>
                  <td className="px-4 py-3 text-right font-mono text-gray-700">
                    {inv.subtotal_eur.toLocaleString('es-ES', { minimumFractionDigits: 2 })}
                  </td>
                  <td className="px-4 py-3 text-right font-mono font-semibold text-gray-800">
                    {inv.total_eur.toLocaleString('es-ES', { minimumFractionDigits: 2 })}
                  </td>
                  <td className="px-4 py-3">
                    <StatusBadge status={inv.status} />
                  </td>
                  <td className="px-4 py-3">
                    <div className="flex items-center gap-1">
                      {inv.status === 'borrador' && (
                        <button
                          title={t('internalInvoices.buttonSend')}
                          onClick={() => sendInvoice.mutate(inv.id)}
                          disabled={sendInvoice.isPending}
                          className="p-1.5 hover:bg-blue-50 rounded-lg transition-colors text-gray-600 dark:text-gray-300 hover:text-blue-600"
                        >
                          <Send size={15} />
                        </button>
                      )}
                      {inv.status === 'enviada' && (
                        <button
                          title={t('internalInvoices.buttonAccept')}
                          onClick={() => acceptInvoice.mutate(inv.id)}
                          disabled={acceptInvoice.isPending}
                          className="p-1.5 hover:bg-green-50 rounded-lg transition-colors text-gray-600 dark:text-gray-300 hover:text-green-600"
                        >
                          <CheckCircle size={15} />
                        </button>
                      )}
                      {inv.status === 'aceptada' && (
                        <button
                          title={t('internalInvoices.buttonMarkAsPaid')}
                          onClick={() => payInvoice.mutate(inv.id)}
                          disabled={payInvoice.isPending}
                          className="p-1.5 hover:bg-emerald-50 rounded-lg transition-colors text-gray-600 dark:text-gray-300 hover:text-emerald-600"
                        >
                          <CreditCard size={15} />
                        </button>
                      )}
                    </div>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </div>

      {/* Auto-generate Modal */}
      {showAutoGenModal && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/50" onClick={() => setShowAutoGenModal(false)}>
          <div className="bg-white rounded-2xl shadow-xl w-full max-w-sm mx-4" onClick={e => e.stopPropagation()}>
            <div className="flex items-center justify-between px-6 py-4 border-b border-gray-100">
              <div className="flex items-center gap-2">
                <Zap size={20} className="text-amber-500" />
                <h2 className="text-lg font-bold text-gray-800">{t('internalInvoices.autoGenerateModalTitle')}</h2>
              </div>
              <button onClick={() => setShowAutoGenModal(false)} className="p-1.5 hover:bg-gray-100 rounded-lg">
                <X size={18} className="text-gray-600 dark:text-gray-300" />
              </button>
            </div>
            <div className="p-6 space-y-4">
              <div>
                <label className="block text-sm font-medium text-gray-700 mb-1">{t('internalInvoices.ofId')}</label>
                <input
                  value={autoGenOfId}
                  onChange={e => setAutoGenOfId(e.target.value)}
                  placeholder={t('internalInvoices.ofIdPlaceholder')}
                  className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue"
                />
                <p className="text-xs text-gray-500 dark:text-gray-400 mt-1">{t('internalInvoices.autoGenerateHint')}</p>
              </div>
              {autoGenerate.isError && (
                <div className="flex items-center gap-2 text-red-600 bg-red-50 px-3 py-2 rounded-lg text-sm">
                  <AlertTriangle size={15} />
                  <span>{t('internalInvoices.autoGenerateError')}</span>
                </div>
              )}
              <div className="flex justify-end gap-3">
                <button onClick={() => setShowAutoGenModal(false)} className="px-4 py-2 text-sm text-gray-600 hover:bg-gray-100 rounded-lg">
                  {t('internalInvoices.cancel', 'Cancelar')}
                </button>
                <button
                  onClick={handleAutoGenerate}
                  disabled={autoGenerate.isPending || !autoGenOfId.trim()}
                  className="flex items-center gap-2 px-4 py-2 bg-amber-500 text-white rounded-lg hover:bg-amber-600 text-sm font-medium disabled:opacity-50"
                >
                  <Zap size={16} />
                  {t('internalInvoices.generate', 'Generar')}
                </button>
              </div>
            </div>
          </div>
        </div>
      )}

      {/* Create Modal */}
      {showCreateModal && <CreateInvoiceModal onClose={() => setShowCreateModal(false)} />}
    </div>
  )
}

// ---- Sub-components ----

function StatusBadge({ status }: { status: string }) {
  const { t } = useTranslation()
  const statusConfig: Record<string, { label: string; bg: string; text: string }> = {
    borrador: { label: t('internalInvoices.statusBorrador'), bg: 'bg-gray-100', text: 'text-gray-700' },
    enviada: { label: t('internalInvoices.statusEnviada'), bg: 'bg-blue-100', text: 'text-blue-700' },
    aceptada: { label: t('internalInvoices.statusAceptada'), bg: 'bg-green-100', text: 'text-green-700' },
    pagada: { label: t('internalInvoices.statusPagada'), bg: 'bg-emerald-100', text: 'text-emerald-700' },
    anulada: { label: t('internalInvoices.statusAnulada'), bg: 'bg-red-100', text: 'text-red-700' },
  }
  const cfg = statusConfig[status] || statusConfig.borrador
  return (
    <span className={clsx('inline-flex px-2.5 py-1 rounded-full text-xs font-medium', cfg.bg, cfg.text)}>
      {cfg.label}
    </span>
  )
}

function StatCard({ label, value, color, icon: Icon, isText }: {
  label: string; value: number | string; color: string; icon: React.ElementType; isText?: boolean
}) {
  const colorMap: Record<string, string> = {
    blue: 'bg-blue-50 text-blue-600',
    green: 'bg-green-50 text-green-600',
    amber: 'bg-amber-50 text-amber-600',
    gray: 'bg-gray-50 text-gray-600',
  }
  return (
    <div className="bg-white rounded-xl shadow-sm border border-gray-100 p-4 flex items-center gap-4">
      <div className={clsx('p-2.5 rounded-lg', colorMap[color])}>
        <Icon size={20} />
      </div>
      <div>
        <p className={clsx('font-bold text-gray-800', isText ? 'text-lg' : 'text-2xl')}>{typeof value === 'number' ? value : value}</p>
        <p className="text-xs text-gray-600 dark:text-gray-300">{label}</p>
      </div>
    </div>
  )
}

// ---- Create Invoice Modal ----

function CreateInvoiceModal({ onClose }: { onClose: () => void }) {
  const { t } = useTranslation()
  const createInvoice = useCreateInternalInvoice()
  const { data: companiesData } = useInterCompanyCompanies()
  const companies = normalizeApiList<Company>(companiesData)

  const [form, setForm] = useState({
    from_company_id: '',
    to_company_id: '',
    of_id: '',
    concept: 'Producción',
    description: '',
    quantity: '',
    unit_price_eur: '',
    subtotal_eur: '',
    tax_rate: '21.00',
  })

  const handleChange = (e: React.ChangeEvent<HTMLInputElement | HTMLSelectElement | HTMLTextAreaElement>) => {
    setForm(prev => ({ ...prev, [e.target.name]: e.target.value }))
  }

  const handleSubmit = (e: React.FormEvent) => {
    e.preventDefault()
    createInvoice.mutate(
      {
        from_company_id: form.from_company_id,
        to_company_id: form.to_company_id,
        of_id: form.of_id || undefined,
        concept: form.concept,
        description: form.description || undefined,
        quantity: form.quantity ? Number(form.quantity) : undefined,
        unit_price_eur: form.unit_price_eur ? Number(form.unit_price_eur) : undefined,
        subtotal_eur: Number(form.subtotal_eur),
        tax_rate: Number(form.tax_rate),
      },
      { onSuccess: () => onClose() }
    )
  }

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/50" onClick={onClose}>
      <div className="bg-white rounded-2xl shadow-xl w-full max-w-lg mx-4 max-h-[90vh] overflow-y-auto" onClick={e => e.stopPropagation()}>
        <div className="flex items-center justify-between px-6 py-4 border-b border-gray-100">
          <div className="flex items-center gap-2">
            <Receipt size={20} className="text-paver-blue" />
            <h2 className="text-lg font-bold text-gray-800">{t('internalInvoices.createModalTitle')}</h2>
          </div>
          <button onClick={onClose} className="p-1.5 hover:bg-gray-100 rounded-lg" aria-label={t('internalInvoices.close')}>
            <X size={18} className="text-gray-600 dark:text-gray-300" />
          </button>
        </div>

        <form onSubmit={handleSubmit} className="p-6 space-y-4">
          {/* Companies */}
          <div className="grid grid-cols-2 gap-4">
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1">
                <span className="flex items-center gap-1"><Building2 size={13} /> {t('internalInvoices.from')}</span>
              </label>
              {companies.length === 0 ? (
                <EmptyDropdownNotice
                  entity="empresas"
                  masterPath="/master-data"
                  hint="Configura las empresas del grupo antes de crear facturas internas"
                />
              ) : (
                <select name="from_company_id" value={form.from_company_id} onChange={handleChange} required
                  className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue">
                  <option value="">{t('internalInvoices.selectOption')}</option>
                  {companies.map(c => <option key={c.id} value={c.id}>{c.name}</option>)}
                </select>
              )}
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1">
                <span className="flex items-center gap-1"><Building2 size={13} /> {t('internalInvoices.to')}</span>
              </label>
              {companies.length === 0 ? (
                <EmptyDropdownNotice
                  entity="empresas"
                  masterPath="/master-data"
                  hint="Configura las empresas del grupo antes de crear facturas internas"
                />
              ) : (
                <select name="to_company_id" value={form.to_company_id} onChange={handleChange} required
                  className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue">
                  <option value="">{t('internalInvoices.selectOption')}</option>
                  {companies.map(c => <option key={c.id} value={c.id}>{c.name}</option>)}
                </select>
              )}
            </div>
          </div>

          {/* OF & Concept */}
          <div className="grid grid-cols-2 gap-4">
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1">{t('internalInvoices.linkedOf')}</label>
              <input name="of_id" value={form.of_id} onChange={handleChange} placeholder={t('internalInvoices.opcional')}
                className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue" />
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1">{t('internalInvoices.concept')}</label>
              <select name="concept" value={form.concept} onChange={handleChange} required
                className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue">
                <option value="Producción">{t('internalInvoices.conceptProduccion')}</option>
                <option value="materia_prima">{t('internalInvoices.conceptMateriaPrima')}</option>
                <option value="subcontratacion">{t('internalInvoices.conceptSubcontratacion')}</option>
                <option value="uso_troquel">{t('internalInvoices.conceptUsoTroquel')}</option>
              </select>
            </div>
          </div>

          {/* Description */}
          <div>
            <label className="block text-sm font-medium text-gray-700 mb-1">{t('internalInvoices.description')}</label>
            <textarea name="description" value={form.description} onChange={handleChange} rows={2}
              placeholder={t('internalInvoices.descriptionPlaceholder')}
              className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue resize-none" />
          </div>

          {/* Amounts */}
          <div className="grid grid-cols-3 gap-4">
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1">{t('internalInvoices.quantity')}</label>
              <input name="quantity" type="number" min={1} value={form.quantity} onChange={handleChange}
                className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue" />
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1">{t('internalInvoices.unitPrice')}</label>
              <input name="unit_price_eur" type="number" step="0.01" min={0} value={form.unit_price_eur} onChange={handleChange}
                className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue" />
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-1">{t('internalInvoices.subtotal')}</label>
              <input name="subtotal_eur" type="number" step="0.01" min={0} value={form.subtotal_eur} onChange={handleChange} required
                className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue" />
            </div>
          </div>

          <div className="w-1/3">
            <label className="block text-sm font-medium text-gray-700 mb-1">{t('internalInvoices.taxRate')}</label>
            <input name="tax_rate" type="number" step="0.01" min={0} max={100} value={form.tax_rate} onChange={handleChange}
              className="w-full px-3 py-2 border border-gray-200 rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-paver-blue/20 focus:border-paver-blue" />
          </div>

          {/* Error */}
          {createInvoice.isError && (
            <div className="flex items-center gap-2 text-red-600 bg-red-50 px-3 py-2 rounded-lg text-sm">
              <AlertTriangle size={15} />
              <span>{t('internalInvoices.createError')}</span>
            </div>
          )}

          {/* Actions */}
          <div className="flex justify-end gap-3 pt-2">
            <button type="button" onClick={onClose} className="px-4 py-2 text-sm text-gray-600 hover:bg-gray-100 rounded-lg">
              {t('internalInvoices.cancel', 'Cancelar')}
            </button>
            <button type="submit"
              disabled={createInvoice.isPending || !form.from_company_id || !form.to_company_id || !form.subtotal_eur}
              className="flex items-center gap-2 px-4 py-2 bg-paver-blue text-white rounded-lg hover:bg-paver-blue/90 text-sm font-medium disabled:opacity-50">
              {createInvoice.isPending ? (
                <svg className="animate-spin h-4 w-4" viewBox="0 0 24 24">
                  <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" fill="none" />
                  <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8v4a4 4 0 00-4 4H4z" />
                </svg>
              ) : <Plus size={16} />}
              {t('internalInvoices.createInvoice', 'Crear Factura')}
            </button>
          </div>
        </form>
      </div>
    </div>
  )
}
