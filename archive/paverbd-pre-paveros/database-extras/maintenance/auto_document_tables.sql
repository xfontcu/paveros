-- Auto-documentación de TABLAS via MS_Description.
SET NOCOUNT ON;
USE PaverBD;
GO

IF OBJECT_ID('dbo.sp_document_table') IS NOT NULL DROP PROCEDURE dbo.sp_document_table;
GO
CREATE PROCEDURE dbo.sp_document_table
    @schema NVARCHAR(128),
    @table NVARCHAR(128),
    @description NVARCHAR(2000)
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (
        SELECT 1 FROM sys.extended_properties ep
        WHERE ep.major_id = OBJECT_ID(@schema + '.' + @table)
          AND ep.minor_id = 0
          AND ep.name = 'MS_Description'
    )
        EXEC sp_addextendedproperty
            @name = N'MS_Description', @value = @description,
            @level0type = N'SCHEMA', @level0name = @schema,
            @level1type = N'TABLE',  @level1name = @table;
    ELSE
        EXEC sp_updateextendedproperty
            @name = N'MS_Description', @value = @description,
            @level0type = N'SCHEMA', @level0name = @schema,
            @level1type = N'TABLE',  @level1name = @table;
END
GO

DECLARE @docs_added INT = 0;
DECLARE @sch SYSNAME, @tbl SYSNAME, @tbl_lower NVARCHAR(128);

DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
    SELECT s.name, t.name, LOWER(t.name)
    FROM sys.tables t JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE t.is_ms_shipped = 0
      AND NOT EXISTS (SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=t.object_id AND ep.minor_id=0 AND ep.name='MS_Description');

OPEN cur;
FETCH NEXT FROM cur INTO @sch, @tbl, @tbl_lower;
WHILE @@FETCH_STATUS = 0
BEGIN
    DECLARE @desc NVARCHAR(2000) = NULL;

    IF @tbl_lower LIKE '%_history' SET @desc = N'SQL Server System-Versioned History table. Append-only.';
    ELSE IF @tbl_lower LIKE '%_backup' OR @tbl_lower LIKE '%_bak' SET @desc = N'Backup snapshot pre-migración. Datos históricos.';
    ELSE IF @tbl_lower LIKE '%_log' OR @tbl_lower LIKE '%_audit' SET @desc = N'Log append-only. Triggers bloquean UPDATE/DELETE.';
    ELSE IF @tbl_lower LIKE '%companies%' SET @desc = N'Empresas del grupo. RLS multi-tenant.';
    ELSE IF @tbl_lower LIKE 'staff%' OR @tbl_lower LIKE 'empleados%' SET @desc = N'Empleados internos. PII encriptado AES-256.';
    ELSE IF @tbl_lower LIKE 'departments%' SET @desc = N'Departamentos por empresa.';
    ELSE IF @tbl_lower LIKE 'permissions%' SET @desc = N'Catálogo permisos granulares RBAC.';
    ELSE IF @tbl_lower LIKE 'roles%' SET @desc = N'Catálogo roles. security_level 1-5.';
    ELSE IF @tbl_lower LIKE 'machines%' SET @desc = N'Parque maquinaria industrial.';
    ELSE IF @tbl_lower LIKE 'materials%' SET @desc = N'Catálogo materiales.';
    ELSE IF @tbl_lower LIKE 'suppliers%' SET @desc = N'Proveedores homologados.';
    ELSE IF @tbl_lower LIKE 'customers%' SET @desc = N'Clientes finales.';
    ELSE IF @tbl_lower LIKE 'dies%' SET @desc = N'Troqueles de estampación. die_number inmutable.';
    ELSE IF @tbl_lower LIKE 'die_%' SET @desc = N'Sub-entidad del troquel.';
    ELSE IF @tbl_lower LIKE 'work_order%' OR @tbl_lower LIKE 'wo_%' SET @desc = N'Órdenes de trabajo mantenimiento.';
    ELSE IF @tbl_lower LIKE 'manufacturing_order%' OR @tbl_lower LIKE 'mo_%' SET @desc = N'Órdenes fabricación (OF-YYYY-NNNNN).';
    ELSE IF @tbl_lower LIKE 'of_%' SET @desc = N'Datos relacionados con Órdenes de Fabricación.';
    ELSE IF @tbl_lower LIKE 'invoice%' SET @desc = N'Facturación.';
    ELSE IF @tbl_lower LIKE 'payment%' SET @desc = N'Pagos. SEPA references trazables.';
    ELSE IF @tbl_lower LIKE 'quality_%' SET @desc = N'Control calidad IATF 16949 / VDA 6.3.';
    ELSE IF @tbl_lower LIKE 'oee_%' SET @desc = N'OEE snapshots (Availability × Performance × Quality).';
    ELSE IF @tbl_lower LIKE 'iluo%' SET @desc = N'Matriz ILUO empleado × competencia.';
    ELSE IF @tbl_lower LIKE 'pgo_%' SET @desc = N'PGO sociometría peer-to-peer.';
    ELSE IF @tbl_lower LIKE 'epi_%' SET @desc = N'EPIs catálogo y asignaciones.';
    ELSE IF @tbl_lower LIKE 'gct_%' SET @desc = N'GCT cálculo CHR. PII salarios L5 only.';
    ELSE IF @tbl_lower LIKE 'iot_%' SET @desc = N'Datos IoT append-only particionados.';
    ELSE IF @tbl_lower LIKE 'heartbeat%' SET @desc = N'Heartbeats sesiones/IoT. Detecta zombies.';
    ELSE IF @tbl_lower LIKE 'operator_machine%' SET @desc = N'Sesiones operario↔máquina. Triple Check V245/V251.';
    ELSE IF @tbl_lower LIKE 'control_plan%' SET @desc = N'Planes control IATF.';
    ELSE IF @tbl_lower LIKE 'spare_%' SET @desc = N'Recambios físicos V6.4 + Live Cost.';
    ELSE IF @tbl_lower LIKE 'cnc_%' SET @desc = N'Programas CNC/VISI versionados con hash.';
    ELSE IF @tbl_lower LIKE 'maintenance_%' SET @desc = N'Mantenimiento activos (preventivo/correctivo/predictivo).';
    ELSE IF @tbl_lower LIKE 'calibration%' SET @desc = N'Calibraciones instrumentos ISO 17025.';
    ELSE IF @tbl_lower LIKE 'incident%' SET @desc = N'Incidencias con ACR modelo 6M.';
    ELSE IF @tbl_lower LIKE 'document%' SET @desc = N'Gestión documental con versioning DocuWare.';
    ELSE IF @tbl_lower LIKE 'meeting%' SET @desc = N'Reuniones formales con acta + acuerdos.';
    ELSE IF @tbl_lower LIKE 'gdpr_%' SET @desc = N'GDPR consentimientos + derechos interesados.';
    ELSE IF @tbl_lower LIKE 'audit_%' SET @desc = N'Audit ledger inmutable de operaciones críticas.';
    ELSE IF @tbl_lower LIKE 'mfa_%' OR @tbl_lower LIKE 'biometric_%' SET @desc = N'Autenticación MFA/biométrica WebAuthn FIDO2.';
    ELSE IF @tbl_lower LIKE 'webauthn_%' SET @desc = N'WebAuthn challenges/credentials. sign_count anti-clonación.';
    ELSE IF @tbl_lower LIKE 'workflow_%' SET @desc = N'Motor workflow DocuWare.';
    ELSE IF @tbl_lower LIKE 'session%' SET @desc = N'Sesiones (login/oms/iot). Anti-zombie con heartbeat.';
    ELSE IF @tbl_lower LIKE 'event_%' OR @tbl_lower LIKE '%_event%' SET @desc = N'Bus eventos append-only.';
    ELSE IF @tbl_lower LIKE 'inbox%' OR @tbl_lower LIKE 'notification%' SET @desc = N'Notificaciones por usuario/departamento.';
    ELSE IF @tbl_lower LIKE 'tutorial%' OR @tbl_lower LIKE 'knowledge_%' SET @desc = N'Knowledge management / tutoriales.';
    ELSE IF @tbl_lower LIKE 'carbon%' OR @tbl_lower LIKE 'emission%' SET @desc = N'Huella carbono / emisiones ESG.';
    ELSE IF @tbl_lower LIKE 'energy_%' OR @tbl_lower LIKE 'consumption_%' SET @desc = N'Consumos energéticos ISO 50001.';
    ELSE IF @tbl_lower LIKE 'isa95_%' OR @tbl_lower LIKE 'l0_%' OR @tbl_lower LIKE 'l1_%' OR @tbl_lower LIKE 'l2_%' OR @tbl_lower LIKE 'l3_%' OR @tbl_lower LIKE 'l4_%' SET @desc = N'ISA-95 estándar pirámide L0→L4.';
    ELSE IF @tbl_lower LIKE 'vda_%' SET @desc = N'VDA 6.3 auditoría procesos automoción.';
    ELSE IF @tbl_lower LIKE 'tisax_%' SET @desc = N'TISAX info security automotive.';
    ELSE IF @tbl_lower LIKE 'reach_%' OR @tbl_lower LIKE 'rohs_%' SET @desc = N'REACH/RoHS sustancias restringidas.';
    ELSE IF @tbl_lower LIKE 'shipment%' OR @tbl_lower LIKE 'delivery%' OR @tbl_lower LIKE 'picking%' SET @desc = N'Logística envíos.';
    ELSE IF @tbl_lower LIKE 'warehouse_%' OR @tbl_lower LIKE 'stock_%' OR @tbl_lower LIKE 'inventory%' SET @desc = N'Inventario warehouse management.';
    ELSE IF @tbl_lower LIKE 'ai_%' SET @desc = N'Datos IA: interacciones, learning loop, HITL.';
    ELSE IF @tbl_lower LIKE 'feature_%' SET @desc = N'Feature usage tracking (DAU/WAU/MAU).';
    ELSE IF @tbl_lower LIKE 'digital_thread%' OR @tbl_lower LIKE 'thread_%' SET @desc = N'Digital thread trazabilidad cruzada ISO 30186.';
    ELSE IF @tbl_lower LIKE 'simulation%' SET @desc = N'Motor simulación what-if sandbox.';
    ELSE IF @tbl_lower LIKE 'cupula_%' SET @desc = N'Cúpula Cuántica gobernanza fractal.';
    ELSE IF @sch = 'rrhh' SET @desc = N'Tabla schema RRHH (Capital Humano).';
    ELSE IF @sch = 'engineering' SET @desc = N'Tabla schema engineering (ingeniería troqueles).';
    ELSE IF @sch = 'production' SET @desc = N'Tabla schema production (operaciones planta).';
    ELSE IF @sch = 'maintenance' SET @desc = N'Tabla schema maintenance (OT, OF, inventario).';
    ELSE IF @sch = 'quality' SET @desc = N'Tabla schema quality (SPC, NC, 8D, AQL).';
    ELSE IF @sch = 'commercial' SET @desc = N'Tabla schema commercial (CRM, pedidos, facturación).';
    ELSE IF @sch = 'logistics' SET @desc = N'Tabla schema logistics (almacén, envíos).';
    ELSE IF @sch = 'compliance' SET @desc = N'Tabla schema compliance (GDPR, ISO, VDA).';
    ELSE IF @sch = 'dome_iam' SET @desc = N'Tabla schema dome_iam (IAM).';
    ELSE IF @sch = 'dome_sec' SET @desc = N'Tabla schema dome_sec (perímetro, threat intel).';
    ELSE IF @sch = 'dome_core' SET @desc = N'Tabla schema dome_core (Cúpula Cuántica).';
    ELSE IF @sch = 'dome_legal' SET @desc = N'Tabla schema dome_legal (audit trail constitucional).';
    ELSE IF @sch = 'master' SET @desc = N'Tabla schema master (maestros máquinas/materiales).';
    ELSE IF @sch = 'box00_adn' SET @desc = N'Tabla schema box00_adn (identidad corporativa).';
    ELSE IF @sch = 'nexus' SET @desc = N'Tabla schema nexus (bus eventos, integración).';
    ELSE IF @sch IN ('accounting','fiscal','banking','financial') SET @desc = N'Tabla schema financiero (PGC 2007 / AEAT).';
    ELSE IF @sch = 'sustainability' SET @desc = N'Tabla schema sustainability (ESG).';
    ELSE IF @sch IN ('knowledge','knowledge_mgmt') SET @desc = N'Tabla schema knowledge (ISO 30401).';
    ELSE IF @sch = 'rdi' SET @desc = N'Tabla schema rdi (I+D+i).';
    ELSE IF @sch = 'mdm' SET @desc = N'MDM fuente única verdad.';
    ELSE IF @sch = 'analytics' SET @desc = N'Tabla schema analytics (feature usage).';
    ELSE IF @sch = 'auth' SET @desc = N'Tabla schema auth (autenticación).';
    ELSE IF @sch = 'isa95' SET @desc = N'Tabla schema isa95 (estándar mapping L0-L4).';
    ELSE SET @desc = N'Tabla del schema ' + @sch + N'.';

    BEGIN TRY
        EXEC dbo.sp_document_table @schema=@sch, @table=@tbl, @description=@desc;
        SET @docs_added = @docs_added + 1;
    END TRY BEGIN CATCH END CATCH

    FETCH NEXT FROM cur INTO @sch, @tbl, @tbl_lower;
END
CLOSE cur; DEALLOCATE cur;

PRINT 'Tablas documentadas: ' + CAST(@docs_added AS VARCHAR);

SELECT
  (SELECT COUNT(*) FROM sys.tables t WHERE EXISTS(SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=t.object_id AND ep.minor_id=0 AND ep.name='MS_Description')) AS tablas_doc,
  (SELECT COUNT(*) FROM sys.tables WHERE is_ms_shipped=0) AS tablas_total;
GO
