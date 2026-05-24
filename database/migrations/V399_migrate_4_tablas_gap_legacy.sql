/*
================================================================================
  PaverOS - Migracion V399 - Migrar 4 tablas GAP legacy
================================================================================
  Numero:      V399
  Nombre:      migrate_4_tablas_gap_legacy
  Fecha:       2026-05-21
  Autores:     Opus + Concilio (Sonnet P28 audit)
  ADR:         ADR-008 cat. A (erradicacion GAPs) + ADR-013 (portabilidad)

  Contexto (Sonnet audit P28 — F:/PaverOS/docs/audits/2026-05-21_legacy_final_decisions.md):
    Las 4 tablas GAP del legacy PaverBD_legacy.caja16_maint.* tienen 0 filas
    (diseno no implementado) pero son criticas para cerrar GAPs operativos:

    P0 work_order_parts        → maintenance.work_order_spare_parts (bloqueante GMAO)
    P1 work_order_cost_summary → maintenance.work_order_cost_summary (CFO)
    P2 component_recovery_log  → maintenance.component_regrind_log (IATF)
    P2 component_treatments    → engineering.component_treatment_log (IATF)

  Disenadas con:
    - PK uniqueidentifier NEWSEQUENTIALID DEFAULT
    - FKs reales a tablas PaverOS (no a legacy)
    - CHECK constraints en quantities/costes (>=0, ADR-008 INV-021)
    - Audit columns standard (created_at/by, modified_at/by, is_active)
    - MS_Description en tabla + cada columna (INV-DOC-100)
    - Indices basicos por FK + timestamp

  Esperado post-V399:
    - 4 tablas nuevas operativas (0 filas iniciales)
    - 64/64 invariantes mantenidos
    - INV-DOC-100 NO sube (todas documentadas)
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

BEGIN TRY
    BEGIN TRANSACTION;

    PRINT '==> V399 inicio';

    -- ════════════════════════════════════════════════════════════════════
    -- 1. maintenance.work_order_spare_parts (P0 bloqueante GMAO)
    -- ════════════════════════════════════════════════════════════════════
    IF OBJECT_ID('maintenance.work_order_spare_parts','U') IS NULL
    BEGIN
        CREATE TABLE maintenance.work_order_spare_parts (
            id                      UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID() PRIMARY KEY,
            work_order_id           UNIQUEIDENTIFIER NOT NULL,
            component_instance_id   UNIQUEIDENTIFIER NOT NULL,
            quantity                DECIMAL(18,4)    NOT NULL CONSTRAINT CK_wosp_quantity_nonneg CHECK (quantity >= 0),
            imputed_cost_eur        DECIMAL(18,4)    NOT NULL DEFAULT 0 CONSTRAINT CK_wosp_imputed_cost_nonneg CHECK (imputed_cost_eur >= 0),
            unit_cost_at_install    DECIMAL(18,4)    NULL CONSTRAINT CK_wosp_unit_cost_nonneg CHECK (unit_cost_at_install IS NULL OR unit_cost_at_install >= 0),
            currency_code           CHAR(3)          NOT NULL DEFAULT 'EUR',
            installed_at_utc        DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
            installed_by            UNIQUEIDENTIFIER NULL,
            notes                   NVARCHAR(600)    NULL,
            created_at              DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
            created_by              UNIQUEIDENTIFIER NULL,
            modified_at             DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
            modified_by             UNIQUEIDENTIFIER NULL,
            is_active               BIT              NOT NULL DEFAULT 1,
            company_id              UNIQUEIDENTIFIER NULL,
            row_version             ROWVERSION       NOT NULL,
            CONSTRAINT FK_wosp_work_order FOREIGN KEY (work_order_id) REFERENCES maintenance.work_orders(id),
            CONSTRAINT FK_wosp_component_instance FOREIGN KEY (component_instance_id) REFERENCES engineering.component_instances(id)
        );

        CREATE INDEX IX_wosp_work_order ON maintenance.work_order_spare_parts(work_order_id) WHERE is_active = 1;
        CREATE INDEX IX_wosp_component_instance ON maintenance.work_order_spare_parts(component_instance_id) WHERE is_active = 1;
        CREATE INDEX IX_wosp_installed_at ON maintenance.work_order_spare_parts(installed_at_utc DESC) WHERE is_active = 1;

        EXEC sys.sp_addextendedproperty
            @name = N'MS_Description',
            @value = N'Spare parts imputadas en ordenes de trabajo de mantenimiento. Migrado de caja16_maint.work_order_parts legacy. Cierre GAP GMAO P0 (Sonnet audit P28). Cada fila vincula un componente instalado (instance_id) a la OT, con cantidad, coste imputado y trazabilidad. Base para cierre economico de OT y reporte CFO.',
            @level0type = N'SCHEMA', @level0name = N'maintenance',
            @level1type = N'TABLE',  @level1name = N'work_order_spare_parts';

        PRINT '   [OK] CREATE maintenance.work_order_spare_parts';
    END
    ELSE PRINT '   [SKIP] maintenance.work_order_spare_parts ya existe';

    -- ════════════════════════════════════════════════════════════════════
    -- 2. maintenance.work_order_cost_summary (P1 CFO)
    -- ════════════════════════════════════════════════════════════════════
    IF OBJECT_ID('maintenance.work_order_cost_summary','U') IS NULL
    BEGIN
        CREATE TABLE maintenance.work_order_cost_summary (
            id                      UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID() PRIMARY KEY,
            work_order_id           UNIQUEIDENTIFIER NOT NULL UNIQUE,  -- 1:1 con OT
            total_components_cost   DECIMAL(18,4)    NOT NULL DEFAULT 0 CONSTRAINT CK_wocs_components_nonneg CHECK (total_components_cost >= 0),
            total_labor_cost        DECIMAL(18,4)    NOT NULL DEFAULT 0 CONSTRAINT CK_wocs_labor_nonneg CHECK (total_labor_cost >= 0),
            total_subcontract_cost  DECIMAL(18,4)    NOT NULL DEFAULT 0 CONSTRAINT CK_wocs_subcontract_nonneg CHECK (total_subcontract_cost >= 0),
            total_cost              DECIMAL(18,4)    NOT NULL DEFAULT 0 CONSTRAINT CK_wocs_total_nonneg CHECK (total_cost >= 0),
            currency_code           CHAR(3)          NOT NULL DEFAULT 'EUR',
            last_calculated_at      DATETIME2        NULL,
            calculation_status      VARCHAR(20)      NOT NULL DEFAULT 'pending' CONSTRAINT CK_wocs_status CHECK (calculation_status IN ('pending','calculated','closed','rejected')),
            created_at              DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
            modified_at             DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
            modified_by             UNIQUEIDENTIFIER NULL,
            is_active               BIT              NOT NULL DEFAULT 1,
            company_id              UNIQUEIDENTIFIER NULL,
            row_version             ROWVERSION       NOT NULL,
            CONSTRAINT FK_wocs_work_order FOREIGN KEY (work_order_id) REFERENCES maintenance.work_orders(id)
        );

        CREATE INDEX IX_wocs_status ON maintenance.work_order_cost_summary(calculation_status) WHERE is_active = 1;
        CREATE INDEX IX_wocs_last_calc ON maintenance.work_order_cost_summary(last_calculated_at DESC) WHERE is_active = 1;

        EXEC sys.sp_addextendedproperty
            @name = N'MS_Description',
            @value = N'Resumen de costes por orden de trabajo (1:1 con maintenance.work_orders). Suma denormalizada de componentes + mano de obra + subcontratacion + total. Migrado de caja16_maint.work_order_cost_summary legacy. Cierre GAP P1 CFO (Sonnet audit P28). Recalculado on-demand al cierre OT.',
            @level0type = N'SCHEMA', @level0name = N'maintenance',
            @level1type = N'TABLE',  @level1name = N'work_order_cost_summary';

        PRINT '   [OK] CREATE maintenance.work_order_cost_summary';
    END
    ELSE PRINT '   [SKIP] maintenance.work_order_cost_summary ya existe';

    -- ════════════════════════════════════════════════════════════════════
    -- 3. maintenance.component_regrind_log (P2 IATF)
    -- ════════════════════════════════════════════════════════════════════
    IF OBJECT_ID('maintenance.component_regrind_log','U') IS NULL
    BEGIN
        CREATE TABLE maintenance.component_regrind_log (
            id                          UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID() PRIMARY KEY,
            component_instance_id       UNIQUEIDENTIFIER NOT NULL,
            work_order_id               UNIQUEIDENTIFIER NULL,
            regrind_type                VARCHAR(50)      NOT NULL,
            regrind_number              SMALLINT         NOT NULL CONSTRAINT CK_crl_regrind_num_nonneg CHECK (regrind_number >= 0),
            material_removed_mm         DECIMAL(8,3)     NULL CONSTRAINT CK_crl_removed_nonneg CHECK (material_removed_mm IS NULL OR material_removed_mm >= 0),
            remaining_life_mm           DECIMAL(8,3)     NULL CONSTRAINT CK_crl_remaining_nonneg CHECK (remaining_life_mm IS NULL OR remaining_life_mm >= 0),
            strokes_at_regrind          BIGINT           NULL CONSTRAINT CK_crl_strokes_nonneg CHECK (strokes_at_regrind IS NULL OR strokes_at_regrind >= 0),
            performed_by                UNIQUEIDENTIFIER NOT NULL,
            performed_at                DATETIME2        NOT NULL,
            cost_eur                    DECIMAL(18,4)    NULL CONSTRAINT CK_crl_cost_nonneg CHECK (cost_eur IS NULL OR cost_eur >= 0),
            notes                       NVARCHAR(1000)   NULL,
            created_at                  DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
            created_by                  UNIQUEIDENTIFIER NULL,
            modified_at                 DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
            is_active                   BIT              NOT NULL DEFAULT 1,
            company_id                  UNIQUEIDENTIFIER NULL,
            row_version                 ROWVERSION       NOT NULL,
            CONSTRAINT FK_crl_component_instance FOREIGN KEY (component_instance_id) REFERENCES engineering.component_instances(id),
            CONSTRAINT FK_crl_work_order FOREIGN KEY (work_order_id) REFERENCES maintenance.work_orders(id)
        );

        CREATE INDEX IX_crl_component_instance ON maintenance.component_regrind_log(component_instance_id, regrind_number DESC) WHERE is_active = 1;
        CREATE INDEX IX_crl_performed_at ON maintenance.component_regrind_log(performed_at DESC) WHERE is_active = 1;
        CREATE INDEX IX_crl_work_order ON maintenance.component_regrind_log(work_order_id) WHERE is_active = 1 AND work_order_id IS NOT NULL;

        EXEC sys.sp_addextendedproperty
            @name = N'MS_Description',
            @value = N'Historial de rectificados/recuperaciones por instancia de componente. Migrado de caja16_maint.component_recovery_log legacy. Requisito IATF 16949 trazabilidad. Cada fila registra: tipo regrind, material removido, vida util restante, golpes acumulados, operario, coste. Base para fin-de-vida util (minimum_safe_length_mm).',
            @level0type = N'SCHEMA', @level0name = N'maintenance',
            @level1type = N'TABLE',  @level1name = N'component_regrind_log';

        PRINT '   [OK] CREATE maintenance.component_regrind_log';
    END
    ELSE PRINT '   [SKIP] maintenance.component_regrind_log ya existe';

    -- ════════════════════════════════════════════════════════════════════
    -- 4. engineering.component_treatment_log (P2 IATF)
    -- ════════════════════════════════════════════════════════════════════
    IF OBJECT_ID('engineering.component_treatment_log','U') IS NULL
    BEGIN
        CREATE TABLE engineering.component_treatment_log (
            id                          UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID() PRIMARY KEY,
            component_instance_id       UNIQUEIDENTIFIER NOT NULL,
            treatment_type              VARCHAR(50)      NOT NULL,
            treatment_date              DATETIME2        NOT NULL,
            supplier                    NVARCHAR(400)    NULL,
            hardness_hrc                DECIMAL(5,1)     NULL CONSTRAINT CK_ctl_hardness_range CHECK (hardness_hrc IS NULL OR (hardness_hrc >= 0 AND hardness_hrc <= 100)),
            coating_thickness_um        DECIMAL(8,3)     NULL CONSTRAINT CK_ctl_coating_nonneg CHECK (coating_thickness_um IS NULL OR coating_thickness_um >= 0),
            certificate_ref             VARCHAR(100)     NULL,
            cost_eur                    DECIMAL(18,4)    NULL CONSTRAINT CK_ctl_cost_nonneg CHECK (cost_eur IS NULL OR cost_eur >= 0),
            notes                       NVARCHAR(1000)   NULL,
            created_at                  DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
            created_by                  UNIQUEIDENTIFIER NOT NULL,
            modified_at                 DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
            modified_by                 UNIQUEIDENTIFIER NULL,
            is_active                   BIT              NOT NULL DEFAULT 1,
            company_id                  UNIQUEIDENTIFIER NULL,
            row_version                 ROWVERSION       NOT NULL,
            CONSTRAINT FK_ctl_component_instance FOREIGN KEY (component_instance_id) REFERENCES engineering.component_instances(id)
        );

        CREATE INDEX IX_ctl_component_instance ON engineering.component_treatment_log(component_instance_id, treatment_date DESC) WHERE is_active = 1;
        CREATE INDEX IX_ctl_treatment_date ON engineering.component_treatment_log(treatment_date DESC) WHERE is_active = 1;

        EXEC sys.sp_addextendedproperty
            @name = N'MS_Description',
            @value = N'Historial de tratamientos termicos/superficiales aplicados a instancias de componentes (templado, nitruracion, PVD, etc.). Migrado de caja16_maint.component_treatments legacy. Requisito IATF 16949 trazabilidad. Cada fila vincula tratamiento + proveedor + dureza HRC + grosor recubrimiento + certificado calidad.',
            @level0type = N'SCHEMA', @level0name = N'engineering',
            @level1type = N'TABLE',  @level1name = N'component_treatment_log';

        PRINT '   [OK] CREATE engineering.component_treatment_log';
    END
    ELSE PRINT '   [SKIP] engineering.component_treatment_log ya existe';

    -- ════════════════════════════════════════════════════════════════════
    -- 5. Documentar columnas de las 4 tablas (INV-DOC-100)
    --     Usar columnas estandar — descripciones por patron
    -- ════════════════════════════════════════════════════════════════════
    DECLARE @col_count INT = 0;
    DECLARE @schema SYSNAME, @table SYSNAME, @col SYSNAME, @desc NVARCHAR(2000);

    DECLARE col_cur CURSOR LOCAL FAST_FORWARD FOR
    SELECT
        s.name, t.name, c.name,
        CASE c.name
            WHEN 'id'                       THEN N'Identificador unico (PK uniqueidentifier).'
            WHEN 'work_order_id'            THEN N'FK a maintenance.work_orders.'
            WHEN 'component_instance_id'    THEN N'FK a engineering.component_instances.'
            WHEN 'quantity'                 THEN N'Cantidad imputada. CHECK >= 0.'
            WHEN 'imputed_cost_eur'         THEN N'Coste imputado en EUR. CHECK >= 0.'
            WHEN 'unit_cost_at_install'     THEN N'Coste unitario en el momento de la instalacion (snapshot).'
            WHEN 'currency_code'            THEN N'Codigo moneda ISO 4217 (EUR por defecto).'
            WHEN 'installed_at_utc'         THEN N'Timestamp UTC de instalacion.'
            WHEN 'installed_by'             THEN N'Staff que instalo (FK box00_adn.staff.id).'
            WHEN 'notes'                    THEN N'Notas justificativas.'
            WHEN 'total_components_cost'    THEN N'Suma costes componentes imputados en la OT.'
            WHEN 'total_labor_cost'         THEN N'Suma costes mano de obra.'
            WHEN 'total_subcontract_cost'   THEN N'Suma costes subcontratacion.'
            WHEN 'total_cost'               THEN N'Total = components + labor + subcontract.'
            WHEN 'last_calculated_at'       THEN N'Ultimo timestamp UTC de recalculo del total.'
            WHEN 'calculation_status'       THEN N'pending/calculated/closed/rejected.'
            WHEN 'regrind_type'             THEN N'Tipo de rectificado/recuperacion (Zero-Typing).'
            WHEN 'regrind_number'           THEN N'Numero secuencial del rectificado en la vida del componente.'
            WHEN 'material_removed_mm'      THEN N'Material removido en mm en esta operacion.'
            WHEN 'remaining_life_mm'        THEN N'Vida util restante en mm tras la operacion.'
            WHEN 'strokes_at_regrind'       THEN N'Golpes acumulados del componente al momento del regrind.'
            WHEN 'performed_by'             THEN N'Staff que ejecuto el regrind/tratamiento.'
            WHEN 'performed_at'             THEN N'Timestamp UTC de ejecucion.'
            WHEN 'cost_eur'                 THEN N'Coste de la operacion en EUR.'
            WHEN 'treatment_type'           THEN N'Tipo de tratamiento (templado/nitruracion/PVD/...).'
            WHEN 'treatment_date'           THEN N'Fecha de aplicacion del tratamiento.'
            WHEN 'supplier'                 THEN N'Proveedor que realizo el tratamiento (externo).'
            WHEN 'hardness_hrc'             THEN N'Dureza Rockwell C tras tratamiento. CHECK 0-100.'
            WHEN 'coating_thickness_um'     THEN N'Grosor recubrimiento en micras.'
            WHEN 'certificate_ref'          THEN N'Referencia certificado calidad (IATF).'
            WHEN 'created_at'               THEN N'Timestamp UTC de creacion.'
            WHEN 'created_by'               THEN N'Staff que creo el registro.'
            WHEN 'modified_at'              THEN N'Timestamp UTC de ultima modificacion.'
            WHEN 'modified_by'              THEN N'Staff que modifico por ultima vez.'
            WHEN 'is_active'                THEN N'Soft-delete flag.'
            WHEN 'company_id'               THEN N'FK box00_adn.companies. RLS multi-empresa.'
            WHEN 'row_version'              THEN N'Optimistic locking token (V398b ADR-010 V3).'
            ELSE N'(no documentada por patron)'
        END
    FROM sys.columns c
    JOIN sys.tables  t ON c.object_id = t.object_id
    JOIN sys.schemas s ON t.schema_id = s.schema_id
    WHERE t.name IN ('work_order_spare_parts','work_order_cost_summary','component_regrind_log','component_treatment_log')
      AND s.name IN ('maintenance','engineering')
      AND NOT EXISTS (
          SELECT 1 FROM sys.extended_properties ep
          WHERE ep.major_id = c.object_id AND ep.minor_id = c.column_id AND ep.name = 'MS_Description'
      );

    OPEN col_cur;
    FETCH NEXT FROM col_cur INTO @schema, @table, @col, @desc;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        IF @desc <> N'(no documentada por patron)'
        BEGIN
            EXEC sys.sp_addextendedproperty
                @name = N'MS_Description', @value = @desc,
                @level0type = N'SCHEMA', @level0name = @schema,
                @level1type = N'TABLE',  @level1name = @table,
                @level2type = N'COLUMN', @level2name = @col;
            SET @col_count = @col_count + 1;
        END
        FETCH NEXT FROM col_cur INTO @schema, @table, @col, @desc;
    END
    CLOSE col_cur; DEALLOCATE col_cur;
    PRINT '   [OK] Columnas documentadas: ' + CAST(@col_count AS VARCHAR(5));

    -- Registrar V399
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE script_name LIKE 'V399%')
    BEGIN
        INSERT INTO dbo.migration_history
            (version, script_name, applied_by, applied_at, success, checksum)
        VALUES
            ('399',
             'V399_migrate_4_tablas_gap_legacy.sql',
             SYSTEM_USER,
             SYSDATETIME(),
             1,
             CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', 'V399_2026-05-21'), 2));
        PRINT '   [OK] Registrada en migration_history';
    END

    COMMIT TRANSACTION;
    PRINT '';
    PRINT '==> V399 COMPLETADA — 4 tablas GAP migradas';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '';
    PRINT '==> V399 FALLIDA. Error: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO

PRINT '';
PRINT '==> Smoke invariantes:';
EXEC dbo.sp_check_all_invariants;
GO
