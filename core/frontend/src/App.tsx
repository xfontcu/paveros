/**
 * App.tsx - PaverBD
 *
 * Rutas protegidas: si no hay sesión activa se redirige a /login.
 * Login es la única ruta pública.
 */
import { lazy, Suspense } from 'react'
import { Routes, Route, Navigate, useLocation } from 'react-router-dom'
import { useAuth } from './contexts/AuthContext'
import { ErrorBoundary } from './components/ErrorBoundary'
import { useConflictHandler } from './hooks/useConflictHandler'
// MainLayout is lazy to exclude it (and its heavy sub-tree: ~50 lucide icons,
// NotificationBell, NexusAiWidgetsBar, usePanelLayout, TutorialProvider …)
// from the initial entry chunk. It is always behind RequireAuth so lazy is safe.
const MainLayout = lazy(() => import('./layouts/MainLayout'))
import OfflineIndicator from './components/OfflineIndicator'
import ConflictDialog from './components/common/ConflictDialog'

// Lazy-loaded pages for code splitting
const Login = lazy(() => import('./pages/Login'))
// Sprint 3 ADR-043: wizard 3 capas (DEPT -> EMPRESA -> GRUPO).
// Lazy chunk obligatorio (norma frontend_lazy_chunks_manualchunks): mantiene
// el bundle inicial < 80KB y carga el wizard solo en /login3capas.
const Login3CapasPage = lazy(() => import('./pages/Login3Capas/Login3CapasPage'))
const BiometricEnrollment = lazy(() => import('./pages/BiometricEnrollment'))
const BiometricVerification = lazy(() => import('./pages/BiometricVerification'))
const BiometricVerify = lazy(() => import('./pages/BiometricVerify'))
const PasswordlessLogin = lazy(() => import('./pages/PasswordlessLogin'))
const Portal = lazy(() => import('./pages/Portal'))
const Dashboard = lazy(() => import('./pages/Dashboard'))
const DataExplorer = lazy(() => import('./pages/DataExplorer'))
const PreAudit = lazy(() => import('./pages/PreAudit'))
const DashboardRouter = lazy(() => import('./pages/DashboardRouter'))
const RrhhOperatorProfile = lazy(() => import('./pages/RrhhOperatorProfile'))
const StaffProfile = lazy(() => import('./pages/StaffProfile'))
const DieList = lazy(() => import('./pages/DieList'))
const DieCreate = lazy(() => import('./pages/DieCreate'))
const DieDetail = lazy(() => import('./pages/DieDetail'))
const DieComponentsManager = lazy(() => import('./pages/DieComponentsManager'))
const DieTimeline = lazy(() => import('./pages/DieTimeline'))
const TonnageGateDashboard = lazy(() => import('./pages/TonnageGateDashboard'))
const BcpDashboard = lazy(() => import('./pages/BcpDashboard'))
const ComponentList = lazy(() => import('./pages/ComponentList'))
const ComponentDetail = lazy(() => import('./pages/ComponentDetail'))
const ComponentNew = lazy(() => import('./pages/ComponentNew'))
const WarehouseInventory = lazy(() => import('./pages/WarehouseInventory'))
const WorkOrderList = lazy(() => import('./pages/WorkOrderList'))
const WorkOrderDetail = lazy(() => import('./pages/WorkOrderDetail'))
const WorkOrderCreate = lazy(() => import('./pages/WorkOrderCreate'))
const StockOverview = lazy(() => import('./pages/StockOverview'))
const KpiDashboard = lazy(() => import('./pages/KpiDashboard'))
const DomePanel = lazy(() => import('./pages/DomePanel'))
const SimulationPanel = lazy(() => import('./pages/SimulationPanel'))
const SimulationDetail = lazy(() => import('./pages/SimulationDetail'))
const ChangePassword = lazy(() => import('./pages/ChangePassword'))
const MfaSetup = lazy(() => import('./pages/MfaSetup'))
const UserManagement = lazy(() => import('./pages/UserManagement'))
const ManufacturingOrders = lazy(() => import('./pages/ManufacturingOrders'))
const OeeDashboard = lazy(() => import('./pages/OeeDashboard'))
const IoTMonitor = lazy(() => import('./pages/IoTMonitor'))
const IncidentList = lazy(() => import('./pages/IncidentList'))
const TraceabilityView = lazy(() => import('./pages/TraceabilityView'))
const CncProgramList = lazy(() => import('./pages/CncProgramList'))
const CncProgramDetail = lazy(() => import('./pages/CncProgramDetail'))
const CamProgramImport = lazy(() => import('./pages/CamProgramImport'))
const ManufacturingOrderDetail = lazy(() => import('./pages/ManufacturingOrderDetail'))
const RrhhDashboard = lazy(() => import('./pages/RrhhDashboard'))
const ConvenioColectivo = lazy(() => import('./pages/ConvenioColectivo'))
const WellbeingSurveys = lazy(() => import('./pages/WellbeingSurveys'))
const EscandalloOferta = lazy(() => import('./pages/EscandalloOferta'))
const StaffManagement = lazy(() => import('./pages/StaffManagement'))
const SystemDiagnostics = lazy(() => import('./pages/SystemDiagnostics'))
const BackupRestore = lazy(() => import('./pages/BackupRestore'))
const SystemAdmin = lazy(() => import('./pages/SystemAdmin'))
const RbacTest = lazy(() => import('./pages/RbacTest'))
const PhaseTypeManagement = lazy(() => import('./pages/PhaseTypeManagement'))
const MachiningTemplates = lazy(() => import('./pages/MachiningTemplates'))
const MachineManagement = lazy(() => import('./pages/MachineManagement'))
const PlantKioskView = lazy(() => import('./pages/PlantKioskView'))
const TelemetryOverview = lazy(() => import('./pages/TelemetryOverview'))
const MachineTelemetryDashboard = lazy(() => import('./pages/MachineTelemetryDashboard'))
const ProductList = lazy(() => import('./pages/ProductList'))
const ProductDetail = lazy(() => import('./pages/ProductDetail'))
const DocumentManager = lazy(() => import('./pages/DocumentManager'))
const DocumentDetail = lazy(() => import('./pages/DocumentDetail'))
const DocumentUpload = lazy(() => import('./pages/DocumentUpload'))
const KnowledgeBase = lazy(() => import('./pages/KnowledgeBase'))
const KnowledgeDetail = lazy(() => import('./pages/KnowledgeDetail'))
const KnowledgeCreate = lazy(() => import('./pages/KnowledgeCreate'))
const MeetingList = lazy(() => import('./pages/MeetingList'))
const MeetingDetail = lazy(() => import('./pages/MeetingDetail'))
const MeetingCreate = lazy(() => import('./pages/MeetingCreate'))
const ActionsDashboard = lazy(() => import('./pages/ActionsDashboard'))
const ExternalProjectList = lazy(() => import('./pages/ExternalProjectList'))
const ExternalProjectDetail = lazy(() => import('./pages/ExternalProjectDetail'))
const ExternalProjectCreate = lazy(() => import('./pages/ExternalProjectCreate'))
const RawMaterialList = lazy(() => import('./pages/RawMaterialList'))
const RawMaterialDetail = lazy(() => import('./pages/RawMaterialDetail'))
const VisiDashboard = lazy(() => import('./pages/VisiDashboard'))
const VisiFileBrowser = lazy(() => import('./pages/VisiFileBrowser'))
const VisiColorStandards = lazy(() => import('./pages/VisiColorStandards'))
const ImportVisiTroquel = lazy(() => import('./pages/ImportVisiTroquel'))
const ZeroTypingViolations = lazy(() => import('./pages/ZeroTypingViolations'))
const MachiningEstimate = lazy(() => import('./pages/MachiningEstimate'))
const WireEdmCalculator = lazy(() => import('./pages/WireEdmCalculator'))
const QuotationList = lazy(() => import('./pages/QuotationList'))
const QuotationDetail = lazy(() => import('./pages/QuotationDetail'))
const QuotationCreate = lazy(() => import('./pages/QuotationCreate'))
const OrderList = lazy(() => import('./pages/OrderList'))
const OrderDetail = lazy(() => import('./pages/OrderDetail'))

// Commercial V2
const CommercialDashboard = lazy(() => import('./pages/CommercialDashboard'))
const QuotationEditor = lazy(() => import('./pages/QuotationEditor'))
const OrderTracking = lazy(() => import('./pages/OrderTracking'))
const ClaimDetail = lazy(() => import('./pages/ClaimDetail'))

// Homologación
const HomologationChecklist = lazy(() => import('./pages/HomologationChecklist'))

// Calidad
const QualityDashboard = lazy(() => import('./pages/QualityDashboard'))
const NcrList = lazy(() => import('./pages/NcrList'))
const NcrDetail = lazy(() => import('./pages/NcrDetail'))
const AmfeList = lazy(() => import('./pages/AmfeList'))
const AmfeDetail = lazy(() => import('./pages/AmfeDetail'))
const MsaList = lazy(() => import('./pages/MsaList'))
const CapabilityList = lazy(() => import('./pages/CapabilityList'))
const SpcCharts = lazy(() => import('./pages/SpcCharts'))
const RunAtRateList = lazy(() => import('./pages/RunAtRateList'))
const SafetyRisks = lazy(() => import('./pages/SafetyRisks'))
const WorkplaceIncidents = lazy(() => import('./pages/WorkplaceIncidents'))
const SafetyTrainings = lazy(() => import('./pages/SafetyTrainings'))
const MedicalSurveillance = lazy(() => import('./pages/MedicalSurveillance'))
const EnergyReadings = lazy(() => import('./pages/EnergyReadings'))
const WasteRecords = lazy(() => import('./pages/WasteRecords'))
const EsgInputs = lazy(() => import('./pages/EsgInputs'))
const LessonsLearned = lazy(() => import('./pages/LessonsLearned'))
const KnowledgeTransfer = lazy(() => import('./pages/KnowledgeTransfer'))
const AssetLifecycle = lazy(() => import('./pages/AssetLifecycle'))
const EcoList = lazy(() => import('./pages/EcoList'))
const DataRights = lazy(() => import('./pages/DataRights'))
const CustomerSatisfaction = lazy(() => import('./pages/CustomerSatisfaction'))
// Ola 2 - bloqueantes certificacion (V756/V757)
const ManagementReviewPage = lazy(() => import('./pages/ManagementReviewPage'))
const QualityObjectivesPage = lazy(() => import('./pages/QualityObjectivesPage'))
const RiskRegisterPage = lazy(() => import('./pages/RiskRegisterPage'))
const DesignReviewPage = lazy(() => import('./pages/DesignReviewPage'))
const AuditProgramPage = lazy(() => import('./pages/AuditProgramPage'))
const InternalAuditPage = lazy(() => import('./pages/InternalAuditPage'))
const LpaAuditPage = lazy(() => import('./pages/LpaAuditPage'))
const ProductAuditPage = lazy(() => import('./pages/ProductAuditPage'))
const ProcessingActivitiesRegister = lazy(() => import('./pages/ProcessingActivitiesRegister'))
const DataBreachRegister = lazy(() => import('./pages/DataBreachRegister'))
const DpiaAssessments = lazy(() => import('./pages/DpiaAssessments'))
const ProcessorAgreements = lazy(() => import('./pages/ProcessorAgreements'))
const RiskAssessmentRegister = lazy(() => import('./pages/RiskAssessmentRegister'))
const StatementOfApplicability = lazy(() => import('./pages/StatementOfApplicability'))
const InformationAssetInventory = lazy(() => import('./pages/InformationAssetInventory'))
const InformationClassification = lazy(() => import('./pages/InformationClassification'))
const PrivacyPolicy = lazy(() => import('./pages/PrivacyPolicy'))
const ComplianceAuditVisual = lazy(() => import('./pages/ComplianceAuditVisual'))
const DataRetentionDashboard = lazy(() => import('./pages/DataRetentionDashboard'))
// Ola 3A — Gobierno multi-sistema (V758)
const PoliticasGestion = lazy(() => import('./pages/PoliticasGestion'))
const ContextoOrganizacion = lazy(() => import('./pages/ContextoOrganizacion'))
const PartesInteresadas = lazy(() => import('./pages/PartesInteresadas'))
const RequisitosLegales = lazy(() => import('./pages/RequisitosLegales'))
const PlanComunicacion = lazy(() => import('./pages/PlanComunicacion'))
const SalidasNoConformes = lazy(() => import('./pages/SalidasNoConformes'))
const IncidentesSeguridad = lazy(() => import('./pages/IncidentesSeguridad'))
const ControlPlanList = lazy(() => import('./pages/ControlPlanList'))
const ControlPlanDetail = lazy(() => import('./pages/ControlPlanDetail'))
const ControlPlanEditor = lazy(() => import('./pages/ControlPlanEditor'))
const DocumentTraceability = lazy(() => import('./pages/DocumentTraceability'))
const CascadeTimeline = lazy(() => import('./pages/CascadeTimeline'))
const CascadeDashboard = lazy(() => import('./pages/CascadeDashboard'))
const DocumentTypes = lazy(() => import('./pages/DocumentTypes'))
const DimensionalReportList = lazy(() => import('./pages/DimensionalReportList'))
const DimensionalReportDetail = lazy(() => import('./pages/DimensionalReportDetail'))

// Producción
const ProductionDashboard = lazy(() => import('./pages/ProductionDashboard'))
const ProductionOrderList = lazy(() => import('./pages/ProductionOrderList'))
const ProductionOrderDetail = lazy(() => import('./pages/ProductionOrderDetail'))
const TimeEntryPanel = lazy(() => import('./pages/TimeEntryPanel'))
const WorkcenterList = lazy(() => import('./pages/WorkcenterList'))
const ManagementDashboard = lazy(() => import('./pages/ManagementDashboard'))
const FinanceDashboard = lazy(() => import('./pages/FinanceDashboard'))
const FinancialControllerDashboard = lazy(() => import('./pages/FinancialControllerDashboard'))

// GCT Precio Hora
const GctDashboard = lazy(() => import('./pages/GctDashboard'))
const GctConfig = lazy(() => import('./pages/GctConfig'))

// Costing / Hermes
const CostingDashboard = lazy(() => import('./pages/CostingDashboard'))
const DieCostDetail = lazy(() => import('./pages/DieCostDetail'))

// Logística
const LogisticsDashboard = lazy(() => import('./pages/LogisticsDashboard'))
const ShipmentList = lazy(() => import('./pages/ShipmentList'))

// Financiero
const InvoiceList = lazy(() => import('./pages/InvoiceList'))
const AccountsReceivable = lazy(() => import('./pages/AccountsReceivable'))

// Diseño de Banda
const StripDesignList = lazy(() => import('./pages/StripDesignList'))
const StripDesignDetail = lazy(() => import('./pages/StripDesignDetail'))
const StripDesignCreate = lazy(() => import('./pages/StripDesignCreate'))
const StripDesignIAProposal = lazy(() => import('./pages/StripDesignIAProposal'))

// Permisos IA
const RagPermissions = lazy(() => import('./pages/RagPermissions'))

// Analizador IA
const AiAnalyzer = lazy(() => import('./pages/AiAnalyzer'))
const AiDbAdmin = lazy(() => import('./pages/AiDbAdmin'))
const AiItChat = lazy(() => import('./pages/AiItChat'))
// DeptChat — chat con IAs departamentales (Ingenieria / Security AI)
const DeptChatPage = lazy(() => import('./pages/DeptChat/DeptChatPage'))

// IA Dashboard — estado unificado del layer IA
const IADashboard = lazy(() => import('./pages/IADashboard'))

// STT (Speech-to-Text) V710 — speech.heard_audio + Whisper local
// Lazy chunk obligatorio (norma frontend_lazy_chunks_manualchunks)
const STTPage = lazy(() => import('./pages/stt/STTPage'))

// M37: Compliance, Sustainability, AI Natural Query
const ComplianceDashboard = lazy(() => import('./pages/ComplianceDashboard'))
const SustainabilityDashboard = lazy(() => import('./pages/SustainabilityDashboard'))
const AiNaturalQuery = lazy(() => import('./pages/AiNaturalQuery'))

// Supplier Management
const SupplierList = lazy(() => import('./pages/SupplierList'))
const SupplierDetail = lazy(() => import('./pages/SupplierDetail'))

// M38: Security, Procurement, Engineering
const SecurityDashboard = lazy(() => import('./pages/SecurityDashboard'))
const ProcurementDashboard = lazy(() => import('./pages/ProcurementDashboard'))
const EngineeringOps = lazy(() => import('./pages/EngineeringOps'))

// M106: Engineering Workflows
const EngineeringWorkflowDashboard = lazy(() => import('./pages/EngineeringWorkflowDashboard'))
const FeasibilityEditor = lazy(() => import('./pages/FeasibilityEditor'))
const DieBudgetView = lazy(() => import('./pages/DieBudgetView'))
const DrawingManager = lazy(() => import('./pages/DrawingManager'))
const EngineeringClientDocs = lazy(() => import('./pages/EngineeringClientDocs'))

// M40-45: Quality Advanced, Supply Chain, ESG, Digital Thread
const QualityAdvanced = lazy(() => import('./pages/QualityAdvanced'))
const SupplyChainDashboard = lazy(() => import('./pages/SupplyChainDashboard'))
const EsgDashboard = lazy(() => import('./pages/EsgDashboard'))
const DigitalThreadDashboard = lazy(() => import('./pages/DigitalThreadDashboard'))

// GAP 9: Material Batch Management - Control Documental de Coladas + Certificados 3.1
const MaterialBatchManagement = lazy(() => import('./pages/MaterialBatchManagement'))

// GAP 6: Geometric Clustering - 3D Parametric Search
const ClusteringGeometricoUI = lazy(() => import('./pages/ClusteringGeometricoUI'))

// GAP 5: Advanced Audit System + Document Control
const AuditDashboard = lazy(() => import('./pages/ComplianceAuditDashboard'))

// GAP 4: Supplier Qualification + Dynamic Scoring
const SupplierQualificationDashboard = lazy(() => import('./pages/SupplierQualificationDashboard'))

// GAP 3: Integrated Traceability (Piece + Batch + Machine)
const TraceabilityTimeline = lazy(() => import('./pages/TraceabilityTimeline'))

// GAP 2: Smart Notifications + Alerts System
const NotificationCenter = lazy(() => import('./pages/NotificationCenter'))

// GAP 1: Advanced Reporting + BI System
const BIDashboard = lazy(() => import('./pages/BIDashboard'))

// GAP 7: Advanced Audit Log + Compliance System
const ComplianceAuditDashboard = lazy(() => import('./pages/ComplianceAuditDashboard'))

// GAP 8: User Management + RBAC System
const UserManagementDashboard = lazy(() => import('./pages/UserManagementDashboard'))

// M107: PPAP Generator
const PpapManager = lazy(() => import('./pages/PpapManager'))

// M108: Subcontracting Module
const SubcontractingDashboard = lazy(() => import('./pages/SubcontractingDashboard'))

// M109: Multi-Machine Operator Control
const OperatorMachineBoard = lazy(() => import('./pages/OperatorMachineBoard'))

// Report Generator
const ReportGenerator = lazy(() => import('./pages/ReportGenerator'))

// Orphan modules: Sage, Reports Dashboard, Department Relations
const SageDashboard = lazy(() => import('./pages/SageDashboard'))
const ReportsDashboard = lazy(() => import('./pages/ReportsDashboard'))
const DepartmentRelationsDashboard = lazy(() => import('./pages/DepartmentRelationsDashboard'))

// Lot Sheet (Hoja de Lote)
const LotSheet = lazy(() => import('./pages/LotSheet'))

// Tutorials
const TutorialsPage = lazy(() => import('./pages/TutorialsPage'))

// M105: Quality Reactive — SPC, NC, 8D, AQL
const QualityReactiveDashboard = lazy(() => import('./pages/QualityReactiveDashboard'))
const NonConformityDetail = lazy(() => import('./pages/NonConformityDetail'))
const EightDReport = lazy(() => import('./pages/EightDReport'))
const SpcDashboard = lazy(() => import('./pages/SpcDashboard'))

// M50: Lifecycle — Proyectos, Kiosk 3 Botones, Cola Tareas
const ProjectDashboard = lazy(() => import('./pages/ProjectDashboard'))
const ThreeButtonKiosk = lazy(() => import('./pages/ThreeButtonKiosk'))
const KioskProductionPanel = lazy(() => import('./pages/KioskProductionPanel'))
const TaskQueuePage = lazy(() => import('./pages/TaskQueuePage'))
const ManualCompanero = lazy(() => import('./pages/ManualCompanero'))
const RdiDashboard = lazy(() => import('./pages/RdiDashboard'))
const RdiProjectDetail = lazy(() => import('./pages/RdiProjectDetail'))
const ActivityMonitor = lazy(() => import('./pages/ActivityMonitor'))
const HimInterventions = lazy(() => import('./pages/HimInterventions'))
const AuditPortal = lazy(() => import('./pages/AuditPortal'))
const SuggestionBox = lazy(() => import('./pages/SuggestionBox'))
const SuggestionWall = lazy(() => import('./pages/SuggestionWall'))
const GeometryDetail = lazy(() => import('./pages/GeometryDetail'))
const KanbanBoard = lazy(() => import('./pages/KanbanBoard'))
const MaintenanceKanban = lazy(() => import('./pages/MaintenanceKanban'))
const MasterData = lazy(() => import('./pages/MasterData'))
const SidebarEditorPage = lazy(() => import('./pages/SidebarEditorPage'))
const ApprovalDashboard = lazy(() => import('./pages/ApprovalDashboard'))
const DataQualityDashboard = lazy(() => import('./pages/DataQualityDashboard'))
const InternalInvoices = lazy(() => import('./pages/InternalInvoices'))
const InterCompanyDashboard = lazy(() => import('./pages/InterCompanyDashboard'))

// Spare Parts Management (M112 + M144)
const SparePartsNew = lazy(() => import('./pages/SparePartsNew'))
const SparePartsDashboard = lazy(() => import('./pages/SparePartsDashboard'))
const SparePartDetail = lazy(() => import('./pages/SparePartDetail'))
const SpareStockAlerts = lazy(() => import('./pages/SpareStockAlerts'))
const ReorderDrafts = lazy(() => import('./pages/ReorderDrafts'))
const CertificatesList = lazy(() => import('./pages/CertificatesList'))
const CannibalismDashboard = lazy(() => import('./pages/CannibalismDashboard'))
const SpareKpiDashboard = lazy(() => import('./pages/SpareKpiDashboard'))

// M132: Normalized Components
const NormalizedComponents = lazy(() => import('./pages/NormalizedComponents'))

// M120-123: Wave 1 Modules
const DesignProjects = lazy(() => import('./pages/DesignProjects'))
const FinishedGoodsWarehouse = lazy(() => import('./pages/FinishedGoodsWarehouse'))
const PaymentTracking = lazy(() => import('./pages/PaymentTracking'))
const EpiManagement = lazy(() => import('./pages/EpiManagement'))

// M125-128: Wave 2 Modules
const ItTickets = lazy(() => import('./pages/ItTickets'))
const IncomingQuality = lazy(() => import('./pages/IncomingQuality'))
const SupplierContracts = lazy(() => import('./pages/SupplierContracts'))
const ShippingDashboard = lazy(() => import('./pages/ShippingDashboard'))
const ConcilioV27Dashboard = lazy(() => import('./pages/ConcilioV27Dashboard'))

// NM2-2: Historial sesiones GDPR Art.14 + TISAX L4
const MySessions = lazy(() => import('./pages/MySessions'))
// NM2-1: Credenciales biométricas GDPR Art. 7.3 derecho revocación
const BiometricCredentials = lazy(() => import('./pages/BiometricCredentials'))
// ADR-025 enjambre folder structure introspection
const EnjambreDashboard = lazy(() => import('./pages/EnjambreDashboard'))
const EnjambreCajaDetail = lazy(() => import('./pages/EnjambreCajaDetail'))
const SystemMetrics = lazy(() => import('./pages/SystemMetrics'))
const DirectorDashboard = lazy(() => import('./pages/DirectorDashboard'))

// M147: 45 Experts
const TVDisplay = lazy(() => import('./pages/TVDisplay'))
const PredictiveMaintenance = lazy(() => import('./pages/PredictiveMaintenance'))
const VdaEvidence = lazy(() => import('./pages/VdaEvidence'))

// M150: Automation 5S Engine
const AutomationDashboard = lazy(() => import('./pages/AutomationDashboard'))
// M152: 10 Motores de Cálculo
const CalculationEnginesPage = lazy(() => import('./pages/CalculationEnginesPage'))
// Capacity Simulation (IA 32B)
const CapacitySimulation = lazy(() => import('./pages/CapacitySimulation'))
// BD Maintenance Dashboard
const BdMaintenanceDashboard = lazy(() => import('./pages/BdMaintenanceDashboard'))
const MaintenanceReports = lazy(() => import('./pages/MaintenanceReports'))
// GMAO — Gestión de Activos Físicos
const GmaoDashboard = lazy(() => import('./pages/GmaoDashboard'))
// Executive Dashboard
const ExecutiveDashboard = lazy(() => import('./pages/ExecutiveDashboard'))
// Fitxes Tècniques
const TechnicalDataSheets = lazy(() => import('./pages/TechnicalDataSheets'))
// ISA-95 Equipment Hierarchy
const Isa95EquipmentTree = lazy(() => import('./pages/Isa95EquipmentTree'))
// VDA 6.3 Audit Dashboard
const VdaAuditDashboard = lazy(() => import('./pages/VdaAuditDashboard'))

// Sprint 1-4: Paneles industriales y dashboards especializados
const AndonPanel = lazy(() => import('./pages/AndonPanel'))
const AndonBoard = lazy(() => import('./pages/AndonBoard'))
const TripleCheckPanel = lazy(() => import('./pages/TripleCheckPanel'))
const LEDStatusPanel = lazy(() => import('./pages/LEDStatusPanel'))
const PickToLightPanel = lazy(() => import('./pages/PickToLightPanel'))
const FractalQueuesPanel = lazy(() => import('./pages/FractalQueuesPanel'))
const NotaryDashboard = lazy(() => import('./pages/NotaryDashboard'))
const HoldingExecutiveDashboard = lazy(() => import('./pages/HoldingExecutiveDashboard'))
const AuditorIATFDashboard = lazy(() => import('./pages/AuditorIATFDashboard'))
const BiometricLogin = lazy(() => import('./pages/BiometricLogin'))
const GDPRConsentPanel = lazy(() => import('./pages/GDPRConsentPanel'))
const AIHITLPanel = lazy(() => import('./pages/AIHITLPanel'))
const ILUODashboard = lazy(() => import('./pages/ILUODashboard'))

// Admin — Master Data (CSR + Interchangeability)
const CsrRequirementsAdmin = lazy(() => import('./pages/CsrRequirementsAdmin'))
const InterchangeabilityGroupsAdmin = lazy(() => import('./pages/InterchangeabilityGroupsAdmin'))

// ComponentRedirect eliminado 2026-05-29: ahora /components/:id apunta directamente
// a ComponentDetail (editor #107). Para vista recambio: ruta /spare-parts/:id.

/** Wrappers Sprint 1-4: inyectan el usuario autenticado como prop */
function GDPRConsentPanelWrapper() {
  const { user } = useAuth()
  return <GDPRConsentPanel staffId={user?.staff_id ?? ''} />
}

function AIHITLPanelWrapper() {
  const { user } = useAuth()
  return <AIHITLPanel reviewerId={user?.staff_id ?? ''} />
}

/** Wrapper que protege rutas privadas con control de nivel de seguridad */
function RequireAuth({ children, minLevel }: { children: JSX.Element; minLevel?: number }) {
  const { isAuthenticated, isLoading, user } = useAuth()
  const location = useLocation()

  if (isLoading) {
    return (
      <div className="flex items-center justify-center h-screen bg-gray-50">
        <div className="text-center">
          <svg className="animate-spin h-8 w-8 text-paver-blue mx-auto mb-3" viewBox="0 0 24 24">
            <circle className="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" strokeWidth="4" fill="none" />
            <path className="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8v4a4 4 0 00-4 4H4z" />
          </svg>
          <p className="text-sm text-gray-600 dark:text-gray-300">Verificando sesión...</p>
        </div>
      </div>
    )
  }

  if (!isAuthenticated) {
    return <Navigate to="/login" state={{ from: location }} replace />
  }

  // Verificar nivel de seguridad mínimo
  if (minLevel != null && (user?.security_level ?? 0) < minLevel) {
    return (
      <div className="flex items-center justify-center h-screen bg-gray-50">
        <div className="bg-white p-8 rounded-xl shadow-lg max-w-md text-center">
          <div className="w-14 h-14 bg-red-100 rounded-full flex items-center justify-center mx-auto mb-4">
            <svg className="w-7 h-7 text-red-600" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M12 9v2m0 4h.01M5.07 19h13.86c1.1 0 1.79-1.19 1.24-2.12l-6.93-12c-.55-.95-1.92-.95-2.48 0l-6.93 12c-.55.93.14 2.12 1.24 2.12z" />
            </svg>
          </div>
          <h2 className="text-xl font-bold text-gray-800 mb-2">Acceso Denegado</h2>
          <p className="text-gray-600 dark:text-gray-300 mb-6 text-sm">
            No tienes permisos suficientes para acceder a esta sección.
            Se requiere nivel de seguridad {minLevel} o superior.
          </p>
          <button
            onClick={() => window.history.back()}
            className="px-5 py-2 bg-paver-blue text-white rounded-lg hover:bg-paver-blue/90 transition-colors text-sm font-medium"
          >
            Volver
          </button>
        </div>
      </div>
    )
  }

  return children
}

function InactivityWarning() {
  const { showTimeoutWarning, dismissTimeoutWarning } = useAuth()
  if (!showTimeoutWarning) return null
  return (
    <div className="fixed top-4 left-1/2 -translate-x-1/2 z-[9999] bg-yellow-50 border border-yellow-300 text-yellow-800 px-6 py-3 rounded-xl shadow-lg flex items-center gap-4 max-w-lg">
      <svg className="w-5 h-5 flex-shrink-0 text-yellow-600" fill="none" stroke="currentColor" viewBox="0 0 24 24">
        <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M12 9v2m0 4h.01M5.07 19h13.86c1.1 0 1.79-1.19 1.24-2.12l-6.93-12c-.55-.95-1.92-.95-2.48 0l-6.93 12c-.55.93.14 2.12 1.24 2.12z" />
      </svg>
      <div className="flex-1">
        <p className="text-sm font-medium">Tu sesión se cerrará en 5 minutos por inactividad.</p>
        <p className="text-xs text-yellow-600">Mueve el ratón o pulsa una tecla para mantenerla activa.</p>
      </div>
      <button onClick={dismissTimeoutWarning} className="text-yellow-700 hover:text-yellow-900 font-medium text-sm">
        OK
      </button>
    </div>
  )
}

// ServiceWorkerUpdateBanner removido tras Big Bang ADR-002 (2026-05-18):
// PWA causaba cache inconsistente entre navegadores. Reactivar solo con estrategia PWA limpia.

function AppContent() {
  // Hook global de manejo de conflictos de locking
  useConflictHandler()

  return (
    <>
      <ConflictDialog />
      <InactivityWarning />
      <OfflineIndicator />
      <Suspense fallback={<div className="flex items-center justify-center h-screen"><div className="animate-spin h-8 w-8 border-4 border-blue-500 border-t-transparent rounded-full"></div></div>}>
    <Routes>
      {/* Rutas públicas */}
      <Route path="/login" element={<Login />} />
      {/* Sprint 3 ADR-043: wizard 3 capas — coexiste con /login durante migracion */}
      <Route path="/login3capas" element={<Login3CapasPage />} />
      <Route path="/auth/biometric-enrollment" element={<BiometricEnrollment />} />
      <Route path="/auth/biometric-verify" element={<BiometricVerification />} />
      <Route path="/auth/passwordless-login" element={<PasswordlessLogin />} />
      <Route path="/auth/biometric-login" element={<BiometricLogin />} />

      {/* Rutas protegidas */}
      <Route element={
        <RequireAuth>
          <MainLayout />
        </RequireAuth>
      }>
        {/* ADR-010 A1.1 (2026-05-21): minLevel aplicado a rutas operativas.
            Convenciones: L1 operario, L2 técnico/comercial, L3 supervisor CNC,
            L4 gerencia, L5+ admin sistema. */}
        <Route path="/" element={<RequireAuth minLevel={1}><DashboardRouter /></RequireAuth>} />
        <Route path="/portal" element={<RequireAuth minLevel={1}><Portal /></RequireAuth>} />
        <Route path="/dashboard" element={<RequireAuth minLevel={1}><Dashboard /></RequireAuth>} />
        <Route path="/datos" element={<RequireAuth minLevel={5}><DataExplorer /></RequireAuth>} />
        <Route path="/pre-auditoria" element={<RequireAuth minLevel={5}><PreAudit /></RequireAuth>} />
        <Route path="/biometric-verify" element={<RequireAuth minLevel={1}><BiometricVerify /></RequireAuth>} />
        <Route path="/dies" element={<RequireAuth minLevel={2}><DieList /></RequireAuth>} />
        <Route path="/dies/new" element={<RequireAuth minLevel={2}><DieCreate /></RequireAuth>} />
        <Route path="/dies/:id" element={<RequireAuth minLevel={2}><DieDetail /></RequireAuth>} />
        <Route path="/dies/:id/components-manager" element={<RequireAuth minLevel={2}><DieComponentsManager /></RequireAuth>} />
        <Route path="/dies/:dieId/timeline" element={<RequireAuth minLevel={2}><DieTimeline /></RequireAuth>} />
        <Route path="/engineering/tonnage-gate" element={<RequireAuth minLevel={2}><TonnageGateDashboard /></RequireAuth>} />
        <Route path="/spare-parts/bcp" element={<RequireAuth minLevel={2}><BcpDashboard /></RequireAuth>} />
        <Route path="/products" element={<RequireAuth minLevel={1}><ProductList /></RequireAuth>} />
        <Route path="/products/:id" element={<RequireAuth minLevel={1}><ProductDetail /></RequireAuth>} />
        <Route path="/components" element={<RequireAuth minLevel={1}><ComponentList /></RequireAuth>} />
        <Route path="/components/new" element={<RequireAuth minLevel={2}><ComponentNew /></RequireAuth>} />
        <Route path="/components/:id" element={<RequireAuth minLevel={1}><ComponentDetail /></RequireAuth>} />
        <Route path="/warehouse-inventory" element={<RequireAuth minLevel={2}><WarehouseInventory /></RequireAuth>} />
        <Route path="/work-orders" element={<RequireAuth minLevel={1}><WorkOrderList /></RequireAuth>} />
        <Route path="/work-orders/new" element={<RequireAuth minLevel={2}><WorkOrderCreate /></RequireAuth>} />
        <Route path="/work-orders/:id" element={<RequireAuth minLevel={1}><WorkOrderDetail /></RequireAuth>} />
        <Route path="/kanban" element={<RequireAuth minLevel={2}><KanbanBoard /></RequireAuth>} />
        <Route path="/maintenance-kanban" element={<RequireAuth minLevel={2}><MaintenanceKanban /></RequireAuth>} />
        <Route path="/manufacturing-orders" element={<RequireAuth minLevel={1}><ManufacturingOrders /></RequireAuth>} />
        <Route path="/manufacturing-orders/:id" element={<RequireAuth minLevel={1}><ManufacturingOrderDetail /></RequireAuth>} />
        <Route path="/oee-dashboard" element={<RequireAuth minLevel={2}><OeeDashboard /></RequireAuth>} />
        <Route path="/iot-monitor" element={<RequireAuth minLevel={2}><IoTMonitor /></RequireAuth>} />
        <Route path="/incidents" element={<RequireAuth minLevel={1}><IncidentList /></RequireAuth>} />
        <Route path="/traceability" element={<RequireAuth minLevel={2}><TraceabilityView /></RequireAuth>} />
        <Route path="/cnc-programs" element={<RequireAuth minLevel={3}><CncProgramList /></RequireAuth>} />
        <Route path="/cnc-programs/:id" element={<RequireAuth minLevel={3}><CncProgramDetail /></RequireAuth>} />
        <Route path="/cam-import" element={<RequireAuth minLevel={3}><CamProgramImport /></RequireAuth>} />
        <Route path="/stock" element={<RequireAuth minLevel={1}><StockOverview /></RequireAuth>} />
        <Route path="/spare-parts" element={<RequireAuth minLevel={2}><SparePartsDashboard /></RequireAuth>} />
        <Route path="/spare-parts/new" element={<RequireAuth minLevel={2}><SparePartsNew /></RequireAuth>} />
        <Route path="/spare-parts/alerts" element={<RequireAuth minLevel={2}><SpareStockAlerts /></RequireAuth>} />
        <Route path="/spare-parts/:id" element={<RequireAuth minLevel={2}><SparePartDetail /></RequireAuth>} />
        <Route path="/spare-parts/reorder" element={<RequireAuth minLevel={2}><ReorderDrafts /></RequireAuth>} />
        <Route path="/spare-parts/certificates" element={<RequireAuth minLevel={2}><CertificatesList /></RequireAuth>} />
        <Route path="/spare-parts/cannibalism" element={<RequireAuth minLevel={2}><CannibalismDashboard /></RequireAuth>} />
        <Route path="/spare-parts/kpi" element={<RequireAuth minLevel={3}><SpareKpiDashboard /></RequireAuth>} />
        <Route path="/normalized-components" element={<RequireAuth minLevel={2}><NormalizedComponents /></RequireAuth>} />
        <Route path="/kpi" element={<RequireAuth minLevel={3}><KpiDashboard /></RequireAuth>} />
        <Route path="/dome" element={<RequireAuth minLevel={5}><DomePanel /></RequireAuth>} />
        <Route path="/simulations" element={<RequireAuth minLevel={3}><SimulationPanel /></RequireAuth>} />
        <Route path="/simulations/:id" element={<RequireAuth minLevel={3}><SimulationDetail /></RequireAuth>} />
        <Route path="/simulation/capacity" element={<RequireAuth minLevel={3}><CapacitySimulation /></RequireAuth>} />
        <Route path="/change-password" element={<ChangePassword />} />
        <Route path="/settings/mfa" element={<RequireAuth minLevel={1}><MfaSetup /></RequireAuth>} />
        <Route path="/rrhh" element={<RequireAuth minLevel={4}><RrhhDashboard /></RequireAuth>} />
        <Route path="/rrhh/wellbeing" element={<RequireAuth minLevel={1}><WellbeingSurveys /></RequireAuth>} />
        <Route path="/rrhh/operator/:id" element={<RequireAuth minLevel={2}><RrhhOperatorProfile /></RequireAuth>} />
        <Route path="/rrhh/staff/:id" element={<RequireAuth minLevel={3}><StaffProfile /></RequireAuth>} />
        <Route path="/convenio" element={<RequireAuth minLevel={3}><ConvenioColectivo /></RequireAuth>} />
        <Route path="/escandallo" element={<RequireAuth minLevel={2}><EscandalloOferta /></RequireAuth>} />
        <Route path="/commercial/cost-estimates" element={<RequireAuth minLevel={2}><EscandalloOferta /></RequireAuth>} />
        <Route path="/staff-management" element={<RequireAuth minLevel={3}><StaffManagement /></RequireAuth>} />
        <Route path="/users" element={<RequireAuth minLevel={4}><UserManagement /></RequireAuth>} />
        <Route path="/phases" element={<RequireAuth minLevel={3}><PhaseTypeManagement /></RequireAuth>} />
        <Route path="/machining-templates" element={<RequireAuth minLevel={2}><MachiningTemplates /></RequireAuth>} />
        <Route path="/machines" element={<RequireAuth minLevel={3}><MachineManagement /></RequireAuth>} />
        <Route path="/machines/:id/telemetry" element={<RequireAuth minLevel={2}><MachineTelemetryDashboard /></RequireAuth>} />
        <Route path="/telemetry" element={<RequireAuth minLevel={2}><TelemetryOverview /></RequireAuth>} />
        <Route path="/diagnostics" element={<RequireAuth minLevel={3}><SystemDiagnostics /></RequireAuth>} />
        <Route path="/backups" element={<RequireAuth minLevel={5}><BackupRestore /></RequireAuth>} />
        <Route path="/admin/system" element={<RequireAuth minLevel={6}><SystemAdmin /></RequireAuth>} />
        <Route path="/admin/rbac-test" element={<RequireAuth minLevel={6}><RbacTest /></RequireAuth>} />
        <Route path="/documents" element={<RequireAuth minLevel={2}><DocumentManager /></RequireAuth>} />
        <Route path="/documents/upload" element={<RequireAuth minLevel={2}><DocumentUpload /></RequireAuth>} />
        <Route path="/documents/:id" element={<RequireAuth minLevel={2}><DocumentDetail /></RequireAuth>} />
        <Route path="/knowledge" element={<RequireAuth minLevel={1}><KnowledgeBase /></RequireAuth>} />
        <Route path="/knowledge/new" element={<RequireAuth minLevel={2}><KnowledgeCreate /></RequireAuth>} />
        <Route path="/knowledge/:id" element={<RequireAuth minLevel={1}><KnowledgeDetail /></RequireAuth>} />
        <Route path="/meetings" element={<RequireAuth minLevel={1}><MeetingList /></RequireAuth>} />
        <Route path="/meetings/new" element={<RequireAuth minLevel={2}><MeetingCreate /></RequireAuth>} />
        <Route path="/meetings/:id" element={<RequireAuth minLevel={1}><MeetingDetail /></RequireAuth>} />
        <Route path="/actions" element={<RequireAuth minLevel={1}><ActionsDashboard /></RequireAuth>} />
        <Route path="/external-projects" element={<RequireAuth minLevel={2}><ExternalProjectList /></RequireAuth>} />
        <Route path="/external-projects/new" element={<RequireAuth minLevel={2}><ExternalProjectCreate /></RequireAuth>} />
        <Route path="/external-projects/:id" element={<RequireAuth minLevel={2}><ExternalProjectDetail /></RequireAuth>} />
        <Route path="/raw-materials" element={<RequireAuth minLevel={2}><RawMaterialList /></RequireAuth>} />
        <Route path="/raw-materials/new" element={<RequireAuth minLevel={2}><RawMaterialDetail /></RequireAuth>} />
        <Route path="/raw-materials/:id" element={<RequireAuth minLevel={2}><RawMaterialDetail /></RequireAuth>} />
        <Route path="/visi" element={<RequireAuth minLevel={3}><VisiDashboard /></RequireAuth>} />
        <Route path="/visi/colors" element={<RequireAuth minLevel={3}><VisiColorStandards /></RequireAuth>} />
        <Route path="/visi/files" element={<RequireAuth minLevel={3}><VisiFileBrowser /></RequireAuth>} />
        <Route path="/visi/import" element={<RequireAuth minLevel={5}><ImportVisiTroquel /></RequireAuth>} />
        <Route path="/ai/zero-typing" element={<RequireAuth minLevel={5}><ZeroTypingViolations /></RequireAuth>} />

        {/* STT (Speech-to-Text) V710 — auth L1 (operario voz Zero-Typing) */}
        <Route path="/stt" element={<RequireAuth minLevel={1}><STTPage /></RequireAuth>} />
        <Route path="/stt/:audioId" element={<RequireAuth minLevel={1}><STTPage /></RequireAuth>} />
        <Route path="/machining-estimate" element={<RequireAuth minLevel={2}><MachiningEstimate /></RequireAuth>} />
        <Route path="/machining/wire-edm" element={<RequireAuth minLevel={2}><WireEdmCalculator /></RequireAuth>} />
        <Route path="/quotations" element={<RequireAuth minLevel={2}><QuotationList /></RequireAuth>} />
        <Route path="/quotations/new" element={<RequireAuth minLevel={2}><QuotationCreate /></RequireAuth>} />
        <Route path="/quotations/:id" element={<RequireAuth minLevel={2}><QuotationDetail /></RequireAuth>} />
        <Route path="/orders" element={<RequireAuth minLevel={2}><OrderList /></RequireAuth>} />
        <Route path="/orders/new" element={<RequireAuth minLevel={2}><OrderDetail /></RequireAuth>} />
        <Route path="/orders/:id" element={<RequireAuth minLevel={2}><OrderDetail /></RequireAuth>} />

        {/* Comercial V2 */}
        <Route path="/commercial/dashboard" element={<RequireAuth minLevel={2}><CommercialDashboard /></RequireAuth>} />
        <Route path="/commercial/opportunities" element={<RequireAuth minLevel={2}><CommercialDashboard /></RequireAuth>} />
        <Route path="/commercial/quotation-editor" element={<RequireAuth minLevel={2}><QuotationEditor /></RequireAuth>} />
        <Route path="/commercial/quotation-editor/:id" element={<RequireAuth minLevel={2}><QuotationEditor /></RequireAuth>} />
        <Route path="/commercial/order-tracking" element={<RequireAuth minLevel={2}><OrderTracking /></RequireAuth>} />
        <Route path="/commercial/client-orders/:id" element={<RequireAuth minLevel={2}><OrderTracking /></RequireAuth>} />
        <Route path="/commercial/claims" element={<RequireAuth minLevel={2}><CommercialDashboard /></RequireAuth>} />
        <Route path="/commercial/claims/:id" element={<RequireAuth minLevel={2}><ClaimDetail /></RequireAuth>} />

        {/* Calidad */}
        <Route path="/quality" element={<RequireAuth minLevel={2}><QualityDashboard /></RequireAuth>} />
        <Route path="/quality/ncr" element={<RequireAuth minLevel={2}><NcrList /></RequireAuth>} />
        <Route path="/quality/ncr/new" element={<RequireAuth minLevel={2}><NcrDetail /></RequireAuth>} />
        <Route path="/quality/ncr/:id" element={<RequireAuth minLevel={2}><NcrDetail /></RequireAuth>} />
        <Route path="/quality/amfe" element={<RequireAuth minLevel={2}><AmfeList /></RequireAuth>} />
        <Route path="/quality/amfe/new" element={<Navigate to="/quality/amfe" replace />} />
        <Route path="/quality/amfe/:id" element={<RequireAuth minLevel={2}><AmfeDetail /></RequireAuth>} />
        <Route path="/quality/msa" element={<RequireAuth minLevel={2}><MsaList /></RequireAuth>} />
        <Route path="/quality/capability" element={<RequireAuth minLevel={2}><CapabilityList /></RequireAuth>} />
        <Route path="/quality/spc-charts" element={<RequireAuth minLevel={2}><SpcCharts /></RequireAuth>} />
        <Route path="/quality/run-at-rate" element={<RequireAuth minLevel={2}><RunAtRateList /></RequireAuth>} />
        <Route path="/calidad/satisfaccion-cliente" element={<RequireAuth minLevel={2}><CustomerSatisfaction /></RequireAuth>} />
        <Route path="/prl/riesgos" element={<RequireAuth minLevel={2}><SafetyRisks /></RequireAuth>} />
        <Route path="/prl/accidentes" element={<RequireAuth minLevel={2}><WorkplaceIncidents /></RequireAuth>} />
        <Route path="/prl/formaciones" element={<RequireAuth minLevel={2}><SafetyTrainings /></RequireAuth>} />
        <Route path="/prl/vigilancia-salud" element={<RequireAuth minLevel={5}><MedicalSurveillance /></RequireAuth>} />
        <Route path="/medioambiente/energia" element={<RequireAuth minLevel={2}><EnergyReadings /></RequireAuth>} />
        <Route path="/medioambiente/residuos" element={<RequireAuth minLevel={2}><WasteRecords /></RequireAuth>} />
        <Route path="/medioambiente/esg-altas" element={<RequireAuth minLevel={2}><EsgInputs /></RequireAuth>} />
        <Route path="/conocimiento/lecciones" element={<RequireAuth minLevel={2}><LessonsLearned /></RequireAuth>} />
        <Route path="/conocimiento/transferencia" element={<RequireAuth minLevel={2}><KnowledgeTransfer /></RequireAuth>} />
        <Route path="/activos/ciclo-vida" element={<RequireAuth minLevel={2}><AssetLifecycle /></RequireAuth>} />
        <Route path="/ingenieria/cambios-eco" element={<RequireAuth minLevel={2}><EcoList /></RequireAuth>} />
        <Route path="/rgpd/derechos" element={<RequireAuth minLevel={5}><DataRights /></RequireAuth>} />

        {/* GDPR Privacy & Compliance Pages (IATF 8.2.3 + GDPR Art. 13/14) */}
        <Route path="/privacy-policy" element={<RequireAuth minLevel={1}><PrivacyPolicy /></RequireAuth>} />
        <Route path="/compliance/audit-trail" element={<RequireAuth minLevel={3}><ComplianceAuditVisual /></RequireAuth>} />
        <Route path="/compliance/data-retention" element={<RequireAuth minLevel={4}><DataRetentionDashboard /></RequireAuth>} />

        {/* Ola 2 - bloqueantes certificacion */}
        <Route path="/calidad/revision-direccion" element={<RequireAuth minLevel={2}><ManagementReviewPage /></RequireAuth>} />
        <Route path="/calidad/objetivos" element={<RequireAuth minLevel={2}><QualityObjectivesPage /></RequireAuth>} />
        <Route path="/calidad/riesgos-oportunidades" element={<RequireAuth minLevel={2}><RiskRegisterPage /></RequireAuth>} />
        <Route path="/calidad/programa-auditorias" element={<RequireAuth minLevel={2}><AuditProgramPage /></RequireAuth>} />
        <Route path="/calidad/auditorias-internas" element={<RequireAuth minLevel={2}><InternalAuditPage /></RequireAuth>} />
        <Route path="/calidad/lpa" element={<RequireAuth minLevel={2}><LpaAuditPage /></RequireAuth>} />
        <Route path="/calidad/auditoria-producto" element={<RequireAuth minLevel={2}><ProductAuditPage /></RequireAuth>} />
        <Route path="/ingenieria/revisiones-diseno" element={<RequireAuth minLevel={2}><DesignReviewPage /></RequireAuth>} />
        <Route path="/compliance/rat" element={<RequireAuth minLevel={4}><ProcessingActivitiesRegister /></RequireAuth>} />
        <Route path="/compliance/breaches" element={<RequireAuth minLevel={5}><DataBreachRegister /></RequireAuth>} />
        <Route path="/compliance/dpia" element={<RequireAuth minLevel={4}><DpiaAssessments /></RequireAuth>} />
        <Route path="/compliance/dpa" element={<RequireAuth minLevel={4}><ProcessorAgreements /></RequireAuth>} />
        <Route path="/security/risks" element={<RequireAuth minLevel={4}><RiskAssessmentRegister /></RequireAuth>} />
        <Route path="/security/soa" element={<RequireAuth minLevel={4}><StatementOfApplicability /></RequireAuth>} />
        <Route path="/security/assets" element={<RequireAuth minLevel={4}><InformationAssetInventory /></RequireAuth>} />
        <Route path="/security/classification" element={<RequireAuth minLevel={4}><InformationClassification /></RequireAuth>} />
        {/* Ola 3A — Gobierno multi-sistema (4.1/4.2/5.2/7.4/8.7/A.5.24-27) */}
        <Route path="/gobierno/politicas" element={<RequireAuth minLevel={2}><PoliticasGestion /></RequireAuth>} />
        <Route path="/gobierno/contexto" element={<RequireAuth minLevel={2}><ContextoOrganizacion /></RequireAuth>} />
        <Route path="/gobierno/partes-interesadas" element={<RequireAuth minLevel={2}><PartesInteresadas /></RequireAuth>} />
        <Route path="/gobierno/requisitos-legales" element={<RequireAuth minLevel={2}><RequisitosLegales /></RequireAuth>} />
        <Route path="/gobierno/comunicacion" element={<RequireAuth minLevel={2}><PlanComunicacion /></RequireAuth>} />
        <Route path="/gobierno/salidas-no-conformes" element={<RequireAuth minLevel={2}><SalidasNoConformes /></RequireAuth>} />
        <Route path="/gobierno/incidentes-seguridad" element={<RequireAuth minLevel={4}><IncidentesSeguridad /></RequireAuth>} />
        <Route path="/quality/control-plans" element={<RequireAuth minLevel={2}><ControlPlanList /></RequireAuth>} />
        <Route path="/quality/control-plans/:id" element={<RequireAuth minLevel={2}><ControlPlanDetail /></RequireAuth>} />
        <Route path="/quality/control-plans/:id/edit" element={<RequireAuth minLevel={2}><ControlPlanEditor /></RequireAuth>} />
        <Route path="/quality/document-chain" element={<RequireAuth minLevel={2}><DocumentTraceability /></RequireAuth>} />
        <Route path="/quality/cascade-timeline" element={<RequireAuth minLevel={2}><CascadeTimeline /></RequireAuth>} />
        <Route path="/quality/cascade-dashboard" element={<RequireAuth minLevel={2}><CascadeDashboard /></RequireAuth>} />
        <Route path="/quality/document-types" element={<RequireAuth minLevel={4}><DocumentTypes /></RequireAuth>} />
        <Route path="/quality/homologation" element={<RequireAuth minLevel={2}><HomologationChecklist /></RequireAuth>} />

        {/* PPAP Generator (M107) */}
        <Route path="/quality/ppap" element={<RequireAuth minLevel={2}><PpapManager /></RequireAuth>} />

        {/* GAP 9: Material Batch Management - Control Documental de Coladas + Certificados 3.1 */}
        <Route path="/quality/material-batches" element={<RequireAuth minLevel={2}><MaterialBatchManagement /></RequireAuth>} />

        {/* GAP 6: Geometric Clustering - 3D Parametric Search */}
        <Route path="/quality/clustering-3d" element={<RequireAuth minLevel={2}><ClusteringGeometricoUI /></RequireAuth>} />

        {/* GAP 5: Advanced Audit System + Document Control */}
        <Route path="/quality/audit" element={<RequireAuth minLevel={2}><AuditDashboard /></RequireAuth>} />

        {/* GAP 4: Supplier Qualification + Dynamic Scoring */}
        <Route path="/quality/suppliers" element={<RequireAuth minLevel={2}><SupplierQualificationDashboard /></RequireAuth>} />

        {/* GAP 3: Integrated Traceability (Piece + Batch + Machine) */}
        <Route path="/quality/traceability" element={<RequireAuth minLevel={2}><TraceabilityTimeline /></RequireAuth>} />

        <Route path="/quality/ppap/:id" element={<RequireAuth minLevel={2}><PpapManager /></RequireAuth>} />

        {/* Calidad Reactiva (M105) */}
        <Route path="/quality/reactive" element={<RequireAuth minLevel={2}><QualityReactiveDashboard /></RequireAuth>} />
        <Route path="/quality/reactive/nc" element={<Navigate to="/quality/reactive" replace />} />
        <Route path="/quality/reactive/nc/:id" element={<RequireAuth minLevel={2}><NonConformityDetail /></RequireAuth>} />
        <Route path="/quality/reactive/8d/:id" element={<RequireAuth minLevel={2}><EightDReport /></RequireAuth>} />
        <Route path="/quality/reactive/spc" element={<RequireAuth minLevel={2}><SpcDashboard /></RequireAuth>} />

        {/* Dimensional Reports */}
        <Route path="/quality/dimensional-reports" element={<RequireAuth minLevel={2}><DimensionalReportList /></RequireAuth>} />
        <Route path="/quality/dimensional-reports/new" element={<RequireAuth minLevel={2}><DimensionalReportDetail /></RequireAuth>} />
        <Route path="/quality/dimensional-reports/:id" element={<RequireAuth minLevel={2}><DimensionalReportDetail /></RequireAuth>} />

        {/* Producción */}
        <Route path="/production" element={<RequireAuth minLevel={2}><ProductionDashboard /></RequireAuth>} />
        <Route path="/production/orders" element={<RequireAuth minLevel={1}><ProductionOrderList /></RequireAuth>} />
        <Route path="/production/orders/new" element={<RequireAuth minLevel={2}><ProductionOrderDetail /></RequireAuth>} />
        <Route path="/production/orders/:id" element={<RequireAuth minLevel={1}><ProductionOrderDetail /></RequireAuth>} />
        <Route path="/production/workcenters" element={<RequireAuth minLevel={2}><WorkcenterList /></RequireAuth>} />
        <Route path="/time-entry" element={<RequireAuth minLevel={1}><TimeEntryPanel /></RequireAuth>} />
        <Route path="/operator-machines" element={<RequireAuth minLevel={2}><OperatorMachineBoard /></RequireAuth>} />

        {/* Dirección */}
        <Route path="/management-dashboard" element={<RequireAuth minLevel={4}><ManagementDashboard /></RequireAuth>} />
        <Route path="/executive-dashboard" element={<RequireAuth minLevel={4}><ExecutiveDashboard /></RequireAuth>} />
        <Route path="/finance-dashboard" element={<RequireAuth minLevel={4}><FinanceDashboard /></RequireAuth>} />
        <Route path="/financial/controller" element={<RequireAuth minLevel={3}><FinancialControllerDashboard /></RequireAuth>} />

        {/* GCT Precio Hora */}
        <Route path="/gct" element={<RequireAuth minLevel={3}><GctDashboard /></RequireAuth>} />
        <Route path="/gct/config" element={<RequireAuth minLevel={3}><GctConfig /></RequireAuth>} />

        {/* Costing / Motor Hermes */}
        <Route path="/costing" element={<RequireAuth minLevel={3}><CostingDashboard /></RequireAuth>} />
        <Route path="/costing/die/:id" element={<RequireAuth minLevel={3}><DieCostDetail /></RequireAuth>} />

        {/* Logística */}
        <Route path="/logistics-dashboard" element={<RequireAuth minLevel={3}><LogisticsDashboard /></RequireAuth>} />
        <Route path="/logistics/shipments" element={<RequireAuth minLevel={2}><ShipmentList /></RequireAuth>} />
        <Route path="/logistics/delivery-notes" element={<RequireAuth minLevel={2}><ShipmentList /></RequireAuth>} />

        {/* Financiero */}
        <Route path="/financial/invoices" element={<RequireAuth minLevel={3}><InvoiceList /></RequireAuth>} />
        <Route path="/financial/accounts-receivable" element={<RequireAuth minLevel={3}><AccountsReceivable /></RequireAuth>} />

        {/* Diseño de Banda */}
        <Route path="/strip-designs" element={<RequireAuth minLevel={2}><StripDesignList /></RequireAuth>} />
        <Route path="/strip-designs/new" element={<RequireAuth minLevel={2}><StripDesignCreate /></RequireAuth>} />
        <Route path="/strip-designs/ia-proposal" element={<RequireAuth minLevel={3}><StripDesignIAProposal /></RequireAuth>} />
        <Route path="/strip-designs/:id/edit" element={<RequireAuth minLevel={2}><StripDesignDetail /></RequireAuth>} />
        <Route path="/strip-designs/:id" element={<RequireAuth minLevel={2}><StripDesignDetail /></RequireAuth>} />

        {/* IA */}
        <Route path="/ai/permissions" element={<RequireAuth minLevel={4}><RagPermissions /></RequireAuth>} />
        <Route path="/ai/analyzer" element={<RequireAuth minLevel={2}><AiAnalyzer /></RequireAuth>} />
        <Route path="/ai/natural-query" element={<RequireAuth minLevel={2}><AiNaturalQuery /></RequireAuth>} />
        <Route path="/ai/db-admin" element={<RequireAuth minLevel={3}><AiDbAdmin /></RequireAuth>} />
        <Route path="/ai/it-chat" element={<RequireAuth minLevel={3}><AiItChat /></RequireAuth>} />
        {/* Chat IA departamental (Ingenieria + Security AI). El propio componente
            valida visibilidad de tabs por dept + security_level. minLevel=1 para
            que cualquier usuario pueda llegar; la pagina muestra "noAccess" si
            no tiene ningun canal disponible. */}
        <Route path="/ai/dept-chat" element={<RequireAuth minLevel={1}><DeptChatPage /></RequireAuth>} />

        {/* Compliance RGPD (M37) */}
        <Route path="/compliance" element={<RequireAuth minLevel={3}><ComplianceDashboard /></RequireAuth>} />

        {/* Portal de Auditorías */}
        <Route path="/audit-portal" element={<RequireAuth minLevel={2}><AuditPortal /></RequireAuth>} />

        {/* Sostenibilidad (M37) */}
        <Route path="/sustainability" element={<RequireAuth minLevel={2}><SustainabilityDashboard /></RequireAuth>} />

        {/* Supplier Management */}
        <Route path="/suppliers" element={<RequireAuth minLevel={2}><SupplierList /></RequireAuth>} />
        <Route path="/suppliers/new" element={<RequireAuth minLevel={3}><SupplierDetail /></RequireAuth>} />
        <Route path="/suppliers/:id" element={<RequireAuth minLevel={2}><SupplierDetail /></RequireAuth>} />

        {/* M38: Blindaje Absoluto */}
        <Route path="/security" element={<RequireAuth minLevel={5}><SecurityDashboard /></RequireAuth>} />
        <Route path="/procurement" element={<RequireAuth minLevel={2}><ProcurementDashboard /></RequireAuth>} />
        <Route path="/procurement/subcontracting" element={<RequireAuth minLevel={2}><SubcontractingDashboard /></RequireAuth>} />
        <Route path="/engineering-ops" element={<RequireAuth minLevel={2}><EngineeringOps /></RequireAuth>} />

        {/* M106: Engineering Workflows */}
        <Route path="/engineering/dashboard" element={<RequireAuth minLevel={2}><EngineeringWorkflowDashboard /></RequireAuth>} />
        <Route path="/engineering/feasibility" element={<RequireAuth minLevel={2}><FeasibilityEditor /></RequireAuth>} />
        <Route path="/engineering/feasibility/:id" element={<RequireAuth minLevel={2}><FeasibilityEditor /></RequireAuth>} />
        <Route path="/engineering/budgets" element={<RequireAuth minLevel={2}><DieBudgetView /></RequireAuth>} />
        <Route path="/engineering/budget/:id" element={<RequireAuth minLevel={2}><DieBudgetView /></RequireAuth>} />
        <Route path="/engineering/drawings" element={<RequireAuth minLevel={2}><DrawingManager /></RequireAuth>} />
        <Route path="/engineering/client-docs" element={<RequireAuth minLevel={2}><EngineeringClientDocs /></RequireAuth>} />
        <Route path="/engineering/technical-sheets" element={<RequireAuth minLevel={2}><TechnicalDataSheets /></RequireAuth>} />

        {/* M40-45: Quality Advanced, Supply Chain, ESG, Digital Thread */}
        <Route path="/quality/advanced" element={<RequireAuth minLevel={2}><QualityAdvanced /></RequireAuth>} />
        <Route path="/supply-chain" element={<RequireAuth minLevel={2}><SupplyChainDashboard /></RequireAuth>} />
        <Route path="/esg" element={<RequireAuth minLevel={2}><EsgDashboard /></RequireAuth>} />
        <Route path="/digital-thread" element={<RequireAuth minLevel={3}><DigitalThreadDashboard /></RequireAuth>} />

        {/* M50: Lifecycle */}
        <Route path="/projects" element={<RequireAuth minLevel={2}><ProjectDashboard /></RequireAuth>} />
        <Route path="/task-queue" element={<RequireAuth minLevel={1}><TaskQueuePage /></RequireAuth>} />
        <Route path="/manual-Compañero" element={<RequireAuth minLevel={1}><ManualCompanero /></RequireAuth>} />

        {/* I+D+i */}
        <Route path="/rdi" element={<RequireAuth minLevel={2}><RdiDashboard /></RequireAuth>} />
        <Route path="/rdi/project/:id" element={<RequireAuth minLevel={2}><RdiProjectDetail /></RequireAuth>} />

        {/* IT / Monitor Actividad */}
        <Route path="/activity-monitor" element={<RequireAuth minLevel={3}><ActivityMonitor /></RequireAuth>} />

        {/* Buzón de Sugerencias */}
        <Route path="/suggestions" element={<RequireAuth minLevel={1}><SuggestionBox /></RequireAuth>} />
        <Route path="/suggestion-wall" element={<RequireAuth minLevel={1}><SuggestionWall /></RequireAuth>} />

        {/* Approval Engine */}
        <Route path="/approvals" element={<RequireAuth minLevel={2}><ApprovalDashboard /></RequireAuth>} />

        {/* Data Quality Dashboard (M119) */}
        <Route path="/data-quality" element={<RequireAuth minLevel={3}><DataQualityDashboard /></RequireAuth>} />
        <Route path="/internal-invoices" element={<RequireAuth minLevel={3}><InternalInvoices /></RequireAuth>} />
        <Route path="/inter-company" element={<RequireAuth minLevel={3}><InterCompanyDashboard /></RequireAuth>} />

        {/* Datos Maestros */}
        <Route path="/master-data" element={<RequireAuth minLevel={4}><MasterData /></RequireAuth>} />
        <Route path="/sidebar-editor" element={<RequireAuth minLevel={6}><SidebarEditorPage /></RequireAuth>} />

        {/* M-082: Geometry Feature Learning */}
        <Route path="/geometry/:id" element={<RequireAuth minLevel={2}><GeometryDetail /></RequireAuth>} />

        {/* HIM Intervenciónes Matriceria */}
        <Route path="/him" element={<RequireAuth minLevel={2}><HimInterventions /></RequireAuth>} />
        <Route path="/him/new" element={<RequireAuth minLevel={2}><HimInterventions /></RequireAuth>} />
        <Route path="/him/:id" element={<RequireAuth minLevel={2}><HimInterventions /></RequireAuth>} />

        {/* Report Generator */}
        <Route path="/reports" element={<RequireAuth minLevel={2}><ReportGenerator /></RequireAuth>} />
        <Route path="/reports/dashboard" element={<RequireAuth minLevel={2}><ReportsDashboard /></RequireAuth>} />

        {/* Sage ERP Integration */}
        <Route path="/sage" element={<RequireAuth minLevel={3}><SageDashboard /></RequireAuth>} />

        {/* Department Relations & CHR */}
        <Route path="/department-relations" element={<RequireAuth minLevel={3}><DepartmentRelationsDashboard /></RequireAuth>} />

        {/* Hoja de Lote */}
        <Route path="/lot-sheet/:woId/:instanceId" element={<RequireAuth minLevel={2}><LotSheet /></RequireAuth>} />
        <Route path="/lot-sheet/:instanceId" element={<RequireAuth minLevel={2}><LotSheet /></RequireAuth>} />

        {/* Tutorials */}
        <Route path="/tutorials" element={<RequireAuth minLevel={1}><TutorialsPage /></RequireAuth>} />

        {/* M120: Design Projects */}
        <Route path="/engineering/projects" element={<RequireAuth minLevel={2}><DesignProjects /></RequireAuth>} />

        {/* M121: Finished Goods Warehouse */}
        <Route path="/logistics/finished-goods" element={<RequireAuth minLevel={2}><FinishedGoodsWarehouse /></RequireAuth>} />

        {/* M122: Payment Tracking */}
        <Route path="/payments" element={<RequireAuth minLevel={3}><PaymentTracking /></RequireAuth>} />

        {/* M123: EPI Management */}
        <Route path="/safety/epis" element={<RequireAuth minLevel={2}><EpiManagement /></RequireAuth>} />

        {/* M125: IT Ticketing */}
        <Route path="/it/tickets" element={<RequireAuth minLevel={2}><ItTickets /></RequireAuth>} />

        {/* M126: Incoming Quality Control */}
        <Route path="/quality/incoming" element={<RequireAuth minLevel={2}><IncomingQuality /></RequireAuth>} />

        {/* M127: Supplier Framework Contracts */}
        <Route path="/procurement/contracts" element={<RequireAuth minLevel={2}><SupplierContracts /></RequireAuth>} />

        {/* M128: Shipping Expeditions */}
        <Route path="/logistics/shipping-v2" element={<RequireAuth minLevel={2}><ShippingDashboard /></RequireAuth>} />

        {/* M134: Concilio V27 Compliance Dashboard */}
        <Route path="/concilio-v27" element={<RequireAuth minLevel={3}><ConcilioV27Dashboard /></RequireAuth>} />

        {/* M147: 45 Experts - Predictive Maintenance + VDA Evidence */}
        <Route path="/predictive-maintenance" element={<RequireAuth minLevel={2}><PredictiveMaintenance /></RequireAuth>} />
        <Route path="/quality/vda-evidence" element={<RequireAuth minLevel={2}><VdaEvidence /></RequireAuth>} />

        {/* M150: Automation 5S Engine */}
        <Route path="/automation" element={<RequireAuth minLevel={3}><AutomationDashboard /></RequireAuth>} />
        {/* M152: 10 Motores de Cálculo */}
        <Route path="/calculation-engines" element={<RequireAuth minLevel={3}><CalculationEnginesPage /></RequireAuth>} />

        {/* BD Maintenance Dashboard */}
        <Route path="/bd-maintenance" element={<RequireAuth minLevel={5}><BdMaintenanceDashboard /></RequireAuth>} />

        {/* Maintenance Reports — Estado, histórico e incidencias */}
        <Route path="/maintenance-reports" element={<RequireAuth minLevel={2}><MaintenanceReports /></RequireAuth>} />

        {/* GMAO — Gestión de Activos Físicos */}
        <Route path="/maintenance/gmao" element={<RequireAuth minLevel={2}><GmaoDashboard /></RequireAuth>} />

        {/* ISA-95 Equipment Hierarchy */}
        <Route path="/system/isa95" element={<RequireAuth minLevel={3}><Isa95EquipmentTree /></RequireAuth>} />

        {/* VDA 6.3 Audit Dashboard */}
        <Route path="/quality/vda" element={<RequireAuth minLevel={2}><VdaAuditDashboard /></RequireAuth>} />

        {/* GAP 2: Smart Notifications + Alerts */}
        <Route path="/quality/notifications" element={<RequireAuth minLevel={1}><NotificationCenter /></RequireAuth>} />

        {/* GAP 1: Advanced Reporting + BI Dashboard */}
        <Route path="/reporting/bi-dashboard" element={<RequireAuth minLevel={2}><BIDashboard /></RequireAuth>} />

        {/* GAP 7: Advanced Audit Log + Compliance System */}
        <Route path="/compliance/audit-dashboard" element={<RequireAuth minLevel={3}><ComplianceAuditDashboard /></RequireAuth>} />

        {/* GAP 8: User Management + RBAC System */}
        <Route path="/admin/user-management" element={<RequireAuth minLevel={4}><UserManagementDashboard /></RequireAuth>} />

        {/* Admin — Datos Maestros (CSR + Intercambiabilidad) */}
        <Route path="/admin/csr" element={<RequireAuth minLevel={3}><CsrRequirementsAdmin /></RequireAuth>} />
        <Route path="/admin/interchangeability" element={<RequireAuth minLevel={3}><InterchangeabilityGroupsAdmin /></RequireAuth>} />

        {/* Sprint 1-4: Paneles industriales y dashboards especializados */}
        <Route path="/production/andon" element={<RequireAuth minLevel={1}><AndonPanel /></RequireAuth>} />
        <Route path="/production/andon-board" element={<RequireAuth minLevel={2}><AndonBoard /></RequireAuth>} />
        <Route path="/production/triple-check" element={<RequireAuth minLevel={3}><TripleCheckPanel /></RequireAuth>} />
        <Route path="/maintenance/led-status" element={<RequireAuth minLevel={2}><LEDStatusPanel /></RequireAuth>} />
        <Route path="/logistics/pick-to-light" element={<RequireAuth minLevel={1}><PickToLightPanel /></RequireAuth>} />
        <Route path="/supervisor/fractal-queues" element={<RequireAuth minLevel={3}><FractalQueuesPanel /></RequireAuth>} />
        <Route path="/audit/notary" element={<RequireAuth minLevel={4}><NotaryDashboard /></RequireAuth>} />
        <Route path="/executive/holding" element={<RequireAuth minLevel={4}><HoldingExecutiveDashboard /></RequireAuth>} />
        <Route path="/audit/iatf" element={<RequireAuth minLevel={4}><AuditorIATFDashboard /></RequireAuth>} />
        <Route path="/profile/gdpr" element={<RequireAuth minLevel={1}><GDPRConsentPanelWrapper /></RequireAuth>} />
        {/* NM2-2: historial sesiones GDPR Art.14 + TISAX L4 (minLevel=1: todos los usuarios) */}
        <Route path="/my-sessions" element={<RequireAuth minLevel={1}><MySessions /></RequireAuth>} />
        <Route path="/my/biometric-credentials" element={<RequireAuth minLevel={1}><BiometricCredentials /></RequireAuth>} />
        <Route path="/enjambre" element={<RequireAuth minLevel={5}><EnjambreDashboard /></RequireAuth>} />
        <Route path="/enjambre/:empresa/:cajaSlug" element={<RequireAuth minLevel={5}><EnjambreCajaDetail /></RequireAuth>} />
        <Route path="/system/metrics" element={<RequireAuth minLevel={5}><SystemMetrics /></RequireAuth>} />
        <Route path="/director" element={<RequireAuth minLevel={6}><DirectorDashboard /></RequireAuth>} />
        <Route path="/ai/hitl" element={<RequireAuth minLevel={3}><AIHITLPanelWrapper /></RequireAuth>} />
        <Route path="/ai-dashboard" element={<RequireAuth minLevel={3}><IADashboard /></RequireAuth>} />
        <Route path="/rrhh/iluo" element={<RequireAuth minLevel={3}><ILUODashboard /></RequireAuth>} />
      </Route>

      {/* Kiosk 3 Botones — fullscreen, fuera del MainLayout */}
      <Route path="/kiosk-3b" element={
        <RequireAuth minLevel={1}><ThreeButtonKiosk /></RequireAuth>
      } />

      {/* Terminal de taller — fullscreen, fuera del MainLayout, nivel mínimo 2 */}
      <Route path="/kiosk" element={
        <RequireAuth minLevel={2}><PlantKioskView /></RequireAuth>
      } />

      {/* Kiosk Production Controls — fullscreen, fuera del MainLayout */}
      <Route path="/kiosk-production" element={
        <RequireAuth minLevel={1}><KioskProductionPanel /></RequireAuth>
      } />

      {/* TV Display — fullscreen, SIN auth, para pantallas de planta */}
      <Route path="/display" element={<TVDisplay />} />

      {/* Catch-all: redirige a dashboard */}
      <Route path="*" element={<Navigate to="/" replace />} />
    </Routes>
      </Suspense>
    </>
  )
}

export default function App() {
  return (
    <ErrorBoundary boundary="app-root">
      <AppContent />
    </ErrorBoundary>
  )
}
