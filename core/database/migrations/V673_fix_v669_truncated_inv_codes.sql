-- =============================================================================
--  V673 - Fix codigos INV truncados a 20 chars por carrera V668<->V669
--
--  2026-06-02 - Sonnet Patron-5 post-aplicacion V669
--
--  Causa raiz:
--    V669 (3 INV Patron-5 medical/OEM-CNC/VISI-CONF) se ejecuto antes de
--    que V668 (fix sp_upsert_invariant @code 20->50) tomara efecto sobre
--    el procedimiento en cache. Los 3 codigos INV quedaron truncados a 20:
--      INV-MAINT-MEDICAL-AC      <- INV-MAINT-MEDICAL-ACCESS-LOG-PRESENT
--      INV-ENG-OEM-ACCESS-L      <- INV-ENG-OEM-ACCESS-LOG-PRESENT
--      INV-ENG-VISI-CONF-AC      <- INV-ENG-VISI-CONF-ACCESS-LOG-PRESENT
--
--  Fix: UPDATE in-place del codigo en dbo.business_invariants.
--       SP ya es VARCHAR(50) tras V668; columna siempre fue VARCHAR(50).
--       No re-llamamos sp_upsert_invariant para no resetear contadores
--       de monitorizacion (run_count, last_run_at, etc.).
--
--  Idempotente: UPDATE ... WHERE code = '<truncado>' es no-op tras 1a ejecucion.
--
--  Normas constitucionales:
--    - BD Perfecta: codigo canonico = fuente de verdad referenciada en docs.
--    - Cero parches: fix de raiz (UPDATE columna) + auditado migration_history.
--    - Verificar todo nunca inventar: previo SELECT confirma LEN=20 truncados.
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '-- V673 Fix codigos INV truncados (V669 carrera V668)';
PRINT '   Inicio: ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 126);
GO

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'673')
BEGIN
    PRINT '   V673 ya aplicada previamente. Saltando.';
    SET NOEXEC ON;
END
GO

-- =============================================================================
-- 1. UPDATE codigo INV maintenance medical
-- =============================================================================
IF EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-MAINT-MEDICAL-AC')
BEGIN
    UPDATE dbo.business_invariants
       SET code = 'INV-MAINT-MEDICAL-ACCESS-LOG-PRESENT'
     WHERE code = 'INV-MAINT-MEDICAL-AC';
    PRINT '   [OK] INV-MAINT-MEDICAL-AC renombrada -> INV-MAINT-MEDICAL-ACCESS-LOG-PRESENT.';
END
ELSE
    PRINT '   [SKIP] INV-MAINT-MEDICAL-AC no existe (ya renombrada o ausente).';
GO

-- =============================================================================
-- 2. UPDATE codigo INV engineering OEM CNC
-- =============================================================================
IF EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-ENG-OEM-ACCESS-L')
BEGIN
    UPDATE dbo.business_invariants
       SET code = 'INV-ENG-OEM-ACCESS-LOG-PRESENT'
     WHERE code = 'INV-ENG-OEM-ACCESS-L';
    PRINT '   [OK] INV-ENG-OEM-ACCESS-L renombrada -> INV-ENG-OEM-ACCESS-LOG-PRESENT.';
END
ELSE
    PRINT '   [SKIP] INV-ENG-OEM-ACCESS-L no existe (ya renombrada o ausente).';
GO

-- =============================================================================
-- 3. UPDATE codigo INV engineering VISI confidencial
-- =============================================================================
IF EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-ENG-VISI-CONF-AC')
BEGIN
    UPDATE dbo.business_invariants
       SET code = 'INV-ENG-VISI-CONF-ACCESS-LOG-PRESENT'
     WHERE code = 'INV-ENG-VISI-CONF-AC';
    PRINT '   [OK] INV-ENG-VISI-CONF-AC renombrada -> INV-ENG-VISI-CONF-ACCESS-LOG-PRESENT.';
END
ELSE
    PRINT '   [SKIP] INV-ENG-VISI-CONF-AC no existe (ya renombrada o ausente).';
GO

-- =============================================================================
-- 4. Verificacion post-fix
-- =============================================================================
DECLARE @missing INT = (
    SELECT COUNT(*)
    FROM (VALUES
        ('INV-MAINT-MEDICAL-ACCESS-LOG-PRESENT'),
        ('INV-ENG-OEM-ACCESS-LOG-PRESENT'),
        ('INV-ENG-VISI-CONF-ACCESS-LOG-PRESENT')
    ) v(c)
    WHERE NOT EXISTS (
        SELECT 1 FROM dbo.business_invariants bi WHERE bi.code = v.c
    )
);
IF @missing > 0
BEGIN
    DECLARE @err NVARCHAR(200) = N'V673 FAILED: ' + CAST(@missing AS NVARCHAR(10))
        + N' INV canonicas faltan tras fix. Revisar manualmente.';
    THROW 50673, @err, 1;
END
PRINT '   [OK] 3/3 INV canonicas presentes tras V673.';
GO

-- =============================================================================
-- 5. migration_history
-- =============================================================================
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '673')
BEGIN
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success,
         created_at, created_by, modified_at, modified_by)
    VALUES
        ('673', 'V673_fix_v669_truncated_inv_codes.sql', '__V673_AUTO__',
         SUSER_SNAME(), SYSUTCDATETIME(), 1,
         SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
    PRINT '   [OK] migration_history V673 insertada.';
END
ELSE
    PRINT '   [SKIP] migration_history V673 ya existe.';
GO

SET NOEXEC OFF;
GO

PRINT '-- V673 DONE - 3 codigos INV restaurados a forma canonica';
GO
