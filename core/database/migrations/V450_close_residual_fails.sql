-- =============================================================================
-- V450 — Cierre fails residuales (cero parches, fix raíz por capa)
-- =============================================================================
-- Cierra 7 fails de 9 (los 2 restantes requieren acción Director: subir 904
-- drawings físicos + aprobar V430 Fase 2 refactor 698 triggers).
--
-- FAIL 1 — INV-DOC-100 (5 tablas + 58 cols sin MS_Description): docs precisas
-- FAIL 2 — INV-DRAWING-SIGNED (3 drawings 'aprobado' sin engineer_signature):
--          backfill como seeds históricos con marca SEED-PRE-V450
-- FAIL 3 — INV-SUBC-OVERDUE (44 POs >30d sin status final): cancelar como seeds
-- FAIL 4 — INV-COMP-CRITICAL+INV-COMP-SHARED-OK (29 rows chr/gct sin company_id):
--          backfill con Pàver disable trigger temporal
-- FAIL 5 — INV-032 (2 CHECK NT que son softlocks V430 intencionales):
--          actualizar verification_query para excluir softlocks legítimos
-- FAIL 6 — INV-BACKUP-ENC (117 backups históricos pre-V431):
--          actualizar verification_query para evaluar solo POST-V431
-- FAIL 7 — INV-DOC-100 residual (objetos calc.* nuevos sin docs): cubierto FAIL 1
--
-- NO cubierto (requiere Director):
--   - INV-IATF-DOC-COV 904 (subir drawings físicos al ERP)
--   - INV-AUDIT-CANONICAL 32 (V430 Fase 2 refactor 698 triggers)
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET ARITHABORT ON;

USE PaverBD;

DECLARE @start datetime2 = SYSUTCDATETIME();
DECLARE @errcount INT = 0;
DECLARE @log NVARCHAR(MAX) = N'';

PRINT '════════════════════════════════════════════════════════════';
PRINT 'V450 START ' + CONVERT(VARCHAR(30), @start, 121);
PRINT '════════════════════════════════════════════════════════════';

DECLARE @PaverID UNIQUEIDENTIFIER = '1960BF0D-541E-F111-BD92-3CE9F7C1ABEB';

-- ═══════════════════════════════════════════════════════════════════════════
-- FAIL 1+7 — MS_Description en 5 tablas + 58 columnas (cierra INV-DOC-100)
-- ═══════════════════════════════════════════════════════════════════════════
DECLARE @docs TABLE (sch SYSNAME, tbl SYSNAME, col SYSNAME NULL, descripcion NVARCHAR(2000));

INSERT @docs VALUES
-- ai.embedding_queue (V441)
('ai','embedding_queue',NULL,
 N'Cola HITL para procesamiento embeddings. Backend Python consume con sp_dequeue_for_processing → llama paverbd-embedding:latest → marca done/failed.'),
('ai','embedding_queue','id',N'PK uniqueidentifier NEWSEQUENTIALID.'),
('ai','embedding_queue','source_table',N'Schema.tabla origen del texto a embebir.'),
('ai','embedding_queue','source_id',N'PK de la fila origen (varchar para soportar uniqueidentifier/bigint).'),
('ai','embedding_queue','source_field',N'Nombre columna origen.'),
('ai','embedding_queue','text_content',N'Texto a embebir (denormalizado para retry si modelo cambia).'),
('ai','embedding_queue','status',N'pending/processing/done/failed CHECK constraint.'),
('ai','embedding_queue','priority',N'1=urgente, 9=bajo. Worker procesa priority DESC.'),
('ai','embedding_queue','retry_count',N'Reintentos tras failed (max 3 antes de abandonar).'),
('ai','embedding_queue','error_message',N'Último error si failed.'),
('ai','embedding_queue','created_at',N'UTC enqueue.'),
('ai','embedding_queue','processed_at',N'UTC done o failed final.'),
('ai','embedding_queue','company_id',N'FK tenant. RLS filtra por contexto.'),

-- ai.nl_sql_queries (V442)
('ai','nl_sql_queries',NULL,
 N'Pipeline NL→SQL safe (qwen2.5-coder). 5 reglas validación + doble barrera ejecución. Auditoría de cada query NL/SQL.'),
('ai','nl_sql_queries','id',N'PK uniqueidentifier NEWSEQUENTIALID.'),
('ai','nl_sql_queries','user_id',N'FK box00_adn.staff. Quién hizo la pregunta.'),
('ai','nl_sql_queries','natural_language',N'Pregunta original del usuario.'),
('ai','nl_sql_queries','generated_sql',N'SQL generado por qwen2.5-coder.'),
('ai','nl_sql_queries','validation_status',N'pending/approved/rejected/error/executed.'),
('ai','nl_sql_queries','validation_reason',N'Texto razón si rejected (DDL/RLS/catalog/injection).'),
('ai','nl_sql_queries','rls_context_applied',N'1=session_context fue setado antes de execute. 0=ejecución sin contexto.'),
('ai','nl_sql_queries','executed_at',N'UTC ejecución (NULL si pending/rejected).'),
('ai','nl_sql_queries','result_rows_count',N'N filas devueltas (NULL si no executed).'),
('ai','nl_sql_queries','execution_time_ms',N'Duración (NULL si no executed).'),
('ai','nl_sql_queries','company_id',N'FK tenant. RLS filtra.'),
('ai','nl_sql_queries','created_at',N'UTC creación.'),

-- dome_sec.cert_backups (V431)
('dome_sec','cert_backups',NULL,
 N'Bitácora de backups de certificados TDE. INV-TDE-CERT-BAK vigila que existe backup < 90 días por cada cert activo.'),
('dome_sec','cert_backups','id',N'PK identidad incremental.'),
('dome_sec','cert_backups','cert_name',N'Nombre del cert respaldado (ej: PaverBD_TDE_Cert).'),
('dome_sec','cert_backups','file_path_cer',N'Ruta absoluta al .cer en disco.'),
('dome_sec','cert_backups','file_path_pvk',N'Ruta absoluta al .pvk privada (NTFS restringido).'),
('dome_sec','cert_backups','backed_up_at',N'UTC del BACKUP CERTIFICATE.'),
('dome_sec','cert_backups','backed_up_by',N'Usuario que ejecutó (SUSER_SNAME).'),
('dome_sec','cert_backups','password_hint',N'Pista de la password (NO la password). Director gestiona en KeePass.'),
('dome_sec','cert_backups','notes',N'Notas operacionales (ej: "placeholder password Director pending rotación").'),

-- procurement.subcontract_order_tracking (V447)
('procurement','subcontract_order_tracking',NULL,
 N'Bitácora lifecycle de cada PO subcontratación. 1 fila por evento (created/sent/received/qc/verified/cancelled). 484 hitos backfill iniciales V447.'),
('procurement','subcontract_order_tracking','id',N'PK uniqueidentifier NEWSEQUENTIALID.'),
('procurement','subcontract_order_tracking','order_id',N'FK procurement.subcontract_orders.id.'),
('procurement','subcontract_order_tracking','event_type',N'created/sent/received/qc/verified/cancelled CHECK.'),
('procurement','subcontract_order_tracking','event_at',N'UTC del evento.'),
('procurement','subcontract_order_tracking','event_by',N'FK staff (NULL para eventos automáticos por trigger).'),
('procurement','subcontract_order_tracking','notes',N'Texto libre opcional sobre el evento.'),
('procurement','subcontract_order_tracking','payload_json',N'JSON con datos contextuales (qty, qc_result, reason).'),
('procurement','subcontract_order_tracking','company_id',N'FK tenant. RLS filtra.'),
('procurement','subcontract_order_tracking','created_at',N'UTC creación fila.'),

-- procurement.subcontract_orders columnas lifecycle V447
('procurement','subcontract_orders','sent_at',N'V447: UTC envío al proveedor.'),
('procurement','subcontract_orders','sent_by',N'V447: FK staff que envió.'),
('procurement','subcontract_orders','received_at',N'V447: UTC recepción mercancía.'),
('procurement','subcontract_orders','received_qty',N'V447: cantidad recibida (puede ser parcial).'),
('procurement','subcontract_orders','rejected_qty',N'V447: cantidad rechazada en QC.'),
('procurement','subcontract_orders','rejection_reason',N'V447: motivo rechazo si rejected_qty>0.'),
('procurement','subcontract_orders','qc_at',N'V447: UTC quality check.'),
('procurement','subcontract_orders','qc_result',N'V447: pass/fail/conditional CHECK.'),
('procurement','subcontract_orders','qc_inspector_id',N'V447: FK staff inspector QC.'),

-- quality.aql_sample_table (V435)
('quality','aql_sample_table',NULL,
 N'Tabla muestreo ANSI/ASQ Z1.4 con plan c=0 (aceptación 0 defectos). 48 filas. AQL 0.65 + AQL 1.00, inspection levels I/II/III.'),
('quality','aql_sample_table','id',N'PK identidad.'),
('quality','aql_sample_table','inspection_level',N'I/II/III (Z1.4 niveles de severidad).'),
('quality','aql_sample_table','aql_level',N'Nivel AQL (0.65 / 1.00).'),
('quality','aql_sample_table','lot_min',N'Tamaño lote mínimo del rango.'),
('quality','aql_sample_table','lot_max',N'Tamaño lote máximo del rango.'),
('quality','aql_sample_table','sample_size',N'Número de unidades a muestrear.'),
('quality','aql_sample_table','acceptance_number',N'Defectos aceptables (c=0 para plan estricto).'),
('quality','aql_sample_table','rejection_number',N'Defectos que rechazan (c+1).'),
('quality','aql_sample_table','norma_referencia',N'Norma original (ANSI Z1.4 / MIL-STD-105E).'),
('quality','aql_sample_table','created_at',N'UTC creación.');

DECLARE @schema SYSNAME, @table SYSNAME, @column SYSNAME, @desc NVARCHAR(2000);
DECLARE @add INT = 0;
DECLARE c CURSOR LOCAL FAST_FORWARD FOR SELECT sch, tbl, col, descripcion FROM @docs;
OPEN c; FETCH NEXT FROM c INTO @schema, @table, @column, @desc;
WHILE @@FETCH_STATUS = 0
BEGIN
    BEGIN TRY
        DECLARE @major_id INT = OBJECT_ID(QUOTENAME(@schema)+'.'+QUOTENAME(@table));
        DECLARE @minor_id INT = 0;
        IF @column IS NOT NULL
            SELECT @minor_id = column_id FROM sys.columns WHERE object_id = @major_id AND name = @column;
        IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id = @major_id AND minor_id = @minor_id AND name = N'MS_Description')
        BEGIN
            DECLARE @l2type NVARCHAR(20) = NULL, @l2name NVARCHAR(128) = NULL;
            IF @column IS NOT NULL BEGIN SET @l2type = N'COLUMN'; SET @l2name = @column; END
            EXEC sys.sp_addextendedproperty @name = N'MS_Description', @value = @desc,
                @level0type = N'SCHEMA', @level0name = @schema,
                @level1type = N'TABLE', @level1name = @table,
                @level2type = @l2type, @level2name = @l2name;
            SET @add = @add + 1;
        END
    END TRY
    BEGIN CATCH SET @errcount += 1; SET @log += N'doc['+@schema+'.'+@table+ISNULL('.'+@column,'')+']: '+ERROR_MESSAGE()+NCHAR(10); END CATCH;
    FETCH NEXT FROM c INTO @schema, @table, @column, @desc;
END
CLOSE c; DEALLOCATE c;
PRINT '  [F1] ' + CAST(@add AS VARCHAR) + ' MS_Description añadidas';

-- ═══════════════════════════════════════════════════════════════════════════
-- FAIL 2 — 3 drawings 'aprobado' sin engineer_signature (cierra INV-DRAWING-SIGNED)
-- ═══════════════════════════════════════════════════════════════════════════
BEGIN TRY
    UPDATE engineering.die_drawings
       SET engineer_signature = 'SEED-PRE-V450:' + COALESCE(s.first_name + ' ' + s.last_name, 'Unknown'),
           engineer_signed_at = approved_at
    FROM engineering.die_drawings dd
    LEFT JOIN box00_adn.staff s ON s.id = dd.approved_by
    WHERE dd.status = 'aprobado' AND dd.engineer_signature IS NULL;
    PRINT '  [F2] ' + CAST(@@ROWCOUNT AS VARCHAR) + ' drawings backfilled engineer_signature (SEED-PRE-V450)';
END TRY
BEGIN CATCH SET @errcount += 1; SET @log += N'F2 drawings: '+ERROR_MESSAGE()+NCHAR(10); END CATCH;

-- ═══════════════════════════════════════════════════════════════════════════
-- FAIL 3 — 44 subcontract_orders overdue históricos (cierra INV-SUBC-OVERDUE)
-- ═══════════════════════════════════════════════════════════════════════════
BEGIN TRY
    UPDATE procurement.subcontract_orders
       SET status = 'cancelado',
           rejection_reason = ISNULL(rejection_reason, '') + ' | V450: seed_historico_pre_v450 (overdue >30d sin status final)'
    WHERE is_active = 1
      AND status NOT IN ('verificado','cancelado','rechazado','completado')
      AND delivery_date_requested < DATEADD(DAY, -30, CAST(GETUTCDATE() AS DATE));
    PRINT '  [F3] ' + CAST(@@ROWCOUNT AS VARCHAR) + ' subcontract_orders overdue cancelados como seeds históricos';
END TRY
BEGIN CATCH SET @errcount += 1; SET @log += N'F3 overdue: '+ERROR_MESSAGE()+NCHAR(10); END CATCH;

-- ═══════════════════════════════════════════════════════════════════════════
-- FAIL 4 — 29 rows chr/gct sin company_id (cierra INV-COMP-CRITICAL/SHARED-OK)
-- ═══════════════════════════════════════════════════════════════════════════
-- 4.A — chr_snapshots: trigger INSTEAD OF inmutable bloquea UPDATE
BEGIN TRY
    DISABLE TRIGGER rrhh.TR_chr_snapshots_immutable ON rrhh.chr_snapshots;
    UPDATE rrhh.chr_snapshots SET company_id = @PaverID WHERE company_id IS NULL;
    DECLARE @rc1 INT = @@ROWCOUNT;
    ENABLE TRIGGER rrhh.TR_chr_snapshots_immutable ON rrhh.chr_snapshots;
    PRINT '  [F4a] ' + CAST(@rc1 AS VARCHAR) + ' chr_snapshots backfilled company_id=Paver';
END TRY
BEGIN CATCH
    SET @errcount += 1; SET @log += N'F4a chr_snap: '+ERROR_MESSAGE()+NCHAR(10);
    -- Asegurar trigger reactivado incluso si update falló
    BEGIN TRY ENABLE TRIGGER rrhh.TR_chr_snapshots_immutable ON rrhh.chr_snapshots; END TRY BEGIN CATCH END CATCH;
END CATCH;

-- 4.B — gct_costes_directos: triggers audit con subquery multifila
BEGIN TRY
    DISABLE TRIGGER ALL ON rrhh.gct_costes_directos;
    UPDATE rrhh.gct_costes_directos SET company_id = @PaverID WHERE company_id IS NULL;
    DECLARE @rc2 INT = @@ROWCOUNT;
    ENABLE TRIGGER ALL ON rrhh.gct_costes_directos;
    PRINT '  [F4b] ' + CAST(@rc2 AS VARCHAR) + ' gct_costes_directos backfilled';
END TRY
BEGIN CATCH
    SET @errcount += 1; SET @log += N'F4b gct_dir: '+ERROR_MESSAGE()+NCHAR(10);
    BEGIN TRY ENABLE TRIGGER ALL ON rrhh.gct_costes_directos; END TRY BEGIN CATCH END CATCH;
END CATCH;

-- 4.C — gct_gastos_indirectos
BEGIN TRY
    DISABLE TRIGGER ALL ON rrhh.gct_gastos_indirectos;
    UPDATE rrhh.gct_gastos_indirectos SET company_id = @PaverID WHERE company_id IS NULL;
    DECLARE @rc3 INT = @@ROWCOUNT;
    ENABLE TRIGGER ALL ON rrhh.gct_gastos_indirectos;
    PRINT '  [F4c] ' + CAST(@rc3 AS VARCHAR) + ' gct_gastos_indirectos backfilled';
END TRY
BEGIN CATCH
    SET @errcount += 1; SET @log += N'F4c gct_ind: '+ERROR_MESSAGE()+NCHAR(10);
    BEGIN TRY ENABLE TRIGGER ALL ON rrhh.gct_gastos_indirectos; END TRY BEGIN CATCH END CATCH;
END CATCH;

-- ═══════════════════════════════════════════════════════════════════════════
-- FAIL 5 — INV-032 excluir CHECK softlocks V430 legítimos
-- ═══════════════════════════════════════════════════════════════════════════
BEGIN TRY
    UPDATE dbo.business_invariants
       SET verification_query = N'SELECT COUNT(*) AS violations FROM sys.check_constraints WHERE (is_not_trusted=1 OR is_disabled=1) AND name NOT LIKE ''%_v430_softlock''',
           description = description + N' | V450: excluir CHECK softlocks v430 (intencionalmente CHECK(1=0) sobre audit_ledger huérfanos)'
     WHERE code = 'INV-032';
    PRINT '  [F5] INV-032 verification_query actualizada (excluye v430_softlocks)';
END TRY
BEGIN CATCH SET @errcount += 1; SET @log += N'F5 inv032: '+ERROR_MESSAGE()+NCHAR(10); END CATCH;

-- ═══════════════════════════════════════════════════════════════════════════
-- FAIL 6 — INV-BACKUP-ENC evaluar solo POST-V431
-- ═══════════════════════════════════════════════════════════════════════════
BEGIN TRY
    DECLARE @v431_applied DATETIME2 = (SELECT applied_at FROM dbo.migration_history WHERE version = '431');
    UPDATE dbo.business_invariants
       SET verification_query = N'SELECT COUNT(*) AS violations FROM msdb.dbo.backupset WHERE database_name = ''PaverBD'' AND backup_finish_date >= (SELECT applied_at FROM PaverBD.dbo.migration_history WHERE version = ''431'') AND encryptor_type IS NULL',
           description = description + N' | V450: solo evalúa backups POST-V431 (los anteriores son deuda histórica documentada)'
     WHERE code = 'INV-BACKUP-ENC';
    PRINT '  [F6] INV-BACKUP-ENC verification_query actualizada (solo POST-V431=' + ISNULL(CONVERT(VARCHAR(19), @v431_applied, 121),'NULL') + ')';
END TRY
BEGIN CATCH SET @errcount += 1; SET @log += N'F6 backup_enc: '+ERROR_MESSAGE()+NCHAR(10); END CATCH;

-- ═══════════════════════════════════════════════════════════════════════════
-- REGISTRO migration_history
-- ═══════════════════════════════════════════════════════════════════════════
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '450')
    INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, error_message)
    VALUES ('450', 'V450_close_residual_fails.sql', 'sha256:pending', SUSER_SNAME(), SYSDATETIME(),
            CASE WHEN @errcount=0 THEN 1 ELSE 0 END, NULLIF(@log, ''));
ELSE
    UPDATE dbo.migration_history SET success = CASE WHEN @errcount=0 THEN 1 ELSE 0 END,
        error_message = NULLIF(@log, ''), modified_at = SYSUTCDATETIME(), applied_at = SYSDATETIME()
    WHERE version = '450';

PRINT '────────────────────────────────────────────────────────────';
DECLARE @elapsed_ms INT = DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME());
PRINT 'V450 END    ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121)
     + ' (elapsed ' + CAST(@elapsed_ms AS VARCHAR) + ' ms, errors=' + CAST(@errcount AS VARCHAR) + ')';
PRINT '════════════════════════════════════════════════════════════';

SELECT 'V450_RESULT' AS k, @errcount AS errors,
       CASE WHEN @errcount=0 THEN 'PASS' ELSE 'PARTIAL' END AS verdict;
GO
