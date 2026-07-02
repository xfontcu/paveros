/**
 * MainLayout - PaverBD
 * Rediseño: sidebar 6 grupos + header con selectores empresa/dpto + panel IA lateral
 *
 * Layout:
 * ┌─────────────────────────────────────────────────────┐
 * │ PAVER  │ [Empresa v] [Dpto v]  │ Notif │ Usuario   │  Header
 * ├────────┼───────────────────────┼───────────────────┤
 * │ SIDEBAR│    MAIN CONTENT       │ IA LOCAL          │
 * │6 groups│                       │ (siempre visible)  │
 * └────────┴───────────────────────┴───────────────────┘
 */
import { useState, useEffect, lazy, Suspense } from 'react'
import { NavLink, Outlet, useLocation } from 'react-router-dom'
import { clsx } from 'clsx'
import { useTranslation } from 'react-i18next'
import { Tooltip } from 'antd'
import { useAuth } from '../contexts/AuthContext'
import { useApp } from '../contexts/AppContext'
import { changeLanguage } from '../i18n'
import api from '../services/api/core'
// Componentes del header: lazy-load para no bloquear el render inicial del layout
const NotificationBell = lazy(() => import('../components/NotificationBell'))
const ThemeToggle = lazy(() => import('../components/ThemeToggle'))
const DeviceProfileSelector = lazy(() => import('../components/common/DeviceProfileSelector'))
const NexusAiWidgetsBar = lazy(() => import('../components/common/NexusAiWidgetsBar'))
import { useEditMode } from '../contexts/EditModeContext'
import EditableLabel from '../components/EditableLabel'
import { useActiveSidebarRoutes } from '../hooks/useActiveSidebarRoutes'
import { useSidebarAccessMap } from '../hooks/useSidebarAccessMap'
// AiPanel (~30KB con sub-package: MessageBubble, useAiChat, types).
// Lazy-load saca peso del bundle inicial. Se carga cuando aiPanelOpen en su propio render.
const AiPanel = lazy(() => import('../components/AiPanel'))
// V513 panels redimensionables persistentes 2026-05-27 (CSS drag handle nativo +
// usePanelLayout localStorage+BD sync; PanelGroup v4 librería rollback por bug
// entrada/salida condicional del AiPanel tras toggle).
import usePanelLayout from '../hooks/usePanelLayout'
import { TutorialProvider } from '../contexts/TutorialContext'
import Breadcrumbs from '../components/ui/Breadcrumbs'
import {
  Menu, X, ChevronLeft, LogOut, Shield, Lock, WifiOff, Heart, Network, Edit3,
  // Grupo MI TRABAJO
  MonitorCheck, ClipboardList, BookOpen, Clock,
  // Grupo PLANTA
  Factory, Package, Activity, Cog, Radio, Warehouse, Gauge, LayoutDashboard,
  // Grupo Ingeniería
  Wrench, Cpu, Globe, Languages, Workflow, Sparkles, Calculator, Layers, Palette, Briefcase, FileSearch, Upload, Scissors,
  // Grupo CALIDAD + Approvals
  ShieldAlert, FlaskConical, FileWarning, AlertOctagon, Fingerprint, BarChart3, FileCheck, CheckCircle,
  // Grupo NEGOCIO
  FileText, ShoppingCart, DollarSign, Banknote, Receipt, UserCog, Users, Truck, Lightbulb, ArrowUpDown,
  // Grupo DATOS MAESTROS
  Database, Settings,
  // Grupo SISTEMA
  Brain, MessageSquare, Stethoscope, Leaf, ShieldCheck, HardDrive,
  Monitor, Home, Terminal, GitBranch, TrendingUp, Mic,
  // Header
  Building2, ChevronDown,
  type LucideIcon,
} from 'lucide-react'

interface NavItem {
  to: string
  icon: LucideIcon
  labelKey: string
  minLevel: number
}

interface NavSubGroup {
  labelKey: string
  icon: LucideIcon
  minLevel: number
  items: NavItem[]
}

interface NavGroup {
  titleKey: string
  icon: LucideIcon
  minLevel: number
  items?: NavItem[]
  subGroups?: NavSubGroup[]
}

const navGroups: NavGroup[] = [
  // ══════════════════════════════════════════════════════════════════
  // Flujo natural de un proyecto: Comercial → Ingeniería → Producción
  // → Calidad → Logística → Mantenimiento → Gestión → Sistema
  // ══════════════════════════════════════════════════════════════════

  // ── 1. MI TRABAJO (siempre visible, punto de entrada) ──
  {
    titleKey: 'sections.myWork',
    icon: Home,
    minLevel: 1,
    items: [
      { to: '/', icon: Home, labelKey: 'nav.home', minLevel: 1 },
      { to: '/task-queue', icon: ClipboardList, labelKey: 'nav.taskQueue', minLevel: 1 },
      { to: '/time-entry', icon: Clock, labelKey: 'nav.timeEntry', minLevel: 1 },
      { to: '/documents', icon: FileText, labelKey: 'nav.documents', minLevel: 1 },
      { to: '/suggestions', icon: Lightbulb, labelKey: 'nav.suggestions', minLevel: 1 },
      { to: '/suggestion-wall', icon: Lightbulb, labelKey: 'nav.suggestionWall', minLevel: 1 },
      { to: '/tutorials', icon: BookOpen, labelKey: 'nav.tutorials', minLevel: 1 },
      { to: '/manual-Compañero', icon: BookOpen, labelKey: 'nav.companion', minLevel: 1 },
    ],
  },

  // ── 2. COMERCIAL (oferta → pedido → seguimiento) ──
  {
    titleKey: 'sections.commercial',
    icon: Briefcase,
    minLevel: 2,
    subGroups: [
      {
        labelKey: 'sub.sales',
        icon: FileText,
        minLevel: 2,
        items: [
          { to: '/commercial/dashboard', icon: BarChart3, labelKey: 'nav.commercialDashboard', minLevel: 2 },
          { to: '/quotations', icon: FileText, labelKey: 'nav.quotations', minLevel: 2 },
          { to: '/commercial/quotation-editor', icon: FileText, labelKey: 'nav.quotationEditor', minLevel: 2 },
          { to: '/commercial/cost-estimates', icon: Receipt, labelKey: 'nav.costEstimates', minLevel: 3 },
          { to: '/orders', icon: ShoppingCart, labelKey: 'nav.orders', minLevel: 2 },
          { to: '/commercial/order-tracking', icon: Truck, labelKey: 'nav.orderTracking', minLevel: 2 },
          { to: '/commercial/claims', icon: AlertOctagon, labelKey: 'nav.clientClaims', minLevel: 2 },
        ],
      },
      {
        labelKey: 'sub.catalog',
        icon: Package,
        minLevel: 1,
        items: [
          { to: '/products', icon: Package, labelKey: 'nav.products', minLevel: 1 },
        ],
      },
    ],
  },

  // ── 3. INGENIERÍA (factibilidad → diseño → troquel → mecanizado) ──
  {
    titleKey: 'sections.engineering',
    icon: Cpu,
    minLevel: 1,
    subGroups: [
      {
        labelKey: 'sub.projects',
        icon: Briefcase,
        minLevel: 2,
        items: [
          { to: '/engineering/dashboard', icon: Workflow, labelKey: 'nav.engWorkflow', minLevel: 2 },
          { to: '/engineering/feasibility', icon: FileSearch, labelKey: 'nav.feasibility', minLevel: 2 },
          { to: '/engineering/budgets', icon: Calculator, labelKey: 'nav.dieBudgets', minLevel: 2 },
          { to: '/projects', icon: Briefcase, labelKey: 'nav.projects', minLevel: 2 },
          { to: '/external-projects', icon: Globe, labelKey: 'nav.externalProjects', minLevel: 2 },
          { to: '/engineering/projects', icon: Briefcase, labelKey: 'nav.designProjects', minLevel: 2 },
          { to: '/engineering-ops', icon: Cog, labelKey: 'nav.engineeringOps', minLevel: 2 },
          { to: '/rdi', icon: FlaskConical, labelKey: 'nav.rdi', minLevel: 2 },
        ],
      },
      {
        labelKey: 'sub.diesAndComponents',
        icon: Wrench,
        minLevel: 1,
        items: [
          { to: '/dashboard', icon: BarChart3, labelKey: 'nav.dashboard', minLevel: 1 },
          { to: '/dies', icon: Wrench, labelKey: 'nav.dies', minLevel: 1 },
          { to: '/components', icon: Package, labelKey: 'nav.components', minLevel: 1 },
          { to: '/spare-parts', icon: Package, labelKey: 'nav.sparePartsEng', minLevel: 1 },
          { to: '/spare-parts/new', icon: Package, labelKey: 'nav.createSparePart', minLevel: 2 },
          { to: '/raw-materials', icon: Layers, labelKey: 'nav.rawMaterials', minLevel: 2 },
          { to: '/engineering/drawings', icon: Layers, labelKey: 'nav.dieDrawings', minLevel: 2 },
          { to: '/engineering/client-docs', icon: FileText, labelKey: 'nav.clientDocs', minLevel: 2 },
          { to: '/engineering/technical-sheets', icon: ClipboardList, labelKey: 'nav.technicalSheets', minLevel: 2 },
          { to: '/quality/control-plans', icon: Shield, labelKey: 'nav.controlPlans', minLevel: 2 },
        ],
      },
      {
        labelKey: 'sub.visi',
        icon: Cpu,
        minLevel: 3,
        items: [
          { to: '/visi', icon: Cpu, labelKey: 'nav.visi', minLevel: 3 },
          { to: '/visi/colors', icon: Palette, labelKey: 'nav.visiColors', minLevel: 3 },
          { to: '/strip-designs', icon: Workflow, labelKey: 'nav.stripDesign', minLevel: 2 },
          { to: '/strip-designs/ia-proposal', icon: Sparkles, labelKey: 'nav.stripProposal', minLevel: 3 },
        ],
      },
      {
        labelKey: 'sub.machining',
        icon: Cpu,
        minLevel: 2,
        items: [
          { to: '/cnc-programs', icon: Cpu, labelKey: 'nav.cncPrograms', minLevel: 2 },
          { to: '/phases', icon: Factory, labelKey: 'nav.phases', minLevel: 3 },
          { to: '/machining-templates', icon: Factory, labelKey: 'nav.machiningTemplates', minLevel: 2 },
          { to: '/machining-estimate', icon: Calculator, labelKey: 'nav.machiningEstimate', minLevel: 2 },
          { to: '/cam-import', icon: Upload, labelKey: 'nav.camImport', minLevel: 2 },
        ],
      },
    ],
  },

  // ── 4. PRODUCCIÓN (OF → kiosco → prensa → OEE) ──
  {
    titleKey: 'sections.production',
    icon: Factory,
    minLevel: 1,
    subGroups: [
      {
        labelKey: 'sub.kiosks',
        icon: MonitorCheck,
        minLevel: 1,
        items: [
          { to: '/kiosk', icon: Monitor, labelKey: 'nav.kioskTaller', minLevel: 1 },
          { to: '/kiosk-3b', icon: MonitorCheck, labelKey: 'nav.kiosk', minLevel: 1 },
          { to: '/kiosk-production', icon: Gauge, labelKey: 'nav.kioskProduction', minLevel: 1 },
        ],
      },
      {
        labelKey: 'sub.orders',
        icon: Package,
        minLevel: 1,
        items: [
          { to: '/production', icon: Factory, labelKey: 'nav.production', minLevel: 1 },
          { to: '/production/orders', icon: Package, labelKey: 'nav.productionOrders', minLevel: 1 },
          { to: '/production/workcenters', icon: Gauge, labelKey: 'nav.workcenters', minLevel: 1 },
          { to: '/manufacturing-orders', icon: Factory, labelKey: 'nav.manufacturingOrders', minLevel: 1 },
          { to: '/kanban', icon: LayoutDashboard, labelKey: 'nav.kanban', minLevel: 2 },
          { to: '/approvals', icon: CheckCircle, labelKey: 'nav.approvals', minLevel: 2 },
        ],
      },
      {
        labelKey: 'sub.monitoring',
        icon: Activity,
        minLevel: 2,
        items: [
          { to: '/oee-dashboard', icon: Activity, labelKey: 'nav.oee', minLevel: 2 },
          { to: '/telemetry', icon: Activity, labelKey: 'nav.telemetry', minLevel: 2 },
          { to: '/machines', icon: Cog, labelKey: 'nav.machines', minLevel: 3 },
          { to: '/operator-machines', icon: Users, labelKey: 'nav.operatorMachines', minLevel: 2 },
          { to: '/iot-monitor', icon: Radio, labelKey: 'nav.iotMonitor', minLevel: 2 },
        ],
      },
    ],
  },

  // ── 5. CALIDAD (control → SPC → NC → PPAP → trazabilidad) ──
  {
    titleKey: 'sections.quality',
    icon: ShieldAlert,
    minLevel: 2,
    subGroups: [
      {
        labelKey: 'sub.control',
        icon: ShieldAlert,
        minLevel: 2,
        items: [
          { to: '/quality', icon: ShieldAlert, labelKey: 'nav.quality', minLevel: 2 },
          { to: '/quality/control-plans', icon: ClipboardList, labelKey: 'nav.controlPlans', minLevel: 2 },
          { to: '/quality/reactive/spc', icon: BarChart3, labelKey: 'nav.spcDashboard', minLevel: 2 },
          { to: '/quality/incoming', icon: Package, labelKey: 'nav.incomingQuality', minLevel: 2 },
          { to: '/quality/homologation', icon: FileCheck, labelKey: 'nav.homologation', minLevel: 2 },
          { to: '/traceability', icon: Fingerprint, labelKey: 'nav.traceability', minLevel: 2 },
        ],
      },
      {
        labelKey: 'sub.nonConformities',
        icon: AlertOctagon,
        minLevel: 2,
        items: [
          { to: '/quality/reactive', icon: Activity, labelKey: 'nav.qualityReactive', minLevel: 2 },
          { to: '/quality/ncr', icon: AlertOctagon, labelKey: 'nav.ncr', minLevel: 2 },
          { to: '/quality/amfe', icon: FileWarning, labelKey: 'nav.amfe', minLevel: 2 },
          { to: '/incidents', icon: AlertOctagon, labelKey: 'nav.incidents', minLevel: 2 },
        ],
      },
      {
        labelKey: 'sub.advanced',
        icon: FlaskConical,
        minLevel: 2,
        items: [
          { to: '/quality/advanced', icon: FlaskConical, labelKey: 'nav.qualityAdvanced', minLevel: 2 },
          { to: '/quality/ppap', icon: FileCheck, labelKey: 'nav.ppap', minLevel: 2 },
          { to: '/quality/vda-evidence', icon: ClipboardList, labelKey: 'nav.vdaEvidence', minLevel: 2 },
          { to: '/quality/vda', icon: Shield, labelKey: 'nav.vdaAudit', minLevel: 2 },
          { to: '/kpi', icon: BarChart3, labelKey: 'nav.kpi', minLevel: 2 },
          { to: '/safety/epis', icon: ShieldAlert, labelKey: 'nav.epiManagement', minLevel: 2 },
        ],
      },
      {
        labelKey: 'sub.documentation',
        icon: GitBranch,
        minLevel: 2,
        items: [
          { to: '/quality/cascade-dashboard', icon: Workflow, labelKey: 'nav.cascadeDashboard', minLevel: 2 },
          { to: '/quality/document-chain', icon: GitBranch, labelKey: 'nav.documentChain', minLevel: 2 },
          { to: '/quality/cascade-timeline', icon: Clock, labelKey: 'nav.cascadeTimeline', minLevel: 2 },
          { to: '/quality/document-types', icon: Cog, labelKey: 'nav.documentTypes', minLevel: 4 },
        ],
      },
    ],
  },

  // ── 6. LOGÍSTICA (expediciones → albaranes → producto acabado) ──
  {
    titleKey: 'sections.logistics',
    icon: Truck,
    minLevel: 2,
    items: [
      { to: '/logistics-dashboard', icon: BarChart3, labelKey: 'nav.logisticsDashboard', minLevel: 3 },
      { to: '/logistics/shipments', icon: Truck, labelKey: 'nav.shipments', minLevel: 2 },
      { to: '/logistics/delivery-notes', icon: FileText, labelKey: 'nav.deliveryNotes', minLevel: 2 },
      { to: '/logistics/finished-goods', icon: Warehouse, labelKey: 'nav.finishedGoods', minLevel: 2 },
      { to: '/logistics/shipping-v2', icon: Truck, labelKey: 'nav.shippingExpeditions', minLevel: 2 },
    ],
  },

  // ── 7. MANTENIMIENTO (OT troquel → recambios → predictivo) ──
  {
    titleKey: 'sections.maintenance',
    icon: Wrench,
    minLevel: 1,
    subGroups: [
      {
        labelKey: 'sub.maintenance',
        icon: Wrench,
        minLevel: 1,
        items: [
          { to: '/work-orders', icon: ClipboardList, labelKey: 'nav.workOrders', minLevel: 1 },
          { to: '/him', icon: Wrench, labelKey: 'nav.him', minLevel: 1 },
          { to: '/maintenance-kanban', icon: Wrench, labelKey: 'nav.maintenanceKanban', minLevel: 2 },
          { to: '/maintenance/gmao', icon: Settings, labelKey: 'nav.gmao', minLevel: 2 },
          { to: '/predictive-maintenance', icon: Activity, labelKey: 'nav.predictiveMaintenance', minLevel: 2 },
        ],
      },
      {
        labelKey: 'sub.warehouse',
        icon: Warehouse,
        minLevel: 1,
        items: [
          { to: '/stock', icon: Warehouse, labelKey: 'nav.stock', minLevel: 1 },
          { to: '/warehouse-inventory', icon: Package, labelKey: 'nav.warehouseInventory', minLevel: 2 },
          { to: '/spare-parts', icon: Package, labelKey: 'nav.spareParts', minLevel: 2 },
          { to: '/spare-parts/new', icon: Package, labelKey: 'nav.createSparePart', minLevel: 2 },
          { to: '/spare-parts/reorder', icon: ShoppingCart, labelKey: 'nav.reorderDrafts', minLevel: 2 },
          { to: '/spare-parts/certificates', icon: FileCheck, labelKey: 'nav.certificates', minLevel: 2 },
          { to: '/spare-parts/cannibalism', icon: Scissors, labelKey: 'nav.cannibalism', minLevel: 2 },
          { to: '/normalized-components', icon: Package, labelKey: 'nav.normalizedComponents', minLevel: 2 },
        ],
      },
    ],
  },

  // ── 8. GESTIÓN (compras + RRHH + finanzas + normativa) ──
  {
    titleKey: 'sections.management',
    icon: Building2,
    minLevel: 2,
    subGroups: [
      {
        labelKey: 'sub.purchasing',
        icon: ShoppingCart,
        minLevel: 2,
        items: [
          { to: '/suppliers', icon: Building2, labelKey: 'nav.suppliers', minLevel: 2 },
          { to: '/procurement', icon: ShoppingCart, labelKey: 'nav.procurement', minLevel: 2 },
          { to: '/procurement/subcontracting', icon: Truck, labelKey: 'nav.subcontracting', minLevel: 2 },
          { to: '/procurement/contracts', icon: FileText, labelKey: 'nav.supplierContracts', minLevel: 2 },
          { to: '/supply-chain', icon: Truck, labelKey: 'nav.supplyChain', minLevel: 2 },
        ],
      },
      {
        labelKey: 'sub.rrhh',
        icon: UserCog,
        minLevel: 2,
        items: [
          { to: '/rrhh', icon: UserCog, labelKey: 'nav.rrhh', minLevel: 4 },
          { to: '/rrhh/wellbeing', icon: Heart, labelKey: 'nav.wellbeing', minLevel: 1 },
          { to: '/staff-management', icon: Users, labelKey: 'nav.staffManagement', minLevel: 3 },
          { to: '/convenio', icon: FileText, labelKey: 'nav.convenioColectivo', minLevel: 3 },
          { to: '/department-relations', icon: ArrowUpDown, labelKey: 'nav.departmentRelations', minLevel: 3 },
        ],
      },
      {
        labelKey: 'sub.finance',
        icon: DollarSign,
        minLevel: 3,
        items: [
          { to: '/gct', icon: DollarSign, labelKey: 'nav.gct', minLevel: 3 },
          { to: '/costing', icon: Calculator, labelKey: 'nav.costing', minLevel: 3 },
          { to: '/financial/invoices', icon: Receipt, labelKey: 'nav.invoices', minLevel: 3 },
          { to: '/financial/accounts-receivable', icon: Banknote, labelKey: 'nav.accountsReceivable', minLevel: 3 },
          { to: '/payments', icon: Banknote, labelKey: 'nav.paymentTracking', minLevel: 3 },
          { to: '/financial/controller', icon: Shield, labelKey: 'nav.financialController', minLevel: 3 },
          { to: '/finance-dashboard', icon: Briefcase, labelKey: 'nav.financeDashboard', minLevel: 4 },
          { to: '/inter-company', icon: Building2, labelKey: 'nav.interCompany', minLevel: 3 },
          { to: '/sage', icon: ArrowUpDown, labelKey: 'nav.sageErp', minLevel: 3 },
        ],
      },
      {
        labelKey: 'sub.reports',
        icon: BarChart3,
        minLevel: 2,
        items: [
          { to: '/reports', icon: FileText, labelKey: 'nav.reports', minLevel: 2 },
          { to: '/reports/dashboard', icon: BarChart3, labelKey: 'nav.reportsDashboard', minLevel: 2 },
          { to: '/reporting/bi-dashboard', icon: BarChart3, labelKey: 'nav.biDashboard', minLevel: 2 },
          { to: '/management-dashboard', icon: Monitor, labelKey: 'nav.managementDashboard', minLevel: 4 },
          { to: '/executive-dashboard', icon: BarChart3, labelKey: 'nav.executiveDashboard', minLevel: 4 },
        ],
      },
      {
        labelKey: 'sub.standards',
        icon: ShieldCheck,
        minLevel: 2,
        items: [
          { to: '/compliance', icon: ShieldCheck, labelKey: 'nav.compliance', minLevel: 3 },
          { to: '/pre-auditoria', icon: ShieldCheck, labelKey: 'nav.preAudit', minLevel: 5 },
          { to: '/audit-portal', icon: ClipboardList, labelKey: 'nav.auditPortal', minLevel: 2 },
          { to: '/sustainability', icon: Leaf, labelKey: 'nav.sustainability', minLevel: 2 },
          { to: '/esg', icon: Leaf, labelKey: 'nav.esg', minLevel: 2 },
        ],
      },
    ],
  },

  // ── 9. SISTEMA (IA + colaboración + admin + datos maestros) ──
  {
    titleKey: 'sections.system',
    icon: Shield,
    minLevel: 2,
    subGroups: [
      {
        labelKey: 'sub.ai',
        icon: Brain,
        minLevel: 2,
        items: [
          { to: '/ai/analyzer', icon: Brain, labelKey: 'nav.aiAnalyzer', minLevel: 2 },
          { to: '/ai/natural-query', icon: MessageSquare, labelKey: 'nav.aiNaturalQuery', minLevel: 2 },
          { to: '/ai/it-chat', icon: Terminal, labelKey: 'nav.aiItChat', minLevel: 3 },
          { to: '/ai/db-admin', icon: Brain, labelKey: 'nav.aiDbAdmin', minLevel: 3 },
          { to: '/ai/permissions', icon: Brain, labelKey: 'nav.aiPermissions', minLevel: 4 },
          // STT V710 — Whisper local Zero-Typing (operario L1+)
          { to: '/stt', icon: Mic, labelKey: 'stt.title', minLevel: 1 },
        ],
      },
      {
        labelKey: 'sub.collaboration',
        icon: Clock,
        minLevel: 2,
        items: [
          { to: '/knowledge', icon: BookOpen, labelKey: 'nav.knowledge', minLevel: 2 },
          { to: '/meetings', icon: Clock, labelKey: 'nav.meetings', minLevel: 2 },
          { to: '/actions', icon: ClipboardList, labelKey: 'nav.actions', minLevel: 2 },
          { to: '/it/tickets', icon: Monitor, labelKey: 'nav.itTickets', minLevel: 2 },
        ],
      },
      {
        labelKey: 'sub.admin',
        icon: Shield,
        minLevel: 3,
        items: [
          { to: '/master-data', icon: Database, labelKey: 'nav.masterData', minLevel: 4 },
          { to: '/dome', icon: Shield, labelKey: 'nav.dome', minLevel: 5 },
          { to: '/security', icon: ShieldAlert, labelKey: 'nav.security', minLevel: 5 },
          { to: '/digital-thread', icon: Activity, labelKey: 'nav.digitalThread', minLevel: 3 },
          { to: '/simulations', icon: FlaskConical, labelKey: 'nav.simulations', minLevel: 3 },
          { to: '/simulation/capacity', icon: TrendingUp, labelKey: 'nav.capacitySimulation', minLevel: 3 },
          { to: '/activity-monitor', icon: Activity, labelKey: 'nav.activityMonitor', minLevel: 3 },
          { to: '/diagnostics', icon: Stethoscope, labelKey: 'nav.diagnostics', minLevel: 3 },
          { to: '/data-quality', icon: Database, labelKey: 'nav.dataQuality', minLevel: 3 },
          { to: '/automation', icon: Cog, labelKey: 'nav.automation', minLevel: 3 },
          { to: '/calculation-engines', icon: Cpu, labelKey: 'nav.calculationEngines', minLevel: 3 },
          { to: '/concilio-v27', icon: ShieldCheck, labelKey: 'nav.concilioV27', minLevel: 3 },
          { to: '/system/isa95', icon: Network, labelKey: 'nav.isa95', minLevel: 3 },
          { to: '/backups', icon: HardDrive, labelKey: 'nav.backups', minLevel: 5 },
          { to: '/admin/system', icon: Shield, labelKey: 'nav.systemAdmin', minLevel: 6 },
          { to: '/bd-maintenance', icon: Database, labelKey: 'nav.bdMaintenance', minLevel: 5 },
          { to: '/users', icon: Users, labelKey: 'nav.users', minLevel: 4 },
          { to: '/admin/user-management', icon: ShieldCheck, labelKey: 'nav.userRoleManagement', minLevel: 4 },
        ],
      },
    ],
  },
]

/** Flat list for bottom mobile nav */
const mobileNavItems: NavItem[] = [
  { to: '/', icon: Home, labelKey: 'nav.home', minLevel: 1 },
  { to: '/kiosk-3b', icon: MonitorCheck, labelKey: 'nav.kiosk', minLevel: 1 },
  { to: '/kiosk-production', icon: Gauge, labelKey: 'nav.kioskProduction', minLevel: 1 },
  { to: '/production', icon: Factory, labelKey: 'nav.production', minLevel: 1 },
  { to: '/work-orders', icon: ClipboardList, labelKey: 'nav.workOrders', minLevel: 1 },
  { to: '/quality', icon: ShieldAlert, labelKey: 'nav.quality', minLevel: 2 },
]

type SystemMode = 'IMPLEMENTACION' | 'Simulación' | 'REAL'

const modeBanner: Record<SystemMode, { bg: string; text: string; label: string }> = {
  IMPLEMENTACION: { bg: 'bg-amber-500', text: 'text-white', label: 'IMPLEMENTACIÓN' },
  Simulación:     { bg: 'bg-blue-500',  text: 'text-white', label: 'Simulación' },
  REAL:           { bg: 'bg-green-600',  text: 'text-white', label: 'Producción' },
}

// Company badge colors. Indexamos por código corto (GP/PV/RL/FT) o por id UUID
// si la company viene del API. Fallback a slate.
const companyColors: Record<string, string> = {
  // Códigos legacy + nuevos
  '10': 'bg-slate-600', '20': 'bg-blue-600', '30': 'bg-emerald-600', '40': 'bg-orange-500',
  GP: 'bg-slate-600',
  PV: 'bg-blue-600',
  RL: 'bg-emerald-600',
  FT: 'bg-orange-500',
  GRUPO: 'bg-slate-600',
  PAVER: 'bg-blue-600',
  RELEM: 'bg-emerald-600',
  FONTIME: 'bg-orange-500',
}

function getCompanyColor(c?: { id?: string | number; code?: string } | null): string {
  if (!c) return 'bg-slate-600'
  return companyColors[String(c.code || '')] || companyColors[String(c.id || '')] || 'bg-slate-600'
}


export default function MainLayout() {
  const { user, logout } = useAuth()
  const {
    activeCompany, activeDepartment, companies, departments,
    setActiveCompany, setActiveDepartment,
    sidebarCollapsed, setSidebarCollapsed,
    aiPanelOpen, setAiPanelOpen,
  } = useApp()
  const [sidebarOpen, setSidebarOpen] = useState(false)
  const { layout, setLayout } = usePanelLayout()  // V513 panels persistentes
  const location = useLocation()
  const [expandedGroups, setExpandedGroups] = useState<string[]>(() => {
    // Auto-expandir el grupo y subgrupo que contienen la ruta actual
    const allItems = (g: NavGroup) => [
      ...(g.items || []),
      ...(g.subGroups || []).flatMap(sg => sg.items),
    ]
    const active = navGroups.find(g => allItems(g).some(i => location.pathname === i.to || (i.to !== '/' && location.pathname.startsWith(i.to))))
    const activeSub = active?.subGroups?.find(sg => sg.items.some(i => location.pathname === i.to || (i.to !== '/' && location.pathname.startsWith(i.to))))
    const initial = active ? [active.titleKey] : ['sections.myWork']
    if (activeSub) initial.push(activeSub.labelKey)
    return initial
  })
  const [systemMode, setSystemMode] = useState<SystemMode | null>(null)
  const [companyDropdown, setCompanyDropdown] = useState(false)
  const [deptDropdown, setDeptDropdown] = useState(false)
  const [langDropdown, setLangDropdown] = useState(false)
  const [isOnline, setIsOnline] = useState(navigator.onLine)
  const { t, i18n: i18nInstance } = useTranslation()
  const { editMode, canEdit, toggleEditMode } = useEditMode()
  // BD-driven filter: rutas activas en nexus.sidebar_items.
  // L6 (Dios) bypass para min_security_level / required_permission (puede ver todo).
  // PERO el filtro de empresa (access_mode hidden por company_id) SE RESPETA tambien
  // para L6/L7: si Director cambia a Fontime, Ingenieria (custodia Paver) desaparece.
  // Doc Director 2026-05-21 + ADR-015 seccion 8.
  const activeRoutes = useActiveSidebarRoutes()
  const isL6 = (user?.security_level ?? 0) >= 6
  const { accessByRoute, accessByLabelKey, loading: accessLoading } = useSidebarAccessMap()
  const getRouteAccess = (to: string): 'editable' | 'readonly' | 'hidden' => {
    const info = accessByRoute.get(to)
    return info?.accessMode ?? 'editable'
  }
  const isRouteActive = (to: string) => {
    // Filtro empresa: aplica a TODOS incluyendo L6/L7 (no bypass).
    if (!accessLoading && accessByRoute.size > 0) {
      const info = accessByRoute.get(to)
      if (info && info.accessMode === 'hidden') return false
    }
    // Filtro legacy is_active BD: L6 bypass aqui sigue valido
    if (isL6) return true
    if (activeRoutes !== null && !activeRoutes.has(to)) return false
    return true
  }
  // Style gris para readonly visual (uso futuro — TS6133 fix)
  const _isRouteReadonly = (to: string) => getRouteAccess(to) === 'readonly'
  void _isRouteReadonly

  // Online/offline detection + replay offline queue on reconnect
  useEffect(() => {
    const handleOnline = () => {
      setIsOnline(true)
      // Tell service worker to replay queued mutations
      if (navigator.serviceWorker?.controller) {
        navigator.serviceWorker.controller.postMessage({ type: 'REPLAY_OFFLINE_QUEUE' })
      }
    }
    const handleOffline = () => setIsOnline(false)
    window.addEventListener('online', handleOnline)
    window.addEventListener('offline', handleOffline)
    return () => {
      window.removeEventListener('online', handleOnline)
      window.removeEventListener('offline', handleOffline)
    }
  }, [])

  // Cargar modo del sistema
  useEffect(() => {
    api.get('/dome/system-state')
      .then(res => setSystemMode(res.data.state_mode as SystemMode))
      .catch(() => setSystemMode('IMPLEMENTACION'))
  }, [])

  // Cerrar dropdowns al hacer click fuera
  useEffect(() => {
    const handleClick = () => { setCompanyDropdown(false); setDeptDropdown(false); setLangDropdown(false) }
    if (companyDropdown || deptDropdown || langDropdown) {
      document.addEventListener('click', handleClick)
      return () => document.removeEventListener('click', handleClick)
    }
  }, [companyDropdown, deptDropdown, langDropdown])

  const initials = user?.full_name
    ? user.full_name.split(' ').map(n => n[0]).join('').toUpperCase().slice(0, 2)
    : 'PV'

  const mode = systemMode ? modeBanner[systemMode] : null

  return (
    <TutorialProvider>
    <div className="flex h-screen w-screen overflow-x-hidden bg-gray-50">
      {/* Skip to content */}
      <a href="#main-content" className="sr-only focus:not-sr-only focus:absolute focus:z-50 focus:top-2 focus:left-2 focus:px-4 focus:py-2 focus:bg-paver-blue focus:text-white focus:rounded-lg focus:text-sm">
        Ir al contenido principal
      </a>

      {/* Overlay mobile */}
      {sidebarOpen && (
        <div className="fixed inset-0 bg-black/50 z-30 lg:hidden" onClick={() => setSidebarOpen(false)} />
      )}

      {/* ═══ SIDEBAR ═══ */}
      <nav aria-label="Menu principal" data-tour="sidebar" data-tutorial="sidebar" className={clsx(
        'fixed lg:static inset-y-0 left-0 z-40 flex flex-col bg-slate-900 text-white transition-all duration-300',
        sidebarCollapsed ? 'w-16' : 'w-56',
        sidebarOpen ? 'translate-x-0' : '-translate-x-full lg:translate-x-0'
      )}>
        {/* Logo */}
        <div className="flex items-center justify-between px-3 h-14 border-b border-white/5">
          <div className="flex items-center gap-2 min-w-0">
            <img src="/logo-paver.jpg" alt="Paver" className="w-8 h-8 rounded-lg object-contain bg-white/90 p-0.5 flex-shrink-0" />
            {!sidebarCollapsed && (
              <div className="min-w-0">
                <span className="text-base font-bold text-paver-gold leading-none block">PaverOS</span>
                <span className="text-[8px] text-gray-600 leading-none">by Fontcu</span>
              </div>
            )}
          </div>
          <div className="flex items-center gap-1 flex-shrink-0">
            <button onClick={() => setSidebarCollapsed(!sidebarCollapsed)} className="hidden lg:block p-1 hover:bg-white/10 rounded">
              <ChevronLeft size={16} className={clsx('transition-transform text-gray-600 dark:text-gray-300', sidebarCollapsed && 'rotate-180')} />
            </button>
            <button onClick={() => setSidebarOpen(false)} className="lg:hidden p-1 hover:bg-white/10 rounded">
              <X size={16} />
            </button>
          </div>
        </div>

        {/* Nav groups — desplegables por departamento */}
        <div className="flex-1 min-h-0 py-2 px-1.5 overflow-y-auto scrollbar-thin scrollbar-thumb-white/10">
          {navGroups.map(group => {
            // ADR-015 F4: ocultar GRUPO entero si su titleKey corresponde a un sidebar item BD hidden
            // (caso Ingeniería custodia Pàver: oculta el grupo y todos sus subitems hardcoded
            // cuando current_company != Pàver).
            const groupAccess = accessByLabelKey.get(group.titleKey)
            if (!accessLoading && groupAccess && groupAccess.accessMode === 'hidden') return null

            const allGroupItems = [
              ...(group.items || []),
              ...(group.subGroups || []).flatMap(sg => sg.items),
            ]
            const visibleAll = allGroupItems.filter(i => (user?.security_level ?? 0) >= i.minLevel && isRouteActive(i.to))
            if (visibleAll.length === 0) return null
            if ((user?.security_level ?? 0) < group.minLevel) return null
            const isExpanded = expandedGroups.includes(group.titleKey)
            const hasActiveChild = visibleAll.some(item => location.pathname === item.to || (item.to !== '/' && location.pathname.startsWith(item.to)))

            const toggleKey = (key: string) => setExpandedGroups(prev =>
              prev.includes(key) ? prev.filter(k => k !== key) : [...prev, key]
            )

            const renderNavItem = (item: NavItem, indent: number) => {
              // Tooltip ("ayuda del raton"): clave tip.<suffix> derivada del labelKey.
              // Si aun no hay texto traducido, degrada con elegancia (sin tooltip rico).
              const tipKey = item.labelKey.startsWith('nav.') ? 'tip.' + item.labelKey.slice(4) : null
              const tipText = tipKey ? t(tipKey) : ''
              const hasTip = !!tipKey && tipText !== tipKey
              const link = (
                <NavLink
                  key={item.to}
                  to={item.to}
                  end={item.to === '/'}
                  onClick={() => setSidebarOpen(false)}
                  title={sidebarCollapsed && !hasTip ? t(item.labelKey) : undefined}
                  data-tour={`nav-${item.to.replace(/\//g, '-').replace(/^-/, '')}`}
                  {...(item.to === '/work-orders' ? { 'data-tutorial': 'sidebar-ots' } : {})}
                  className={({ isActive }) => clsx(
                    'flex items-center gap-2.5 px-2.5 py-1.5 rounded-lg transition-colors text-[12px]',
                    isActive
                      ? 'bg-paver-gold/15 text-paver-gold font-semibold'
                      : 'text-gray-500 dark:text-gray-400 hover:bg-white/5 hover:text-gray-200',
                    sidebarCollapsed && 'justify-center px-0',
                    !sidebarCollapsed && (indent === 1 ? 'pl-5' : 'pl-8')
                  )}
                >
                  <item.icon size={15} className="flex-shrink-0" />
                  {!sidebarCollapsed && (
                    <EditableLabel
                      entityType="sidebar.item"
                      fieldKey={item.labelKey}
                      fallback={t(item.labelKey)}
                      className="truncate"
                    />
                  )}
                </NavLink>
              )
              if (!hasTip) return link
              return (
                <Tooltip
                  key={item.to}
                  placement="right"
                  mouseEnterDelay={0.45}
                  title={(
                    <div style={{ maxWidth: 260 }}>
                      <div style={{ fontWeight: 600, marginBottom: 2 }}>{t(item.labelKey)}</div>
                      <div style={{ fontSize: 12, opacity: 0.85 }}>{tipText}</div>
                    </div>
                  )}
                >
                  {link}
                </Tooltip>
              )
            }

            return (
              <div key={group.titleKey} className="mb-0.5">
                {/* Group header */}
                {!sidebarCollapsed ? (
                  <button
                    onClick={() => toggleKey(group.titleKey)}
                    className={clsx(
                      'w-full flex items-center gap-1.5 px-2.5 pt-2.5 pb-1 hover:bg-white/5 rounded-lg transition-colors group',
                      hasActiveChild && !isExpanded && 'bg-white/3'
                    )}
                  >
                    <group.icon size={12} className={clsx('transition-colors', hasActiveChild ? 'text-paver-gold' : 'text-gray-600 dark:text-gray-300 group-hover:text-gray-400')} />
                    <EditableLabel
                      entityType="sidebar.item"
                      fieldKey={group.titleKey}
                      fallback={t(group.titleKey)}
                      className={clsx(
                        'text-[10px] font-semibold tracking-wider uppercase select-none flex-1 text-left transition-colors',
                        hasActiveChild ? 'text-paver-gold' : 'text-gray-600 dark:text-gray-300 group-hover:text-gray-400'
                      )}
                    />
                    <ChevronDown size={12} className={clsx(
                      'text-gray-600 transition-transform duration-200',
                      !isExpanded && '-rotate-90'
                    )} />
                    {!isExpanded && hasActiveChild && (
                      <span className="w-1.5 h-1.5 rounded-full bg-paver-gold flex-shrink-0" />
                    )}
                  </button>
                ) : (
                  <div className="border-t border-white/5 my-1.5 mx-1" />
                )}
                {/* Group content */}
                {(isExpanded || sidebarCollapsed) && (
                  <div className={clsx('space-y-px', !sidebarCollapsed && 'mt-0.5')}>
                    {/* Direct items (no subgroup) */}
                    {(group.items || [])
                      .filter(item => (user?.security_level ?? 0) >= item.minLevel && isRouteActive(item.to))
                      .map(item => renderNavItem(item, 1))}
                    {/* SubGroups */}
                    {(group.subGroups || []).map(sub => {
                      const visibleSubItems = sub.items.filter(i => (user?.security_level ?? 0) >= i.minLevel && isRouteActive(i.to))
                      if (visibleSubItems.length === 0) return null
                      if ((user?.security_level ?? 0) < sub.minLevel) return null
                      const isSubExpanded = expandedGroups.includes(sub.labelKey)
                      const hasActiveSub = visibleSubItems.some(i => location.pathname === i.to || (i.to !== '/' && location.pathname.startsWith(i.to)))

                      if (sidebarCollapsed) {
                        return visibleSubItems.map(item => renderNavItem(item, 2))
                      }

                      return (
                        <div key={sub.labelKey}>
                          <button
                            onClick={() => toggleKey(sub.labelKey)}
                            className={clsx(
                              'w-full flex items-center gap-1.5 pl-5 pr-2.5 py-1.5 hover:bg-white/5 rounded-lg transition-colors group/sub',
                              hasActiveSub && !isSubExpanded && 'bg-white/3'
                            )}
                          >
                            <sub.icon size={13} className={clsx('transition-colors flex-shrink-0', hasActiveSub ? 'text-paver-gold/70' : 'text-gray-600 group-hover/sub:text-gray-500')} />
                            <span className={clsx(
                              'text-[11px] font-medium select-none flex-1 text-left transition-colors',
                              hasActiveSub ? 'text-paver-gold/80' : 'text-gray-600 dark:text-gray-300 group-hover/sub:text-gray-400'
                            )}>
                              <EditableLabel
                                entityType="sidebar.item"
                                fieldKey={sub.labelKey}
                                fallback={t(sub.labelKey)}
                              />
                            </span>
                            <ChevronDown size={10} className={clsx(
                              'text-gray-600 transition-transform duration-200',
                              !isSubExpanded && '-rotate-90'
                            )} />
                            {!isSubExpanded && hasActiveSub && (
                              <span className="w-1 h-1 rounded-full bg-paver-gold/70 flex-shrink-0" />
                            )}
                          </button>
                          {isSubExpanded && (
                            <div className="space-y-px">
                              {visibleSubItems.map(item => renderNavItem(item, 2))}
                            </div>
                          )}
                        </div>
                      )
                    })}
                  </div>
                )}
              </div>
            )
          })}
        </div>

        {/* User + Logout — identidad NO se muestra en MODO IMPLEMENTACION
            (modo demo/configuración sin exponer datos personales) */}
        <div className="border-t border-white/5">
          {!sidebarCollapsed && user && systemMode !== 'IMPLEMENTACION' && (
            <div className="px-3 py-2 flex items-center gap-2">
              <div className="w-7 h-7 bg-paver-gold/20 rounded-full flex items-center justify-center text-paver-gold text-[10px] font-bold flex-shrink-0">
                {initials}
              </div>
              <div className="min-w-0 flex-1">
                <p className="text-[11px] font-medium text-gray-300 truncate">{user.full_name}</p>
                <p className="text-[9px] text-gray-600 truncate">L{user.security_level} · {user.role_code}</p>
              </div>
            </div>
          )}
          {/* GDPR self-service links */}
          <div className="flex flex-col border-t border-white/5 pt-1">
            <NavLink
              to="/privacy-policy"
              onClick={() => setSidebarOpen(false)}
              className={({ isActive }) => clsx(
                'flex items-center gap-2 px-3 py-1.5 text-[10px] transition-colors',
                isActive ? 'text-paver-gold' : 'text-gray-600 dark:text-gray-500 hover:bg-white/5 hover:text-gray-300',
              )}
              title="Politica de Privacidad"
            >
              <Shield size={12} />
              {!sidebarCollapsed && <span>Mi Privacidad</span>}
            </NavLink>
            <NavLink
              to="/profile/gdpr"
              onClick={() => setSidebarOpen(false)}
              className={({ isActive }) => clsx(
                'flex items-center gap-2 px-3 py-1.5 text-[10px] transition-colors',
                isActive ? 'text-paver-gold' : 'text-gray-600 dark:text-gray-500 hover:bg-white/5 hover:text-gray-300',
              )}
              title="Consentimiento GDPR"
            >
              <ShieldCheck size={12} />
              {!sidebarCollapsed && <span>Consentimiento GDPR</span>}
            </NavLink>
            <NavLink
              to="/my-sessions"
              onClick={() => setSidebarOpen(false)}
              className={({ isActive }) => clsx(
                'flex items-center gap-2 px-3 py-1.5 text-[10px] transition-colors',
                isActive ? 'text-paver-gold' : 'text-gray-600 dark:text-gray-500 hover:bg-white/5 hover:text-gray-300',
              )}
              title="Mis Sesiones"
            >
              <Monitor size={12} />
              {!sidebarCollapsed && <span>Mis Sesiones</span>}
            </NavLink>
            <NavLink
              to="/my/biometric-credentials"
              onClick={() => setSidebarOpen(false)}
              className={({ isActive }) => clsx(
                'flex items-center gap-2 px-3 py-1.5 text-[10px] transition-colors',
                isActive ? 'text-paver-gold' : 'text-gray-600 dark:text-gray-500 hover:bg-white/5 hover:text-gray-300',
              )}
              title="Credenciales Biometricas"
            >
              <Fingerprint size={12} />
              {!sidebarCollapsed && <span>Biometria</span>}
            </NavLink>
          </div>
          <div className="flex border-t border-white/5">
            <NavLink
              to="/change-password"
              onClick={() => setSidebarOpen(false)}
              className={({ isActive }) => clsx(
                'flex-1 flex items-center justify-center gap-2 py-2 text-[11px] transition-colors',
                isActive ? 'text-paver-gold' : 'text-gray-600 dark:text-gray-300 hover:bg-white/5 hover:text-gray-300',
              )}
              title="Cambiar password"
            >
              <Lock size={14} />
              {!sidebarCollapsed && <span>Password</span>}
            </NavLink>
            <button
              onClick={logout}
              className="flex-1 flex items-center justify-center gap-2 py-2 text-[11px] text-gray-600 dark:text-gray-300 hover:bg-red-500/10 hover:text-red-400 transition-colors"
              title="Cerrar sesion"
            >
              <LogOut size={14} />
              {!sidebarCollapsed && <span>Salir</span>}
            </button>
          </div>
        </div>
      </nav>

      {/* ═══ CENTER: Header + Content ═══ */}
      <div className="flex-1 flex flex-col min-w-0">
        {/* ═══ HEADER ═══ */}
        <header className="h-14 bg-white dark:bg-dark-surface border-b border-gray-200 dark:border-dark-border flex items-center justify-between px-3 lg:px-4 flex-shrink-0 transition-colors">
          {/* Left: hamburger + company/dept selectors */}
          <div className="flex items-center gap-2">
            <button
              onClick={() => {
                if (window.innerWidth < 1024) {
                  setSidebarOpen(v => !v)
                } else {
                  setSidebarCollapsed(!sidebarCollapsed)
                }
              }}
              className="p-1.5 hover:bg-gray-100 dark:hover:bg-dark-elevated rounded-lg"
              title="Alternar menu lateral"
              aria-label="Alternar menu lateral"
            >
              <Menu size={20} />
            </button>

            {/* Company selector */}
            <div className="relative" data-tour="company-selector">
              <button
                onClick={(e) => { e.stopPropagation(); setCompanyDropdown(!companyDropdown); setDeptDropdown(false) }}
                className="flex items-center gap-2 px-3 py-1.5 rounded-lg hover:bg-gray-50 dark:hover:bg-dark-elevated border border-gray-200 dark:border-dark-border transition-colors"
              >
                <Building2 size={14} className="text-gray-500 dark:text-gray-400" />
                <span className={clsx(
                  'text-xs font-medium px-1.5 py-0.5 rounded text-white',
                  getCompanyColor(activeCompany)
                )}>
                  {activeCompany?.short_name || 'Grupo'}
                </span>
                <ChevronDown size={12} className="text-gray-400 dark:text-dark-muted" />
              </button>
              {companyDropdown && (
                <div className="absolute top-full left-0 mt-1 w-48 bg-white dark:bg-dark-elevated rounded-lg shadow-lg border border-gray-200 dark:border-dark-border py-1 z-50">
                  <button
                    onClick={() => { setActiveCompany(null); setCompanyDropdown(false) }}
                    className={clsx(
                      'w-full text-left px-3 py-2 text-xs hover:bg-gray-50 flex items-center gap-2',
                      !activeCompany && 'bg-gray-50 font-semibold'
                    )}
                  >
                    <span className="w-2 h-2 rounded-full bg-slate-600" />
                    Todas (Grupo Paver)
                  </button>
                  {companies.filter(c => c.code !== 'GP' && String(c.id) !== 'GRUPO' && String(c.id) !== '10').map(c => (
                    <button
                      key={String(c.id)}
                      onClick={() => { setActiveCompany(c); setCompanyDropdown(false) }}
                      className={clsx(
                        'w-full text-left px-3 py-2 text-xs hover:bg-gray-50 flex items-center gap-2',
                        activeCompany?.id === c.id && 'bg-gray-50 font-semibold'
                      )}
                    >
                      <span className={clsx('w-2 h-2 rounded-full', getCompanyColor(c))} />
                      {c.name}
                    </button>
                  ))}
                </div>
              )}
            </div>

            {/* Department selector */}
            {activeCompany && activeCompany.code !== 'GP' && String(activeCompany.id) !== 'GRUPO' && String(activeCompany.id) !== '10' && (
              <div className="relative hidden sm:block">
                <button
                  onClick={(e) => { e.stopPropagation(); setDeptDropdown(!deptDropdown); setCompanyDropdown(false) }}
                  className="flex items-center gap-2 px-3 py-1.5 rounded-lg hover:bg-gray-50 border border-gray-200 transition-colors"
                >
                  <span className="text-xs text-gray-600">
                    {activeDepartment?.name || 'Todos los dptos'}
                  </span>
                  <ChevronDown size={12} className="text-gray-500 dark:text-gray-400" />
                </button>
                {deptDropdown && (
                  <div className="absolute top-full left-0 mt-1 w-44 bg-white rounded-lg shadow-lg border border-gray-200 py-1 z-50">
                    <button
                      onClick={() => { setActiveDepartment(null); setDeptDropdown(false) }}
                      className={clsx(
                        'w-full text-left px-3 py-2 text-xs hover:bg-gray-50',
                        !activeDepartment && 'bg-gray-50 font-semibold'
                      )}
                    >
                      Todos los departamentos
                    </button>
                    {departments.map(d => (
                      <button
                        key={d.id}
                        onClick={() => { setActiveDepartment(d); setDeptDropdown(false) }}
                        className={clsx(
                          'w-full text-left px-3 py-2 text-xs hover:bg-gray-50',
                          activeDepartment?.id === d.id && 'bg-gray-50 font-semibold'
                        )}
                      >
                        {d.name}
                      </button>
                    ))}
                  </div>
                )}
              </div>
            )}

            {/* Language selector */}
            <div className="relative hidden sm:block">
              <button
                onClick={(e) => { e.stopPropagation(); setLangDropdown(!langDropdown); setCompanyDropdown(false); setDeptDropdown(false) }}
                className="flex items-center gap-1.5 px-2 py-1.5 rounded-lg hover:bg-gray-50 dark:hover:bg-dark-elevated border border-gray-200 dark:border-dark-border transition-colors"
                title="Idioma / Language"
              >
                <Languages size={14} className="text-gray-400 dark:text-dark-muted" />
                <span className="text-xs font-medium text-gray-600 dark:text-dark-text">
                  {i18nInstance.language.toUpperCase()}
                </span>
                <ChevronDown size={10} className="text-gray-400 dark:text-dark-muted" />
              </button>
              {langDropdown && (
                <div className="absolute top-full left-0 mt-1 w-36 bg-white dark:bg-dark-elevated rounded-lg shadow-lg border border-gray-200 dark:border-dark-border py-1 z-50">
                  {[
                    { code: 'ca', label: 'Catala' },
                    { code: 'es', label: 'Castellano' },
                    { code: 'en', label: 'English' },
                    { code: 'pt', label: 'Portugues' },
                  ].map(lang => (
                    <button
                      key={lang.code}
                      onClick={() => { changeLanguage(lang.code); setLangDropdown(false) }}
                      className={clsx(
                        'w-full text-left px-3 py-2 text-xs hover:bg-gray-50 flex items-center justify-between',
                        i18nInstance.language === lang.code && 'bg-gray-50 font-semibold'
                      )}
                    >
                      <span>{lang.label}</span>
                      <span className="text-[10px] text-gray-500 dark:text-gray-400 font-mono">{lang.code.toUpperCase()}</span>
                    </button>
                  ))}
                </div>
              )}
            </div>
          </div>

          {/* Right: mode badge + notifications + user */}
          <div className="flex items-center gap-2">
            {/* AI panel toggle */}
            <button
              onClick={() => setAiPanelOpen(!aiPanelOpen)}
              title={aiPanelOpen ? 'Cerrar panel IA' : 'Abrir panel IA'}
              className={clsx(
                'p-1.5 rounded-lg transition-colors',
                aiPanelOpen
                  ? 'bg-paver-gold/15 text-paver-gold'
                  : 'hover:bg-gray-100 dark:hover:bg-dark-elevated text-gray-600 dark:text-gray-300'
              )}
            >
              <Brain size={18} />
            </button>

            {/* System mode badge */}
            {mode && systemMode !== 'REAL' && (
              <span className={clsx('hidden sm:inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-[10px] font-bold', mode.bg, mode.text)}>
                <Shield size={10} />
                {mode.label}
              </span>
            )}

            {canEdit && systemMode !== 'IMPLEMENTACION' && (
              <button
                onClick={toggleEditMode}
                title={editMode ? 'Modo edición ACTIVO (doble clic en labels)' : 'Activar modo edición'}
                className={clsx(
                  'flex items-center gap-1 px-2 py-1 rounded text-xs font-semibold transition-colors',
                  editMode
                    ? 'bg-yellow-400 text-yellow-900 hover:bg-yellow-500 ring-2 ring-yellow-300'
                    : 'bg-gray-100 dark:bg-dark-elevated text-gray-600 dark:text-dark-muted hover:bg-gray-200 dark:hover:bg-dark-border'
                )}
              >
                <Edit3 size={14} />
                <span className="hidden md:inline">{editMode ? 'Editando' : 'Editar'}</span>
              </button>
            )}

            <Suspense fallback={null}><DeviceProfileSelector /></Suspense>

            <Suspense fallback={null}><ThemeToggle /></Suspense>

            <Suspense fallback={null}><NotificationBell /></Suspense>

            {user && systemMode !== 'IMPLEMENTACION' && (
              <div className="flex items-center gap-2">
                <div className="hidden md:block text-right">
                  <p className="text-[11px] font-medium text-gray-700 dark:text-dark-text leading-tight">{user.full_name}</p>
                  <p className="text-[9px] text-gray-400 dark:text-dark-muted">L{user.security_level} · {user.role_name}</p>
                </div>
                <div className="w-8 h-8 bg-slate-800 rounded-full flex items-center justify-center text-white text-[10px] font-bold">
                  {initials}
                </div>
              </div>
            )}
          </div>
        </header>

        {/* Offline banner */}
        {!isOnline && (
          <div className="flex items-center justify-center gap-2 px-4 py-1.5 bg-amber-400 text-amber-900 text-xs font-semibold">
            <WifiOff size={14} />
            <span>Modo sin conexión — los datos pueden no estar actualizados</span>
          </div>
        )}

        {/* Banner modo sistema (mobile, mas visible) */}
        {mode && systemMode !== 'REAL' && (
          <div className={clsx('sm:hidden flex items-center justify-center gap-2 px-4 py-1 text-[10px] font-semibold', mode.bg, mode.text)}>
            <Shield size={11} />
            <span>{mode.label}</span>
          </div>
        )}

        {/* ═══ CONTENT + AI PANEL ═══ flexbox simple + resize handle CSS native
            (Rollback PanelGroup v4 2026-05-27 — entrada/salida condicional causaba
            que aiPanel no se montara tras toggle. Implementación nueva: aside
            con width controlado por usePanelLayout + drag handle CSS).
            Persiste vía usePanelLayout (localStorage + BD sync debounce 2s). */}
        <div className="flex-1 flex min-h-0 relative">
          <main id="main-content" className="flex-1 min-w-0 overflow-y-auto overflow-x-auto p-4 lg:p-5">
            <Breadcrumbs />
            <Outlet />
          </main>
          {aiPanelOpen && (
            <>
              {/* Drag handle: 8px barra vertical hover oro */}
              <div
                role="separator"
                aria-orientation="vertical"
                aria-label="Redimensionar panel IA"
                tabIndex={0}
                onPointerDown={(e) => {
                  e.preventDefault()
                  const startX = e.clientX
                  const startW = typeof layout.aiPanelWidth === 'number' ? layout.aiPanelWidth : 288
                  const onMove = (ev: PointerEvent) => {
                    const delta = startX - ev.clientX
                    const newW = Math.max(200, Math.min(640, startW + delta))
                    setLayout({ aiPanelWidth: newW })
                  }
                  const onUp = () => {
                    document.removeEventListener('pointermove', onMove)
                    document.removeEventListener('pointerup', onUp)
                    document.body.style.cursor = ''
                    document.body.style.userSelect = ''
                  }
                  document.body.style.cursor = 'col-resize'
                  document.body.style.userSelect = 'none'
                  document.addEventListener('pointermove', onMove)
                  document.addEventListener('pointerup', onUp)
                }}
                style={{ width: 8, cursor: 'col-resize', touchAction: 'none' }}
                className="relative group flex-shrink-0 hidden lg:block"
              >
                <div className="absolute inset-0 bg-gray-200 group-hover:bg-paver-gold transition-colors" />
              </div>
              <aside
                style={{ width: typeof layout.aiPanelWidth === 'number' ? layout.aiPanelWidth : 288 }}
                className="hidden lg:flex flex-col h-full border-l border-gray-200 dark:border-dark-border flex-shrink-0"
              >
                <Suspense fallback={null}><NexusAiWidgetsBar /></Suspense>
                <div className="flex-1 min-h-0 overflow-y-auto overflow-x-hidden scrollbar-thin">
                  <Suspense fallback={null}>
                    <AiPanel />
                  </Suspense>
                </div>
              </aside>
            </>
          )}
        </div>
      </div>

      {/* Bottom nav mobile */}
      <nav aria-label="Navegacion movil" className="fixed bottom-0 left-0 right-0 bg-white border-t border-gray-200 flex justify-around py-1.5 lg:hidden z-20">
        {mobileNavItems.filter(i => (user?.security_level ?? 0) >= i.minLevel && isRouteActive(i.to)).map(item => (
          <NavLink
            key={item.to}
            to={item.to}
            end={item.to === '/'}
            className={({ isActive }) => clsx(
              'flex flex-col items-center gap-0.5 px-3 py-1 text-[10px]',
              isActive ? 'text-paver-gold' : 'text-gray-500 dark:text-gray-400'
            )}
          >
            <item.icon size={18} />
            <span>{t(item.labelKey)}</span>
          </NavLink>
        ))}
      </nav>
    </div>
    </TutorialProvider>
  )
}
