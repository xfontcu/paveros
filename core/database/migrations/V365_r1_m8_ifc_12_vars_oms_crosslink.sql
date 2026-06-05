-- =============================================================================
-- V365: R1 IFC 12 variables + M8 cruce fatigue_records ↔ OMS
-- =============================================================================
-- Autor: Opus + equipo (sesion 2026-05-12)
--
-- R1 (Regresion V26 - Exp.42 Industria 5.0): IFC tenia 12 vars en V26.
-- Hoy tiene 9: cognitive_load, physical_load, hours_worked, consecutive_days,
-- ambient_noise_db, ambient_temp_c, hydration_level, commute_distance_km,
-- risk_level. Faltan: ambient_lux, ambient_co2_ppm, ambient_vibration_ms2.
--
-- M8 (Exp.42): cruzar IFC con sesiones OMS para correlacionar fatiga con
-- rendimiento productivo. Añadir oms_session_id UNIQUEIDENTIFIER NULL FK.
--
-- INV-050 verifica que fatigue_records tiene las 3 vars + FK trusted.
-- =============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'365')
BEGIN
    PRINT 'V365 ya aplicada. Saltando.';
    SET NOEXEC ON;
END
GO

-- (1) Añadir 3 vars ambient
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('rrhh.fatigue_records') AND name='ambient_lux')
    ALTER TABLE rrhh.fatigue_records ADD ambient_lux DECIMAL(8,1) NULL;
GO
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('rrhh.fatigue_records') AND name='ambient_co2_ppm')
    ALTER TABLE rrhh.fatigue_records ADD ambient_co2_ppm INT NULL;
GO
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('rrhh.fatigue_records') AND name='ambient_vibration_ms2')
    ALTER TABLE rrhh.fatigue_records ADD ambient_vibration_ms2 DECIMAL(6,3) NULL;
GO

-- CHECKs: rangos físicos razonables
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name='CK_fr_ambient_lux' AND parent_object_id=OBJECT_ID('rrhh.fatigue_records'))
    ALTER TABLE rrhh.fatigue_records WITH CHECK
        ADD CONSTRAINT CK_fr_ambient_lux
        CHECK (ambient_lux IS NULL OR (ambient_lux >= 0 AND ambient_lux <= 100000));
GO
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name='CK_fr_ambient_co2' AND parent_object_id=OBJECT_ID('rrhh.fatigue_records'))
    ALTER TABLE rrhh.fatigue_records WITH CHECK
        ADD CONSTRAINT CK_fr_ambient_co2
        CHECK (ambient_co2_ppm IS NULL OR (ambient_co2_ppm >= 0 AND ambient_co2_ppm <= 50000));
GO
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name='CK_fr_ambient_vibration' AND parent_object_id=OBJECT_ID('rrhh.fatigue_records'))
    ALTER TABLE rrhh.fatigue_records WITH CHECK
        ADD CONSTRAINT CK_fr_ambient_vibration
        CHECK (ambient_vibration_ms2 IS NULL OR (ambient_vibration_ms2 >= 0 AND ambient_vibration_ms2 <= 50));
GO

-- (2) FK oms_session_id
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('rrhh.fatigue_records') AND name='oms_session_id')
    ALTER TABLE rrhh.fatigue_records ADD oms_session_id UNIQUEIDENTIFIER NULL;
GO
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name='FK_fatigue_oms_session')
    ALTER TABLE rrhh.fatigue_records WITH CHECK
        ADD CONSTRAINT FK_fatigue_oms_session
        FOREIGN KEY (oms_session_id) REFERENCES production.operator_machine_sessions(id);
GO

PRINT 'R1+M8: 3 vars ambient + oms_session_id FK creadas en fatigue_records.';
GO

-- (3) MS_Description
DECLARE @docs TABLE (col SYSNAME, descr NVARCHAR(MAX));
INSERT INTO @docs VALUES
('ambient_lux',             N'Luminosidad ambiental del puesto en lux. Variable IFC 10 de las 12 originales V26 (Exp.42 Industria 5.0). Rango fisico 0-100000.'),
('ambient_co2_ppm',          N'CO2 ambiental en ppm. Variable IFC 11 de las 12 V26. Indicador de ventilacion del puesto. Rango 0-50000.'),
('ambient_vibration_ms2',    N'Vibracion ambiental del puesto en m/s2. Variable IFC 12 de las 12 V26. Cumplimiento ISO 2631. Rango 0-50.'),
('oms_session_id',           N'GAP-M8: FK opcional a production.operator_machine_sessions para correlacionar fatiga con rendimiento productivo (Exp.42 Sinergia hombre-maquina).');

DECLARE @col SYSNAME, @descr NVARCHAR(MAX);
DECLARE c CURSOR LOCAL FAST_FORWARD FOR SELECT col, descr FROM @docs;
OPEN c; FETCH NEXT FROM c INTO @col, @descr;
WHILE @@FETCH_STATUS = 0
BEGIN
    IF NOT EXISTS (SELECT 1 FROM sys.extended_properties
                   WHERE major_id=OBJECT_ID('rrhh.fatigue_records')
                     AND minor_id=COLUMNPROPERTY(OBJECT_ID('rrhh.fatigue_records'), @col, 'ColumnId')
                     AND name='MS_Description')
    BEGIN
        DECLARE @sv SQL_VARIANT = CAST(@descr AS NVARCHAR(3750));
        EXEC sys.sp_addextendedproperty
            @name=N'MS_Description', @value=@sv,
            @level0type=N'SCHEMA', @level0name=N'rrhh',
            @level1type=N'TABLE',  @level1name=N'fatigue_records',
            @level2type=N'COLUMN', @level2name=@col;
    END
    FETCH NEXT FROM c INTO @col, @descr;
END
CLOSE c; DEALLOCATE c;
PRINT 'MS_Description añadida.';
GO

-- (4) INV-050
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-050')
    INSERT INTO dbo.business_invariants (code, name, description, category, ers_section, biblia_reference, enforcement_mechanism, verification_query, violation_severity, is_active)
    VALUES (N'INV-050', N'IFC fatigue_records 12 variables completas + OMS cross-link',
            N'rrhh.fatigue_records debe tener las 12 variables IFC originales V26 (cognitive_load, physical_load, hours_worked, consecutive_days, ambient_noise_db, ambient_temp_c, hydration_level, commute_distance_km, ambient_lux, ambient_co2_ppm, ambient_vibration_ms2) y FK oms_session_id trusted. Cierra Regresion R1 + GAP-M8 (Exp.42 Industria 5.0).',
            N'compliance', N'GAP-M8 / R1', N'Concilio 45 expertos / V26 IFC 12 vars', N'columnas + FK trusted',
            N'SELECT (12 - (SELECT COUNT(*) FROM sys.columns WHERE object_id=OBJECT_ID(''rrhh.fatigue_records'') AND name IN (''cognitive_load'',''physical_load'',''hours_worked'',''consecutive_days'',''ambient_noise_db'',''ambient_temp_c'',''hydration_level'',''commute_distance_km'',''ambient_lux'',''ambient_co2_ppm'',''ambient_vibration_ms2'',''oms_session_id''))) + (CASE WHEN EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name=''FK_fatigue_oms_session'' AND is_not_trusted=0) THEN 0 ELSE 1 END)',
            N'medium', 1);
GO

PRINT 'INV-050 creado y activo.';
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = N'365')
BEGIN
    INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, error_message, created_at, created_by, modified_at, modified_by)
    VALUES (N'365', N'V365_r1_m8_ifc_12_vars_oms_crosslink.sql', N'SHA256_V365_R1_M8',
            SUSER_SNAME(), SYSUTCDATETIME(), 1, NULL,
            SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
    PRINT 'V365 OK: IFC 12 vars + OMS cross-link, INV-050 activo.';
END
GO

SET NOEXEC OFF;
GO
