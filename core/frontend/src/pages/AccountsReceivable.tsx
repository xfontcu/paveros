/**
 * AccountsReceivable - PaverBD (Migracion 016)
 * Cuentas por cobrar con vencimientos escalonados (0-30, 31-60, 61-90, 90+).
 * Dark theme #c8a96e. Responsive. Espanol.
 */
import { useState, useEffect, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import {
  Banknote, RefreshCw, AlertTriangle, DollarSign, Users, Clock, Shield,
} from 'lucide-react'
import api from '../services/api'
import clsx from 'clsx'
import { useAuth } from '../contexts/AuthContext'

interface ARRow {
  customer_id: string
  customer_name: string
  customer_code: string
  empresa: string
  facturas_pendientes: number
  total_facturado: number
  total_cobrado: number
  total_pendiente: number
  importe_vencido: number
  vence_0_30: number
  vence_31_60: number
  vence_61_90: number
  vence_90_plus: number
  vencimiento_mas_Próximo: string | null
}

interface Totals {
  total_pendiente: number
  total_vencido: number
  clientes_con_deuda: number
}

function fmtEur(v: number | undefined | null): string {
  if (v == null || v === 0) return '-'
  return new Intl.NumberFormat('es-ES', { style: 'currency', currency: 'EUR', maximumFractionDigits: 0 }).format(v)
}

function fmtDate(d: string | null): string {
  if (!d) return '-'
  return new Date(d).toLocaleDateString('es-ES', { day: '2-digit', month: 'short' })
}

export default function AccountsReceivable() {
  const { t } = useTranslation()
  const { user } = useAuth()
  const [rows, setRows] = useState<ARRow[]>([])
  const [totals, setTotals] = useState<Totals>({ total_pendiente: 0, total_vencido: 0, clientes_con_deuda: 0 })
  const [loading, setLoading] = useState(true)

  // NM2-5: defensa frontend GDPR + ISO 27001 A.5.34 need-to-know.
  // Datos financieros nivel L4+ (financiero/admin). Concilio Compliance 2026-05-29.
  const securityLevel = Number((user as { security_level?: number } | null)?.security_level ?? 0)
  if (securityLevel < 4) {
    return (
      <div className="min-h-screen bg-[#0a0a0a] text-[#c8a96e] p-8 flex items-center justify-center">
        <div className="max-w-md text-center space-y-4">
          <Shield className="w-12 h-12 mx-auto text-red-400" />
          <h1 className="text-2xl font-bold">Acceso restringido</h1>
          <p className="text-sm text-gray-300">
            Estos datos financieros requieren nivel de seguridad L4+ (financiero/admin).
            Cumplimiento GDPR + ISO 27001 A.5.34 (need-to-know).
          </p>
        </div>
      </div>
    )
  }

  const fetch = useCallback(async () => {
    try {
      setLoading(true)
      const res = await api.get('/financial/accounts-receivable')
      setRows(res.data.items ?? [])
      setTotals(res.data.totals ?? { total_pendiente: 0, total_vencido: 0, clientes_con_deuda: 0 })
    } catch {
      // silent
    } finally {
      setLoading(false)
    }
  }, [])

  useEffect(() => { fetch() }, [fetch])

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex items-center justify-between flex-wrap gap-3">
        <div className="flex items-center gap-3">
          <Banknote className="text-[#c8a96e]" size={28} />
          <div>
            <h1 className="text-2xl font-bold text-gray-100">{t('accountsReceivable.title')}</h1>
            <p className="text-xs text-gray-600 dark:text-gray-300">{t('accountsReceivable.subtitle')}</p>
          </div>
        </div>
        <button onClick={fetch} disabled={loading}
          className="p-2 rounded-lg bg-gray-800 hover:bg-gray-700 text-gray-500 dark:text-gray-400 hover:text-gray-200 transition-colors" aria-label={t('accountsReceivable.refreshLabel')}>
          <RefreshCw size={18} className={loading ? 'animate-spin' : ''} />
        </button>
      </div>

      {/* KPI Cards */}
      <div className="grid grid-cols-1 sm:grid-cols-3 gap-4">
        <div className="rounded-2xl border p-5 bg-[#c8a96e]/10 border-[#c8a96e]/30">
          <div className="flex items-center gap-2 mb-2">
            <DollarSign size={18} className="text-[#c8a96e]" />
            <span className="text-sm text-gray-500 dark:text-gray-400">{t('accountsReceivable.totalPending')}</span>
          </div>
          <p className="text-3xl font-bold text-[#c8a96e]">{fmtEur(totals.total_pendiente)}</p>
        </div>
        <div className="rounded-2xl border p-5 bg-red-900/30 border-red-700/50">
          <div className="flex items-center gap-2 mb-2">
            <AlertTriangle size={18} className="text-red-400" />
            <span className="text-sm text-gray-500 dark:text-gray-400">{t('accountsReceivable.totalOverdue')}</span>
          </div>
          <p className="text-3xl font-bold text-red-400">{fmtEur(totals.total_vencido)}</p>
        </div>
        <div className="rounded-2xl border p-5 bg-blue-900/30 border-blue-700/50">
          <div className="flex items-center gap-2 mb-2">
            <Users size={18} className="text-blue-400" />
            <span className="text-sm text-gray-500 dark:text-gray-400">{t('accountsReceivable.clientsWithDebt')}</span>
          </div>
          <p className="text-3xl font-bold text-blue-400">{totals.clientes_con_deuda}</p>
        </div>
      </div>

      {/* Tabla */}
      <div className="bg-gray-800/50 rounded-2xl border border-gray-700/50 overflow-hidden">
        {rows.length === 0 ? (
          <div className="text-center py-12">
            <DollarSign size={32} className="text-green-400 mx-auto mb-3" />
            <p className="text-sm text-gray-600 dark:text-gray-300">{t('accountsReceivable.empty')}</p>
          </div>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="text-gray-600 dark:text-gray-300 text-xs uppercase border-b border-gray-700 bg-gray-800/50">
                  <th className="py-3 px-4 text-left">{t('accountsReceivable.client')}</th>
                  <th className="py-3 px-4 text-center">{t('accountsReceivable.invoices')}</th>
                  <th className="py-3 px-4 text-right">{t('accountsReceivable.totalPend')}</th>
                  <th className="py-3 px-4 text-right text-red-400">{t('accountsReceivable.overdue')}</th>
                  <th className="py-3 px-4 text-right">0-30d</th>
                  <th className="py-3 px-4 text-right">31-60d</th>
                  <th className="py-3 px-4 text-right">61-90d</th>
                  <th className="py-3 px-4 text-right">90+d</th>
                  <th className="py-3 px-4 text-left">{t('accountsReceivable.nextDue')}</th>
                </tr>
              </thead>
              <tbody>
                {rows.map(r => (
                  <tr key={r.customer_id} className={clsx('border-b border-gray-800/50 hover:bg-gray-800/30',
                    r.importe_vencido > 0 && 'bg-red-900/10'
                  )}>
                    <td className="py-3 px-4">
                      <div className="text-gray-200 font-medium">{r.customer_name}</div>
                      <div className="text-xs text-gray-600 dark:text-gray-300">{r.customer_code}</div>
                    </td>
                    <td className="py-3 px-4 text-center text-gray-500 dark:text-gray-400">{r.facturas_pendientes}</td>
                    <td className="py-3 px-4 text-right text-[#c8a96e] font-semibold">{fmtEur(r.total_pendiente)}</td>
                    <td className="py-3 px-4 text-right">
                      <span className={clsx('font-medium', r.importe_vencido > 0 ? 'text-red-400' : 'text-gray-600 dark:text-gray-300')}>
                        {fmtEur(r.importe_vencido)}
                      </span>
                    </td>
                    <td className="py-3 px-4 text-right text-yellow-400">{fmtEur(r.vence_0_30)}</td>
                    <td className="py-3 px-4 text-right text-orange-400">{fmtEur(r.vence_31_60)}</td>
                    <td className="py-3 px-4 text-right text-orange-500">{fmtEur(r.vence_61_90)}</td>
                    <td className="py-3 px-4 text-right text-red-400">{fmtEur(r.vence_90_plus)}</td>
                    <td className="py-3 px-4">
                      <div className="flex items-center gap-1">
                        <Clock size={14} className="text-gray-600 dark:text-gray-300" />
                        <span className="text-gray-500 dark:text-gray-400">{fmtDate(r.vencimiento_mas_Próximo)}</span>
                      </div>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </div>
    </div>
  )
}
