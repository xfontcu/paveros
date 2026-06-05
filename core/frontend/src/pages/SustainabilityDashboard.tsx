/**
 * SustainabilityDashboard — PaverBD (M37)
 * Panel de huella de carbono, consumo energetico y residuos.
 */
import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useQuery } from '@tanstack/react-query'
import { sustainabilityApi } from '../services/api'
import type { CarbonMonthlySummary, CarbonShift, CarbonTarget, ConsumptionRecord, WasteRecord } from '../services/types'
import { Leaf, BarChart3, Zap, Trash2, Target, TrendingDown } from 'lucide-react'

type Tab = 'dashboard' | 'shifts' | 'targets' | 'consumption' | 'waste'

export default function SustainabilityDashboard() {
  const { t } = useTranslation()
  const [tab, setTab] = useState<Tab>('dashboard')

  const tabs: { key: Tab; label: string; icon: typeof Leaf }[] = [
    { key: 'dashboard', label: t('sustainabilityDashboard.co2Monthly'), icon: BarChart3 },
    { key: 'shifts', label: t('sustainabilityDashboard.byShift'), icon: Zap },
    { key: 'targets', label: t('sustainabilityDashboard.targets'), icon: Target },
    { key: 'consumption', label: t('sustainabilityDashboard.consumption'), icon: Zap },
    { key: 'waste', label: t('sustainabilityDashboard.waste'), icon: Trash2 },
  ]

  return (
    <div className="space-y-6">
      <div className="flex items-center gap-3">
        <Leaf className="text-green-600" size={28} />
        <div>
          <h1 className="text-2xl font-bold text-gray-900">{t('sustainability.title')}</h1>
          <p className="text-sm text-gray-600 dark:text-gray-300">{t('sustainability.subtitle')}</p>
        </div>
      </div>

      {/* Tabs */}
      <div className="border-b border-gray-200">
        <nav className="flex gap-6">
          {tabs.map(tb => (
            <button key={tb.key} onClick={() => setTab(tb.key)}
              className={`flex items-center gap-2 pb-3 border-b-2 text-sm font-medium transition-colors ${
                tab === tb.key ? 'border-green-600 text-green-700' : 'border-transparent text-gray-600 dark:text-gray-300 hover:text-gray-700'
              }`}>
              <tb.icon size={16} />
              {tb.label}
            </button>
          ))}
        </nav>
      </div>

      {tab === 'dashboard' && <CarbonDashboard />}
      {tab === 'shifts' && <CarbonShifts />}
      {tab === 'targets' && <CarbonTargets />}
      {tab === 'consumption' && <Consumption />}
      {tab === 'waste' && <Waste />}
    </div>
  )
}

function CarbonDashboard() {
  const { t } = useTranslation()
  const { data, isLoading } = useQuery({ queryKey: ['carbon-dashboard'], queryFn: () => sustainabilityApi.carbonDashboard() })
  const rows: CarbonMonthlySummary[] = data?.monthly_summary || []

  if (isLoading) return <LoadingSkeleton />

  const totalCO2 = rows.reduce((s, r) => s + (r.total_co2_kg || 0), 0)
  const totalKwh = rows.reduce((s, r) => s + (r.total_energy_kwh || 0), 0)
  const avgPerPiece = rows.length > 0
    ? rows.reduce((s, r) => s + (r.avg_co2_per_piece || 0), 0) / rows.length
    : 0

  return (
    <div className="space-y-6">
      {/* KPI Cards */}
      <div className="grid grid-cols-1 md:grid-cols-4 gap-4">
        <KpiCard label={t('sustainabilityDashboard.co2Total')} value={`${(totalCO2 / 1000).toFixed(1)} t`} icon={<Leaf size={20} className="text-green-500" />} color="green" />
        <KpiCard label={t('sustainabilityDashboard.energiaTotal')} value={`${(totalKwh / 1000).toFixed(0)} MWh`} icon={<Zap size={20} className="text-amber-500" />} color="amber" />
        <KpiCard label={t('sustainabilityDashboard.co2PerPieceAvg')} value={`${avgPerPiece.toFixed(4)} kg`} icon={<TrendingDown size={20} className="text-blue-500" />} color="blue" />
        <KpiCard label={t('sustainabilityDashboard.monthsRecorded')} value={String(rows.length)} icon={<BarChart3 size={20} className="text-purple-500" />} color="purple" />
      </div>

      {/* Monthly Table */}
      <div className="bg-white rounded-xl border border-gray-200 overflow-hidden">
        <div className="px-6 py-4 border-b bg-gray-50">
          <h2 className="font-semibold text-gray-800">{t('sustainabilityDashboard.monthlyCarbonSummary')}</h2>
        </div>
        <div className="overflow-x-auto">
          <table className="w-full text-sm">
            <thead className="bg-gray-50 text-gray-600 text-xs uppercase">
              <tr>
                <th className="px-4 py-3 text-left">{t('sustainabilityDashboard.period')}</th>
                <th className="px-4 py-3 text-right">{t('sustainabilityDashboard.energy')}</th>
                <th className="px-4 py-3 text-right">{t('sustainabilityDashboard.co2')}</th>
                <th className="px-4 py-3 text-right">{t('sustainabilityDashboard.co2PerPiece')}</th>
                <th className="px-4 py-3 text-right">{t('sustainabilityDashboard.strokes')}</th>
                <th className="px-4 py-3 text-right">{t('sustainabilityDashboard.goodParts')}</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-gray-100">
              {rows.map((r, i) => (
                <tr key={i} className="hover:bg-gray-50">
                  <td className="px-4 py-3 font-medium">{r.year}-{String(r.month).padStart(2, '0')}</td>
                  <td className="px-4 py-3 text-right font-mono">{r.total_energy_kwh?.toLocaleString() || 0}</td>
                  <td className="px-4 py-3 text-right font-mono text-green-700 font-semibold">{r.total_co2_kg?.toFixed(1) || 0}</td>
                  <td className="px-4 py-3 text-right font-mono">{r.avg_co2_per_piece?.toFixed(4) || '-'}</td>
                  <td className="px-4 py-3 text-right font-mono">{r.total_strokes?.toLocaleString() || 0}</td>
                  <td className="px-4 py-3 text-right font-mono">{r.total_good_parts?.toLocaleString() || 0}</td>
                </tr>
              ))}
              {rows.length === 0 && (
                <tr><td colSpan={6} className="px-4 py-8 text-center text-gray-500 dark:text-gray-400">{t('sustainabilityDashboard.noData')}</td></tr>
              )}
            </tbody>
          </table>
        </div>
      </div>
    </div>
  )
}

function CarbonShifts() {
  const { t } = useTranslation()
  const { data, isLoading } = useQuery({ queryKey: ['carbon-shifts'], queryFn: () => sustainabilityApi.carbonShifts() })
  const shifts: CarbonShift[] = data?.shifts || []

  if (isLoading) return <LoadingSkeleton />

  return (
    <div className="bg-white rounded-xl border border-gray-200 overflow-hidden">
      <div className="px-6 py-4 border-b bg-gray-50">
        <h2 className="font-semibold text-gray-800">{t('sustainabilityDashboard.carbonFootprintByShift', `Huella de Carbono por Turno (${shifts.length})`)}</h2>
      </div>
      <div className="overflow-x-auto">
        <table className="w-full text-sm">
          <thead className="bg-gray-50 text-gray-600 text-xs uppercase">
            <tr>
              <th className="px-4 py-3 text-left">{t('sustainabilityDashboard.machine')}</th>
              <th className="px-4 py-3 text-left">{t('sustainabilityDashboard.date')}</th>
              <th className="px-4 py-3 text-center">{t('sustainabilityDashboard.shift')}</th>
              <th className="px-4 py-3 text-right">{t('sustainabilityDashboard.kwhUnit')}</th>
              <th className="px-4 py-3 text-right">{t('sustainabilityDashboard.co2')}</th>
              <th className="px-4 py-3 text-right">{t('sustainabilityDashboard.co2PerPiece')}</th>
              <th className="px-4 py-3 text-right">{t('sustainabilityDashboard.strokes')}</th>
              <th className="px-4 py-3 text-right">{t('sustainabilityDashboard.oee')}</th>
            </tr>
          </thead>
          <tbody className="divide-y divide-gray-100">
            {shifts.map(s => (
              <tr key={s.shift_id} className="hover:bg-gray-50">
                <td className="px-4 py-3">
                  <div className="font-medium">{s.machine_name}</div>
                  <div className="text-xs text-gray-500 dark:text-gray-400">{s.machine_code}</div>
                </td>
                <td className="px-4 py-3">{s.shift_date}</td>
                <td className="px-4 py-3 text-center">
                  <span className="px-2 py-0.5 bg-gray-100 rounded-full text-xs">{s.shift_number}</span>
                </td>
                <td className="px-4 py-3 text-right font-mono">{s.energy_kwh?.toFixed(1)}</td>
                <td className="px-4 py-3 text-right font-mono text-green-700 font-semibold">{s.co2_kg?.toFixed(2)}</td>
                <td className="px-4 py-3 text-right font-mono text-xs">{s.co2_per_piece_kg?.toFixed(4)}</td>
                <td className="px-4 py-3 text-right font-mono">{s.total_strokes?.toLocaleString()}</td>
                <td className="px-4 py-3 text-right">
                  <span className={`font-semibold ${(s.oee_pct || 0) >= 85 ? 'text-green-600' : (s.oee_pct || 0) >= 60 ? 'text-amber-600' : 'text-red-600'}`}>
                    {s.oee_pct?.toFixed(1)}%
                  </span>
                </td>
              </tr>
            ))}
            {shifts.length === 0 && (
              <tr><td colSpan={8} className="px-4 py-8 text-center text-gray-500 dark:text-gray-400">{t('sustainabilityDashboard.noShifts')}</td></tr>
            )}
          </tbody>
        </table>
      </div>
    </div>
  )
}

function CarbonTargets() {
  const { t } = useTranslation()
  const { data, isLoading } = useQuery({ queryKey: ['carbon-targets'], queryFn: sustainabilityApi.carbonTargets })
  const targets: CarbonTarget[] = data?.targets || []

  if (isLoading) return <LoadingSkeleton />

  return (
    <div className="space-y-4">
      <h2 className="font-semibold text-gray-800">{t('sustainabilityDashboard.carbonReductionTargets', `Metas de Reducción de Carbono (${targets.length})`)}</h2>
      <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
        {targets.map(tgt => (
          <div key={tgt.id} className="bg-white rounded-xl border border-gray-200 p-5">
            <div className="flex justify-between items-start mb-4">
              <div>
                <h3 className="font-semibold text-lg">{tgt.target_year}{tgt.target_quarter ? ` Q${tgt.target_quarter}` : ''}</h3>
                <p className="text-xs text-gray-600 dark:text-gray-300">{t('sustainabilityDashboard.baseline')}: {tgt.baseline_year}</p>
              </div>
              <span className={`px-2 py-0.5 rounded-full text-xs font-medium ${
                tgt.status === 'achieved' ? 'bg-green-50 text-green-700' :
                tgt.status === 'on_track' ? 'bg-blue-50 text-blue-700' :
                'bg-gray-100 text-gray-600'
              }`}>{tgt.status}</span>
            </div>
            <div className="grid grid-cols-3 gap-3">
              <div className="text-center bg-green-50 rounded-lg py-3">
                <div className="text-xl font-bold text-green-700">{tgt.target_co2_tons}</div>
                <div className="text-[10px] text-green-600 uppercase">{t('sustainabilityDashboard.co2Target')}</div>
              </div>
              <div className="text-center bg-amber-50 rounded-lg py-3">
                <div className="text-xl font-bold text-amber-700">{tgt.reduction_pct}%</div>
                <div className="text-[10px] text-amber-600 uppercase">{t('sustainabilityDashboard.reduction')}</div>
              </div>
              <div className="text-center bg-blue-50 rounded-lg py-3">
                <div className="text-xl font-bold text-blue-700">{tgt.target_kwh ? `${(tgt.target_kwh / 1000).toFixed(0)}k` : '-'}</div>
                <div className="text-[10px] text-blue-600 uppercase">{t('sustainabilityDashboard.kwhTarget')}</div>
              </div>
            </div>
          </div>
        ))}
        {targets.length === 0 && (
          <div className="col-span-2 bg-white rounded-xl border border-gray-200 p-8 text-center text-gray-500 dark:text-gray-400">
            {t('sustainabilityDashboard.noTargets')}
          </div>
        )}
      </div>
    </div>
  )
}

function Consumption() {
  const { t } = useTranslation()
  const { data, isLoading } = useQuery({ queryKey: ['consumption'], queryFn: () => sustainabilityApi.consumption() })
  const records: ConsumptionRecord[] = data?.consumption || []

  if (isLoading) return <LoadingSkeleton />

  return (
    <div className="bg-white rounded-xl border border-gray-200 overflow-hidden">
      <div className="px-6 py-4 border-b bg-gray-50">
        <h2 className="font-semibold text-gray-800">{t('sustainabilityDashboard.energyConsumption', `Consumo Energético (${records.length})`)}</h2>
      </div>
      <div className="overflow-x-auto">
        <table className="w-full text-sm">
          <thead className="bg-gray-50 text-gray-600 text-xs uppercase">
            <tr>
              <th className="px-4 py-3 text-left">{t('sustainabilityDashboard.period')}</th>
              <th className="px-4 py-3 text-left">{t('sustainabilityDashboard.factor')}</th>
              <th className="px-4 py-3 text-left">{t('sustainabilityDashboard.category')}</th>
              <th className="px-4 py-3 text-right">{t('sustainabilityDashboard.quantity')}</th>
              <th className="px-4 py-3 text-left">{t('sustainabilityDashboard.unit')}</th>
              <th className="px-4 py-3 text-right">{t('sustainabilityDashboard.co2')}</th>
              <th className="px-4 py-3 text-right">{t('sustainabilityDashboard.cost')}</th>
            </tr>
          </thead>
          <tbody className="divide-y divide-gray-100">
            {records.map(r => (
              <tr key={r.id} className="hover:bg-gray-50">
                <td className="px-4 py-3">{r.period_month}</td>
                <td className="px-4 py-3 font-medium">{r.factor_name}</td>
                <td className="px-4 py-3">
                  <span className="px-2 py-0.5 rounded-full text-xs bg-blue-50 text-blue-700">{r.category}</span>
                </td>
                <td className="px-4 py-3 text-right font-mono">{r.quantity_consumed?.toLocaleString()}</td>
                <td className="px-4 py-3 text-gray-600 dark:text-gray-300">{r.unit}</td>
                <td className="px-4 py-3 text-right font-mono text-green-700">{r.co2_kg_calculated?.toFixed(1)}</td>
                <td className="px-4 py-3 text-right font-mono">{r.cost_eur != null ? `${r.cost_eur.toFixed(2)}` : '-'}</td>
              </tr>
            ))}
            {records.length === 0 && (
              <tr><td colSpan={7} className="px-4 py-8 text-center text-gray-500 dark:text-gray-400">{t('sustainabilityDashboard.noConsumption')}</td></tr>
            )}
          </tbody>
        </table>
      </div>
    </div>
  )
}

function Waste() {
  const { t } = useTranslation()
  const { data, isLoading } = useQuery({ queryKey: ['waste'], queryFn: sustainabilityApi.waste })
  const records: WasteRecord[] = data?.waste || []

  if (isLoading) return <LoadingSkeleton />

  return (
    <div className="bg-white rounded-xl border border-gray-200 overflow-hidden">
      <div className="px-6 py-4 border-b bg-gray-50">
        <h2 className="font-semibold text-gray-800">{t('sustainabilityDashboard.wasteRecycling', `Residuos y Reciclaje (${records.length})`)}</h2>
      </div>
      <div className="overflow-x-auto">
        <table className="w-full text-sm">
          <thead className="bg-gray-50 text-gray-600 text-xs uppercase">
            <tr>
              <th className="px-4 py-3 text-left">{t('sustainabilityDashboard.date')}</th>
              <th className="px-4 py-3 text-left">{t('sustainabilityDashboard.type')}</th>
              <th className="px-4 py-3 text-left">{t('sustainabilityDashboard.material')}</th>
              <th className="px-4 py-3 text-right">{t('sustainabilityDashboard.weight')}</th>
              <th className="px-4 py-3 text-left">{t('sustainabilityDashboard.destination')}</th>
              <th className="px-4 py-3 text-left">{t('sustainabilityDashboard.recycler')}</th>
              <th className="px-4 py-3 text-right">{t('sustainabilityDashboard.revenue')}</th>
            </tr>
          </thead>
          <tbody className="divide-y divide-gray-100">
            {records.map(r => (
              <tr key={r.id} className="hover:bg-gray-50">
                <td className="px-4 py-3">{r.waste_date}</td>
                <td className="px-4 py-3">
                  <span className={`px-2 py-0.5 rounded text-xs ${
                    r.waste_type === 'hazardous' ? 'bg-red-50 text-red-700' : 'bg-green-50 text-green-700'
                  }`}>{r.waste_type}</span>
                </td>
                <td className="px-4 py-3 font-medium">{r.material_type}</td>
                <td className="px-4 py-3 text-right font-mono">{r.weight_kg?.toLocaleString()}</td>
                <td className="px-4 py-3 text-gray-600">{r.destination}</td>
                <td className="px-4 py-3 text-gray-600">{r.recycler_name || '-'}</td>
                <td className="px-4 py-3 text-right font-mono text-green-600">
                  {r.revenue_eur != null ? `${r.revenue_eur.toFixed(2)}` : '-'}
                </td>
              </tr>
            ))}
            {records.length === 0 && (
              <tr><td colSpan={7} className="px-4 py-8 text-center text-gray-500 dark:text-gray-400">{t('sustainabilityDashboard.noWaste')}</td></tr>
            )}
          </tbody>
        </table>
      </div>
    </div>
  )
}

function KpiCard({ label, value, icon }: { label: string; value: string; icon: React.ReactNode; color?: string }) {
  return (
    <div className="bg-white rounded-xl border border-gray-200 p-5">
      <div className="flex items-center gap-3 mb-2">
        {icon}
        <span className="text-xs text-gray-600 dark:text-gray-300 uppercase tracking-wide">{label}</span>
      </div>
      <div className="text-2xl font-bold text-gray-900">{value}</div>
    </div>
  )
}

function LoadingSkeleton() {
  return (
    <div className="space-y-3">
      {[1, 2, 3].map(i => (
        <div key={i} className="bg-white rounded-xl border border-gray-200 p-6 animate-pulse">
          <div className="h-4 bg-gray-200 rounded w-1/3 mb-3" />
          <div className="h-3 bg-gray-100 rounded w-2/3" />
        </div>
      ))}
    </div>
  )
}
