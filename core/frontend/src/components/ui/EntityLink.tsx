/**
 * EntityLink - Link circular entre entidades de PaverBD.
 * Renderiza un texto clickable que navega a la página de detalle de la entidad.
 * Si no hay ID, muestra el texto como plain text (sin crash).
 * Si el usuario no tiene nivel suficiente, muestra texto plano con tooltip.
 */
import { useNavigate } from 'react-router-dom'
import {
  Wrench, Package, ClipboardList, Factory, Users, Truck, Box, Cpu, FileText, Cog,
  BookOpen, Video, FolderKanban, FileSpreadsheet, ShoppingCart, FlaskConical,
  AlertTriangle, Shield, BarChart3, Layers, Lightbulb, Hexagon, HardHat,
  Target, Calculator, LayoutTemplate,
} from 'lucide-react'
import { useAuth } from '../../contexts/AuthContext'

type EntityType =
  | 'die' | 'work-order' | 'manufacturing-order' | 'spare-part'
  | 'product' | 'supplier' | 'machine' | 'raw-material'
  | 'document' | 'cnc-program' | 'component' | 'staff'
  | 'knowledge' | 'meeting' | 'external-project' | 'quotation'
  | 'order' | 'simulation' | 'claim' | 'ncr' | 'amfe'
  | 'ppap' | 'nc' | '8d-report' | 'production-order'
  | 'strip-design' | 'feasibility' | 'budget' | 'rdi-project'
  | 'him' | 'machining-template'

const entityConfig: Record<EntityType, { path: string; icon: typeof Wrench; color: string; minLevel: number }> = {
  'die':                  { path: '/dies',                    icon: Cog,            color: 'text-blue-600 hover:text-blue-800',      minLevel: 1 },
  'work-order':           { path: '/work-orders',             icon: ClipboardList,  color: 'text-indigo-600 hover:text-indigo-800',  minLevel: 1 },
  'manufacturing-order':  { path: '/manufacturing-orders',    icon: Factory,        color: 'text-purple-600 hover:text-purple-800',  minLevel: 1 },
  'spare-part':           { path: '/spare-parts',             icon: Package,        color: 'text-teal-600 hover:text-teal-800',      minLevel: 1 },
  'product':              { path: '/products',                icon: Box,            color: 'text-green-600 hover:text-green-800',    minLevel: 1 },
  'supplier':             { path: '/suppliers',               icon: Truck,          color: 'text-orange-600 hover:text-orange-800',  minLevel: 2 },
  'machine':              { path: '/machines',                icon: Cpu,            color: 'text-red-600 hover:text-red-800',        minLevel: 2 },
  'raw-material':         { path: '/raw-materials',           icon: Package,        color: 'text-amber-600 hover:text-amber-800',    minLevel: 1 },
  'document':             { path: '/documents',               icon: FileText,       color: 'text-gray-600 hover:text-gray-800',      minLevel: 1 },
  'cnc-program':          { path: '/cnc-programs',            icon: Cpu,            color: 'text-cyan-600 hover:text-cyan-800',      minLevel: 2 },
  'component':            { path: '/spare-parts',             icon: Wrench,         color: 'text-pink-600 hover:text-pink-800',      minLevel: 1 },
  'staff':                { path: '/rrhh/staff',              icon: Users,          color: 'text-violet-600 hover:text-violet-800',  minLevel: 2 },
  'knowledge':            { path: '/knowledge',               icon: BookOpen,       color: 'text-emerald-600 hover:text-emerald-800',minLevel: 1 },
  'meeting':              { path: '/meetings',                icon: Video,          color: 'text-sky-600 hover:text-sky-800',        minLevel: 2 },
  'external-project':     { path: '/external-projects',       icon: FolderKanban,   color: 'text-lime-600 hover:text-lime-800',      minLevel: 2 },
  'quotation':            { path: '/quotations',              icon: FileSpreadsheet,color: 'text-yellow-600 hover:text-yellow-800',  minLevel: 2 },
  'order':                { path: '/orders',                  icon: ShoppingCart,   color: 'text-rose-600 hover:text-rose-800',      minLevel: 2 },
  'simulation':           { path: '/simulations',             icon: FlaskConical,   color: 'text-fuchsia-600 hover:text-fuchsia-800',minLevel: 3 },
  'claim':                { path: '/commercial/claims',       icon: AlertTriangle,  color: 'text-red-500 hover:text-red-700',        minLevel: 2 },
  'ncr':                  { path: '/quality/ncr',             icon: Shield,         color: 'text-red-600 hover:text-red-800',        minLevel: 2 },
  'amfe':                 { path: '/quality/amfe',            icon: BarChart3,      color: 'text-orange-500 hover:text-orange-700',  minLevel: 3 },
  'ppap':                 { path: '/quality/ppap',            icon: Shield,         color: 'text-blue-500 hover:text-blue-700',      minLevel: 3 },
  'nc':                   { path: '/quality/reactive/nc',     icon: AlertTriangle,  color: 'text-amber-500 hover:text-amber-700',    minLevel: 2 },
  '8d-report':            { path: '/quality/reactive/8d',     icon: Target,         color: 'text-red-500 hover:text-red-700',        minLevel: 2 },
  'production-order':     { path: '/production/orders',       icon: Factory,        color: 'text-indigo-500 hover:text-indigo-700',  minLevel: 1 },
  'strip-design':         { path: '/strip-designs',           icon: Layers,         color: 'text-teal-500 hover:text-teal-700',      minLevel: 2 },
  'feasibility':          { path: '/engineering/feasibility', icon: Lightbulb,      color: 'text-green-500 hover:text-green-700',    minLevel: 3 },
  'budget':               { path: '/engineering/budget',      icon: Calculator,     color: 'text-yellow-500 hover:text-yellow-700',  minLevel: 3 },
  'rdi-project':          { path: '/rdi/project',             icon: Hexagon,        color: 'text-purple-500 hover:text-purple-700',  minLevel: 3 },
  'him':                  { path: '/him',                     icon: HardHat,        color: 'text-orange-600 hover:text-orange-800',  minLevel: 3 },
  'machining-template':   { path: '/machining-templates',     icon: LayoutTemplate, color: 'text-cyan-600 hover:text-cyan-800',       minLevel: 2 },
}

interface EntityLinkProps {
  type: EntityType
  id?: string | null
  label?: string | null
  fallback?: string
  showIcon?: boolean
  className?: string
  /** For detail routes like /spare-parts/detail/{id} */
  detailPrefix?: string
  /** Si true, siempre muestra texto plano (útil en exportación PDF o impresión) */
  forceText?: boolean
}

export default function EntityLink({
  type, id, label, fallback = '-', showIcon = true, className = '', detailPrefix, forceText = false,
}: EntityLinkProps) {
  const navigate = useNavigate()
  const { user } = useAuth()
  const config = entityConfig[type]
  const userLevel = user?.security_level ?? 0

  if (!id || !label) {
    return <span className={`text-gray-500 dark:text-gray-400 ${className}`}>{label || fallback}</span>
  }

  // Sin permiso o modo texto forzado: texto plano sin link
  if (forceText || userLevel < config.minLevel) {
    const Icon = config.icon
    return (
      <span
        className={`text-gray-600 dark:text-gray-300 ${className}`}
        title={forceText ? undefined : `Nivel ${config.minLevel} requerido`}
      >
        {showIcon && <Icon size={12} className="inline mr-1 flex-shrink-0 opacity-40" />}
        {label}
      </span>
    )
  }

  // Con permiso: link normal
  const Icon = config.icon
  const path = detailPrefix
    ? `${config.path}/${detailPrefix}/${id}`
    : `${config.path}/${id}`

  return (
    <button
      onClick={(e) => { e.stopPropagation(); navigate(path) }}
      className={`inline-flex items-center gap-1 font-medium underline decoration-dotted underline-offset-2 transition-colors cursor-pointer ${config.color} ${className}`}
      title={`Ver ${label}`}
    >
      {showIcon && <Icon size={12} className="flex-shrink-0" />}
      <span className="truncate">{label}</span>
    </button>
  )
}

/** Versión compacta sin icono para usar dentro de tablas */
export function EntityLinkCompact(props: Omit<EntityLinkProps, 'showIcon'>) {
  return <EntityLink {...props} showIcon={false} />
}
