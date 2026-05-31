/**
 * SparePartDetail — Migration 117
 * V6.4 Smart-Coding + Live Cost per Physical Unit.
 * Tabs: Info, Costes (NEW), Movimientos, Afilados, Trazabilidad.
 * Action buttons: Mover, Enviar a afilado, Montar en troquel, Dar de baja.
 */
import { useState, useEffect, useCallback } from 'react'
import { useParams, useNavigate } from 'react-router-dom'
import { useTranslation } from 'react-i18next'
import {
  ArrowLeft, Package, Wrench, ArrowRightLeft, Clock, MapPin,
  AlertTriangle, RefreshCw, Gauge, FileSearch, Settings,
  Euro, PlusCircle, X, Shield, Link2, Ruler, Factory, CheckCircle, FileText,
} from 'lucide-react'
import api, { getErrorMessage, visi, workOrders as workOrdersAPI, lifecycleAPI } from '../services/api'
import { EmptyDropdownNotice } from '../components/ui/EmptyDropdownNotice'
import EntityLink from '../components/ui/EntityLink'
import { GoToMaster, AddNewButton } from '../components/ui/DropdownActions'

 
type R = Record<string, any>

const STATUS_COLORS: Record<string, string> = {
  disponible: 'bg-green-500/20 text-green-300 border-green-500/30',
  pendiente_calidad: 'bg-amber-500/20 text-amber-300 border-amber-500/30',
  en_afilado: 'bg-yellow-500/20 text-yellow-300 border-yellow-500/30',
  en_reparacion: 'bg-orange-500/20 text-orange-300 border-orange-500/30',
  en_subcontratacion: 'bg-purple-500/20 text-purple-300 border-purple-500/30',
  en_metrologia: 'bg-cyan-500/20 text-cyan-300 border-cyan-500/30',
  cuarentena: 'bg-red-500/20 text-red-300 border-red-500/30',
  chatarra: 'bg-gray-500/20 text-gray-400 border-gray-500/30',
}

const STATUS_LABEL_KEYS: Record<string, string> = {
  disponible: 'sparePartDetail.statusAvailable', pendiente_calidad: 'sparePartDetail.statusPendingQuality', en_afilado: 'sparePartDetail.statusSharpening',
  en_reparacion: 'sparePartDetail.statusRepair', en_subcontratacion: 'sparePartDetail.statusSubcontract',
  en_metrologia: 'sparePartDetail.statusMetrology', cuarentena: 'sparePartDetail.statusQuarantine', chatarra: 'sparePartDetail.statusScrap',
}

const WEAR_CLASS_STYLES: Record<string, string> = {
  A: 'bg-red-500/20 text-red-300 border-red-500/30',
  B: 'bg-yellow-500/20 text-yellow-300 border-yellow-500/30',
  C: 'bg-gray-500/20 text-gray-400 border-gray-500/30',
}
const WEAR_CLASS_LABEL_KEYS: Record<string, string> = {
  A: 'sparePartDetail.wearHigh', B: 'sparePartDetail.wearMedium', C: 'sparePartDetail.wearNone',
}

const CATEGORY_LABEL_KEYS: Record<string, string> = {
  punch: 'sparePartDetail.catPunch', cutting_edge: 'sparePartDetail.catCuttingEdge', die: 'sparePartDetail.catDie', stripper: 'sparePartDetail.catStripper',
  ejector: 'sparePartDetail.catEjector', spring: 'sparePartDetail.catSpring', guide: 'sparePartDetail.catGuide', lift_pin: 'sparePartDetail.catLiftPin', holder: 'sparePartDetail.catHolder',
}

const COST_TYPE_LABEL_KEYS: Record<string, string> = {
  material: 'sparePartDetail.costMaterial',
  mecanizado: 'sparePartDetail.costMachining',
  subcontratacion: 'sparePartDetail.costSubcontract',
  afilado: 'sparePartDetail.costSharpening',
  recubrimiento: 'sparePartDetail.costCoating',
  ajuste: 'sparePartDetail.costAdjustment',
  otro: 'sparePartDetail.costOther',
}

const COST_TYPE_COLORS: Record<string, string> = {
  material: 'bg-blue-500',
  mecanizado: 'bg-green-500',
  subcontratacion: 'bg-purple-500',
  afilado: 'bg-yellow-500',
  recubrimiento: 'bg-cyan-500',
  ajuste: 'bg-orange-500',
  otro: 'bg-gray-500',
}

function InfoRow({ label, value }: { label: string; value: string | number | null | undefined }) {
  return (
    <div className="flex justify-between py-2 border-b border-gray-800/50">
      <span className="text-sm text-gray-500 dark:text-gray-400">{label}</span>
      <span className="text-sm text-white font-medium">{value ?? '-'}</span>
    </div>
  )
}

function formatEur(value: number | null | undefined): string {
  if (value == null) return '-'
  return Number(value).toLocaleString('es-ES', { minimumFractionDigits: 2, maximumFractionDigits: 2 })
}

// --- Cost Pie Chart (pure CSS) ---
function CostPieChart({ data }: { data: { type: string; amount: number }[] }) {
  const total = data.reduce((s, d) => s + d.amount, 0)
  const { t } = useTranslation()
  if (total === 0) return <div className="text-center py-8 text-gray-600 dark:text-gray-300">{t('sparePartDetail.noCostData')}</div>

  const items = data.filter(d => d.amount > 0).sort((a, b) => b.amount - a.amount)

  return (
    <div className="flex items-center gap-6">
      {/* Pseudo pie chart with stacked bar */}
      <div className="w-full">
        <div className="flex h-6 rounded-full overflow-hidden">
          {items.map((item) => {
            const pct = (item.amount / total) * 100
            return (
              <div
                key={item.type}
                className={`${COST_TYPE_COLORS[item.type] || 'bg-gray-500'} transition-all`}
                style={{ width: `${pct}%` }}
                title={`${t(COST_TYPE_LABEL_KEYS[item.type] || item.type)}: ${formatEur(item.amount)} EUR (${pct.toFixed(1)}%)`}
              />
            )
          })}
        </div>
        <div className="flex flex-wrap gap-3 mt-3">
          {items.map(item => (
            <div key={item.type} className="flex items-center gap-1.5">
              <div className={`w-3 h-3 rounded-full ${COST_TYPE_COLORS[item.type] || 'bg-gray-500'}`} />
              <span className="text-xs text-gray-500 dark:text-gray-400">{t(COST_TYPE_LABEL_KEYS[item.type] || item.type)}</span>
              <span className="text-xs text-white font-medium">{formatEur(item.amount)}</span>
              <span className="text-xs text-gray-600">({((item.amount / total) * 100).toFixed(0)}%)</span>
            </div>
          ))}
        </div>
      </div>
    </div>
  )
}

// --- Add Cost Modal ---
function AddCostModal({ spareId, onClose, onAdded }: { spareId: string; onClose: () => void; onAdded: () => void }) {
  const { t } = useTranslation()
  const [costType, setCostType] = useState('material')
  const [description, setDescription] = useState('')
  const [amount, setAmount] = useState('')
  const [sourceWoId, setSourceWoId] = useState('')
  const [sourceSubcontractId, setSourceSubcontractId] = useState('')
  const [saving, setSaving] = useState(false)
  const [error, setError] = useState('')

  // Dropdown options
  const [workOrders, setWorkOrders] = useState<Array<{id: string; id_number: string}>>([])
  const [subcontracts, setSubcontracts] = useState<Array<{id: string; code: string}>>([])

  // Load dropdown options
  useEffect(() => {
    Promise.all([
      workOrdersAPI.list({ page_size: 200 }).then((r: any) => {
        const items = Array.isArray(r) ? r : r?.items || []
        setWorkOrders(items)
      }).catch(() => { /* silent */ }),
      lifecycleAPI.subcontracting().then((r: any) => {
        const items = Array.isArray(r) ? r : r?.items || []
        setSubcontracts(items)
      }).catch(() => { /* silent */ }),
    ])
  }, [])

  const handleSave = async () => {
    if (!description.trim() || !amount) { setError(t('sparePartDetail.descriptionAmountRequired')); return }
    const amountNum = parseFloat(amount)
    if (isNaN(amountNum) || amountNum <= 0) { setError(t('sparePartDetail.amountPositive')); return }
    setSaving(true)
    setError('')
    try {
      await api.post(`/spare-parts/${spareId}/add-cost`, {
        cost_type: costType,
        description: description.trim(),
        amount_eur: amountNum,
        source_wo_id: sourceWoId || null,
        source_subcontract_id: sourceSubcontractId || null,
      })
      onAdded()
      onClose()
    } catch (err) {
      setError(getErrorMessage(err))
    } finally {
      setSaving(false)
    }
  }

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/60">
      <div className="bg-gray-900 border border-gray-700 rounded-2xl p-6 w-full max-w-md space-y-4">
        <div className="flex items-center justify-between">
          <h3 className="text-lg font-semibold text-white flex items-center gap-2"><PlusCircle size={18} className="text-cyan-400" /> {t('sparePartDetail.addCost')}</h3>
          <button onClick={onClose} className="text-gray-600 dark:text-gray-300 hover:text-gray-300" aria-label={t('common.close')}><X size={18} /></button>
        </div>

        {error && <div className="text-red-400 text-sm bg-red-500/10 border border-red-500/30 rounded-lg p-2">{error}</div>}

        <div className="space-y-3">
          <div>
            <label className="text-xs text-gray-500 dark:text-gray-400 block mb-1">{t('sparePartDetail.costType')}</label>
            <select value={costType} onChange={e => setCostType(e.target.value)} className="w-full px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-sm text-white">
              {Object.entries(COST_TYPE_LABEL_KEYS).map(([k, lk]) => <option key={k} value={k}>{t(lk)}</option>)}
            </select>
          </div>
          <div>
            <label className="text-xs text-gray-500 dark:text-gray-400 block mb-1">{t('common.description')}</label>
            <input type="text" value={description} onChange={e => setDescription(e.target.value)} placeholder={t('sparePartDetail.descriptionPlaceholder')} className="w-full px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-sm text-white placeholder-gray-600" />
          </div>
          <div>
            <label className="text-xs text-gray-500 dark:text-gray-400 block mb-1">{t('sparePartDetail.amountEur')}</label>
            <input type="number" step="0.01" min="0" value={amount} onChange={e => setAmount(e.target.value)} placeholder="0.00" className="w-full px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-sm text-white placeholder-gray-600" />
          </div>
          <div className="grid grid-cols-2 gap-3">
            <div>
              <div className="flex items-center gap-1 mb-1">
                <label className="text-xs text-gray-500 dark:text-gray-400">{t('sparePartDetail.sourceWo')}</label>
                <GoToMaster path="/work-orders" title={t('sparePartDetail.workOrders')} />
                <AddNewButton path="/work-orders?new=true" title={t('sparePartDetail.workOrder')} />
              </div>
              {workOrders.length === 0 ? (
                <EmptyDropdownNotice
                  entity="órdenes de trabajo"
                  masterPath="/work-orders"
                  hint="Crea una OT para imputar este coste"
                />
              ) : (
                <div className="flex gap-2 items-center">
                  <select value={sourceWoId} onChange={e => setSourceWoId(e.target.value)} className="flex-1 px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-sm text-white text-xs">
                    <option value="">-- {t('common.select')} --</option>
                    {workOrders.map(wo => <option key={wo.id} value={wo.id}>{wo.id_number}</option>)}
                  </select>
                  {sourceWoId && <EntityLink type="work-order" id={sourceWoId} label={sourceWoId.substring(0, 8)} showIcon={true} className="flex-shrink-0 text-blue-400 hover:text-blue-300" />}
                </div>
              )}
            </div>
            <div>
              <label className="text-xs text-gray-500 dark:text-gray-400 block mb-1">{t('sparePartDetail.sourceSubcontract')}</label>
              {subcontracts.length === 0 ? (
                <EmptyDropdownNotice
                  entity="subcontratas"
                  masterPath="/orders"
                  hint="Registra subcontratas para asociar este coste"
                />
              ) : (
                <div className="flex gap-2 items-center">
                  <select value={sourceSubcontractId} onChange={e => setSourceSubcontractId(e.target.value)} className="flex-1 px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-sm text-white text-xs">
                    <option value="">-- {t('common.select')} --</option>
                    {subcontracts.map(sc => <option key={sc.id} value={sc.id}>{sc.code}</option>)}
                  </select>
                  {sourceSubcontractId && <EntityLink type="order" id={sourceSubcontractId} label={sourceSubcontractId.substring(0, 8)} showIcon={true} className="flex-shrink-0 text-purple-400 hover:text-purple-300" />}
                </div>
              )}
            </div>
          </div>
        </div>

        <div className="flex justify-end gap-2 pt-2">
          <button onClick={onClose} className="px-4 py-2 text-sm rounded-lg bg-gray-800 text-gray-500 dark:text-gray-400 hover:bg-gray-700">{t('common.cancel')}</button>
          <button onClick={handleSave} disabled={saving} className="px-4 py-2 text-sm rounded-lg bg-cyan-600 text-white hover:bg-cyan-500 disabled:opacity-50 flex items-center gap-1">
            {saving ? <RefreshCw size={14} className="animate-spin" /> : <PlusCircle size={14} />}
            {t('common.save')}
          </button>
        </div>
      </div>
    </div>
  )
}

// --- Costes Tab ---
function CostesTab({ spareId }: { spareId: string }) {
  const { t } = useTranslation()
  const [costData, setCostData] = useState<R | null>(null)
  const [costSources, setCostSources] = useState<R[]>([])
  const [loading, setLoading] = useState(true)
  const [showAddModal, setShowAddModal] = useState(false)

  const loadCosts = useCallback(async () => {
    setLoading(true)
    try {
      const [breakdownRes, sourcesRes] = await Promise.all([
        api.get(`/spare-parts/${spareId}/cost-breakdown`),
        api.get(`/spare-parts/${spareId}/cost-sources`),
      ])
      setCostData(breakdownRes.data)
      setCostSources(sourcesRes.data)
    } catch { /* silent */ }
    finally { setLoading(false) }
  }, [spareId])

  useEffect(() => { loadCosts() }, [loadCosts])

  if (loading) return <div className="text-center py-8 text-gray-600 dark:text-gray-300"><RefreshCw className="animate-spin inline mr-2" size={16} /> {t('sparePartDetail.loadingCosts')}</div>
  if (!costData) return <div className="text-center py-8 text-gray-600 dark:text-gray-300">{t('sparePartDetail.noCostData')}</div>

  const summary = costData.summary || {}
  const entries = costData.entries || []
  const total = Number(summary.cost_total_live_eur || 0)

  const pieData = [
    { type: 'material', amount: Number(summary.cost_material_eur || 0) },
    { type: 'mecanizado', amount: Number(summary.cost_machining_eur || 0) },
    { type: 'subcontratacion', amount: Number(summary.cost_subcontract_eur || 0) },
    { type: 'afilado', amount: Number(summary.cost_sharpenings_eur || 0) },
    { type: 'recubrimiento', amount: Number(summary.cost_coatings_eur || 0) },
  ]

  return (
    <div className="space-y-6">
      {/* Live Cost Gauge */}
      <div className="bg-gray-900/50 border border-gray-800 rounded-xl p-5">
        <div className="flex items-center justify-between mb-3">
          <h3 className="text-sm font-semibold text-gray-300 flex items-center gap-2"><Euro size={16} className="text-cyan-400" /> {t('sparePartDetail.totalAccumulatedCost')}</h3>
          <span className="text-2xl font-bold text-cyan-300">{formatEur(total)} EUR</span>
        </div>
        <div className="w-full bg-gray-800 rounded-full h-4 overflow-hidden">
          <div
            className="h-4 rounded-full bg-gradient-to-r from-cyan-600 to-cyan-400 transition-all"
            style={{ width: `${Math.min(100, total > 0 ? 100 : 0)}%` }}
          />
        </div>
        <div className="grid grid-cols-5 gap-2 mt-3">
          {pieData.map(d => (
            <div key={d.type} className="text-center">
              <div className="text-xs text-gray-600 dark:text-gray-300">{t(COST_TYPE_LABEL_KEYS[d.type] || d.type)}</div>
              <div className="text-sm font-medium text-white">{formatEur(d.amount)}</div>
            </div>
          ))}
        </div>
      </div>

      {/* Pie Chart */}
      <div className="bg-gray-900/50 border border-gray-800 rounded-xl p-5">
        <h3 className="text-sm font-semibold text-gray-300 mb-3">{t('sparePartDetail.breakdownByType')}</h3>
        <CostPieChart data={pieData} />
      </div>

      {/* Timeline of cost entries */}
      <div className="bg-gray-900/50 border border-gray-800 rounded-xl p-5">
        <div className="flex items-center justify-between mb-4">
          <h3 className="text-sm font-semibold text-gray-300 flex items-center gap-2"><Clock size={16} /> {t('sparePartDetail.costHistory')} ({entries.length})</h3>
          <button onClick={() => setShowAddModal(true)} className="px-3 py-1.5 text-sm rounded-lg bg-cyan-600/20 text-cyan-300 hover:bg-cyan-600/30 flex items-center gap-1">
            <PlusCircle size={14} /> {t('sparePartDetail.addCost')}
          </button>
        </div>
        <div className="space-y-2">
          {entries.map((entry: R, idx: number) => {
            const source = costSources.find((s: R) => s.id === entry.id)
            return (
              <div key={entry.id || idx} className="flex items-start gap-3 p-3 bg-gray-800/30 rounded-lg hover:bg-gray-800/50 transition-colors">
                <div className={`w-3 h-3 rounded-full mt-1.5 flex-shrink-0 ${COST_TYPE_COLORS[entry.cost_type] || 'bg-gray-500'}`} />
                <div className="flex-1 min-w-0">
                  <div className="flex items-center gap-2 flex-wrap">
                    <span className="text-xs font-medium text-gray-500 dark:text-gray-400 uppercase">{t(COST_TYPE_LABEL_KEYS[entry.cost_type] || entry.cost_type)}</span>
                    <span className="text-sm font-medium text-cyan-300">{formatEur(entry.amount_eur)} EUR</span>
                  </div>
                  <p className="text-sm text-white mt-0.5">{entry.description}</p>
                  {source && (source.wo_number || source.subcontract_number) && (
                    <div className="flex gap-3 mt-1">
                      {source.wo_number && (
                        <span className="text-xs"><EntityLink type="work-order" id={source.wo_id} label={`OT: ${source.wo_number}`} className="text-blue-400 hover:text-blue-300" /></span>
                      )}
                      {source.subcontract_number && (
                        <span className="text-xs text-purple-400">{t('sparePartDetail.subcontract')}: {source.subcontract_number}</span>
                      )}
                    </div>
                  )}
                </div>
                <span className="text-xs text-gray-600 flex-shrink-0">
                  {entry.registered_at ? new Date(entry.registered_at).toLocaleDateString('es-ES') : ''}
                </span>
              </div>
            )
          })}
          {entries.length === 0 && (
            <div className="text-center py-6 text-gray-600 dark:text-gray-300">{t('sparePartDetail.noCostEntries')}</div>
          )}
        </div>
      </div>

      {showAddModal && (
        <AddCostModal spareId={spareId} onClose={() => setShowAddModal(false)} onAdded={loadCosts} />
      )}
    </div>
  )
}

export default function SparePartDetail() {
  const { id } = useParams<{ id: string }>()
  const navigate = useNavigate()
  const { t } = useTranslation()
  const [spare, setSpare] = useState<R | null>(null)
  const [movements, setMovements] = useState<R[]>([])
  const [traceability, setTraceability] = useState<R[]>([])
  const [interchangeable, setInterchangeable] = useState<R[]>([])
  const [fabContext, setFabContext] = useState<R | null>(null)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')
  const [activeTab, setActiveTab] = useState<'info' | 'costes' | 'movements' | 'sharpening' | 'traceability' | 'fabrication' | 'interchangeable' | 'dimensional'>('info')
  const [dimReports, setDimReports] = useState<R[]>([])
  const [dimLoading, setDimLoading] = useState(false)
  const [releasing, setReleasing] = useState(false)

  useEffect(() => {
    if (!id) return
    setLoading(true)
    Promise.all([
      api.get(`/spare-parts/detail/${id}`),
      api.get(`/spare-parts/${id}/movements`),
      api.get(`/spare-parts/traceability/${id}`),
      api.get(`/spare-parts/${id}/interchangeable`).catch(() => ({ data: [] })),
      api.get(`/spare-parts/${id}/fabrication-context`).catch(() => ({ data: null })),
    ])
      .then(([spareRes, mvRes, traceRes, interRes, fabRes]) => {
        setSpare(spareRes.data)
        setMovements(mvRes.data)
        setTraceability(traceRes.data)
        setInterchangeable(interRes.data || [])
        setFabContext(fabRes.data)
      })
      .catch(err => setError(getErrorMessage(err)))
      .finally(() => setLoading(false))
  }, [id])

  // Lazy-load dimensional reports on tab activation
  useEffect(() => {
    if (activeTab !== 'dimensional' || !id || dimReports.length > 0) return
    setDimLoading(true)
    visi.dimensionalReports(id)
      .then((data: R[]) => setDimReports(Array.isArray(data) ? data : []))
      .catch(() => setDimReports([]))
      .finally(() => setDimLoading(false))
  }, [activeTab, id]) // eslint-disable-line react-hooks/exhaustive-deps

  const handleQualityRelease = async () => {
    if (!id) return
    setReleasing(true)
    try {
      await api.post(`/spare-parts/${id}/quality-release`)
      const res = await api.get(`/spare-parts/detail/${id}`)
      setSpare(res.data)
    } catch (err) {
      setError(getErrorMessage(err))
    } finally {
      setReleasing(false)
    }
  }

  const handleMove = async (movementType: string, toStatus: string, reason: string) => {
    if (!id) return
    try {
      await api.post(`/spare-parts/${id}/move`, {
        movement_type: movementType,
        to_status: toStatus,
        reason: reason,
        die_id: spare?.die_id || null,
      })
      // Refresh
      const [spareRes, mvRes] = await Promise.all([
        api.get(`/spare-parts/detail/${id}`),
        api.get(`/spare-parts/${id}/movements`),
      ])
      setSpare(spareRes.data)
      setMovements(mvRes.data)
    } catch (err) {
      setError(getErrorMessage(err))
    }
  }

  if (loading) {
    return (
      <div className="flex items-center justify-center h-64 text-gray-600 dark:text-gray-300">
        <RefreshCw className="animate-spin mr-2" size={20} /> {t('common.loading')}
      </div>
    )
  }

  if (!spare) {
    return (
      <div className="p-6">
        <button onClick={() => navigate('/spare-parts')} className="text-blue-400 hover:underline flex items-center gap-1">
          <ArrowLeft size={16} /> {t('common.back')}
        </button>
        {error && <div className="mt-4 text-red-400">{error}</div>}
        <p className="mt-4 text-gray-600 dark:text-gray-300">{t('sparePartDetail.notFound')}</p>
      </div>
    )
  }

  const lifePct = spare.life_remaining_pct != null ? Number(spare.life_remaining_pct) : null
  const v64 = spare.v64_code || `${spare.position_code || '0000'}-${spare.revisión_code || '00'}-${spare.die_number_v64 || '0000'}-${spare.lot_number || '00'}`

  return (
    <div className="min-h-screen bg-gray-950 text-white p-6 space-y-6">
      {/* Header: V6.4 code prominently */}
      <div className="flex items-center gap-4">
        <button onClick={() => navigate('/spare-parts')} className="p-2 rounded-lg bg-gray-800 hover:bg-gray-700">
          <ArrowLeft size={18} />
        </button>
        <div className="flex-1">
          <h1 className="text-xl font-bold flex items-center gap-2">
            <Package className="text-blue-400" size={22} />
            <span className="font-mono text-2xl text-cyan-300">{v64}</span>
          </h1>
          <div className="flex items-center gap-3 mt-1 flex-wrap">
            <span className="text-sm text-gray-500 dark:text-gray-400">
              {spare.component_name} ({t(CATEGORY_LABEL_KEYS[spare.comp_cat] || spare.comp_cat)})
            </span>
            <span className="text-gray-600">|</span>
            <span className="text-sm text-gray-500 dark:text-gray-400 flex items-center gap-1">{t('sparePartDetail.die')}: <EntityLink type="die" id={spare.die_id} label={spare.die_name || spare.die_number} className="text-cyan-300 hover:text-cyan-100" /></span>
            {spare.wear_class && (
              <span className={`px-2 py-0.5 rounded text-[10px] font-bold border ${WEAR_CLASS_STYLES[spare.wear_class] || WEAR_CLASS_STYLES.C}`}>
                {spare.wear_class} - {t(WEAR_CLASS_LABEL_KEYS[spare.wear_class] || 'sparePartDetail.wearUnclassified')}
              </span>
            )}
          </div>
          {/* V6.4 mandatory listing: Material, Hardness, Coating, Units/die */}
          <div className="flex items-center gap-4 mt-2 flex-wrap text-xs">
            <span className="px-2 py-0.5 rounded bg-gray-800 text-gray-300">
              {t('sparePartDetail.material')}: <span className="text-white font-medium">{spare.material_spec || '-'}</span>
            </span>
            <span className="px-2 py-0.5 rounded bg-gray-800 text-gray-300">
              {t('sparePartDetail.hardness')}: <span className="text-white font-medium">{spare.hardness_hrc || spare.hardness_spec || '-'}</span>
            </span>
            <span className="px-2 py-0.5 rounded bg-gray-800 text-gray-300">
              {t('sparePartDetail.coating')}: <span className="text-white font-medium">{spare.coating || '-'}</span>
            </span>
            <span className="px-2 py-0.5 rounded bg-gray-800 text-gray-300">
              {t('sparePartDetail.unitsPerDie')}: <span className="text-white font-medium">{spare.units_per_die ?? 1}</span>
            </span>
            {spare.cost_total_live_eur != null && Number(spare.cost_total_live_eur) > 0 && (
              <span className="px-2 py-0.5 rounded bg-cyan-900/50 text-cyan-300 border border-cyan-500/30">
                {t('sparePartDetail.liveCost')}: <span className="font-bold">{formatEur(spare.cost_total_live_eur)} EUR</span>
              </span>
            )}
            {spare.stock_disponible != null && (
              <span className={`px-2 py-0.5 rounded border font-medium ${
                spare.stock_vs_min === 'CRITICO' ? 'bg-red-900/50 text-red-300 border-red-500/30' :
                spare.stock_vs_min === 'BAJO' ? 'bg-amber-900/50 text-amber-300 border-amber-500/30' :
                'bg-green-900/50 text-green-300 border-green-500/30'
              }`}>
                Stock: <span className="font-bold">{spare.stock_disponible}</span> disp. / {spare.stock_total ?? 0} total
              </span>
            )}
          </div>
        </div>
        <span className={`px-3 py-1.5 rounded-full text-sm font-medium border ${STATUS_COLORS[spare.status] || 'bg-gray-500/20 text-gray-300 border-gray-500/30'}`}>
          {t(STATUS_LABEL_KEYS[spare.status] || spare.status)}
        </span>
      </div>

      {error && <div className="bg-red-500/10 border border-red-500/30 rounded-lg p-3 text-red-300 text-sm">{error}</div>}

      {/* Life Gauge */}
      {lifePct != null && (
        <div className="bg-gray-900/50 border border-gray-800 rounded-xl p-4">
          <div className="flex items-center justify-between mb-2">
            <span className="text-sm text-gray-500 dark:text-gray-400 flex items-center gap-1"><Gauge size={14} /> {t('sparePartDetail.lifeRemaining')}</span>
            <span className={`text-lg font-bold ${lifePct < 20 ? 'text-red-400' : lifePct < 50 ? 'text-yellow-400' : 'text-green-400'}`}>
              {lifePct.toFixed(1)}%
            </span>
          </div>
          <div className="w-full bg-gray-800 rounded-full h-3">
            <div
              className={`h-3 rounded-full transition-all ${lifePct < 20 ? 'bg-red-500' : lifePct < 50 ? 'bg-yellow-500' : 'bg-green-500'}`}
              style={{ width: `${Math.max(0, Math.min(100, lifePct))}%` }}
            />
          </div>
          <div className="flex justify-between text-xs text-gray-600 dark:text-gray-300 mt-1">
            <span>{Number(spare.current_strokes || 0).toLocaleString()} {t('sparePartDetail.currentStrokes')}</span>
            <span>{Number(spare.max_strokes || 0).toLocaleString()} max</span>
          </div>
        </div>
      )}

      {/* Stock en Almacén */}
      {spare.stock_total != null && (
        <div className="bg-gray-900/50 border border-gray-800 rounded-xl p-4">
          <div className="flex items-center justify-between mb-3">
            <span className="text-sm text-gray-500 dark:text-gray-400 flex items-center gap-1"><Package size={14} /> {t('sparePartDetail.warehouseStock')}</span>
            <span className={`text-xs px-2 py-0.5 rounded font-medium ${
              spare.stock_vs_min === 'CRITICO' ? 'bg-red-500/20 text-red-300' :
              spare.stock_vs_min === 'BAJO' ? 'bg-amber-500/20 text-amber-300' :
              'bg-green-500/20 text-green-300'
            }`}>{spare.stock_vs_min === 'CRITICO' ? t('sparePartDetail.stockCritical') : spare.stock_vs_min === 'BAJO' ? t('sparePartDetail.stockLow') : t('sparePartDetail.stockOk')}</span>
          </div>
          <div className="grid grid-cols-4 gap-3">
            <div className="text-center p-2 bg-green-500/10 rounded-lg border border-green-500/20">
              <div className="text-lg font-bold text-green-300">{spare.stock_disponible ?? 0}</div>
              <div className="text-[10px] text-gray-600 dark:text-gray-300 uppercase">{t('sparePartDetail.available')}</div>
            </div>
            <div className="text-center p-2 bg-blue-500/10 rounded-lg border border-blue-500/20">
              <div className="text-lg font-bold text-blue-300">{spare.stock_montado ?? 0}</div>
              <div className="text-[10px] text-gray-600 dark:text-gray-300 uppercase">{t('sparePartDetail.mounted')}</div>
            </div>
            <div className="text-center p-2 bg-yellow-500/10 rounded-lg border border-yellow-500/20">
              <div className="text-lg font-bold text-yellow-300">{(spare.stock_en_afilado ?? 0) + (spare.stock_en_reparacion ?? 0) + (spare.stock_en_subcontratacion ?? 0)}</div>
              <div className="text-[10px] text-gray-600 dark:text-gray-300 uppercase">{t('sparePartDetail.sharpeningRepair')}</div>
            </div>
            <div className="text-center p-2 bg-gray-500/10 rounded-lg border border-gray-500/20">
              <div className="text-lg font-bold text-white">{spare.stock_total ?? 0}</div>
              <div className="text-[10px] text-gray-600 dark:text-gray-300 uppercase">{t('common.total')}</div>
            </div>
          </div>
          {spare.stock_minimum != null && spare.stock_minimum > 0 && (
            <div className="mt-2 text-xs text-gray-600 dark:text-gray-300 text-right">{t('sparePartDetail.minimumRequired')}: <span className="text-white font-medium">{spare.stock_minimum}</span> {t('sparePartDetail.units')}</div>
          )}
        </div>
      )}

      {/* Action Buttons */}
      {spare.status !== 'chatarra' && (
        <div className="flex flex-wrap gap-2">
          {/* M1: Quality Release button */}
          {spare.status === 'pendiente_calidad' && (
            <button onClick={handleQualityRelease} disabled={releasing} className="px-3 py-2 text-sm rounded-lg bg-green-500/20 text-green-300 hover:bg-green-500/30 flex items-center gap-1 disabled:opacity-50">
              {releasing ? <RefreshCw size={14} className="animate-spin" /> : <CheckCircle size={14} />}
              {t('sparePartDetail.releaseQuality')}
            </button>
          )}
          {spare.status === 'disponible' && (
            <>
              <button onClick={() => handleMove('salida_montaje', 'chatarra', 'Consumo por montaje en troquel')} className="px-3 py-2 text-sm rounded-lg bg-blue-500/20 text-blue-300 hover:bg-blue-500/30 flex items-center gap-1">
                <Wrench size={14} /> {t('sparePartDetail.consumeAssembly')}
              </button>
              <button onClick={() => handleMove('salida_afilado', 'en_afilado', 'Envio a afilado preventivo')} className="px-3 py-2 text-sm rounded-lg bg-yellow-500/20 text-yellow-300 hover:bg-yellow-500/30 flex items-center gap-1">
                <Settings size={14} /> {t('sparePartDetail.sendToSharpening')}
              </button>
            </>
          )}
          {spare.status === 'en_afilado' && (
            <button onClick={() => handleMove('entrada_afilado', 'pendiente_calidad', 'Retorno de afilado — pendiente calidad')} className="px-3 py-2 text-sm rounded-lg bg-green-500/20 text-green-300 hover:bg-green-500/30 flex items-center gap-1">
              <RefreshCw size={14} /> {t('sparePartDetail.sharpeningReturn')}
            </button>
          )}
          <button onClick={() => handleMove('salida_chatarra', 'chatarra', 'Fin de vida util')} className="px-3 py-2 text-sm rounded-lg bg-red-500/20 text-red-300 hover:bg-red-500/30 flex items-center gap-1">
            <AlertTriangle size={14} /> {t('sparePartDetail.decommission')}
          </button>
        </div>
      )}

      {/* Tabs */}
      <div className="flex gap-1 border-b border-gray-800 overflow-x-auto">
        {(['info', 'costes', 'movements', 'sharpening', 'fabrication', 'interchangeable', 'dimensional', 'traceability'] as const).map(tab => (
          <button key={tab} onClick={() => setActiveTab(tab)} className={`px-4 py-2 text-sm font-medium border-b-2 transition-colors whitespace-nowrap ${activeTab === tab ? 'border-blue-400 text-blue-400' : 'border-transparent text-gray-600 dark:text-gray-300 hover:text-gray-300'}`}>
            {tab === 'info' && t('sparePartDetail.tabInfo')}
            {tab === 'costes' && (
              <span className="flex items-center gap-1">
                <Euro size={14} /> {t('sparePartDetail.tabCosts')}
                {spare.cost_total_live_eur != null && Number(spare.cost_total_live_eur) > 0 && (
                  <span className="ml-1 text-xs text-cyan-400">({formatEur(spare.cost_total_live_eur)})</span>
                )}
              </span>
            )}
            {tab === 'movements' && t('sparePartDetail.tabMovements')}
            {tab === 'sharpening' && t('sparePartDetail.tabSharpening')}
            {tab === 'fabrication' && <span className="flex items-center gap-1"><Factory size={14} /> {t('sparePartDetail.tabFabrication')}</span>}
            {tab === 'interchangeable' && <span className="flex items-center gap-1"><Link2 size={14} /> {t('sparePartDetail.tabInterchangeable')} ({interchangeable.length})</span>}
            {tab === 'dimensional' && <span className="flex items-center gap-1"><Ruler size={14} /> {t('sparePartDetail.tabDimensional')}</span>}
            {tab === 'traceability' && t('sparePartDetail.tabTraceability')}
          </button>
        ))}
      </div>

      {/* Tab: Info */}
      {activeTab === 'info' && (
        <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
          <div className="bg-gray-900/50 border border-gray-800 rounded-xl p-5">
            <h3 className="text-sm font-semibold text-gray-300 mb-3 flex items-center gap-2"><Package size={16} /> {t('sparePartDetail.specifications')}</h3>
            <InfoRow label={t('common.type')} value={spare.part_type === 'fabricado' ? t('sparePartDetail.manufactured') : t('sparePartDetail.purchased')} />
            <InfoRow label={t('sparePartDetail.material')} value={spare.material_spec} />
            <InfoRow label={t('sparePartDetail.hardnessHrc')} value={spare.hardness_hrc || spare.hardness_spec} />
            <InfoRow label={t('sparePartDetail.coating')} value={spare.coating} />
            <InfoRow label={t('sparePartDetail.unitsPerDie')} value={spare.units_per_die} />
            <InfoRow label={t('sparePartDetail.weightKg')} value={spare.weight_kg} />
            <InfoRow label={t('sparePartDetail.category')} value={t(CATEGORY_LABEL_KEYS[spare.comp_cat] || spare.comp_cat)} />
            <InfoRow label={t('sparePartDetail.positionInDie')} value={spare.position_in_die} />
          </div>
          <div className="bg-gray-900/50 border border-gray-800 rounded-xl p-5">
            <h3 className="text-sm font-semibold text-gray-300 mb-3 flex items-center gap-2"><Gauge size={16} /> {t('sparePartDetail.lifeAndSharpening')}</h3>
            <InfoRow label={t('sparePartDetail.currentStrokesLabel')} value={spare.current_strokes != null ? Number(spare.current_strokes).toLocaleString() : null} />
            <InfoRow label={t('sparePartDetail.maxStrokes')} value={spare.max_strokes != null ? Number(spare.max_strokes).toLocaleString() : null} />
            <InfoRow label={t('sparePartDetail.strokesSinceSharpening')} value={spare.strokes_since_sharpening != null ? Number(spare.strokes_since_sharpening).toLocaleString() : null} />
            <InfoRow label={t('sparePartDetail.maxBeforeSharpening')} value={spare.max_strokes_before_sharpening != null ? Number(spare.max_strokes_before_sharpening).toLocaleString() : null} />
            <InfoRow label={t('sparePartDetail.sharpeningsDone')} value={spare.sharpening_count} />
            <InfoRow label={t('sparePartDetail.maxSharpenings')} value={spare.max_sharpenings} />
          </div>
          <div className="bg-gray-900/50 border border-gray-800 rounded-xl p-5">
            <h3 className="text-sm font-semibold text-gray-300 mb-3 flex items-center gap-2"><MapPin size={16} /> {t('sparePartDetail.location')}</h3>
            <InfoRow label={t('common.status')} value={t(STATUS_LABEL_KEYS[spare.status] || spare.status)} />
            <InfoRow label={t('sparePartDetail.location')} value={spare.location_code} />
            <InfoRow label={t('sparePartDetail.zone')} value={spare.location_zone} />
            <div className="flex justify-between py-2 border-b border-gray-800/50">
              <span className="text-sm text-gray-500 dark:text-gray-400">{t('sparePartDetail.mountedDie')}</span>
              <EntityLink type="die" id={spare.mounted_die_id} label={spare.mounted_die_number} fallback="-" />
            </div>
          </div>
          <div className="bg-gray-900/50 border border-gray-800 rounded-xl p-5">
            <h3 className="text-sm font-semibold text-gray-300 mb-3 flex items-center gap-2"><Clock size={16} /> {t('sparePartDetail.v64Coding')}</h3>
            <InfoRow label={t('sparePartDetail.v64Code')} value={v64} />
            <InfoRow label={t('sparePartDetail.positionBom')} value={spare.position_code} />
            <InfoRow label={t('sparePartDetail.revision')} value={spare.revisión_code === '00' ? '00 (Original)' : spare.revisión_code} />
            <InfoRow label={t('sparePartDetail.dieNumber')} value={spare.die_number_v64} />
            <InfoRow label={t('sparePartDetail.lotFabrication')} value={spare.lot_number === '00' ? t('sparePartDetail.lotFirst') : spare.lot_number} />
            <InfoRow label={t('sparePartDetail.legacyCode')} value={spare.spare_code} />
            <InfoRow label={t('sparePartDetail.fabricatedDate')} value={spare.fabricated_at ? new Date(spare.fabricated_at).toLocaleDateString('es-ES') : null} />
            <InfoRow label={t('sparePartDetail.lastSharpened')} value={spare.last_sharpened_at ? new Date(spare.last_sharpened_at).toLocaleDateString('es-ES') : null} />
          </div>

          {/* A4: Grinding/Wear section */}
          <div className="bg-gray-900/50 border border-gray-800 rounded-xl p-5">
            <h3 className="text-sm font-semibold text-gray-300 mb-3 flex items-center gap-2"><Ruler size={16} /> {t('sparePartDetail.wearAndSharpening')}</h3>
            <InfoRow label={t('sparePartDetail.originalLength')} value={spare.original_length_mm} />
            <InfoRow label={t('sparePartDetail.currentLength')} value={spare.current_length_mm} />
            <InfoRow label={t('sparePartDetail.grindingOffset')} value={spare.grinding_offset_mm} />
            <InfoRow label={t('sparePartDetail.maxCalendarDays')} value={spare.max_calendar_days} />
            <InfoRow label={t('sparePartDetail.maxSharpeningsBeforeScrap')} value={spare.max_sharpenings_before_scrap} />
            <InfoRow label={t('sparePartDetail.installDate')} value={spare.installed_date ? new Date(spare.installed_date).toLocaleDateString('es-ES') : null} />
            <InfoRow label={t('sparePartDetail.manufacturer')} value={spare.manufacturer_type === 'external' ? t('sparePartDetail.external') : t('sparePartDetail.internal')} />
          </div>

          {/* A5: Dimensional report section */}
          <div className="bg-gray-900/50 border border-gray-800 rounded-xl p-5">
            <h3 className="text-sm font-semibold text-gray-300 mb-3 flex items-center gap-2"><Shield size={16} /> {t('sparePartDetail.dimensionalQuality')}</h3>
            <InfoRow label={t('sparePartDetail.dimensionalStatus')} value={spare.dimensional_status || t('sparePartDetail.noReport')} />
            <InfoRow label={t('sparePartDetail.dimensionalReport')} value={spare.last_dimensional_report_id ? t('sparePartDetail.linked') : t('sparePartDetail.unlinked')} />
            {/* A6: Cost extras */}
            <InfoRow label={t('sparePartDetail.downtimeCost')} value={spare.cost_downtime_eur > 0 ? formatEur(spare.cost_downtime_eur) : null} />
            <InfoRow label={t('sparePartDetail.amortization')} value={spare.amortization_pct > 0 ? `${spare.amortization_pct}%` : null} />
            <InfoRow label={t('sparePartDetail.replacementValue')} value={spare.replacement_value_current_eur ? formatEur(spare.replacement_value_current_eur) : null} />
          </div>
        </div>
      )}

      {/* Tab: Costes */}
      {activeTab === 'costes' && id && <CostesTab spareId={id} />}

      {/* Tab: Movements */}
      {activeTab === 'movements' && (
        <div className="bg-gray-900/50 border border-gray-800 rounded-xl overflow-hidden">
          <div className="space-y-0">
            {movements.map((mv: R, idx: number) => (
              <div key={mv.id || idx} className="flex items-start gap-4 p-4 border-b border-gray-800/50 hover:bg-gray-800/20">
                <div className="w-2 h-2 rounded-full bg-blue-400 mt-2 flex-shrink-0" />
                <div className="flex-1 min-w-0">
                  <div className="flex items-center gap-2 flex-wrap">
                    <span className="text-sm font-medium text-white">{mv.movement_type}</span>
                    <ArrowRightLeft size={12} className="text-gray-600 dark:text-gray-300" />
                    <span className="text-sm text-gray-300">{t(STATUS_LABEL_KEYS[mv.to_status] || mv.to_status)}</span>
                  </div>
                  {mv.reason && <p className="text-xs text-gray-500 dark:text-gray-400 mt-1">{mv.reason}</p>}
                  {mv.from_location && <span className="text-xs text-gray-600 dark:text-gray-300">{t('sparePartDetail.from')}: {mv.from_location}</span>}
                  {mv.to_location && <span className="text-xs text-gray-600 dark:text-gray-300 ml-2">{t('sparePartDetail.to')}: {mv.to_location}</span>}
                </div>
                <span className="text-xs text-gray-600 dark:text-gray-300">{mv.moved_at ? new Date(mv.moved_at).toLocaleString('es-ES') : ''}</span>
              </div>
            ))}
            {movements.length === 0 && (
              <div className="text-center py-8 text-gray-600 dark:text-gray-300">{t('sparePartDetail.noMovements')}</div>
            )}
          </div>
        </div>
      )}

      {/* Tab: Sharpening */}
      {activeTab === 'sharpening' && (
        <div className="bg-gray-900/50 border border-gray-800 rounded-xl p-5">
          <h3 className="text-sm font-semibold text-gray-300 mb-4 flex items-center gap-2"><Settings size={16} /> {t('sparePartDetail.sharpeningHistory')}</h3>
          {movements.filter((m: R) => m.movement_type === 'entrada_afilado' || m.to_status === 'en_afilado').length > 0 ? (
            <div className="space-y-3">
              {movements
                .filter((m: R) => m.movement_type === 'entrada_afilado' || m.to_status === 'en_afilado')
                .map((mv: R, idx: number) => (
                  <div key={idx} className="flex items-center gap-4 p-3 bg-gray-800/30 rounded-lg">
                    <Settings size={16} className="text-yellow-400" />
                    <div className="flex-1">
                      <p className="text-sm text-white">{mv.movement_type === 'entrada_afilado' ? t('sparePartDetail.sharpeningReturnLabel') : t('sparePartDetail.sentToSharpening')}</p>
                      {mv.reason && <p className="text-xs text-gray-500 dark:text-gray-400">{mv.reason}</p>}
                    </div>
                    <span className="text-xs text-gray-600 dark:text-gray-300">{mv.moved_at ? new Date(mv.moved_at).toLocaleDateString('es-ES') : ''}</span>
                  </div>
                ))}
            </div>
          ) : (
            <p className="text-gray-600 dark:text-gray-300 text-sm">{t('sparePartDetail.noSharpeningRecords')}</p>
          )}
          <div className="mt-4 p-3 bg-gray-800/30 rounded-lg">
            <p className="text-xs text-gray-500 dark:text-gray-400">{t('sparePartDetail.accumulatedSharpenings')}: <span className="text-white font-medium">{spare.sharpening_count ?? 0} / {spare.max_sharpenings ?? '?'}</span></p>
          </div>
        </div>
      )}

      {/* Tab: Fabrication Context (A9) */}
      {activeTab === 'fabrication' && (
        <div className="space-y-6">
          {fabContext ? (
            <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
              <div className="bg-gray-900/50 border border-gray-800 rounded-xl p-5">
                <h3 className="text-sm font-semibold text-gray-300 mb-3 flex items-center gap-2"><Factory size={16} /> {t('sparePartDetail.fabricationContext')}</h3>
                <InfoRow label={t('sparePartDetail.material')} value={fabContext.material_spec} />
                <InfoRow label={t('sparePartDetail.hardness')} value={fabContext.hardness_hrc || fabContext.hardness_spec} />
                <InfoRow label={t('sparePartDetail.coating')} value={fabContext.coating} />
                <InfoRow label={t('sparePartDetail.heatTreatment')} value={fabContext.tt_spec} />
                <div className="flex justify-between py-2 border-b border-gray-800/50">
                  <span className="text-sm text-gray-500 dark:text-gray-400">{t('sparePartDetail.dieLabel')}</span>
                  <EntityLink type="die" id={fabContext.die_id || spare.die_id} label={fabContext.die_number} fallback="-" />
                </div>
                <InfoRow label={t('sparePartDetail.positionBom')} value={fabContext.position_code} />
              </div>
              <div className="bg-gray-900/50 border border-gray-800 rounded-xl p-5">
                <h3 className="text-sm font-semibold text-gray-300 mb-3 flex items-center gap-2"><Link2 size={16} /> {t('sparePartDetail.linkedResources')}</h3>
                <div className="flex justify-between py-2 border-b border-gray-800/50">
                  <span className="text-sm text-gray-500 dark:text-gray-400">{t('sparePartDetail.cncProgram')}</span>
                  <EntityLink type="cnc-program" id={fabContext.cnc_program_id} label={fabContext.cnc_program_name} fallback={t('sparePartDetail.unlinked')} />
                </div>
                <div className="flex justify-between py-2 border-b border-gray-800/50">
                  <span className="text-sm text-gray-500 dark:text-gray-400">{t('sparePartDetail.drawing2d')}</span>
                  <EntityLink type="document" id={fabContext.drawing_id} label={fabContext.drawing_number} fallback={t('sparePartDetail.unlinked')} />
                </div>
                <InfoRow label={t('sparePartDetail.machiningTemplate')} value={fabContext.template_name || t('sparePartDetail.unlinked')} />
                <InfoRow label={t('sparePartDetail.prevDimensionalReport')} value={fabContext.prev_dimensional_status || t('sparePartDetail.noPrevReport')} />
              </div>
            </div>
          ) : (
            <div className="text-center py-12 text-gray-600 dark:text-gray-300">
              {t('sparePartDetail.noFabricationContext')}
            </div>
          )}
        </div>
      )}

      {/* Tab: Interchangeable (M3) */}
      {activeTab === 'interchangeable' && (
        <div className="bg-gray-900/50 border border-gray-800 rounded-xl p-5">
          <h3 className="text-sm font-semibold text-gray-300 mb-4 flex items-center gap-2"><Link2 size={16} /> {t('sparePartDetail.interchangeableComponents')}</h3>
          {interchangeable.length > 0 ? (
            <div className="space-y-3">
              {interchangeable.map((item: R, idx: number) => (
                <div key={item.interchangeable_id || idx} className="flex items-center gap-4 p-3 bg-gray-800/30 rounded-lg hover:bg-gray-800/50 transition-colors">
                  <div className={`w-2 h-2 rounded-full flex-shrink-0 ${
                    item.compatibility_type === 'identical' ? 'bg-green-400' :
                    item.compatibility_type === 'compatible' ? 'bg-yellow-400' : 'bg-orange-400'
                  }`} />
                  <div className="flex-1 min-w-0">
                    <div className="flex items-center gap-2 flex-wrap">
                      <span className="text-sm font-medium text-white inline-flex items-center gap-1 flex-wrap">
                        {item.component_a_position} (<EntityLink type="die" id={item.component_a_die_id} label={item.component_a_die} showIcon={false} />)
                        {' \u2194 '}
                        {item.component_b_position} (<EntityLink type="die" id={item.component_b_die_id} label={item.component_b_die} showIcon={false} />)
                      </span>
                      <span className={`px-2 py-0.5 rounded-full text-xs font-medium ${
                        item.compatibility_type === 'identical' ? 'bg-green-500/20 text-green-300' :
                        item.compatibility_type === 'compatible' ? 'bg-yellow-500/20 text-yellow-300' :
                        'bg-orange-500/20 text-orange-300'
                      }`}>
                        {item.compatibility_type === 'identical' ? t('sparePartDetail.identical') :
                         item.compatibility_type === 'compatible' ? t('sparePartDetail.compatible') : t('sparePartDetail.withModification')}
                      </span>
                    </div>
                    {item.notes && <p className="text-xs text-gray-500 dark:text-gray-400 mt-1">{item.notes}</p>}
                    <div className="flex gap-4 mt-1">
                      <span className="text-xs text-gray-600 dark:text-gray-300">Stock A: <span className={item.component_a_available_stock > 0 ? 'text-green-400' : 'text-red-400'}>{item.component_a_available_stock}</span></span>
                      <span className="text-xs text-gray-600 dark:text-gray-300">Stock B: <span className={item.component_b_available_stock > 0 ? 'text-green-400' : 'text-red-400'}>{item.component_b_available_stock}</span></span>
                    </div>
                  </div>
                </div>
              ))}
            </div>
          ) : (
            <p className="text-center py-8 text-gray-600 dark:text-gray-300">{t('sparePartDetail.noInterchangeable')}</p>
          )}
        </div>
      )}

      {/* Tab: Dimensional Reports */}
      {activeTab === 'dimensional' && (
        <div className="bg-gray-900/50 border border-gray-800 rounded-xl overflow-hidden">
          <div className="p-4 border-b border-gray-800 flex items-center justify-between">
            <h3 className="text-sm font-semibold text-gray-300 flex items-center gap-2"><Ruler size={16} /> {t('sparePartDetail.dimensionalReportsCmm')}</h3>
            {id && (
              <a
                href={`/api/reports/generate/informe_dimensional/${id}`}
                target="_blank"
                rel="noopener noreferrer"
                className="inline-flex items-center gap-1.5 px-3 py-1.5 text-xs font-medium bg-blue-600 hover:bg-blue-700 text-white rounded-lg transition-colors"
              >
                <FileText size={14} />
                {t('sparePartDetail.generateDimensionalV64', 'Generar Informe V6.4')}
              </a>
            )}
          </div>
          {dimLoading ? (
            <div className="p-8 text-center text-gray-600 dark:text-gray-300">{t('sparePartDetail.loadingReports')}</div>
          ) : dimReports.length === 0 ? (
            <div className="p-8 text-center text-gray-600 dark:text-gray-300">{t('sparePartDetail.noDimensionalReports')}</div>
          ) : (
            <div className="overflow-x-auto">
              <table className="w-full text-sm">
                <thead>
                  <tr className="text-left text-gray-600 dark:text-gray-300 border-b border-gray-800">
                    <th className="px-4 py-2">{t('sparePartDetail.report')}</th>
                    <th className="px-4 py-2">{t('sparePartDetail.measurementDate')}</th>
                    <th className="px-4 py-2">{t('sparePartDetail.cmmOperator')}</th>
                    <th className="px-4 py-2">{t('sparePartDetail.result')}</th>
                    <th className="px-4 py-2">{t('common.status')}</th>
                    <th className="px-4 py-2">{t('sparePartDetail.createdBy')}</th>
                    <th className="px-4 py-2">{t('common.notes')}</th>
                  </tr>
                </thead>
                <tbody>
                  {dimReports.map((dr: R) => (
                    <tr key={dr.id} className="border-b border-gray-800/50 hover:bg-gray-800/30">
                      <td className="px-4 py-2 font-mono text-xs text-blue-400">{dr.report_number}</td>
                      <td className="px-4 py-2 text-gray-300">{dr.measurement_date ? new Date(dr.measurement_date).toLocaleDateString('es-ES') : dr.created_at ? new Date(dr.created_at).toLocaleDateString('es-ES') : '-'}</td>
                      <td className="px-4 py-2 text-gray-300">{dr.cmm_operator || '-'}</td>
                      <td className="px-4 py-2">
                        <span className={`inline-flex items-center px-2 py-0.5 rounded-full text-xs font-bold ${
                          dr.overall_result === 'ok' || dr.overall_result === 'pass' ? 'bg-green-500/20 text-green-300' :
                          dr.overall_result === 'nok' || dr.overall_result === 'fail' ? 'bg-red-500/20 text-red-300' :
                          dr.overall_result === 'conditional' ? 'bg-amber-500/20 text-amber-300' :
                          'bg-gray-500/20 text-gray-500 dark:text-gray-400'
                        }`}>
                          {dr.overall_result === 'ok' || dr.overall_result === 'pass' ? 'OK' :
                           dr.overall_result === 'nok' || dr.overall_result === 'fail' ? 'NOK' :
                           dr.overall_result === 'conditional' ? t('sparePartDetail.conditional') :
                           dr.overall_result || t('common.pending')}
                        </span>
                      </td>
                      <td className="px-4 py-2 text-gray-500 dark:text-gray-400 text-xs">{dr.status || '-'}</td>
                      <td className="px-4 py-2 text-gray-500 dark:text-gray-400">{dr.created_by_name || '-'}</td>
                      <td className="px-4 py-2 text-gray-600 dark:text-gray-300 text-xs max-w-[200px] truncate">{dr.notes || '-'}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </div>
      )}

      {/* Tab: Traceability */}
      {activeTab === 'traceability' && (
        <div className="bg-gray-900/50 border border-gray-800 rounded-xl overflow-hidden">
          <div className="p-4 border-b border-gray-800">
            <h3 className="text-sm font-semibold text-gray-300 flex items-center gap-2"><FileSearch size={16} /> {t('sparePartDetail.fullTraceability')}</h3>
          </div>
          <div className="relative pl-8">
            {traceability.map((tr: R, idx: number) => (
              <div key={tr.movement_id || idx} className="relative pb-4 pl-4 border-l-2 border-gray-700 last:border-l-0">
                <div className="absolute -left-[9px] top-1 w-4 h-4 rounded-full bg-gray-800 border-2 border-blue-400" />
                <div className="p-3 bg-gray-800/20 rounded-lg ml-2">
                  <div className="flex items-center gap-2 text-sm">
                    <span className="font-medium text-white">{tr.movement_type}</span>
                    <span className="text-gray-600 dark:text-gray-300">|</span>
                    <span className="text-gray-500 dark:text-gray-400">{tr.from_status || '(nuevo)'}</span>
                    <ArrowRightLeft size={12} className="text-gray-600 dark:text-gray-300" />
                    <span className="text-gray-300">{tr.to_status}</span>
                  </div>
                  <div className="flex gap-4 text-xs text-gray-600 dark:text-gray-300 mt-1">
                    {tr.from_location && <span>{t('sparePartDetail.from')}: {tr.from_location}</span>}
                    {tr.to_location && <span>{t('sparePartDetail.to')}: {tr.to_location}</span>}
                    {tr.die_number && <span className="inline-flex items-center gap-1">{t('sparePartDetail.die')}: <EntityLink type="die" id={tr.die_id} label={tr.die_number} showIcon={false} /></span>}
                  </div>
                  {tr.reason && <p className="text-xs text-gray-500 dark:text-gray-400 mt-1">{tr.reason}</p>}
                  <span className="text-xs text-gray-600 mt-1 block">
                    {tr.moved_at ? new Date(tr.moved_at).toLocaleString('es-ES') : ''}
                  </span>
                </div>
              </div>
            ))}
            {traceability.length === 0 && (
              <div className="text-center py-8 text-gray-600 dark:text-gray-300">{t('sparePartDetail.noTraceability')}</div>
            )}
          </div>
        </div>
      )}
    </div>
  )
}
