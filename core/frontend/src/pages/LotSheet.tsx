/**
 * LotSheet - Hoja de Lote de Fabricación
 * Vista completa de una instancia/pieza: info general, fases+tiempos,
 * informe dimensional, imagenes, subcontratacion, trazabilidad.
 */
import { useParams, useNavigate } from 'react-router-dom'
import { useQuery } from '@tanstack/react-query'
import api from '../services/api'
import EntityLink from '../components/ui/EntityLink'
import {
  ArrowLeft, Package, Clock, Ruler, Camera, Truck, History,
  CheckCircle, XCircle, AlertTriangle, Wrench,
  FileText, ChevronDown, ChevronRight,
} from 'lucide-react'
import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { clsx } from 'clsx'

type R = Record<string, unknown>

const phaseStatusColors: Record<string, string> = {
  completed:   'bg-green-500/20 text-green-300',
  in_progress: 'bg-blue-500/20 text-blue-300',
  pending:     'bg-gray-500/20 text-gray-500 dark:text-gray-400',
  skipped:     'bg-gray-700/20 text-gray-600 dark:text-gray-300',
  on_hold:     'bg-amber-500/20 text-amber-300',
}

const inspectionColors: Record<string, string> = {
  aprobado:    'bg-green-500/20 text-green-300 border-green-500/30',
  rechazado:   'bg-red-500/20 text-red-300 border-red-500/30',
  condiciónal: 'bg-amber-500/20 text-amber-300 border-amber-500/30',
  pendiente:   'bg-gray-500/20 text-gray-500 dark:text-gray-400 border-gray-500/30',
}

function fmt(v: unknown): string {
  if (v == null || v === '') return '-'
  return String(v)
}
function fmtDate(v: unknown): string {
  if (!v) return '-'
  try { return new Date(String(v)).toLocaleString('es-ES', { day: '2-digit', month: '2-digit', year: 'numeric', hour: '2-digit', minute: '2-digit' }) }
  catch { return String(v) }
}
function fmtNum(v: unknown, dec = 1): string {
  if (v == null) return '-'
  return Number(v).toLocaleString('es-ES', { minimumFractionDigits: dec, maximumFractionDigits: dec })
}
function fmtMins(mins: unknown): string {
  if (!mins || Number(mins) === 0) return '-'
  const m = Number(mins)
  if (m < 60) return `${Math.round(m)} min`
  return `${Math.floor(m / 60)}h ${Math.round(m % 60)}m`
}

export default function LotSheet() {
  const { t } = useTranslation()
  const { woId, instanceId } = useParams<{ woId: string; instanceId: string }>()
  const navigate = useNavigate()
  const [expandedPhase, setExpandedPhase] = useState<string | null>(null)
  const [showLifecycle, setShowLifecycle] = useState(false)

  const { data, isLoading, error } = useQuery({
    queryKey: ['lot-sheet', woId, instanceId],
    queryFn: () => {
      const url = woId
        ? `/work-orders/${woId}/lot-sheet/${instanceId}`
        : `/work-orders/lot-sheet-by-instance/${instanceId}`
      return api.get(url).then(r => r.data)
    },
    enabled: !!instanceId,
  })

  if (isLoading) return <div className="animate-pulse p-6 space-y-4"><div className="h-12 bg-gray-800 rounded" /><div className="h-64 bg-gray-800 rounded" /></div>
  if (error || !data) return <div className="p-6 text-red-400">{t('lotSheet.loadingError')}</div>

  const inst = data.instance as R
  const wo = data.work_order as R | null
  const phases = (data.phases || []) as R[]
  const timeLogs = (data.time_logs || []) as R[]
  const subcontracts = (data.subcontracts || []) as R[]
  const inspections = (data.inspections || []) as R[]
  const measurements = (data.measurements || []) as R[]
  const images = (data.images || []) as R[]
  const documents = (data.documents || []) as R[]
  const lifecycle = (data.lifecycle || []) as R[]
  const consumables = (data.consumables || []) as R[]
  const totals = (data.totals || {}) as R

  return (
    <div className="min-h-screen bg-gray-950 text-gray-100 p-6 max-w-6xl mx-auto">
      {/* Header */}
      <div className="flex items-center gap-3 mb-6">
        <button onClick={() => navigate(-1)} className="p-2 hover:bg-gray-800 rounded">
          <ArrowLeft size={20} />
        </button>
        <Package size={24} className="text-blue-400" />
        <div className="flex-1">
          <h1 className="text-xl font-bold font-mono">{fmt(inst.barcode_id)}</h1>
          <p className="text-sm text-gray-500 dark:text-gray-400">
            {t('lotSheet.title')} &middot; {t('lotSheet.die')}{' '}
            <EntityLink type="die" id={String(inst.die_number || '')} label={String(inst.die_number || '')} />
            {' '} &middot; {t('lotSheet.position')} {fmt(inst.position_code)} &middot; {fmt(inst.component_category)}
          </p>
        </div>
        {wo && (
          <EntityLink type="work-order" id={String(wo.id || '')} label={String(wo.wo_number || '')} />
        )}
      </div>

      {/* Summary Cards */}
      <div className="grid grid-cols-2 md:grid-cols-5 gap-3 mb-6">
        <div className="bg-gray-900 border border-gray-800 rounded-lg p-3 text-center">
          <p className="text-xs text-gray-600 dark:text-gray-300">{t('lotSheet.phases')}</p>
          <p className="text-lg font-bold">{fmt(totals.completed_phases)}/{fmt(totals.total_phases)}</p>
        </div>
        <div className="bg-gray-900 border border-gray-800 rounded-lg p-3 text-center">
          <p className="text-xs text-gray-600 dark:text-gray-300">{t('lotSheet.totalTime')}</p>
          <p className="text-lg font-bold">{fmtMins(totals.total_minutes)}</p>
        </div>
        <div className="bg-gray-900 border border-gray-800 rounded-lg p-3 text-center">
          <p className="text-xs text-gray-600 dark:text-gray-300">{t('lotSheet.totalCost')}</p>
          <p className="text-lg font-bold text-amber-400">{fmtNum(totals.total_cost_eur)} &euro;</p>
        </div>
        <div className="bg-gray-900 border border-gray-800 rounded-lg p-3 text-center">
          <p className="text-xs text-gray-600 dark:text-gray-300">{t('lotSheet.subcontracted')}</p>
          <p className="text-lg font-bold">{fmt(totals.subcontracted_phases)}</p>
        </div>
        <div className={clsx('border rounded-lg p-3 text-center', inspectionColors[String(totals.inspection_result)] || 'bg-gray-900 border-gray-800')}>
          <p className="text-xs text-gray-600 dark:text-gray-300">{t('lotSheet.dimensional')}</p>
          <p className="text-lg font-bold">{totals.inspection_result ? `${fmt(totals.points_ok)}/${fmt(totals.measurement_points)} OK` : t('lotSheet.pending')}</p>
        </div>
      </div>

      {/* General Info */}
      <section className="bg-gray-900 border border-gray-800 rounded-lg p-4 mb-4">
        <h2 className="font-semibold mb-3 flex items-center gap-2"><Wrench size={16} className="text-blue-400" /> {t('lotSheet.generalInfo')}</h2>
        <div className="grid grid-cols-2 md:grid-cols-4 gap-4 text-sm">
          <div><span className="text-gray-600 dark:text-gray-300">{t('lotSheet.status')}</span><p className="font-medium">{fmt(inst.status)}</p></div>
          <div><span className="text-gray-600 dark:text-gray-300">{t('lotSheet.material')}</span><p className="font-medium">{fmt(inst.material)}</p></div>
          <div><span className="text-gray-600 dark:text-gray-300">{t('lotSheet.hardness')}</span><p className="font-medium">{fmt(inst.hardness_spec)}</p></div>
          <div><span className="text-gray-600 dark:text-gray-300">{t('lotSheet.coating')}</span><p className="font-medium">{fmt(inst.coating)}</p></div>
          <div><span className="text-gray-600 dark:text-gray-300">{t('lotSheet.nominalLength')}</span><p className="font-medium">{fmtNum(inst.nominal_length_mm)} mm</p></div>
          <div><span className="text-gray-600 dark:text-gray-300">{t('lotSheet.currentLength')}</span><p className="font-medium">{fmtNum(inst.current_length_mm)} mm</p></div>
          <div><span className="text-gray-600 dark:text-gray-300">{t('lotSheet.minSafeLength')}</span><p className="font-medium">{fmtNum(inst.minimum_safe_length_mm)} mm</p></div>
          <div><span className="text-gray-600 dark:text-gray-300">{t('lotSheet.tuningTolerance')}</span><p className="font-medium">{inst.tuning_tolerance_mm != null ? `${fmtNum(inst.tuning_tolerance_mm)} mm` : '-'}</p></div>
          <div><span className="text-gray-600 dark:text-gray-300">{t('lotSheet.strokes')}</span><p className="font-medium">{inst.total_strokes ? Number(inst.total_strokes).toLocaleString() : '-'}</p></div>
          <div><span className="text-gray-600 dark:text-gray-300">{t('lotSheet.sharpenings')}</span><p className="font-medium">{fmt(inst.regrind_count)} / {fmt(inst.max_regrind_cycles)}</p></div>
          <div><span className="text-gray-600 dark:text-gray-300">{t('lotSheet.manufacturingBatch')}</span><p className="font-medium">{fmt(inst.manufacturing_batch)}</p></div>
          <div><span className="text-gray-600 dark:text-gray-300">{t('lotSheet.serialNumber')}</span><p className="font-medium">{fmt(inst.serial_number)}</p></div>
          <div><span className="text-gray-600 dark:text-gray-300">{t('lotSheet.supplierBatch')}</span><p className="font-medium">{fmt(inst.supplier_batch_number)}</p></div>
          <div><span className="text-gray-600 dark:text-gray-300">{t('lotSheet.certificate')}</span><p className="font-medium">{fmt(inst.certificate_number)}</p></div>
          <div><span className="text-gray-600 dark:text-gray-300">{t('lotSheet.smartCode')}</span><p className="font-mono font-medium">{fmt(inst.smart_code_instance)}</p></div>
          <div><span className="text-gray-600 dark:text-gray-300">{t('lotSheet.unitCost')}</span><p className="font-medium">{inst.unit_cost_eur ? `${fmtNum(inst.unit_cost_eur)} \u20ac` : '-'}</p></div>
        </div>
      </section>

      {/* Phases + Times */}
      <section className="bg-gray-900 border border-gray-800 rounded-lg overflow-hidden mb-4">
        <h2 className="font-semibold p-4 pb-2 flex items-center gap-2"><Clock size={16} className="text-green-400" /> {t('lotSheet.manufacturingPhases', { count: phases.length })}</h2>
        {phases.length === 0 ? (
          <p className="p-4 pt-0 text-gray-600 dark:text-gray-300 text-sm">{t('lotSheet.noPhases')}</p>
        ) : (
          <div className="divide-y divide-gray-800">
            {phases.map((ph, idx) => {
              const pid = String(ph.phase_id)
              const isExpanded = expandedPhase === pid
              const phaseLogs = timeLogs.filter(tl => String(tl.of_component_phase_id) === pid)
              const phaseConsumables = consumables.filter(c => String(c.of_component_phase_id) === pid)
              const phaseSub = subcontracts.filter(s => String(s.of_component_phase_id) === pid)
              return (
                <div key={pid}>
                  <button
                    onClick={() => setExpandedPhase(isExpanded ? null : pid)}
                    className="w-full px-4 py-3 flex items-center gap-3 hover:bg-gray-800/50 text-left"
                  >
                    {isExpanded ? <ChevronDown size={14} /> : <ChevronRight size={14} />}
                    <span className="text-xs text-gray-600 dark:text-gray-300 w-6">{idx + 1}</span>
                    <span className={clsx('px-2 py-0.5 rounded text-xs font-medium', phaseStatusColors[String(ph.phase_status)] || 'bg-gray-700 text-gray-500 dark:text-gray-400')}>
                      {String(ph.phase_status || 'pending')}
                    </span>
                    <span className="font-medium flex-1">{fmt(ph.phase_name)}</span>
                    {ph.is_subcontracted ? <Truck size={14} className="text-purple-400" /> : null}
                    <span className="text-xs text-gray-600 dark:text-gray-300">{fmtMins(ph.actual_minutes)} / {fmtMins(ph.estimated_minutes)} est.</span>
                    <span className="text-xs text-amber-400 tabular-nums w-20 text-right">{ph.total_cost_eur ? `${fmtNum(ph.total_cost_eur)} \u20ac` : '-'}</span>
                  </button>
                  {isExpanded && (
                    <div className="px-4 pb-3 ml-10 space-y-3">
                      {/* Phase details */}
                      <div className="grid grid-cols-2 md:grid-cols-4 gap-3 text-xs">
                        <div><span className="text-gray-600 dark:text-gray-300">{t('lotSheet.operator')}</span><p>{fmt(ph.operator_name)}</p></div>
                        <div><span className="text-gray-600 dark:text-gray-300">{t('lotSheet.start')}</span><p>{fmtDate(ph.started_at)}</p></div>
                        <div><span className="text-gray-600 dark:text-gray-300">{t('lotSheet.end')}</span><p>{fmtDate(ph.completed_at)}</p></div>
                        <div><span className="text-gray-600 dark:text-gray-300">{t('lotSheet.costs')}</span><p>{t('lotSheet.labor')}: {fmtNum(ph.labor_cost_eur)}\u20ac | {t('lotSheet.machine')}: {fmtNum(ph.machine_cost_eur)}\u20ac | {t('lotSheet.consumables')}: {fmtNum(ph.consumables_cost_eur)}\u20ac</p></div>
                      </div>
                      {/* Time logs */}
                      {phaseLogs.length > 0 && (
                        <div>
                          <p className="text-xs text-gray-600 dark:text-gray-300 mb-1">{t('lotSheet.timeLogs', { count: phaseLogs.length })}</p>
                          <div className="space-y-1">
                            {phaseLogs.map((tl, i) => (
                              <div key={i} className="flex items-center gap-3 text-xs bg-gray-800/50 rounded px-2 py-1">
                                <span className="text-gray-500 dark:text-gray-400">{fmt(tl.operator_name)}</span>
                                <span>{fmtDate(tl.started_at)} &rarr; {fmtDate(tl.ended_at)}</span>
                                <span className="font-medium">{fmtNum(tl.duration_minutes, 0)} min</span>
                                <span className="text-amber-400">{fmtNum(tl.labor_cost_eur)} &euro;</span>
                                <span className="text-gray-600 dark:text-gray-300">({fmtNum(tl.chr_snapshot_eur_hour)} &euro;/h)</span>
                              </div>
                            ))}
                          </div>
                        </div>
                      )}
                      {/* Consumables */}
                      {phaseConsumables.length > 0 && (
                        <div>
                          <p className="text-xs text-gray-600 dark:text-gray-300 mb-1">{t('lotSheet.consumables')}</p>
                          {phaseConsumables.map((c, i) => (
                            <div key={i} className="flex items-center gap-3 text-xs bg-gray-800/50 rounded px-2 py-1">
                              <span className="flex-1">{fmt(c.description)}</span>
                              <span>x{fmt(c.quantity)}</span>
                              <span className="text-amber-400">{fmtNum(c.total_cost_eur)} &euro;</span>
                            </div>
                          ))}
                        </div>
                      )}
                      {/* Subcontract */}
                      {phaseSub.length > 0 && (
                        <div>
                          <p className="text-xs text-gray-600 dark:text-gray-300 mb-1">{t('lotSheet.subcontracting')}</p>
                          {phaseSub.map((s, i) => (
                            <div key={i} className="flex items-center gap-3 text-xs bg-purple-900/30 border border-purple-500/20 rounded px-2 py-1">
                              <Truck size={12} className="text-purple-400" />
                              <span className="font-medium">{fmt(s.supplier_name)}</span>
                              <span>PO: {fmt(s.po_number)}</span>
                              <span>{fmt(s.status)}</span>
                              <span>{t('lotSheet.sent')}: {fmtDate(s.sent_at)}</span>
                              <span>{t('lotSheet.received')}: {fmtDate(s.received_at)}</span>
                              <span className="text-amber-400">{s.actual_cost_eur ? `${fmtNum(s.actual_cost_eur)} \u20ac` : '-'}</span>
                            </div>
                          ))}
                        </div>
                      )}
                    </div>
                  )}
                </div>
              )
            })}
          </div>
        )}
      </section>

      {/* Dimensional Inspection */}
      <section className="bg-gray-900 border border-gray-800 rounded-lg p-4 mb-4">
        <h2 className="font-semibold mb-3 flex items-center gap-2"><Ruler size={16} className="text-cyan-400" /> {t('lotSheet.dimensionalReport')}</h2>
        {inspections.length === 0 ? (
          <p className="text-gray-600 dark:text-gray-300 text-sm">{t('lotSheet.noInspections')}</p>
        ) : (
          <>
            {inspections.map((insp, i) => (
              <div key={i} className={clsx('border rounded-lg p-3 mb-3', inspectionColors[String(insp.result)] || 'border-gray-700')}>
                <div className="flex items-center justify-between mb-2">
                  <div className="flex items-center gap-2">
                    {insp.result === 'aprobado' ? <CheckCircle size={16} className="text-green-400" /> :
                     insp.result === 'rechazado' ? <XCircle size={16} className="text-red-400" /> :
                     <AlertTriangle size={16} className="text-amber-400" />}
                    <span className="font-medium uppercase text-sm">{fmt(insp.result)}</span>
                    <span className="text-xs text-gray-600 dark:text-gray-300">{fmt(insp.disposition)}</span>
                  </div>
                  <span className="text-xs text-gray-600 dark:text-gray-300">{fmtDate(insp.inspected_at)} &middot; {fmt(insp.inspector_name)}</span>
                </div>
                <div className="grid grid-cols-2 md:grid-cols-5 gap-3 text-xs mb-2">
                  <div><span className="text-gray-600 dark:text-gray-300">{t('lotSheet.points')}</span><p>{fmt(insp.total_points_checked)}</p></div>
                  <div><span className="text-gray-600 dark:text-gray-300">{t('lotSheet.inTolerance')}</span><p className="text-green-400">{fmt(insp.points_in_tolerance)}</p></div>
                  <div><span className="text-gray-600 dark:text-gray-300">{t('lotSheet.outOfTolerance')}</span><p className="text-red-400">{fmt(insp.points_out_tolerance)}</p></div>
                  <div><span className="text-gray-600 dark:text-gray-300">{t('lotSheet.maxDeviation')}</span><p>{fmtNum(insp.max_deviation_mm, 3)} mm</p></div>
                  <div><span className="text-gray-600 dark:text-gray-300">{t('lotSheet.avgDeviation')}</span><p>{fmtNum(insp.avg_deviation_mm, 3)} mm</p></div>
                </div>
              </div>
            ))}
            {/* Measurement points table */}
            {measurements.length > 0 && (
              <div className="overflow-x-auto mt-3">
                <table className="w-full text-xs">
                  <thead className="bg-gray-800/50 text-gray-500 dark:text-gray-400">
                    <tr>
                      <th className="px-3 py-1.5 text-left">#</th>
                      <th className="px-3 py-1.5 text-left">{t('lotSheet.point')}</th>
                      <th className="px-3 py-1.5 text-left">{t('lotSheet.type')}</th>
                      <th className="px-3 py-1.5 text-right">{t('lotSheet.nominal')}</th>
                      <th className="px-3 py-1.5 text-right">{t('lotSheet.tolUpper')}</th>
                      <th className="px-3 py-1.5 text-right">{t('lotSheet.tolLower')}</th>
                      <th className="px-3 py-1.5 text-right">{t('lotSheet.measured')}</th>
                      <th className="px-3 py-1.5 text-right">{t('lotSheet.deviation')}</th>
                      <th className="px-3 py-1.5 text-center">OK</th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-gray-800">
                    {measurements.map((m, i) => (
                      <tr key={i} className={clsx('hover:bg-gray-800/30', !m.is_in_tolerance && 'bg-red-900/10')}>
                        <td className="px-3 py-1.5">{fmt(m.point_number)}</td>
                        <td className="px-3 py-1.5">{fmt(m.point_name)}</td>
                        <td className="px-3 py-1.5 text-gray-500 dark:text-gray-400">{fmt(m.characteristic_type)}</td>
                        <td className="px-3 py-1.5 text-right">{fmtNum(m.nominal_value, 3)}</td>
                        <td className="px-3 py-1.5 text-right text-green-400">+{fmtNum(m.upper_tolerance, 3)}</td>
                        <td className="px-3 py-1.5 text-right text-red-400">{fmtNum(m.lower_tolerance, 3)}</td>
                        <td className="px-3 py-1.5 text-right font-medium">{fmtNum(m.measured_value, 3)}</td>
                        <td className="px-3 py-1.5 text-right">{fmtNum(m.deviation, 3)}</td>
                        <td className="px-3 py-1.5 text-center">
                          {m.is_in_tolerance ? <CheckCircle size={12} className="inline text-green-400" /> : <XCircle size={12} className="inline text-red-400" />}
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            )}
          </>
        )}
      </section>

      {/* Images + Documents */}
      {(images.length > 0 || documents.length > 0) && (
        <section className="bg-gray-900 border border-gray-800 rounded-lg p-4 mb-4">
          <h2 className="font-semibold mb-3 flex items-center gap-2"><Camera size={16} className="text-pink-400" /> {t('lotSheet.imagesAndDocuments')}</h2>
          {images.length > 0 && (
            <div className="grid grid-cols-2 md:grid-cols-4 gap-3 mb-3">
              {images.map((img, i) => (
                <div key={i} className="bg-gray-800 rounded-lg p-2 text-center">
                  <div className="w-full h-32 bg-gray-700 rounded flex items-center justify-center mb-1">
                    <Camera size={24} className="text-gray-600 dark:text-gray-300" />
                  </div>
                  <p className="text-xs truncate">{fmt(img.file_name)}</p>
                  <p className="text-xs text-gray-600 dark:text-gray-300">{fmt(img.image_type)}</p>
                </div>
              ))}
            </div>
          )}
          {documents.length > 0 && (
            <div className="space-y-1">
              {documents.map((doc, i) => (
                <div key={i} className="flex items-center gap-3 text-sm bg-gray-800/50 rounded px-3 py-2">
                  <FileText size={14} className="text-gray-500 dark:text-gray-400" />
                  <span className="flex-1 truncate">{fmt(doc.file_name)}</span>
                  <span className="text-xs text-gray-600 dark:text-gray-300">{fmt(doc.document_type)}</span>
                  <span className="text-xs text-gray-600 dark:text-gray-300">v{fmt(doc.version)}</span>
                  <span className="text-xs text-gray-600">{fmtDate(doc.created_at)}</span>
                </div>
              ))}
            </div>
          )}
        </section>
      )}

      {/* Lifecycle */}
      <section className="bg-gray-900 border border-gray-800 rounded-lg overflow-hidden mb-4">
        <button
          onClick={() => setShowLifecycle(!showLifecycle)}
          className="w-full px-4 py-3 flex items-center justify-between hover:bg-gray-800/50"
        >
          <div className="flex items-center gap-2">
            <History size={16} className="text-violet-400" />
            <h2 className="font-semibold">{t('lotSheet.traceability', { count: lifecycle.length })}</h2>
          </div>
          <span className="text-xs text-gray-600 dark:text-gray-300">{showLifecycle ? t('lotSheet.hide') : t('lotSheet.show')}</span>
        </button>
        {showLifecycle && lifecycle.length > 0 && (
          <div className="px-4 pb-3 space-y-1">
            {lifecycle.map((ev, i) => (
              <div key={i} className="flex items-center gap-3 text-xs bg-gray-800/30 rounded px-3 py-2">
                <span className="text-gray-600 dark:text-gray-300 w-32 flex-shrink-0">{fmtDate(ev.created_at)}</span>
                <span className={clsx('px-2 py-0.5 rounded font-medium',
                  ev.event_type === 'installed' ? 'bg-green-900/50 text-green-300' :
                  ev.event_type === 'removed' ? 'bg-red-900/50 text-red-300' :
                  ev.event_type === 'ground' ? 'bg-amber-900/50 text-amber-300' :
                  'bg-gray-800 text-gray-300'
                )}>{fmt(ev.event_type)}</span>
                <span className="flex-1">{fmt(ev.event_notes)}</span>
                {ev.die_number ? <span className="text-gray-600 dark:text-gray-300">{t('lotSheet.die')} {fmt(ev.die_number)}</span> : null}
                {ev.work_order_number ? <span className="text-gray-600 dark:text-gray-300">{t('lotSheet.workOrder')} {fmt(ev.work_order_number)}</span> : null}
                <span className="text-gray-600">{fmt(ev.performed_by_name)}</span>
                {ev.strokes_at_event ? <span className="text-gray-600 dark:text-gray-300">{Number(ev.strokes_at_event).toLocaleString()} {t('lotSheet.strokes')}</span> : null}
              </div>
            ))}
          </div>
        )}
      </section>
    </div>
  )
}
