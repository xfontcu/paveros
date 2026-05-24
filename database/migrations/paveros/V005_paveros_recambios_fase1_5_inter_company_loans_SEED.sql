/*
================================================================================
  PaverOS — Migración V005 (Sprint 1.5) — SEED (Datos demo / staging)
================================================================================
  Número:      V005 SEED
  Nombre:      paveros_recambios_fase1_5_inter_company_loans_SEED
  Fecha:       2026-05-17
  Autores:     Opus (definición datos demo) + Sonnet (implementación SQL)
  ADR:         ADR-004-paveros-recambios-fundacional
  Prerequisito: V001 UP + V002 UP + V003 UP + V004 UP + V005 UP ejecutados

  Propósito:
    Datos mínimos para verificar el flujo préstamos cross-empresa en STAGING:
      1. Préstamo demo Páver → Relem
         Estado: 'approved' (aprobado, pendiente envío)
         Ítem: punzón demo, cantidad=3
         Fecha límite: SYSUTCDATETIME() + 30 días (bien dentro de los 6 meses)
         Motivo: mantenimiento urgente troquel Relem

      2. Préstamo demo Relem → Fontime
         Estado: 'received' (material recibido en Fontime)
         Ítem: punzón demo, cantidad=1
         Fecha límite: SYSUTCDATETIME() + 45 días
         Motivo: prueba de intercambiabilidad cross-empresa (Decisión 19)

  NORMAS:
    - IDEMPOTENTE: INSERT WHERE NOT EXISTS (detectado por loan_id fijo)
    - Solo datos de DEMO (request_reason con prefijo 'DEMO-V005')
    - Todos los campos NOT NULL provistos con valor real (lección V003 crítica)
    - GUIDs fijos reutilizando los conocidos de V004 SEED + nuevos para V005
    - No modifica datos de producción

  GUIDs fijos de demo:
    EMPRESA_PAVER_ID:   '11111111-1111-1111-1111-111111111111'  (V004 SEED)
    EMPRESA_RELEM_ID:   '22222222-2222-2222-2222-222222222222'  (V004 SEED)
    EMPRESA_FONTIME_ID: '33333333-3333-3333-3333-111111111111'  (NUEVO V005)
    ITEM_PUNZON_DEMO:   '33333333-3333-3333-3333-333333333333'  (V004 SEED)
    USER_RESP_MANT_ID:  '44444444-4444-4444-4444-444444444444'  (V004 SEED)
    LOAN_PAVER_RELEM:   'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'  (NUEVO V005)
    LOAN_RELEM_FONTIME: 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'  (NUEVO V005)
  (Reemplazar por GUIDs reales cuando se despliegue con datos maestros)

  NOTA sobre expected_return_date y CK_return_date_reasonable:
    El constraint verifica que expected_return_date > CAST(requested_at AS DATE)
    y DATEDIFF(MONTH, requested_at, expected_return_date) <= 6.
    Para el SEED usamos DATEADD(DAY, N, CAST(SYSUTCDATETIME() AS DATE))
    en lugar de SYSUTCDATETIME() en el INSERT para garantizar que la
    comparación de fechas sea correcta (DATE vs DATETIME2).
    La columna requested_at tiene DEFAULT SYSUTCDATETIME() pero al
    insertarla explícitamente controlamos que la fecha quede bien.
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

BEGIN TRY
    BEGIN TRANSACTION;

    PRINT '=== PaverOS V005 SEED — Inicio carga datos demo préstamos cross-empresa ===';

    -- =========================================================================
    -- Constantes de demo (GUIDs fijos — STAGING vacío)
    -- =========================================================================
    DECLARE @empresa_paver_id   UNIQUEIDENTIFIER = '11111111-1111-1111-1111-111111111111';
    DECLARE @empresa_relem_id   UNIQUEIDENTIFIER = '22222222-2222-2222-2222-222222222222';
    DECLARE @empresa_fontime_id UNIQUEIDENTIFIER = '33333333-3333-3333-3333-111111111111';
    DECLARE @item_punzon_demo   UNIQUEIDENTIFIER = '33333333-3333-3333-3333-333333333333';
    DECLARE @user_resp_mant_id  UNIQUEIDENTIFIER = '44444444-4444-4444-4444-444444444444';
    DECLARE @loan_paver_relem   UNIQUEIDENTIFIER = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
    DECLARE @loan_relem_fontime UNIQUEIDENTIFIER = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb';

    -- Fecha base: hoy UTC (para calcular expected_return_date correctamente)
    DECLARE @hoy_utc         DATE = CAST(SYSUTCDATETIME() AS DATE);
    DECLARE @ahora_utc       DATETIME2 = SYSUTCDATETIME();

    -- =========================================================================
    -- PRÉSTAMO 1: Páver (lender) → Relem (borrower)
    -- Estado: 'approved' — aprobado por Páver, pendiente envío
    -- 3 unidades punzón demo | Fecha límite: hoy + 30 días
    -- Motivo: mantenimiento urgente troquel Relem (punzón de repuesto)
    -- =========================================================================
    PRINT '[SEED V005] Creando préstamo demo Páver → Relem...';

    IF NOT EXISTS (
        SELECT 1 FROM master.inter_company_loans
        WHERE loan_id = @loan_paver_relem
    )
    BEGIN
        INSERT INTO master.inter_company_loans (
            loan_id,
            lender_company_id,
            borrower_company_id,
            item_id,
            instance_id,
            batch_id,
            quantity,
            loan_status,
            requested_by,
            requested_at,
            request_reason,
            approved_by_lender,
            approved_at,
            shipped_at,
            received_at,
            expected_return_date,
            returned_at,
            consumed_at,
            consumed_cost_eur,
            internal_invoice_id,
            notes
        )
        VALUES (
            @loan_paver_relem,
            @empresa_paver_id,                      -- lender: Páver
            @empresa_relem_id,                      -- borrower: Relem
            @item_punzon_demo,                      -- item: punzón demo
            NULL,                                   -- instance_id: sin barcode individual (lote)
            NULL,                                   -- batch_id: (Sprint 1.6)
            3.0000,                                 -- quantity: 3 unidades
            'approved',                             -- status: aprobado, pendiente envío
            @user_resp_mant_id,                     -- requested_by: Responsable Mant. Troqueles
            @ahora_utc,                             -- requested_at: ahora
            N'DEMO-V005: Préstamo urgente punzón demo de Páver a Relem. Troquel T-0042 de Relem necesita 3 punzones de repuesto para mantenimiento preventivo semestral. Devolución prevista tras reposición stock Relem.',
            @user_resp_mant_id,                     -- approved_by_lender: mismo responsable (demo)
            @ahora_utc,                             -- approved_at: aprobado en el momento
            NULL,                                   -- shipped_at: aún no enviado
            NULL,                                   -- received_at: aún no recibido
            DATEADD(DAY, 30, @hoy_utc),             -- expected_return_date: hoy + 30 días
            NULL,                                   -- returned_at: no devuelto aún
            NULL,                                   -- consumed_at: no consumido aún
            NULL,                                   -- consumed_cost_eur: no aplica (no consumido)
            NULL,                                   -- internal_invoice_id: no aplica aún
            N'DEMO: Préstamo estándar cross-empresa. Verificar disponibilidad stock Páver antes de envío.'
        );
        PRINT '[SEED V005] Préstamo Páver→Relem creado (status=approved, qty=3, retorno +30 días).';
    END
    ELSE
        PRINT '[SEED V005] Préstamo Páver→Relem ya existía — omitido (idempotente).';

    -- =========================================================================
    -- PRÉSTAMO 2: Relem (lender) → Fontime (borrower)
    -- Estado: 'received' — material ya en manos de Fontime
    -- 1 unidad punzón demo | Fecha límite: hoy + 45 días
    -- Motivo: prueba intercambiabilidad cross-empresa (Decisión 19 ADR-004)
    -- =========================================================================
    PRINT '[SEED V005] Creando préstamo demo Relem → Fontime...';

    IF NOT EXISTS (
        SELECT 1 FROM master.inter_company_loans
        WHERE loan_id = @loan_relem_fontime
    )
    BEGIN
        INSERT INTO master.inter_company_loans (
            loan_id,
            lender_company_id,
            borrower_company_id,
            item_id,
            instance_id,
            batch_id,
            quantity,
            loan_status,
            requested_by,
            requested_at,
            request_reason,
            approved_by_lender,
            approved_at,
            shipped_at,
            received_at,
            expected_return_date,
            returned_at,
            consumed_at,
            consumed_cost_eur,
            internal_invoice_id,
            notes
        )
        VALUES (
            @loan_relem_fontime,
            @empresa_relem_id,                      -- lender: Relem
            @empresa_fontime_id,                    -- borrower: Fontime
            @item_punzon_demo,                      -- item: punzón demo
            NULL,                                   -- instance_id: sin barcode (lote)
            NULL,                                   -- batch_id: (Sprint 1.6)
            1.0000,                                 -- quantity: 1 unidad
            'received',                             -- status: material ya en Fontime
            @user_resp_mant_id,                     -- requested_by: Responsable Mant. Troqueles
            DATEADD(DAY, -5, @ahora_utc),           -- requested_at: hace 5 días (demo)
            N'DEMO-V005: Prueba intercambiabilidad cross-empresa. IA propone punzón Relem como intercambiable con modelo Fontime T-0015 (Decisión 19 ADR-004). Ingeniería valida físicamente antes de devolución.',
            @user_resp_mant_id,                     -- approved_by_lender: Responsable (demo)
            DATEADD(DAY, -4, @ahora_utc),           -- approved_at: hace 4 días
            DATEADD(DAY, -3, @ahora_utc),           -- shipped_at: hace 3 días (enviado)
            DATEADD(DAY, -1, @ahora_utc),           -- received_at: ayer (recibido Fontime)
            DATEADD(DAY, 45, @hoy_utc),             -- expected_return_date: hoy + 45 días
            NULL,                                   -- returned_at: no devuelto aún
            NULL,                                   -- consumed_at: no consumido aún
            NULL,                                   -- consumed_cost_eur: no aplica
            NULL,                                   -- internal_invoice_id: no aplica
            N'DEMO: Trazabilidad completa (shipped+received). Pendiente validación Ingeniería intercambiabilidad.'
        );
        PRINT '[SEED V005] Préstamo Relem→Fontime creado (status=received, qty=1, retorno +45 días).';
    END
    ELSE
        PRINT '[SEED V005] Préstamo Relem→Fontime ya existía — omitido (idempotente).';

    COMMIT TRANSACTION;

    PRINT '=== PaverOS V005 SEED completado (COMMIT) ===';
    PRINT 'Datos demo cargados:';
    PRINT '  - master.inter_company_loans: 2 préstamos demo';
    PRINT '    * Páver→Relem: punzón demo, qty=3, status=approved, retorno +30 días';
    PRINT '    * Relem→Fontime: punzón demo, qty=1, status=received, retorno +45 días';
    PRINT '  - GUIDs fijos documentados en cabecera SEED para referencia';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '=== ERROR en PaverOS V005 SEED — Se hizo ROLLBACK ===';
    THROW;
END CATCH;
GO

-- Verificación visual post-seed
PRINT '';
PRINT '--- Verificación post-seed V005 ---';

SELECT
    icl.loan_id,
    icl.lender_company_id,
    icl.borrower_company_id,
    icl.item_id,
    icl.quantity,
    icl.loan_status,
    icl.requested_at,
    icl.expected_return_date,
    icl.approved_at,
    icl.shipped_at,
    icl.received_at,
    LEFT(icl.request_reason, 60) AS request_reason_preview
FROM master.inter_company_loans icl
WHERE icl.request_reason LIKE 'DEMO-V005%'
ORDER BY icl.requested_at;
-- Esperado: 2 filas DEMO (Páver→Relem + Relem→Fontime)
GO
