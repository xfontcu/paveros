/**
 * IncomingQuality — Migration 126
 * Incoming Quality Control: Inspection list, create, detail with parameters.
 */
import { useState, useEffect, useCallback } from 'react'
import { useTranslation } from 'react-i18next'
import {
  ShieldCheck, Search, RefreshCw, Plus, X, CheckCircle,
  XCircle, AlertTriangle, Package, ClipboardList,
} from 'lucide-react'
import api, { getErrorMessage } from '../services/api'
import { MasterDataSelect } from '../components/ui/MasterDataSelect'
import { VoiceInputField } from '../components/ui/VoiceInputField'
import { QRScanField } from '../components/ui/QRScanField'

 
type R = Record<string, any>

const RESULT_COLORS: Record<string, string> = {
  aceptado: 'bg-green-500/20 text-green-300 border-green-500/30',
  rechazado: 'bg-red-500/20 text-red-300 border-red-500/30',
  condiciónal: 'bg-yellow-500/20 text-yellow-300 border-yellow-500/30',
}

const RESULT_LABELS: Record<string, string> = {
  aceptado: 'Aceptado',
  rechazado: 'Rechazado',
  condiciónal: 'Condicional',
}

const TYPE_LABELS: Record<string, string> = {
  visual: 'Visual',
  dimensional: 'Dimensional',
  certificado: 'Certificado',
  ensayo: 'Ensayo',
}

function StatCard({ icon: Icon, label, value, suffix, color }: {
  icon: typeof ShieldCheck; label: string; value: string | number; suffix?: string; color: string
}) {
  const colors: Record<string, string> = {
    blue: 'from-blue-500/20 to-blue-600/5 border-blue-500/30',
    green: 'from-green-500/20 to-green-600/5 border-green-500/30',
    yellow: 'from-yellow-500/20 to-yellow-600/5 border-yellow-500/30',
    red: 'from-red-500/20 to-red-600/5 border-red-500/30',
    purple: 'from-purple-500/20 to-purple-600/5 border-purple-500/30',
  }
  const iconColors: Record<string, string> = {
    blue: 'text-blue-400', green: 'text-green-400', yellow: 'text-yellow-400',
    red: 'text-red-400', purple: 'text-purple-400',
  }
  return (
    <div className={`rounded-xl border bg-gradient-to-br p-4 ${colors[color] || colors.blue}`}>
      <div className="flex items-center gap-3">
        <Icon size={20} className={iconColors[color] || 'text-gray-500 dark:text-gray-400'} />
        <span className="text-sm text-gray-500 dark:text-gray-400">{label}</span>
      </div>
      <p className="text-2xl font-bold text-white mt-2">
        {value}{suffix && <span className="text-sm text-gray-500 dark:text-gray-400 ml-1">{suffix}</span>}
      </p>
    </div>
  )
}

export default function IncomingQuality() {
  const { t } = useTranslation('incomingQuality')
  const [items, setItems] = useState<R[]>([])
  const [kpis, setKpis] = useState<R>({})
  const [loading, setLoading] = useState(false)
  const [error, setError] = useState('')
  const [search, setSearch] = useState('')
  const [filterResult, setFilterResult] = useState('')
  const [filterType, setFilterType] = useState('')
  const [showCreate, setShowCreate] = useState(false)
  const [detail, setDetail] = useState<R | null>(null)
  const [detailParams, setDetailParams] = useState<R[]>([])

  const [form, setForm] = useState({
    material_type: '', lot_number: '', quantity_received: 0, quantity_inspected: 0,
    quantity_accepted: 0, quantity_rejected: 0, inspection_type: 'visual' as string,
    result: '' as string, certificate_ok: false, notes: '',
  })

  const load = useCallback(async () => {
    setLoading(true)
    setError('')
    try {
      const params = new URLSearchParams()
      if (search) params.set('search', search)
      if (filterResult) params.set('result', filterResult)
      if (filterType) params.set('inspection_type', filterType)
      const [dashRes, listRes] = await Promise.all([
        api.get('/quality/incoming/dashboard'),
        api.get(`/quality/incoming/?${params.toString()}`),
      ])
      setKpis(dashRes.data.kpis || {})
      setItems(listRes.data.items || [])
    } catch (e) { setError(getErrorMessage(e)) }
    finally { setLoading(false) }
  }, [search, filterResult, filterType])

  useEffect(() => { load() }, [load])

  const openDetail = async (item: R) => {
    try {
      const res = await api.get(`/quality/incoming/${item.id}`)
      setDetail(res.data.inspection)
      setDetailParams(res.data.parameters || [])
    } catch (e) { setError(getErrorMessage(e)) }
  }

  const createInspection = async () => {
    try {
      await api.post('/quality/incoming/', {
        ...form,
        result: form.result || null,
        quantity_received: form.quantity_received || null,
        quantity_inspected: form.quantity_inspected || null,
        quantity_accepted: form.quantity_accepted || null,
        quantity_rejected: form.quantity_rejected || null,
      })
      setShowCreate(false)
      setForm({ material_type: '', lot_number: '', quantity_received: 0, quantity_inspected: 0, quantity_accepted: 0, quantity_rejected: 0, inspection_type: 'visual', result: '', certificate_ok: false, notes: '' })
      load()
    } catch (e) { setError(getErrorMessage(e)) }
  }

  return (
    <div className="min-h-screen bg-[#0a0a0f] text-white p-6 space-y-6">
      {/* Header */}
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-2xl font-bold flex items-center gap-3">
            <ShieldCheck className="text-green-400" size={28} />
            {t('incomingQuality.title', 'Control Calidad Entrada')}
          </h1>
          <p className="text-gray-600 dark:text-gray-300 text-sm mt-1">{t('incomingQuality.subtitle')}</p>
        </div>
        <div className="flex gap-2">
          <button onClick={load} className="p-2 rounded-lg bg-gray-800 hover:bg-gray-700 transition-colors" aria-label={t('incomingQuality.refreshLabel')}>
            <RefreshCw size={16} className={loading ? 'animate-spin' : ''} />
          </button>
          <button
            onClick={() => setShowCreate(true)}
            className="flex items-center gap-2 px-4 py-2 bg-green-600 hover:bg-green-500 rounded-lg text-sm font-medium transition-colors"
          >
            <Plus size={16} /> {t('incomingQuality.newInspection')}
          </button>
        </div>
      </div>

      {error && <div className="bg-red-500/20 border border-red-500/30 text-red-300 rounded-lg p-3 text-sm">{error}</div>}

      {/* KPIs */}
      <div className="grid grid-cols-2 md:grid-cols-5 gap-4">
        <StatCard icon={ClipboardList} label={t('incomingQuality.total')} value={kpis.total ?? 0} color="blue" />
        <StatCard icon={CheckCircle} label={t('incomingQuality.accepted')} value={kpis.accepted ?? 0} color="green" />
        <StatCard icon={XCircle} label={t('incomingQuality.rejected')} value={kpis.rejected ?? 0} color="red" />
        <StatCard icon={AlertTriangle} label={t('incomingQuality.conditional')} value={kpis.conditional ?? 0} color="yellow" />
        <StatCard icon={Package} label={t('incomingQuality.acceptanceRate')} value={kpis.acceptance_rate_pct ? Number(kpis.acceptance_rate_pct).toFixed(1) : '—'} suffix="%" color="purple" />
      </div>

      {/* Detail panel */}
      {detail ? (
        <div className="space-y-4">
          <button onClick={() => setDetail(null)} className="text-sm text-blue-400 hover:text-blue-300">
            &larr; {t('incomingQuality.backToList')}
          </button>
          <div className="bg-gray-900/50 rounded-xl border border-gray-800 p-6">
            <div className="flex justify-between items-start mb-4">
              <div>
                <span className="text-gray-600 dark:text-gray-300 text-xs">{detail.inspection_code}</span>
                <h2 className="text-xl font-bold">{detail.material_type || 'Material'} — Lote {detail.lot_number || '—'}</h2>
              </div>
              {detail.result && (
                <span className={`px-3 py-1 rounded-full text-xs border ${RESULT_COLORS[detail.result] || ''}`}>
                  {RESULT_LABELS[detail.result] || detail.result}
                </span>
              )}
            </div>
            <div className="grid grid-cols-2 md:grid-cols-4 gap-4 text-sm mb-4">
              <div><span className="text-gray-600 dark:text-gray-300">{t('incomingQuality.supplier')}:</span> {detail.supplier_name || '—'}</div>
              <div><span className="text-gray-600 dark:text-gray-300">{t('incomingQuality.inspectionType')}:</span> {TYPE_LABELS[detail.inspection_type] || detail.inspection_type}</div>
              <div><span className="text-gray-600 dark:text-gray-300">{t('incomingQuality.received')}:</span> {detail.quantity_received ?? '—'}</div>
              <div><span className="text-gray-600 dark:text-gray-300">{t('incomingQuality.inspected')}:</span> {detail.quantity_inspected ?? '—'}</div>
              <div><span className="text-gray-600 dark:text-gray-300">{t('incomingQuality.accepted')}:</span> {detail.quantity_accepted ?? '—'}</div>
              <div><span className="text-gray-600 dark:text-gray-300">{t('incomingQuality.rejected')}:</span> {detail.quantity_rejected ?? '—'}</div>
              <div><span className="text-gray-600 dark:text-gray-300">{t('incomingQuality.inspector')}:</span> {detail.inspector_name || '—'}</div>
              <div><span className="text-gray-600 dark:text-gray-300">{t('incomingQuality.acceptanceRate')}:</span> {detail.acceptance_rate_pct ? Number(detail.acceptance_rate_pct).toFixed(1) + '%' : '—'}</div>
            </div>
            <div className="flex gap-4 text-sm mb-4">
              <span>{t('incomingQuality.certificate')}: {detail.certificate_ok ? <CheckCircle size={14} className="inline text-green-400" /> : <XCircle size={14} className="inline text-red-400" />}</span>
              {detail.hardness_ok !== null && <span>{t('incomingQuality.hardness')}: {detail.hardness_ok ? <CheckCircle size={14} className="inline text-green-400" /> : <XCircle size={14} className="inline text-red-400" />}</span>}
              {detail.dimensions_ok !== null && <span>{t('incomingQuality.dimensions')}: {detail.dimensions_ok ? <CheckCircle size={14} className="inline text-green-400" /> : <XCircle size={14} className="inline text-red-400" />}</span>}
              {detail.visual_ok !== null && <span>{t('incomingQuality.visual')}: {detail.visual_ok ? <CheckCircle size={14} className="inline text-green-400" /> : <XCircle size={14} className="inline text-red-400" />}</span>}
            </div>
            {detail.notes && <div className="bg-gray-800/50 rounded-lg p-3 text-sm text-gray-300 mb-4">{detail.notes}</div>}

            {detailParams.length > 0 && (
              <>
                <h3 className="text-sm font-semibold mb-2">{t('incomingQuality.measuredParameters', { count: detailParams.length })}</h3>
                <table className="w-full text-sm">
                  <thead><tr className="border-b border-gray-800 text-gray-600 dark:text-gray-300 text-xs">
                    <th className="text-left p-2">{t('incomingQuality.parameter')}</th><th className="p-2">{t('incomingQuality.nominal')}</th><th className="p-2">{t('incomingQuality.tolPlus')}</th><th className="p-2">{t('incomingQuality.tolMinus')}</th><th className="p-2">{t('incomingQuality.measured')}</th><th className="p-2">{t('incomingQuality.result')}</th>
                  </tr></thead>
                  <tbody>
                    {detailParams.map((p: R, i: number) => (
                      <tr key={i} className="border-b border-gray-800/30">
                        <td className="p-2">{p.parameter_name}</td>
                        <td className="p-2 text-center">{p.nominal_value ?? '—'}</td>
                        <td className="p-2 text-center">{p.tolerance_plus ?? '—'}</td>
                        <td className="p-2 text-center">{p.tolerance_minus ?? '—'}</td>
                        <td className="p-2 text-center">{p.measured_value ?? '—'}</td>
                        <td className="p-2 text-center">{p.result === 'ok' ? <CheckCircle size={14} className="inline text-green-400" /> : p.result === 'nok' ? <XCircle size={14} className="inline text-red-400" /> : '—'}</td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </>
            )}
          </div>
        </div>
      ) : (
        <>
          {/* Filters */}
          <div className="flex flex-wrap gap-3">
            <div className="relative flex-1 min-w-[200px]">
              <Search size={16} className="absolute left-3 top-2.5 text-gray-600 dark:text-gray-300" />
              <input
                value={search}
                onChange={(e) => setSearch(e.target.value)}
                placeholder={t('incomingQuality.searchPlaceholder')}
                className="w-full bg-gray-900/50 border border-gray-800 rounded-lg pl-9 pr-3 py-2 text-sm focus:outline-none focus:border-blue-500"
              />
            </div>
            <select value={filterResult} onChange={(e) => setFilterResult(e.target.value)} className="bg-gray-900/50 border border-gray-800 rounded-lg px-3 py-2 text-sm">
              <option value="">{t('incomingQuality.allResults')}</option>
              {Object.entries(RESULT_LABELS).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
            </select>
            <select value={filterType} onChange={(e) => setFilterType(e.target.value)} className="bg-gray-900/50 border border-gray-800 rounded-lg px-3 py-2 text-sm">
              <option value="">{t('incomingQuality.allTypes')}</option>
              {Object.entries(TYPE_LABELS).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
            </select>
          </div>

          {/* Table */}
          <div className="bg-gray-900/50 rounded-xl border border-gray-800 overflow-hidden">
            <table className="w-full text-sm">
              <thead>
                <tr className="border-b border-gray-800 text-gray-600 dark:text-gray-300 text-xs uppercase">
                  <th className="text-left p-3">{t('incomingQuality.code')}</th>
                  <th className="text-left p-3">{t('incomingQuality.material')}</th>
                  <th className="text-left p-3">{t('incomingQuality.lot')}</th>
                  <th className="text-left p-3">{t('incomingQuality.supplier')}</th>
                  <th className="text-left p-3">{t('incomingQuality.type')}</th>
                  <th className="text-center p-3">{t('incomingQuality.received')}</th>
                  <th className="text-center p-3">{t('incomingQuality.rejected')}</th>
                  <th className="text-left p-3">{t('incomingQuality.result')}</th>
                  <th className="text-left p-3">{t('incomingQuality.date')}</th>
                </tr>
              </thead>
              <tbody>
                {items.map((item: R) => (
                  <tr key={item.id} onClick={() => openDetail(item)} className="border-b border-gray-800/50 hover:bg-gray-800/30 cursor-pointer transition-colors">
                    <td className="p-3 font-mono text-green-400 text-xs">{item.inspection_code}</td>
                    <td className="p-3">{item.material_type || '—'}</td>
                    <td className="p-3 text-gray-500 dark:text-gray-400">{item.lot_number || '—'}</td>
                    <td className="p-3 text-gray-500 dark:text-gray-400">{item.supplier_name || '—'}</td>
                    <td className="p-3">{TYPE_LABELS[item.inspection_type] || item.inspection_type}</td>
                    <td className="p-3 text-center">{item.quantity_received ?? '—'}</td>
                    <td className="p-3 text-center">{item.quantity_rejected ?? 0}</td>
                    <td className="p-3">{item.result ? <span className={`px-2 py-0.5 rounded-full text-xs border ${RESULT_COLORS[item.result] || ''}`}>{RESULT_LABELS[item.result]}</span> : <span className="text-gray-600 dark:text-gray-300 text-xs">{t('incomingQuality.pending')}</span>}</td>
                    <td className="p-3 text-gray-600 dark:text-gray-300 text-xs">{item.inspected_at ? new Date(item.inspected_at).toLocaleDateString() : '—'}</td>
                  </tr>
                ))}
                {!items.length && !loading && (
                  <tr><td colSpan={9} className="p-8 text-center text-gray-600 dark:text-gray-300">{t('incomingQuality.noInspections')}</td></tr>
                )}
              </tbody>
            </table>
          </div>
        </>
      )}

      {/* Create Modal */}
      {showCreate && (
        <div className="fixed inset-0 bg-black/60 flex items-center justify-center z-50 p-4">
          <div className="bg-gray-900 rounded-2xl border border-gray-700 w-full max-w-lg p-6 space-y-4">
            <div className="flex justify-between items-center">
              <h3 className="text-lg font-bold">{t('incomingQuality.newInspectionTitle')}</h3>
              <button onClick={() => setShowCreate(false)}><X size={18} /></button>
            </div>
            <div className="grid grid-cols-2 gap-3">
              {/* Pilar 2 Zero-Typing: material_type via tabla maestra `material_types` (V599) */}
              <MasterDataSelect
                endpoint="material_types"
                value={form.material_type}
                onChange={(val) => setForm({ ...form, material_type: val == null ? '' : String(val) })}
                placeholder={t('incomingQuality.materialTypePlaceholder')}
                required
                data-testid="incoming-quality-material-type"
              />
              {/* Pilar 2 Zero-Typing: lot_number via QR/barcode etiqueta proveedor */}
              <QRScanField
                value={form.lot_number}
                onChange={(val: string) => setForm({ ...form, lot_number: val })}
                placeholder={t('incomingQuality.lotNumberPlaceholder')}
                allowManualInput={false}
                data-testid="incoming-quality-lot-number"
              />
              <input type="number" value={form.quantity_received || ''} onChange={(e) => setForm({ ...form, quantity_received: Number(e.target.value) })} placeholder={t('incomingQuality.quantityReceivedPlaceholder')} className="bg-gray-800 border border-gray-700 rounded-lg px-3 py-2 text-sm" />
              <input type="number" value={form.quantity_inspected || ''} onChange={(e) => setForm({ ...form, quantity_inspected: Number(e.target.value) })} placeholder={t('incomingQuality.quantityInspectedPlaceholder')} className="bg-gray-800 border border-gray-700 rounded-lg px-3 py-2 text-sm" />
              <input type="number" value={form.quantity_accepted || ''} onChange={(e) => setForm({ ...form, quantity_accepted: Number(e.target.value) })} placeholder={t('incomingQuality.quantityAcceptedPlaceholder')} className="bg-gray-800 border border-gray-700 rounded-lg px-3 py-2 text-sm" />
              <input type="number" value={form.quantity_rejected || ''} onChange={(e) => setForm({ ...form, quantity_rejected: Number(e.target.value) })} placeholder={t('incomingQuality.quantityRejectedPlaceholder')} className="bg-gray-800 border border-gray-700 rounded-lg px-3 py-2 text-sm" />
            </div>
            <div className="grid grid-cols-2 gap-3">
              <select value={form.inspection_type} onChange={(e) => setForm({ ...form, inspection_type: e.target.value })} className="bg-gray-800 border border-gray-700 rounded-lg px-3 py-2 text-sm">
                {Object.entries(TYPE_LABELS).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
              </select>
              <select value={form.result} onChange={(e) => setForm({ ...form, result: e.target.value })} className="bg-gray-800 border border-gray-700 rounded-lg px-3 py-2 text-sm">
                <option value="">{t('incomingQuality.pending')}</option>
                {Object.entries(RESULT_LABELS).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
              </select>
            </div>
            {/* Pilar 2 Zero-Typing: notes via STT (V710) */}
            <VoiceInputField
              value={form.notes}
              onChange={(val: string) => setForm({ ...form, notes: val })}
              language="es"
              rows={4}
              placeholder={t('incomingQuality.notesPlaceholder')}
              data-testid="incoming-quality-notes"
            />
            <button onClick={createInspection} className="w-full py-2 bg-green-600 hover:bg-green-500 rounded-lg text-sm font-medium transition-colors">
              {t('incomingQuality.createInspection')}
            </button>
          </div>
        </div>
      )}
    </div>
  )
}
