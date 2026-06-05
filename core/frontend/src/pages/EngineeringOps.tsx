/**
 * EngineeringOps — PaverBD (M38)
 * Panel de Ingeniería y Operaciónes: ECOs, Calibración, Relevos, Forecast, Material Scan.
 */
import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useQuery } from '@tanstack/react-query'
import { engineeringApi } from '../services/api'
import {
  Settings, Wrench, Clock, BarChart3, ScanLine, Box
} from 'lucide-react'

type Tab = 'eco' | 'calibration' | 'handover' | 'forecast' | 'scan' | 'containers' | 'escalation'

export default function EngineeringOps() {
  const { t } = useTranslation()
  const [tab, setTab] = useState<Tab>('eco')

  const tabDefs: { key: Tab; labelKey: string; icon: React.ReactNode }[] = [
    { key: 'eco', labelKey: 'engineeringOps.tabEcos', icon: <Settings size={16} /> },
    { key: 'calibration', labelKey: 'engineeringOps.tabCalibration', icon: <Wrench size={16} /> },
    { key: 'handover', labelKey: 'engineeringOps.tabHandover', icon: <Clock size={16} /> },
    { key: 'forecast', labelKey: 'engineeringOps.tabForecast', icon: <BarChart3 size={16} /> },
    { key: 'scan', labelKey: 'engineeringOps.tabScan', icon: <ScanLine size={16} /> },
    { key: 'containers', labelKey: 'engineeringOps.tabContainers', icon: <Box size={16} /> },
    { key: 'escalation', labelKey: 'engineeringOps.tabEscalation', icon: <Settings size={16} /> },
  ]

  const ecos = useQuery({ queryKey: ['ecos'], queryFn: () => engineeringApi.ecos(), enabled: tab === 'eco' })
  const calibration = useQuery({ queryKey: ['calibration'], queryFn: () => engineeringApi.calibration(), enabled: tab === 'calibration' })
  const calDue = useQuery({ queryKey: ['calibration-due'], queryFn: () => engineeringApi.calibrationDue(), enabled: tab === 'calibration' })
  const handovers = useQuery({ queryKey: ['shift-handovers'], queryFn: () => engineeringApi.shiftHandovers(), enabled: tab === 'handover' })
  const forecasts = useQuery({ queryKey: ['demand-forecasts'], queryFn: () => engineeringApi.demandForecasts(), enabled: tab === 'forecast' })
  const scans = useQuery({ queryKey: ['material-scans'], queryFn: () => engineeringApi.materialScans(), enabled: tab === 'scan' })
  const containers = useQuery({ queryKey: ['containers'], queryFn: () => engineeringApi.containers(), enabled: tab === 'containers' })
  const escalation = useQuery({ queryKey: ['wo-escalation'], queryFn: () => engineeringApi.woEscalationRules(), enabled: tab === 'escalation' })

  return (
    <div className="space-y-4">
      <div className="flex items-center gap-3">
        <Settings className="text-indigo-600" size={28} />
        <div>
          <h1 className="text-2xl font-bold text-gray-900">{t('engineeringOps.title')}</h1>
          <p className="text-sm text-gray-600 dark:text-gray-300">{t('engineeringOps.subtitle')}</p>
        </div>
      </div>

      <div className="flex flex-wrap gap-1 border-b">
        {tabDefs.map(td => (
          <button key={td.key} onClick={() => setTab(td.key)}
            className={`flex items-center gap-1.5 px-3 py-2 text-sm font-medium rounded-t-lg transition-colors ${
              tab === td.key ? 'bg-indigo-50 text-indigo-700 border-b-2 border-indigo-600' : 'text-gray-600 dark:text-gray-300 hover:text-gray-700'
            }`}>
            {td.icon} {t(td.labelKey)}
          </button>
        ))}
      </div>

      {/* ECOs */}
      {tab === 'eco' && (
        <div className="overflow-x-auto">
          <table className="w-full text-sm border-collapse">
            <thead><tr className="bg-gray-50">
              <th className="px-3 py-2 text-left font-medium">{t('engineeringOps.ecoNumber')}</th>
              <th className="px-3 py-2 text-left font-medium">{t('engineeringOps.ecoTitle')}</th>
              <th className="px-3 py-2 text-left font-medium">{t('common.type')}</th>
              <th className="px-3 py-2 text-left font-medium">{t('common.priority')}</th>
              <th className="px-3 py-2 text-left font-medium">{t('common.status')}</th>
              <th className="px-3 py-2 text-left font-medium">{t('documentDetail.created')}</th>
            </tr></thead>
            <tbody>
              {(ecos.data?.ecos ?? []).map((e: Record<string, unknown>, i: number) => (
                <tr key={i} className="border-b hover:bg-gray-50">
                  <td className="px-3 py-2 font-mono text-xs">{String(e.eco_number)}</td>
                  <td className="px-3 py-2">{String(e.title)}</td>
                  <td className="px-3 py-2 text-xs">{String(e.change_type)}</td>
                  <td className="px-3 py-2"><span className={`text-xs px-2 py-0.5 rounded-full ${
                    e.priority === 'critical' ? 'bg-red-100 text-red-700' :
                    e.priority === 'high' ? 'bg-orange-100 text-orange-700' :
                    'bg-blue-100 text-blue-700'
                  }`}>{String(e.priority)}</span></td>
                  <td className="px-3 py-2"><span className={`text-xs px-2 py-0.5 rounded-full ${
                    e.status === 'implemented' ? 'bg-green-100 text-green-700' :
                    e.status === 'approved' ? 'bg-blue-100 text-blue-700' :
                    'bg-gray-100 text-gray-600'
                  }`}>{String(e.status)}</span></td>
                  <td className="px-3 py-2 text-xs">{String(e.created_at ?? '').slice(0, 16)}</td>
                </tr>
              ))}
              {(ecos.data?.ecos ?? []).length === 0 && (
                <tr><td colSpan={6} className="px-3 py-8 text-center text-gray-500 dark:text-gray-400">{t('engineeringOps.noEcos')}</td></tr>
              )}
            </tbody>
          </table>
        </div>
      )}

      {/* Calibration */}
      {tab === 'calibration' && (
        <div className="space-y-4">
          {calDue.data?.instruments?.length > 0 && (
            <div className="bg-yellow-50 border border-yellow-200 rounded-xl px-4 py-3">
              <p className="text-sm text-yellow-800 font-medium">{t('engineeringOps.calibrationAlert', { count: calDue.data.count })}</p>
            </div>
          )}
          <div className="overflow-x-auto">
            <table className="w-full text-sm border-collapse">
              <thead><tr className="bg-gray-50">
                <th className="px-3 py-2 text-left font-medium">{t('common.code')}</th>
                <th className="px-3 py-2 text-left font-medium">{t('engineeringOps.instrument')}</th>
                <th className="px-3 py-2 text-left font-medium">{t('common.type')}</th>
                <th className="px-3 py-2 text-left font-medium">{t('engineeringOps.location')}</th>
                <th className="px-3 py-2 text-left font-medium">{t('engineeringOps.lastCalibration')}</th>
                <th className="px-3 py-2 text-left font-medium">{t('engineeringOps.nextCalibration')}</th>
                <th className="px-3 py-2 text-left font-medium">{t('common.status')}</th>
              </tr></thead>
              <tbody>
                {(calibration.data?.instruments ?? []).map((c: Record<string, unknown>, i: number) => (
                  <tr key={i} className="border-b hover:bg-gray-50">
                    <td className="px-3 py-2 font-mono text-xs">{String(c.instrument_code)}</td>
                    <td className="px-3 py-2">{String(c.instrument_name)}</td>
                    <td className="px-3 py-2 text-xs">{String(c.instrument_type ?? '')}</td>
                    <td className="px-3 py-2 text-xs">{String(c.location ?? '')}</td>
                    <td className="px-3 py-2 text-xs">{String(c.last_calibration_date ?? '').slice(0, 10)}</td>
                    <td className="px-3 py-2 text-xs">{String(c.next_calibration_date ?? '').slice(0, 10)}</td>
                    <td className="px-3 py-2"><span className={`text-xs px-2 py-0.5 rounded-full ${
                      c.calibration_status === 'valid' ? 'bg-green-100 text-green-700' :
                      c.calibration_status === 'due_soon' ? 'bg-yellow-100 text-yellow-700' :
                      'bg-red-100 text-red-700'
                    }`}>{String(c.calibration_status)}</span></td>
                  </tr>
                ))}
                {(calibration.data?.instruments ?? []).length === 0 && (
                  <tr><td colSpan={7} className="px-3 py-8 text-center text-gray-500 dark:text-gray-400">{t('engineeringOps.noInstruments')}</td></tr>
                )}
              </tbody>
            </table>
          </div>
        </div>
      )}

      {/* Shift Handover */}
      {tab === 'handover' && (
        <div className="overflow-x-auto">
          <table className="w-full text-sm border-collapse">
            <thead><tr className="bg-gray-50">
              <th className="px-3 py-2 text-left font-medium">{t('engineeringOps.machine')}</th>
              <th className="px-3 py-2 text-left font-medium">{t('engineeringOps.fromShift')}</th>
              <th className="px-3 py-2 text-left font-medium">{t('engineeringOps.toShift')}</th>
              <th className="px-3 py-2 text-left font-medium">{t('engineeringOps.operator')}</th>
              <th className="px-3 py-2 text-left font-medium">{t('common.pending')}</th>
              <th className="px-3 py-2 text-left font-medium">{t('common.notes')}</th>
              <th className="px-3 py-2 text-left font-medium">{t('engineeringOps.time')}</th>
            </tr></thead>
            <tbody>
              {(handovers.data?.handovers ?? []).map((h: Record<string, unknown>, i: number) => (
                <tr key={i} className="border-b hover:bg-gray-50">
                  <td className="px-3 py-2 text-xs">{String(h.machine_name ?? '-')}</td>
                  <td className="px-3 py-2 text-xs font-mono">{String(h.shift_from)}</td>
                  <td className="px-3 py-2 text-xs font-mono">{String(h.shift_to)}</td>
                  <td className="px-3 py-2 text-xs">{String(h.operator_name ?? '-')}</td>
                  <td className="px-3 py-2 text-xs max-w-xs truncate">{String(h.pending_issues ?? '-')}</td>
                  <td className="px-3 py-2 text-xs max-w-xs truncate">{String(h.notes ?? '-')}</td>
                  <td className="px-3 py-2 text-xs">{String(h.handover_time ?? '').slice(0, 16)}</td>
                </tr>
              ))}
              {(handovers.data?.handovers ?? []).length === 0 && (
                <tr><td colSpan={7} className="px-3 py-8 text-center text-gray-500 dark:text-gray-400">{t('engineeringOps.noHandovers')}</td></tr>
              )}
            </tbody>
          </table>
        </div>
      )}

      {/* Demand Forecast */}
      {tab === 'forecast' && (
        <div className="overflow-x-auto">
          <table className="w-full text-sm border-collapse">
            <thead><tr className="bg-gray-50">
              <th className="px-3 py-2 text-left font-medium">{t('engineeringOps.product')}</th>
              <th className="px-3 py-2 text-left font-medium">{t('engineeringOps.month')}</th>
              <th className="px-3 py-2 text-right font-medium">{t('engineeringOps.forecast')}</th>
              <th className="px-3 py-2 text-right font-medium">{t('engineeringOps.actual')}</th>
              <th className="px-3 py-2 text-right font-medium">{t('engineeringOps.deviationPct')}</th>
              <th className="px-3 py-2 text-center font-medium">{t('engineeringOps.confidencePct')}</th>
              <th className="px-3 py-2 text-left font-medium">{t('engineeringOps.source')}</th>
            </tr></thead>
            <tbody>
              {(forecasts.data?.forecasts ?? []).map((f: Record<string, unknown>, i: number) => (
                <tr key={i} className="border-b hover:bg-gray-50">
                  <td className="px-3 py-2">{String(f.product_name ?? '-')}</td>
                  <td className="px-3 py-2 text-xs">{String(f.forecast_month ?? '').slice(0, 7)}</td>
                  <td className="px-3 py-2 text-right font-mono">{Number(f.forecast_qty).toLocaleString()}</td>
                  <td className="px-3 py-2 text-right font-mono">{f.actual_qty != null ? Number(f.actual_qty).toLocaleString() : '-'}</td>
                  <td className="px-3 py-2 text-right font-mono">{f.deviation_pct != null ? `${Number(f.deviation_pct).toFixed(1)}%` : '-'}</td>
                  <td className="px-3 py-2 text-center">{Number(f.confidence_pct).toFixed(0)}%</td>
                  <td className="px-3 py-2 text-xs">{String(f.source ?? '')}</td>
                </tr>
              ))}
              {(forecasts.data?.forecasts ?? []).length === 0 && (
                <tr><td colSpan={7} className="px-3 py-8 text-center text-gray-500 dark:text-gray-400">{t('engineeringOps.noForecasts')}</td></tr>
              )}
            </tbody>
          </table>
        </div>
      )}

      {/* Material Scan */}
      {tab === 'scan' && (
        <div className="overflow-x-auto">
          <table className="w-full text-sm border-collapse">
            <thead><tr className="bg-gray-50">
              <th className="px-3 py-2 text-left font-medium">{t('engineeringOps.moShort')}</th>
              <th className="px-3 py-2 text-left font-medium">{t('engineeringOps.scannedBarcode')}</th>
              <th className="px-3 py-2 text-left font-medium">{t('engineeringOps.expectedBarcode')}</th>
              <th className="px-3 py-2 text-center font-medium">{t('engineeringOps.match')}</th>
              <th className="px-3 py-2 text-left font-medium">{t('engineeringOps.scannedAt')}</th>
            </tr></thead>
            <tbody>
              {(scans.data?.scans ?? []).map((s: Record<string, unknown>, i: number) => (
                <tr key={i} className={`border-b hover:bg-gray-50 ${!s.is_match ? 'bg-red-50' : ''}`}>
                  <td className="px-3 py-2 font-mono text-xs">{String(s.manufacturing_order_id ?? '-').slice(0, 8)}</td>
                  <td className="px-3 py-2 font-mono text-xs">{String(s.scanned_barcode)}</td>
                  <td className="px-3 py-2 font-mono text-xs">{String(s.expected_barcode ?? '-')}</td>
                  <td className="px-3 py-2 text-center">{s.is_match ? <span className="text-green-600 font-bold">{t('common.ok')}</span> : <span className="text-red-600 font-bold">{t('common.fail')}</span>}</td>
                  <td className="px-3 py-2 text-xs">{String(s.scanned_at ?? '').slice(0, 16)}</td>
                </tr>
              ))}
              {(scans.data?.scans ?? []).length === 0 && (
                <tr><td colSpan={5} className="px-3 py-8 text-center text-gray-500 dark:text-gray-400">{t('engineeringOps.noScans')}</td></tr>
              )}
            </tbody>
          </table>
        </div>
      )}

      {/* Containers */}
      {tab === 'containers' && (
        <div className="overflow-x-auto">
          <table className="w-full text-sm border-collapse">
            <thead><tr className="bg-gray-50">
              <th className="px-3 py-2 text-left font-medium">{t('common.code')}</th>
              <th className="px-3 py-2 text-left font-medium">{t('common.type')}</th>
              <th className="px-3 py-2 text-right font-medium">{t('engineeringOps.capacity')}</th>
              <th className="px-3 py-2 text-right font-medium">{t('engineeringOps.actualQty')}</th>
              <th className="px-3 py-2 text-left font-medium">{t('engineeringOps.location')}</th>
              <th className="px-3 py-2 text-left font-medium">{t('common.status')}</th>
              <th className="px-3 py-2 text-center font-medium">{t('engineeringOps.monoRef')}</th>
            </tr></thead>
            <tbody>
              {(containers.data?.containers ?? []).map((c: Record<string, unknown>, i: number) => (
                <tr key={i} className="border-b hover:bg-gray-50">
                  <td className="px-3 py-2 font-mono text-xs">{String(c.container_code)}</td>
                  <td className="px-3 py-2 text-xs">{String(c.container_type ?? '')}</td>
                  <td className="px-3 py-2 text-right font-mono">{String(c.max_capacity ?? '-')}</td>
                  <td className="px-3 py-2 text-right font-mono">{String(c.current_qty ?? '-')}</td>
                  <td className="px-3 py-2 text-xs">{String(c.location ?? '')}</td>
                  <td className="px-3 py-2 text-xs">{String(c.status ?? '')}</td>
                  <td className="px-3 py-2 text-center">{c.is_mono_reference ? t('common.yes') : t('common.no')}</td>
                </tr>
              ))}
              {(containers.data?.containers ?? []).length === 0 && (
                <tr><td colSpan={7} className="px-3 py-8 text-center text-gray-500 dark:text-gray-400">{t('engineeringOps.noContainers')}</td></tr>
              )}
            </tbody>
          </table>
        </div>
      )}

      {/* WO Escalation Rules */}
      {tab === 'escalation' && (
        <div className="overflow-x-auto">
          <table className="w-full text-sm border-collapse">
            <thead><tr className="bg-gray-50">
              <th className="px-3 py-2 text-left font-medium">{t('engineeringOps.rule')}</th>
              <th className="px-3 py-2 text-left font-medium">{t('engineeringOps.condition')}</th>
              <th className="px-3 py-2 text-right font-medium">{t('engineeringOps.thresholdH')}</th>
              <th className="px-3 py-2 text-center font-medium">{t('documentTypes.level')}</th>
              <th className="px-3 py-2 text-left font-medium">{t('engineeringOps.notifyRole')}</th>
              <th className="px-3 py-2 text-center font-medium">{t('engineeringOps.autoReassign')}</th>
            </tr></thead>
            <tbody>
              {(escalation.data?.rules ?? []).map((r: Record<string, unknown>, i: number) => (
                <tr key={i} className="border-b hover:bg-gray-50">
                  <td className="px-3 py-2">{String(r.rule_name)}</td>
                  <td className="px-3 py-2 text-xs font-mono">{String(r.condition_type)}</td>
                  <td className="px-3 py-2 text-right font-mono">{String(r.threshold_hours)}</td>
                  <td className="px-3 py-2 text-center">{String(r.escalation_level)}</td>
                  <td className="px-3 py-2 text-xs">{String(r.notify_role ?? '')}</td>
                  <td className="px-3 py-2 text-center">{r.auto_reassign ? t('common.yes') : t('common.no')}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
    </div>
  )
}
