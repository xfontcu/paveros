/**
 * SpareRecallTraceability — Recambios: Trazabilidad y Recall (IATF 8.5.2)
 *
 * Pantalla de "simulacro de recall": dado un LOTE de material (acero/colada),
 * muestra el UNIVERSO afectado — qué componentes están montados en troqueles,
 * qué recambios se han consumido y qué envíos a cliente quedan impactados.
 *
 * Endpoints backend (FastAPI :8012, proxy /api/v1):
 *   1. GET /spare-parts/recall/material-lots
 *   2. GET /spare-parts/recall/universe/{material_lot_id}
 *   3. GET /spare-parts/recall/subcontract-history/{spare_id}
 *   4. GET /spare-parts/recall/genealogy/{component_instance_id}
 *
 * Convenciones reutilizadas: Tailwind dark theme, lucide-react, i18n con fallback,
 * SectionErrorBoundary, EntityLink, getErrorMessage. Solo frontend — sin backend/BD.
 */
import { useState, useEffect, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import {
  ShieldAlert, Layers, AlertTriangle, RefreshCw, Search, Package, Wrench,
  Truck, History, ChevronRight, FileCheck, Boxes,
} from 'lucide-react'
import { spareParts, getErrorMessage } from '../services/api'
import EntityLink from '../components/ui/EntityLink'
import SectionErrorBoundary from '../components/ui/SectionErrorBoundary'

// ── Tipos fuertes (evita `any`) ──────────────────────────────────────────────

interface MaterialLot {
  id: string
  lot_code?: string
  material_grade?: string
  hardness_hrc?: number | null
  supplier_lot_ref?: string
  received_date?: string
}

interface RecallAfectado {
  afectado_tipo?: string
  afectado_id?: string
  referencia?: string
  troquel?: string
  work_order_id?: string
  customer_id?: string
  fecha?: string
  lot_code?: string
  supplier_lot_ref?: string
}

interface RecallUniverse {
  material_lot_id?: string
  resumen?: Record<string, number>
  afectados?: RecallAfectado[]
  count?: number
}

interface SubcontractMovement {
  movement_type?: string
  moved_at?: string
  die_number?: string
  work_order_id?: string
  cost_eur?: number | null
  reason?: string
}

interface SubcontractHistory {
  spare_id?: string
  history?: SubcontractMovement[]
  count?: number
}

// ── Datos demo (modo IMPLEMENTACION) ─────────────────────────────────────────
const DEMO_LOT_CODE = 'DEMO-HEAT-M2003-001'
const DEMO_SPARE_ID = '51EFAAB2-2529-F111-BD9A-3CE9F7C1ABEB'
const DEMO_DIE = 'M-2003'

// ── Helpers de presentación ──────────────────────────────────────────────────

/** Etiquetas legibles por tipo de afectado (claves del resumen + filas). */
const AFECTADO_LABELS: Record<string, string> = {
  componente_en_troquel: 'Componentes en troquel',
  componentes_en_troquel: 'Componentes en troquel',
  componente: 'Componentes en troquel',
  recambio_consumido: 'Recambios consumidos',
  recambios_consumidos: 'Recambios consumidos',
  recambio: 'Recambios consumidos',
  envio_cliente: 'Envíos a cliente',
  envios_cliente: 'Envíos a cliente',
  envio: 'Envíos a cliente',
}

const AFECTADO_STYLES: Record<string, { badge: string; row: string }> = {
  componente: { badge: 'bg-blue-500/20 text-blue-300', row: 'text-blue-300' },
  recambio: { badge: 'bg-purple-500/20 text-purple-300', row: 'text-purple-300' },
  envio: { badge: 'bg-amber-500/20 text-amber-300', row: 'text-amber-300' },
}

/** Normaliza el tipo a una familia: componente | recambio | envio. */
function tipoFamily(tipo?: string): 'componente' | 'recambio' | 'envio' | 'otro' {
  const v = (tipo || '').toLowerCase()
  if (v.includes('componente')) return 'componente'
  if (v.includes('recambio')) return 'recambio'
  if (v.includes('envio') || v.includes('envío') || v.includes('cliente') || v.includes('shipment')) return 'envio'
  return 'otro'
}

function fmtDate(value?: string): string {
  if (!value) return '-'
  const d = new Date(value)
  return isNaN(d.getTime()) ? value : d.toLocaleDateString('es-ES')
}

function fmtDateTime(value?: string): string {
  if (!value) return '-'
  const d = new Date(value)
  return isNaN(d.getTime()) ? value : d.toLocaleString('es-ES')
}

function fmtEur(value: number | null | undefined): string {
  if (value == null) return '-'
  return Number(value).toLocaleString('es-ES', { minimumFractionDigits: 2, maximumFractionDigits: 2 }) + ' EUR'
}

// ── Tarjeta resumen ──────────────────────────────────────────────────────────
function SummaryCard({ icon: Icon, label, value, color }: {
  icon: typeof Package; label: string; value: number | string; color: 'blue' | 'purple' | 'amber' | 'gray'
}) {
  const colors: Record<string, string> = {
    blue: 'from-blue-500/20 to-blue-600/5 border-blue-500/30',
    purple: 'from-purple-500/20 to-purple-600/5 border-purple-500/30',
    amber: 'from-amber-500/20 to-amber-600/5 border-amber-500/30',
    gray: 'from-gray-500/20 to-gray-600/5 border-gray-500/30',
  }
  const iconColors: Record<string, string> = {
    blue: 'text-blue-400', purple: 'text-purple-400', amber: 'text-amber-400', gray: 'text-gray-400',
  }
  return (
    <div className={`rounded-xl border bg-gradient-to-br p-4 ${colors[color]}`}>
      <div className="flex items-center gap-3">
        <Icon size={20} className={iconColors[color]} />
        <span className="text-sm text-gray-500 dark:text-gray-400">{label}</span>
      </div>
      <div className="mt-2 text-2xl font-bold text-white">{value}</div>
    </div>
  )
}

// ── Panel: Historial de subcontratación de un recambio ───────────────────────
function SubcontractPanel({ spareId, onClose }: { spareId: string; onClose: () => void }) {
  const { t } = useTranslation()
  const [data, setData] = useState<SubcontractHistory | null>(null)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')

  useEffect(() => {
    let active = true
    setLoading(true)
    setError('')
    spareParts.recallSubcontractHistory(spareId)
      .then((res: SubcontractHistory) => { if (active) setData(res) })
      .catch((err: unknown) => { if (active) setError(getErrorMessage(err)) })
      .finally(() => { if (active) setLoading(false) })
    return () => { active = false }
  }, [spareId])

  const history = data?.history ?? []

  return (
    <div className="bg-gray-900/50 border border-purple-500/30 rounded-xl overflow-hidden">
      <div className="flex items-center justify-between px-4 py-3 border-b border-gray-800 bg-purple-500/5">
        <div className="flex items-center gap-2">
          <History size={18} className="text-purple-400" />
          <h3 className="font-semibold text-white">
            {t('spareRecall.subcontractTitle', 'Historial de subcontratación del recambio')}
          </h3>
          <span className="font-mono text-xs text-purple-300">{spareId}</span>
        </div>
        <button onClick={onClose} className="p-1 hover:bg-gray-800 rounded-lg text-gray-500 dark:text-gray-400" aria-label={t('common.close', 'Cerrar')}>
          &times;
        </button>
      </div>

      {loading && (
        <div className="text-center py-8 text-gray-600 dark:text-gray-300">
          {t('spareRecall.loading', 'Cargando…')}
        </div>
      )}
      {error && (
        <div className="m-4 bg-red-500/10 border border-red-500/30 rounded-lg p-3 text-red-300 text-sm">{error}</div>
      )}

      {!loading && !error && (
        <table className="w-full text-sm">
          <thead>
            <tr className="border-b border-gray-800 text-gray-500 dark:text-gray-400">
              <th className="text-left px-4 py-3 font-medium">{t('spareRecall.date', 'Fecha')}</th>
              <th className="text-left px-4 py-3 font-medium">{t('spareRecall.movement', 'Movimiento')}</th>
              <th className="text-left px-4 py-3 font-medium">{t('spareRecall.die', 'Troquel')}</th>
              <th className="text-left px-4 py-3 font-medium">{t('spareRecall.workOrder', 'OT')}</th>
              <th className="text-right px-4 py-3 font-medium">{t('spareRecall.cost', 'Coste')}</th>
              <th className="text-left px-4 py-3 font-medium">{t('spareRecall.reason', 'Motivo')}</th>
            </tr>
          </thead>
          <tbody>
            {history.map((mv, i) => (
              <tr key={i} className="border-b border-gray-800/50 hover:bg-gray-800/30">
                <td className="px-4 py-3 text-gray-500 dark:text-gray-400 text-xs">{fmtDateTime(mv.moved_at)}</td>
                <td className="px-4 py-3">
                  <span className="px-2 py-0.5 rounded-full text-xs font-medium bg-purple-500/20 text-purple-300">
                    {mv.movement_type || '-'}
                  </span>
                </td>
                <td className="px-4 py-3 text-xs">
                  <EntityLink type="die" id={undefined} label={mv.die_number} showIcon={false} fallback="-" />
                </td>
                <td className="px-4 py-3 text-xs">
                  <EntityLink type="work-order" id={mv.work_order_id} label={mv.work_order_id} showIcon={false} fallback="-" />
                </td>
                <td className="px-4 py-3 text-right text-cyan-300 text-xs">{fmtEur(mv.cost_eur)}</td>
                <td className="px-4 py-3 text-gray-500 dark:text-gray-400 text-xs">{mv.reason || '-'}</td>
              </tr>
            ))}
            {history.length === 0 && (
              <tr><td colSpan={6} className="text-center py-8 text-gray-600 dark:text-gray-300">
                {t('spareRecall.noSubcontract', 'Sin subcontrataciones registradas para este recambio')}
              </td></tr>
            )}
          </tbody>
        </table>
      )}
    </div>
  )
}

// ── Página principal ─────────────────────────────────────────────────────────
export default function SpareRecallTraceability() {
  const { t } = useTranslation()

  const [lots, setLots] = useState<MaterialLot[]>([])
  const [loadingLots, setLoadingLots] = useState(true)
  const [lotsError, setLotsError] = useState('')
  const [search, setSearch] = useState('')

  const [selectedLot, setSelectedLot] = useState<MaterialLot | null>(null)
  const [universe, setUniverse] = useState<RecallUniverse | null>(null)
  const [loadingUniverse, setLoadingUniverse] = useState(false)
  const [universeError, setUniverseError] = useState('')

  const [activeSpareId, setActiveSpareId] = useState<string | null>(null)

  // 1) Cargar lotes de material
  const loadLots = useCallback(() => {
    setLoadingLots(true)
    setLotsError('')
    spareParts.recallMaterialLots()
      .then((res: { material_lots?: MaterialLot[] }) => setLots(res?.material_lots ?? []))
      .catch((err: unknown) => setLotsError(getErrorMessage(err)))
      .finally(() => setLoadingLots(false))
  }, [])

  useEffect(() => { loadLots() }, [loadLots])

  // 2) Al elegir un lote → cargar universo de recall
  const selectLot = useCallback((lot: MaterialLot) => {
    setSelectedLot(lot)
    setActiveSpareId(null)
    setUniverse(null)
    setLoadingUniverse(true)
    setUniverseError('')
    spareParts.recallUniverse(lot.id)
      .then((res: RecallUniverse) => setUniverse(res))
      .catch((err: unknown) => setUniverseError(getErrorMessage(err)))
      .finally(() => setLoadingUniverse(false))
  }, [])

  const filteredLots = lots.filter(l => {
    if (!search.trim()) return true
    const q = search.toLowerCase()
    return (
      (l.lot_code || '').toLowerCase().includes(q) ||
      (l.material_grade || '').toLowerCase().includes(q) ||
      (l.supplier_lot_ref || '').toLowerCase().includes(q)
    )
  })

  // Resumen → conteos por familia
  const afectados = universe?.afectados ?? []
  const resumen = universe?.resumen ?? {}
  const countByFamily = (fam: 'componente' | 'recambio' | 'envio') => {
    // Preferir el resumen del backend; si no, contar las filas.
    const fromResumen = Object.entries(resumen)
      .filter(([k]) => tipoFamily(k) === fam)
      .reduce((s, [, v]) => s + (Number(v) || 0), 0)
    if (fromResumen > 0) return fromResumen
    return afectados.filter(a => tipoFamily(a.afectado_tipo) === fam).length
  }
  const totalAfectados = universe?.count ?? afectados.length

  return (
    <div className="min-h-screen bg-gray-950 text-white p-6 space-y-6">
      {/* Cabecera */}
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-2xl font-bold flex items-center gap-2">
            <ShieldAlert className="text-red-400" />
            {t('spareRecall.title', 'Recambios — Trazabilidad y Recall (IATF 8.5.2)')}
          </h1>
          <p className="text-sm text-gray-500 dark:text-gray-400 mt-1">
            {t('spareRecall.subtitle', 'Simulacro de recall: dado un lote de material, qué troqueles, recambios y clientes están afectados.')}
          </p>
        </div>
        <button onClick={loadLots} className="p-2 rounded-lg bg-gray-800 hover:bg-gray-700" aria-label={t('spareRecall.refresh', 'Recargar')}>
          <RefreshCw size={16} className={loadingLots ? 'animate-spin' : ''} />
        </button>
      </div>

      {/* Pista demo (modo IMPLEMENTACION) */}
      <div className="bg-blue-900/20 border border-blue-500/30 rounded-xl p-3 text-xs text-blue-200 flex flex-wrap items-center gap-x-4 gap-y-1">
        <span className="font-semibold text-blue-300">{t('spareRecall.demoHint', 'Datos demo (modo IMPLEMENTACION):')}</span>
        <span>{t('spareRecall.demoLot', 'Lote')}: <span className="font-mono">{DEMO_LOT_CODE}</span></span>
        <span>{t('spareRecall.demoDie', 'Troquel')}: <span className="font-mono">{DEMO_DIE}</span></span>
        <span>{t('spareRecall.demoSpare', 'Recambio con 3 subcontrataciones')}: <span className="font-mono">{DEMO_SPARE_ID}</span></span>
      </div>

      <div className="grid grid-cols-1 lg:grid-cols-3 gap-6">
        {/* Columna izquierda — Lotes de material */}
        <SectionErrorBoundary fallbackTitle={t('spareRecall.errorLots', 'Error al cargar lotes de material')}>
        <div className="lg:col-span-1 space-y-3">
          <div className="flex items-center gap-2">
            <Layers size={18} className="text-blue-400" />
            <h2 className="font-semibold text-white">{t('spareRecall.materialLots', 'Lotes de material')}</h2>
            {!loadingLots && <span className="text-xs text-gray-600 dark:text-gray-300">({lots.length})</span>}
          </div>

          <div className="relative">
            <Search size={14} className="absolute left-3 top-1/2 -translate-y-1/2 text-gray-600 dark:text-gray-300" />
            <input
              type="text"
              value={search}
              onChange={e => setSearch(e.target.value)}
              placeholder={t('spareRecall.searchLot', 'Buscar lote, calidad o ref. proveedor…')}
              className="w-full pl-9 pr-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-white placeholder-gray-500 focus:border-blue-500 focus:outline-none"
            />
          </div>

          {lotsError && (
            <div className="bg-red-500/10 border border-red-500/30 rounded-lg p-3 text-red-300 text-sm">{lotsError}</div>
          )}

          {loadingLots ? (
            <div className="text-center py-8 text-gray-600 dark:text-gray-300">{t('spareRecall.loading', 'Cargando…')}</div>
          ) : (
            <div className="space-y-2 max-h-[70vh] overflow-y-auto pr-1">
              {filteredLots.map(lot => {
                const isSel = selectedLot?.id === lot.id
                return (
                  <button
                    key={lot.id}
                    onClick={() => selectLot(lot)}
                    className={`w-full text-left rounded-xl border p-3 transition-colors ${
                      isSel ? 'border-blue-500/60 bg-blue-500/10' : 'border-gray-800 bg-gray-900/50 hover:bg-gray-800/50'
                    }`}
                  >
                    <div className="flex items-center justify-between gap-2">
                      <span className="font-mono font-semibold text-blue-300 truncate">{lot.lot_code || lot.id}</span>
                      {lot.hardness_hrc != null && (
                        <span className="text-xs text-gray-500 dark:text-gray-400 whitespace-nowrap">{lot.hardness_hrc} HRC</span>
                      )}
                    </div>
                    <div className="mt-1 flex items-center gap-2 text-xs text-gray-500 dark:text-gray-400 flex-wrap">
                      {lot.material_grade && <span className="text-gray-300">{lot.material_grade}</span>}
                      {lot.supplier_lot_ref && <span>· {lot.supplier_lot_ref}</span>}
                      {lot.received_date && <span>· {fmtDate(lot.received_date)}</span>}
                    </div>
                  </button>
                )
              })}
              {filteredLots.length === 0 && (
                <div className="text-center py-8 text-gray-600 dark:text-gray-300">
                  {t('spareRecall.noLots', 'No hay lotes de material')}
                </div>
              )}
            </div>
          )}
        </div>
        </SectionErrorBoundary>

        {/* Columna derecha — Universo de recall */}
        <div className="lg:col-span-2 space-y-6">
          {!selectedLot && (
            <div className="border border-dashed border-gray-800 rounded-2xl p-12 text-center text-gray-600 dark:text-gray-300">
              <Boxes size={40} className="mx-auto mb-3 text-gray-700" />
              {t('spareRecall.selectLotPrompt', 'Selecciona un lote de material para simular el recall y ver el universo afectado.')}
            </div>
          )}

          {selectedLot && (
            <SectionErrorBoundary fallbackTitle={t('spareRecall.errorUniverse', 'Error al cargar el universo de recall')}>
            <div className="space-y-6">
              {/* Cabecera del lote seleccionado */}
              <div className="bg-gray-900/50 border border-gray-800 rounded-xl p-4">
                <div className="flex items-center gap-2 mb-2">
                  <FileCheck size={18} className="text-blue-400" />
                  <h2 className="font-semibold text-white">{t('spareRecall.recallUniverse', 'Universo de recall')}</h2>
                </div>
                <div className="flex flex-wrap items-center gap-x-6 gap-y-1 text-sm">
                  <span><span className="text-gray-500 dark:text-gray-400">{t('spareRecall.lot', 'Lote')}: </span><span className="font-mono text-blue-300">{selectedLot.lot_code || selectedLot.id}</span></span>
                  {selectedLot.material_grade && <span><span className="text-gray-500 dark:text-gray-400">{t('spareRecall.grade', 'Calidad')}: </span><span className="text-white">{selectedLot.material_grade}</span></span>}
                  {selectedLot.hardness_hrc != null && <span><span className="text-gray-500 dark:text-gray-400">{t('spareRecall.hardness', 'Dureza')}: </span><span className="text-white">{selectedLot.hardness_hrc} HRC</span></span>}
                  {selectedLot.supplier_lot_ref && <span><span className="text-gray-500 dark:text-gray-400">{t('spareRecall.supplierRef', 'Ref. proveedor')}: </span><span className="font-mono text-gray-300">{selectedLot.supplier_lot_ref}</span></span>}
                </div>
              </div>

              {universeError && (
                <div className="bg-red-500/10 border border-red-500/30 rounded-lg p-3 text-red-300 text-sm">{universeError}</div>
              )}

              {loadingUniverse ? (
                <div className="text-center py-12 text-gray-600 dark:text-gray-300">{t('spareRecall.loadingUniverse', 'Calculando universo de recall…')}</div>
              ) : (
                <>
                  {/* Tarjetas resumen */}
                  <div className="grid grid-cols-2 md:grid-cols-4 gap-4">
                    <SummaryCard icon={Package} label={t('spareRecall.componentsInDie', 'Componentes en troquel')} value={countByFamily('componente')} color="blue" />
                    <SummaryCard icon={Wrench} label={t('spareRecall.sparesConsumed', 'Recambios consumidos')} value={countByFamily('recambio')} color="purple" />
                    <SummaryCard icon={Truck} label={t('spareRecall.shipments', 'Envíos a cliente')} value={countByFamily('envio')} color="amber" />
                    <SummaryCard icon={Boxes} label={t('spareRecall.totalAffected', 'Total afectados')} value={totalAfectados} color="gray" />
                  </div>

                  {totalAfectados > 0 && (
                    <div className="bg-red-900/20 border border-red-500/30 rounded-xl p-3 flex items-center gap-3 text-sm">
                      <AlertTriangle size={18} className="text-red-400 flex-shrink-0" />
                      <span className="text-red-200">
                        {t('spareRecall.impactWarning', 'Este lote impacta a {{n}} elementos trazables. Revisa los afectados antes de cerrar el simulacro.', { n: totalAfectados })}
                      </span>
                    </div>
                  )}

                  {/* Tabla detalle de afectados */}
                  <div className="bg-gray-900/50 border border-gray-800 rounded-xl overflow-hidden">
                    <div className="px-4 py-3 border-b border-gray-800 flex items-center gap-2">
                      <Boxes size={16} className="text-gray-400" />
                      <h3 className="font-semibold text-white text-sm">{t('spareRecall.affectedDetail', 'Detalle de afectados')}</h3>
                    </div>
                    <table className="w-full text-sm">
                      <thead>
                        <tr className="border-b border-gray-800 text-gray-500 dark:text-gray-400">
                          <th className="text-left px-4 py-3 font-medium">{t('spareRecall.type', 'Tipo')}</th>
                          <th className="text-left px-4 py-3 font-medium">{t('spareRecall.reference', 'Referencia')}</th>
                          <th className="text-left px-4 py-3 font-medium">{t('spareRecall.die', 'Troquel')}</th>
                          <th className="text-left px-4 py-3 font-medium">{t('spareRecall.workOrder', 'OT')}</th>
                          <th className="text-left px-4 py-3 font-medium">{t('spareRecall.customer', 'Cliente')}</th>
                          <th className="text-left px-4 py-3 font-medium">{t('spareRecall.date', 'Fecha')}</th>
                          <th className="px-4 py-3"></th>
                        </tr>
                      </thead>
                      <tbody>
                        {afectados.map((a, i) => {
                          const fam = tipoFamily(a.afectado_tipo)
                          const styles = AFECTADO_STYLES[fam] || { badge: 'bg-gray-500/20 text-gray-300', row: 'text-gray-300' }
                          const isSpare = fam === 'recambio' && !!a.afectado_id
                          return (
                            <tr key={i} className="border-b border-gray-800/50 hover:bg-gray-800/30">
                              <td className="px-4 py-3">
                                <span className={`px-2 py-0.5 rounded-full text-xs font-medium ${styles.badge}`}>
                                  {AFECTADO_LABELS[(a.afectado_tipo || '').toLowerCase()] || a.afectado_tipo || '-'}
                                </span>
                              </td>
                              <td className={`px-4 py-3 font-mono text-xs ${styles.row}`}>{a.referencia || a.afectado_id || '-'}</td>
                              <td className="px-4 py-3 text-xs">
                                <EntityLink type="die" id={undefined} label={a.troquel} showIcon={false} fallback="-" />
                              </td>
                              <td className="px-4 py-3 text-xs">
                                <EntityLink type="work-order" id={a.work_order_id} label={a.work_order_id} showIcon={false} fallback="-" />
                              </td>
                              <td className="px-4 py-3 text-xs text-gray-500 dark:text-gray-400 font-mono">{a.customer_id || '-'}</td>
                              <td className="px-4 py-3 text-xs text-gray-500 dark:text-gray-400">{fmtDate(a.fecha)}</td>
                              <td className="px-4 py-3 text-right">
                                {isSpare && (
                                  <button
                                    onClick={() => setActiveSpareId(a.afectado_id || null)}
                                    className="inline-flex items-center gap-1 px-2.5 py-1 text-xs rounded-lg bg-purple-500/20 text-purple-300 hover:bg-purple-500/30"
                                    title={t('spareRecall.viewSubcontract', 'Ver historial de subcontratación')}
                                  >
                                    <History size={12} /> {t('spareRecall.subcontract', 'Subcontrataciones')}
                                    <ChevronRight size={12} />
                                  </button>
                                )}
                              </td>
                            </tr>
                          )
                        })}
                        {afectados.length === 0 && (
                          <tr><td colSpan={7} className="text-center py-8 text-gray-600 dark:text-gray-300">
                            {t('spareRecall.noAffected', 'Este lote no afecta a ningún elemento trazable')}
                          </td></tr>
                        )}
                      </tbody>
                    </table>
                  </div>

                  {/* Panel de subcontratación (al pulsar un recambio) */}
                  {activeSpareId && (
                    <SectionErrorBoundary fallbackTitle={t('spareRecall.errorSubcontract', 'Error al cargar el historial de subcontratación')}>
                      <SubcontractPanel spareId={activeSpareId} onClose={() => setActiveSpareId(null)} />
                    </SectionErrorBoundary>
                  )}
                </>
              )}
            </div>
            </SectionErrorBoundary>
          )}
        </div>
      </div>
    </div>
  )
}
