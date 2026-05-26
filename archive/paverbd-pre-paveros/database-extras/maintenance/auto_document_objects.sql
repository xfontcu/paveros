-- Auto-doc para Vistas + SPs + Funciones + Triggers via MS_Description
-- Estructural por convención de naming.

SET NOCOUNT ON;
USE PaverBD;
GO

PRINT '=== Auto-doc Vistas/SPs/Fn/Triggers ===';
GO

IF OBJECT_ID('dbo.sp_document_object') IS NOT NULL DROP PROCEDURE dbo.sp_document_object;
GO
CREATE PROCEDURE dbo.sp_document_object
    @schema NVARCHAR(128),
    @object NVARCHAR(128),
    @description NVARCHAR(2000)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @oid INT = OBJECT_ID(@schema + '.' + @object);
    IF @oid IS NULL RETURN;

    -- Determinar level1type según tipo de objeto
    DECLARE @type CHAR(2) = (SELECT type FROM sys.objects WHERE object_id = @oid);
    DECLARE @l1type NVARCHAR(20);
    DECLARE @parent_table NVARCHAR(128) = NULL;

    IF @type IN ('V')
        SET @l1type = N'VIEW';
    ELSE IF @type IN ('P')
        SET @l1type = N'PROCEDURE';
    ELSE IF @type IN ('FN','IF','TF')
        SET @l1type = N'FUNCTION';
    ELSE IF @type = 'TR'
    BEGIN
        -- Triggers: anclar a su tabla parent con level2type=TRIGGER
        SET @parent_table = OBJECT_NAME((SELECT parent_id FROM sys.triggers WHERE object_id=@oid));
        SET @l1type = N'TABLE';
    END
    ELSE RETURN;

    IF @type = 'TR'
    BEGIN
        IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=@oid AND name='MS_Description')
            EXEC sp_addextendedproperty
                @name=N'MS_Description', @value=@description,
                @level0type=N'SCHEMA', @level0name=@schema,
                @level1type=N'TABLE',  @level1name=@parent_table,
                @level2type=N'TRIGGER',@level2name=@object;
        ELSE
            EXEC sp_updateextendedproperty
                @name=N'MS_Description', @value=@description,
                @level0type=N'SCHEMA', @level0name=@schema,
                @level1type=N'TABLE',  @level1name=@parent_table,
                @level2type=N'TRIGGER',@level2name=@object;
    END
    ELSE
    BEGIN
        IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=@oid AND minor_id=0 AND name='MS_Description')
            EXEC sp_addextendedproperty
                @name=N'MS_Description', @value=@description,
                @level0type=N'SCHEMA', @level0name=@schema,
                @level1type=@l1type,   @level1name=@object;
        ELSE
            EXEC sp_updateextendedproperty
                @name=N'MS_Description', @value=@description,
                @level0type=N'SCHEMA', @level0name=@schema,
                @level1type=@l1type,   @level1name=@object;
    END
END
GO

DECLARE @docs INT = 0;
DECLARE @sch SYSNAME, @obj SYSNAME, @obj_l NVARCHAR(128), @type CHAR(2);

DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
    SELECT s.name, o.name, LOWER(o.name), o.type
    FROM sys.objects o JOIN sys.schemas s ON s.schema_id = o.schema_id
    WHERE o.type IN ('V','P','FN','IF','TF','TR')
      AND o.is_ms_shipped = 0
      AND NOT EXISTS (
          SELECT 1 FROM sys.extended_properties ep
          WHERE ep.major_id = o.object_id AND ep.name='MS_Description'
            AND (
                (o.type='TR' AND ep.minor_id > 0)
             OR (o.type<>'TR' AND ep.minor_id = 0)
            )
      );

OPEN cur;
FETCH NEXT FROM cur INTO @sch, @obj, @obj_l, @type;

WHILE @@FETCH_STATUS = 0
BEGIN
    DECLARE @desc NVARCHAR(2000) = NULL;

    -- ── TRIGGERS ─────────────────────────────────────────────────────────────
    IF @type = 'TR'
    BEGIN
        IF @obj_l LIKE '%_audit' OR @obj_l LIKE 'tr_audit%' OR @obj_l LIKE 'trg_audit%'
            SET @desc = N'Trigger AUDIT — registra cada INSERT/UPDATE/DELETE en audit_ledger inmutable.';
        ELSE IF @obj_l LIKE 'trg_%_modified_at' OR @obj_l LIKE '%_set_modified_at'
            SET @desc = N'Trigger UPDATE — actualiza modified_at = SYSUTCDATETIME() en cada cambio.';
        ELSE IF @obj_l LIKE '%_rls%'
            SET @desc = N'Trigger RLS — fuerza filtrado/control por company_id (multi-tenant).';
        ELSE IF @obj_l LIKE '%_history' OR @obj_l LIKE '%_version'
            SET @desc = N'Trigger HISTORY — versiona cambios a tabla _History (System-Versioned).';
        ELSE IF @obj_l LIKE '%_append_only' OR @obj_l LIKE '%_immutable'
            SET @desc = N'Trigger APPEND-ONLY — bloquea UPDATE/DELETE para tamper-evidence.';
        ELSE IF @obj_l LIKE '%_hash%' OR @obj_l LIKE '%_chain%'
            SET @desc = N'Trigger HASH-CHAIN — calcula SHA-256 prev+payload para cadena tamper-evident.';
        ELSE IF @obj_l LIKE '%_validate%' OR @obj_l LIKE '%_check%'
            SET @desc = N'Trigger VALIDACIÓN — enforce reglas de negocio antes de commit.';
        ELSE IF @obj_l LIKE '%_notify%' OR @obj_l LIKE '%_event%'
            SET @desc = N'Trigger NOTIFY — publica evento en nexus.event_bus para downstream workflows.';
        ELSE IF @obj_l LIKE 'trg_oms_%' OR @obj_l LIKE '%_oms_%'
            SET @desc = N'Trigger OMS — Operator Machine Sessions (Triple Check, ILUO, heartbeat).';
        ELSE IF @obj_l LIKE 'trg_iluo_%'
            SET @desc = N'Trigger ILUO — bloquea operaciones si operario no tiene cualificación.';
        ELSE IF @obj_l LIKE 'trg_dome_%' OR @obj_l LIKE 'tr_dome_%'
            SET @desc = N'Trigger DDL (Escudo de Atenea/Guardian) — protege schema crítico.';
        ELSE IF @obj_l LIKE '%protect%' OR @obj_l LIKE '%shield%'
            SET @desc = N'Trigger PROTECT — bloquea operaciones destructivas en tablas críticas.';
        ELSE IF @obj_l LIKE '%_cascade%'
            SET @desc = N'Trigger CASCADE — propaga cambio a tablas relacionadas.';
        ELSE
            SET @desc = N'Trigger del esquema ' + @sch + N' — política DML automática asociada.';
    END

    -- ── VIEWS ────────────────────────────────────────────────────────────────
    ELSE IF @type = 'V'
    BEGIN
        IF @obj_l LIKE 'v_%active%'
            SET @desc = N'Vista — registros activos (is_active=1, no soft-deleted).';
        ELSE IF @obj_l LIKE 'v_%dashboard%' OR @obj_l LIKE 'v_%summary%' OR @obj_l LIKE 'v_%overview%'
            SET @desc = N'Vista — dashboard/resumen agregado para UI ejecutiva.';
        ELSE IF @obj_l LIKE 'v_%history%' OR @obj_l LIKE 'v_%timeline%'
            SET @desc = N'Vista — historial cronológico.';
        ELSE IF @obj_l LIKE 'v_%kpi%' OR @obj_l LIKE 'v_%metric%'
            SET @desc = N'Vista — KPIs/métricas agregadas.';
        ELSE IF @obj_l LIKE 'v_%pending%'
            SET @desc = N'Vista — items pendientes de procesar.';
        ELSE IF @obj_l LIKE 'v_%report%'
            SET @desc = N'Vista — datos formateados para reporte.';
        ELSE IF @obj_l LIKE 'v_%latest%' OR @obj_l LIKE 'v_%recent%'
            SET @desc = N'Vista — últimos registros recientes.';
        ELSE IF @obj_l LIKE 'v_%search%'
            SET @desc = N'Vista — búsqueda full-text o filtrada.';
        ELSE IF @obj_l LIKE 'v_%status%' OR @obj_l LIKE 'v_%state%'
            SET @desc = N'Vista — estado actual de entidades.';
        ELSE IF @obj_l LIKE 'v_%audit%'
            SET @desc = N'Vista — datos de auditoría agregados.';
        ELSE
            SET @desc = N'Vista del esquema ' + @sch + N' — consulta materializada.';
    END

    -- ── STORED PROCEDURES ────────────────────────────────────────────────────
    ELSE IF @type = 'P'
    BEGIN
        IF @obj_l LIKE 'sp_get_%' OR @obj_l LIKE 'sp_list_%' OR @obj_l LIKE 'sp_fetch_%' OR @obj_l LIKE 'sp_load_%'
            SET @desc = N'SP — operación de LECTURA (SELECT). Retorna resultset.';
        ELSE IF @obj_l LIKE 'sp_create_%' OR @obj_l LIKE 'sp_add_%' OR @obj_l LIKE 'sp_insert_%' OR @obj_l LIKE 'sp_generate_%'
            SET @desc = N'SP — operación de INSERT. Suele devolver new_id.';
        ELSE IF @obj_l LIKE 'sp_update_%' OR @obj_l LIKE 'sp_set_%' OR @obj_l LIKE 'sp_modify_%'
            SET @desc = N'SP — operación de UPDATE.';
        ELSE IF @obj_l LIKE 'sp_delete_%' OR @obj_l LIKE 'sp_remove_%' OR @obj_l LIKE 'sp_purge_%'
            SET @desc = N'SP — operación DELETE (puede ser soft-delete is_active=0).';
        ELSE IF @obj_l LIKE 'sp_upsert_%'
            SET @desc = N'SP — UPSERT (INSERT-or-UPDATE por clave). Idempotente.';
        ELSE IF @obj_l LIKE 'sp_validate_%' OR @obj_l LIKE 'sp_check_%' OR @obj_l LIKE 'sp_verify_%'
            SET @desc = N'SP — validación. Retorna OK/violaciones sin modificar datos.';
        ELSE IF @obj_l LIKE 'sp_calculate_%' OR @obj_l LIKE 'sp_compute_%' OR @obj_l LIKE 'sp_analyze_%'
            SET @desc = N'SP — cálculo derivado/agregación. Puede materializar resultados.';
        ELSE IF @obj_l LIKE 'sp_anonymize_%' OR @obj_l LIKE 'sp_mask_%'
            SET @desc = N'SP — GDPR anonimización (HMAC-SHA256 determinístico).';
        ELSE IF @obj_l LIKE 'sp_archive_%' OR @obj_l LIKE 'sp_close_%'
            SET @desc = N'SP — archivado/cierre de registros.';
        ELSE IF @obj_l LIKE 'sp_rotate_%' OR @obj_l LIKE 'sp_refresh_%'
            SET @desc = N'SP — rotación periódica (tokens, llaves, cache).';
        ELSE IF @obj_l LIKE 'sp_export_%' OR @obj_l LIKE 'sp_import_%'
            SET @desc = N'SP — export/import de datos batch.';
        ELSE IF @obj_l LIKE 'sp_cleanup_%' OR @obj_l LIKE 'sp_cleanup%'
            SET @desc = N'SP — limpieza periódica (TTL expired records).';
        ELSE IF @obj_l LIKE 'sp_detect_%' OR @obj_l LIKE 'sp_find_%'
            SET @desc = N'SP — detección/búsqueda de anomalías o registros específicos.';
        ELSE IF @obj_l LIKE 'sp_auth_%'
            SET @desc = N'SP — autenticación/autorización (verify token, get permissions).';
        ELSE IF @obj_l LIKE 'sp_track_%' OR @obj_l LIKE 'sp_log_%' OR @obj_l LIKE 'sp_record_%'
            SET @desc = N'SP — registra evento en log/audit table.';
        ELSE IF @obj_l LIKE 'sp_record_%'
            SET @desc = N'SP — registra evento en tabla de auditoría.';
        ELSE
            SET @desc = N'Stored Procedure del schema ' + @sch + N'.';
    END

    -- ── FUNCTIONS (FN scalar, IF inline TVF, TF table-valued) ────────────────
    ELSE IF @type IN ('FN','IF','TF')
    BEGIN
        IF @obj_l LIKE 'fn_validate_%' OR @obj_l LIKE 'fn_check_%'
            SET @desc = N'Function — validación. Retorna BIT 0/1.';
        ELSE IF @obj_l LIKE 'fn_get_%' OR @obj_l LIKE 'fn_calc_%' OR @obj_l LIKE 'fn_compute_%'
            SET @desc = N'Function — cálculo derivado escalar.';
        ELSE IF @obj_l LIKE 'fn_rls_%' OR @obj_l LIKE 'fn_%_rls_%' OR @obj_l LIKE 'fn_company_filter%'
            SET @desc = N'Function — RLS filter (TVF). Devuelve filas accesibles para el current user.';
        ELSE IF @obj_l LIKE 'fn_mask_%' OR @obj_l LIKE 'fn_anonymize_%'
            SET @desc = N'Function — máscara PII (email/dni/teléfono) según rol.';
        ELSE IF @obj_l LIKE 'fn_hash_%' OR @obj_l LIKE 'fn_sha%'
            SET @desc = N'Function — cómputo hash criptográfico.';
        ELSE IF @obj_l LIKE 'fn_format_%' OR @obj_l LIKE 'fn_render_%'
            SET @desc = N'Function — formato de presentación.';
        ELSE
            SET @desc = N'Function del schema ' + @sch + N'.';
    END

    IF @desc IS NOT NULL
    BEGIN
        BEGIN TRY
            EXEC dbo.sp_document_object @schema=@sch, @object=@obj, @description=@desc;
            SET @docs = @docs + 1;
        END TRY BEGIN CATCH END CATCH
    END

    FETCH NEXT FROM cur INTO @sch, @obj, @obj_l, @type;
END
CLOSE cur; DEALLOCATE cur;

PRINT 'Objetos doc: ' + CAST(@docs AS VARCHAR);
GO

-- Cobertura final
PRINT '';
PRINT '=== Cobertura final ===';
SELECT o.type_desc, COUNT(*) AS total,
       SUM(CASE WHEN EXISTS(SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=o.object_id AND ep.name='MS_Description' AND ((o.type='TR' AND ep.minor_id>0) OR (o.type<>'TR' AND ep.minor_id=0))) THEN 1 ELSE 0 END) AS docs,
       CAST(100.0 * SUM(CASE WHEN EXISTS(SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=o.object_id AND ep.name='MS_Description' AND ((o.type='TR' AND ep.minor_id>0) OR (o.type<>'TR' AND ep.minor_id=0))) THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(6,2)) AS pct
FROM sys.objects o
WHERE o.type IN ('V','P','FN','IF','TF','TR') AND o.is_ms_shipped=0
GROUP BY o.type_desc
ORDER BY o.type_desc;
GO
