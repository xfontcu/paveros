-- ============================================================
-- V646 - MS_Description para 37 tablas sin documentar
-- Resuelve INV-DOC-100 (37 violations)
-- Idempotente: usa IF NOT EXISTS check
-- 2026-05-31
-- ============================================================

-- Macro helper: solo agrega si no existe ya
-- EXEC sp_addextendedproperty @name=N'MS_Description', @value=N'...', @level0type=N'SCHEMA', @level0name=N'schema', @level1type=N'TABLE', @level1name=N'tabla'

-- ============================================================
-- SCHEMA: ai
-- ============================================================

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    JOIN sys.tables t ON ep.major_id = t.object_id
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE ep.name = 'MS_Description' AND ep.minor_id = 0
      AND s.name = 'ai' AND t.name = 'component_features'
)
EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Features de ML calculados por ventana temporal para componentes de troquel: RUL, vibracion, temperatura, presion. Alimenta modelos predictivos enjambre.',
    @level0type = N'SCHEMA', @level0name = N'ai',
    @level1type = N'TABLE',  @level1name = N'component_features';

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    JOIN sys.tables t ON ep.major_id = t.object_id
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE ep.name = 'MS_Description' AND ep.minor_id = 0
      AND s.name = 'ai' AND t.name = 'federated_aggregated_models'
)
EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Modelos IA federados agregados desde N cajas enjambre (FedAvg). Almacena pesos, cosign, metadatos de broadcast y aplicacion por caja.',
    @level0type = N'SCHEMA', @level0name = N'ai',
    @level1type = N'TABLE',  @level1name = N'federated_aggregated_models';

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    JOIN sys.tables t ON ep.major_id = t.object_id
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE ep.name = 'MS_Description' AND ep.minor_id = 0
      AND s.name = 'ai' AND t.name = 'federated_uploads'
)
EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Uploads de modelos locales desde cajas al Hub para aprendizaje federado. Incluye cosign, sample_count, accuracy local y estado de agregacion.',
    @level0type = N'SCHEMA', @level0name = N'ai',
    @level1type = N'TABLE',  @level1name = N'federated_uploads';

-- ============================================================
-- SCHEMA: compliance
-- ============================================================

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    JOIN sys.tables t ON ep.major_id = t.object_id
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE ep.name = 'MS_Description' AND ep.minor_id = 0
      AND s.name = 'compliance' AND t.name = 'dr_drills'
)
EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Simulacros de Disaster Recovery (BCP ISO 22301). Registra RTO/RPO real vs objetivo, veredicto, lecciones aprendidas y evidencia con hash SHA-256.',
    @level0type = N'SCHEMA', @level0name = N'compliance',
    @level1type = N'TABLE',  @level1name = N'dr_drills';

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    JOIN sys.tables t ON ep.major_id = t.object_id
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE ep.name = 'MS_Description' AND ep.minor_id = 0
      AND s.name = 'compliance' AND t.name = 'iocs'
)
EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Indicadores de Compromiso (IoC) de ciberseguridad: IPs, hashes, dominios. Se propagan automaticamente a todas las cajas del enjambre con cuarentena activa.',
    @level0type = N'SCHEMA', @level0name = N'compliance',
    @level1type = N'TABLE',  @level1name = N'iocs';

-- ============================================================
-- SCHEMA: engineering
-- ============================================================

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    JOIN sys.tables t ON ep.major_id = t.object_id
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE ep.name = 'MS_Description' AND ep.minor_id = 0
      AND s.name = 'engineering' AND t.name = 'component_failures'
)
EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Registro de fallos fisicos de componentes de troquel: modo fallo, causa raiz, golpes en el momento del fallo. Fuente de verdad para RUL y FMEA.',
    @level0type = N'SCHEMA', @level0name = N'engineering',
    @level1type = N'TABLE',  @level1name = N'component_failures';

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    JOIN sys.tables t ON ep.major_id = t.object_id
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE ep.name = 'MS_Description' AND ep.minor_id = 0
      AND s.name = 'engineering' AND t.name = 'component_lifecycle_log'
)
EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Log del ciclo de vida de instancias de componentes de troquel: montaje, desmontaje, inspeccion, mantenimiento. Trazabilidad completa IATF 16949.',
    @level0type = N'SCHEMA', @level0name = N'engineering',
    @level1type = N'TABLE',  @level1name = N'component_lifecycle_log';

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    JOIN sys.tables t ON ep.major_id = t.object_id
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE ep.name = 'MS_Description' AND ep.minor_id = 0
      AND s.name = 'engineering' AND t.name = 'component_supplier_alternatives'
)
EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Alternativas de proveedor para componentes de troquel con precios, plazos reales/urgentes y condiciones Incoterm. Permite comparacion y seleccion optima.',
    @level0type = N'SCHEMA', @level0name = N'engineering',
    @level1type = N'TABLE',  @level1name = N'component_supplier_alternatives';

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    JOIN sys.tables t ON ep.major_id = t.object_id
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE ep.name = 'MS_Description' AND ep.minor_id = 0
      AND s.name = 'engineering' AND t.name = 'dfmea_rows'
)
EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Filas de Design FMEA segun AIAG-VDA 2019: funcion, modo fallo, efectos, SEV/OCC/DET, RPN, prioridad AP y acciones recomendadas por componente.',
    @level0type = N'SCHEMA', @level0name = N'engineering',
    @level1type = N'TABLE',  @level1name = N'dfmea_rows';

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    JOIN sys.tables t ON ep.major_id = t.object_id
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE ep.name = 'MS_Description' AND ep.minor_id = 0
      AND s.name = 'engineering' AND t.name = 'die_component_attachments'
)
EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Adjuntos (planos, certificados, fotos) de componentes de troquel. Control de versiones con SHA-256 e indicador is_current. Soporte IATF drawings firmados.',
    @level0type = N'SCHEMA', @level0name = N'engineering',
    @level1type = N'TABLE',  @level1name = N'die_component_attachments';

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    JOIN sys.tables t ON ep.major_id = t.object_id
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE ep.name = 'MS_Description' AND ep.minor_id = 0
      AND s.name = 'engineering' AND t.name = 'die_component_csr_links'
)
EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Vinculo entre requisitos CSR de cliente (VW/BMW/Stellantis/Ford/Toyota) y componentes de troquel. Registra estado cumplimiento, verificador y evidencia.',
    @level0type = N'SCHEMA', @level0name = N'engineering',
    @level1type = N'TABLE',  @level1name = N'die_component_csr_links';

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    JOIN sys.tables t ON ep.major_id = t.object_id
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE ep.name = 'MS_Description' AND ep.minor_id = 0
      AND s.name = 'engineering' AND t.name = 'die_component_group_memberships'
)
EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Pertenencia de componentes de troquel a grupos de intercambiabilidad. Registra puntuacion de compatibilidad y verificacion dimensional/metalurgica.',
    @level0type = N'SCHEMA', @level0name = N'engineering',
    @level1type = N'TABLE',  @level1name = N'die_component_group_memberships';

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    JOIN sys.tables t ON ep.major_id = t.object_id
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE ep.name = 'MS_Description' AND ep.minor_id = 0
      AND s.name = 'engineering' AND t.name = 'interchangeability_groups'
)
EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Grupos de intercambiabilidad de componentes de troquel. Define categoria, puntuacion minima y requisitos de ensayo dimensional, metalurgico o aprobacion cliente.',
    @level0type = N'SCHEMA', @level0name = N'engineering',
    @level1type = N'TABLE',  @level1name = N'interchangeability_groups';

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    JOIN sys.tables t ON ep.major_id = t.object_id
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE ep.name = 'MS_Description' AND ep.minor_id = 0
      AND s.name = 'engineering' AND t.name = 'material_coating_compatibility'
)
EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Matriz de compatibilidad material-recubrimiento validada empiricamente (Paver Know-How). Recomienda acero y coating optimos segun material estampado y operacion.',
    @level0type = N'SCHEMA', @level0name = N'engineering',
    @level1type = N'TABLE',  @level1name = N'material_coating_compatibility';

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    JOIN sys.tables t ON ep.major_id = t.object_id
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE ep.name = 'MS_Description' AND ep.minor_id = 0
      AND s.name = 'engineering' AND t.name = 'pfmea_rows'
)
EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Filas de Process FMEA segun AIAG-VDA 2019: paso proceso, funcion, modo fallo, controles actuales, SEV/OCC/DET, RPN y vinculo con plan de control.',
    @level0type = N'SCHEMA', @level0name = N'engineering',
    @level1type = N'TABLE',  @level1name = N'pfmea_rows';

-- ============================================================
-- SCHEMA: iot
-- ============================================================

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    JOIN sys.tables t ON ep.major_id = t.object_id
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE ep.name = 'MS_Description' AND ep.minor_id = 0
      AND s.name = 'iot' AND t.name = 'component_sensor_assignments'
)
EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Asignacion de sensores IoT a instancias de componentes de troquel. Registra perfil sensor, numero serie, posicion de montaje y ultima lectura recibida.',
    @level0type = N'SCHEMA', @level0name = N'iot',
    @level1type = N'TABLE',  @level1name = N'component_sensor_assignments';

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    JOIN sys.tables t ON ep.major_id = t.object_id
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE ep.name = 'MS_Description' AND ep.minor_id = 0
      AND s.name = 'iot' AND t.name = 'sensor_profiles'
)
EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Perfiles de sensores IoT: tipo, fabricante, modelo, rango de medicion, frecuencia de muestreo y umbrales de alarma/critico. Catalogo maestro de sensores.',
    @level0type = N'SCHEMA', @level0name = N'iot',
    @level1type = N'TABLE',  @level1name = N'sensor_profiles';

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    JOIN sys.tables t ON ep.major_id = t.object_id
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE ep.name = 'MS_Description' AND ep.minor_id = 0
      AND s.name = 'iot' AND t.name = 'telemetry_raw'
)
EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Telemetria IoT raw OPC-UA: lecturas brutas de sensores asignados a componentes. Alta frecuencia. Fuente de verdad para feature engineering y deteccion anomalias.',
    @level0type = N'SCHEMA', @level0name = N'iot',
    @level1type = N'TABLE',  @level1name = N'telemetry_raw';

-- ============================================================
-- SCHEMA: master
-- ============================================================

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    JOIN sys.tables t ON ep.major_id = t.object_id
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE ep.name = 'MS_Description' AND ep.minor_id = 0
      AND s.name = 'master' AND t.name = 'csr_requirements'
)
EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Requisitos Especificos de Cliente (CSR) IATF Annex B: VW, BMW, Stellantis, Ford, Toyota. Con fecha de vigencia, tipo, severidad y evidencia de cumplimiento.',
    @level0type = N'SCHEMA', @level0name = N'master',
    @level1type = N'TABLE',  @level1name = N'csr_requirements';

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    JOIN sys.tables t ON ep.major_id = t.object_id
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE ep.name = 'MS_Description' AND ep.minor_id = 0
      AND s.name = 'master' AND t.name = 'epd_library'
)
EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Biblioteca de Declaraciones Ambientales de Producto (EPD): PCF en kg CO2e/kg por material y proveedor. Soporte ISO 14067 y huella de carbono supply chain.',
    @level0type = N'SCHEMA', @level0name = N'master',
    @level1type = N'TABLE',  @level1name = N'epd_library';

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    JOIN sys.tables t ON ep.major_id = t.object_id
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE ep.name = 'MS_Description' AND ep.minor_id = 0
      AND s.name = 'master' AND t.name = 'failure_modes'
)
EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Catalogo maestro de modos de fallo segun ISO 14224 (ES/EN). Referenciado por DFMEA, PFMEA y registros de fallo real de componentes de troquel.',
    @level0type = N'SCHEMA', @level0name = N'master',
    @level1type = N'TABLE',  @level1name = N'failure_modes';

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    JOIN sys.tables t ON ep.major_id = t.object_id
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE ep.name = 'MS_Description' AND ep.minor_id = 0
      AND s.name = 'master' AND t.name = 'mdct_component_types'
)
EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Tipos de componente del Manual MDCT v6.3: codigo, nombre ES/EN, seccion manual, rango posicion MDCT, material/dureza default y cantidad tipica minima.',
    @level0type = N'SCHEMA', @level0name = N'master',
    @level1type = N'TABLE',  @level1name = N'mdct_component_types';

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    JOIN sys.tables t ON ep.major_id = t.object_id
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE ep.name = 'MS_Description' AND ep.minor_id = 0
      AND s.name = 'master' AND t.name = 'paver_internal_code_counter'
)
EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Contador de secuencias de codigos internos Paver por prefijo (QR, REF, etc.). Garantiza unicidad sin gaps en generacion de codigos de identificacion.',
    @level0type = N'SCHEMA', @level0name = N'master',
    @level1type = N'TABLE',  @level1name = N'paver_internal_code_counter';

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    JOIN sys.tables t ON ep.major_id = t.object_id
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE ep.name = 'MS_Description' AND ep.minor_id = 0
      AND s.name = 'master' AND t.name = 'reach_svhc_substances'
)
EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Lista REACH SVHC (Sustancias Altamente Preocupantes): numero CAS/EC, nombre, fecha inclusion SVHC, autorizacion/restriccion. Cumplimiento Reglamento (CE) 1907/2006.',
    @level0type = N'SCHEMA', @level0name = N'master',
    @level1type = N'TABLE',  @level1name = N'reach_svhc_substances';

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    JOIN sys.tables t ON ep.major_id = t.object_id
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE ep.name = 'MS_Description' AND ep.minor_id = 0
      AND s.name = 'master' AND t.name = 'root_cause_taxonomy'
)
EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Taxonomia jerarquica de causas raiz para analisis de fallos. Estructura padre-hijo con codigo, nombre ES y descripcion. Referenciada por 8D y FMEA.',
    @level0type = N'SCHEMA', @level0name = N'master',
    @level1type = N'TABLE',  @level1name = N'root_cause_taxonomy';

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    JOIN sys.tables t ON ep.major_id = t.object_id
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE ep.name = 'MS_Description' AND ep.minor_id = 0
      AND s.name = 'master' AND t.name = 'smelter_list_3tg'
)
EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Lista de fundidores certificados 3TG (tantal, estano, tungsteno, oro) Dodd-Frank/RMI. Conformidad supply chain minerales conflicto. Cumplimiento CMRT/EMRT.',
    @level0type = N'SCHEMA', @level0name = N'master',
    @level1type = N'TABLE',  @level1name = N'smelter_list_3tg';

-- ============================================================
-- SCHEMA: mesh
-- ============================================================

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    JOIN sys.tables t ON ep.major_id = t.object_id
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE ep.name = 'MS_Description' AND ep.minor_id = 0
      AND s.name = 'mesh' AND t.name = 'peer_topology'
)
EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Topologia de peers del enjambre Hub-Cajas: configuracion VPN, puertos inbound, tier, latencia p95 y estado de alcanzabilidad de cada nodo de la malla.',
    @level0type = N'SCHEMA', @level0name = N'mesh',
    @level1type = N'TABLE',  @level1name = N'peer_topology';

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    JOIN sys.tables t ON ep.major_id = t.object_id
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE ep.name = 'MS_Description' AND ep.minor_id = 0
      AND s.name = 'mesh' AND t.name = 'telemetry_inverse_buffer'
)
EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Buffer de telemetria inversa de cajas hacia Hub (canal datos mesh). Almacena payloads JSON con reintentos y registro de errores de push. SLA <60s.',
    @level0type = N'SCHEMA', @level0name = N'mesh',
    @level1type = N'TABLE',  @level1name = N'telemetry_inverse_buffer';

-- ============================================================
-- SCHEMA: procurement
-- ============================================================

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    JOIN sys.tables t ON ep.major_id = t.object_id
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE ep.name = 'MS_Description' AND ep.minor_id = 0
      AND s.name = 'procurement' AND t.name = 'purchase_orders_History'
)
EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Tabla de historia temporal (system-versioned) de purchase_orders. Almacena todas las versiones historicas para auditoria y trazabilidad de cambios en pedidos de compra.',
    @level0type = N'SCHEMA', @level0name = N'procurement',
    @level1type = N'TABLE',  @level1name = N'purchase_orders_History';

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    JOIN sys.tables t ON ep.major_id = t.object_id
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE ep.name = 'MS_Description' AND ep.minor_id = 0
      AND s.name = 'procurement' AND t.name = 'subcontract_orders_History'
)
EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Tabla de historia temporal (system-versioned) de subcontract_orders. Almacena versiones historicas para auditoria completa de ordenes de subcontratacion.',
    @level0type = N'SCHEMA', @level0name = N'procurement',
    @level1type = N'TABLE',  @level1name = N'subcontract_orders_History';

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    JOIN sys.tables t ON ep.major_id = t.object_id
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE ep.name = 'MS_Description' AND ep.minor_id = 0
      AND s.name = 'procurement' AND t.name = 'supplier_comparison_drafts'
)
EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Borrador de comparativa de proveedores: solicitud de presupuesto con material, cantidad, precio objetivo y plazo requerido. Incluye ganador y racional de decision.',
    @level0type = N'SCHEMA', @level0name = N'procurement',
    @level1type = N'TABLE',  @level1name = N'supplier_comparison_drafts';

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    JOIN sys.tables t ON ep.major_id = t.object_id
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE ep.name = 'MS_Description' AND ep.minor_id = 0
      AND s.name = 'procurement' AND t.name = 'supplier_comparison_quotes'
)
EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Presupuestos de proveedores por comparativa: precio unitario/total, plazo entrega, condiciones de pago, garantia y puntuacion ponderada para ranking automatico.',
    @level0type = N'SCHEMA', @level0name = N'procurement',
    @level1type = N'TABLE',  @level1name = N'supplier_comparison_quotes';

-- ============================================================
-- SCHEMA: quality
-- ============================================================

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    JOIN sys.tables t ON ep.major_id = t.object_id
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE ep.name = 'MS_Description' AND ep.minor_id = 0
      AND s.name = 'quality' AND t.name = 'calibration_records'
)
EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Registros de calibracion de instrumentos de medida: certificado, laboratorio ISO 17025/ENAC, incertidumbre, cadena de trazabilidad y MSA Gage R&R. Metrologia IATF.',
    @level0type = N'SCHEMA', @level0name = N'quality',
    @level1type = N'TABLE',  @level1name = N'calibration_records';

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    JOIN sys.tables t ON ep.major_id = t.object_id
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE ep.name = 'MS_Description' AND ep.minor_id = 0
      AND s.name = 'quality' AND t.name = 'component_measurements'
)
EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Mediciones dimensionales y funcionales de componentes de troquel: valor nominal/medido, incertidumbre k=2, tolerancia y certificado vinculado. Metrologia IATF.',
    @level0type = N'SCHEMA', @level0name = N'quality',
    @level1type = N'TABLE',  @level1name = N'component_measurements';

-- ============================================================
-- SCHEMA: security
-- ============================================================

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    JOIN sys.tables t ON ep.major_id = t.object_id
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE ep.name = 'MS_Description' AND ep.minor_id = 0
      AND s.name = 'security' AND t.name = 'cryptographic_keys'
)
EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Registro de claves criptograficas del sistema: tipo, proposito, custodio, huella cosign, algoritmo, rotacion y caducidad. Governanza criptografica enjambre.',
    @level0type = N'SCHEMA', @level0name = N'security',
    @level1type = N'TABLE',  @level1name = N'cryptographic_keys';

-- ============================================================
-- SCHEMA: sustainability
-- ============================================================

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    JOIN sys.tables t ON ep.major_id = t.object_id
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE ep.name = 'MS_Description' AND ep.minor_id = 0
      AND s.name = 'sustainability' AND t.name = 'ti_infrastructure_devices'
)
EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Dispositivos de infraestructura TI inventariados para calculo de huella de carbono: potencia nominal, PUE, nexus box asignado y flag 24x7. ISO 14067.',
    @level0type = N'SCHEMA', @level0name = N'sustainability',
    @level1type = N'TABLE',  @level1name = N'ti_infrastructure_devices';

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    JOIN sys.tables t ON ep.major_id = t.object_id
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE ep.name = 'MS_Description' AND ep.minor_id = 0
      AND s.name = 'sustainability' AND t.name = 'ti_infrastructure_power'
)
EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Lecturas de consumo energetico horario de dispositivos TI en kWh. Incluye inferencias IA y cache hit rate para calculo de footprint carbon IA. ISO 14067.',
    @level0type = N'SCHEMA', @level0name = N'sustainability',
    @level1type = N'TABLE',  @level1name = N'ti_infrastructure_power';

-- ============================================================
-- OPTIMIZACION INV-DOC-100: query original LEFT JOIN tardaba
-- ~29s (timeout check_invariants). NOT EXISTS = 34ms (850x faster).
-- ============================================================
UPDATE dbo.business_invariants
SET verification_query =
    'SELECT COUNT(*) AS violations FROM sys.tables t WHERE t.is_ms_shipped = 0 AND NOT EXISTS (SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id = t.object_id AND ep.minor_id = 0 AND ep.name = ''MS_Description'')'
WHERE code = 'INV-DOC-100'
  AND verification_query NOT LIKE '%NOT EXISTS%';

-- ============================================================
-- VERIFICACION FINAL: contar tablas sin MS_Description
-- ============================================================
PRINT 'V646 aplicado. Violations restantes:';
SELECT COUNT(*) AS violations_restantes
FROM sys.tables t
WHERE t.is_ms_shipped = 0
  AND NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    WHERE ep.major_id = t.object_id
      AND ep.minor_id = 0
      AND ep.name = 'MS_Description'
  );
