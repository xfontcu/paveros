/**
 * EsgDashboard - PaverBD (Migración 039 / sustainability_esg.py)
 * Panel ESG completo: Energia, Carbono, Agua, Residuos, Proveedores ESG, Scorecard.
 * 17 endpoints backend. Dark theme #c8a96e.
 */
import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useQuery } from '@tanstack/react-query'
import { sustainabilityEsgApi } from '../services/api'
import {
  Leaf, Zap, Factory, Droplets, Trash2, Users, Target,
  TrendingDown, Loader2, AlertTriangle, CheckCircle2, Download,
} from 'lucide-react'

// ── Types ────────────────────────────────────────────────────────────────────

interface EnergyReading {
  id?: number
  shift_date: string
  machine_id: string | null
  energy_source: string
  kwh_consumed: number
  shift_number: number | null
  cost_eur: number | null
  company_id: number
}

interface EnergySummaryRow {
  energy_source: string
  year: number
  month: number
  total_kwh: number
  total_cost_eur: number | null
  reading_count: number
}

interface CarbonRow {
  year: number
  company_id?: number
  total_co2_kg?: number
  material_co2_kg?: number
  energy_co2_kg?: number
  transport_co2_kg?: number
  waste_co2_kg?: number
  recycling_credit_kg?: number
  [key: string]: unknown
}

interface PcfRow {
  id?: number
  product_id: string | null
  die_id: string | null
  calculation_date: string
  material_co2_kg: number
  energy_co2_kg: number
  transport_co2_kg: number
  waste_co2_kg: number
  recycling_credit_kg: number
  total_co2_kg: number
  co2_per_piece_kg: number | null
  pieces_produced: number | null
}

interface TargetRow {
  id: number
  target_year?: number
  category?: string
  kpi_name?: string
  baseline_value?: number
  target_value?: number
  current_value: number | null
  current_year: number | null
  unit?: string
  description?: string
  [key: string]: unknown
}

interface ScorecardRow {
  [key: string]: unknown
}

interface WasteRow {
  id?: number
  waste_type: string
  material_type: string | null
  weight_kg: number
  destination: string
  waste_date: string
  recycler_name: string | null
  revenue_eur: number | null
  company_id: number
}

interface WasteSummaryRow {
  waste_type?: string
  destination?: string
  total_weight_kg?: number
  total_revenue_eur?: number
  record_count?: number
  [key: string]: unknown
}

interface WaterRow {
  id?: number
  source: string | null
  consumption_m3: number
  reading_date: string
  area: string | null
  cost_eur: number | null
  company_id: number
}

interface SupplierEsgRow {
  id?: number
  supplier_id: string
  evaluation_date: string
  environmental_score: number | null
  social_score: number | null
  governance_score: number | null
  overall_score: number | null
  certifications: string | null
  notes: string | null
}

interface EmissionFactor {
  id?: number
  category: string
  factor_name: string
  factor_value?: number
  unit?: string
  source?: string
  [key: string]: unknown
}

// ── Helpers ──────────────────────────────────────────────────────────────────

const fmt = (n: number | null | undefined, d = 1) =>
  n != null ? Number(n).toLocaleString('es-ES', { maximumFractionDigits: d }) : '-'

const fmtEur = (n: number | null | undefined) =>
  n != null
    ? new Intl.NumberFormat('es-ES', { style: 'currency', currency: 'EUR', maximumFractionDigits: 2 }).format(n)
    : '-'

// ── Tab config ───────────────────────────────────────────────────────────────

type Tab = 'energia' | 'carbono' | 'agua' | 'residuos' | 'proveedores' | 'scorecard'

// ── Reusable components ──────────────────────────────────────────────────────

function MetricCard({ label, value, sub, icon: Icon }: {
  label: string; value: string | number; sub?: string; icon?: typeof Zap
}) {
  return (
    <div className="bg-gray-800/50 border border-gray-700/50 rounded-xl p-4 space-y-1">
      <div className="flex items-center gap-2">
        {Icon && <Icon size={14} className="text-[#c8a96e]" />}
        <p className="text-xs text-gray-500 dark:text-gray-400 uppercase tracking-wide">{label}</p>
      </div>
      <p className="text-2xl font-bold text-gray-100">{value}</p>
      {sub && <p className="text-xs text-[#c8a96e]">{sub}</p>}
    </div>
  )
}

function Th({ children }: { children: React.ReactNode }) {
  return (
    <th className="px-3 py-2 text-left text-xs font-semibold text-[#c8a96e] uppercase bg-gray-800/80 whitespace-nowrap">
      {children}
    </th>
  )
}

function Td({ children, className = '' }: { children: React.ReactNode; className?: string }) {
  return (
    <td className={`px-3 py-2 text-sm text-gray-300 border-t border-gray-700/40 ${className}`}>
      {children}
    </td>
  )
}

function LoadingSpinner() {
  const { t } = useTranslation()
  return (
    <div className="flex items-center justify-center py-12">
      <Loader2 className="animate-spin text-[#c8a96e]" size={32} />
      <span className="ml-3 text-gray-500 dark:text-gray-400">{t('esgDashboard.loading')}</span>
    </div>
  )
}

function EmptyState({ message }: { message: string }) {
  return (
    <div className="text-center py-12 text-gray-600 dark:text-gray-300">
      <AlertTriangle size={32} className="mx-auto mb-2 text-gray-600" />
      <p>{message}</p>
    </div>
  )
}

function ProgressBar({ pct, color = 'bg-[#c8a96e]' }: { pct: number; color?: string }) {
  return (
    <div className="w-full bg-gray-700 rounded-full h-2.5">
      <div
        className={`h-2.5 rounded-full transition-all ${color}`}
        style={{ width: `${Math.max(0, Math.min(100, pct))}%` }}
      />
    </div>
  )
}

function ScoreBadge({ score }: { score: number | null }) {
  if (score == null) return <span className="text-gray-600 dark:text-gray-300">-</span>
  const color = score >= 80 ? 'text-green-400' : score >= 60 ? 'text-yellow-400' : 'text-red-400'
  return <span className={`font-bold ${color}`}>{fmt(score, 1)}</span>
}

// ── Main component ───────────────────────────────────────────────────────────

// ── PCF Export handler ───────────────────────────────────────────────────────

async function handleExportPcf(pcfId: string, format: 'json' | 'pdf') {
  try {
    const data = await sustainabilityEsgApi.exportPcf(pcfId, format)
    if (format === 'json') {
      const blob = new Blob([JSON.stringify(data, null, 2)], { type: 'application/json' })
      const url = URL.createObjectURL(blob)
      const a = document.createElement('a')
      a.href = url
      a.download = `PCF_${pcfId.slice(0, 8)}_ISO14067.json`
      a.click()
      URL.revokeObjectURL(url)
    } else {
      // PDF: response is already a Blob (responseType: 'blob')
      const blob = data instanceof Blob ? data : new Blob([data], { type: 'application/pdf' })
      const url = URL.createObjectURL(blob)
      const a = document.createElement('a')
      a.href = url
      a.download = `PCF_${pcfId.slice(0, 8)}_ISO14067.pdf`
      a.click()
      URL.revokeObjectURL(url)
    }
  } catch (err) {
    console.error('Error exportando PCF:', err)
    alert('Error al exportar PCF. Consulta la consola para más detalles.')
  }
}

export default function EsgDashboard() {
  const { t } = useTranslation()
  const [tab, setTab] = useState<Tab>('energia')

  const TABS: { key: Tab; label: string; icon: typeof Zap }[] = [
    { key: 'energia', label: t('esgDashboard.tabEnergia'), icon: Zap },
    { key: 'carbono', label: t('esgDashboard.tabCarbono'), icon: Factory },
    { key: 'agua', label: t('esgDashboard.tabAgua'), icon: Droplets },
    { key: 'residuos', label: t('esgDashboard.tabResiduos'), icon: Trash2 },
    { key: 'proveedores', label: t('esgDashboard.tabProveedores'), icon: Users },
    { key: 'scorecard', label: t('esgDashboard.tabScorecard'), icon: Target },
  ]

  // ── Queries (only fetch when tab is active) ────────────────────────────────

  const energy = useQuery({
    queryKey: ['esg-energy'],
    queryFn: () => sustainabilityEsgApi.energy(),
    enabled: tab === 'energia',
  })
  const energySummary = useQuery({
    queryKey: ['esg-energy-summary'],
    queryFn: () => sustainabilityEsgApi.energySummary(),
    enabled: tab === 'energia',
  })

  const carbon = useQuery({
    queryKey: ['esg-carbon'],
    queryFn: () => sustainabilityEsgApi.carbon(),
    enabled: tab === 'carbono',
  })
  const pcf = useQuery({
    queryKey: ['esg-pcf'],
    queryFn: () => sustainabilityEsgApi.pcf(),
    enabled: tab === 'carbono',
  })
  const emissionFactors = useQuery({
    queryKey: ['esg-emission-factors'],
    queryFn: () => sustainabilityEsgApi.emissionFactors(),
    enabled: tab === 'carbono',
  })

  const water = useQuery({
    queryKey: ['esg-water'],
    queryFn: () => sustainabilityEsgApi.water(),
    enabled: tab === 'agua',
  })

  const waste = useQuery({
    queryKey: ['esg-waste'],
    queryFn: () => sustainabilityEsgApi.waste(),
    enabled: tab === 'residuos',
  })
  const wasteSummary = useQuery({
    queryKey: ['esg-waste-summary'],
    queryFn: () => sustainabilityEsgApi.wasteSummary(),
    enabled: tab === 'residuos',
  })

  const supplierEsg = useQuery({
    queryKey: ['esg-supplier'],
    queryFn: () => sustainabilityEsgApi.supplierEsg(),
    enabled: tab === 'proveedores',
  })

  const targets = useQuery({
    queryKey: ['esg-targets'],
    queryFn: () => sustainabilityEsgApi.targets(),
    enabled: tab === 'scorecard',
  })
  const scorecard = useQuery({
    queryKey: ['esg-scorecard'],
    queryFn: () => sustainabilityEsgApi.scorecard(),
    enabled: tab === 'scorecard',
  })

  // ── Derived data ───────────────────────────────────────────────────────────

  const energyRows: EnergyReading[] = energy.data?.energy_readings || []
  const summaryRows: EnergySummaryRow[] = energySummary.data?.summary || []
  const totalKwh = summaryRows.reduce((s, r) => s + (r.total_kwh || 0), 0)
  const totalEnergyCost = summaryRows.reduce((s, r) => s + (r.total_cost_eur || 0), 0)
  const totalReadings = summaryRows.reduce((s, r) => s + (r.reading_count || 0), 0)

  const carbonRows: CarbonRow[] = carbon.data?.carbon_summary || []
  const pcfRows: PcfRow[] = pcf.data?.pcf || []
  const efRows: EmissionFactor[] = emissionFactors.data?.emission_factors || []

  const waterRows: WaterRow[] = water.data?.water || []
  const totalM3 = waterRows.reduce((s, r) => s + (r.consumption_m3 || 0), 0)
  const totalWaterCost = waterRows.reduce((s, r) => s + (r.cost_eur || 0), 0)

  const wasteRows: WasteRow[] = waste.data?.waste || []
  const wasteSumRows: WasteSummaryRow[] = wasteSummary.data?.summary || []
  const totalWasteKg = wasteRows.reduce((s, r) => s + (r.weight_kg || 0), 0)
  const totalWasteRevenue = wasteRows.reduce((s, r) => s + (r.revenue_eur || 0), 0)

  const supplierRows: SupplierEsgRow[] = supplierEsg.data?.supplier_esg || []
  const targetRows: TargetRow[] = targets.data?.targets || []
  const scorecardRows: ScorecardRow[] = scorecard.data?.scorecard || []

  // ── Render ─────────────────────────────────────────────────────────────────

  return (
    <div className="space-y-4">
      {/* Header */}
      <div className="flex items-center gap-3">
        <Leaf className="text-green-500" size={28} />
        <div>
          <h1 className="text-2xl font-bold text-gray-100">{t('esgDashboard.title')}</h1>
          <p className="text-sm text-gray-500 dark:text-gray-400">
            ISO 14067 &middot; {t('esgDashboard.subtitle')} &middot; Rol 17
          </p>
        </div>
      </div>

      {/* Tabs */}
      <div className="flex flex-wrap gap-1 border-b border-gray-700/50">
        {TABS.map(tb => (
          <button
            key={tb.key}
            onClick={() => setTab(tb.key)}
            className={`flex items-center gap-1.5 px-4 py-2 text-sm font-medium rounded-t-lg transition-colors ${
              tab === tb.key
                ? 'bg-[#c8a96e]/20 text-[#c8a96e] border-b-2 border-[#c8a96e]'
                : 'text-gray-500 dark:text-gray-400 hover:text-gray-200 hover:bg-gray-800/50'
            }`}
          >
            <tb.icon size={16} /> {tb.label}
          </button>
        ))}
      </div>

      {/* ═══ ENERGIA ═══ */}
      {tab === 'energia' && (
        <div className="space-y-4">
          {(energy.isLoading || energySummary.isLoading) ? <LoadingSpinner /> : (
            <>
              <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
                <MetricCard icon={Zap} label={t('esgDashboard.totalKwh')} value={fmt(totalKwh, 0)} />
                <MetricCard icon={TrendingDown} label={t('esgDashboard.costeTotal')} value={fmtEur(totalEnergyCost)} />
                <MetricCard label={t('esgDashboard.readings')} value={fmt(totalReadings, 0)} />
                <MetricCard label={t('esgDashboard.sources')} value={new Set(summaryRows.map(r => r.energy_source)).size} />
              </div>

              {/* Summary by source/month */}
              {summaryRows.length > 0 && (
                <div className="bg-gray-800/50 border border-gray-700/50 rounded-xl p-4">
                  <h3 className="text-sm font-semibold text-[#c8a96e] mb-3">{t('esgDashboard.summaryBySource')}</h3>
                  <div className="overflow-auto">
                    <table className="w-full text-sm">
                      <thead><tr><Th>{t('esgDashboard.source')}</Th><Th>{t('esgDashboard.year')}</Th><Th>{t('esgDashboard.month')}</Th><Th>{t('esgDashboard.totalKwh2')}</Th><Th>{t('esgDashboard.costEur')}</Th><Th>{t('esgDashboard.readings')}</Th></tr></thead>
                      <tbody>
                        {summaryRows.map((r, i) => (
                          <tr key={i} className="hover:bg-gray-700/30">
                            <Td>{r.energy_source}</Td><Td>{r.year}</Td><Td>{r.month}</Td>
                            <Td>{fmt(r.total_kwh, 0)}</Td><Td>{fmtEur(r.total_cost_eur)}</Td>
                            <Td>{r.reading_count}</Td>
                          </tr>
                        ))}
                      </tbody>
                    </table>
                  </div>
                </div>
              )}

              {/* Detail readings */}
              <div className="bg-gray-800/50 border border-gray-700/50 rounded-xl p-4">
                <h3 className="text-sm font-semibold text-[#c8a96e] mb-3">
                  {t('esgDashboard.energyReadings', { count: energyRows.length })}
                </h3>
                {energyRows.length === 0 ? <EmptyState message={t('esgDashboard.noEnergyReadings')} /> : (
                  <div className="overflow-auto max-h-[400px]">
                    <table className="w-full text-sm">
                      <thead className="sticky top-0"><tr>
                        <Th>{t('esgDashboard.date')}</Th><Th>{t('esgDashboard.machine')}</Th><Th>{t('esgDashboard.source')}</Th><Th>{t('esgDashboard.kwh')}</Th><Th>{t('esgDashboard.shift')}</Th><Th>{t('esgDashboard.costEur')}</Th>
                      </tr></thead>
                      <tbody>
                        {energyRows.map((r, i) => (
                          <tr key={i} className="hover:bg-gray-700/30">
                            <Td>{r.shift_date}</Td><Td>{r.machine_id || '-'}</Td><Td>{r.energy_source}</Td>
                            <Td>{fmt(r.kwh_consumed)}</Td><Td>{r.shift_number ?? '-'}</Td><Td>{fmtEur(r.cost_eur)}</Td>
                          </tr>
                        ))}
                      </tbody>
                    </table>
                  </div>
                )}
              </div>
            </>
          )}
        </div>
      )}

      {/* ═══ CARBONO ═══ */}
      {tab === 'carbono' && (
        <div className="space-y-4">
          {(carbon.isLoading || pcf.isLoading) ? <LoadingSpinner /> : (
            <>
              {/* Carbon summary cards */}
              {carbonRows.length > 0 && (
                <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
                  <MetricCard icon={Factory} label={t('esgDashboard.totalCo2Kg')} value={fmt(carbonRows.reduce((s, r) => s + (r.total_co2_kg || 0), 0), 0)} />
                  <MetricCard label={t('esgDashboard.materialCo2')} value={fmt(carbonRows.reduce((s, r) => s + (r.material_co2_kg || 0), 0), 0)} sub="kg" />
                  <MetricCard label={t('esgDashboard.energiaCo2')} value={fmt(carbonRows.reduce((s, r) => s + (r.energy_co2_kg || 0), 0), 0)} sub="kg" />
                  <MetricCard label={t('esgDashboard.creditoReciclaje')} value={fmt(carbonRows.reduce((s, r) => s + (r.recycling_credit_kg || 0), 0), 0)} sub="kg" />
                </div>
              )}

              {/* Carbon summary table */}
              <div className="bg-gray-800/50 border border-gray-700/50 rounded-xl p-4">
                <h3 className="text-sm font-semibold text-[#c8a96e] mb-3">{t('esgDashboard.carbonSummary')}</h3>
                {carbonRows.length === 0 ? <EmptyState message={t('esgDashboard.noCarbon')} /> : (
                  <div className="overflow-auto">
                    <table className="w-full text-sm">
                      <thead><tr>
                        <Th>{t('esgDashboard.year')}</Th><Th>{t('esgDashboard.totalCo2KgLabel')}</Th><Th>{t('esgDashboard.material')}</Th><Th>{t('esgDashboard.energy')}</Th>
                        <Th>{t('esgDashboard.transport')}</Th><Th>{t('esgDashboard.waste')}</Th><Th>{t('esgDashboard.recyclingCredit')}</Th>
                      </tr></thead>
                      <tbody>
                        {carbonRows.map((r, i) => (
                          <tr key={i} className="hover:bg-gray-700/30">
                            <Td>{r.year}</Td><Td>{fmt(r.total_co2_kg, 0)}</Td>
                            <Td>{fmt(r.material_co2_kg, 0)}</Td><Td>{fmt(r.energy_co2_kg, 0)}</Td>
                            <Td>{fmt(r.transport_co2_kg, 0)}</Td><Td>{fmt(r.waste_co2_kg, 0)}</Td>
                            <Td className="text-green-400">{fmt(r.recycling_credit_kg, 0)}</Td>
                          </tr>
                        ))}
                      </tbody>
                    </table>
                  </div>
                )}
              </div>

              {/* PCF table */}
              <div className="bg-gray-800/50 border border-gray-700/50 rounded-xl p-4">
                <div className="flex items-center justify-between mb-3">
                  <h3 className="text-sm font-semibold text-[#c8a96e]">
                    {t('esgDashboard.pcf', { count: pcfRows.length })}
                  </h3>
                  <span className="text-xs text-gray-600 dark:text-gray-300">ISO 14067:2018 §7.2.4</span>
                </div>
                {pcfRows.length === 0 ? <EmptyState message={t('esgDashboard.noPcf')} /> : (
                  <div className="overflow-auto max-h-[400px]">
                    <table className="w-full text-sm">
                      <thead className="sticky top-0"><tr>
                        <Th>{t('esgDashboard.date')}</Th><Th>{t('esgDashboard.product')}</Th><Th>{t('esgDashboard.die')}</Th><Th>{t('esgDashboard.totalCo2Kg')}</Th>
                        <Th>{t('esgDashboard.co2PerPiece')}</Th><Th>{t('esgDashboard.pieces')}</Th>
                        <Th>Exportar PCF</Th>
                      </tr></thead>
                      <tbody>
                        {pcfRows.map((r, i) => (
                          <tr key={i} className="hover:bg-gray-700/30">
                            <Td>{r.calculation_date}</Td><Td>{r.product_id || '-'}</Td>
                            <Td>{r.die_id || '-'}</Td><Td>{fmt(r.total_co2_kg, 2)}</Td>
                            <Td>{fmt(r.co2_per_piece_kg, 4)}</Td><Td>{fmt(r.pieces_produced, 0)}</Td>
                            <Td>
                              {r.id ? (
                                <div className="flex gap-1">
                                  <button
                                    onClick={() => handleExportPcf(String(r.id), 'json')}
                                    title="Exportar JSON ISO 14067"
                                    className="flex items-center gap-1 px-2 py-1 text-xs bg-[#c8a96e]/20 hover:bg-[#c8a96e]/40 text-[#c8a96e] rounded transition-colors"
                                  >
                                    <Download size={12} /> JSON
                                  </button>
                                  <button
                                    onClick={() => handleExportPcf(String(r.id), 'pdf')}
                                    title="Exportar PDF ISO 14067"
                                    className="flex items-center gap-1 px-2 py-1 text-xs bg-green-900/30 hover:bg-green-900/60 text-green-400 rounded transition-colors"
                                  >
                                    <Download size={12} /> PDF
                                  </button>
                                </div>
                              ) : <span className="text-gray-600 text-xs">-</span>}
                            </Td>
                          </tr>
                        ))}
                      </tbody>
                    </table>
                  </div>
                )}
              </div>

              {/* Emission Factors */}
              {efRows.length > 0 && (
                <div className="bg-gray-800/50 border border-gray-700/50 rounded-xl p-4">
                  <h3 className="text-sm font-semibold text-[#c8a96e] mb-3">
                    {t('esgDashboard.emissionFactors', { count: efRows.length })}
                  </h3>
                  <div className="overflow-auto max-h-[300px]">
                    <table className="w-full text-sm">
                      <thead className="sticky top-0"><tr>
                        <Th>{t('esgDashboard.category')}</Th><Th>{t('esgDashboard.factor')}</Th><Th>{t('esgDashboard.value')}</Th><Th>{t('esgDashboard.unit')}</Th><Th>{t('esgDashboard.source')}</Th>
                      </tr></thead>
                      <tbody>
                        {efRows.map((r, i) => (
                          <tr key={i} className="hover:bg-gray-700/30">
                            <Td>{r.category}</Td><Td>{r.factor_name}</Td>
                            <Td>{fmt(r.factor_value, 4)}</Td><Td>{r.unit || '-'}</Td>
                            <Td className="text-gray-600 dark:text-gray-300 text-xs">{r.source || '-'}</Td>
                          </tr>
                        ))}
                      </tbody>
                    </table>
                  </div>
                </div>
              )}
            </>
          )}
        </div>
      )}

      {/* ═══ AGUA ═══ */}
      {tab === 'agua' && (
        <div className="space-y-4">
          {water.isLoading ? <LoadingSpinner /> : (
            <>
              <div className="grid grid-cols-1 sm:grid-cols-3 gap-4">
                <MetricCard icon={Droplets} label={t('esgDashboard.totalM3')} value={fmt(totalM3, 1)} />
                <MetricCard label={t('esgDashboard.costeTotal')} value={fmtEur(totalWaterCost)} />
                <MetricCard label={t('esgDashboard.records')} value={waterRows.length} />
              </div>

              <div className="bg-gray-800/50 border border-gray-700/50 rounded-xl p-4">
                <h3 className="text-sm font-semibold text-[#c8a96e] mb-3">
                  {t('esgDashboard.waterConsumption', { count: waterRows.length })}
                </h3>
                {waterRows.length === 0 ? <EmptyState message={t('esgDashboard.noWater')} /> : (
                  <div className="overflow-auto max-h-[500px]">
                    <table className="w-full text-sm">
                      <thead className="sticky top-0"><tr>
                        <Th>{t('esgDashboard.date')}</Th><Th>{t('esgDashboard.source')}</Th><Th>{t('esgDashboard.area')}</Th><Th>{t('esgDashboard.consumptionM3')}</Th><Th>{t('esgDashboard.costEur')}</Th>
                      </tr></thead>
                      <tbody>
                        {waterRows.map((r, i) => (
                          <tr key={i} className="hover:bg-gray-700/30">
                            <Td>{r.reading_date}</Td><Td>{r.source || '-'}</Td><Td>{r.area || '-'}</Td>
                            <Td>{fmt(r.consumption_m3, 2)}</Td><Td>{fmtEur(r.cost_eur)}</Td>
                          </tr>
                        ))}
                      </tbody>
                    </table>
                  </div>
                )}
              </div>
            </>
          )}
        </div>
      )}

      {/* ═══ RESIDUOS ═══ */}
      {tab === 'residuos' && (
        <div className="space-y-4">
          {(waste.isLoading || wasteSummary.isLoading) ? <LoadingSpinner /> : (
            <>
              <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
                <MetricCard icon={Trash2} label={t('esgDashboard.totalKg')} value={fmt(totalWasteKg, 0)} />
                <MetricCard label={t('esgDashboard.recyclingIncome')} value={fmtEur(totalWasteRevenue)} />
                <MetricCard label={t('esgDashboard.records')} value={wasteRows.length} />
                <MetricCard label={t('esgDashboard.wasteTypes')} value={new Set(wasteRows.map(r => r.waste_type)).size} />
              </div>

              {/* Waste summary */}
              {wasteSumRows.length > 0 && (
                <div className="bg-gray-800/50 border border-gray-700/50 rounded-xl p-4">
                  <h3 className="text-sm font-semibold text-[#c8a96e] mb-3">{t('esgDashboard.wasteSummary')}</h3>
                  <div className="overflow-auto">
                    <table className="w-full text-sm">
                      <thead><tr>
                        {Object.keys(wasteSumRows[0] || {}).map(k => <Th key={k}>{k}</Th>)}
                      </tr></thead>
                      <tbody>
                        {wasteSumRows.map((r, i) => (
                          <tr key={i} className="hover:bg-gray-700/30">
                            {Object.values(r).map((v, j) => (
                              <Td key={j}>{typeof v === 'number' ? fmt(v, 2) : String(v ?? '-')}</Td>
                            ))}
                          </tr>
                        ))}
                      </tbody>
                    </table>
                  </div>
                </div>
              )}

              {/* Waste detail */}
              <div className="bg-gray-800/50 border border-gray-700/50 rounded-xl p-4">
                <h3 className="text-sm font-semibold text-[#c8a96e] mb-3">
                  {t('esgDashboard.wasteRecords', { count: wasteRows.length })}
                </h3>
                {wasteRows.length === 0 ? <EmptyState message={t('esgDashboard.noWaste')} /> : (
                  <div className="overflow-auto max-h-[400px]">
                    <table className="w-full text-sm">
                      <thead className="sticky top-0"><tr>
                        <Th>{t('esgDashboard.date')}</Th><Th>{t('esgDashboard.type')}</Th><Th>{t('esgDashboard.material')}</Th><Th>{t('esgDashboard.weightKg')}</Th>
                        <Th>{t('esgDashboard.destination')}</Th><Th>{t('esgDashboard.recycler')}</Th><Th>{t('esgDashboard.incomeEur')}</Th>
                      </tr></thead>
                      <tbody>
                        {wasteRows.map((r, i) => (
                          <tr key={i} className="hover:bg-gray-700/30">
                            <Td>{r.waste_date}</Td><Td>{r.waste_type}</Td><Td>{r.material_type || '-'}</Td>
                            <Td>{fmt(r.weight_kg, 1)}</Td><Td>{r.destination}</Td>
                            <Td>{r.recycler_name || '-'}</Td><Td>{fmtEur(r.revenue_eur)}</Td>
                          </tr>
                        ))}
                      </tbody>
                    </table>
                  </div>
                )}
              </div>
            </>
          )}
        </div>
      )}

      {/* ═══ PROVEEDORES ESG ═══ */}
      {tab === 'proveedores' && (
        <div className="space-y-4">
          {supplierEsg.isLoading ? <LoadingSpinner /> : (
            <>
              <div className="grid grid-cols-1 sm:grid-cols-3 gap-4">
                <MetricCard icon={Users} label={t('esgDashboard.evaluatedSuppliers')} value={supplierRows.length} />
                <MetricCard label={t('esgDashboard.puntuacionMedia')}
                  value={supplierRows.length > 0
                    ? fmt(supplierRows.reduce((s, r) => s + (r.overall_score || 0), 0) / supplierRows.length, 1)
                    : '-'}
                  sub="/ 100" />
                <MetricCard label={t('esgDashboard.withCertifications')}
                  value={supplierRows.filter(r => r.certifications).length} />
              </div>

              <div className="bg-gray-800/50 border border-gray-700/50 rounded-xl p-4">
                <h3 className="text-sm font-semibold text-[#c8a96e] mb-3">
                  {t('esgDashboard.supplierEsg', { count: supplierRows.length })}
                </h3>
                {supplierRows.length === 0 ? <EmptyState message={t('esgDashboard.noSupplierEsg')} /> : (
                  <div className="overflow-auto max-h-[500px]">
                    <table className="w-full text-sm">
                      <thead className="sticky top-0"><tr>
                        <Th>{t('esgDashboard.supplier')}</Th><Th>{t('esgDashboard.evaluationDate')}</Th><Th>{t('esgDashboard.environmental')}</Th>
                        <Th>{t('esgDashboard.social')}</Th><Th>{t('esgDashboard.governance')}</Th><Th>{t('esgDashboard.overall')}</Th>
                        <Th>{t('esgDashboard.certifications')}</Th><Th>{t('esgDashboard.notes')}</Th>
                      </tr></thead>
                      <tbody>
                        {supplierRows.map((r, i) => (
                          <tr key={i} className="hover:bg-gray-700/30">
                            <Td className="font-medium text-gray-200">{r.supplier_id}</Td>
                            <Td>{r.evaluation_date}</Td>
                            <Td><ScoreBadge score={r.environmental_score} /></Td>
                            <Td><ScoreBadge score={r.social_score} /></Td>
                            <Td><ScoreBadge score={r.governance_score} /></Td>
                            <Td><ScoreBadge score={r.overall_score} /></Td>
                            <Td className="text-xs">{r.certifications || '-'}</Td>
                            <Td className="text-xs text-gray-600 dark:text-gray-300 max-w-[200px] truncate">{r.notes || '-'}</Td>
                          </tr>
                        ))}
                      </tbody>
                    </table>
                  </div>
                )}
              </div>
            </>
          )}
        </div>
      )}

      {/* ═══ SCORECARD ═══ */}
      {tab === 'scorecard' && (
        <div className="space-y-4">
          {(targets.isLoading || scorecard.isLoading) ? <LoadingSpinner /> : (
            <>
              {/* Targets */}
              <div className="bg-gray-800/50 border border-gray-700/50 rounded-xl p-4">
                <h3 className="text-sm font-semibold text-[#c8a96e] mb-3 flex items-center gap-2">
                  <Target size={16} /> {t('esgDashboard.sustainabilityTargets', { count: targetRows.length })}
                </h3>
                {targetRows.length === 0 ? <EmptyState message={t('esgDashboard.noTargets')} /> : (
                  <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
                    {targetRows.map((targetRow, i) => {
                      const baseline = targetRow.baseline_value || 0
                      const target = targetRow.target_value || 0
                      const current = targetRow.current_value ?? baseline
                      const range = baseline - target
                      const pct = range > 0 ? Math.round(((baseline - current) / range) * 100) : 0
                      const achieved = pct >= 100

                      return (
                        <div key={i} className="bg-gray-900/50 border border-gray-700/30 rounded-lg p-4 space-y-2">
                          <div className="flex items-start justify-between">
                            <div>
                              <p className="font-semibold text-sm text-gray-200">{targetRow.kpi_name || targetRow.category || `Objetivo #${targetRow.id}`}</p>
                              {targetRow.description && <p className="text-xs text-gray-600 dark:text-gray-300 mt-0.5">{targetRow.description}</p>}
                            </div>
                            {achieved
                              ? <CheckCircle2 size={18} className="text-green-400 shrink-0" />
                              : <span className="text-xs text-gray-600 dark:text-gray-300">{pct}%</span>}
                          </div>
                          <ProgressBar pct={pct} color={achieved ? 'bg-green-500' : pct > 50 ? 'bg-[#c8a96e]' : 'bg-red-500'} />
                          <div className="flex justify-between text-xs text-gray-600 dark:text-gray-300">
                            <span>{t('esgDashboard.baseline')}: {fmt(baseline)}{targetRow.unit ? ` ${targetRow.unit}` : ''}</span>
                            <span>{t('esgDashboard.actual')}: {fmt(current)}</span>
                            <span>{t('esgDashboard.target')}: {fmt(target)}</span>
                          </div>
                          {targetRow.target_year && <p className="text-[10px] text-gray-600">{t('esgDashboard.targetYear')}: {targetRow.target_year}</p>}
                        </div>
                      )
                    })}
                  </div>
                )}
              </div>

              {/* Scorecard view */}
              {scorecardRows.length > 0 && (
                <div className="bg-gray-800/50 border border-gray-700/50 rounded-xl p-4">
                  <h3 className="text-sm font-semibold text-[#c8a96e] mb-3">{t('esgDashboard.esgScorecard')}</h3>
                  <div className="overflow-auto">
                    <table className="w-full text-sm">
                      <thead><tr>
                        {Object.keys(scorecardRows[0]).map(k => <Th key={k}>{k}</Th>)}
                      </tr></thead>
                      <tbody>
                        {scorecardRows.map((r, i) => (
                          <tr key={i} className="hover:bg-gray-700/30">
                            {Object.values(r).map((v, j) => (
                              <Td key={j}>{typeof v === 'number' ? fmt(v, 2) : String(v ?? '-')}</Td>
                            ))}
                          </tr>
                        ))}
                      </tbody>
                    </table>
                  </div>
                </div>
              )}
            </>
          )}
        </div>
      )}
    </div>
  )
}
