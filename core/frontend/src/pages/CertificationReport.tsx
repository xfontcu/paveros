/**
 * CertificationReport - PaverBD (Poblacion)
 * Vista del informe final de certificacion: HTML inline + boton imprimir.
 * Puede mostrar HTML generado por preaudit.py o el endpoint /audits/certification.
 */
import { useQuery } from '@tanstack/react-query'
import { axiosInstance as api } from '../services/api/core'
import { useNavigate } from 'react-router-dom'
import {
  Award, Printer, ArrowLeft, CheckCircle2, XCircle, AlertTriangle,
  ExternalLink, Shield,
} from 'lucide-react'
import clsx from 'clsx'

// ── Types ────────────────────────────────────────────────────────────────────

interface CertificationData {
  overall_conformance_pct: number
  status: string
  certification_date?: string
  sign_off?: string
  auditor?: string
  report_html?: string
  norms?: NormResult[]
}

interface NormResult {
  norm_code: string
  norm_name: string
  conformance_pct: number
  status: string
  nc_count: number
}

// ── Helpers ───────────────────────────────────────────────────────────────────

function Spinner() {
  return (
    <div className="flex items-center justify-center py-20">
      <div className="animate-spin h-8 w-8 border-4 border-[#c8a96e] border-t-transparent rounded-full" />
    </div>
  )
}

function NormRow({ norm }: { norm: NormResult }) {
  const pct = norm.conformance_pct ?? 0
  const pass = norm.status?.toUpperCase() === 'PASS' || pct >= 90
  return (
    <tr className="border-b border-gray-100 dark:border-gray-700 last:border-0">
      <td className="py-2 px-4 text-sm font-mono text-gray-700 dark:text-gray-200">{norm.norm_code}</td>
      <td className="py-2 px-4 text-sm text-gray-600 dark:text-gray-300">{norm.norm_name}</td>
      <td className="py-2 px-4 text-sm font-semibold tabular-nums text-right">
        <span className={pct >= 90 ? 'text-green-600' : pct >= 70 ? 'text-yellow-600' : 'text-red-600'}>
          {pct.toFixed(1)}%
        </span>
      </td>
      <td className="py-2 px-4 text-center">
        <span className={clsx(
          'inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-xs font-semibold',
          pass ? 'bg-green-100 text-green-800' : 'bg-red-100 text-red-800',
        )}>
          {pass ? <CheckCircle2 size={11} /> : <XCircle size={11} />}
          {pass ? 'PASS' : 'FAIL'}
        </span>
      </td>
      <td className="py-2 px-4 text-sm text-right text-gray-600 dark:text-gray-300">{norm.nc_count}</td>
    </tr>
  )
}

// ── Default static report for when the API is not yet ready ──────────────────

const DEFAULT_CERTIFICATION_HTML = `
<div style="font-family: Arial, sans-serif; max-width: 800px; margin: 0 auto; padding: 32px; color: #1a1a2e;">
  <div style="text-align: center; border-bottom: 3px solid #c8a96e; padding-bottom: 24px; margin-bottom: 32px;">
    <h1 style="font-size: 28px; color: #1a1a2e; margin: 0 0 8px 0;">INFORME DE CERTIFICACION</h1>
    <h2 style="font-size: 18px; color: #6b7280; margin: 0 0 16px 0;">PaverOS — Sistema de Gestion Integral</h2>
    <div style="display: inline-block; background: #fef9ee; border: 2px solid #c8a96e; border-radius: 8px; padding: 8px 24px;">
      <span style="font-size: 14px; font-weight: bold; color: #92743b;">PENDIENTE DATOS REALES</span>
    </div>
  </div>
  <table style="width: 100%; border-collapse: collapse; margin-bottom: 32px;">
    <tr style="background: #f9fafb;">
      <td style="padding: 12px 16px; font-size: 13px; color: #6b7280; width: 200px;">Empresa</td>
      <td style="padding: 12px 16px; font-size: 14px; font-weight: 600;">Grupo Pàver S.L.</td>
    </tr>
    <tr>
      <td style="padding: 12px 16px; font-size: 13px; color: #6b7280;">Fecha generacion</td>
      <td style="padding: 12px 16px; font-size: 14px;">${new Date().toISOString().slice(0, 10)}</td>
    </tr>
    <tr style="background: #f9fafb;">
      <td style="padding: 12px 16px; font-size: 13px; color: #6b7280;">Estado</td>
      <td style="padding: 12px 16px; font-size: 14px; font-weight: 600; color: #d97706;">EN PROCESO — Cargar evidencia real</td>
    </tr>
    <tr>
      <td style="padding: 12px 16px; font-size: 13px; color: #6b7280;">Normas evaluadas</td>
      <td style="padding: 12px 16px; font-size: 14px;">IATF 16949 · ISO 9001 · ISO 27001 · ISO 45001 · ISO 14001 · RGPD · RoHS/REACH</td>
    </tr>
  </table>
  <div style="background: #fff7ed; border: 1px solid #fdba74; border-radius: 8px; padding: 16px; margin-bottom: 32px;">
    <p style="margin: 0; font-size: 13px; color: #92400e;">
      <strong>Nota:</strong> Este informe se generara automaticamente una vez se carguen los datos reales del piloto M-2110
      y se ejecute el motor de pre-auditoria (V754). Los valores actuales son is_demo_data=1.
      Ver /pre-auditoria para ejecutar el motor completo.
    </p>
  </div>
  <div style="text-align: center; margin-top: 48px; padding-top: 24px; border-top: 1px solid #e5e7eb;">
    <p style="font-size: 12px; color: #9ca3af;">PaverOS by Fontcu · Confidencial · Solo uso interno</p>
  </div>
</div>
`

// ── Main ──────────────────────────────────────────────────────────────────────

export default function CertificationReport() {
  const navigate = useNavigate()

  const { data: certData, isLoading } = useQuery<CertificationData>({
    queryKey: ['audit-certification'],
    queryFn: async () => {
      try {
        const r = await api.get('/audits/certification')
        return r.data?.data ?? r.data
      } catch {
        // Try preaudit report summary
        try {
          const r2 = await api.get('/preaudit/summary')
          return r2.data?.data ?? r2.data
        } catch {
          return null
        }
      }
    },
  })

  const overall = certData?.overall_conformance_pct ?? 0
  const status = certData?.status ?? 'PENDING'
  const isPass = status?.toUpperCase() === 'PASS' || overall >= 90
  const reportHtml = certData?.report_html ?? DEFAULT_CERTIFICATION_HTML

  function handlePrint() {
    const win = window.open('', '_blank')
    if (!win) return
    win.document.write(`
      <!DOCTYPE html>
      <html>
      <head>
        <meta charset="utf-8" />
        <title>Informe Certificacion PaverOS</title>
        <style>
          body { font-family: Arial, sans-serif; margin: 0; padding: 32px; color: #1a1a2e; }
          @media print { body { padding: 0; } }
        </style>
      </head>
      <body>
        ${reportHtml}
        <script>window.onload = function(){ window.print(); }<\/script>
      </body>
      </html>
    `)
    win.document.close()
  }

  return (
    <div className="space-y-5 max-w-5xl">
      {/* Header */}
      <div className="flex items-start gap-3">
        <button
          onClick={() => navigate(-1)}
          className="mt-1 flex items-center gap-1 text-sm text-gray-500 hover:text-gray-700 dark:hover:text-gray-300"
        >
          <ArrowLeft size={15} />
          <span className="hidden sm:inline">Volver</span>
        </button>
        <div className="flex-1 min-w-0">
          <div className="flex items-center gap-2 flex-wrap">
            <Award className="text-[#c8a96e]" size={24} />
            <h1 className="text-xl font-bold text-gray-800 dark:text-gray-100">Informe de Certificacion</h1>
            {!isLoading && (
              <span className={clsx(
                'inline-flex items-center gap-1 px-2.5 py-0.5 rounded-full text-xs font-semibold',
                isPass ? 'bg-green-100 text-green-800' : 'bg-yellow-100 text-yellow-800',
              )}>
                {isPass ? <CheckCircle2 size={12} /> : <AlertTriangle size={12} />}
                {status?.toUpperCase()}
              </span>
            )}
          </div>
          <p className="text-xs text-gray-500 dark:text-gray-400 mt-0.5">
            Conformidad global: {overall.toFixed(1)}%
            {certData?.certification_date && ` · Certificado: ${certData.certification_date.slice(0, 10)}`}
          </p>
        </div>
        <button
          onClick={handlePrint}
          className="shrink-0 inline-flex items-center gap-2 px-4 py-2 bg-[#c8a96e] hover:bg-[#b8954f] text-white rounded-lg text-sm font-medium transition-colors shadow-sm"
        >
          <Printer size={15} />
          Imprimir / PDF
        </button>
      </div>

      {/* Summary cards */}
      {!isLoading && (
        <div className="grid grid-cols-2 sm:grid-cols-4 gap-4">
          <div className="bg-white dark:bg-gray-800 rounded-xl border border-gray-200 dark:border-gray-700 p-4">
            <p className="text-xs text-gray-500 dark:text-gray-400 uppercase tracking-wide mb-1">Conformidad</p>
            <p className={clsx(
              'text-2xl font-bold tabular-nums',
              overall >= 90 ? 'text-green-600' : overall >= 70 ? 'text-yellow-600' : 'text-red-600',
            )}>
              {overall.toFixed(1)}%
            </p>
          </div>
          <div className="bg-white dark:bg-gray-800 rounded-xl border border-gray-200 dark:border-gray-700 p-4">
            <p className="text-xs text-gray-500 dark:text-gray-400 uppercase tracking-wide mb-1">Estado</p>
            <p className={clsx(
              'text-base font-bold',
              isPass ? 'text-green-600' : 'text-yellow-600',
            )}>
              {status?.toUpperCase()}
            </p>
          </div>
          <div className="bg-white dark:bg-gray-800 rounded-xl border border-gray-200 dark:border-gray-700 p-4">
            <p className="text-xs text-gray-500 dark:text-gray-400 uppercase tracking-wide mb-1">Auditor</p>
            <p className="text-base font-semibold text-gray-800 dark:text-gray-100">
              {certData?.auditor ?? '—'}
            </p>
          </div>
          <div className="bg-white dark:bg-gray-800 rounded-xl border border-gray-200 dark:border-gray-700 p-4">
            <p className="text-xs text-gray-500 dark:text-gray-400 uppercase tracking-wide mb-1">Firma</p>
            <p className="text-base font-semibold text-gray-800 dark:text-gray-100">
              {certData?.sign_off ?? '—'}
            </p>
          </div>
        </div>
      )}

      {/* Per-norm summary table */}
      {!isLoading && certData?.norms && certData.norms.length > 0 && (
        <div className="bg-white dark:bg-gray-800 rounded-xl border border-gray-200 dark:border-gray-700 overflow-hidden">
          <div className="px-5 py-3 border-b border-gray-100 dark:border-gray-700 flex items-center gap-2">
            <Shield size={14} className="text-[#c8a96e]" />
            <h2 className="text-sm font-semibold text-gray-700 dark:text-gray-200">Resultados por Norma</h2>
          </div>
          <table className="w-full text-sm">
            <thead>
              <tr className="bg-gray-50 dark:bg-gray-700/60">
                <th className="py-2 px-4 text-left text-xs font-semibold text-gray-500 dark:text-gray-400 uppercase tracking-wide">Codigo</th>
                <th className="py-2 px-4 text-left text-xs font-semibold text-gray-500 dark:text-gray-400 uppercase tracking-wide">Norma</th>
                <th className="py-2 px-4 text-right text-xs font-semibold text-gray-500 dark:text-gray-400 uppercase tracking-wide">Conformidad</th>
                <th className="py-2 px-4 text-center text-xs font-semibold text-gray-500 dark:text-gray-400 uppercase tracking-wide">Estado</th>
                <th className="py-2 px-4 text-right text-xs font-semibold text-gray-500 dark:text-gray-400 uppercase tracking-wide">NCs</th>
              </tr>
            </thead>
            <tbody>
              {certData.norms.map(n => <NormRow key={n.norm_code} norm={n} />)}
            </tbody>
          </table>
        </div>
      )}

      {/* Quick links */}
      <div className="flex flex-wrap gap-3">
        <button
          onClick={() => navigate('/poblacion/audit-dashboard')}
          className="inline-flex items-center gap-2 px-4 py-2 border border-gray-200 dark:border-gray-700 rounded-lg text-sm text-gray-700 dark:text-gray-200 hover:bg-gray-50 dark:hover:bg-gray-700 transition-colors"
        >
          <Shield size={14} className="text-[#c8a96e]" />
          Panel Auditoria
        </button>
        <button
          onClick={() => navigate('/poblacion/nc-register')}
          className="inline-flex items-center gap-2 px-4 py-2 border border-gray-200 dark:border-gray-700 rounded-lg text-sm text-gray-700 dark:text-gray-200 hover:bg-gray-50 dark:hover:bg-gray-700 transition-colors"
        >
          <ExternalLink size={14} className="text-[#c8a96e]" />
          Registro de NCs
        </button>
        <button
          onClick={() => navigate('/pre-auditoria')}
          className="inline-flex items-center gap-2 px-4 py-2 border border-gray-200 dark:border-gray-700 rounded-lg text-sm text-gray-700 dark:text-gray-200 hover:bg-gray-50 dark:hover:bg-gray-700 transition-colors"
        >
          <ExternalLink size={14} className="text-[#c8a96e]" />
          Motor Pre-Auditoria
        </button>
      </div>

      {/* HTML report */}
      {isLoading ? (
        <Spinner />
      ) : (
        <div className="bg-white rounded-xl border border-gray-200 overflow-hidden shadow-sm">
          <div className="px-5 py-3 bg-gray-50 border-b border-gray-200 flex items-center justify-between">
            <span className="text-sm font-semibold text-gray-700">Informe HTML Completo</span>
            <button
              onClick={handlePrint}
              className="inline-flex items-center gap-1 text-xs text-[#c8a96e] hover:text-[#b8954f] font-medium"
            >
              <Printer size={12} />
              Imprimir
            </button>
          </div>
          <div
            className="p-6 overflow-auto"
            style={{ minHeight: 400, maxHeight: 800 }}
            dangerouslySetInnerHTML={{ __html: reportHtml }}
          />
        </div>
      )}
    </div>
  )
}
