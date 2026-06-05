/*
================================================================================
  PaverOS — Migración V004 (Sprint 1.4) — SEED (Datos demo / staging)
================================================================================
  Número:      V004 SEED
  Nombre:      paveros_recambios_fase1_4_minimum_stock_levels_SEED
  Fecha:       2026-05-17
  Autores:     Opus (definición datos demo) + Sonnet (implementación SQL)
  ADR:         ADR-004-paveros-recambios-fundacional
  Prerequisito: V001 UP + V002 UP + V003 UP + V004 UP ejecutados

  Propósito:
    Datos mínimos para verificar el flujo Min-Max en STAGING:
      1. Nivel demo empresa Páver — punzón demo, nivel vigente
         min=2 / max=10 / reorder=5
      2. Nivel demo empresa Relem — punzón demo, nivel vigente
         min=1 / max=5 / reorder=2
    Ambos con company_id y set_by_user_id reales (GUIDs fijos, no NULL).
    Ambos con valid_to NULL (vigentes).

  NORMAS:
    - IDEMPOTENTE: INSERT WHERE NOT EXISTS (detectado por item_id+company_id+valid_to IS NULL)
    - Solo datos de DEMO (rationale con prefijo 'DEMO-')
    - Todos los campos NOT NULL provistos con valor real (lección V003 crítica)
    - company_id y set_by_user_id: GUIDs fijos conocidos (STAGING vacío — se documentan)
    - No modifica datos de producción
    - El INSERT NO dispara tr_paveros_minmax_append_only (es INSTEAD OF UPDATE, no INSERT)

  GUIDs fijos de demo (documentados aquí para referencia):
    EMPRESA_PAVER_ID:   '11111111-1111-1111-1111-111111111111'
    EMPRESA_RELEM_ID:   '22222222-2222-2222-2222-222222222222'
    ITEM_PUNZON_DEMO:   '33333333-3333-3333-3333-333333333333'
    USER_RESP_MANT_ID:  '44444444-4444-4444-4444-444444444444'
  (Reemplazar por GUIDs reales cuando se despliegue en entorno con datos maestros)
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

BEGIN TRY
    BEGIN TRANSACTION;

    PRINT '=== PaverOS V004 SEED — Inicio carga datos demo Min-Max stock ===';

    -- =========================================================================
    -- Constantes de demo (GUIDs fijos — STAGING vacío)
    -- =========================================================================
    DECLARE @empresa_paver_id   UNIQUEIDENTIFIER = '11111111-1111-1111-1111-111111111111';
    DECLARE @empresa_relem_id   UNIQUEIDENTIFIER = '22222222-2222-2222-2222-222222222222';
    DECLARE @item_punzon_demo   UNIQUEIDENTIFIER = '33333333-3333-3333-3333-333333333333';
    DECLARE @user_resp_mant_id  UNIQUEIDENTIFIER = '44444444-4444-4444-4444-444444444444';

    -- =========================================================================
    -- SECCIÓN A: Nivel Min-Max demo empresa Páver
    -- Punzón demo: min=2 / max=10 / reorder=5 (unidades en stock)
    -- Responsable Mantenimiento Troqueles: @user_resp_mant_id (DEMO)
    -- =========================================================================
    PRINT '[SEED V004] Creando nivel Min-Max demo empresa Páver...';

    IF NOT EXISTS (
        SELECT 1 FROM master.minimum_stock_levels
        WHERE item_id    = @item_punzon_demo
          AND company_id = @empresa_paver_id
          AND valid_to   IS NULL
    )
    BEGIN
        INSERT INTO master.minimum_stock_levels (
            level_id,
            item_id,
            company_id,
            min_qty,
            max_qty,
            reorder_qty,
            set_by_user_id,
            set_at,
            rationale,
            valid_from,
            valid_to,
            superseded_by
        )
        VALUES (
            -- level_id fijo para facilitar referencias en SMOKE TEST
            '55555555-5555-5555-5555-555555555555',
            @item_punzon_demo,
            @empresa_paver_id,
            2.0000,     -- min_qty: 2 unidades mínimo en stock
            10.0000,    -- max_qty: 10 unidades máximo en stock
            5.0000,     -- reorder_qty: pedir 5 unidades al llegar a mínimo
            @user_resp_mant_id,
            SYSUTCDATETIME(),
            N'DEMO-V004: Nivel inicial punzón demo empresa Páver. Basado en histórico consumo mensual 1.5 uds. Responsable: Jefe Mantenimiento Troqueles.',
            SYSUTCDATETIME(),
            NULL,       -- valid_to NULL = vigente
            NULL        -- superseded_by NULL = sin sucesor
        );
        PRINT '[SEED V004] Nivel demo Páver creado (min=2, max=10, reorder=5).';
    END
    ELSE
        PRINT '[SEED V004] Nivel demo Páver ya existía — omitido (idempotente).';

    -- =========================================================================
    -- SECCIÓN B: Nivel Min-Max demo empresa Relem
    -- Punzón demo: min=1 / max=5 / reorder=2
    -- Misma pieza (@item_punzon_demo) pero diferente empresa (RLS)
    -- =========================================================================
    PRINT '[SEED V004] Creando nivel Min-Max demo empresa Relem...';

    IF NOT EXISTS (
        SELECT 1 FROM master.minimum_stock_levels
        WHERE item_id    = @item_punzon_demo
          AND company_id = @empresa_relem_id
          AND valid_to   IS NULL
    )
    BEGIN
        INSERT INTO master.minimum_stock_levels (
            level_id,
            item_id,
            company_id,
            min_qty,
            max_qty,
            reorder_qty,
            set_by_user_id,
            set_at,
            rationale,
            valid_from,
            valid_to,
            superseded_by
        )
        VALUES (
            -- level_id fijo para facilitar referencias en SMOKE TEST
            '66666666-6666-6666-6666-666666666666',
            @item_punzon_demo,
            @empresa_relem_id,
            1.0000,     -- min_qty: 1 unidad mínima (menor demanda en Relem)
            5.0000,     -- max_qty: 5 unidades máximo
            2.0000,     -- reorder_qty: pedir 2 unidades al llegar a mínimo
            @user_resp_mant_id,
            SYSUTCDATETIME(),
            N'DEMO-V004: Nivel inicial punzón demo empresa Relem. Demanda menor que Páver. Aprobado Responsable Mantenimiento Troqueles.',
            SYSUTCDATETIME(),
            NULL,       -- valid_to NULL = vigente
            NULL        -- superseded_by NULL = sin sucesor
        );
        PRINT '[SEED V004] Nivel demo Relem creado (min=1, max=5, reorder=2).';
    END
    ELSE
        PRINT '[SEED V004] Nivel demo Relem ya existía — omitido (idempotente).';

    COMMIT TRANSACTION;

    PRINT '=== PaverOS V004 SEED completado (COMMIT) ===';
    PRINT 'Datos demo cargados:';
    PRINT '  - master.minimum_stock_levels: 2 niveles demo';
    PRINT '    * Páver: item_demo, min=2, max=10, reorder=5 (vigente)';
    PRINT '    * Relem: item_demo, min=1, max=5,  reorder=2 (vigente)';
    PRINT '  - GUIDs fijos documentados en cabecera SEED para referencia';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '=== ERROR en PaverOS V004 SEED — Se hizo ROLLBACK ===';
    THROW;
END CATCH;
GO

-- Verificación visual post-seed
PRINT '';
PRINT '--- Verificación post-seed V004 ---';

SELECT
    msl.level_id,
    msl.item_id,
    msl.company_id,
    msl.min_qty,
    msl.max_qty,
    msl.reorder_qty,
    msl.set_by_user_id,
    msl.valid_from,
    msl.valid_to,
    msl.rationale
FROM master.minimum_stock_levels msl
WHERE msl.rationale LIKE 'DEMO-V004%'
ORDER BY msl.company_id;
-- Esperado: 2 filas DEMO con valid_to NULL (vigentes)

-- Vista vigentes (debe mostrar los mismos 2 niveles)
PRINT '--- Vista v_current_min_stock (filtrada demo) ---';
SELECT *
FROM master.v_current_min_stock
WHERE item_id = '33333333-3333-3333-3333-333333333333'
ORDER BY company_id;
-- Esperado: 2 filas (Páver + Relem)

GO
