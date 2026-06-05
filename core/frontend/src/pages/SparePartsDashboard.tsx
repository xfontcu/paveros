/**
 * SparePartsDashboard — Migration 117
 * V6.4 Smart-Coding + Live Cost per Physical Unit.
 * Spare Parts Management: inventory, movements, stock alerts, locations.
 *
 * PaverOS extension: CategoryTabsRoot añadido como wrapper externo (ADR-004 §2).
 * Modificación mínima — 0 líneas eliminadas, solo wrapping.
 *
 * V1 Defense-in-depth: company_id filter applied on all arrays (2026-05-22).
 */
import { useState, useEffect, useCallback, useMemo } from 'react'
import CategoryTabsRoot from '../components/dashboard-paveros/CategoryTabsRoot'
import { useNavigate } from 'react-router-dom'
import { normalizeApiList } from '../utils/normalizeApiList'
import { useTranslation } from 'react-i18next'
import { logger } from '../utils/logger'
import {
  Package, AlertTriangle, ArrowRightLeft, Warehouse, TrendingDown,
  Search, RefreshCw, ChevronRight, BarChart3, Euro, Upload, Download,
} from 'lucide-react'
import api, { getErrorMessage } from '../services/api'
import { EmptyDropdownNotice } from '../components/ui/EmptyDropdownNotice'
import EntityLink from '../components/ui/EntityLink'
import SectionErrorBoundary from '../components/ui/SectionErrorBoundary'
import TutorialTooltip from '../components/TutorialTooltip'
import { useAuth } from '../contexts/AuthContext'

// ── Interfaces fuertes — V1 defense-in-depth (elimina `any`) ─────────────────

interface SparePartItem {
  id: string
  company_id?: number
  spare_code?: string
  v64_code?: string
  component_def_id?: string
  die_id?: string
  position_in_die?: string
  position_code?: string
  revision_code?: string
  die_number_v64?: string
  lot_number?: string
  component_category?: string
  comp_cat?: string
  part_type?: string
  material_spec?: string
  hardness_spec?: string
  hardness_hrc?: number
  coating?: string
  units_per_die?: number
  weight_kg?: number
  max_strokes?: number
  max_strokes_before_sharpening?: number
  max_sharpenings?: number
  current_strokes?: number
  strokes_since_sharpening?: number
  sharpening_count?: number
  life_remaining_pct?: number | null
  status: string
  location_id?: string
  mounted_die_id?: string
  mounted_machine_id?: string
  fabrication_cost_eur?: number | null
  purchase_cost_eur?: number | null
  total_sharpening_cost_eur?: number | null
  replacement_value_eur?: number | null
  cost_total_live_eur?: number | null
  grinding_offset_mm?: number | null
  current_length_mm?: number | null
  original_length_mm?: number | null
  dimensional_status?: string
  manufacturer_type?: string
  cost_downtime_eur?: number | null
  amortization_pct?: number | null
  replacement_value_current_eur?: number | null
  fabricated_at?: string
  last_sharpened_at?: string
  last_mounted_at?: string
  created_at?: string
  component_name?: string
  wear_class?: string
  die_number?: string
  die_name?: string
  location_code?: string
  // WarehouseView extras
  die_number_v64_alias?: string
  min_stock?: number
}

interface SparePartMovement {
  id: string
  company_id?: number
  spare_id?: string
  movement_type: string
  from_status?: string
  to_status?: string
  from_location_id?: string
  to_location_id?: string
  quantity?: number
  die_id?: string
  reason?: string
  performed_by?: string
  moved_at?: string
  is_active?: number
  spare_code?: string
  v64_code?: string
  component_name?: string
  component_category?: string
  die_number?: string
  from_location?: string
  to_location?: string
}

interface SparePartAlert {
  company_id?: number
  alert_type?: string
  severity: string
  message?: string
  die_name?: string
  component_name?: string
  spare_part_id?: string
  current_qty?: number
  min_qty?: number
}

interface CannibalismItem {
  id: string
  company_id?: number
  source_die_id?: string
  source_die_number?: string
  source_die_desc?: string
  source_position?: string
  source_spare_id?: string
  target_die_id?: string
  target_die_number?: string
  target_die_desc?: string
  target_position?: string
  reason?: string
  urgency?: string
  authorized_by?: string
  authorized_by_name?: string
  source_die_status_before?: string
  source_die_impact?: string
  estimated_replacement_date?: string
  replacement_wo_id?: string
  resolved?: boolean | number
  resolved_at?: string
  resolved_by?: string
  resolution_notes?: string
  performed_by?: string
  performed_by_name?: string
  performed_at?: string
  created_at?: string
  days_open?: number
}

interface DieOption {
  id: string
  company_id?: number
  die_number?: string
  description?: string
  name?: string
}

interface DashboardKpis {
  total_items?: number | null
  available_items?: number | null
  below_minimum_count?: number | null
  critical_alerts?: number | null
  warning_alerts?: number | null
  total_alerts?: number | null
  total_value_eur?: number | null
  total_live_cost_eur?: number | null
  movements_today?: number | null
  status_distribution?: Array<{ status: string; cnt: number }>
}

/** Componentes extraídos de un WKF (forma diferente a SparePartItem de inventario) */
interface WkfComponent {
  component_def_id?: string
  position_code?: string
  component_category?: string
  category?: string
  material?: string
  hardness?: string
  coating?: string
  weight?: number
  mass?: number
  max_strokes?: number
  max_strokes_sharpening?: number
  max_sharpenings?: number
  quantity?: number
  fabrication_cost?: number
}

interface ImportResult {
  error?: string
  components_found?: number
  created?: number
  skipped?: number
  message?: string
  components?: WkfComponent[]
}

// Legacy alias eliminado: `type R = Record<string, any>` reemplazado por interfaces fuertes

const STATUS_COLORS: Record<string, string> = {
  disponible: 'bg-green-500/20 text-green-300',
  pendiente_calidad: 'bg-amber-500/20 text-amber-300',
  en_afilado: 'bg-yellow-500/20 text-yellow-300',
  en_reparacion: 'bg-orange-500/20 text-orange-300',
  en_subcontratacion: 'bg-purple-500/20 text-purple-300',
  en_metrologia: 'bg-cyan-500/20 text-cyan-300',
  cuarentena: 'bg-red-500/20 text-red-300',
  chatarra: 'bg-gray-500/20 text-gray-400',
}

const STATUS_LABELS: Record<string, string> = {
  disponible: 'Disponible',
  pendiente_calidad: 'Pend. Calidad',
  en_afilado: 'En afilado',
  en_reparacion: 'En reparacion',
  en_subcontratacion: 'Subcontrata',
  en_metrologia: 'Metrologia',
  cuarentena: 'Cuarentena',
  chatarra: 'Chatarra',
}

// A7: Status icons for visual clarity
const STATUS_ICONS: Record<string, string> = {
  disponible: '●',
  pendiente_calidad: '◐',
  en_afilado: '◆',
  en_reparacion: '▲',
  en_subcontratacion: '◇',
  en_metrologia: '◈',
  cuarentena: '✕',
  chatarra: '○',
}

// A1: Wear class badge styles
const WEAR_CLASS_STYLES: Record<string, string> = {
  A: 'bg-red-500/20 text-red-300 border-red-500/30',
  B: 'bg-yellow-500/20 text-yellow-300 border-yellow-500/30',
  C: 'bg-gray-500/20 text-gray-400 border-gray-500/30',
}
// Wear class labels used inline in badge tooltips

const CATEGORY_LABELS: Record<string, string> = {
  punch: 'Punzon',
  cutting_edge: 'Corte',
  die: 'Matriz',
  stripper: 'Pisador',
  ejector: 'Expulsor',
  spring: 'Muelle',
  guide: 'Guia',
  lift_pin: 'Elevador',
  holder: 'Portapunzon',
}

function SpBadge({ text, className }: { text: string; className: string }) {
  return (
    <span className={`px-2 py-0.5 rounded-full text-xs font-medium ${className}`}>
      {text}
    </span>
  )
}

function StatCard({ icon: Icon, label, value, color }: {
  icon: typeof Package; label: string; value: string | number; color: string
}) {
  const colors: Record<string, string> = {
    blue: 'from-blue-500/20 to-blue-600/5 border-blue-500/30',
    green: 'from-green-500/20 to-green-600/5 border-green-500/30',
    yellow: 'from-yellow-500/20 to-yellow-600/5 border-yellow-500/30',
    red: 'from-red-500/20 to-red-600/5 border-red-500/30',
    purple: 'from-purple-500/20 to-purple-600/5 border-purple-500/30',
    cyan: 'from-cyan-500/20 to-cyan-600/5 border-cyan-500/30',
  }
  const iconColors: Record<string, string> = {
    blue: 'text-blue-400', green: 'text-green-400', yellow: 'text-yellow-400',
    red: 'text-red-400', purple: 'text-purple-400', cyan: 'text-cyan-400',
  }
  return (
    <div className={`rounded-xl border bg-gradient-to-br p-4 ${colors[color] || colors.blue}`}>
      <div className="flex items-center gap-3">
        <Icon size={20} className={iconColors[color] || 'text-gray-500 dark:text-gray-400'} />
        <span className="text-sm text-gray-500 dark:text-gray-400">{label}</span>
      </div>
      <div className="mt-2 text-2xl font-bold text-white">{value}</div>
    </div>
  )
}

function AlertsPanel({ alerts }: { alerts: SparePartAlert[] }) {
  const { t } = useTranslation()
  const severityOrder: Record<string, number> = { critical: 0, warning: 1, info: 2 }
  const sorted = [...alerts].sort((a, b) =>
    (severityOrder[a.severity] ?? 2) - (severityOrder[b.severity] ?? 2)
  )
  const severityColors: Record<string, string> = {
    critical: 'border-red-500/40 bg-red-500/5',
    warning: 'border-yellow-500/40 bg-yellow-500/5',
    info: 'border-blue-500/40 bg-blue-500/5',
  }
  const alertTypeLabels: Record<string, string> = {
    below_minimum: t('spareParts.alertBelow'),
    near_end_of_life: t('spareParts.alertEndOfLife'),
    sharpening_needed: t('spareParts.alertSharpeningNeeded'),
    no_backup: t('spareParts.alertNoBackup'),
  }
  return (
    <div className="space-y-3">
      <p className="text-sm text-gray-500 dark:text-gray-400">
        {sorted.length} {t('spareParts.alertsTotal', 'alertas activas')}
      </p>
      {sorted.slice(0, 50).map((alert, i) => (
        <div key={i} className={`border rounded-xl p-4 ${severityColors[alert.severity] || severityColors.info}`}>
          <div className="flex items-start gap-3">
            <AlertTriangle size={18} className={
              alert.severity === 'critical' ? 'text-red-400' :
              alert.severity === 'warning' ? 'text-yellow-400' : 'text-blue-400'
            } />
            <div className="flex-1 min-w-0">
              <div className="flex items-center gap-2 flex-wrap">
                <span className="text-xs font-medium text-gray-500 dark:text-gray-400 uppercase">
                  {alertTypeLabels[alert.alert_type ?? ''] || alert.alert_type}
                </span>
                {alert.die_name && <span className="text-xs text-gray-600 dark:text-gray-300">| {alert.die_name}</span>}
                {alert.component_name && <span className="text-xs text-gray-600 dark:text-gray-300">| {alert.component_name}</span>}
              </div>
              <p className="text-sm text-white mt-1">{alert.message}</p>
            </div>
            <SpBadge text={alert.severity} className={
              alert.severity === 'critical' ? 'bg-red-500/20 text-red-300' :
              alert.severity === 'warning' ? 'bg-yellow-500/20 text-yellow-300' :
              'bg-blue-500/20 text-blue-300'
            } />
          </div>
        </div>
      ))}
      {sorted.length === 0 && (
        <div className="text-center py-12 text-gray-600 dark:text-gray-300">{t('spareParts.noAlerts', 'No hay alertas activas')}</div>
      )}
    </div>
  )
}

function MovementsPanel() {
  const { t } = useTranslation()
  const { user } = useAuth()
  const [rawMovements, setRawMovements] = useState<SparePartMovement[]>([])
  const [loading, setLoading] = useState(true)

  useEffect(() => {
    api.get('/spare-parts/movements/recent', { params: { days: 30 } })
      .then(res => setRawMovements(res.data as SparePartMovement[]))
      .catch(() => { /* silent */ })
      .finally(() => setLoading(false))
  }, [])

  // V1 Defense-in-depth: filter cross-company movements (spm.* includes company_id)
  const movements = useMemo(() => {
    const currentCompanyId = user?.company_id
    const originalLength = rawMovements.length
    const filtered = rawMovements.filter(mv => !mv.company_id || mv.company_id === currentCompanyId)
    if (filtered.length < originalLength) {
      logger.warn(`[SECURITY] Backend devolvió ${originalLength - filtered.length} movimientos cross-company en MovementsPanel`)
    }
    return filtered
  }, [rawMovements, user?.company_id])

  const typeLabels: Record<string, string> = {
    entrada_Fabricación: t('spareParts.movementInFab'), entrada_compra: t('spareParts.movementInPurch'),
    entrada_afilado: t('spareParts.movementInSharp'), salida_montaje: t('spareParts.movementOutAssem'),
    salida_afilado: t('spareParts.movementOutSharp'), salida_subcontratacion: t('spareParts.movementOutSubc'),
    salida_chatarra: t('spareParts.movementOutScrap'), transferencia: t('spareParts.movementTransfer'),
    ajuste_inventario: t('spareParts.movementAdjust'), devolución: t('spareParts.movementReturn'),
  }
  const typeColors: Record<string, string> = {
    entrada_Fabricación: 'text-green-400', entrada_compra: 'text-green-400',
    entrada_afilado: 'text-green-400', salida_montaje: 'text-blue-400',
    salida_afilado: 'text-yellow-400', salida_subcontratacion: 'text-purple-400',
    salida_chatarra: 'text-red-400', transferencia: 'text-cyan-400',
    ajuste_inventario: 'text-gray-400', devolución: 'text-orange-400',
  }

  if (loading) return <div className="text-center py-8 text-gray-600 dark:text-gray-300">{t('spareParts.loadingMovements')}</div>

  return (
    <div className="bg-gray-900/50 border border-gray-800 rounded-xl overflow-hidden">
      <table className="w-full text-sm">
        <thead>
          <tr className="border-b border-gray-800 text-gray-500 dark:text-gray-400">
            <th className="text-left px-4 py-3 font-medium">{t('spareParts.date', 'Fecha')}</th>
            <th className="text-left px-4 py-3 font-medium">{t('spareParts.type', 'Tipo')}</th>
            <th className="text-left px-4 py-3 font-medium">V6.4</th>
            <th className="text-left px-4 py-3 font-medium">{t('spareParts.component', 'Componente')}</th>
            <th className="text-left px-4 py-3 font-medium">{t('spareParts.die', 'Troquel')}</th>
            <th className="text-left px-4 py-3 font-medium">{t('spareParts.fromTo', 'Desde/Hasta')}</th>
          </tr>
        </thead>
        <tbody>
          {movements.map((mv) => (
            <tr key={mv.id} className="border-b border-gray-800/50 hover:bg-gray-800/30">
              <td className="px-4 py-3 text-gray-500 dark:text-gray-400 text-xs">
                {mv.moved_at ? new Date(mv.moved_at).toLocaleString('es-ES') : '-'}
              </td>
              <td className="px-4 py-3">
                <span className={`text-xs font-medium ${typeColors[mv.movement_type] || 'text-gray-500 dark:text-gray-400'}`}>
                  {typeLabels[mv.movement_type] || mv.movement_type}
                </span>
              </td>
              <td className="px-4 py-3 font-mono text-xs text-blue-300">{mv.v64_code || mv.spare_code}</td>
              <td className="px-4 py-3 text-white text-xs">{mv.component_name}</td>
              <td className="px-4 py-3 text-xs"><EntityLink type="die" id={mv.die_id} label={mv.die_number} showIcon={false} fallback="-" /></td>
              <td className="px-4 py-3 text-xs text-gray-500 dark:text-gray-400">
                {mv.from_status && <span>{STATUS_LABELS[mv.from_status] || mv.from_status}</span>}
                {mv.from_status && mv.to_status && <ArrowRightLeft size={10} className="inline mx-1" />}
                <span>{STATUS_LABELS[mv.to_status ?? ''] || mv.to_status}</span>
              </td>
            </tr>
          ))}
          {movements.length === 0 && (
            <tr><td colSpan={6} className="text-center py-8 text-gray-600 dark:text-gray-300">
              {t('spareParts.noMovements', 'No hay movimientos recientes')}
            </td></tr>
          )}
        </tbody>
      </table>
    </div>
  )
}

function formatEur(value: number | null | undefined): string {
  if (value == null || value === 0) return '-'
  return Number(value).toLocaleString('es-ES', { minimumFractionDigits: 2, maximumFractionDigits: 2 })
}

function WearClassBadge({ wc }: { wc: string }) {
  return (
    <span className={`px-1.5 py-0.5 rounded text-[10px] font-bold border ${WEAR_CLASS_STYLES[wc] || WEAR_CLASS_STYLES.C}`}>
      {wc}
    </span>
  )
}

function StatusIcon({ status }: { status: string }) {
  const icon = STATUS_ICONS[status] || '?'
  const color = STATUS_COLORS[status] || 'text-gray-400'
  return (
    <span className={`inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-xs font-medium ${color}`}>
      <span className="text-sm">{icon}</span> {STATUS_LABELS[status] || status}
    </span>
  )
}

function WarehouseView({ spares, showClassC }: { spares: SparePartItem[]; showClassC: boolean }) {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const [expandedDie, setExpandedDie] = useState<string | null>(null)

  // A7: Filter by wear_class — only A and B by default
  const filtered = showClassC ? spares : spares.filter(sp => sp.wear_class !== 'C')

  // Group by die -> component -> list units with status
  const byDie: Record<string, { dieName: string; dieId: string; components: Record<string, { category: string; posCode: string; wearClass: string; units: SparePartItem[] }> }> = {}

  for (const sp of filtered) {
    const die = sp.die_number || sp.die_number_v64 || t('sparePartsDashboard.noTrolleyAssigned')
    if (!byDie[die]) byDie[die] = { dieName: die, dieId: sp.die_id || '', components: {} }
    const comp = sp.position_code || sp.component_category || 'unknown'
    if (!byDie[die].components[comp]) {
      byDie[die].components[comp] = {
        category: sp.component_category || '',
        posCode: comp,
        wearClass: sp.wear_class || 'C',
        units: [],
      }
    }
    byDie[die].components[comp].units.push(sp)
  }

  const dieKeys = Object.keys(byDie).sort()

  return (
    <div className="space-y-3">
      <p className="text-sm text-gray-500 dark:text-gray-400">{t('spareParts.groupedView')}</p>
      {dieKeys.map(dieKey => {
        const die = byDie[dieKey]
        const compKeys = Object.keys(die.components).sort()
        const totalUnits = compKeys.reduce((s, k) => s + die.components[k].units.length, 0)
        const disponibles = compKeys.reduce((s, k) => s + die.components[k].units.filter(u => u.status === 'disponible').length, 0)
        const isExpanded = expandedDie === dieKey

        return (
          <div key={dieKey} className="border border-gray-800 rounded-xl overflow-hidden">
            <button
              onClick={() => setExpandedDie(isExpanded ? null : dieKey)}
              className="w-full flex items-center gap-3 px-4 py-3 bg-gray-900/50 hover:bg-gray-800/50 transition-colors text-left"
            >
              <ChevronRight size={16} className={`text-gray-600 dark:text-gray-300 transition-transform ${isExpanded ? 'rotate-90' : ''}`} />
              <span className="font-bold text-blue-400 font-mono">{die.dieName}</span>
              <span className="text-xs text-gray-600 dark:text-gray-300">{compKeys.length} {t('spareParts.components')}</span>
              <div className="ml-auto flex items-center gap-3">
                <span className="text-sm">
                  <span className="text-green-400 font-semibold">{disponibles}</span>
                  <span className="text-gray-600 dark:text-gray-300"> / {totalUnits} {t('spareParts.units')}</span>
                </span>
                {disponibles === 0 && totalUnits > 0 && (
                  <span className="px-2 py-0.5 rounded-full text-xs bg-red-500/20 text-red-300 font-medium">{t('spareParts.noStock')}</span>
                )}
              </div>
            </button>

            {isExpanded && (
              <div className="border-t border-gray-800">
                <table className="w-full text-sm">
                  <thead>
                    <tr className="bg-gray-900/30 text-gray-500 dark:text-gray-400 text-xs uppercase">
                      <th className="text-left px-4 py-2 w-24">{t('spareParts.position')}</th>
                      <th className="text-center px-2 py-2 w-10">{t('spareParts.class')}</th>
                      <th className="text-left px-4 py-2">{t('spareParts.type')}</th>
                      <th className="text-center px-3 py-2 w-20">{t('spareParts.total')}</th>
                      <th className="text-center px-3 py-2 w-24">{t('spareParts.available')}</th>
                      <th className="text-center px-3 py-2 w-20">{t('spareParts.qualityHold')}</th>
                      <th className="text-center px-3 py-2 w-20">{t('spareParts.sharpening')}</th>
                      <th className="text-center px-3 py-2 w-24">{t('spareParts.repair')}</th>
                      <th className="text-center px-3 py-2 w-24">{t('spareParts.subcontract')}</th>
                      <th className="text-center px-3 py-2 w-24">{t('spareParts.quarantine')}</th>
                      <th className="text-left px-4 py-2 w-40">{t('spareParts.location')}</th>
                      <th className="text-center px-3 py-2 w-20">{t('spareParts.minimum')}</th>
                    </tr>
                  </thead>
                  <tbody>
                    {compKeys.map(compKey => {
                      const comp = die.components[compKey]
                      const total = comp.units.length
                      const disp = comp.units.filter(u => u.status === 'disponible').length
                      const pendCalidad = comp.units.filter(u => u.status === 'pendiente_calidad').length
                      const afilado = comp.units.filter(u => u.status === 'en_afilado').length
                      const reparacion = comp.units.filter(u => u.status === 'en_reparacion').length
                      const subcontrata = comp.units.filter(u => u.status === 'en_subcontratacion').length
                      const cuarentena = comp.units.filter(u => u.status === 'cuarentena').length
                      const locations = comp.units.filter(u => u.status === 'disponible' && u.location_code).map(u => u.location_code)
                      const minStock = comp.units[0]?.min_stock || 0
                      // A7: Clickable position navigates to die detail
                      const firstUnit = comp.units[0]

                      return (
                        <tr key={compKey} className="border-t border-gray-800/50 hover:bg-gray-800/20">
                          <td className="px-4 py-2 font-mono font-semibold">
                            <button
                              onClick={() => {
                                if (firstUnit?.id) navigate(`/spare-parts/${firstUnit.id}`)
                              }}
                              className="text-blue-300 hover:text-blue-100 hover:underline cursor-pointer"
                              title={t('sparePartsDashboard.seeSparePartDetail', { posCode: comp.posCode })}
                            >
                              {comp.posCode}
                            </button>
                          </td>
                          <td className="px-2 py-2 text-center">
                            <WearClassBadge wc={comp.wearClass} />
                          </td>
                          <td className="px-4 py-2">
                            <span className="text-white">{CATEGORY_LABELS[comp.category] || comp.category}</span>
                          </td>
                          <td className="px-3 py-2 text-center text-white font-semibold">{total}</td>
                          <td className="px-3 py-2 text-center">
                            <span className={`font-bold ${disp > 0 ? 'text-green-400' : 'text-red-400'}`}>{disp}</span>
                          </td>
                          <td className="px-3 py-2 text-center text-amber-300">{pendCalidad || '-'}</td>
                          <td className="px-3 py-2 text-center text-yellow-300">{afilado || '-'}</td>
                          <td className="px-3 py-2 text-center text-orange-300">{reparacion || '-'}</td>
                          <td className="px-3 py-2 text-center text-purple-300">{subcontrata || '-'}</td>
                          <td className="px-3 py-2 text-center text-red-300">{cuarentena || '-'}</td>
                          <td className="px-4 py-2 text-xs text-gray-500 dark:text-gray-400 font-mono">
                            {locations.length > 0 ? locations.join(', ') : '-'}
                          </td>
                          <td className="px-3 py-2 text-center">
                            {minStock > 0 ? (
                              <span className={disp >= minStock ? 'text-green-400' : 'text-red-400'}>{minStock}</span>
                            ) : <span className="text-gray-600">-</span>}
                          </td>
                        </tr>
                      )
                    })}
                  </tbody>
                </table>
              </div>
            )}
          </div>
        )
      })}
      {dieKeys.length === 0 && (
        <div className="text-center py-12 text-gray-600 dark:text-gray-300">{t('spareParts.noSpares')}</div>
      )}
    </div>
  )
}

interface CannibalismFormState {
  source_die_id: string
  source_position: string
  target_die_id: string
  target_position: string
  reason: string
  urgency: string
}

function CannibalismPanel({ dies }: { dies: DieOption[] }) {
  const { t } = useTranslation()
  const { user } = useAuth()
  const [rawItems, setRawItems] = useState<CannibalismItem[]>([])
  const [loading, setLoading] = useState(true)
  const [showForm, setShowForm] = useState(false)
  const [form, setForm] = useState<CannibalismFormState>({
    source_die_id: '', source_position: '', target_die_id: '', target_position: '',
    reason: '', urgency: 'alta',
  })
  const [saving, setSaving] = useState(false)
  const [formError, setFormError] = useState('')

  const load = useCallback(() => {
    setLoading(true)
    api.get('/spare-parts/cannibalism')
      .then(r => setRawItems((r.data as CannibalismItem[]) || []))
      .catch(() => {})
      .finally(() => setLoading(false))
  }, [])

  useEffect(() => { load() }, [load])

  // V1 Defense-in-depth: filter cross-company cannibalism records
  const items = useMemo(() => {
    const currentCompanyId = user?.company_id
    const originalLength = rawItems.length
    const filtered = rawItems.filter(i => !i.company_id || i.company_id === currentCompanyId)
    if (filtered.length < originalLength) {
      logger.warn(`[SECURITY] Backend devolvió ${originalLength - filtered.length} canibalismos cross-company en CannibalismPanel`)
    }
    return filtered
  }, [rawItems, user?.company_id])

  const handleCreate = async () => {
    if (!form.source_die_id || !form.target_die_id || !form.reason || !form.source_position || !form.target_position) {
      setFormError(t('spareParts.allFieldsRequired'))
      return
    }
    if (form.source_die_id === form.target_die_id) {
      setFormError(t('spareParts.sourceDiffDestination'))
      return
    }
    setSaving(true)
    setFormError('')
    try {
      await api.post('/spare-parts/cannibalism', form)
      setShowForm(false)
      setForm({ source_die_id: '', source_position: '', target_die_id: '', target_position: '', reason: '', urgency: 'alta' })
      load()
    } catch (err) {
      setFormError(getErrorMessage(err))
    } finally {
      setSaving(false)
    }
  }

  const handleResolve = async (id: string) => {
    try {
      await api.post(`/spare-parts/cannibalism/${id}/resolve`, { resolution_notes: t('sparePartsDashboard.replacementManufacturedInstalled') })
      load()
    } catch { /* silent */ }
  }

  const activeCount = items.filter(i => !i.resolved).length

  if (loading) return <div className="text-center py-8 text-gray-600 dark:text-gray-300">{t('spareParts.loadingCannibalism')}</div>

  return (
    <div className="space-y-4">
      <div className="flex items-center justify-between">
        <div className="flex items-center gap-3">
          {activeCount > 0 && (
            <span className="px-3 py-1 rounded-full text-xs font-medium bg-red-500/20 text-red-300">
              {activeCount} {t('spareParts.activeCannibalisms', 'pendientes')}
            </span>
          )}
        </div>
        <button onClick={() => setShowForm(true)}
          className="px-3 py-2 text-sm rounded-lg bg-red-500/20 text-red-300 hover:bg-red-500/30 flex items-center gap-1">
          <ArrowRightLeft size={14} /> {t('spareParts.registerCannibalism', 'Registrar Canibalismo')}
        </button>
      </div>

      {/* Create form modal */}
      {showForm && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/60 backdrop-blur-sm">
          <div className="bg-gray-900 border border-gray-700 rounded-2xl shadow-2xl w-full max-w-lg mx-4">
            <div className="flex items-center justify-between px-6 py-4 border-b border-gray-800">
              <h2 className="text-lg font-bold text-white flex items-center gap-2">
                <ArrowRightLeft size={20} className="text-red-400" /> {t('spareParts.registerCannibalism')}
              </h2>
              <button onClick={() => setShowForm(false)} className="p-1 hover:bg-gray-800 rounded-lg text-gray-500 dark:text-gray-400">&times;</button>
            </div>
            <div className="p-6 space-y-4">
              {formError && <div className="bg-red-500/10 border border-red-500/30 rounded-lg p-3 text-red-300 text-sm">{formError}</div>}

              <div className="grid grid-cols-2 gap-4">
                <div>
                  <label className="block text-sm font-medium text-gray-300 mb-1">{t('spareParts.dieSource')}</label>
                  {dies.length === 0 ? (
                    <EmptyDropdownNotice
                      entity="troqueles activos"
                      masterPath="/dies/new"
                      hint="Crea troqueles antes de registrar canibalismos"
                    />
                  ) : (
                    <select value={form.source_die_id} onChange={e => setForm(p => ({ ...p, source_die_id: e.target.value }))}
                      className="w-full px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm">
                      <option value="">{t('spareParts.selectOne')}</option>
                      {dies.map(d => <option key={d.id} value={d.id}>{d.die_number} — {d.description || d.name || ''}</option>)}
                    </select>
                  )}
                </div>
                <div>
                  <label className="block text-sm font-medium text-gray-300 mb-1">{t('spareParts.sourcePosition')}</label>
                  <input type="text" value={form.source_position}
                    onChange={e => setForm(p => ({ ...p, source_position: e.target.value }))}
                    placeholder="POS01" className="w-full px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm" />
                </div>
                <div>
                  <label className="block text-sm font-medium text-gray-300 mb-1">{t('spareParts.dieDestination')}</label>
                  {dies.length === 0 ? (
                    <EmptyDropdownNotice
                      entity="troqueles activos"
                      masterPath="/dies/new"
                      hint="Crea troqueles destino antes de registrar canibalismos"
                    />
                  ) : (
                    <select value={form.target_die_id} onChange={e => setForm(p => ({ ...p, target_die_id: e.target.value }))}
                      className="w-full px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm">
                      <option value="">{t('spareParts.selectOne')}</option>
                      {dies.map(d => <option key={d.id} value={d.id}>{d.die_number} — {d.description || d.name || ''}</option>)}
                    </select>
                  )}
                </div>
                <div>
                  <label className="block text-sm font-medium text-gray-300 mb-1">{t('spareParts.destPosition')}</label>
                  <input type="text" value={form.target_position}
                    onChange={e => setForm(p => ({ ...p, target_position: e.target.value }))}
                    placeholder="POS01" className="w-full px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm" />
                </div>
              </div>

              <div>
                <label className="block text-sm font-medium text-gray-300 mb-1">{t('spareParts.urgency')}</label>
                <select value={form.urgency} onChange={e => setForm(p => ({ ...p, urgency: e.target.value }))}
                  className="w-full px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm">
                  <option value="alta">{t('spareParts.high')}</option>
                  <option value="critica">{t('spareParts.critical')}</option>
                </select>
              </div>

              <div>
                <label className="block text-sm font-medium text-gray-300 mb-1">{t('spareParts.reason')}</label>
                <textarea value={form.reason} onChange={e => setForm(p => ({ ...p, reason: e.target.value }))}
                  rows={3} placeholder={t('spareParts.reasonPlaceholder')}
                  className="w-full px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm resize-none" />
              </div>

              <div className="flex justify-end gap-3 pt-2">
                <button onClick={() => setShowForm(false)} className="px-4 py-2 text-sm text-gray-500 dark:text-gray-400 hover:bg-gray-800 rounded-lg">{t('spareParts.cancel')}</button>
                <button onClick={handleCreate} disabled={saving}
                  className="flex items-center gap-2 px-5 py-2 bg-red-600 text-white rounded-lg text-sm font-medium hover:bg-red-700 disabled:opacity-50">
                  {saving ? <RefreshCw size={14} className="animate-spin" /> : <ArrowRightLeft size={14} />}
                  {saving ? t('spareParts.registering') : t('spareParts.register')}
                </button>
              </div>
            </div>
          </div>
        </div>
      )}

      {/* List */}
      <div className="space-y-3">
        {items.length === 0 && (
          <div className="text-center py-12 text-gray-600 dark:text-gray-300">{t('spareParts.noCannibalism')}</div>
        )}
        {items.map(item => (
          <div key={item.id} className={`border rounded-xl p-4 ${
            !item.resolved ? 'border-red-500/40 bg-red-500/5' : 'border-green-500/40 bg-green-500/5'
          }`}>
            <div className="flex items-start gap-4">
              <div className="flex-1 min-w-0">
                <div className="flex items-center gap-2 flex-wrap mb-2">
                  <span className={`px-2 py-0.5 rounded-full text-xs font-medium ${
                    item.urgency === 'critica' ? 'bg-red-500/20 text-red-300' : 'bg-yellow-500/20 text-yellow-300'
                  }`}>{item.urgency?.toUpperCase()}</span>
                  <span className={`px-2 py-0.5 rounded-full text-xs font-medium ${
                    item.resolved ? 'bg-green-500/20 text-green-300' : 'bg-red-500/20 text-red-300'
                  }`}>{item.resolved ? t('spareParts.resolved') : t('spareParts.pending')}</span>
                </div>

                <div className="flex items-center gap-2 text-sm">
                  <EntityLink type="die" id={item.source_die_id} label={item.source_die_number} showIcon={false} className="font-mono font-semibold" />
                  <span className="text-gray-600 dark:text-gray-300">({item.source_position})</span>
                  <ArrowRightLeft size={14} className="text-red-400" />
                  <EntityLink type="die" id={item.target_die_id} label={item.target_die_number} showIcon={false} className="font-mono font-semibold" />
                  <span className="text-gray-600 dark:text-gray-300">({item.target_position})</span>
                </div>

                <p className="text-sm text-gray-500 dark:text-gray-400 mt-1">{item.reason}</p>

                {item.source_die_impact && (
                  <p className="text-xs text-orange-400 mt-1">{t('spareParts.impact')}: {item.source_die_impact}</p>
                )}

                <div className="flex items-center gap-4 mt-2 text-xs text-gray-600 dark:text-gray-300">
                  {item.performed_by_name && <span>{t('spareParts.by')}: {item.performed_by_name}</span>}
                  {item.performed_at && <span>{new Date(item.performed_at).toLocaleDateString('es-ES')}</span>}
                  {item.days_open != null && !item.resolved && (
                    <span className="text-orange-400">{item.days_open} {t('spareParts.daysOpen')}</span>
                  )}
                </div>
              </div>

              {!item.resolved && (
                <button onClick={() => handleResolve(item.id)}
                  className="px-3 py-1.5 text-xs bg-green-500/20 text-green-300 rounded-lg hover:bg-green-500/30 whitespace-nowrap">
                  {t('spareParts.markResolved')}
                </button>
              )}
            </div>
          </div>
        ))}
      </div>
    </div>
  )
}

export default function SparePartsDashboard() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const { user } = useAuth()
  const [kpis, setKpis] = useState<DashboardKpis>({})
  const [rawSpares, setRawSpares] = useState<SparePartItem[]>([])
  const [rawAlerts, setRawAlerts] = useState<SparePartAlert[]>([])
  const [rawDies, setRawDies] = useState<DieOption[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')
  const [filterStatus, setFilterStatus] = useState('')
  const [filterCategory, setFilterCategory] = useState('')
  const [searchText, setSearchText] = useState('')
  const [activeTab, setActiveTab] = useState<'warehouse' | 'inventory' | 'alerts' | 'movements' | 'cannibalism'>('warehouse')
  const [showClassC, setShowClassC] = useState(false)
  const [showImport, setShowImport] = useState(false)
  const [importDieId, setImportDieId] = useState('')
  const [importWkf, setImportWkf] = useState('')
  const [importWkfFile, setImportWkfFile] = useState<File | null>(null)
  const [importing, setImporting] = useState(false)
  const [importResult, setImportResult] = useState<ImportResult | null>(null)

  // V1 Defense-in-depth: filter cross-company data on all arrays
  const currentCompanyId = user?.company_id
  const spares = useMemo(() => {
    const originalLength = rawSpares.length
    const filtered = rawSpares.filter(sp => !sp.company_id || sp.company_id === currentCompanyId)
    if (filtered.length < originalLength) {
      logger.warn(`[SECURITY] Backend devolvió ${originalLength - filtered.length} recambios cross-company en SparePartsDashboard`)
    }
    return filtered
  }, [rawSpares, currentCompanyId])

  const alerts = useMemo(() => {
    const originalLength = rawAlerts.length
    const filtered = rawAlerts.filter(a => !a.company_id || a.company_id === currentCompanyId)
    if (filtered.length < originalLength) {
      logger.warn(`[SECURITY] Backend devolvió ${originalLength - filtered.length} alertas cross-company en SparePartsDashboard`)
    }
    return filtered
  }, [rawAlerts, currentCompanyId])

  const dies = useMemo(() => {
    const originalLength = rawDies.length
    const filtered = rawDies.filter(d => !d.company_id || d.company_id === currentCompanyId)
    if (filtered.length < originalLength) {
      logger.warn(`[SECURITY] Backend devolvió ${originalLength - filtered.length} troqueles cross-company en SparePartsDashboard`)
    }
    return filtered
  }, [rawDies, currentCompanyId])

  useEffect(() => {
    api.get('/dies/', { params: { status: 'active', page_size: 100 } })
      .then(r => setRawDies((r.data?.items || r.data?.dies || r.data || []) as DieOption[]))
      .catch(() => {})
  }, [])

  const handleImportComponents = async () => {
    if (!importDieId) return
    setImporting(true)
    setImportResult(null)
    try {
      // Verify die exists in BD first
      try {
        await api.get(`/dies/${importDieId}`)
      } catch {
        setImportResult({ error: t('sparePartsDashboard.dieNotFound') })
        setImporting(false)
        return
      }
      let data: ImportResult
      if (importWkfFile) {
        // File upload mode
        const formData = new FormData()
        formData.append('wkf_file', importWkfFile)
        const res = await api.post(`/engineering-workflow/extract-components/${importDieId}/upload`, formData, {
          headers: { 'Content-Type': 'multipart/form-data' },
        })
        data = res.data
      } else {
        // Path mode
        const res = await api.post(`/engineering-workflow/extract-components/${importDieId}`, {
          wkf_path: importWkf || undefined,
        })
        data = res.data
      }
      // Filter: only components WITH position code
      const withPosition = (data.components || []).filter(c => c.position_code && c.position_code.trim() !== '')

      // Check existing spares for this die to avoid duplicates
      const existingRes = await api.get('/spare-parts/', { params: { die_id: importDieId } })
      const existingData = existingRes.data?.items || existingRes.data || []
      const existingPositions = new Set(
        normalizeApiList<SparePartItem>(existingData).map(s => `${s.position_code}-${s.lot_number || '00'}`)
      )

      let created = 0
      let skipped = 0
      for (const comp of withPosition) {
        const key = `${comp.position_code}-00`
        if (existingPositions.has(key)) {
          skipped++
          continue // Already exists, don't overwrite
        }
        // component_def_id is required (NOT NULL FK). Skip if missing.
        if (!comp.component_def_id) {
          skipped++
          continue
        }
        try {
          await api.post('/spare-parts/', {
            component_def_id: comp.component_def_id,
            die_id: importDieId,
            position_code: comp.position_code,
            component_category: comp.category || comp.component_category || 'unknown',
            material_spec: comp.material || '',
            hardness_spec: comp.hardness || '',
            coating: comp.coating || '',
            weight_kg: comp.weight || comp.mass || null,
            max_strokes: comp.max_strokes || null,
            max_strokes_before_sharpening: comp.max_strokes_sharpening || null,
            max_sharpenings: comp.max_sharpenings || null,
            units_per_die: comp.quantity || 1,
            fabrication_cost_eur: comp.fabrication_cost || null,
          })
          created++
        } catch { skipped++ }
      }

      setImportResult({
        ...data,
        components_found: withPosition.length,
        created,
        skipped,
        message: t('sparePartsDashboard.importSummary', { created, skipped }),
      })
      loadData()
    } catch (err) {
      setImportResult({ error: getErrorMessage(err) })
    } finally {
      setImporting(false)
    }
  }

  const loadData = useCallback(async () => {
    setLoading(true)
    setError('')
    try {
      const [kpiRes, sparesRes, alertsRes] = await Promise.all([
        api.get('/spare-parts/dashboard'),
        api.get('/spare-parts/', {
          params: {
            ...(filterStatus ? { status: filterStatus } : {}),
            ...(filterCategory ? { category: filterCategory } : {}),
            ...(searchText ? { search: searchText } : {}),
          },
        }),
        api.get('/spare-parts/alerts'),
      ])
      setKpis(kpiRes.data as DashboardKpis)
      setRawSpares(sparesRes.data as SparePartItem[])
      setRawAlerts(alertsRes.data as SparePartAlert[])
    } catch (err) {
      setError(getErrorMessage(err))
    } finally {
      setLoading(false)
    }
  }, [filterStatus, filterCategory, searchText])

  useEffect(() => { loadData() }, [loadData])

  const criticalAlerts = alerts.filter(a => a.severity === 'critical')

  return (
    <CategoryTabsRoot>
    <div data-tutorial="spare-parts" className="min-h-screen bg-gray-950 text-white p-6 space-y-6">
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-2xl font-bold flex items-center gap-2">
            <Package className="text-blue-400" />
            {t('spareParts.title', 'Gestión de Recambios')}
          </h1>
          <p className="text-sm text-gray-500 dark:text-gray-400 mt-1">{t('spareParts.subtitle', 'V6.4 Smart-Coding + Live Cost per Physical Unit')}</p>
        </div>
        <div className="flex items-center gap-2">
          <button onClick={() => setShowImport(true)} className="px-3 py-2 text-sm rounded-lg bg-blue-500/20 text-blue-300 hover:bg-blue-500/30 flex items-center gap-1">
            <Download size={14} /> {t('spareParts.importComponents')}
          </button>
          <button onClick={() => navigate('/spare-parts/alerts')} className="px-3 py-2 text-sm rounded-lg bg-red-500/20 text-red-300 hover:bg-red-500/30 flex items-center gap-1">
            <AlertTriangle size={14} /> {t('spareParts.alertsBtn', 'Alertas')} ({alerts.length})
          </button>
          <button onClick={loadData} className="p-2 rounded-lg bg-gray-800 hover:bg-gray-700" aria-label={t('sparePartsDashboard.refreshButton')}>
            <RefreshCw size={16} className={loading ? 'animate-spin' : ''} />
          </button>
        </div>
      </div>

      {error && <div className="bg-red-500/10 border border-red-500/30 rounded-lg p-3 text-red-300 text-sm">{error}</div>}

      {criticalAlerts.length > 0 && (
        <div className="bg-red-900/30 border border-red-500/40 rounded-xl p-4 flex items-center gap-3">
          <AlertTriangle className="text-red-400 flex-shrink-0" size={24} />
          <div>
            <p className="font-semibold text-red-300">{criticalAlerts.length} {t('spareParts.criticalAlerts', 'alertas criticas activas')}</p>
            <p className="text-sm text-red-400 mt-0.5">{criticalAlerts.slice(0, 3).map(a => a.message).join(' | ')}</p>
          </div>
          <button onClick={() => navigate('/spare-parts/alerts')} className="ml-auto px-3 py-1.5 text-sm bg-red-500/20 rounded-lg hover:bg-red-500/30 text-red-300">
            {t('spareParts.viewAll', 'Ver todas')}
          </button>
        </div>
      )}

      <SectionErrorBoundary fallbackTitle={t('sparePartsDashboard.errorLoadingKpis')}>
      <div className="grid grid-cols-2 md:grid-cols-6 gap-4">
        <StatCard icon={Package} label={t('spareParts.totalItems', 'Total recambios')} value={kpis.total_items ?? '-'} color="blue" />
        <StatCard icon={Warehouse} label={t('spareParts.available', 'Disponibles')} value={kpis.available_items ?? '-'} color="green" />
        <StatCard icon={TrendingDown} label={t('spareParts.belowMin', 'Bajo minimo')} value={kpis.below_minimum_count ?? '-'} color="red" />
        <StatCard icon={AlertTriangle} label={t('spareParts.criticalCount', 'Alertas criticas')} value={kpis.critical_alerts ?? '-'} color="yellow" />
        <StatCard icon={BarChart3} label={t('spareParts.totalValue', 'Valor stock')} value={kpis.total_value_eur != null ? formatEur(kpis.total_value_eur) + ' EUR' : '-'} color="purple" />
        <StatCard icon={Euro} label={t('sparePartsDashboard.costeVivoTotal')} value={kpis.total_live_cost_eur != null ? formatEur(kpis.total_live_cost_eur) + ' EUR' : '-'} color="cyan" />
      </div>
      </SectionErrorBoundary>

      <div className="flex gap-1 border-b border-gray-800">
        {(['warehouse', 'inventory', 'alerts', 'movements', 'cannibalism'] as const).map(tab => (
          <button key={tab} onClick={() => setActiveTab(tab)} className={`px-4 py-2 text-sm font-medium border-b-2 transition-colors ${activeTab === tab ? 'border-blue-400 text-blue-400' : 'border-transparent text-gray-600 dark:text-gray-300 hover:text-gray-300'}`}>
            {tab === 'warehouse' && t('spareParts.tabWarehouse', 'Almacén')}
            {tab === 'inventory' && t('spareParts.tabInventory', 'Inventario')}
            {tab === 'alerts' && t('spareParts.tabAlerts', 'Alertas')}
            {tab === 'movements' && t('spareParts.tabMovements', 'Movimientos')}
            {tab === 'cannibalism' && t('spareParts.tabCannibalism', 'Canibalismo')}
          </button>
        ))}
      </div>

      {activeTab === 'warehouse' && (
        <SectionErrorBoundary fallbackTitle={t('sparePartsDashboard.errorLoadingWarehouse')}>
        <div className="space-y-3">
          <div className="flex items-center gap-3">
            <label className="flex items-center gap-2 text-sm text-gray-500 dark:text-gray-400 cursor-pointer select-none">
              <input
                type="checkbox"
                checked={showClassC}
                onChange={e => setShowClassC(e.target.checked)}
                className="rounded border-gray-600 bg-gray-800"
              />
              {t('spareParts.showClassC')}
            </label>
            <div className="flex items-center gap-2 ml-4">
              <WearClassBadge wc="A" /> <span className="text-xs text-gray-600 dark:text-gray-300">{t('spareParts.highWear')}</span>
              <WearClassBadge wc="B" /> <span className="text-xs text-gray-600 dark:text-gray-300">{t('spareParts.mediumWear')}</span>
              <WearClassBadge wc="C" /> <span className="text-xs text-gray-600 dark:text-gray-300">{t('spareParts.noWear')}</span>
            </div>
          </div>
          <WarehouseView spares={spares} showClassC={showClassC} />
        </div>
        </SectionErrorBoundary>
      )}

      {activeTab === 'inventory' && (
        <SectionErrorBoundary fallbackTitle={t('sparePartsDashboard.errorLoadingInventory')}>
        <div className="space-y-4">
          <div data-tour="spare-filters" className="flex flex-wrap gap-3 items-center">
            <div className="relative flex-1 min-w-[200px]">
              <Search size={14} className="absolute left-3 top-1/2 -translate-y-1/2 text-gray-600 dark:text-gray-300" />
              <input type="text" placeholder={t('spareParts.searchPlaceholder')} value={searchText} onChange={e => setSearchText(e.target.value)} className="w-full pl-9 pr-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-white placeholder-gray-500 focus:border-blue-500 focus:outline-none" />
            </div>
            <select value={filterStatus} onChange={e => setFilterStatus(e.target.value)} className="px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-white">
              <option value="">{t('spareParts.allStatuses', 'Todos los estados')}</option>
              {Object.entries(STATUS_LABELS).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
            </select>
            <select value={filterCategory} onChange={e => setFilterCategory(e.target.value)} className="px-3 py-2 bg-gray-900 border border-gray-700 rounded-lg text-sm text-white">
              <option value="">{t('spareParts.allCategories')}</option>
              {Object.entries(CATEGORY_LABELS).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
            </select>
          </div>
          <div className="bg-gray-900/50 border border-gray-800 rounded-xl overflow-hidden">
            <table className="w-full text-sm">
              <thead>
                <tr className="border-b border-gray-800 text-gray-500 dark:text-gray-400">
                  <th data-tour="spare-code-column" className="text-left px-4 py-3 font-medium">V6.4</th>
                  <th className="text-center px-2 py-3 font-medium">{t('sparePartsDashboard.class')}</th>
                  <th className="text-left px-4 py-3 font-medium">{t('spareParts.component', 'Componente')}</th>
                  <th className="text-left px-4 py-3 font-medium">{t('spareParts.die', 'Troquel')}</th>
                  <th className="text-center px-3 py-3 font-medium">{t('sparePartsDashboard.revision')}</th>
                  <th data-tour="spare-stock-column" className="text-center px-3 py-3 font-medium">{t('sparePartsDashboard.lot')}</th>
                  <th className="text-left px-4 py-3 font-medium">{t('spareParts.status', 'Estado')}</th>
                  <th className="text-left px-4 py-3 font-medium">{t('spareParts.location', 'Ubicación')}</th>
                  <th className="text-right px-4 py-3 font-medium">{t('spareParts.lifePct', 'Vida %')}</th>
                  <th className="text-right px-4 py-3 font-medium">{t('sparePartsDashboard.liveCost')}</th>
                  <th className="px-4 py-3"></th>
                </tr>
              </thead>
              <tbody>
                {spares.map((sp) => (
                  <tr key={sp.id} onClick={() => navigate(`/spare-parts/${sp.id}`)} className="border-b border-gray-800/50 hover:bg-gray-800/30 cursor-pointer transition-colors">
                    <td className="px-4 py-3 font-mono text-xs text-blue-300 font-semibold">{sp.v64_code || sp.spare_code}</td>
                    <td className="px-2 py-3 text-center"><WearClassBadge wc={sp.wear_class || 'C'} /></td>
                    <td className="px-4 py-3">
                      <span className="text-white">{CATEGORY_LABELS[sp.comp_cat ?? sp.component_category ?? ''] || sp.component_name || sp.component_category}</span>
                      <span className="text-gray-600 dark:text-gray-300 ml-2 text-xs">{sp.component_name}</span>
                    </td>
                    <td className="px-4 py-3 text-gray-300">{sp.die_name || sp.die_number}</td>
                    <td className="px-3 py-3 text-center font-mono text-xs text-gray-500 dark:text-gray-400">{sp.revision_code || '00'}</td>
                    <td className="px-3 py-3 text-center font-mono text-xs text-gray-500 dark:text-gray-400">{sp.lot_number || '00'}</td>
                    <td className="px-4 py-3"><StatusIcon status={sp.status} /></td>
                    <td className="px-4 py-3 text-gray-500 dark:text-gray-400 text-xs font-mono">{sp.location_code || '-'}</td>
                    <td className="px-4 py-3 text-right">
                      {sp.life_remaining_pct != null ? (
                        <span className={`font-medium ${Number(sp.life_remaining_pct) < 20 ? 'text-red-400' : Number(sp.life_remaining_pct) < 50 ? 'text-yellow-400' : 'text-green-400'}`}>
                          {Number(sp.life_remaining_pct).toFixed(0)}%
                        </span>
                      ) : '-'}
                    </td>
                    <td className="px-4 py-3 text-right">
                      {sp.cost_total_live_eur != null && Number(sp.cost_total_live_eur) > 0 ? (
                        <span className="text-cyan-300 font-medium">{formatEur(sp.cost_total_live_eur)}</span>
                      ) : (
                        <span className="text-gray-600">-</span>
                      )}
                    </td>
                    <td className="px-4 py-3 text-right"><ChevronRight size={14} className="text-gray-600" /></td>
                  </tr>
                ))}
                {spares.length === 0 && !loading && (
                  <tr><td colSpan={11} className="text-center py-8 text-gray-600 dark:text-gray-300">{t('spareParts.noItems')}</td></tr>
                )}
              </tbody>
            </table>
          </div>
        </div>
        </SectionErrorBoundary>
      )}
      {activeTab === 'alerts' && <SectionErrorBoundary fallbackTitle={t('sparePartsDashboard.errorLoadingAlerts')}><AlertsPanel alerts={alerts} /></SectionErrorBoundary>}
      {activeTab === 'movements' && <SectionErrorBoundary fallbackTitle={t('sparePartsDashboard.errorLoadingMovements')}><MovementsPanel /></SectionErrorBoundary>}
      {activeTab === 'cannibalism' && <SectionErrorBoundary fallbackTitle={t('sparePartsDashboard.errorLoadingCannibalism')}><CannibalismPanel dies={dies} /></SectionErrorBoundary>}

      <TutorialTooltip
        page="spare-parts"
        message={t('spareParts.tutorialMessage')}
        position="top-right"
      />

      {/* Import Components Modal */}
      {showImport && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/60 backdrop-blur-sm">
          <div className="bg-gray-900 border border-gray-700 rounded-2xl shadow-2xl w-full max-w-lg mx-4 max-h-[90vh] overflow-y-auto">
            <div className="flex items-center justify-between px-6 py-4 border-b border-gray-800">
              <div className="flex items-center gap-2">
                <Download size={20} className="text-blue-400" />
                <h2 className="text-lg font-bold text-white">{t('spareParts.importDieComponents')}</h2>
              </div>
              <button onClick={() => { setShowImport(false); setImportResult(null) }} className="p-1 hover:bg-gray-800 rounded-lg text-gray-500 dark:text-gray-400">
                &times;
              </button>
            </div>
            <div className="p-6 space-y-4">
              <p className="text-sm text-gray-500 dark:text-gray-400">
                {t('spareParts.importDescription')}
              </p>

              <div>
                <label className="block text-sm font-medium text-gray-300 mb-1">{t('spareParts.die')}</label>
                {dies.length === 0 ? (
                  <EmptyDropdownNotice
                    entity="troqueles activos"
                    masterPath="/dies/new"
                    hint="Crea un troquel antes de importar recambios"
                  />
                ) : (
                <div className="flex gap-2">
                  <select value={importDieId} onChange={e => setImportDieId(e.target.value)}
                    className="flex-1 px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm">
                    <option value="">{t('spareParts.selectDie')}</option>
                    {dies.map(d => (
                      <option key={d.id} value={d.id}>{d.die_number} — {d.description || d.name || ''}</option>
                    ))}
                  </select>
                  <button
                    onClick={() => navigate('/dies/new')}
                    className="px-3 py-2 text-xs bg-green-600/20 text-green-300 border border-green-700/50 rounded-lg hover:bg-green-600/30 whitespace-nowrap"
                    title={t('sparePartsDashboard.createNewDie')}
                  >
                    + {t('common.new')}
                  </button>
                </div>
                )}
              </div>

              <div>
                <label className="block text-sm font-medium text-gray-300 mb-1">{t('spareParts.wkfPath')}</label>
                <div className="flex gap-2">
                  <input type="text"
                    value={importWkfFile ? importWkfFile.name : importWkf}
                    onChange={e => { setImportWkf(e.target.value); setImportWkfFile(null) }}
                    placeholder={t('spareParts.wkfPathExample')}
                    readOnly={!!importWkfFile}
                    className={`flex-1 px-3 py-2 bg-gray-800 border border-gray-700 rounded-lg text-white text-sm placeholder-gray-500 ${importWkfFile ? 'text-green-400' : ''}`} />
                  <label className="px-3 py-2 bg-blue-600/20 text-blue-300 border border-blue-700/50 rounded-lg hover:bg-blue-600/30 cursor-pointer text-sm whitespace-nowrap flex items-center gap-1">
                    <svg xmlns="http://www.w3.org/2000/svg" width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round"><path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4"/><polyline points="17 8 12 3 7 8"/><line x1="12" y1="3" x2="12" y2="15"/></svg>
                    {t('spareParts.select')}
                    <input type="file" accept=".wkf" className="hidden"
                      onChange={e => {
                        const f = e.target.files?.[0]
                        if (f) { setImportWkfFile(f); setImportWkf('') }
                      }} />
                  </label>
                  {importWkfFile && (
                    <button onClick={() => { setImportWkfFile(null); setImportWkf('') }}
                      className="px-2 text-red-400 hover:text-red-300" title={t('spareParts.removeFile')}>✕</button>
                  )}
                </div>
                <p className="text-xs text-gray-600 dark:text-gray-300 mt-1">{t('spareParts.wkfHint')}</p>
              </div>

              {importResult && !importResult.error && (
                <div className="bg-green-900/30 border border-green-500/40 rounded-lg p-3">
                  <p className="text-green-300 font-medium">{importResult.components_found || 0} {t('spareParts.componentsFound')}</p>
                  <p className="text-sm text-green-400 mt-1">
                    <span className="font-semibold">{importResult.created || 0}</span> {t('spareParts.newCreated')} | <span className="font-semibold">{importResult.skipped || 0}</span> {t('spareParts.alreadyExist')}
                  </p>
                  <p className="text-xs text-gray-600 dark:text-gray-300 mt-1">{t('spareParts.importNote')}</p>
                </div>
              )}

              {importResult?.error && (
                <div className="bg-red-900/30 border border-red-500/40 rounded-lg p-3">
                  <p className="text-red-300 text-sm">{importResult.error}</p>
                </div>
              )}

              <div className="flex justify-end gap-3 pt-2">
                <button onClick={() => { setShowImport(false); setImportResult(null) }}
                  className="px-4 py-2 text-sm text-gray-500 dark:text-gray-400 hover:bg-gray-800 rounded-lg">
                  {t('spareParts.cancel')}
                </button>
                <button onClick={handleImportComponents}
                  disabled={!importDieId || importing}
                  className="flex items-center gap-2 px-5 py-2 bg-blue-600 text-white rounded-lg text-sm font-medium hover:bg-blue-700 disabled:opacity-50 disabled:cursor-not-allowed">
                  {importing ? <RefreshCw size={14} className="animate-spin" /> : <Upload size={14} />}
                  {importing ? t('spareParts.importing') : t('spareParts.import')}
                </button>
              </div>
            </div>
          </div>
        </div>
      )}
    </div>
    </CategoryTabsRoot>
  )
}
