import React, { useState, useEffect } from 'react'
import { useTranslation } from 'react-i18next'
import api from '../services/api'
// TODO ZeroTyping: suppliers select en tab performance es un filtro analítico, no bloqueante para crear datos

type Tab = 'proveedores' | 'materiales' | 'riesgos' | 'performance' | 'criticidad'

interface ScorecardEntry {
  supplier_code: string
  name: string
  tier_level: number
  country_code: string
  geographic_risk: string
  latest_score: number | null
  latest_otd: number | null
  active_materials: number
  active_risks: number
}

interface MaterialEntry {
  material_name: string
  material_category: string
  supplier_name: string
  unit_price: number | null
  criticality: string
  lead_time_days: number
  alternative: boolean
  price_trend: string
}

interface RiskEntry {
  event_code: string
  event_type: string
  severity: string
  supplier_name?: string
  supplier?: string
  status: string
  estimated_recovery: string
  financial_impact_eur: number | null
}

interface SupplierEntry {
  id: number
  supplier_code: string
  name: string
}

interface PerformanceEntry {
  period: string
  on_time_delivery_pct: number | null
  quality_ppm: number
  responsiveness_score: number | null
  overall_score: number | null
}

interface CriticalityEntry {
  material_name: string
  supply_risk_score: number | null
  business_impact_score: number | null
  quadrant: string
  num_suppliers: number
  safety_stock_days: number
}

const riskColor: Record<string, string> = { LOW: 'text-green-600', MEDIUM: 'text-yellow-600', HIGH: 'text-orange-500', CRITICAL: 'text-red-600' }
const statusColor: Record<string, string> = { ACTIVE: 'text-red-600', MITIGATED: 'text-yellow-600', RESOLVED: 'text-green-600', CLOSED: 'text-gray-400' }
const quadrantColor: Record<string, string> = { STRATEGIC: 'bg-red-100 border-red-400', BOTTLENECK: 'bg-orange-100 border-orange-400', LEVERAGE: 'bg-blue-100 border-blue-400', NON_CRITICAL: 'bg-green-100 border-green-400' }
const scoreClass = (v: number) => v > 80 ? 'text-green-600' : v >= 60 ? 'text-yellow-600' : 'text-red-600'

const Card = ({ title, value }: { title: string; value: string | number }) => (
  <div className="bg-white rounded-lg shadow p-4 flex flex-col">
    <span className="text-xs text-gray-600 dark:text-gray-300 uppercase">{title}</span>
    <span className="text-2xl font-bold mt-1">{value}</span>
  </div>
)

const Th = ({ children }: { children: React.ReactNode }) => <th className="px-3 py-2 text-left text-xs font-medium text-gray-600 dark:text-gray-300 uppercase">{children}</th>
const Td = ({ children, className = '' }: { children: React.ReactNode; className?: string }) => <td className={`px-3 py-2 text-sm ${className}`}>{children}</td>

export default function SupplyChainDashboard() {
  const { t } = useTranslation()
  const [tab, setTab] = useState<Tab>('proveedores')
  const [scorecard, setScorecard] = useState<ScorecardEntry[]>([])
  const [materials, setMaterials] = useState<MaterialEntry[]>([])
  const [risks, setRisks] = useState<RiskEntry[]>([])
  const [suppliers, setSuppliers] = useState<SupplierEntry[]>([])
  const [perfSuppId, setPerfSuppId] = useState<number | null>(null)
  const [performance, setPerformance] = useState<PerformanceEntry[]>([])
  const [criticality, setCriticality] = useState<CriticalityEntry[]>([])
  const [loading, setLoading] = useState(false)

  useEffect(() => { api.get('/supply/dashboard').catch(() => { /* handled by empty state */ }) }, [])
  useEffect(() => { api.get('/supply/suppliers').then(r => setSuppliers(r.data)).catch(() => { /* handled by empty state */ }) }, [])

  useEffect(() => {
    setLoading(true)
    const p = tab === 'proveedores' ? api.get('/supply/suppliers/scorecard').then(r => setScorecard(r.data))
      : tab === 'materiales' ? api.get('/supply/materials').then(r => setMaterials(r.data))
      : tab === 'riesgos' ? api.get('/supply/risks').then(r => setRisks(r.data))
      : tab === 'criticidad' ? api.get('/supply/criticality').then(r => setCriticality(r.data))
      : Promise.resolve()
    p.finally(() => setLoading(false))
  }, [tab])

  useEffect(() => {
    if (tab === 'performance' && perfSuppId) {
      setLoading(true)
      api.get(`/supply/performance/${perfSuppId}`).then(r => setPerformance(r.data)).catch(() => { /* handled by empty state */ }).finally(() => setLoading(false))
    }
  }, [tab, perfSuppId])

  const tabs: { key: Tab; label: string }[] = [
    { key: 'proveedores', label: t('supplyChainDashboard.proveedores') }, { key: 'materiales', label: t('supplyChainDashboard.materiales') },
    { key: 'riesgos', label: t('supplyChainDashboard.riesgos') }, { key: 'performance', label: t('supplyChainDashboard.performance') },
    { key: 'criticidad', label: t('supplyChainDashboard.criticidadKraljic') },
  ]

  return (
    <div className="p-6 space-y-6">
      <h1 className="text-2xl font-bold">{t('supplyChainDashboard.title')}</h1>
      <div className="flex space-x-1 border-b">
        {tabs.map(tb => (
          <button key={tb.key} onClick={() => setTab(tb.key)}
            className={`px-4 py-2 text-sm font-medium rounded-t ${tab === tb.key ? 'bg-white border border-b-white -mb-px text-blue-600' : 'text-gray-600 dark:text-gray-300 hover:text-gray-700'}`}>
            {tb.label}
          </button>
        ))}
      </div>

      {loading && <div className="text-center py-8 text-gray-500 dark:text-gray-400">{t('supplyChainDashboard.cargando')}</div>}

      {!loading && tab === 'proveedores' && (
        <div className="space-y-4">
          <div className="grid grid-cols-4 gap-4">
            <Card title={t('supplyChainDashboard.totalProveedores')} value={scorecard.length} />
            <Card title={t('supplyChainDashboard.tier1')} value={scorecard.filter((s) => s.tier_level === 1).length} />
            <Card title={t('supplyChainDashboard.approvedPct')} value={scorecard.length ? Math.round(scorecard.filter((s) => (s.latest_score ?? 0) >= 70).length / scorecard.length * 100) + '%' : '-'} />
            <Card title={t('supplyChainDashboard.avgScore')} value={scorecard.length ? (scorecard.reduce((a, s) => a + (s.latest_score || 0), 0) / scorecard.length).toFixed(1) : '-'} />
          </div>
          <div className="overflow-x-auto bg-white rounded-lg shadow">
            <table className="min-w-full">
              <thead className="bg-gray-50"><tr>
                <Th>{t('supplyChainDashboard.codigo')}</Th><Th>{t('supplyChainDashboard.nombre')}</Th><Th>{t('supplyChainDashboard.tier')}</Th><Th>{t('supplyChainDashboard.pais')}</Th><Th>{t('supplyChainDashboard.riesgoGeo')}</Th><Th>{t('supplyChainDashboard.score')}</Th><Th>{t('supplyChainDashboard.otd')}</Th><Th>{t('supplyChainDashboard.materiales')}</Th><Th>{t('supplyChainDashboard.riesgos')}</Th>
              </tr></thead>
              <tbody className="divide-y">{scorecard.map((s, i) => (
                <tr key={i} className="hover:bg-gray-50">
                  <Td>{s.supplier_code}</Td><Td>{s.name}</Td><Td>{s.tier_level}</Td><Td>{s.country_code}</Td>
                  <Td className={riskColor[s.geographic_risk] || ''}>{s.geographic_risk}</Td>
                  <Td className={scoreClass(s.latest_score || 0)}>{s.latest_score?.toFixed(1) ?? '-'}</Td>
                  <Td>{s.latest_otd != null ? s.latest_otd.toFixed(1) + '%' : '-'}</Td>
                  <Td>{s.active_materials}</Td><Td>{s.active_risks}</Td>
                </tr>
              ))}</tbody>
            </table>
          </div>
        </div>
      )}

      {!loading && tab === 'materiales' && (
        <div className="space-y-4">
          <div className="grid grid-cols-4 gap-4">
            <Card title={t('supplyChainDashboard.totalMateriales')} value={materials.length} />
            <Card title={t('supplyChainDashboard.singleSource')} value={materials.filter((m) => !m.alternative).length} />
            <Card title={t('supplyChainDashboard.criticos')} value={materials.filter((m) => m.criticality === 'CRITICAL').length} />
            <Card title={t('supplyChainDashboard.precioCreciente')} value={materials.filter((m) => m.price_trend === 'RISING').length} />
          </div>
          <div className="overflow-x-auto bg-white rounded-lg shadow">
            <table className="min-w-full">
              <thead className="bg-gray-50"><tr>
                <Th>{t('supplyChainDashboard.material')}</Th><Th>{t('supplyChainDashboard.categoria')}</Th><Th>{t('supplyChainDashboard.proveedor')}</Th><Th>{t('supplyChainDashboard.precioUnit')}</Th><Th>{t('supplyChainDashboard.criticidad')}</Th><Th>{t('supplyChainDashboard.leadTime')}</Th><Th>{t('supplyChainDashboard.alternativa')}</Th><Th>{t('supplyChainDashboard.tendencia')}</Th>
              </tr></thead>
              <tbody className="divide-y">{materials.map((m, i) => (
                <tr key={i} className="hover:bg-gray-50">
                  <Td>{m.material_name}</Td><Td>{m.material_category}</Td><Td>{m.supplier_name}</Td>
                  <Td>{m.unit_price?.toFixed(2)}</Td>
                  <Td className={riskColor[m.criticality] || ''}>{m.criticality}</Td>
                  <Td>{m.lead_time_days}d</Td>
                  <Td>{m.alternative ? <span className="text-green-600">{t('supplyChainDashboard.si')}</span> : <span className="text-red-600">{t('supplyChainDashboard.no')}</span>}</Td>
                  <Td>{m.price_trend}</Td>
                </tr>
              ))}</tbody>
            </table>
          </div>
        </div>
      )}

      {!loading && tab === 'riesgos' && (
        <div className="space-y-4">
          <div className="grid grid-cols-4 gap-4">
            <Card title={t('supplyChainDashboard.riesgosActivos')} value={risks.filter((r) => r.status === 'ACTIVE').length} />
            <Card title={t('supplyChainDashboard.criticos')} value={risks.filter((r) => r.severity === 'CRITICAL').length} />
            <Card title={t('supplyChainDashboard.mitigados')} value={risks.filter((r) => r.status === 'MITIGATED').length} />
            <Card title={t('supplyChainDashboard.impactoTotalEur')} value={risks.reduce((a, r) => a + (r.financial_impact_eur || 0), 0).toLocaleString('es-ES', { style: 'currency', currency: 'EUR', maximumFractionDigits: 0 })} />
          </div>
          <div className="overflow-x-auto bg-white rounded-lg shadow">
            <table className="min-w-full">
              <thead className="bg-gray-50"><tr>
                <Th>{t('supplyChainDashboard.codigo')}</Th><Th>{t('supplyChainDashboard.tipo')}</Th><Th>{t('supplyChainDashboard.severidad')}</Th><Th>{t('supplyChainDashboard.proveedor')}</Th><Th>{t('supplyChainDashboard.estado')}</Th><Th>{t('supplyChainDashboard.recuperacion')}</Th><Th>{t('supplyChainDashboard.impactoEur')}</Th>
              </tr></thead>
              <tbody className="divide-y">{risks.map((r, i) => (
                <tr key={i} className="hover:bg-gray-50">
                  <Td>{r.event_code}</Td><Td>{r.event_type}</Td>
                  <Td className={riskColor[r.severity] || ''}>{r.severity}</Td>
                  <Td>{r.supplier_name || r.supplier}</Td>
                  <Td className={statusColor[r.status] || ''}>{r.status}</Td>
                  <Td>{r.estimated_recovery}</Td>
                  <Td>{r.financial_impact_eur?.toLocaleString('es-ES')}</Td>
                </tr>
              ))}</tbody>
            </table>
          </div>
        </div>
      )}

      {!loading && tab === 'performance' && (
        <div className="space-y-4">
          <div className="flex items-center space-x-4">
            <label className="text-sm font-medium text-gray-700">{t('supplyChainDashboard.proveedor')}:</label>
            <select className="border rounded px-3 py-2 text-sm" value={perfSuppId ?? ''} onChange={e => setPerfSuppId(Number(e.target.value) || null)}>
              <option value="">{t('supplyChainDashboard.seleccionarProveedor')}</option>
              {suppliers.map((s) => <option key={s.id} value={s.id}>{s.supplier_code} - {s.name}</option>)}
            </select>
          </div>
          {perfSuppId && performance.length > 0 && (
            <div className="overflow-x-auto bg-white rounded-lg shadow">
              <table className="min-w-full">
                <thead className="bg-gray-50"><tr>
                  <Th>{t('supplyChainDashboard.periodo')}</Th><Th>{t('supplyChainDashboard.otdPct')}</Th><Th>{t('supplyChainDashboard.calidadPpm')}</Th><Th>{t('supplyChainDashboard.responsividad')}</Th><Th>{t('supplyChainDashboard.scoreGlobal')}</Th>
                </tr></thead>
                <tbody className="divide-y">{performance.map((p, i) => (
                  <tr key={i} className="hover:bg-gray-50">
                    <Td>{p.period}</Td>
                    <Td className={scoreClass(p.on_time_delivery_pct || 0)}>{p.on_time_delivery_pct?.toFixed(1)}%</Td>
                    <Td>{p.quality_ppm}</Td>
                    <Td className={scoreClass(p.responsiveness_score || 0)}>{p.responsiveness_score?.toFixed(1)}</Td>
                    <Td className={scoreClass(p.overall_score || 0)}>{p.overall_score?.toFixed(1)}</Td>
                  </tr>
                ))}</tbody>
              </table>
            </div>
          )}
          {perfSuppId && performance.length === 0 && !loading && <p className="text-gray-500 dark:text-gray-400 text-sm">{t('supplyChainDashboard.sinDatosPerformance')}</p>}
        </div>
      )}

      {!loading && tab === 'criticidad' && (
        <div className="space-y-4">
          <div className="grid grid-cols-2 gap-4 max-w-2xl mx-auto">
            {(['STRATEGIC', 'BOTTLENECK', 'LEVERAGE', 'NON_CRITICAL'] as const).map(q => {
              const items = criticality.filter((c) => c.quadrant === q)
              const labels: Record<string, string> = { STRATEGIC: t('supplyChainDashboard.estrategico'), BOTTLENECK: t('supplyChainDashboard.cuelloBotella'), LEVERAGE: t('supplyChainDashboard.apalancamiento'), NON_CRITICAL: t('supplyChainDashboard.noCritico') }
              return (
                <div key={q} className={`border-2 rounded-lg p-4 ${quadrantColor[q]}`}>
                  <h3 className="font-bold text-sm mb-1">{labels[q]}</h3>
                  <span className="text-2xl font-bold">{items.length}</span>
                  <p className="text-xs text-gray-600 mt-1">{t('supplyChainDashboard.materiales')}</p>
                </div>
              )
            })}
          </div>
          <div className="overflow-x-auto bg-white rounded-lg shadow">
            <table className="min-w-full">
              <thead className="bg-gray-50"><tr>
                <Th>{t('supplyChainDashboard.material')}</Th><Th>{t('supplyChainDashboard.riesgoSuministro')}</Th><Th>{t('supplyChainDashboard.impactoNegocio')}</Th><Th>{t('supplyChainDashboard.cuadrante')}</Th><Th>{t('supplyChainDashboard.proveedores')}</Th><Th>{t('supplyChainDashboard.stockSeguridad')}</Th>
              </tr></thead>
              <tbody className="divide-y">{criticality.map((c, i) => (
                <tr key={i} className="hover:bg-gray-50">
                  <Td>{c.material_name}</Td>
                  <Td>{c.supply_risk_score?.toFixed(1)}</Td>
                  <Td>{c.business_impact_score?.toFixed(1)}</Td>
                  <Td><span className={`px-2 py-0.5 rounded text-xs font-medium ${quadrantColor[c.quadrant]}`}>{c.quadrant}</span></Td>
                  <Td>{c.num_suppliers}</Td>
                  <Td>{c.safety_stock_days}d</Td>
                </tr>
              ))}</tbody>
            </table>
          </div>
        </div>
      )}
    </div>
  )
}
