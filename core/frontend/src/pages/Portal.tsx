/**
 * Portal.tsx - Portal de inicio PaverBD
 *
 * Rediseño: iconos grandes por sección. Al clicar se despliega
 * mostrando todos los modulos de dentro. Incluye acceso IA 32B.
 */
import { useState, useRef } from 'react'
import { useTranslation } from 'react-i18next'
import { useNavigate } from 'react-router-dom'
import { useAuth } from '../contexts/AuthContext'
import { usePortalData } from '../hooks/useApi'
import { useQuery } from '@tanstack/react-query'
import NexusHealthPanel from '../components/NexusHealthPanel'
import PgoWidget from '../components/PgoWidget'
import {
  Wrench, Package, ClipboardList, Factory,
  Activity, Radio, AlertOctagon, Fingerprint, Cpu, Warehouse,
  BarChart3, FlaskConical, Users, Shield, UserCog,
  Building2, Network, FileCheck, Inbox, Zap,
  AlertTriangle, Globe, Loader2, Brain, Upload, Send, CheckCircle, Clock,
  DollarSign, Calculator, Briefcase, Truck, ShoppingCart,
  BookOpen, FileText, Cog, Sparkles, Layers, Palette, Workflow,
  ShieldAlert, MessageSquare, Stethoscope, Leaf, Monitor,
  Receipt, Banknote, ChevronDown, ShieldCheck,
  Database, Gauge, Lightbulb, Microscope, Eye, ClipboardCheck,
  type LucideIcon,
} from 'lucide-react'
import api from '../services/api'

interface ModuleCard {
  to: string
  icon: LucideIcon
  label: string
  desc: string
  color: string
  badge?: string | number | null
  badgeColor?: string
}

interface SectionDef {
  id: string
  title: string
  icon: LucideIcon
  color: string
  gradient: string
  desc: string
  items: ModuleCard[]
}

const modeStyles: Record<string, { bg: string; text: string; label: string; dot: string }> = {
  IMPLEMENTACION: { bg: 'bg-amber-50 border-amber-200', text: 'text-amber-700', label: 'IMPLEMENTACIÓN', dot: 'bg-amber-400' },
  Simulación: { bg: 'bg-blue-50 border-blue-200', text: 'text-blue-700', label: 'Simulación', dot: 'bg-blue-400' },
  REAL: { bg: 'bg-emerald-50 border-emerald-200', text: 'text-emerald-700', label: 'Producción', dot: 'bg-emerald-400' },
}

function IAQuickAnalyzer() {
  const { t } = useTranslation()
  const [files, setFiles] = useState<File[]>([])
  const [status, setStatus] = useState<'idle' | 'analyzing' | 'done'>('idle')
  const [results, setResults] = useState<string[]>([])
  const [question, setQuestion] = useState('')
  const [asking, setAsking] = useState(false)
  const [sessionId, setSessionId] = useState<string>('')
  const fileRef = useRef<HTMLInputElement>(null)

  const handleAnalyze = async () => {
    if (files.length === 0) return
    setStatus('analyzing')
    setResults([])
    const newResults: string[] = []
    for (const file of files) {
      try {
        const fd = new FormData()
        fd.append('file', file)
        fd.append('question', 'Analiza este archivo y dame un resumen técnico conciso.')
        fd.append('model', 'auto')
        const resp = await api.post('/ai/analyze-file', fd, {
          headers: { 'Content-Type': 'multipart/form-data' }, timeout: 300000
        })
        newResults.push(`📄 ${file.name}:\n${resp.data?.answer || 'Sin respuesta'}`)
        if (resp.data?.session_id) setSessionId(resp.data.session_id)
      } catch { newResults.push(`📄 ${file.name}: Error al analizar`) }
    }
    setResults(newResults)
    setStatus('done')
  }

  const handleAsk = async () => {
    if (!question.trim()) return
    setAsking(true)
    try {
      const resp = await api.post('/ai/chat-file-context', {
        session_id: sessionId, question: question,
      }, { timeout: 300000 })
      setResults(prev => [...prev, `\n💬 ${question}\n🤖 ${resp.data?.answer || 'Sin respuesta'}`])
    } catch { setResults(prev => [...prev, `\n💬 ${question}\n🤖 Error`]) }
    setQuestion('')
    setAsking(false)
  }

  const StatusIcon = status === 'idle' ? Clock : status === 'analyzing' ? Loader2 : CheckCircle
  const statusColor = status === 'idle' ? 'text-gray-500' : status === 'analyzing' ? 'text-[#c8a96e]' : 'text-green-400'
  const statusLabel = status === 'idle' ? t('portal.waitingFiles') : status === 'analyzing' ? t('portal.analyzing') : t('portal.analysisComplete')

  return (
    <div className="bg-gradient-to-r from-gray-800 to-gray-900 rounded-xl border border-[#c8a96e]/30 p-5">
      <div className="flex items-center justify-between mb-4">
        <div className="flex items-center gap-3">
          <div className="w-10 h-10 bg-[#c8a96e]/20 rounded-lg flex items-center justify-center">
            <Brain size={22} className="text-[#c8a96e]" />
          </div>
          <div>
            <h3 className="font-bold text-gray-100">{t('portal.aiAnalyzer')}</h3>
            <p className="text-xs text-gray-500 dark:text-gray-400">{t('portal.uploadFilesHint')}</p>
          </div>
        </div>
        <div className="flex items-center gap-2">
          <StatusIcon size={16} className={`${statusColor} ${status === 'analyzing' ? 'animate-spin' : ''}`} />
          <span className={`text-xs font-medium ${statusColor}`}>{statusLabel}</span>
        </div>
      </div>
      <div className="flex flex-col sm:flex-row gap-3">
        <input ref={fileRef} type="file" multiple
          accept=".wkf,.step,.stp,.csv,.xlsx,.xls,.docx,.doc,.pdf,.png,.jpg,.jpeg,.tif,.tiff,.txt,.json,.dxf,.igs"
          onChange={(e) => {
            const f = e.target.files
            if (f && f.length > 5) { alert(t('portal.maxFiles')); e.target.value = ''; setFiles([]) }
            else if (f) { setFiles(Array.from(f)); setStatus('idle'); setResults([]) }
          }}
          className="hidden"
        />
        <button onClick={() => fileRef.current?.click()}
          className="flex items-center gap-2 px-4 py-2.5 bg-gray-700 hover:bg-gray-600 rounded-lg text-sm text-gray-200 transition-colors">
          <Upload size={16} className="text-[#c8a96e]" />
          {files.length > 0 ? t('portal.filesSelected', { count: files.length }) : t('portal.selectFiles')}
        </button>
        {files.length > 0 && (
          <button onClick={handleAnalyze} disabled={status === 'analyzing'}
            className="flex items-center gap-2 px-4 py-2.5 bg-[#c8a96e] hover:bg-[#b89a5e] disabled:opacity-50 rounded-lg text-sm text-white font-medium transition-colors">
            <Brain size={16} /> {status === 'analyzing' ? t('portal.analyzing') : t('portal.analyzeAI')}
          </button>
        )}
      </div>
      {files.length > 0 && (
        <div className="mt-2 flex flex-wrap gap-2">
          {files.map((f, i) => (
            <span key={i} className="text-[10px] bg-gray-700 text-gray-300 px-2 py-1 rounded font-mono">
              {f.name} ({(f.size / 1024).toFixed(0)}KB)
            </span>
          ))}
        </div>
      )}
      {results.length > 0 && (
        <div className="mt-4 space-y-3">
          <div className="max-h-48 overflow-y-auto bg-gray-900/50 rounded-lg p-3 text-xs text-gray-300 whitespace-pre-wrap">
            {results.join('\n\n')}
          </div>
          <div className="flex gap-2">
            <input type="text"
              className="flex-1 border rounded-lg px-3 py-2 text-sm bg-gray-900 border-gray-600 text-gray-200 placeholder-gray-500"
              placeholder={t('portal.askAboutFiles')}
              value={question} onChange={(e) => setQuestion(e.target.value)}
              onKeyDown={(e) => e.key === 'Enter' && handleAsk()}
            />
            <button onClick={handleAsk} disabled={asking} className="p-2 bg-[#c8a96e] rounded-lg hover:bg-[#b89a5e] disabled:opacity-50">
              {asking ? <Loader2 size={16} className="text-white animate-spin" /> : <Send size={16} className="text-white" />}
            </button>
          </div>
        </div>
      )}
    </div>
  )
}

interface DashboardShortcut {
  label: string
  to: string
  icon: string
  color: string
}

interface PersonalizedDashboard {
  security_level: number
  role: string
  department: string
  shortcuts: DashboardShortcut[]
  widgets: string[]
  pending_approvals: number
}

const SHORTCUT_ICONS: Record<string, LucideIcon> = {
  'shield': Shield,
  'shield-alert': AlertTriangle,
  'users': Users,
  'stethoscope': Stethoscope,
  'monitor': Monitor,
  'activity': Activity,
  'dollar-sign': DollarSign,
  'briefcase': Briefcase,
  'user-cog': UserCog,
  'check-circle': CheckCircle,
  'clipboard-list': ClipboardList,
  'factory': Factory,
  'wrench': Wrench,
  'alert-octagon': AlertOctagon,
  'package': Package,
  'layout-dashboard': BarChart3,
  'gauge': Gauge,
  'monitor-check': Eye,
  'lightbulb': Lightbulb,
  'clock': Clock,
  'book-open': BookOpen,
}

// Mapeo de roles a secciones prioritarias
const getRolePrioritySections = (roleCode?: string): string[] => {
  if (!roleCode) return []

  const rolePriorityMap: Record<string, string[]> = {
    // COMERCIAL
    'ROL01': ['negocio', 'planta'],  // Commercial Manager
    'ROL02': ['negocio', 'planta'],  // Sales Representative
    'ROL03': ['negocio', 'Ingeniería'],  // Quotation Manager
    'ROL04': ['negocio'],  // Order Manager
    'ROL05': ['negocio', 'calidad'],  // Account Manager

    // PRODUCCIÓN
    'ROL06': ['planta', 'Ingeniería'],  // Production Manager
    'ROL07': ['planta', 'calidad'],  // Shift Supervisor
    'ROL08': ['planta'],  // Operator
    'ROL09': ['planta'],  // Kiosk Operator
    'ROL10': ['planta', 'Ingeniería'],  // Maintenance Technician

    // INGENIERÍA
    'ROL11': ['Ingeniería', 'planta'],  // Engineering Manager
    'ROL12': ['Ingeniería', 'calidad'],  // CAD Designer
    'ROL13': ['Ingeniería', 'planta'],  // Process Engineer
    'ROL14': ['Ingeniería'],  // Manufacturing Engineer
    'ROL15': ['Ingeniería', 'planta'],  // Tool Designer

    // CALIDAD
    'ROL16': ['calidad', 'planta'],  // Quality Manager
    'ROL17': ['calidad', 'negocio'],  // Inspector
    'ROL18': ['calidad', 'Ingeniería'],  // Quality Engineer
    'ROL19': ['calidad'],  // Compliance Officer
    'ROL20': ['calidad', 'negocio'],  // SPC Analyst

    // MANTENIMIENTO
    'ROL21': ['planta', 'Ingeniería'],  // Maintenance Manager
    'ROL22': ['planta'],  // Maintenance Technician
    'ROL23': ['planta', 'negocio'],  // Maintenance Planner

    // ADMINISTRACIÓN
    'ROL24': [],  // Admin/Sysadmin - ver todo
    'ROL25': ['rdi', 'Ingeniería'],  // R&D Manager
  }

  return rolePriorityMap[roleCode] || []
}

export default function Portal() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const { user } = useAuth()
  const { data: portal, isLoading } = usePortalData()
  const [expandedSection, setExpandedSection] = useState<string | null>(null)

  // Personalized dashboard
  const { data: dashboardData } = useQuery<PersonalizedDashboard>({
    queryKey: ['personalized-dashboard'],
    queryFn: async () => {
      const res = await api.get('/dashboard/personalized')
      return res.data
    },
    staleTime: 120_000,
  })

   
  const p = portal as Record<string, any> | undefined
  const cupula = p?.cupula
  const gmao = p?.gmao
  const nexus = p?.nexus
  const rrhh = p?.rrhh
  const org = p?.organization

  // Obtener secciones prioritarias del rol del usuario
  const rolePrioritySections = getRolePrioritySections(user?.role_code)
  const isAdmin = (user?.security_level ?? 0) >= 4 || user?.role_code === 'ROL24'

  const sections: SectionDef[] = [
    {
      id: 'planta',
      title: 'Planta',
      icon: Factory,
      color: 'text-emerald-500',
      gradient: 'from-emerald-500/20 to-emerald-600/5',
      desc: t('portal.descPlanta'),
      items: [
        { to: '/production', icon: Factory, label: t('portal.produccion'), desc: t('portal.descProduccion'), color: 'bg-emerald-500' },
        { to: '/production/orders', icon: Package, label: t('portal.ordenesProduccion'), desc: t('portal.descPlanificacion'), color: 'bg-emerald-600' },
        { to: '/production/workcenters', icon: Gauge, label: t('portal.workcenters'), desc: t('portal.descCentrosTrabajo'), color: 'bg-emerald-700' },
        { to: '/manufacturing-orders', icon: Factory, label: t('portal.ordenesFab'), desc: t('portal.descFabricacion'), color: 'bg-teal-500',
          badge: gmao?.active_manufacturing_orders ? `${gmao.active_manufacturing_orders} activas` : null },
        { to: '/work-orders', icon: ClipboardList, label: t('portal.ots'), desc: t('portal.descMantenimiento'), color: 'bg-amber-500',
          badge: gmao?.open_work_orders ? `${gmao.open_work_orders} abiertas` : null,
          badgeColor: gmao?.urgent_work_orders > 0 ? 'bg-red-500' : undefined },
        { to: '/oee-dashboard', icon: Activity, label: t('portal.oee'), desc: t('portal.descOEE'), color: 'bg-teal-600',
          badge: gmao?.oee_avg ? `${gmao.oee_avg}%` : null },
        { to: '/machines', icon: Cog, label: t('portal.maquinaria'), desc: t('portal.descMaquinas'), color: 'bg-slate-500' },
        { to: '/telemetry', icon: Activity, label: t('portal.telemetria'), desc: t('portal.descDatosRealTime'), color: 'bg-cyan-500' },
        { to: '/iot-monitor', icon: Radio, label: t('portal.iotMonitor'), desc: t('portal.descSensores'), color: 'bg-cyan-600' },
        { to: '/stock', icon: Warehouse, label: t('portal.stock'), desc: t('portal.descStock'), color: 'bg-orange-500',
          badge: gmao?.low_stock_alerts ? `${gmao.low_stock_alerts} alertas` : null },
      ],
    },
    {
      id: 'Ingeniería',
      title: 'Ingeniería',
      icon: Cpu,
      color: 'text-blue-500',
      gradient: 'from-blue-500/20 to-blue-600/5',
      desc: t('portal.descIngenieria'),
      items: [
        { to: '/dies', icon: Wrench, label: t('portal.troqueles'), desc: t('portal.descTroqueles'), color: 'bg-blue-500',
          badge: gmao?.active_dies ? `${gmao.active_dies} activos` : null },
        { to: '/products', icon: Package, label: t('portal.productos'), desc: t('portal.descProductos'), color: 'bg-indigo-500' },
        { to: '/components', icon: Package, label: t('portal.componentes'), desc: t('portal.descComponentes'), color: 'bg-indigo-600' },
        { to: '/cnc-programs', icon: Cpu, label: t('portal.mecanizadosCNC'), desc: t('portal.descCNC'), color: 'bg-slate-600',
          badge: gmao?.active_cnc_programs ? `${gmao.active_cnc_programs} activos` : null },
        { to: '/strip-designs', icon: Workflow, label: t('portal.disenoDeBanda'), desc: t('portal.descStripLayouts'), color: 'bg-violet-500' },
        { to: '/strip-designs/ia-proposal', icon: Sparkles, label: t('portal.iaPropuestaBanda'), desc: t('portal.descPropuestaAuto'), color: 'bg-violet-600' },
        { to: '/machining-estimate', icon: Calculator, label: t('portal.estimacionMecanizado'), desc: t('portal.descCalcTiempos'), color: 'bg-slate-500' },
        { to: '/raw-materials', icon: Layers, label: t('portal.materiaPrima'), desc: t('portal.descMateriales'), color: 'bg-amber-600' },
        { to: '/visi', icon: Cpu, label: t('portal.visiCADCAM'), desc: t('portal.descIntegracionHexagon'), color: 'bg-purple-600' },
        { to: '/visi/colors', icon: Palette, label: t('portal.coloresVISI'), desc: t('portal.descEstandarColores'), color: 'bg-purple-500' },
        { to: '/projects', icon: Briefcase, label: t('portal.proyectos'), desc: t('portal.descProyectos'), color: 'bg-sky-500' },
        { to: '/external-projects', icon: Globe, label: t('portal.proyectosExternos'), desc: t('portal.descSeguimientoProveedores'), color: 'bg-sky-600' },
        { to: '/engineering-ops', icon: Cog, label: t('portal.ecos'), desc: t('portal.descCambiosIngenieria'), color: 'bg-gray-600' },
      ],
    },
    {
      id: 'rdi',
      title: 'I+D+i',
      icon: FlaskConical,
      color: 'text-violet-500',
      gradient: 'from-violet-500/20 to-purple-600/5',
      desc: t('portal.descRDI'),
      items: [
        { to: '/rdi', icon: FlaskConical, label: t('portal.dashboardRDI'), desc: t('portal.descTRLKPIs'), color: 'bg-violet-600' },
        { to: '/rdi', icon: Lightbulb, label: t('portal.proyectosIDD'), desc: t('portal.descInvestigacion'), color: 'bg-violet-500' },
        { to: '/rdi', icon: Microscope, label: t('portal.experimentos'), desc: t('portal.descEnsayos'), color: 'bg-purple-600' },
        { to: '/rdi', icon: ShieldCheck, label: t('portal.propiedadIntelectual'), desc: t('portal.descPatentes'), color: 'bg-purple-500' },
        { to: '/rdi', icon: Eye, label: t('portal.vigilanciaTecnologica'), desc: t('portal.descTendencias'), color: 'bg-indigo-600' },
      ],
    },
    {
      id: 'Auditorías',
      title: 'Auditorías',
      icon: ClipboardCheck,
      color: 'text-indigo-500',
      gradient: 'from-indigo-500/20 to-blue-600/5',
      desc: t('portal.descAuditorias'),
      items: [
        { to: '/compliance', icon: ClipboardCheck, label: t('portal.portalAuditorias'), desc: t('portal.descAuditoriasIntExt'), color: 'bg-indigo-600' },
        { to: '/compliance', icon: ShieldCheck, label: t('portal.rgpdLopd'), desc: t('portal.descProteccionDatos'), color: 'bg-indigo-500' },
        { to: '/compliance', icon: FileCheck, label: t('portal.iatf16949'), desc: t('portal.descCalidadAutomotriz'), color: 'bg-blue-600' },
        { to: '/compliance', icon: ShieldAlert, label: t('portal.iso45001'), desc: t('portal.descSeguridad'), color: 'bg-blue-500' },
        { to: '/sustainability', icon: Leaf, label: t('portal.iso14067'), desc: t('portal.descHuellaCarbono'), color: 'bg-green-600' },
      ],
    },
    {
      id: 'calidad',
      title: 'Calidad',
      icon: ShieldAlert,
      color: 'text-red-500',
      gradient: 'from-red-500/20 to-red-600/5',
      desc: t('portal.descCalidad'),
      items: [
        { to: '/quality', icon: ShieldAlert, label: t('portal.calidad'), desc: t('portal.descDashboardCalidad'), color: 'bg-red-500' },
        { to: '/quality/advanced', icon: FlaskConical, label: t('portal.spcFmeaOD'), desc: t('portal.descCalidadAvanzada'), color: 'bg-red-600' },
        { to: '/quality/amfe', icon: FlaskConical, label: t('portal.amfe'), desc: t('portal.descAnalisisFallos'), color: 'bg-rose-500' },
        { to: '/quality/ncr', icon: AlertOctagon, label: t('portal.noConformidades'), desc: t('portal.descNCRs'), color: 'bg-rose-600' },
        { to: '/quality/control-plans', icon: ClipboardList, label: t('portal.planesControl'), desc: t('portal.descPlanesInspeccion'), color: 'bg-pink-500' },
        { to: '/quality/homologation', icon: FileCheck, label: t('portal.homologacion'), desc: t('portal.descChecklistPPAP'), color: 'bg-pink-600' },
        { to: '/incidents', icon: AlertOctagon, label: t('portal.incidencias'), desc: t('portal.descACRSeguimiento'), color: 'bg-orange-600',
          badge: gmao?.open_incidents ? `${gmao.open_incidents} abiertas` : null },
        { to: '/traceability', icon: Fingerprint, label: t('portal.trazabilidad'), desc: t('portal.descSeguimientoPiezas'), color: 'bg-violet-500' },
        { to: '/kpi', icon: BarChart3, label: t('portal.kpis'), desc: t('portal.descIndicadores'), color: 'bg-pink-500' },
      ],
    },
    {
      id: 'negocio',
      title: 'Negocio',
      icon: Briefcase,
      color: 'text-amber-500',
      gradient: 'from-amber-500/20 to-amber-600/5',
      desc: t('portal.descNegocio'),
      items: [
        { to: '/quotations', icon: FileText, label: t('portal.ofertas'), desc: t('portal.descPresupuestos'), color: 'bg-amber-500' },
        { to: '/orders', icon: ShoppingCart, label: t('portal.pedidos'), desc: t('portal.descGestionPedidos'), color: 'bg-amber-600' },
        { to: '/financial/controller', icon: DollarSign, label: t('portal.controllerFinanciero'), desc: t('portal.descCuadroMando'), color: 'bg-emerald-600' },
        { to: '/finance-dashboard', icon: Briefcase, label: t('portal.dashboardEconomico'), desc: t('portal.descKPIsFinancieros'), color: 'bg-teal-600' },
        { to: '/gct', icon: DollarSign, label: t('portal.precioHoraGct'), desc: t('portal.descCalcTasaHora'), color: 'bg-green-600' },
        { to: '/costing', icon: Calculator, label: t('portal.motorHermes'), desc: t('portal.descCosteDetallado'), color: 'bg-green-700' },
        { to: '/financial/invoices', icon: Receipt, label: t('portal.facturas'), desc: t('portal.descFacturacion'), color: 'bg-slate-500' },
        { to: '/financial/accounts-receivable', icon: Banknote, label: t('portal.cuentasPorCobrar'), desc: t('portal.descVencimientos'), color: 'bg-slate-600' },
        { to: '/logistics/shipments', icon: Truck, label: t('portal.envios'), desc: t('portal.descLogistica'), color: 'bg-indigo-500' },
        { to: '/procurement', icon: ShoppingCart, label: t('portal.compras'), desc: t('portal.descProcurementKraljic'), color: 'bg-indigo-600' },
        { to: '/supply-chain', icon: Truck, label: t('portal.supplyChain'), desc: t('portal.descCadenaProveedor'), color: 'bg-indigo-700' },
        { to: '/rrhh', icon: UserCog, label: t('portal.rrhh'), desc: t('portal.descRRHH'), color: 'bg-rose-500',
          badge: rrhh?.chr_value ? `CHR ${rrhh.chr_value.toFixed(2)}` : null },
        { to: '/management-dashboard', icon: Monitor, label: t('portal.dashboardGerencia'), desc: t('portal.descVisionEjecutiva'), color: 'bg-gray-600' },
        { to: '/suggestions', icon: Lightbulb, label: t('portal.buzonSugerencias'), desc: t('portal.descMejorasQuejas'), color: 'bg-yellow-500' },
        { to: '/suggestion-wall', icon: Eye, label: t('portal.muroCompromisos'), desc: t('portal.descImpactoIdeas'), color: 'bg-yellow-600' },
      ],
    },
    {
      id: 'ia',
      title: 'Inteligencia Artificial',
      icon: Brain,
      color: 'text-[#c8a96e]',
      gradient: 'from-[#c8a96e]/20 to-amber-600/5',
      desc: t('portal.descIA'),
      items: [
        { to: '/ai/db-admin', icon: Database, label: t('portal.iaAdminBD'), desc: t('portal.descHablaIA'), color: 'bg-gradient-to-br from-[#c8a96e] to-amber-700' },
        { to: '/ai/analyzer', icon: Brain, label: t('portal.analizadorIA'), desc: t('portal.descAnalisisArchivos'), color: 'bg-purple-600' },
        { to: '/ai/natural-query', icon: MessageSquare, label: t('portal.consultaNatural'), desc: t('portal.descPreguntaNatural'), color: 'bg-purple-500' },
        { to: '/ai/permissions', icon: Shield, label: t('portal.permisosIA'), desc: t('portal.descConfigRAG'), color: 'bg-gray-600' },
      ],
    },
    {
      id: 'sistema',
      title: 'Sistema',
      icon: Shield,
      color: 'text-slate-500',
      gradient: 'from-slate-500/20 to-slate-600/5',
      desc: t('portal.descSistema'),
      items: [
        { to: '/dome', icon: Shield, label: t('portal.cupulaCuantica'), desc: t('portal.descGobernanza'), color: 'bg-blue-800' },
        { to: '/security', icon: ShieldAlert, label: t('portal.aegisCenter'), desc: t('portal.descCentroSeguridad'), color: 'bg-red-800' },
        { to: '/activity-monitor', icon: Activity, label: t('portal.monitorActividad'), desc: t('portal.descQuienHace'), color: 'bg-cyan-700' },
        { to: '/compliance', icon: ShieldCheck, label: t('portal.rgpdLopd'), desc: t('portal.descCumplimiento'), color: 'bg-slate-700' },
        { to: '/users', icon: Users, label: t('portal.usuarios'), desc: t('portal.descGestionPersonal'), color: 'bg-gray-600',
          badge: org?.total_staff ? `${org.total_staff} activos` : null },
        { to: '/knowledge', icon: BookOpen, label: t('portal.knowHow'), desc: t('portal.descBaseConocimiento'), color: 'bg-amber-700' },
        { to: '/meetings', icon: Clock, label: t('portal.reuniones'), desc: t('portal.descActasDecisiones'), color: 'bg-sky-600' },
        { to: '/simulations', icon: FlaskConical, label: t('portal.simulacion'), desc: 'Escenarios what-if', color: 'bg-purple-700' },
        { to: '/sustainability', icon: Leaf, label: t('portal.sostenibilidad'), desc: t('portal.descESGCO2'), color: 'bg-green-600' },
        { to: '/esg', icon: Leaf, label: t('portal.esgDashboard'), desc: t('portal.descIndicadoresESG'), color: 'bg-green-700' },
        { to: '/digital-thread', icon: Activity, label: t('portal.digitalThread'), desc: t('portal.descISA95'), color: 'bg-blue-600' },
        { to: '/diagnostics', icon: Stethoscope, label: t('portal.diagnostico'), desc: 'Estado del sistema', color: 'bg-gray-500' },
      ],
    },
  ]

  // ═══ REORDENAR SECCIONES POR ROL ═══
  // Si el usuario no es admin, reordena para mostrar secciones prioritarias primero
  const orderedSections = !isAdmin && rolePrioritySections.length > 0
    ? [
        // Primero: secciones prioritarias (en orden)
        ...rolePrioritySections
          .map(id => sections.find(s => s.id === id))
          .filter((s): s is SectionDef => !!s),
        // Luego: el resto (excepto sistema e IA si es nivel bajo)
        ...sections.filter(s =>
          !rolePrioritySections.includes(s.id) &&
          (isAdmin || (s.id !== 'sistema' && s.id !== 'ia'))
        ),
        // Al final: IA y Sistema (solo si no admin)
        ...(isAdmin ? [] : [
          sections.find(s => s.id === 'ia'),
          sections.find(s => s.id === 'sistema'),
        ].filter((s): s is SectionDef => !!s)),
      ]
    : sections

  const now = new Date()
  const greeting = now.getHours() < 14 ? t('portal.goodMorning') : now.getHours() < 20 ? t('portal.goodAfternoon') : t('portal.goodNight')
  const mode = cupula ? modeStyles[cupula.system_state?.state_mode] : null

  if (isLoading) {
    return (
      <div className="flex items-center justify-center h-[60vh]">
        <div className="text-center">
          <Loader2 className="w-8 h-8 text-[#c8a96e] animate-spin mx-auto mb-3" />
          <p className="text-sm text-gray-500 dark:text-gray-400">{t('portal.queryingCupula')}</p>
        </div>
      </div>
    )
  }

  return (
    <div className="min-h-full">
      {/* ═══ Banner Cupula ═══ */}
      {cupula && (
        <div className={`rounded-xl border p-4 mb-6 ${mode?.bg || 'bg-gray-50 border-gray-200'}`}>
          <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-3">
            <div className="flex items-center gap-3">
              <div className="w-10 h-10 bg-white/80 rounded-lg flex items-center justify-center shadow-sm">
                <Shield size={22} className="text-[#c8a96e]" />
              </div>
              <div>
                <div className="flex items-center gap-2">
                  <span className={`inline-flex items-center gap-1.5 text-xs font-bold uppercase ${mode?.text || 'text-gray-600'}`}>
                    <span className={`w-2 h-2 rounded-full ${mode?.dot || 'bg-gray-400'} animate-pulse`} />
                    {mode?.label || 'DESCONOCIDO'}
                  </span>
                  {cupula.simulation_active && (
                    <span className="text-[10px] bg-blue-500 text-white px-2 py-0.5 rounded-full font-bold">{t('portal.simLocal')}</span>
                  )}
                </div>
                <p className="text-xs text-gray-600 dark:text-gray-300 mt-0.5">
                  {t('portal.scope')}: <strong>{cupula.scope_name}</strong> ({cupula.scope_type})
                  {' '}&middot; {t('portal.nivel')} {cupula.security_level} &middot; {cupula.permissions_count} {t('portal.permisos')}
                </p>
              </div>
            </div>
            <div className="flex items-center gap-4 text-xs">
              {org && (
                <>
                  <div className="flex items-center gap-1.5 text-gray-600 dark:text-gray-300">
                    <Building2 size={14} /><span>{org.companies?.length || 0} {t('portal.empresas')}</span>
                  </div>
                  <div className="flex items-center gap-1.5 text-gray-600 dark:text-gray-300">
                    <Network size={14} /><span>{org.total_departments} {t('portal.dptos')}</span>
                  </div>
                  <div className="flex items-center gap-1.5 text-gray-600 dark:text-gray-300">
                    <Users size={14} /><span>{org.total_staff} {t('portal.personas')}</span>
                  </div>
                </>
              )}
            </div>
          </div>

          {/* Nexus + Alertas */}
          {nexus && (nexus.pending_events > 0 || nexus.active_workflows > 0 || nexus.inbox_pending > 0) && (
            <div className="flex items-center gap-4 mt-3 pt-3 border-t border-black/5 text-xs">
              <span className="text-gray-500 dark:text-gray-400 font-semibold uppercase tracking-wider">{t('portal.nexusLabel')}</span>
              {nexus.pending_events > 0 && <span className="flex items-center gap-1 text-blue-600"><Zap size={12} /> {nexus.pending_events} {t('portal.eventos')}</span>}
              {nexus.active_workflows > 0 && <span className="flex items-center gap-1 text-purple-600"><FileCheck size={12} /> {nexus.active_workflows} {t('portal.workflows')}</span>}
              {nexus.inbox_pending > 0 && <span className="flex items-center gap-1 text-amber-600"><Inbox size={12} /> {nexus.inbox_pending} {t('portal.pendientes')}</span>}
            </div>
          )}
          {gmao && (gmao.overdue_maintenance > 0 || gmao.urgent_work_orders > 0) && (
            <div className="flex items-center gap-4 mt-2 pt-2 border-t border-black/5 text-xs">
              <span className="text-red-400 font-semibold uppercase tracking-wider flex items-center gap-1"><AlertTriangle size={12} /> {t('portal.alertas')}</span>
              {gmao.overdue_maintenance > 0 && <span className="text-red-600 cursor-pointer hover:underline" onClick={() => navigate('/maintenance-kanban')}>{gmao.overdue_maintenance} {t('portal.mtoVencidos')}</span>}
              {gmao.urgent_work_orders > 0 && <span className="text-red-600 cursor-pointer hover:underline" onClick={() => navigate('/work-orders?priority=1')}>{gmao.urgent_work_orders} {t('portal.otsUrgentes')}</span>}
            </div>
          )}
        </div>
      )}

      {/* ═══ Buzón de Sugerencias acceso rápido ═══ */}
      <div className="flex items-center gap-3 mb-4">
        <button
          onClick={() => navigate('/suggestions')}
          className="flex items-center gap-2 px-4 py-2 bg-yellow-50 border border-yellow-200 rounded-xl hover:bg-yellow-100 hover:border-yellow-300 transition-all text-sm group"
        >
          <Lightbulb size={16} className="text-yellow-500 group-hover:text-yellow-600" />
          <span className="text-yellow-700 font-medium">{t('portal.suggestionsBox')}</span>
        </button>
        <button
          onClick={() => navigate('/suggestion-wall')}
          className="flex items-center gap-2 px-4 py-2 bg-amber-50 border border-amber-200 rounded-xl hover:bg-amber-100 hover:border-amber-300 transition-all text-sm group"
        >
          <Eye size={16} className="text-amber-500 group-hover:text-amber-600" />
          <span className="text-amber-700 font-medium">{t('portal.commitmentWall')}</span>
        </button>
      </div>

      {/* ═══ Accesos Rapidos Personalizados ═══ */}
      {dashboardData?.shortcuts && dashboardData.shortcuts.length > 0 && (
        <div className="mb-6">
          <div className="flex items-center gap-2 mb-3">
            <Zap size={14} className="text-[#c8a96e]" />
            <h2 className="text-xs font-bold text-gray-500 dark:text-gray-400 uppercase tracking-wider">
              {t('portal.quickAccess')} &middot; {t('portal.level')} {dashboardData.security_level}
            </h2>
            {dashboardData.pending_approvals > 0 && (
              <span className="text-[10px] bg-red-500 text-white px-2 py-0.5 rounded-full font-bold">
                {dashboardData.pending_approvals} {t('portal.approvals')}
              </span>
            )}
          </div>
          <div className="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-6 gap-2">
            {dashboardData.shortcuts.map(shortcut => {
              const SIcon = SHORTCUT_ICONS[shortcut.icon] || Zap
              return (
                <button
                  key={shortcut.to}
                  onClick={() => navigate(shortcut.to)}
                  className="group flex items-center gap-2.5 px-3 py-2.5 bg-white border border-gray-100 rounded-xl
                             hover:border-[#c8a96e]/40 hover:shadow-md hover:-translate-y-0.5
                             transition-all duration-200 text-left"
                >
                  <div className={`w-8 h-8 ${shortcut.color} rounded-lg flex items-center justify-center flex-shrink-0
                                   group-hover:scale-110 transition-transform duration-200`}>
                    <SIcon size={16} className="text-white" />
                  </div>
                  <span className="text-xs font-medium text-gray-700 group-hover:text-[#c8a96e] transition-colors truncate">
                    {shortcut.label}
                  </span>
                </button>
              )
            })}
          </div>
        </div>
      )}

      {/* ═══ Header ═══ */}
      <div className="mb-8">
        <div className="flex flex-col sm:flex-row sm:items-end sm:justify-between gap-2">
          <div>
            <h1 className="text-3xl font-bold text-gray-800">
              {greeting}, <span className="text-[#c8a96e]">{user?.nickname || user?.full_name?.split(' ')[0]}</span>
            </h1>
            <p className="text-sm text-gray-600 dark:text-gray-300 mt-1">
              {t('portal.today')}: {now.toLocaleDateString('es-ES', { weekday: 'long', year: 'numeric', month: 'long', day: 'numeric' })}
            </p>
            {/* Mostrar secciones prioritarias */}
            {!isAdmin && rolePrioritySections.length > 0 && (
              <p className="text-xs text-[#c8a96e]/70 mt-2">
                📌 {t('portal.customDashboard')}: <strong>{rolePrioritySections.join(', ')}</strong> {t('portal.appearFirst')}
              </p>
            )}
          </div>
          <div className="flex items-center gap-2">
            <span className="text-xs bg-[#c8a96e]/10 text-[#c8a96e] px-3 py-1 rounded-full font-medium">
              {user?.role_name}
            </span>
            <span className="text-xs bg-[#c8a96e]/10 text-[#c8a96e] px-3 py-1 rounded-full font-medium">
              {t('portal.nivel')} {user?.security_level}
            </span>
          </div>
        </div>
      </div>

      {/* ═══ ICONOS GRANDES POR SECCION ═══ */}
      <div className="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-6 gap-4 mb-8">
        {orderedSections.map(section => {
          const SIcon = section.icon
          const isExpanded = expandedSection === section.id
          return (
            <button
              key={section.id}
              onClick={() => setExpandedSection(isExpanded ? null : section.id)}
              className={`group relative flex flex-col items-center justify-center p-6 rounded-2xl border-2 transition-all duration-300
                ${isExpanded
                  ? 'border-[#c8a96e] bg-gradient-to-br ' + section.gradient + ' shadow-xl scale-[1.02]'
                  : 'border-gray-200 bg-white hover:border-[#c8a96e]/50 hover:shadow-lg hover:-translate-y-1'
                }`}
            >
              <div className={`w-16 h-16 rounded-2xl bg-gradient-to-br ${section.gradient} flex items-center justify-center mb-3
                               group-hover:scale-110 transition-transform duration-300 ${isExpanded ? 'scale-110' : ''}`}>
                <SIcon size={32} className={section.color} />
              </div>
              <h3 className={`font-bold text-sm text-center ${isExpanded ? 'text-[#c8a96e]' : 'text-gray-700'}`}>
                {section.title}
              </h3>
              <p className="text-[10px] text-gray-500 dark:text-gray-400 mt-1 text-center leading-tight">
                {section.desc}
              </p>
              {/* Badge count */}
              <span className="absolute top-2 right-2 text-[10px] bg-gray-100 text-gray-600 dark:text-gray-300 px-1.5 py-0.5 rounded-full font-mono">
                {section.items.length} {t('portal.modules')}
              </span>
              {/* Expand indicator */}
              <div className={`mt-2 transition-transform duration-200 ${isExpanded ? 'rotate-180' : ''}`}>
                <ChevronDown size={14} className="text-gray-500 dark:text-gray-400" />
              </div>
            </button>
          )
        })}
      </div>

      {/* ═══ SECCION EXPANDIDA ═══ */}
      {expandedSection && (() => {
        const section = orderedSections.find(s => s.id === expandedSection)
        if (!section) return null
        const SIcon = section.icon
        return (
          <div className="mb-8 animate-in slide-in-from-top-2 duration-300">
            <div className={`rounded-2xl border-2 border-[#c8a96e]/30 bg-gradient-to-br ${section.gradient} p-6`}>
              <div className="flex items-center gap-3 mb-5">
                <SIcon size={24} className={section.color} />
                <h2 className="text-xl font-bold text-gray-800">{section.title}</h2>
                <span className="text-xs bg-[#c8a96e]/20 text-[#c8a96e] px-2 py-0.5 rounded-full">
                  {section.items.length} {t('portal.modules')}
                </span>
              </div>
              <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4 gap-3">
                {section.items.map(item => (
                  <button
                    key={item.to}
                    onClick={() => navigate(item.to)}
                    className="group relative bg-white/80 backdrop-blur rounded-xl border border-gray-100 shadow-sm p-4 text-left
                               hover:shadow-lg hover:border-[#c8a96e]/30 hover:-translate-y-0.5
                               transition-all duration-200 focus:outline-none focus:ring-2 focus:ring-[#c8a96e]/40"
                  >
                    {item.badge && (
                      <span className={`absolute top-2 right-2 text-[9px] font-bold ${item.badgeColor || 'bg-[#c8a96e]'} text-white px-1.5 py-0.5 rounded-full`}>
                        {item.badge}
                      </span>
                    )}
                    <div className={`w-10 h-10 ${item.color} rounded-lg flex items-center justify-center mb-2
                                     group-hover:scale-110 transition-transform duration-200`}>
                      <item.icon size={20} className="text-white" />
                    </div>
                    <h3 className="font-semibold text-gray-800 text-sm mb-0.5 group-hover:text-[#c8a96e] transition-colors">
                      {item.label}
                    </h3>
                    <p className="text-[10px] text-gray-500 dark:text-gray-400 leading-relaxed">{item.desc}</p>
                  </button>
                ))}
              </div>
            </div>
          </div>
        )
      })()}

      {/* ═══ Analizador IA Rapido ═══ */}
      <div className="mb-8">
        <IAQuickAnalyzer />
      </div>

      {/* ═══ PGO ═══ */}
      <div className="mb-8"><PgoWidget /></div>

      {/* ═══ Nexus Health ═══ */}
      {(user?.security_level ?? 0) >= 3 && (
        <div className="mb-8"><NexusHealthPanel /></div>
      )}

      {/* ═══ Footer ═══ */}
      <div className="text-center py-6 border-t border-gray-100 mt-4">
        <p className="text-xs text-gray-300">
          PaverBD &middot; {t('portal.quantumCupula')} &middot; {t('portal.scope')}: {cupula?.scope_name || 'N/A'}
        </p>
      </div>
    </div>
  )
}
