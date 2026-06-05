/**
 * InterCompanyDashboard.tsx - PaverBD Omega v27 (Migracion 130)
 * Dashboard interempresarial: resumen Producción, margen por empresa,
 * facturas internas pendientes.
 */
import { useMemo } from 'react'
import { useTranslation } from 'react-i18next'
import { normalizeApiList } from '../utils/normalizeApiList'
import { useNavigate } from 'react-router-dom'
import {
  useInterCompanySummary,
  useMarginByCompany,
  useInternalInvoices,
} from '../hooks/useApi'
import {
  Building2, Factory, Receipt, TrendingUp, ArrowRight,
  AlertCircle, CheckCircle, DollarSign,
} from 'lucide-react'
import clsx from 'clsx'
import EntityLink from '../components/ui/EntityLink'

interface MarginRow {
  company_id: string
  company: string
  total_ofs: number
  completed: number
  active: number
  total_internal_cost: number
  total_invoiced_to_others: number
  total_paid_to_others: number
}

interface SummaryRow {
  of_id: string
  of_number: string
  owner_company: string
  producer_company: string
  material_supplier: string
  die_number: string
  quantity: number
  status: string
  internal_invoice_required: boolean
  production_cost_internal: number
  material_cost_internal: number
  total_internal_cost: number
}

interface InvoiceItem {
  id: string
  invoice_code: string
  from_company_name: string
  to_company_name: string
  total_eur: number
  status: string
}

const companyColors: Record<string, string> = {
  'Grupo Paver': 'bg-indigo-100 text-indigo-700 border-indigo-200',
  'Paver': 'bg-blue-100 text-blue-700 border-blue-200',
  'Relem': 'bg-emerald-100 text-emerald-700 border-emerald-200',
  'Fontime': 'bg-amber-100 text-amber-700 border-amber-200',
}

function getCompanyColor(name: string): string {
  for (const [key, val] of Object.entries(companyColors)) {
    if (name?.toLowerCase().includes(key.toLowerCase())) return val
  }
  return 'bg-gray-100 text-gray-700 border-gray-200'
}

export default function InterCompanyDashboard() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const { data: marginData, isLoading: marginLoading } = useMarginByCompany()
  const { data: summaryData, isLoading: summaryLoading } = useInterCompanySummary()
  const { data: invoicesData } = useInternalInvoices({ status: 'enviada', page_size: 5 })

  const margins = normalizeApiList<MarginRow>(marginData)
  const summaries = normalizeApiList<SummaryRow>(summaryData)
  const pendingInvoices = useMemo(() => {
    const d = invoicesData as { items?: InvoiceItem[] } | undefined
    return d?.items ?? []
  }, [invoicesData])

  // Aggregated stats
  const totalOfs = margins.reduce((s, m) => s + m.total_ofs, 0)
  const totalInternalCost = margins.reduce((s, m) => s + m.total_internal_cost, 0)
  const interCompanyOfs = summaries.filter(s => s.internal_invoice_required).length

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex items-center gap-3">
        <Building2 className="text-paver-blue" size={28} />
        <h1 className="text-2xl font-bold text-gray-800">{t('interCompany.title')}</h1>
      </div>

      {/* Top Cards */}
      <div className="grid grid-cols-2 lg:grid-cols-4 gap-4">
        <TopCard icon={Factory} label={t('interCompanyDashboard.ofsTotal')} value={totalOfs} color="blue" />
        <TopCard icon={Building2} label={t('interCompanyDashboard.ofsInterCompany')} value={interCompanyOfs} color="purple" />
        <TopCard icon={DollarSign} label={t('interCompanyDashboard.costeInternoTotal')} value={`${totalInternalCost.toLocaleString('es-ES', { minimumFractionDigits: 2 })} EUR`} color="amber" isText />
        <TopCard icon={Receipt} label={t('interCompanyDashboard.facturasPendientes')} value={pendingInvoices.length} color="red" />
      </div>

      {/* Margin by Company */}
      <div className="bg-white rounded-xl shadow-sm border border-gray-100 p-6">
        <div className="flex items-center gap-2 mb-4">
          <TrendingUp size={20} className="text-paver-blue" />
          <h2 className="text-lg font-bold text-gray-800">{t('interCompanyDashboard.margenPorEmpresa')}</h2>
        </div>
        {marginLoading ? (
          <div className="flex items-center justify-center py-8">
            <svg className="animate-spin h-6 w-6 text-paver-blue" viewBox="0 0 24 24">
              <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" fill="none" />
              <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8v4a4 4 0 00-4 4H4z" />
            </svg>
          </div>
        ) : margins.length === 0 ? (
          <p className="text-sm text-gray-500 dark:text-gray-400 text-center py-8">{t('interCompanyDashboard.sinDatosMargen')}</p>
        ) : (
          <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-4">
            {margins.map(m => (
              <div key={m.company_id} className={clsx('rounded-xl border p-4', getCompanyColor(m.company))}>
                <h3 className="font-bold text-base mb-2">{m.company}</h3>
                <div className="space-y-1 text-sm">
                  <div className="flex justify-between">
                    <span className="opacity-70">{t('interCompanyDashboard.ofs')}</span>
                    <span className="font-semibold">{m.total_ofs}</span>
                  </div>
                  <div className="flex justify-between">
                    <span className="opacity-70">{t('interCompanyDashboard.completadas')}</span>
                    <span className="font-semibold">{m.completed}</span>
                  </div>
                  <div className="flex justify-between">
                    <span className="opacity-70">{t('interCompanyDashboard.activas')}</span>
                    <span className="font-semibold">{m.active}</span>
                  </div>
                  <div className="border-t border-current/10 my-1.5" />
                  <div className="flex justify-between">
                    <span className="opacity-70">{t('interCompanyDashboard.facturadoAOtros')}</span>
                    <span className="font-semibold">{m.total_invoiced_to_others.toLocaleString('es-ES', { minimumFractionDigits: 2 })}</span>
                  </div>
                  <div className="flex justify-between">
                    <span className="opacity-70">{t('interCompanyDashboard.pagadoAOtros')}</span>
                    <span className="font-semibold">{m.total_paid_to_others.toLocaleString('es-ES', { minimumFractionDigits: 2 })}</span>
                  </div>
                  <div className="border-t border-current/10 my-1.5" />
                  <div className="flex justify-between font-bold">
                    <span>{t('interCompanyDashboard.balance')}</span>
                    <span>{(m.total_invoiced_to_others - m.total_paid_to_others).toLocaleString('es-ES', { minimumFractionDigits: 2 })} EUR</span>
                  </div>
                </div>
              </div>
            ))}
          </div>
        )}
      </div>

      {/* Two columns: Inter-company OFs + Pending Invoices */}
      <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
        {/* Inter-Company OFs */}
        <div className="bg-white rounded-xl shadow-sm border border-gray-100 p-6">
          <div className="flex items-center justify-between mb-4">
            <div className="flex items-center gap-2">
              <Factory size={18} className="text-blue-600" />
              <h3 className="font-bold text-gray-800">{t('interCompanyDashboard.ofsInterCompany')}</h3>
            </div>
            <button
              onClick={() => navigate('/manufacturing-orders')}
              className="text-xs text-paver-blue hover:underline"
            >
              {t('interCompanyDashboard.verTodas')}
            </button>
          </div>
          {summaryLoading ? (
            <div className="flex items-center justify-center py-8">
              <svg className="animate-spin h-6 w-6 text-paver-blue" viewBox="0 0 24 24">
                <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" fill="none" />
                <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8v4a4 4 0 00-4 4H4z" />
              </svg>
            </div>
          ) : summaries.filter(s => s.internal_invoice_required).length === 0 ? (
            <p className="text-sm text-gray-500 dark:text-gray-400 text-center py-6">{t('interCompanyDashboard.sinOfsInterempresariales')}</p>
          ) : (
            <div className="space-y-2 max-h-80 overflow-y-auto">
              {summaries.filter(s => s.internal_invoice_required).slice(0, 10).map(s => (
                <div key={s.of_id} className="flex items-center justify-between py-2 px-3 rounded-lg bg-gray-50 hover:bg-gray-100 transition-colors">
                  <div className="min-w-0">
                    <p className="font-mono text-sm font-semibold text-gray-800"><EntityLink type="manufacturing-order" id={s.of_id} label={s.of_number} /></p>
                    <div className="flex items-center gap-1.5 text-xs mt-0.5">
                      <span className={clsx('px-1.5 py-0.5 rounded', getCompanyColor(s.owner_company))}>{s.owner_company}</span>
                      <ArrowRight size={10} className="text-gray-500 dark:text-gray-400" />
                      <span className={clsx('px-1.5 py-0.5 rounded', getCompanyColor(s.producer_company))}>{s.producer_company}</span>
                    </div>
                  </div>
                  <div className="text-right">
                    <p className="text-xs font-mono text-gray-600">{s.die_number}</p>
                    <p className="text-xs text-gray-600 dark:text-gray-300">{s.quantity?.toLocaleString('es-ES') || '-'} {t('interCompanyDashboard.uds')}</p>
                  </div>
                </div>
              ))}
            </div>
          )}
        </div>

        {/* Pending Internal Invoices */}
        <div className="bg-white rounded-xl shadow-sm border border-gray-100 p-6">
          <div className="flex items-center justify-between mb-4">
            <div className="flex items-center gap-2">
              <Receipt size={18} className="text-amber-600" />
              <h3 className="font-bold text-gray-800">{t('interCompanyDashboard.facturasPendientes')}</h3>
            </div>
            <button
              onClick={() => navigate('/internal-invoices')}
              className="text-xs text-paver-blue hover:underline"
            >
              {t('interCompanyDashboard.verTodas')}
            </button>
          </div>
          {pendingInvoices.length === 0 ? (
            <div className="flex flex-col items-center justify-center py-8 text-gray-500 dark:text-gray-400">
              <CheckCircle size={32} className="mb-2 opacity-50" />
              <p className="text-sm">{t('interCompanyDashboard.sinFacturasPendientesAceptar')}</p>
            </div>
          ) : (
            <div className="space-y-2">
              {pendingInvoices.map(inv => (
                <div key={inv.id} className="flex items-center justify-between py-2 px-3 rounded-lg bg-amber-50 border border-amber-100">
                  <div className="min-w-0">
                    <p className="font-mono text-sm font-semibold text-gray-800">{inv.invoice_code}</p>
                    <div className="flex items-center gap-1.5 text-xs mt-0.5">
                      <span className="text-gray-600">{inv.from_company_name}</span>
                      <ArrowRight size={10} className="text-gray-500 dark:text-gray-400" />
                      <span className="text-gray-600">{inv.to_company_name}</span>
                    </div>
                  </div>
                  <div className="flex items-center gap-2">
                    <span className="font-mono font-semibold text-sm text-gray-800">
                      {inv.total_eur.toLocaleString('es-ES', { minimumFractionDigits: 2 })} EUR
                    </span>
                    <AlertCircle size={16} className="text-amber-500" />
                  </div>
                </div>
              ))}
            </div>
          )}
        </div>
      </div>
    </div>
  )
}

// ---- Helper ----
function TopCard({ icon: Icon, label, value, color, isText }: {
  icon: React.ElementType; label: string; value: number | string; color: string; isText?: boolean
}) {
  const colorMap: Record<string, string> = {
    blue: 'bg-blue-50 text-blue-600',
    purple: 'bg-purple-50 text-purple-600',
    amber: 'bg-amber-50 text-amber-600',
    red: 'bg-red-50 text-red-600',
    green: 'bg-green-50 text-green-600',
  }
  return (
    <div className="bg-white rounded-xl shadow-sm border border-gray-100 p-4 flex items-center gap-4">
      <div className={clsx('p-2.5 rounded-lg', colorMap[color])}>
        <Icon size={20} />
      </div>
      <div>
        <p className={clsx('font-bold text-gray-800', isText ? 'text-base' : 'text-2xl')}>{value}</p>
        <p className="text-xs text-gray-600 dark:text-gray-300">{label}</p>
      </div>
    </div>
  )
}
