-- V276: 5 invariantes auto-verificables (INV-031..INV-035)
-- Convierte politicas decorativas en checks SQL reales que sp_verify_all_invariants
-- consume. Cada query devuelve N violaciones; 0 = OK.
-- Cierra obsesion #1 (Arquitecto Datos): integridad demostrada por query, no por fe.

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V276: Invariantes auto-verificables INV-031..INV-035 ===';
GO

-- INV-031: FKs trusted al 100% (is_not_trusted = 0)
EXEC dbo.sp_upsert_invariant
    @code              = 'INV-031',
    @name              = N'Foreign Keys 100% trusted',
    @description       = N'Toda FK debe estar verificada por el motor (is_not_trusted=0). Si una FK queda WITH NOCHECK tras un import o reload, el optimizador no puede usarla para eliminar joins ni garantizar integridad referencial.',
    @category          = 'arquitectura',
    @ers_section       = 'ERS-2.3',
    @biblia_reference  = N'Biblia Arquitecto Datos cap.4 - referential integrity',
    @enforcement_mechanism = N'ALTER TABLE ... WITH CHECK CHECK CONSTRAINT <fk>',
    @verification_query    = N'SELECT COUNT(*) FROM sys.foreign_keys WHERE is_not_trusted = 1',
    @violation_severity = 'high';

-- INV-032: CHECK constraints trusted al 100%
EXEC dbo.sp_upsert_invariant
    @code              = 'INV-032',
    @name              = N'CHECK constraints 100% trusted',
    @description       = N'Todo CHECK constraint debe estar verificado (is_not_trusted=0). Igual que FKs, un CHECK NOCHECK no se usa para query simplification ni para garantizar el invariante de dominio.',
    @category          = 'arquitectura',
    @ers_section       = 'ERS-2.3',
    @biblia_reference  = N'Biblia Arquitecto Datos cap.4 - domain constraints',
    @enforcement_mechanism = N'ALTER TABLE ... WITH CHECK CHECK CONSTRAINT <ck>',
    @verification_query    = N'SELECT COUNT(*) FROM sys.check_constraints WHERE is_not_trusted = 1',
    @violation_severity = 'high';

-- INV-033: company_id debe ser UNIQUEIDENTIFIER en schemas productivos (post V263)
-- Migracion completada en V263; cualquier regresion (DBA crea col INT) debe alertar.
EXEC dbo.sp_upsert_invariant
    @code              = 'INV-033',
    @name              = N'company_id UNIQUEIDENTIFIER en schemas productivos',
    @description       = N'Tras V263 todas las columnas company_id en schemas productivos deben ser UNIQUEIDENTIFIER (no INT). Una regresion a INT rompe el modelo multi-tenant canonico de MDM (V267).',
    @category          = 'arquitectura',
    @ers_section       = 'ERS-3.1',
    @biblia_reference  = N'Biblia MDM - companies_canonical',
    @enforcement_mechanism = N'Migracion V263 + revision PR',
    @verification_query    = N'SELECT COUNT(*) FROM sys.columns c JOIN sys.tables t ON t.object_id=c.object_id JOIN sys.schemas s ON s.schema_id=t.schema_id JOIN sys.types ty ON c.user_type_id=ty.user_type_id WHERE c.name=''company_id'' AND ty.name=''int'' AND s.name IN (''production'',''maintenance'',''quality'',''inventory'',''rrhh'',''master'',''engineering'',''dome_core'',''telemetry'',''ai'',''nexus'',''dome_sentry'',''commercial'')',
    @violation_severity = 'critical';

-- INV-034: Backup verificado en los ultimos 7 dias
-- verification_query devuelve "violations": 1 si NO hay backup success reciente, 0 si si.
EXEC dbo.sp_upsert_invariant
    @code              = 'INV-034',
    @name              = N'Backup verificado en ultimos 7 dias',
    @description       = N'Politica DevOps cap.3: al menos un backup_test_log con result=success en los ultimos 7 dias. Sin verificacion reciente no podemos garantizar RTO/RPO.',
    @category          = 'operations',
    @ers_section       = 'ERS-7.2',
    @biblia_reference  = N'Biblia DevOps cap.3 - backup verification',
    @enforcement_mechanism = N'Job nocturno + dome_core.backup_test_log',
    @verification_query    = N'SELECT CASE WHEN EXISTS (SELECT 1 FROM dome_core.backup_test_log WHERE test_date > DATEADD(DAY,-7,SYSUTCDATETIME()) AND result=''success'') THEN 0 ELSE 1 END',
    @violation_severity = 'critical';

-- INV-035: Sesiones OMS activas zombies (sin heartbeat > 24h)
EXEC dbo.sp_upsert_invariant
    @code              = 'INV-035',
    @name              = N'Sin sesiones OMS zombies (>24h sin heartbeat)',
    @description       = N'Una sesion operator_machine_sessions activa (is_active=1, sin operator_checkout_at) cuyo last_heartbeat_at lleva mas de 24h sin actualizarse indica operario que olvido fichar salida o PLC desconectado. Distorsiona OEE, costes y planificacion.',
    @category          = 'operations',
    @ers_section       = 'ERS-5.4',
    @biblia_reference  = N'Biblia Operario Cesar - OMS lifecycle',
    @enforcement_mechanism = N'Job de cierre automatico + alerta supervisor',
    @verification_query    = N'SELECT COUNT(*) FROM production.operator_machine_sessions WHERE is_active=1 AND operator_checkout_at IS NULL AND last_heartbeat_at IS NOT NULL AND last_heartbeat_at < DATEADD(HOUR,-24,SYSUTCDATETIME())',
    @violation_severity = 'high';

GO

PRINT '';
PRINT 'Invariantes upsertadas. Verificando ejecucion:';
GO

-- Ejecutar las 5 nuevas para validar que parsean y devuelven entero
DECLARE @t TABLE (code VARCHAR(20), violations INT, status VARCHAR(20));
DECLARE @code VARCHAR(20), @q NVARCHAR(MAX), @v INT;

DECLARE c2 CURSOR LOCAL FAST_FORWARD FOR
    SELECT code, verification_query
    FROM dbo.business_invariants
    WHERE code IN ('INV-031','INV-032','INV-033','INV-034','INV-035')
    ORDER BY code;
OPEN c2;
FETCH NEXT FROM c2 INTO @code, @q;
WHILE @@FETCH_STATUS = 0
BEGIN
    BEGIN TRY
        DECLARE @sql NVARCHAR(MAX) = N'SET @v = (' + @q + N')';
        EXEC sp_executesql @sql, N'@v INT OUTPUT', @v = @v OUTPUT;
        INSERT INTO @t VALUES (@code, @v, CASE WHEN @v=0 THEN 'OK' ELSE 'VIOLATED' END);
    END TRY BEGIN CATCH
        INSERT INTO @t VALUES (@code, -1, 'ERROR:'+LEFT(ERROR_MESSAGE(),50));
    END CATCH
    FETCH NEXT FROM c2 INTO @code, @q;
END
CLOSE c2; DEALLOCATE c2;

SELECT * FROM @t ORDER BY code;
GO

PRINT '=== V276 COMPLETADA ===';
GO
