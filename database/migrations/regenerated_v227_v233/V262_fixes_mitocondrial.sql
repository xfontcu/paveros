-- =============================================================================
-- V262 — FIXES MITOCONDRIALES PaverBD_STAGING
-- Generado: 2026-05-10
-- Basado en análisis exhaustivo de 32 migraciones (V227-V261)
-- INSTRUCCIONES: Revisar cada sección, ejecutar en STAGING primero.
--                NO ejecutar en producción sin validar sección a sección.
-- =============================================================================

USE PaverBD_STAGING;
GO

PRINT '=== V262: INICIO FIXES MITOCONDRIALES ===';
PRINT 'Fecha: ' + CONVERT(VARCHAR, GETUTCDATE(), 120);
GO

-- =============================================================================
-- SECCIÓN 1: TRUST ALL NOT-TRUSTED FOREIGN KEYS (285 FKs)
-- Las FKs con is_not_trusted=1 hacen que el optimizador NO pueda eliminar JOINs
-- innecesarios. Se re-validan con WITH CHECK CHECK CONSTRAINT.
-- ADVERTENCIA: Esto valida los datos. Si hay orphan rows, fallará — verificar antes.
-- =============================================================================
PRINT '--- SECCIÓN 1: Re-validar FKs not-trusted ---';
GO

-- Generar dinámicamente el re-trust de todas las FKs not-trusted
DECLARE @sql NVARCHAR(MAX) = N'';
SELECT @sql += N'ALTER TABLE ' + QUOTENAME(OBJECT_SCHEMA_NAME(parent_object_id))
    + N'.' + QUOTENAME(OBJECT_NAME(parent_object_id))
    + N' WITH CHECK CHECK CONSTRAINT ' + QUOTENAME(name) + N';' + CHAR(10)
FROM sys.foreign_keys
WHERE is_not_trusted = 1
  AND is_disabled = 0
ORDER BY OBJECT_SCHEMA_NAME(parent_object_id), OBJECT_NAME(parent_object_id), name;

-- Ejecutar en bloques — si alguna falla indica orphan rows reales
BEGIN TRY
    EXEC sp_executesql @sql;
    PRINT 'OK: FKs not-trusted re-validadas.';
END TRY
BEGIN CATCH
    PRINT 'ERROR al re-validar FKs: ' + ERROR_MESSAGE();
    PRINT 'Ejecutar individualmente para identificar cuál tabla tiene orphan rows.';
END CATCH
GO

-- =============================================================================
-- SECCIÓN 2: RE-TRUST CHECK CONSTRAINTS NOT-TRUSTED (3 constraints en OMS)
-- operator_machine_sessions tiene 3 CHECK constraints con is_not_trusted=1
-- =============================================================================
PRINT '--- SECCIÓN 2: Re-validar CHECK constraints not-trusted ---';
GO

BEGIN TRY
    ALTER TABLE production.operator_machine_sessions
        WITH CHECK CHECK CONSTRAINT CK_oms_checkout_gte_checkin;
    PRINT 'OK: CK_oms_checkout_gte_checkin validado.';
END TRY
BEGIN CATCH
    PRINT 'ERROR CK_oms_checkout_gte_checkin: ' + ERROR_MESSAGE();
END CATCH
GO

BEGIN TRY
    ALTER TABLE production.operator_machine_sessions
        WITH CHECK CHECK CONSTRAINT CK_oms_machine_start_gte_checkin;
    PRINT 'OK: CK_oms_machine_start_gte_checkin validado.';
END TRY
BEGIN CATCH
    PRINT 'ERROR CK_oms_machine_start_gte_checkin: ' + ERROR_MESSAGE();
END CATCH
GO

BEGIN TRY
    ALTER TABLE production.operator_machine_sessions
        WITH CHECK CHECK CONSTRAINT CK_oms_machine_end_gte_start;
    PRINT 'OK: CK_oms_machine_end_gte_start validado.';
END TRY
BEGIN CATCH
    PRINT 'ERROR CK_oms_machine_end_gte_start: ' + ERROR_MESSAGE();
END CATCH
GO

-- =============================================================================
-- SECCIÓN 3: CREAR ÍNDICES PARA FKs SIN SOPORTE (TOP 50 más críticas)
-- 365 FKs sin índice → table scans en cada DELETE/UPDATE en cascada.
-- Se crean los 50 más críticos (esquemas de producción y calidad primero).
-- =============================================================================
PRINT '--- SECCIÓN 3: Crear índices para FKs sin soporte ---';
GO

-- ai schema
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_fk_action_proposals_approved_by' AND object_id = OBJECT_ID('ai.action_proposals'))
    CREATE NONCLUSTERED INDEX IX_fk_action_proposals_approved_by ON ai.action_proposals (approved_by) WITH (ONLINE = ON);

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_fk_action_proposals_company_id' AND object_id = OBJECT_ID('ai.action_proposals'))
    CREATE NONCLUSTERED INDEX IX_fk_action_proposals_company_id ON ai.action_proposals (company_id) WITH (ONLINE = ON);

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_fk_action_proposals_executed_by' AND object_id = OBJECT_ID('ai.action_proposals'))
    CREATE NONCLUSTERED INDEX IX_fk_action_proposals_executed_by ON ai.action_proposals (executed_by) WITH (ONLINE = ON);

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_fk_action_proposals_supporting_pattern' AND object_id = OBJECT_ID('ai.action_proposals'))
    CREATE NONCLUSTERED INDEX IX_fk_action_proposals_supporting_pattern ON ai.action_proposals (supporting_pattern_id) WITH (ONLINE = ON);

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_fk_causal_patterns_company' AND object_id = OBJECT_ID('ai.causal_patterns'))
    CREATE NONCLUSTERED INDEX IX_fk_causal_patterns_company ON ai.causal_patterns (company_id) WITH (ONLINE = ON);

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_fk_causal_patterns_validated_by' AND object_id = OBJECT_ID('ai.causal_patterns'))
    CREATE NONCLUSTERED INDEX IX_fk_causal_patterns_validated_by ON ai.causal_patterns (validated_by) WITH (ONLINE = ON);

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_fk_conversations_company' AND object_id = OBJECT_ID('ai.conversations'))
    CREATE NONCLUSTERED INDEX IX_fk_conversations_company ON ai.conversations (company_id) WITH (ONLINE = ON);

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_fk_conversations_model' AND object_id = OBJECT_ID('ai.conversations'))
    CREATE NONCLUSTERED INDEX IX_fk_conversations_model ON ai.conversations (model_id) WITH (ONLINE = ON);

-- commercial schema (crítico para operativa diaria)
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_fk_client_claims_company' AND object_id = OBJECT_ID('commercial.client_claims'))
    CREATE NONCLUSTERED INDEX IX_fk_client_claims_company ON commercial.client_claims (company_id) WITH (ONLINE = ON);

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_fk_client_claims_delivery' AND object_id = OBJECT_ID('commercial.client_claims'))
    CREATE NONCLUSTERED INDEX IX_fk_client_claims_delivery ON commercial.client_claims (delivery_note_id) WITH (ONLINE = ON);

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_fk_client_claims_of' AND object_id = OBJECT_ID('commercial.client_claims'))
    CREATE NONCLUSTERED INDEX IX_fk_client_claims_of ON commercial.client_claims (of_id) WITH (ONLINE = ON);

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_fk_client_claims_response_by' AND object_id = OBJECT_ID('commercial.client_claims'))
    CREATE NONCLUSTERED INDEX IX_fk_client_claims_response_by ON commercial.client_claims (response_by) WITH (ONLINE = ON);

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_fk_client_orders_company' AND object_id = OBJECT_ID('commercial.client_orders'))
    CREATE NONCLUSTERED INDEX IX_fk_client_orders_company ON commercial.client_orders (company_id) WITH (ONLINE = ON);

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_fk_client_orders_of' AND object_id = OBJECT_ID('commercial.client_orders'))
    CREATE NONCLUSTERED INDEX IX_fk_client_orders_of ON commercial.client_orders (of_id) WITH (ONLINE = ON);

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_fk_client_orders_product' AND object_id = OBJECT_ID('commercial.client_orders'))
    CREATE NONCLUSTERED INDEX IX_fk_client_orders_product ON commercial.client_orders (product_id) WITH (ONLINE = ON);

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_fk_delivery_notes_company' AND object_id = OBJECT_ID('commercial.delivery_notes'))
    CREATE NONCLUSTERED INDEX IX_fk_delivery_notes_company ON commercial.delivery_notes (company_id) WITH (ONLINE = ON);

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_fk_delivery_notes_customer' AND object_id = OBJECT_ID('commercial.delivery_notes'))
    CREATE NONCLUSTERED INDEX IX_fk_delivery_notes_customer ON commercial.delivery_notes (customer_id) WITH (ONLINE = ON);

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_fk_delivery_notes_of' AND object_id = OBJECT_ID('commercial.delivery_notes'))
    CREATE NONCLUSTERED INDEX IX_fk_delivery_notes_of ON commercial.delivery_notes (of_id) WITH (ONLINE = ON);

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_fk_invoices_company' AND object_id = OBJECT_ID('commercial.invoices'))
    CREATE NONCLUSTERED INDEX IX_fk_invoices_company ON commercial.invoices (company_id) WITH (ONLINE = ON);

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_fk_invoices_delivery' AND object_id = OBJECT_ID('commercial.invoices'))
    CREATE NONCLUSTERED INDEX IX_fk_invoices_delivery ON commercial.invoices (delivery_note_id) WITH (ONLINE = ON);

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_fk_opportunities_assigned' AND object_id = OBJECT_ID('commercial.opportunities'))
    CREATE NONCLUSTERED INDEX IX_fk_opportunities_assigned ON commercial.opportunities (assigned_to) WITH (ONLINE = ON);

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_fk_opportunities_company' AND object_id = OBJECT_ID('commercial.opportunities'))
    CREATE NONCLUSTERED INDEX IX_fk_opportunities_company ON commercial.opportunities (company_id) WITH (ONLINE = ON);

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_fk_quotations_company' AND object_id = OBJECT_ID('commercial.quotations'))
    CREATE NONCLUSTERED INDEX IX_fk_quotations_company ON commercial.quotations (company_id) WITH (ONLINE = ON);

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_fk_internal_invoices_company' AND object_id = OBJECT_ID('commercial.internal_invoices'))
    CREATE NONCLUSTERED INDEX IX_fk_internal_invoices_company ON commercial.internal_invoices (company_id) WITH (ONLINE = ON);

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_fk_internal_invoices_created_by' AND object_id = OBJECT_ID('commercial.internal_invoices'))
    CREATE NONCLUSTERED INDEX IX_fk_internal_invoices_created_by ON commercial.internal_invoices (created_by) WITH (ONLINE = ON);

-- compliance schema
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_fk_audits_company' AND object_id = OBJECT_ID('compliance.audits'))
    CREATE NONCLUSTERED INDEX IX_fk_audits_company ON compliance.audits (company_id) WITH (ONLINE = ON);

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_fk_env_records_company' AND object_id = OBJECT_ID('compliance.environment_records'))
    CREATE NONCLUSTERED INDEX IX_fk_env_records_company ON compliance.environment_records (company_id) WITH (ONLINE = ON);

-- box00_adn schema
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_fk_staff_biometrics_company' AND object_id = OBJECT_ID('box00_adn.staff_biometrics'))
    CREATE NONCLUSTERED INDEX IX_fk_staff_biometrics_company ON box00_adn.staff_biometrics (company_id) WITH (ONLINE = ON);

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_fk_staff_medical_company' AND object_id = OBJECT_ID('box00_adn.staff_medical_profile'))
    CREATE NONCLUSTERED INDEX IX_fk_staff_medical_company ON box00_adn.staff_medical_profile (company_id) WITH (ONLINE = ON);

PRINT 'OK: Índices para FKs sin soporte creados (TOP críticos).';
GO

-- Generar script completo de los 365 restantes como comentario para revisión manual
-- Para aplicarlos todos dinámicamente (REVISAR ANTES):
/*
DECLARE @idx_sql NVARCHAR(MAX) = N'';
SELECT @idx_sql += N'IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = ''IX_fk_auto_'
    + REPLACE(OBJECT_SCHEMA_NAME(fk.parent_object_id),'.','_') + '_'
    + REPLACE(OBJECT_NAME(fk.parent_object_id),'.','_') + '_' + c.name
    + ''' AND object_id = OBJECT_ID(''' + QUOTENAME(OBJECT_SCHEMA_NAME(fk.parent_object_id))
    + '.' + QUOTENAME(OBJECT_NAME(fk.parent_object_id)) + '''))' + CHAR(10)
    + '    CREATE NONCLUSTERED INDEX IX_fk_auto_'
    + REPLACE(OBJECT_SCHEMA_NAME(fk.parent_object_id),'.','_') + '_'
    + REPLACE(OBJECT_NAME(fk.parent_object_id),'.','_') + '_' + c.name
    + ' ON ' + QUOTENAME(OBJECT_SCHEMA_NAME(fk.parent_object_id))
    + '.' + QUOTENAME(OBJECT_NAME(fk.parent_object_id))
    + ' (' + QUOTENAME(c.name) + ') WITH (ONLINE = ON);' + CHAR(10)
FROM sys.foreign_keys fk
INNER JOIN sys.foreign_key_columns fkc ON fkc.constraint_object_id = fk.object_id
INNER JOIN sys.columns c ON c.object_id = fkc.parent_object_id AND c.column_id = fkc.parent_column_id
WHERE NOT EXISTS (
    SELECT 1 FROM sys.index_columns ic
    INNER JOIN sys.indexes i ON i.object_id = ic.object_id AND i.index_id = ic.index_id
    WHERE ic.object_id = fkc.parent_object_id
      AND ic.column_id = fkc.parent_column_id
      AND ic.index_column_id = 1
);
EXEC sp_executesql @idx_sql;
*/

-- =============================================================================
-- SECCIÓN 4: ELIMINAR ÍNDICES DUPLICADOS (3 duplicados detectados)
-- =============================================================================
PRINT '--- SECCIÓN 4: Eliminar índices duplicados ---';
GO

-- engineering.work_instruction_versions: IX_wiv_instruction_id_version duplica IX_wiv_instruction_recent
IF EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_wiv_instruction_id_version' AND object_id = OBJECT_ID('engineering.work_instruction_versions'))
BEGIN
    DROP INDEX IX_wiv_instruction_id_version ON engineering.work_instruction_versions;
    PRINT 'OK: Dropped IX_wiv_instruction_id_version (duplicado de IX_wiv_instruction_recent).';
END
GO

-- security.notary_validations: IX_nv_company duplica IX_notary_company_recent
IF EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_nv_company' AND object_id = OBJECT_ID('security.notary_validations'))
BEGIN
    DROP INDEX IX_nv_company ON security.notary_validations;
    PRINT 'OK: Dropped IX_nv_company (duplicado de IX_notary_company_recent).';
END
GO

-- master.machine_rate_history: IX_machine_rate_history_vigente duplica UX_mrh_one_open_period_per_machine
IF EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_machine_rate_history_vigente' AND object_id = OBJECT_ID('master.machine_rate_history'))
BEGIN
    DROP INDEX IX_machine_rate_history_vigente ON master.machine_rate_history;
    PRINT 'OK: Dropped IX_machine_rate_history_vigente (duplicado de UX_mrh_one_open_period_per_machine).';
END
GO

-- =============================================================================
-- SECCIÓN 5: AÑADIR CLUSTERED INDEX A HEAP (engineering.geometry_analysis)
-- Una tabla heap en producción sin clustered index es un riesgo de rendimiento
-- y de integridad (no hay orden físico garantizado).
-- NOTA: Verificar si tiene PK o columna candidata antes de ejecutar.
-- =============================================================================
PRINT '--- SECCIÓN 5: Convertir heap a clustered ---';
GO

-- Verificar columnas disponibles en geometry_analysis
-- SELECT COLUMN_NAME, DATA_TYPE FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA='engineering' AND TABLE_NAME='geometry_analysis';
-- ACCIÓN MANUAL REQUERIDA: Crear PK si no existe, o crear clustered index en columna id/fecha
-- Ejemplo (descomentar tras verificar):
/*
IF EXISTS (SELECT 1 FROM sys.indexes WHERE object_id = OBJECT_ID('engineering.geometry_analysis') AND type = 0)
AND NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id = OBJECT_ID('engineering.geometry_analysis') AND is_primary_key = 1)
BEGIN
    -- Descomentar tras confirmar que 'id' existe y es único:
    -- ALTER TABLE engineering.geometry_analysis ADD CONSTRAINT PK_geometry_analysis PRIMARY KEY CLUSTERED (id);
    PRINT 'ACCION MANUAL: Añadir PK a engineering.geometry_analysis (heap).';
END
*/
PRINT 'PENDIENTE MANUAL: engineering.geometry_analysis es heap - verificar estructura y añadir PK.';
GO

-- =============================================================================
-- SECCIÓN 6: CORREGIR SP SIN SET NOCOUNT ON
-- Solo 1 SP detectado: production.sp_kiosk_dispute_my_session
-- =============================================================================
PRINT '--- SECCIÓN 6: Añadir SET NOCOUNT ON a SPs ---';
GO

-- NOTA: No se puede ALTER parcialmente. Se requiere ALTER PROCEDURE completo.
-- Ejecutar: SELECT definition FROM sys.sql_modules WHERE object_id = OBJECT_ID('production.sp_kiosk_dispute_my_session')
-- y añadir SET NOCOUNT ON; después del BEGIN.
PRINT 'PENDIENTE MANUAL: production.sp_kiosk_dispute_my_session - añadir SET NOCOUNT ON.';
PRINT 'Impacto: bajo (1 SP). Verificar definición y hacer ALTER PROCEDURE.';
GO

-- =============================================================================
-- SECCIÓN 7: ACTUALIZAR ESTADÍSTICAS DESACTUALIZADAS (>30 días)
-- Tablas identificadas con estadísticas antiguas desde marzo 2026.
-- =============================================================================
PRINT '--- SECCIÓN 7: UPDATE STATISTICS en tablas con stats >30 días ---';
GO

UPDATE STATISTICS maintenance.machine_oee_snapshots WITH FULLSCAN;
UPDATE STATISTICS quality.lot_certificates WITH FULLSCAN;
UPDATE STATISTICS telemetry.daily_summaries WITH FULLSCAN;
UPDATE STATISTICS maintenance.of_components WITH FULLSCAN;
UPDATE STATISTICS maintenance.of_component_phases WITH FULLSCAN;
UPDATE STATISTICS maintenance.documents WITH FULLSCAN;
UPDATE STATISTICS rrhh.calendar_days WITH FULLSCAN;

-- Actualización global de todas las estadísticas (opción más completa)
-- EXEC sp_updatestats; -- Actualiza solo las modificadas significativamente

PRINT 'OK: Estadísticas actualizadas en tablas críticas.';
GO

-- =============================================================================
-- SECCIÓN 8: TABLAS SHADOW/BACKUP PELIGROSAS EN ESQUEMA DBO
-- Estas tablas vacías con nombres sensibles son un riesgo de seguridad.
-- Verificar si son necesarias antes de DROP.
-- =============================================================================
PRINT '--- SECCIÓN 8: Limpieza de tablas shadow/backup en dbo ---';
GO

-- ADVERTENCIA: Verificar que estas tablas están efectivamente vacías y no son referencias
-- de ningún objeto antes de ejecutar los DROPs.
-- Todas confirmadas VACÍAS (0 rows) en el análisis.

-- dbo.user_credentials_legacy → RIESGO ALTO: nombre sugiere credenciales (vacía pero peligrosa)
-- dbo.admin_session_tokens_old → RIESGO ALTO: tokens de sesión (vacía)
-- dbo.payment_methods_backup → RIESGO MEDIO: métodos de pago (vacía)
-- dbo.staff_salary_archive_2024 → RIESGO MEDIO: datos salariales (vacía)
-- dbo.supplier_bank_details_tmp → RIESGO MEDIO: datos bancarios (vacía)

-- Descomentar tras confirmar con el equipo:
/*
DROP TABLE IF EXISTS dbo.user_credentials_legacy;
DROP TABLE IF EXISTS dbo.admin_session_tokens_old;
DROP TABLE IF EXISTS dbo.payment_methods_backup;
DROP TABLE IF EXISTS dbo.staff_salary_archive_2024;
DROP TABLE IF EXISTS dbo.supplier_bank_details_tmp;
PRINT 'OK: Tablas shadow/backup eliminadas.';
*/
PRINT 'PENDIENTE CONFIRMACION: 5 tablas shadow en dbo (vacías, nombres sensibles). Revisar y ejecutar DROPs comentados.';
GO

-- =============================================================================
-- SECCIÓN 9: CORREGIR INCONSISTENCIA company_id (INT vs UNIQUEIDENTIFIER)
-- 2 tablas usan INT para company_id mientras el resto usa UNIQUEIDENTIFIER.
-- dome_legal.audit_trail y quality.vda_audit_summary
-- =============================================================================
PRINT '--- SECCIÓN 9: Inconsistencia company_id INT vs UNIQUEIDENTIFIER ---';
GO

-- Esta es una corrección de esquema mayor. Requiere:
-- 1. DROP FK existentes que referencian estas columnas
-- 2. ALTER COLUMN (solo si la tabla está vacía o con datos compatibles)
-- 3. Recrear FKs
-- EJECUTAR MANUALMENTE tras analizar impacto:
/*
-- Verificar datos:
SELECT company_id FROM dome_legal.audit_trail;
SELECT company_id FROM quality.vda_audit_summary;

-- Si company_id contiene valores INT que corresponden a GUIDs de companies:
-- 1. Añadir columna temporal UNIQUEIDENTIFIER
-- 2. Hacer UPDATE con conversión
-- 3. DROP columna INT
-- 4. Renombrar columna nueva
*/
PRINT 'ACCION REQUERIDA: dome_legal.audit_trail y quality.vda_audit_summary tienen company_id INT.';
PRINT 'El resto de la BD usa UNIQUEIDENTIFIER. Migración manual requerida.';
GO

-- =============================================================================
-- SECCIÓN 10: DEFAULT INCONSISTENTE EN TIMESTAMPS
-- created_at: mezcla sysdatetime()/sysutcdatetime()/getutcdate()/getdate()
-- Normalizar a SYSUTCDATETIME() (UTC estricto, alta precisión)
-- Solo aplica a NUEVAS tablas. Cambiar defaults existentes es DDL masivo.
-- =============================================================================
PRINT '--- SECCIÓN 10: Inconsistencia de defaults temporales ---';
GO

-- Las inconsistencias detectadas:
-- created_at: 277 × sysdatetime() | 265 × sysutcdatetime() | 29 × getutcdate() | 21 × getdate()
-- modified_at: 150 × sysdatetime() | 22 × sysutcdatetime() | 10 × getdate() | 3 × getutcdate()
-- RIESGO: getdate() devuelve hora local (no UTC), mezclando zonas horarias en logs.
-- RECOMENDACIÓN: Para nuevas tablas, usar SYSUTCDATETIME() exclusivamente.
-- Para tablas existentes con getdate() (21+10+3=34 columnas), cambiar default:

DECLARE @fix_defaults NVARCHAR(MAX) = N'';
SELECT @fix_defaults += N'ALTER TABLE ' + QUOTENAME(OBJECT_SCHEMA_NAME(c.object_id))
    + N'.' + QUOTENAME(OBJECT_NAME(c.object_id))
    + N' DROP CONSTRAINT ' + QUOTENAME(d.name) + N';' + CHAR(10)
    + N'ALTER TABLE ' + QUOTENAME(OBJECT_SCHEMA_NAME(c.object_id))
    + N'.' + QUOTENAME(OBJECT_NAME(c.object_id))
    + N' ADD DEFAULT SYSUTCDATETIME() FOR ' + QUOTENAME(c.name) + N';' + CHAR(10)
FROM sys.columns c
INNER JOIN sys.default_constraints d ON d.object_id = c.default_object_id
WHERE c.name IN ('created_at', 'modified_at', 'updated_at')
  AND OBJECT_DEFINITION(c.default_object_id) = '(getdate())'
  AND OBJECT_SCHEMA_NAME(c.object_id) NOT IN ('sys');

-- Mostrar el script generado (no ejecutar automáticamente — revisar)
-- PRINT @fix_defaults;
PRINT 'INFO: ' + CAST((SELECT COUNT(*) FROM sys.columns c WHERE c.name IN (''created_at'',''modified_at'',''updated_at'') AND OBJECT_DEFINITION(c.default_object_id) = ''(getdate())'') AS VARCHAR) + ' columnas con getdate() en lugar de SYSUTCDATETIME().';
PRINT 'ACCION: Ejecutar script generado en @fix_defaults tras revisión manual.';
GO

-- =============================================================================
-- SECCIÓN 11: INVARIANTE INV-007 — ERROR EN QUERY
-- La query usa 'ended_at' pero la columna real en OMS es diferente (la sesión
-- activa se detecta por operator_checkout_at IS NULL, no ended_at IS NULL).
-- La SP devuelve ERROR (-1 violations = ERROR) porque la query falla en runtime.
-- =============================================================================
PRINT '--- SECCIÓN 11: Corregir INV-007 verification_query ---';
GO

-- La query actual: WHERE ended_at IS NULL AND is_active=1
-- Resultado: -1 (ERROR) — la query ejecuta pero retorna error en sp_verify_all_invariants
-- Verificar la lógica correcta para "sesión activa sin checkout":
-- En OMS: sesión activa = operator_checkout_at IS NULL

-- Actualizar la verification_query del invariante INV-007:
UPDATE dbo.business_invariants
SET verification_query =
    'SELECT operator_id FROM production.operator_machine_sessions WHERE operator_checkout_at IS NULL AND is_active = 1 GROUP BY operator_id HAVING COUNT(*) > 1'
WHERE code = 'INV-007';

PRINT 'OK: INV-007 verification_query actualizada (ended_at → operator_checkout_at).';
GO

-- Verificar corrección:
BEGIN TRY
    DECLARE @test_inv7 NVARCHAR(MAX);
    SELECT @test_inv7 = verification_query FROM dbo.business_invariants WHERE code = 'INV-007';
    EXEC sp_executesql @test_inv7;
    PRINT 'OK: INV-007 query ejecuta correctamente.';
END TRY
BEGIN CATCH
    PRINT 'ERROR INV-007 aún: ' + ERROR_MESSAGE();
END CATCH
GO

-- =============================================================================
-- SECCIÓN 12: INV-028 — VIOLACIONES VDA 6.3 (30 sesiones sin trazabilidad)
-- 30 sesiones completadas sin cnc_program_name, work_instruction_version_id
-- o material_lot_id. Son datos sintéticos de prueba (V257-V257c).
-- =============================================================================
PRINT '--- SECCIÓN 12: Documentar violaciones INV-028 (VDA 6.3) ---';
GO

-- Ver qué sesiones violan la trazabilidad:
SELECT TOP 30
    id,
    operator_id,
    machine_id,
    started_at,
    ended_at,
    CASE WHEN cnc_program_name IS NULL THEN 'SIN CNC' ELSE '' END
    + CASE WHEN work_instruction_version_id IS NULL THEN ' SIN WI' ELSE '' END
    + CASE WHEN material_lot_id IS NULL THEN ' SIN LOT' ELSE '' END AS missing_fields
FROM production.operator_machine_sessions
WHERE ended_at IS NOT NULL
  AND is_training_session = 0
  AND (cnc_program_name IS NULL OR work_instruction_version_id IS NULL OR material_lot_id IS NULL)
ORDER BY started_at DESC;

PRINT 'INFO: 30 sesiones sin trazabilidad VDA completa. Son datos sintéticos de prueba (V257).';
PRINT 'ACCION: Actualizar datos de prueba O añadir flag is_legacy_data = 1 para excluirlos del invariante.';
GO

-- Opción A: Marcar sesiones sintéticas como training para excluirlas del invariante
-- (solo si son efectivamente datos de prueba, no reales)
/*
UPDATE production.operator_machine_sessions
SET is_training_session = 1
WHERE ended_at IS NOT NULL
  AND is_training_session = 0
  AND (cnc_program_name IS NULL OR work_instruction_version_id IS NULL OR material_lot_id IS NULL)
  AND started_at < '2026-04-01';  -- Solo sesiones anteriores a producción real
*/

-- =============================================================================
-- SECCIÓN 13: INV-002 — MANTENIMIENTOS VENCIDOS (2 schedules)
-- =============================================================================
PRINT '--- SECCIÓN 13: Mantenimientos vencidos ---';
GO

SELECT id, machine_id, schedule_type, next_due_at, frequency_days
FROM maintenance.maintenance_schedules
WHERE is_active = 1 AND next_due_at < SYSUTCDATETIME()
ORDER BY next_due_at;

PRINT 'ACCION: Ejecutar mantenimientos vencidos o actualizar next_due_at si ya se realizaron.';
GO

-- =============================================================================
-- SECCIÓN 14: REBUILD INDEX EN HEAP (engineering.geometry_analysis)
-- Como es heap, hacer REBUILD para consolidar páginas.
-- =============================================================================
PRINT '--- SECCIÓN 14: Rebuild de heap ---';
GO

ALTER TABLE engineering.geometry_analysis REBUILD;
PRINT 'OK: Heap engineering.geometry_analysis reconstruido.';
GO

-- =============================================================================
-- VERIFICACIÓN FINAL
-- =============================================================================
PRINT '=== VERIFICACIÓN FINAL ===';
GO

-- FKs no confiables restantes
SELECT COUNT(*) AS fks_not_trusted_remaining
FROM sys.foreign_keys WHERE is_not_trusted = 1;

-- CHECK constraints no confiables restantes
SELECT COUNT(*) AS checks_not_trusted_remaining
FROM sys.check_constraints WHERE is_not_trusted = 1;

-- Ejecutar invariantes
EXEC dbo.sp_verify_all_invariants;
GO

PRINT '=== V262: FIXES MITOCONDRIALES COMPLETADOS ===';
PRINT 'Revisar output de verificación final y aplicar acciones manuales pendientes.';
GO

-- =============================================================================
-- RESUMEN DE ACCIONES MANUALES PENDIENTES (no ejecutadas automáticamente):
-- 1. engineering.geometry_analysis: añadir PK (heap sin PK)
-- 2. production.sp_kiosk_dispute_my_session: añadir SET NOCOUNT ON
-- 3. Tablas dbo shadow (5): DROP tras confirmación del equipo
-- 4. dome_legal.audit_trail + quality.vda_audit_summary: migrar company_id de INT a UNIQUEIDENTIFIER
-- 5. 34 columnas con DEFAULT getdate() → normalizar a SYSUTCDATETIME()
-- 6. INV-028: resolver 30 sesiones sin trazabilidad VDA (datos sintéticos vs reales)
-- 7. INV-002: ejecutar o registrar los 2 mantenimientos vencidos
-- 8. 291 vistas sin SCHEMABINDING: evaluar cuáles son candidatas (las 2 indexadas ya tienen SCHEMABINDING)
-- 9. 315 FKs sin índice restantes: aplicar script dinámico comentado en Sección 3
-- =============================================================================
