/**
 * RrhhIFCTab - Indice Fatiga Cognitiva (IFC)
 */
import { useTranslation } from 'react-i18next'
import { Card } from '../../components/ui'
import { Brain, AlertTriangle, Activity } from 'lucide-react'
import { clsx } from 'clsx'
import { useIFCList, useIFCAlerts, useFatigueRealtimeAll } from '../../hooks/useApi'
import { ifcRiskColors } from './shared'

export default function RrhhIFCTab() {
  const { t } = useTranslation()
  const { data: ifcData = [], isLoading } = useIFCList(30)
  const { data: alerts = [] } = useIFCAlerts()
  const { data: fatigueAuto = [], isLoading: loadingAuto } = useFatigueRealtimeAll()

  // Filtrar solo operarios con actividad (score > 0 o hours > 0)
  const activeAutoData = (fatigueAuto as Array<{
    staff_id: string; staff_name: string; employee_code: string;
    hours_7d: number; consecutive_days: number; pause_count_7d: number;
    underrun_count_7d: number; auto_ifc_score: number; auto_risk_level: string;
  }>).filter((r) => r.hours_7d > 0 || r.auto_ifc_score > 0)

  return (
    <div className="space-y-5">
      {/* IFC Automático (Mig 28) */}
      <Card title={t('rrhhTabs.ifcAutoTitle')}>
        {loadingAuto ? (
          <div className="flex justify-center py-6"><div className="animate-spin h-6 w-6 border-2 border-paver-blue border-t-transparent rounded-full" /></div>
        ) : activeAutoData.length === 0 ? (
          <div className="text-center py-8 text-gray-300">
            <Brain size={36} className="mx-auto mb-2 opacity-50" />
            <p className="text-sm">{t('rrhhTabs.noProductionData7d')}</p>
          </div>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="border-b border-gray-100 bg-gray-50/50">
                  <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('rrhhTabs.collaborator')}</th>
                  <th className="text-center px-3 py-3 font-semibold text-gray-600">{t('rrhhTabs.hours7d')}</th>
                  <th className="text-center px-3 py-3 font-semibold text-gray-600">{t('rrhhTabs.consecutiveDays')}</th>
                  <th className="text-center px-3 py-3 font-semibold text-gray-600">{t('rrhhTabs.pauses')}</th>
                  <th className="text-center px-3 py-3 font-semibold text-gray-600">{t('rrhhTabs.underruns')}</th>
                  <th className="text-center px-3 py-3 font-semibold text-gray-600">{t('rrhhTabs.ifcAuto')}</th>
                  <th className="text-center px-3 py-3 font-semibold text-gray-600">{t('rrhhTabs.risk')}</th>
                </tr>
              </thead>
              <tbody>
                {activeAutoData.map((r) => (
                  <tr key={r.staff_id} className="border-b border-gray-50 hover:bg-gray-50/50">
                    <td className="px-4 py-3">
                      <p className="font-medium text-gray-800">{r.staff_name}</p>
                      <p className="text-xs text-gray-500 dark:text-gray-400">{r.employee_code}</p>
                    </td>
                    <td className="px-3 py-3 text-center text-sm text-gray-600">
                      {typeof r.hours_7d === 'number' ? r.hours_7d.toFixed(1) : r.hours_7d}h
                    </td>
                    <td className="px-3 py-3 text-center text-sm text-gray-600">{r.consecutive_days}</td>
                    <td className="px-3 py-3 text-center text-sm text-gray-600">{r.pause_count_7d}</td>
                    <td className="px-3 py-3 text-center text-sm text-gray-600">{r.underrun_count_7d}</td>
                    <td className="px-3 py-3 text-center">
                      <span className={clsx('px-2.5 py-1 rounded-lg text-sm font-bold',
                        r.auto_risk_level === 'critical' ? 'bg-red-100 text-red-700' :
                        r.auto_risk_level === 'high' ? 'bg-orange-100 text-orange-700' :
                        r.auto_risk_level === 'elevated' ? 'bg-yellow-100 text-yellow-700' :
                        'bg-green-100 text-green-700'
                      )}>
                        {typeof r.auto_ifc_score === 'number' ? r.auto_ifc_score.toFixed(0) : r.auto_ifc_score}
                      </span>
                    </td>
                    <td className="px-3 py-3 text-center">
                      <span className={clsx('px-2 py-0.5 rounded-full text-xs font-medium',
                        ifcRiskColors[r.auto_risk_level] ?? 'bg-gray-100 text-gray-700'
                      )}>
                        {r.auto_risk_level}
                      </span>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </Card>

      {/* Alerts Banner */}
      {(alerts as Array<{ id: string; ifc_risk_level: string; ifc_score: number; nombre_completo: string }>).length > 0 && (
        <div className="bg-red-50 border border-red-200 rounded-xl p-4">
          <p className="font-semibold text-red-800 flex items-center gap-2 mb-2">
            <AlertTriangle size={18} /> {(alerts as Array<{ id: string }>).length} {t('rrhhTabs.activeIfcAlerts')}
          </p>
          <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-2">
            {(alerts as Array<{ id: string; ifc_risk_level: string; ifc_score: number; nombre_completo: string }>).slice(0, 6).map((a) => (
              <div key={a.id} className="bg-white rounded-lg p-2 flex items-center gap-2">
                <span className={clsx('px-2 py-0.5 rounded text-[10px] font-bold', ifcRiskColors[a.ifc_risk_level])}>
                  {a.ifc_score}
                </span>
                <span className="text-sm text-gray-700 truncate">{a.nombre_completo}</span>
              </div>
            ))}
          </div>
        </div>
      )}

      <Card title={t('rrhhTabs.ifcTitle30d')}>
        {isLoading ? (
          <div className="flex justify-center py-8"><div className="animate-spin h-6 w-6 border-2 border-paver-blue border-t-transparent rounded-full" /></div>
        ) : (ifcData as Array<{
          id: string; nombre_completo: string; employee_code: string; record_date: string;
          ifc_score: number; ifc_risk_level: string; cognitive_load: number;
          physical_load: number; hours_worked: number; sensors_active: number;
        }>).length === 0 ? (
          <div className="text-center py-12 text-gray-300">
            <Activity size={40} className="mx-auto mb-3 opacity-50" />
            <p className="text-sm">{t('rrhhTabs.noIfcRecords')}</p>
          </div>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead>
                <tr className="border-b border-gray-100 bg-gray-50/50">
                  <th className="text-left px-4 py-3 font-semibold text-gray-600">{t('rrhhTabs.collaborator')}</th>
                  <th className="text-center px-3 py-3 font-semibold text-gray-600">{t('common.date')}</th>
                  <th className="text-center px-3 py-3 font-semibold text-gray-600">{t('rrhhTabs.ifcScore')}</th>
                  <th className="text-center px-3 py-3 font-semibold text-gray-600">{t('rrhhTabs.risk')}</th>
                  <th className="text-center px-3 py-3 font-semibold text-gray-600">{t('rrhhTabs.cognitive')}</th>
                  <th className="text-center px-3 py-3 font-semibold text-gray-600">{t('rrhhTabs.physical')}</th>
                  <th className="text-center px-3 py-3 font-semibold text-gray-600">{t('rrhhTabs.hours')}</th>
                  <th className="text-center px-3 py-3 font-semibold text-gray-600">{t('rrhhTabs.sensors')}</th>
                </tr>
              </thead>
              <tbody>
                {(ifcData as Array<{
                  id: string; nombre_completo: string; employee_code: string; record_date: string;
                  ifc_score: number; ifc_risk_level: string; cognitive_load: number;
                  physical_load: number; hours_worked: number; sensors_active: number;
                }>).map((r) => (
                  <tr key={r.id} className="border-b border-gray-50 hover:bg-gray-50/50">
                    <td className="px-4 py-3">
                      <p className="font-medium text-gray-800">{r.nombre_completo}</p>
                      <p className="text-xs text-gray-500 dark:text-gray-400">{r.employee_code}</p>
                    </td>
                    <td className="px-3 py-3 text-center text-xs text-gray-600">{r.record_date}</td>
                    <td className="px-3 py-3 text-center">
                      <span className={clsx('px-2.5 py-1 rounded-lg text-sm font-bold', ifcRiskColors[r.ifc_risk_level])}>
                        {typeof r.ifc_score === 'number' ? r.ifc_score.toFixed(1) : r.ifc_score}
                      </span>
                    </td>
                    <td className="px-3 py-3 text-center">
                      <span className={clsx('px-2 py-0.5 rounded-full text-xs font-medium', ifcRiskColors[r.ifc_risk_level])}>
                        {r.ifc_risk_level}
                      </span>
                    </td>
                    <td className="px-3 py-3 text-center text-sm text-gray-600">{r.cognitive_load}/10</td>
                    <td className="px-3 py-3 text-center text-sm text-gray-600">{r.physical_load}/10</td>
                    <td className="px-3 py-3 text-center text-sm text-gray-600">{r.hours_worked}h</td>
                    <td className="px-3 py-3 text-center text-sm text-gray-600 dark:text-gray-300">{r.sensors_active}/4</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </Card>
    </div>
  )
}
