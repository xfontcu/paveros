/**
 * DashboardRouter.tsx - Enrutador de Dashboard por Rol/Departamento
 *
 * Renderiza el dashboard apropiado segun el perfil del usuario autenticado:
 * - security_level >= 5 (admin/gerencia/Director) -> ExecutiveDashboard con KPIs globales
 *   Incluye L5 (Admin Sistema), L6 (Gestion IT), L7 (Director, post-V387/ADR-009).
 * - security_level 4 (jefes/responsables) -> ManagementDashboard con su departamento
 * - security_level 3 (tecnicos) -> Dashboard especifico por departamento:
 *     produccion      -> ProductionDashboard
 *     calidad         -> QualityDashboard
 *     ingenieria      -> EngineeringWorkflowDashboard
 *     mantenimiento   -> GmaoDashboard
 *     comercial       -> CommercialDashboard
 *     rrhh            -> RrhhDashboard
 *     logistica       -> LogisticsDashboard
 *     finanzas        -> FinanceDashboard
 *     compras         -> ProcurementDashboard
 * - security_level 1-2 (operarios) -> redirect /portal (UI Zero-Typing simplificada)
 * - default -> Dashboard (fallback general)
 *
 * Los admins (level >= 5) pueden usar el selector "Ver como..." para explorar
 * cualquier otro dashboard sin cambiar de ruta.
 */
import { useState, lazy, Suspense } from 'react'
import { Navigate } from 'react-router-dom'
import { useTranslation } from 'react-i18next'
import { useAuth, type AuthUser } from '../contexts/AuthContext'
import {
  ChevronDown, Eye, LayoutDashboard, Factory, ShieldCheck,
  Settings, Users, ShoppingCart, Truck, DollarSign, Wrench,
  FlaskConical, BarChart3,
} from 'lucide-react'

// ── Lazy imports de dashboards ────────────────────────────────────────────────
const ExecutiveDashboard           = lazy(() => import('./ExecutiveDashboard'))
const ManagementDashboard          = lazy(() => import('./ManagementDashboard'))
const ProductionDashboard          = lazy(() => import('./ProductionDashboard'))
const QualityDashboard             = lazy(() => import('./QualityDashboard'))
const EngineeringWorkflowDashboard = lazy(() => import('./EngineeringWorkflowDashboard'))
const GmaoDashboard                = lazy(() => import('./GmaoDashboard'))
const CommercialDashboard          = lazy(() => import('./CommercialDashboard'))
const RrhhDashboard                = lazy(() => import('./RrhhDashboard'))
const LogisticsDashboard           = lazy(() => import('./LogisticsDashboard'))
const FinanceDashboard             = lazy(() => import('./FinanceDashboard'))
const ProcurementDashboard         = lazy(() => import('./ProcurementDashboard'))
const Dashboard                    = lazy(() => import('./Dashboard'))

// ── Tipos ─────────────────────────────────────────────────────────────────────

/** Identificadores internos de cada vista de dashboard */
type DashboardId =
  | 'executive'
  | 'management'
  | 'production'
  | 'quality'
  | 'engineering'
  | 'maintenance'
  | 'commercial'
  | 'rrhh'
  | 'logistics'
  | 'finance'
  | 'procurement'
  | 'general'

interface DashboardOption {
  id: DashboardId
  labelKey: string         // clave i18n dentro de dashboardRouter
  icon: typeof Factory
  minLevel: number         // nivel minimo de seguridad para ver esta opcion
}

// ── Catalogo de opciones ──────────────────────────────────────────────────────

const DASHBOARD_OPTIONS: DashboardOption[] = [
  { id: 'executive',    labelKey: 'viewExecutive',    icon: BarChart3,      minLevel: 5 },
  { id: 'management',   labelKey: 'viewManagement',   icon: LayoutDashboard, minLevel: 4 },
  { id: 'production',   labelKey: 'viewProduction',   icon: Factory,        minLevel: 3 },
  { id: 'quality',      labelKey: 'viewQuality',      icon: ShieldCheck,    minLevel: 3 },
  { id: 'engineering',  labelKey: 'viewEngineering',  icon: Settings,       minLevel: 3 },
  { id: 'maintenance',  labelKey: 'viewMaintenance',  icon: Wrench,         minLevel: 3 },
  { id: 'commercial',   labelKey: 'viewCommercial',   icon: ShoppingCart,   minLevel: 3 },
  { id: 'rrhh',         labelKey: 'viewRrhh',         icon: Users,          minLevel: 3 },
  { id: 'logistics',    labelKey: 'viewLogistics',    icon: Truck,          minLevel: 3 },
  { id: 'finance',      labelKey: 'viewFinance',      icon: DollarSign,     minLevel: 4 },
  { id: 'procurement',  labelKey: 'viewProcurement',  icon: FlaskConical,   minLevel: 3 },
  { id: 'general',      labelKey: 'viewGeneral',      icon: LayoutDashboard, minLevel: 1 },
]

// ── Helpers ───────────────────────────────────────────────────────────────────

/** Normaliza el nombre del departamento para comparacion segura */
function normalizeDept(dept: string | null | undefined): string {
  if (!dept) return ''
  return dept
    .toLowerCase()
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '') // quitar acentos
    .trim()
}

/** Determina el dashboard por defecto segun el perfil del usuario */
function getDefaultDashboard(user: AuthUser): DashboardId {
  // Nivel 5 (admin/direccion) -> ejecutivo con todos los KPIs
  if (user.security_level >= 5) {
    return 'executive'
  }

  const dept = normalizeDept(user.department_name)

  // Mapeo departamento -> dashboard
  if (dept.includes('produccion') || dept.includes('production')) return 'production'
  if (dept.includes('ingenieria') || dept.includes('engineering'))  return 'engineering'
  if (dept.includes('calidad')    || dept.includes('quality'))      return 'quality'
  if (dept.includes('mantenimiento') || dept.includes('maintenance')) return 'maintenance'
  if (dept.includes('comercial')  || dept.includes('commercial') || dept.includes('ventas')) return 'commercial'
  if (dept.includes('rrhh')       || dept.includes('recursos humanos') || dept.includes('hr')) return 'rrhh'
  if (dept.includes('finanzas')   || dept.includes('financiero') || dept.includes('finance')) return 'finance'
  if (dept.includes('logistica')  || dept.includes('logistics') || dept.includes('almacen')) return 'logistics'
  if (dept.includes('compras')    || dept.includes('procurement') || dept.includes('aprovisionamiento')) return 'procurement'

  // Nivel 4 sin departamento reconocido -> gestion
  if (user.security_level >= 4) return 'management'

  // Operarios (nivel 1-2) -> portal general simplificado
  if (user.security_level <= 2) return 'general'

  // Tecnicos (nivel 3) sin departamento reconocido -> general
  return 'general'
}

// ── Componente de carga ───────────────────────────────────────────────────────

function DashboardSkeleton() {
  return (
    <div className="flex items-center justify-center h-64" aria-busy="true">
      <div className="animate-spin h-8 w-8 border-2 border-[#c8a96e] border-t-transparent rounded-full" />
    </div>
  )
}

// ── Selector "Ver como..." (solo para admins nivel 5) ────────────────────────

interface ViewAsSelectorProps {
  current: DashboardId
  userLevel: number
  onChange: (id: DashboardId) => void
}

function ViewAsSelector({ current, userLevel, onChange }: ViewAsSelectorProps) {
  const { t } = useTranslation('dashboardRouter')
  const [open, setOpen] = useState(false)

  const currentOption = DASHBOARD_OPTIONS.find(o => o.id === current)
  const Icon = currentOption?.icon ?? LayoutDashboard

  return (
    <div className="relative inline-block text-left">
      <button
        onClick={() => setOpen(prev => !prev)}
        className="flex items-center gap-2 px-3 py-1.5 rounded-lg bg-white/10 border border-white/20
                   text-white text-sm font-medium hover:bg-white/20 transition-colors"
        aria-haspopup="listbox"
        aria-expanded={open}
      >
        <Eye size={15} className="opacity-80" />
        <span className="hidden sm:inline">{t('viewAs')}: </span>
        <Icon size={15} />
        <span>{t(currentOption?.labelKey ?? 'viewGeneral')}</span>
        <ChevronDown size={14} className={`transition-transform ${open ? 'rotate-180' : ''}`} />
      </button>

      {open && (
        <>
          {/* Overlay para cerrar al hacer click fuera */}
          <div
            className="fixed inset-0 z-10"
            onClick={() => setOpen(false)}
            aria-hidden="true"
          />
          <ul
            role="listbox"
            className="absolute right-0 mt-1 w-52 rounded-xl bg-white shadow-xl border border-gray-200 z-20
                       py-1 text-sm text-gray-700 max-h-80 overflow-y-auto"
          >
            {DASHBOARD_OPTIONS.filter(o => o.minLevel <= userLevel).map(option => {
              const OptIcon = option.icon
              const isActive = option.id === current
              return (
                <li
                  key={option.id}
                  role="option"
                  aria-selected={isActive}
                  onClick={() => { onChange(option.id); setOpen(false) }}
                  className={`flex items-center gap-2 px-3 py-2 cursor-pointer transition-colors
                    ${isActive
                      ? 'bg-[#c8a96e]/10 text-[#a07840] font-semibold'
                      : 'hover:bg-gray-50'
                    }`}
                >
                  <OptIcon size={14} className="flex-shrink-0 text-[#c8a96e]" />
                  {t(option.labelKey)}
                </li>
              )
            })}
          </ul>
        </>
      )}
    </div>
  )
}

// ── Barra de cabecera con selector (solo admins) ──────────────────────────────

interface DashboardHeaderProps {
  user: AuthUser
  activeDashboard: DashboardId
  onChangeDashboard: (id: DashboardId) => void
}

function DashboardHeader({ user, activeDashboard, onChangeDashboard }: DashboardHeaderProps) {
  const { t } = useTranslation('dashboardRouter')

  // Solo mostramos la barra si el usuario es nivel 5 (puede ver todos)
  if (user.security_level < 5) return null

  return (
    <div className="flex items-center justify-between px-4 py-2 bg-gradient-to-r from-[#1a1a2e] to-[#2d2d4e] rounded-xl mb-4 shadow">
      <span className="text-white/70 text-xs font-medium tracking-wide uppercase">
        {t('adminView')}
      </span>
      <ViewAsSelector
        current={activeDashboard}
        userLevel={user.security_level}
        onChange={onChangeDashboard}
      />
    </div>
  )
}

// ── Renderizador del dashboard activo ─────────────────────────────────────────

function ActiveDashboard({ id }: { id: DashboardId }) {
  switch (id) {
    case 'executive':   return <ExecutiveDashboard />
    case 'management':  return <ManagementDashboard />
    case 'production':  return <ProductionDashboard />
    case 'quality':     return <QualityDashboard />
    case 'engineering': return <EngineeringWorkflowDashboard />
    case 'maintenance': return <GmaoDashboard />
    case 'commercial':  return <CommercialDashboard />
    case 'rrhh':        return <RrhhDashboard />
    case 'logistics':   return <LogisticsDashboard />
    case 'finance':     return <FinanceDashboard />
    case 'procurement': return <ProcurementDashboard />
    case 'general':
    default:            return <Dashboard />
  }
}

// ── Componente principal ──────────────────────────────────────────────────────

export default function DashboardRouter() {
  const { t } = useTranslation('dashboardRouter')
  const { user, isLoading } = useAuth()

  // El estado de "Ver como..." solo existe mientras el componente esta montado.
  // Usamos null como sentinel para "todavia no inicializado" (se inicializa tras conocer al usuario).
  const [viewAsOverride, setViewAsOverride] = useState<DashboardId | null>(null)

  if (isLoading) {
    return (
      <div className="flex items-center justify-center h-64" aria-label={t('loading')}>
        <div className="animate-spin h-8 w-8 border-2 border-[#c8a96e] border-t-transparent rounded-full" />
      </div>
    )
  }

  if (!user) {
    return <Navigate to="/login" replace />
  }

  // ADR-010 A6.1: operarios L1-L2 sin departamento reconocido entran al /portal
  // (UI Zero-Typing simplificada con botones grandes) en vez de Dashboard generico.
  const defaultDashboard = getDefaultDashboard(user)
  if (defaultDashboard === 'general' && user.security_level <= 2) {
    return <Navigate to="/portal" replace />
  }

  // Vista activa: el override del admin (si lo ha seleccionado) o el predeterminado
  const activeDashboard = (user.security_level >= 5 && viewAsOverride !== null)
    ? viewAsOverride
    : defaultDashboard

  return (
    <div className="w-full">
      <DashboardHeader
        user={user}
        activeDashboard={activeDashboard}
        onChangeDashboard={setViewAsOverride}
      />
      <Suspense fallback={<DashboardSkeleton />}>
        <ActiveDashboard id={activeDashboard} />
      </Suspense>
    </div>
  )
}
