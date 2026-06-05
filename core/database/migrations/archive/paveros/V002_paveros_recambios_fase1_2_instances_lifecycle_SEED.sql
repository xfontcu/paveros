/*
================================================================================
  PaverOS — Migración V002 (Sprint 1.2) — SEED (Datos demo / staging)
================================================================================
  Número:      V002 SEED
  Nombre:      paveros_recambios_fase1_2_instances_lifecycle_SEED
  Fecha:       2026-05-17
  Autores:     Opus (definición datos demo) + Sonnet (implementación SQL)
  ADR:         ADR-004-paveros-recambios-fundacional
  Prerequisito: V001 UP + V001 SEED + V002 UP ejecutados correctamente

  Propósito:
    Datos mínimos para verificar el ciclo completo MC-17 en STAGING:
      1. Un fabricante demo interno (si V001 SEED no lo creó)
      2. 3 instancias de componente demo:
         - inst-demo-1: punzón nuevo en quality_hold (estado inicial normal)
         - inst-demo-2: punzón liberado en stock (para test install positivo)
         - inst-demo-3: punzón en regrind con grinding_offset (para test regrind)

  PK real de engineering.component_instances: columna `id` (UNIQUEIDENTIFIER)
  Columna barcode: `barcode_id` (NVARCHAR, UNIQUE — NO `barcode`)

  NORMAS:
    - IDEMPOTENTE: INSERT WHERE NOT EXISTS (detectado por barcode_id)
    - Solo datos de DEMO (barcode_id con prefijo 'DEMO-')
    - No modifica datos de producción
    - manufacturer_id puede ser NULL (campo transitorio, backfill posterior)
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

BEGIN TRY
    BEGIN TRANSACTION;

    PRINT '=== PaverOS V002 SEED — Inicio carga datos demo ===';

    -- =========================================================================
    -- SECCIÓN A: Fabricante demo interno
    -- Solo insertar si no existe (idempotente)
    -- En PaverBD real este fabricante ya existiría en master.manufacturers
    -- =========================================================================
    PRINT '[SEED V002] Verificando fabricante demo...';

    DECLARE @mfr_demo_id UNIQUEIDENTIFIER;
    DECLARE @company_demo_id UNIQUEIDENTIFIER = NEWID();  -- GUID ficticio para STAGING

    -- Buscar si ya existe el fabricante demo
    SELECT @mfr_demo_id = manufacturer_id
    FROM master.manufacturers
    WHERE manufacturer_code = 'DEMO-TALLER-PAVER-01';

    IF @mfr_demo_id IS NULL
    BEGIN
        SET @mfr_demo_id = NEWID();
        INSERT INTO master.manufacturers (
            manufacturer_id,
            manufacturer_code,
            manufacturer_type,
            company_id,
            legal_name,
            quality_certification,
            country_code,
            is_active
        )
        VALUES (
            @mfr_demo_id,
            'DEMO-TALLER-PAVER-01',
            'internal',
            @company_demo_id,       -- GUID placeholder — NO usar en producción
            'Taller Mecanización Páver (DEMO)',
            'ISO 9001',
            'ES',
            1
        );
        PRINT '[SEED V002] Fabricante demo DEMO-TALLER-PAVER-01 creado.';
    END
    ELSE
    BEGIN
        PRINT '[SEED V002] Fabricante demo ya existía — usando el existente.';
    END

    -- =========================================================================
    -- SECCIÓN B: 3 instancias de componente demo (ciclo MC-17)
    -- Columnas identificación: barcode_id (NOT barcode), PK: id
    -- manufacturer_id = @mfr_demo_id (NULL si no existe master.manufacturers aún)
    -- =========================================================================
    PRINT '[SEED V002] Cargando instancias de componente demo...';

    -- -----------------------------------------------------------------
    -- inst-demo-1: Punzón nuevo en quality_hold
    -- Estado inicial normal ADR-004 Decisión 10
    -- -----------------------------------------------------------------
    IF NOT EXISTS (
        SELECT 1 FROM engineering.component_instances
        WHERE barcode_id = 'DEMO-P010-0042-01-LOT001'
    )
    BEGIN
        INSERT INTO engineering.component_instances (
            barcode_id,
            current_length_mm,
            minimum_safe_length_mm,
            regrind_count,
            total_strokes,
            status,
            -- Campos PaverOS
            grinding_offset_mm,
            quality_status,
            released_by_user_id,
            released_at,
            released_certificate_path,
            rejected_by_user_id,
            rejected_at,
            rejected_reason,
            manufacturer_id,
            scrapped_at,
            scrapped_reason,
            scrapped_by
        )
        VALUES (
            'DEMO-P010-0042-01-LOT001',   -- barcode_id demo (P=Punzón, pos 010, troquel 0042)
            85.000,                         -- longitud actual en mm
            25.000,                         -- longitud mínima segura: 25 mm
            0,                              -- regrind_count (columna PaverBD heredada)
            0,                              -- total_strokes (columna PaverBD heredada)
            'stock',                        -- status PaverBD: recién creado en almacén
            -- PaverOS
            NULL,                           -- sin rectificados aún
            'quality_hold',                 -- estado Calidad: pendiente revisión
            NULL,                           -- aún no liberado
            NULL,
            NULL,
            NULL,                           -- no rechazado
            NULL,
            NULL,
            @mfr_demo_id,                   -- fabricante demo
            NULL,                           -- no scrapped
            NULL,
            NULL
        );
        PRINT '[SEED V002] inst-demo-1 (DEMO-P010-0042-01-LOT001) creada — quality_hold.';
    END
    ELSE
        PRINT '[SEED V002] inst-demo-1 ya existía — omitida.';

    -- -----------------------------------------------------------------
    -- inst-demo-2: Punzón liberado por Calidad, disponible en stock
    -- Para probar el trigger tr_paveros_prevent_install_quality_hold (positivo)
    -- -----------------------------------------------------------------
    IF NOT EXISTS (
        SELECT 1 FROM engineering.component_instances
        WHERE barcode_id = 'DEMO-P010-0042-01-LOT002'
    )
    BEGIN
        DECLARE @calidad_user_id UNIQUEIDENTIFIER = NEWID();  -- GUID usuario Calidad demo

        INSERT INTO engineering.component_instances (
            barcode_id,
            current_length_mm,
            minimum_safe_length_mm,
            regrind_count,
            total_strokes,
            status,
            -- Campos PaverOS
            grinding_offset_mm,
            quality_status,
            released_by_user_id,
            released_at,
            released_certificate_path,
            rejected_by_user_id,
            rejected_at,
            rejected_reason,
            manufacturer_id,
            scrapped_at,
            scrapped_reason,
            scrapped_by
        )
        VALUES (
            'DEMO-P010-0042-01-LOT002',
            83.500,                         -- longitud actual mm
            25.000,                         -- mínimo seguro mm
            0,
            0,
            'stock',                        -- en almacén listo para usar
            NULL,                           -- sin grinding
            'released',                     -- LIBERADO por Calidad
            @calidad_user_id,               -- quién liberó (usuario Calidad demo)
            SYSUTCDATETIME(),               -- cuándo
            N'\\servidor\certificados\DEMO\cert_P010_LOT002.pdf',  -- ruta certificado
            NULL,
            NULL,
            NULL,
            @mfr_demo_id,
            NULL,
            NULL,
            NULL
        );
        PRINT '[SEED V002] inst-demo-2 (DEMO-P010-0042-01-LOT002) creada — released/stock.';
    END
    ELSE
        PRINT '[SEED V002] inst-demo-2 ya existía — omitida.';

    -- -----------------------------------------------------------------
    -- inst-demo-3: Punzón en proceso de regrind con offset registrado
    -- Para probar el trigger tr_paveros_regrind_requires_measurement
    -- -----------------------------------------------------------------
    IF NOT EXISTS (
        SELECT 1 FROM engineering.component_instances
        WHERE barcode_id = 'DEMO-P010-0042-01-LOT003'
    )
    BEGIN
        INSERT INTO engineering.component_instances (
            barcode_id,
            current_length_mm,
            minimum_safe_length_mm,
            regrind_count,
            total_strokes,
            status,
            -- Campos PaverOS
            grinding_offset_mm,
            quality_status,
            released_by_user_id,
            released_at,
            released_certificate_path,
            rejected_by_user_id,
            rejected_at,
            rejected_reason,
            manufacturer_id,
            scrapped_at,
            scrapped_reason,
            scrapped_by
        )
        VALUES (
            'DEMO-P010-0042-01-LOT003',
            79.200,                         -- longitud tras primer uso
            25.000,
            1,                              -- regrind_count: ya fue rectificado 1 vez
            15000,                          -- total_strokes: golpes acumulados demo
            'stock',                        -- status PaverBD (en regrind gestionado externamente)
            1.300,                          -- grinding_offset_mm acumulado del regrind
            'quality_hold',                 -- vuelve a quality_hold tras regrind (IATF)
            NULL,
            NULL,
            NULL,
            NULL,
            NULL,
            NULL,
            @mfr_demo_id,
            NULL,
            NULL,
            NULL
        );
        PRINT '[SEED V002] inst-demo-3 (DEMO-P010-0042-01-LOT003) creada — regrind con offset.';
    END
    ELSE
        PRINT '[SEED V002] inst-demo-3 ya existía — omitida.';

    COMMIT TRANSACTION;

    PRINT '=== PaverOS V002 SEED completado (COMMIT) ===';
    PRINT 'Datos demo cargados:';
    PRINT '  - master.manufacturers: 1 fabricante demo (si no existía)';
    PRINT '  - engineering.component_instances: 3 instancias demo (ciclo MC-17)';
    PRINT '    * DEMO-P010-0042-01-LOT001: quality_hold (nuevo)';
    PRINT '    * DEMO-P010-0042-01-LOT002: released / stock (para test install)';
    PRINT '    * DEMO-P010-0042-01-LOT003: grinding_offset=1.3 / quality_hold';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '=== ERROR en PaverOS V002 SEED — Se hizo ROLLBACK ===';
    THROW;
END CATCH;
GO

-- Verificación visual post-seed
PRINT '';
PRINT '--- Verificación post-seed V002 ---';

SELECT
    barcode_id,
    status,
    quality_status,
    current_length_mm,
    minimum_safe_length_mm,
    grinding_offset_mm,
    regrind_count,
    CASE
        WHEN released_certificate_path IS NOT NULL THEN 'SI'
        ELSE 'NO'
    END AS tiene_certificado
FROM engineering.component_instances
WHERE barcode_id LIKE 'DEMO-%'
ORDER BY barcode_id;
-- Esperado: 3 filas DEMO con distintos estados

GO
