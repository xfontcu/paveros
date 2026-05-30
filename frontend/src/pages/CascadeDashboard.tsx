/**
 * CascadeDashboard - PaverBD
 * Main page showing the cascade document system overview.
 * Tabs per level: OT Mecanizado | Mantenimiento | Ingeniería | Producción | Calidad | Comercial
 */
import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useQuery } from '@tanstack/react-query'
import { useNavigate } from 'react-router-dom'
import {
  GitBranch, Wrench, Settings, Factory, ShieldCheck, Briefcase,
  FileText, Clock, Shield, CheckCircle2, Loader2, AlertTriangle,
  ArrowRight,
} from 'lucide-react'
import { cascadeApi } from '../services/api'

type CascadeSummary = {
  total_documents: number
  pending_approvals: number
  gates_pending: number
  chains_active: number
  levels: CascadeLevel[]
}

type CascadeLevel = {
  level: number
  level_name: string
  chains: CascadeChainSummary[]
  total_chains: number
  total_docs: number
  completed_docs: number
}

type CascadeChainSummary = {
  entity_type: string
  entity_id: string
  entity_label: string
  total_docs: number
  completed_docs: number
  gates_total: number
  gates_passed: number
  status: string
  last_activity: string
}

type TabLevel = {
  key: number
  label: string
  icon: typeof Wrench
}

const TABS: TabLevel[] = [
  { key: 0, label: 'OT Mecanizado', icon: Wrench },
  { key: 1, label: 'Mantenimiento', icon: Settings },
  { key: 2, label: 'Ingeniería', icon: GitBranch },
  { key: 3, label: 'Producción', icon: Factory },
  { key: 4, label: 'Calidad', icon: ShieldCheck },
  { key: 5, label: 'Comercial', icon: Briefcase },
]

function SummaryCard({ icon, label, value, accent }: { icon: React.ReactNode; label: string; value: number; accent?: boolean }) {
  return (
    <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-4">
      <div className="flex items-center gap-2 mb-1">
        {icon}
        <span className="text-xs text-gray-600 dark:text-gray-300">{label}</span>
      </div>
      <p className={`text-2xl font-bold ${accent ? 'text-[#c8a96e]' : 'text-gray-200'}`}>{value}</p>
    </div>
  )
}

function ChainRow({ chain, onNavigate }: { chain: CascadeChainSummary; onNavigate: () => void }) {
  const { t } = useTranslation()
  const pctDocs = chain.total_docs > 0 ? Math.round((chain.completed_docs / chain.total_docs) * 100) : 0
  const pctGates = chain.gates_total > 0 ? Math.round((chain.gates_passed / chain.gates_total) * 100) : 0
  const isComplete = pctDocs === 100 && pctGates === 100

  return (
    <div
      className="flex items-center gap-4 px-4 py-3 bg-gray-800/30 rounded-lg border border-gray-700/40 hover:bg-gray-700/30 transition-colors cursor-pointer"
      onClick={onNavigate}
    >
      {/* Entity info */}
      <div className="flex-1 min-w-0">
        <div className="flex items-center gap-2">
          <span className="text-xs font-medium px-1.5 py-0.5 rounded bg-gray-700 text-gray-500 dark:text-gray-400 uppercase">
            {chain.entity_type}
          </span>
          <span className="text-sm font-semibold text-gray-200 truncate">{chain.entity_label}</span>
        </div>
        {chain.last_activity && (
          <p className="text-[10px] text-gray-600 dark:text-gray-300 mt-0.5">
            Última actividad: {new Date(chain.last_activity).toLocaleDateString('es-ES')}
          </p>
        )}
      </div>

      {/* Doc progress */}
      <div className="w-32">
        <div className="flex justify-between text-[10px] mb-0.5">
          <span className="text-gray-600 dark:text-gray-300">{t('cascadeDashboard.docsLabel')}</span>
          <span className="text-gray-500 dark:text-gray-400">{chain.completed_docs}/{chain.total_docs}</span>
        </div>
        <div className="h-1 bg-gray-700 rounded-full overflow-hidden">
          <div className="h-full bg-blue-500 rounded-full" style={{ width: `${pctDocs}%` }} />
        </div>
      </div>

      {/* Gate progress */}
      <div className="w-32">
        <div className="flex justify-between text-[10px] mb-0.5">
          <span className="text-gray-600 dark:text-gray-300">{t('cascadeDashboard.gatesLabel')}</span>
          <span className="text-gray-500 dark:text-gray-400">{chain.gates_passed}/{chain.gates_total}</span>
        </div>
        <div className="h-1 bg-gray-700 rounded-full overflow-hidden">
          <div
            className={`h-full rounded-full ${pctGates === 100 ? 'bg-green-500' : pctGates > 0 ? 'bg-yellow-500' : 'bg-gray-600'}`}
            style={{ width: `${pctGates}%` }}
          />
        </div>
      </div>

      {/* Status */}
      <div className="flex items-center gap-2">
        {isComplete ? (
          <CheckCircle2 size={14} className="text-green-400" />
        ) : chain.status === 'blocked' ? (
          <AlertTriangle size={14} className="text-red-400" />
        ) : (
          <Clock size={14} className="text-yellow-400" />
        )}
        <ArrowRight size={14} className="text-gray-600" />
      </div>
    </div>
  )
}

function getEntityPath(entityType: string, entityId: string): string {
  switch (entityType) {
    case 'wo': return `/work-orders/${entityId}`
    case 'of': return `/manufacturing-orders/${entityId}`
    case 'die': return `/dies/${entityId}`
    case 'po': return `/production/orders/${entityId}`
    default: return '#'
  }
}

export default function CascadeDashboard() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const [activeLevel, setActiveLevel] = useState(0)

  const { data, isLoading } = useQuery<CascadeSummary>({
    queryKey: ['cascade-dashboard', activeLevel],
    queryFn: () => cascadeApi.getDashboard({ level: activeLevel }),
  })

  if (isLoading && !data) {
    return (
      <div className="flex items-center justify-center py-16">
        <Loader2 className="animate-spin text-[#c8a96e]" size={32} />
      </div>
    )
  }

  const summary = data
  const currentLevel = summary?.levels?.find(l => l.level === activeLevel)
  const chains = currentLevel?.chains || []

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex items-center gap-3">
        <GitBranch className="text-[#c8a96e]" size={24} />
        <div>
          <h1 className="text-2xl font-bold text-gray-100">{t('cascadeDashboard.title')}</h1>
          <p className="text-sm text-gray-600 dark:text-gray-300">{t('cascadeDashboard.subtitle')}</p>
        </div>
      </div>

      {/* Summary cards */}
      <div className="grid grid-cols-2 md:grid-cols-4 gap-4">
        <SummaryCard
          icon={<FileText size={14} className="text-blue-400" />}
          label={t('cascadeDashboard.totalDocumentos')}
          value={summary?.total_documents ?? 0}
        />
        <SummaryCard
          icon={<Clock size={14} className="text-yellow-400" />}
          label={t('cascadeDashboard.pendientesAprobacion')}
          value={summary?.pending_approvals ?? 0}
          accent
        />
        <SummaryCard
          icon={<Shield size={14} className="text-orange-400" />}
          label={t('cascadeDashboard.pendingGates')}
          value={summary?.gates_pending ?? 0}
        />
        <SummaryCard
          icon={<GitBranch size={14} className="text-green-400" />}
          label={t('cascadeDashboard.activeChains')}
          value={summary?.chains_active ?? 0}
        />
      </div>

      {/* Level tabs */}
      <div className="flex gap-1 bg-gray-800/50 p-1 rounded-lg overflow-x-auto border border-gray-700/50">
        {TABS.map(t => {
          const Icon = t.icon
          const levelData = summary?.levels?.find(l => l.level === t.key)
          return (
            <button
              key={t.key}
              onClick={() => setActiveLevel(t.key)}
              className={`flex items-center gap-1.5 px-4 py-2 rounded-md text-sm font-medium transition-colors whitespace-nowrap ${
                activeLevel === t.key
                  ? 'bg-gray-700 text-[#c8a96e] shadow-sm'
                  : 'text-gray-600 dark:text-gray-300 hover:text-gray-300'
              }`}
            >
              <Icon size={14} />
              {t.label}
              {levelData && levelData.total_chains > 0 && (
                <span className="ml-1 text-[10px] px-1.5 py-0.5 rounded-full bg-gray-600 text-gray-300">
                  {levelData.total_chains}
                </span>
              )}
            </button>
          )
        })}
      </div>

      {/* Level summary */}
      {currentLevel && (
        <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-4">
          <div className="flex items-center justify-between mb-2">
            <h2 className="text-sm font-semibold text-gray-300">
              Nivel {currentLevel.level}: {currentLevel.level_name}
            </h2>
            <span className="text-xs text-gray-600 dark:text-gray-300">
              {currentLevel.completed_docs}/{currentLevel.total_docs} docs completados
            </span>
          </div>
          <div className="h-1.5 bg-gray-700 rounded-full overflow-hidden">
            <div
              className="h-full bg-[#c8a96e] rounded-full transition-all duration-500"
              style={{
                width: currentLevel.total_docs > 0
                  ? `${Math.round((currentLevel.completed_docs / currentLevel.total_docs) * 100)}%`
                  : '0%'
              }}
            />
          </div>
        </div>
      )}

      {/* Chains list */}
      <div className="space-y-2">
        {chains.length === 0 ? (
          <div className="bg-gray-800/50 rounded-xl border border-gray-700/50 p-8 text-center">
            <GitBranch size={40} className="mx-auto mb-3 text-gray-600" />
            <p className="text-gray-600 dark:text-gray-300 text-sm">{t('cascadeDashboard.empty')}</p>
          </div>
        ) : (
          chains.map(chain => (
            <ChainRow
              key={`${chain.entity_type}-${chain.entity_id}`}
              chain={chain}
              onNavigate={() => navigate(getEntityPath(chain.entity_type, chain.entity_id))}
            />
          ))
        )}
      </div>
    </div>
  )
}
