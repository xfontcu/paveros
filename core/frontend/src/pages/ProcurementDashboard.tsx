/**
 * ProcurementDashboard — PaverBD (M38)
 * Panel de Compras: proveedores, pedidos, recepciónes, formulas de precio.
 */
import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useQuery } from '@tanstack/react-query'
import { procurementApi } from '../services/api'
import { ShoppingCart, Star, Truck, FileText, TrendingUp } from 'lucide-react'

type Tab = 'suppliers' | 'orders' | 'open' | 'receipts' | 'formulas'

export default function ProcurementDashboard() {
  const { t } = useTranslation()
  const [tab, setTab] = useState<Tab>('suppliers')

  const tabs: { key: Tab; label: string; icon: React.ReactNode }[] = [
    { key: 'suppliers', label: t('procurement.suppliers'), icon: <Star size={16} /> },
    { key: 'orders', label: t('procurement.orders'), icon: <ShoppingCart size={16} /> },
    { key: 'open', label: t('procurement.open'), icon: <FileText size={16} /> },
    { key: 'receipts', label: t('procurement.receipts'), icon: <Truck size={16} /> },
    { key: 'formulas', label: t('procurement.priceRevision'), icon: <TrendingUp size={16} /> },
  ]

  const suppliers = useQuery({ queryKey: ['suppliers'], queryFn: () => procurementApi.suppliers(), enabled: tab === 'suppliers' })
  const orders = useQuery({ queryKey: ['purchase-orders'], queryFn: () => procurementApi.purchaseOrders(), enabled: tab === 'orders' })
  const open = useQuery({ queryKey: ['open-orders'], queryFn: () => procurementApi.openPurchaseOrders(), enabled: tab === 'open' })
  const receipts = useQuery({ queryKey: ['goods-receipts'], queryFn: () => procurementApi.goodsReceipts(), enabled: tab === 'receipts' })
  const formulas = useQuery({ queryKey: ['price-formulas'], queryFn: () => procurementApi.priceFormulas(), enabled: tab === 'formulas' })

  const scoreColor = (score: number) => {
    if (score >= 4) return 'text-green-600'
    if (score >= 3) return 'text-yellow-600'
    return 'text-red-600'
  }

  return (
    <div className="space-y-4">
      <div className="flex items-center gap-3">
        <ShoppingCart className="text-blue-600" size={28} />
        <div>
          <h1 className="text-2xl font-bold text-gray-900">{t('procurement.title')}</h1>
          <p className="text-sm text-gray-600 dark:text-gray-300">{t('procurement.subtitle')}</p>
        </div>
      </div>

      {/* Tabs */}
      <div className="flex flex-wrap gap-1 border-b">
        {tabs.map(tb => (
          <button key={tb.key} onClick={() => setTab(tb.key)}
            className={`flex items-center gap-1.5 px-4 py-2 text-sm font-medium rounded-t-lg transition-colors ${
              tab === tb.key ? 'bg-blue-50 text-blue-700 border-b-2 border-blue-600' : 'text-gray-600 dark:text-gray-300 hover:text-gray-700'
            }`}>
            {tb.icon} {tb.label}
          </button>
        ))}
      </div>

      {/* Suppliers */}
      {tab === 'suppliers' && (
        <div className="overflow-x-auto">
          <table className="w-full text-sm border-collapse">
            <thead><tr className="bg-gray-50">
              <th className="px-3 py-2 text-left font-medium">{t('common.code')}</th>
              <th className="px-3 py-2 text-left font-medium">{t('procurement.supplier')}</th>
              <th className="px-3 py-2 text-left font-medium">{t('common.country')}</th>
              <th className="px-3 py-2 text-left font-medium">{t('common.category')}</th>
              <th className="px-3 py-2 text-center font-medium">{t('procurement.quality')}</th>
              <th className="px-3 py-2 text-center font-medium">{t('procurement.delivery')}</th>
              <th className="px-3 py-2 text-center font-medium">{t('common.price')}</th>
              <th className="px-3 py-2 text-center font-medium">{t('procurement.overall')}</th>
              <th className="px-3 py-2 text-center font-medium">{t('common.approved')}</th>
            </tr></thead>
            <tbody>
              {(suppliers.data?.suppliers ?? []).map((s: Record<string, unknown>, i: number) => (
                <tr key={i} className="border-b hover:bg-gray-50">
                  <td className="px-3 py-2 font-mono text-xs">{String(s.supplier_code)}</td>
                  <td className="px-3 py-2 font-medium">{String(s.supplier_name)}</td>
                  <td className="px-3 py-2 text-xs">{String(s.country ?? '')}</td>
                  <td className="px-3 py-2 text-xs">{String(s.category ?? '')}</td>
                  <td className={`px-3 py-2 text-center font-bold ${scoreColor(Number(s.quality_score))}`}>{Number(s.quality_score).toFixed(1)}</td>
                  <td className={`px-3 py-2 text-center font-bold ${scoreColor(Number(s.delivery_score))}`}>{Number(s.delivery_score).toFixed(1)}</td>
                  <td className={`px-3 py-2 text-center font-bold ${scoreColor(Number(s.price_score))}`}>{Number(s.price_score).toFixed(1)}</td>
                  <td className={`px-3 py-2 text-center font-bold ${scoreColor(Number(s.overall_score))}`}>{Number(s.overall_score).toFixed(2)}</td>
                  <td className="px-3 py-2 text-center">{s.is_approved ? <span className="text-green-600">{t('common.yes')}</span> : <span className="text-red-600">{t('common.no')}</span>}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}

      {/* Orders */}
      {tab === 'orders' && (
        <div className="overflow-x-auto">
          <table className="w-full text-sm border-collapse">
            <thead><tr className="bg-gray-50">
              <th className="px-3 py-2 text-left font-medium">{t('procurement.poNumber')}</th>
              <th className="px-3 py-2 text-left font-medium">{t('procurement.supplier')}</th>
              <th className="px-3 py-2 text-left font-medium">{t('common.date')}</th>
              <th className="px-3 py-2 text-left font-medium">{t('procurement.expectedDelivery')}</th>
              <th className="px-3 py-2 text-left font-medium">{t('common.status')}</th>
              <th className="px-3 py-2 text-right font-medium">{t('common.total')}</th>
            </tr></thead>
            <tbody>
              {(orders.data?.orders ?? []).map((o: Record<string, unknown>, i: number) => (
                <tr key={i} className="border-b hover:bg-gray-50">
                  <td className="px-3 py-2 font-mono text-xs">{String(o.po_number)}</td>
                  <td className="px-3 py-2">{String(o.supplier_name ?? '')}</td>
                  <td className="px-3 py-2 text-xs">{String(o.order_date ?? '').slice(0, 10)}</td>
                  <td className="px-3 py-2 text-xs">{String(o.expected_delivery ?? '').slice(0, 10)}</td>
                  <td className="px-3 py-2"><span className={`text-xs px-2 py-0.5 rounded-full ${
                    o.status === 'received' ? 'bg-green-100 text-green-700' :
                    o.status === 'sent' ? 'bg-blue-100 text-blue-700' :
                    o.status === 'draft' ? 'bg-gray-100 text-gray-600' : 'bg-yellow-100 text-yellow-700'
                  }`}>{String(o.status)}</span></td>
                  <td className="px-3 py-2 text-right font-mono">{o.total_amount != null ? `${Number(o.total_amount).toFixed(2)} ${String(o.currency)}` : '-'}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}

      {/* Open POs */}
      {tab === 'open' && (
        <div className="overflow-x-auto">
          <table className="w-full text-sm border-collapse">
            <thead><tr className="bg-gray-50">
              {open.data?.orders?.[0] && Object.keys(open.data.orders[0]).map((col: string) => (
                <th key={col} className="px-3 py-2 text-left font-medium">{col}</th>
              ))}
            </tr></thead>
            <tbody>
              {(open.data?.orders ?? []).map((o: Record<string, unknown>, i: number) => (
                <tr key={i} className="border-b hover:bg-gray-50">
                  {Object.values(o).map((v, ci) => (
                    <td key={ci} className="px-3 py-2 text-xs">{v == null ? '-' : String(v)}</td>
                  ))}
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}

      {/* Receipts */}
      {tab === 'receipts' && (
        <div className="overflow-x-auto">
          <table className="w-full text-sm border-collapse">
            <thead><tr className="bg-gray-50">
              <th className="px-3 py-2 text-left font-medium">{t('procurement.poId')}</th>
              <th className="px-3 py-2 text-left font-medium">{t('procurement.receiptDate')}</th>
              <th className="px-3 py-2 text-left font-medium">{t('procurement.receivedBy')}</th>
              <th className="px-3 py-2 text-left font-medium">{t('common.status')}</th>
              <th className="px-3 py-2 text-left font-medium">{t('common.notes')}</th>
            </tr></thead>
            <tbody>
              {(receipts.data?.receipts ?? []).map((r: Record<string, unknown>, i: number) => (
                <tr key={i} className="border-b hover:bg-gray-50">
                  <td className="px-3 py-2 font-mono text-xs">{String(r.purchase_order_id ?? '').slice(0, 8)}</td>
                  <td className="px-3 py-2 text-xs">{String(r.receipt_date ?? '').slice(0, 10)}</td>
                  <td className="px-3 py-2 text-xs">{String(r.received_by ?? '')}</td>
                  <td className="px-3 py-2 text-xs">{String(r.status ?? '')}</td>
                  <td className="px-3 py-2 text-xs max-w-xs truncate">{String(r.notes ?? '')}</td>
                </tr>
              ))}
              {(receipts.data?.receipts ?? []).length === 0 && (
                <tr><td colSpan={5} className="px-3 py-8 text-center text-gray-500 dark:text-gray-400">{t('procurement.noReceipts')}</td></tr>
              )}
            </tbody>
          </table>
        </div>
      )}

      {/* Price Formulas */}
      {tab === 'formulas' && (
        <div className="overflow-x-auto">
          <table className="w-full text-sm border-collapse">
            <thead><tr className="bg-gray-50">
              <th className="px-3 py-2 text-left font-medium">{t('common.code')}</th>
              <th className="px-3 py-2 text-left font-medium">{t('procurement.formula')}</th>
              <th className="px-3 py-2 text-left font-medium">{t('procurement.baseIndex')}</th>
              <th className="px-3 py-2 text-left font-medium">{t('procurement.currentIndex')}</th>
              <th className="px-3 py-2 text-right font-medium">{t('procurement.revisionPct')}</th>
              <th className="px-3 py-2 text-right font-medium">{t('procurement.maxAnnualPct')}</th>
              <th className="px-3 py-2 text-left font-medium">{t('procurement.contractReference')}</th>
              <th className="px-3 py-2 text-left font-medium">{t('procurement.validity')}</th>
            </tr></thead>
            <tbody>
              {(formulas.data?.formulas ?? []).map((f: Record<string, unknown>, i: number) => (
                <tr key={i} className="border-b hover:bg-gray-50">
                  <td className="px-3 py-2 font-mono text-xs">{String(f.formula_code)}</td>
                  <td className="px-3 py-2">{String(f.formula_name)}</td>
                  <td className="px-3 py-2 text-xs font-mono">{String(f.base_index ?? '')}</td>
                  <td className="px-3 py-2 text-xs font-mono">{String(f.current_index ?? '')}</td>
                  <td className="px-3 py-2 text-right font-mono">{f.revisión_pct != null ? `${Number(f.revisión_pct).toFixed(2)}%` : '-'}</td>
                  <td className="px-3 py-2 text-right font-mono">{f.max_annual_increase != null ? `${Number(f.max_annual_increase).toFixed(1)}%` : '-'}</td>
                  <td className="px-3 py-2 text-xs">{String(f.contract_reference ?? '')}</td>
                  <td className="px-3 py-2 text-xs">{String(f.valid_from ?? '').slice(0, 10)} - {String(f.valid_to ?? '').slice(0, 10)}</td>
                </tr>
              ))}
              {(formulas.data?.formulas ?? []).length === 0 && (
                <tr><td colSpan={8} className="px-3 py-8 text-center text-gray-500 dark:text-gray-400">{t('procurement.noFormulas')}</td></tr>
              )}
            </tbody>
          </table>
        </div>
      )}
    </div>
  )
}
