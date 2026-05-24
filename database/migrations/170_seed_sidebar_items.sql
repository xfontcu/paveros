-- ═══════════════════════════════════════════════════════════════════════
-- Migración 170 — Seed inicial de nexus.sidebar_items
-- ═══════════════════════════════════════════════════════════════════════
-- Propósito: volcar la estructura actual del sidebar (MainLayout.tsx)
-- a la BD para que SidebarEditorPage pueda leerla/editarla sin hardcoding.
--
-- Estructura:
--   Nivel 1: sección (parent NULL, sin ruta)
--   Nivel 2: subgrupo (parent = sección, sin ruta) o item directo
--   Nivel 3: item (parent = subgrupo, con ruta)
--
-- Todos los items globales (company_id NULL).
-- Idempotente: usa NOT EXISTS por label_i18n_key.
-- ═══════════════════════════════════════════════════════════════════════

USE PaverBD;
GO

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

BEGIN TRANSACTION;
GO

-- Purgar seed anterior si existe (permite re-ejecución limpia)
DELETE FROM nexus.sidebar_items WHERE created_by IS NULL AND label_i18n_key LIKE 'sections.%';
DELETE FROM nexus.sidebar_items WHERE created_by IS NULL AND label_i18n_key LIKE 'sub.%';
DELETE FROM nexus.sidebar_items WHERE created_by IS NULL AND label_i18n_key LIKE 'nav.%';
GO

-- Variables para parent_ids
DECLARE @id_myWork UNIQUEIDENTIFIER = NEWID();
DECLARE @id_commercial UNIQUEIDENTIFIER = NEWID();
DECLARE @id_engineering UNIQUEIDENTIFIER = NEWID();
DECLARE @id_production UNIQUEIDENTIFIER = NEWID();
DECLARE @id_quality UNIQUEIDENTIFIER = NEWID();
DECLARE @id_logistics UNIQUEIDENTIFIER = NEWID();
DECLARE @id_maintenance UNIQUEIDENTIFIER = NEWID();
DECLARE @id_management UNIQUEIDENTIFIER = NEWID();
DECLARE @id_system UNIQUEIDENTIFIER = NEWID();

-- Subgroups
DECLARE @id_sub_sales UNIQUEIDENTIFIER = NEWID();
DECLARE @id_sub_catalog UNIQUEIDENTIFIER = NEWID();
DECLARE @id_sub_projects UNIQUEIDENTIFIER = NEWID();
DECLARE @id_sub_diesComp UNIQUEIDENTIFIER = NEWID();
DECLARE @id_sub_visi UNIQUEIDENTIFIER = NEWID();
DECLARE @id_sub_machining UNIQUEIDENTIFIER = NEWID();
DECLARE @id_sub_kiosks UNIQUEIDENTIFIER = NEWID();
DECLARE @id_sub_orders UNIQUEIDENTIFIER = NEWID();
DECLARE @id_sub_monitoring UNIQUEIDENTIFIER = NEWID();
DECLARE @id_sub_control UNIQUEIDENTIFIER = NEWID();
DECLARE @id_sub_ncr UNIQUEIDENTIFIER = NEWID();
DECLARE @id_sub_advanced UNIQUEIDENTIFIER = NEWID();
DECLARE @id_sub_doc UNIQUEIDENTIFIER = NEWID();
DECLARE @id_sub_mto UNIQUEIDENTIFIER = NEWID();
DECLARE @id_sub_warehouse UNIQUEIDENTIFIER = NEWID();
DECLARE @id_sub_purchasing UNIQUEIDENTIFIER = NEWID();
DECLARE @id_sub_rrhh UNIQUEIDENTIFIER = NEWID();
DECLARE @id_sub_finance UNIQUEIDENTIFIER = NEWID();
DECLARE @id_sub_reports UNIQUEIDENTIFIER = NEWID();
DECLARE @id_sub_standards UNIQUEIDENTIFIER = NEWID();
DECLARE @id_sub_ai UNIQUEIDENTIFIER = NEWID();
DECLARE @id_sub_collab UNIQUEIDENTIFIER = NEWID();
DECLARE @id_sub_admin UNIQUEIDENTIFIER = NEWID();

-- ─── NIVEL 1: SECCIONES ──────────────────────────────────────────────────
INSERT INTO nexus.sidebar_items (id, parent_id, label_i18n_key, default_label_es, icon, route, order_index, min_security_level)
VALUES
 (@id_myWork,      NULL, 'sections.myWork',      'Mi Trabajo',  'Home',       NULL, 10, 1),
 (@id_commercial,  NULL, 'sections.commercial',  'Comercial',   'Briefcase',  NULL, 20, 2),
 (@id_engineering, NULL, 'sections.engineering', 'Ingeniería',  'Wrench',     NULL, 30, 2),
 (@id_production,  NULL, 'sections.production',  'Producción',  'Factory',    NULL, 40, 1),
 (@id_quality,     NULL, 'sections.quality',     'Calidad',     'ShieldAlert',NULL, 50, 2),
 (@id_logistics,   NULL, 'sections.logistics',   'Logística',   'Truck',      NULL, 60, 2),
 (@id_maintenance, NULL, 'sections.maintenance', 'Mantenimiento','Wrench',    NULL, 70, 1),
 (@id_management,  NULL, 'sections.management',  'Gestión',     'Briefcase',  NULL, 80, 2),
 (@id_system,      NULL, 'sections.system',      'Sistema',     'Cog',        NULL, 90, 2);

-- ─── NIVEL 2: SUBGRUPOS ──────────────────────────────────────────────────
-- Comercial
INSERT INTO nexus.sidebar_items (id, parent_id, label_i18n_key, default_label_es, icon, order_index, min_security_level) VALUES
 (@id_sub_sales,    @id_commercial,  'sub.sales',             'Ventas',            'FileText',  10, 2),
 (@id_sub_catalog,  @id_commercial,  'sub.catalog',           'Catálogo',          'Package',   20, 1);

-- Ingeniería
INSERT INTO nexus.sidebar_items (id, parent_id, label_i18n_key, default_label_es, icon, order_index, min_security_level) VALUES
 (@id_sub_projects, @id_engineering, 'sub.projects',          'Proyectos',         'Briefcase', 10, 2),
 (@id_sub_diesComp, @id_engineering, 'sub.diesAndComponents', 'Troqueles y componentes','Wrench',20, 1),
 (@id_sub_visi,     @id_engineering, 'sub.visi',              'VISI / Tira',       'Cpu',       30, 3),
 (@id_sub_machining,@id_engineering, 'sub.machining',         'Mecanizado',        'Factory',   40, 2);

-- Producción
INSERT INTO nexus.sidebar_items (id, parent_id, label_i18n_key, default_label_es, icon, order_index, min_security_level) VALUES
 (@id_sub_kiosks,   @id_production,  'sub.kiosks',            'Kioscos',           'Monitor',    10, 1),
 (@id_sub_orders,   @id_production,  'sub.orders',            'Órdenes',           'Package',    20, 1),
 (@id_sub_monitoring,@id_production, 'sub.monitoring',        'Monitorización',    'Activity',   30, 2);

-- Calidad
INSERT INTO nexus.sidebar_items (id, parent_id, label_i18n_key, default_label_es, icon, order_index, min_security_level) VALUES
 (@id_sub_control,  @id_quality,     'sub.control',           'Control',           'ShieldAlert',10, 2),
 (@id_sub_ncr,      @id_quality,     'sub.nonConformities',   'No conformidades',  'AlertOctagon',20, 2),
 (@id_sub_advanced, @id_quality,     'sub.advanced',          'Avanzado',          'FlaskConical',30, 2),
 (@id_sub_doc,      @id_quality,     'sub.documentation',     'Documentación',     'FileText',   40, 2);

-- Mantenimiento
INSERT INTO nexus.sidebar_items (id, parent_id, label_i18n_key, default_label_es, icon, order_index, min_security_level) VALUES
 (@id_sub_mto,      @id_maintenance, 'sub.maintenance',       'Mantenimiento',     'Wrench',    10, 1),
 (@id_sub_warehouse,@id_maintenance, 'sub.warehouse',         'Almacén',           'Warehouse', 20, 1);

-- Gestión
INSERT INTO nexus.sidebar_items (id, parent_id, label_i18n_key, default_label_es, icon, order_index, min_security_level) VALUES
 (@id_sub_purchasing,@id_management, 'sub.purchasing',        'Compras',           'ShoppingCart',10, 2),
 (@id_sub_rrhh,     @id_management,  'sub.rrhh',              'RRHH',              'UserCog',    20, 3),
 (@id_sub_finance,  @id_management,  'sub.finance',           'Finanzas',          'DollarSign', 30, 3),
 (@id_sub_reports,  @id_management,  'sub.reports',           'Informes',          'FileText',   40, 2),
 (@id_sub_standards,@id_management,  'sub.standards',         'Normas',            'ShieldCheck',50, 2);

-- Sistema
INSERT INTO nexus.sidebar_items (id, parent_id, label_i18n_key, default_label_es, icon, order_index, min_security_level) VALUES
 (@id_sub_ai,       @id_system,      'sub.ai',                'Inteligencia Artificial','Brain',10, 2),
 (@id_sub_collab,   @id_system,      'sub.collaboration',     'Colaboración',      'BookOpen',  20, 2),
 (@id_sub_admin,    @id_system,      'sub.admin',             'Administración',    'Settings',  30, 4);

-- ─── NIVEL 3: ITEMS (rutas) ──────────────────────────────────────────────

-- Mi Trabajo (sin subgrupo, directo bajo sección)
INSERT INTO nexus.sidebar_items (parent_id, label_i18n_key, default_label_es, icon, route, order_index, min_security_level) VALUES
 (@id_myWork, 'nav.home',            'Inicio',              'Home',         '/',                  10, 1),
 (@id_myWork, 'nav.taskQueue',       'Cola de tareas',      'ClipboardList','/task-queue',        20, 1),
 (@id_myWork, 'nav.timeEntry',       'Fichaje',             'Clock',        '/time-entry',        30, 1),
 (@id_myWork, 'nav.documents',       'Documentos',          'FileText',     '/documents',         40, 1),
 (@id_myWork, 'nav.suggestions',     'Sugerencias',         'Lightbulb',    '/suggestions',       50, 1),
 (@id_myWork, 'nav.suggestionWall',  'Muro de sugerencias', 'Lightbulb',    '/suggestion-wall',   60, 1),
 (@id_myWork, 'nav.tutorials',       'Tutoriales',          'BookOpen',     '/tutorials',         70, 1),
 (@id_myWork, 'nav.companion',       'Manual Compañero',    'BookOpen',     '/manual-Compañero', 80, 1);

-- Comercial > Ventas
INSERT INTO nexus.sidebar_items (parent_id, label_i18n_key, default_label_es, icon, route, order_index, min_security_level) VALUES
 (@id_sub_sales, 'nav.commercialDashboard','Dashboard comercial','BarChart3','/commercial/dashboard', 10, 2),
 (@id_sub_sales, 'nav.quotations',         'Ofertas',            'FileText', '/quotations',           20, 2),
 (@id_sub_sales, 'nav.quotationEditor',    'Editor de ofertas',  'FileText', '/commercial/quotation-editor', 30, 2),
 (@id_sub_sales, 'nav.costEstimates',      'Estimaciones coste', 'Receipt',  '/commercial/cost-estimates', 40, 3),
 (@id_sub_sales, 'nav.orders',             'Pedidos',            'ShoppingCart','/orders',            50, 2),
 (@id_sub_sales, 'nav.orderTracking',      'Seguimiento pedido', 'Truck',    '/commercial/order-tracking', 60, 2),
 (@id_sub_sales, 'nav.clientClaims',       'Reclamaciones',      'AlertOctagon','/commercial/claims', 70, 2);

-- Comercial > Catálogo
INSERT INTO nexus.sidebar_items (parent_id, label_i18n_key, default_label_es, icon, route, order_index, min_security_level) VALUES
 (@id_sub_catalog, 'nav.products', 'Productos', 'Package', '/products', 10, 1);

-- Ingeniería > Proyectos
INSERT INTO nexus.sidebar_items (parent_id, label_i18n_key, default_label_es, icon, route, order_index, min_security_level) VALUES
 (@id_sub_projects, 'nav.engWorkflow',      'Workflow ingeniería','Workflow', '/engineering/dashboard',    10, 2),
 (@id_sub_projects, 'nav.feasibility',      'Estudio viabilidad', 'FileSearch','/engineering/feasibility', 20, 2),
 (@id_sub_projects, 'nav.dieBudgets',       'Presupuestos troquel','Calculator','/engineering/budgets',    30, 2),
 (@id_sub_projects, 'nav.projects',         'Proyectos',          'Briefcase','/projects',                 40, 2),
 (@id_sub_projects, 'nav.externalProjects', 'Proyectos externos', 'Globe',    '/external-projects',        50, 2),
 (@id_sub_projects, 'nav.designProjects',   'Proyectos diseño',   'Briefcase','/engineering/projects',     60, 2),
 (@id_sub_projects, 'nav.engineeringOps',   'Operaciones Ing.',   'Cog',      '/engineering-ops',          70, 2),
 (@id_sub_projects, 'nav.rdi',              'I+D+i',              'FlaskConical','/rdi',                   80, 2);

-- Ingeniería > Troqueles y componentes
INSERT INTO nexus.sidebar_items (parent_id, label_i18n_key, default_label_es, icon, route, order_index, min_security_level) VALUES
 (@id_sub_diesComp, 'nav.dashboard',        'Dashboard',          'BarChart3','/dashboard',             10, 1),
 (@id_sub_diesComp, 'nav.dies',             'Troqueles',          'Wrench',   '/dies',                  20, 1),
 (@id_sub_diesComp, 'nav.components',       'Componentes',        'Package',  '/components',            30, 1),
 (@id_sub_diesComp, 'nav.rawMaterials',     'Materias primas',    'Layers',   '/raw-materials',         40, 2),
 (@id_sub_diesComp, 'nav.dieDrawings',      'Planos troquel',     'Layers',   '/engineering/drawings',  50, 2),
 (@id_sub_diesComp, 'nav.clientDocs',       'Docs cliente',       'FileText', '/engineering/client-docs',60, 2),
 (@id_sub_diesComp, 'nav.technicalSheets',  'Fichas técnicas',    'ClipboardList','/engineering/technical-sheets',70,2),
 (@id_sub_diesComp, 'nav.controlPlans',     'Planes de control',  'Shield',   '/quality/control-plans', 80, 2);

-- Ingeniería > VISI
INSERT INTO nexus.sidebar_items (parent_id, label_i18n_key, default_label_es, icon, route, order_index, min_security_level) VALUES
 (@id_sub_visi, 'nav.visi',           'VISI',               'Cpu',      '/visi',                    10, 3),
 (@id_sub_visi, 'nav.visiColors',     'Colores VISI',       'Palette',  '/visi/colors',             20, 3),
 (@id_sub_visi, 'nav.stripDesign',    'Diseño de tira',     'Workflow', '/strip-designs',           30, 2),
 (@id_sub_visi, 'nav.stripProposal',  'Propuesta IA tira',  'Sparkles', '/strip-designs/ia-proposal',40, 3);

-- Ingeniería > Mecanizado
INSERT INTO nexus.sidebar_items (parent_id, label_i18n_key, default_label_es, icon, route, order_index, min_security_level) VALUES
 (@id_sub_machining, 'nav.cncPrograms',       'Programas CNC',     'Cpu',       '/cnc-programs',        10, 2),
 (@id_sub_machining, 'nav.phases',            'Fases',             'Factory',   '/phases',              20, 3),
 (@id_sub_machining, 'nav.machiningTemplates','Plantillas mec.',   'Factory',   '/machining-templates', 30, 2),
 (@id_sub_machining, 'nav.machiningEstimate', 'Estimación mec.',   'Calculator','/machining-estimate',  40, 2),
 (@id_sub_machining, 'nav.camImport',         'Importar CAM',      'Upload',    '/cam-import',          50, 2);

-- Producción > Kioscos
INSERT INTO nexus.sidebar_items (parent_id, label_i18n_key, default_label_es, icon, route, order_index, min_security_level) VALUES
 (@id_sub_kiosks, 'nav.kioskTaller',    'Kiosco taller',      'Monitor',     '/kiosk',            10, 1),
 (@id_sub_kiosks, 'nav.kiosk',          'Kiosco 3B',          'MonitorCheck','/kiosk-3b',         20, 1),
 (@id_sub_kiosks, 'nav.kioskProduction','Kiosco producción',  'Gauge',       '/kiosk-production', 30, 1);

-- Producción > Órdenes
INSERT INTO nexus.sidebar_items (parent_id, label_i18n_key, default_label_es, icon, route, order_index, min_security_level) VALUES
 (@id_sub_orders, 'nav.production',          'Producción',        'Factory',       '/production',            10, 1),
 (@id_sub_orders, 'nav.productionOrders',    'Órdenes producción','Package',       '/production/orders',     20, 1),
 (@id_sub_orders, 'nav.workcenters',         'Centros trabajo',   'Gauge',         '/production/workcenters',30, 1),
 (@id_sub_orders, 'nav.manufacturingOrders', 'OFs',               'Factory',       '/manufacturing-orders',  40, 1),
 (@id_sub_orders, 'nav.kanban',              'Kanban',            'LayoutDashboard','/kanban',               50, 2),
 (@id_sub_orders, 'nav.approvals',           'Aprobaciones',      'CheckCircle',   '/approvals',             60, 2);

-- Producción > Monitorización
INSERT INTO nexus.sidebar_items (parent_id, label_i18n_key, default_label_es, icon, route, order_index, min_security_level) VALUES
 (@id_sub_monitoring, 'nav.oee',             'OEE',            'Activity','/oee-dashboard',    10, 2),
 (@id_sub_monitoring, 'nav.telemetry',       'Telemetría',     'Activity','/telemetry',        20, 2),
 (@id_sub_monitoring, 'nav.machines',        'Máquinas',       'Cog',     '/machines',         30, 3),
 (@id_sub_monitoring, 'nav.operatorMachines','Operador-Máq.',  'Users',   '/operator-machines',40, 2),
 (@id_sub_monitoring, 'nav.iotMonitor',      'Monitor IoT',    'Radio',   '/iot-monitor',      50, 2);

-- Calidad > Control
INSERT INTO nexus.sidebar_items (parent_id, label_i18n_key, default_label_es, icon, route, order_index, min_security_level) VALUES
 (@id_sub_control, 'nav.quality',         'Calidad',             'ShieldAlert',   '/quality',             10, 2),
 (@id_sub_control, 'nav.controlPlans',    'Planes de control',   'ClipboardList', '/quality/control-plans',20, 2),
 (@id_sub_control, 'nav.spcDashboard',    'SPC Dashboard',       'BarChart3',     '/quality/reactive/spc',30, 2),
 (@id_sub_control, 'nav.incomingQuality', 'Calidad entrada',     'Package',       '/quality/incoming',    40, 2),
 (@id_sub_control, 'nav.homologation',    'Homologación',        'FileCheck',     '/quality/homologation',50, 2),
 (@id_sub_control, 'nav.traceability',    'Trazabilidad',        'Fingerprint',   '/traceability',        60, 2);

-- Calidad > No conformidades
INSERT INTO nexus.sidebar_items (parent_id, label_i18n_key, default_label_es, icon, route, order_index, min_security_level) VALUES
 (@id_sub_ncr, 'nav.qualityReactive','Calidad reactiva','Activity',   '/quality/reactive',10, 2),
 (@id_sub_ncr, 'nav.ncr',            'NCR',             'AlertOctagon','/quality/ncr',    20, 2),
 (@id_sub_ncr, 'nav.amfe',           'AMFE/FMEA',       'FileWarning','/quality/amfe',    30, 2),
 (@id_sub_ncr, 'nav.incidents',      'Incidencias',     'AlertOctagon','/incidents',      40, 2);

-- Calidad > Avanzado
INSERT INTO nexus.sidebar_items (parent_id, label_i18n_key, default_label_es, icon, route, order_index, min_security_level) VALUES
 (@id_sub_advanced, 'nav.qualityAdvanced','Calidad avanzada','FlaskConical', '/quality/advanced',     10, 2),
 (@id_sub_advanced, 'nav.ppap',           'PPAP',            'FileCheck',    '/quality/ppap',         20, 2),
 (@id_sub_advanced, 'nav.vdaEvidence',    'Evidencias VDA',  'ClipboardList','/quality/vda-evidence', 30, 2),
 (@id_sub_advanced, 'nav.vdaAudit',       'Auditoría VDA',   'Shield',       '/quality/vda',          40, 2),
 (@id_sub_advanced, 'nav.kpi',            'KPIs',            'BarChart3',    '/kpi',                  50, 2),
 (@id_sub_advanced, 'nav.epiManagement',  'Gestión EPI',     'ShieldAlert',  '/safety/epis',          60, 2);

-- Calidad > Documentación
INSERT INTO nexus.sidebar_items (parent_id, label_i18n_key, default_label_es, icon, route, order_index, min_security_level) VALUES
 (@id_sub_doc, 'nav.cascadeDashboard','Cascada documental', 'Workflow', '/quality/cascade-dashboard',10, 2),
 (@id_sub_doc, 'nav.documentChain',   'Cadena documental',  'GitBranch','/quality/document-chain',   20, 2),
 (@id_sub_doc, 'nav.cascadeTimeline', 'Timeline cascada',   'Clock',    '/quality/cascade-timeline', 30, 2),
 (@id_sub_doc, 'nav.documentTypes',   'Tipos de documento', 'Cog',      '/quality/document-types',   40, 4);

-- Logística (items directos sin subgrupo)
INSERT INTO nexus.sidebar_items (parent_id, label_i18n_key, default_label_es, icon, route, order_index, min_security_level) VALUES
 (@id_logistics, 'nav.logisticsDashboard','Dashboard logística','BarChart3','/logistics-dashboard',      10, 3),
 (@id_logistics, 'nav.shipments',         'Envíos',             'Truck',    '/logistics/shipments',      20, 2),
 (@id_logistics, 'nav.deliveryNotes',     'Albaranes',          'FileText', '/logistics/delivery-notes', 30, 2),
 (@id_logistics, 'nav.finishedGoods',     'Producto terminado', 'Warehouse','/logistics/finished-goods', 40, 2),
 (@id_logistics, 'nav.shippingExpeditions','Expediciones V2',   'Truck',    '/logistics/shipping-v2',    50, 2);

-- Mantenimiento > Mantenimiento
INSERT INTO nexus.sidebar_items (parent_id, label_i18n_key, default_label_es, icon, route, order_index, min_security_level) VALUES
 (@id_sub_mto, 'nav.workOrders',           'Órdenes trabajo',   'ClipboardList','/work-orders',           10, 1),
 (@id_sub_mto, 'nav.him',                  'HIM',               'Wrench',       '/him',                   20, 1),
 (@id_sub_mto, 'nav.maintenanceKanban',    'Kanban Mto',        'Wrench',       '/maintenance-kanban',    30, 2),
 (@id_sub_mto, 'nav.gmao',                 'GMAO',              'Settings',     '/maintenance/gmao',      40, 2),
 (@id_sub_mto, 'nav.predictiveMaintenance','Mto predictivo',    'Activity',     '/predictive-maintenance',50, 2);

-- Mantenimiento > Almacén
INSERT INTO nexus.sidebar_items (parent_id, label_i18n_key, default_label_es, icon, route, order_index, min_security_level) VALUES
 (@id_sub_warehouse, 'nav.stock',               'Stock',              'Warehouse',  '/stock',                       10, 1),
 (@id_sub_warehouse, 'nav.warehouseInventory',  'Inventario almacén', 'Package',    '/warehouse-inventory',         20, 2),
 (@id_sub_warehouse, 'nav.spareParts',          'Recambios',          'Package',    '/spare-parts',                 30, 2),
 (@id_sub_warehouse, 'nav.reorderDrafts',       'Borradores pedido',  'ShoppingCart','/spare-parts/reorder',        40, 2),
 (@id_sub_warehouse, 'nav.certificates',        'Certificados',       'FileCheck',  '/spare-parts/certificates',    50, 2),
 (@id_sub_warehouse, 'nav.cannibalism',         'Canibalismo',        'Scissors',   '/spare-parts/cannibalism',     60, 2),
 (@id_sub_warehouse, 'nav.normalizedComponents','Normalizados',       'Package',    '/normalized-components',       70, 2);

-- Gestión > Compras
INSERT INTO nexus.sidebar_items (parent_id, label_i18n_key, default_label_es, icon, route, order_index, min_security_level) VALUES
 (@id_sub_purchasing, 'nav.suppliers',        'Proveedores',        'Building2',   '/suppliers',              10, 2),
 (@id_sub_purchasing, 'nav.procurement',      'Aprovisionamiento',  'ShoppingCart','/procurement',            20, 2),
 (@id_sub_purchasing, 'nav.subcontracting',   'Subcontratación',    'Truck',       '/procurement/subcontracting',30,2),
 (@id_sub_purchasing, 'nav.supplierContracts','Contratos proveedor','FileText',    '/procurement/contracts',  40, 2),
 (@id_sub_purchasing, 'nav.supplyChain',      'Cadena suministro',  'Truck',       '/supply-chain',           50, 2);

-- Gestión > RRHH
INSERT INTO nexus.sidebar_items (parent_id, label_i18n_key, default_label_es, icon, route, order_index, min_security_level) VALUES
 (@id_sub_rrhh, 'nav.rrhh',               'RRHH',                'UserCog',    '/rrhh',                 10, 4),
 (@id_sub_rrhh, 'nav.wellbeing',          'Bienestar',           'Heart',      '/rrhh/wellbeing',       20, 1),
 (@id_sub_rrhh, 'nav.staffManagement',    'Gestión personal',    'Users',      '/staff-management',     30, 3),
 (@id_sub_rrhh, 'nav.convenioColectivo',  'Convenio colectivo',  'FileText',   '/convenio',             40, 3),
 (@id_sub_rrhh, 'nav.users',              'Usuarios',            'Users',      '/users',                50, 4),
 (@id_sub_rrhh, 'nav.departmentRelations','Relaciones dpto',     'ArrowUpDown','/department-relations', 60, 3);

-- Gestión > Finanzas
INSERT INTO nexus.sidebar_items (parent_id, label_i18n_key, default_label_es, icon, route, order_index, min_security_level) VALUES
 (@id_sub_finance, 'nav.gct',                'GCT',               'DollarSign', '/gct',                         10, 3),
 (@id_sub_finance, 'nav.costing',            'Escandallos',       'Calculator', '/costing',                     20, 3),
 (@id_sub_finance, 'nav.invoices',           'Facturas',          'Receipt',    '/financial/invoices',          30, 3),
 (@id_sub_finance, 'nav.accountsReceivable', 'Cuentas a cobrar',  'Banknote',   '/financial/accounts-receivable',40,3),
 (@id_sub_finance, 'nav.paymentTracking',    'Seguimiento pagos', 'Banknote',   '/payments',                    50, 3),
 (@id_sub_finance, 'nav.financialController','Controller',        'Shield',     '/financial/controller',        60, 3),
 (@id_sub_finance, 'nav.financeDashboard',   'Dashboard finanzas','Briefcase',  '/finance-dashboard',           70, 4),
 (@id_sub_finance, 'nav.interCompany',       'Inter-empresa',     'Building2',  '/inter-company',               80, 3),
 (@id_sub_finance, 'nav.sageErp',            'Sage ERP',          'ArrowUpDown','/sage',                        90, 3);

-- Gestión > Informes
INSERT INTO nexus.sidebar_items (parent_id, label_i18n_key, default_label_es, icon, route, order_index, min_security_level) VALUES
 (@id_sub_reports, 'nav.reports',             'Informes',            'FileText', '/reports',              10, 2),
 (@id_sub_reports, 'nav.reportsDashboard',    'Dashboard informes',  'BarChart3','/reports/dashboard',    20, 2),
 (@id_sub_reports, 'nav.managementDashboard', 'Dashboard dirección', 'Monitor',  '/management-dashboard', 30, 4),
 (@id_sub_reports, 'nav.executiveDashboard',  'Dashboard ejecutivo', 'BarChart3','/executive-dashboard',  40, 4);

-- Gestión > Normas
INSERT INTO nexus.sidebar_items (parent_id, label_i18n_key, default_label_es, icon, route, order_index, min_security_level) VALUES
 (@id_sub_standards, 'nav.compliance',    'Compliance',      'ShieldCheck',   '/compliance',    10, 3),
 (@id_sub_standards, 'nav.auditPortal',   'Portal auditoría','ClipboardList', '/audit-portal',  20, 2),
 (@id_sub_standards, 'nav.sustainability','Sostenibilidad',  'Leaf',          '/sustainability',30, 2),
 (@id_sub_standards, 'nav.esg',           'ESG',             'Leaf',          '/esg',           40, 2);

-- Sistema > IA
INSERT INTO nexus.sidebar_items (parent_id, label_i18n_key, default_label_es, icon, route, order_index, min_security_level) VALUES
 (@id_sub_ai, 'nav.aiAnalyzer',    'Analizador IA',   'Brain',      '/ai/analyzer',     10, 2),
 (@id_sub_ai, 'nav.aiNaturalQuery','Consulta natural','MessageSquare','/ai/natural-query',20, 2),
 (@id_sub_ai, 'nav.aiItChat',      'Chat IA IT',      'Terminal',   '/ai/it-chat',      30, 3),
 (@id_sub_ai, 'nav.aiDbAdmin',     'IA Admin BD',     'Brain',      '/ai/db-admin',     40, 3),
 (@id_sub_ai, 'nav.aiPermissions', 'Permisos IA',     'Brain',      '/ai/permissions',  50, 4);

-- Sistema > Colaboración
INSERT INTO nexus.sidebar_items (parent_id, label_i18n_key, default_label_es, icon, route, order_index, min_security_level) VALUES
 (@id_sub_collab, 'nav.knowledge','Conocimiento',   'BookOpen',     '/knowledge', 10, 2),
 (@id_sub_collab, 'nav.meetings', 'Reuniones',      'Clock',        '/meetings',  20, 2),
 (@id_sub_collab, 'nav.actions',  'Acciones',       'ClipboardList','/actions',   30, 2),
 (@id_sub_collab, 'nav.itTickets','Tickets IT',     'Monitor',      '/it/tickets',40, 2);

-- Sistema > Administración
INSERT INTO nexus.sidebar_items (parent_id, label_i18n_key, default_label_es, icon, route, order_index, min_security_level) VALUES
 (@id_sub_admin, 'nav.masterData',        'Datos maestros',    'Database',     '/master-data',          10, 4),
 (@id_sub_admin, 'nav.dome',               'Cúpula',            'Shield',       '/dome',                 20, 5),
 (@id_sub_admin, 'nav.security',           'Seguridad',         'ShieldAlert',  '/security',             30, 5),
 (@id_sub_admin, 'nav.digitalThread',      'Digital Thread',    'Activity',     '/digital-thread',       40, 3),
 (@id_sub_admin, 'nav.simulations',        'Simulaciones',      'FlaskConical', '/simulations',          50, 3),
 (@id_sub_admin, 'nav.capacitySimulation', 'Planif. capacidad', 'TrendingUp',   '/simulation/capacity',  60, 3),
 (@id_sub_admin, 'nav.activityMonitor',    'Monitor actividad', 'Activity',     '/activity-monitor',     70, 3),
 (@id_sub_admin, 'nav.diagnostics',        'Diagnósticos',      'Stethoscope',  '/diagnostics',          80, 3),
 (@id_sub_admin, 'nav.dataQuality',        'Calidad datos',     'Database',     '/data-quality',         90, 3),
 (@id_sub_admin, 'nav.automation',         'Automatización',    'Cog',          '/automation',          100, 3),
 (@id_sub_admin, 'nav.calculationEngines', 'Motores cálculo',   'Cpu',          '/calculation-engines', 110, 3),
 (@id_sub_admin, 'nav.concilioV27',        'Concilio V27',      'ShieldCheck',  '/concilio-v27',        120, 3),
 (@id_sub_admin, 'nav.isa95',              'ISA-95',            'Network',      '/system/isa95',        130, 3),
 (@id_sub_admin, 'nav.backups',            'Backups',           'HardDrive',    '/backups',             140, 5),
 (@id_sub_admin, 'nav.bdMaintenance',      'Mantenimiento BD',  'Database',     '/bd-maintenance',      150, 5);

COMMIT TRANSACTION;
GO

PRINT '═══════════════════════════════════════════════════════';
PRINT 'Migración 170 — Seed Sidebar completado';
PRINT '═══════════════════════════════════════════════════════';

SELECT
    (SELECT COUNT(*) FROM nexus.sidebar_items WHERE parent_id IS NULL) AS secciones,
    (SELECT COUNT(*) FROM nexus.sidebar_items WHERE route IS NULL AND parent_id IS NOT NULL) AS subgrupos,
    (SELECT COUNT(*) FROM nexus.sidebar_items WHERE route IS NOT NULL) AS items,
    (SELECT COUNT(*) FROM nexus.sidebar_items) AS total;
GO
