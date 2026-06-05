-- =============================================================================
-- V615 — Lead Time Real en engineering.component_supplier_alternatives (TOP #4)
-- =============================================================================
-- Concilio TOP #4: la tabla pivot componente↔proveedor (V187) sólo registraba
-- precio y preferencia. Sin lead time real el sistema no puede comparar
-- proveedores por tiempo de entrega ni calcular fechas de necesidad reales.
--
-- COLUMNAS AÑADIDAS a engineering.component_supplier_alternatives:
--   lead_time_days_contractual   — días pactados en contrato (proveedor declara)
--   lead_time_days_real_avg      — media real calculada desde movements/receipts
--   lead_time_days_urgent        — plazo express (coste adicional)
--   lead_time_urgent_surcharge_pct — recargo express en %
--   last_calculated_at           — cuándo se recalculó lead_time_days_real_avg
--   moq_units                    — cantidad mínima de pedido (Minimum Order Qty)
--   incoterm                     — término de entrega Incoterms 2020
--
-- INVARIANTE: INV-SUPPLIER-LT-REAL-CALCULATED
--   Si hay recepciones históricas (movements), el real_avg debe estar calculado.
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

PRINT '════ V615 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. lead_time_days_contractual ──────────────────────────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.component_supplier_alternatives')
      AND name = 'lead_time_days_contractual'
)
BEGIN
    ALTER TABLE engineering.component_supplier_alternatives
        ADD lead_time_days_contractual INT NULL;
    PRINT '  [F1] lead_time_days_contractual añadida';
END
ELSE PRINT '  [F1] lead_time_days_contractual ya existía';
GO

-- ─── F2. lead_time_days_real_avg ─────────────────────────────────────────────
-- Calculado por worker Python desde fechas de pedido vs. fechas de recepción.
-- DECIMAL(6,2) permite 9999.99 días con 2 decimales de precisión.
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.component_supplier_alternatives')
      AND name = 'lead_time_days_real_avg'
)
BEGIN
    ALTER TABLE engineering.component_supplier_alternatives
        ADD lead_time_days_real_avg DECIMAL(6,2) NULL;
    PRINT '  [F2] lead_time_days_real_avg añadida';
END
ELSE PRINT '  [F2] lead_time_days_real_avg ya existía';
GO

-- ─── F3. lead_time_days_urgent ───────────────────────────────────────────────
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.component_supplier_alternatives')
      AND name = 'lead_time_days_urgent'
)
BEGIN
    ALTER TABLE engineering.component_supplier_alternatives
        ADD lead_time_days_urgent INT NULL;
    PRINT '  [F3] lead_time_days_urgent añadida';
END
ELSE PRINT '  [F3] lead_time_days_urgent ya existía';
GO

-- ─── F4. lead_time_urgent_surcharge_pct ──────────────────────────────────────
-- Porcentaje de recargo sobre precio base por pedido urgente.
-- DECIMAL(5,2): hasta 999.99%. Cero = sin recargo express.
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.component_supplier_alternatives')
      AND name = 'lead_time_urgent_surcharge_pct'
)
BEGIN
    ALTER TABLE engineering.component_supplier_alternatives
        ADD lead_time_urgent_surcharge_pct DECIMAL(5,2) NULL;
    PRINT '  [F4] lead_time_urgent_surcharge_pct añadida';
END
ELSE PRINT '  [F4] lead_time_urgent_surcharge_pct ya existía';
GO

-- ─── F5. last_calculated_at ──────────────────────────────────────────────────
-- Timestamp del último cálculo del lead_time_days_real_avg por el worker.
-- Permite detectar cálculos obsoletos (> 30 días sin actualizar).
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.component_supplier_alternatives')
      AND name = 'last_calculated_at'
)
BEGIN
    ALTER TABLE engineering.component_supplier_alternatives
        ADD last_calculated_at DATETIME2(3) NULL;
    PRINT '  [F5] last_calculated_at añadida';
END
ELSE PRINT '  [F5] last_calculated_at ya existía';
GO

-- ─── F6. moq_units ───────────────────────────────────────────────────────────
-- Minimum Order Quantity: cantidad mínima que el proveedor acepta por pedido.
-- NULL = sin restricción MOQ (proveedor acepta cualquier cantidad).
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.component_supplier_alternatives')
      AND name = 'moq_units'
)
BEGIN
    ALTER TABLE engineering.component_supplier_alternatives
        ADD moq_units INT NULL;
    PRINT '  [F6] moq_units añadida (Minimum Order Quantity)';
END
ELSE PRINT '  [F6] moq_units ya existía';
GO

-- ─── F7. incoterm ────────────────────────────────────────────────────────────
-- Incoterms 2020: 11 términos oficiales ICC. NULL = no especificado / por negociar.
-- EXW/FCA/CPT/CIP son "any mode", FAS/FOB/CFR/CIF son "sea & inland waterway".
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.component_supplier_alternatives')
      AND name = 'incoterm'
)
BEGIN
    ALTER TABLE engineering.component_supplier_alternatives
        ADD incoterm VARCHAR(6) NULL
            CONSTRAINT CK_comp_supp_incoterm
                CHECK (incoterm IS NULL OR incoterm IN (
                    'EXW','FCA','CPT','CIP','DAP','DPU','DDP',
                    'FAS','FOB','CFR','CIF'
                ));
    PRINT '  [F7] incoterm añadida (CK Incoterms 2020, NULL permitido)';
END
ELSE PRINT '  [F7] incoterm ya existía';
GO

-- ─── F8. Índice para comparación de lead times entre proveedores ──────────────
-- Optimiza la consulta: "para este componente, ordena proveedores por LT real"
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'IX_comp_supp_lead_time_real'
      AND object_id = OBJECT_ID('engineering.component_supplier_alternatives')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_comp_supp_lead_time_real
        ON engineering.component_supplier_alternatives(normalized_component_id, lead_time_days_real_avg)
        INCLUDE (supplier_id, lead_time_days_contractual, lead_time_days_urgent, moq_units, is_preferred)
        WHERE is_active = 1;
    PRINT '  [F8] IX_comp_supp_lead_time_real creado (active only)';
END
ELSE PRINT '  [F8] IX_comp_supp_lead_time_real ya existía';
GO

-- ─── F9. Invariante de negocio ───────────────────────────────────────────────
-- Un proveedor "preferred" sin lead time real calculado es un dato incompleto
-- que puede generar planificaciones erróneas en MRP.
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-SUPPLIER-LT-REAL-CALCULATED')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-SUPPLIER-LT-REAL-CALCULATED',
        'Proveedor preferido debe tener lead time real calculado',
        N'Todo registro en component_supplier_alternatives con is_preferred=1 e is_active=1 '
        + N'debe tener lead_time_days_real_avg NOT NULL cuando last_calculated_at no es NULL. '
        + N'Un proveedor preferido sin LT real impide planificación MRP fiable. '
        + N'Worker Python recalcula semanalmente desde historial de recepciones.',
        'compliance',
        'BD',
        N'V615 Director 2026-05-31 · Concilio TOP #4 · MRP/planificación',
        N'Worker recálculo semanal + invariante nightly.',
        N'SELECT COUNT(*) AS violations FROM engineering.component_supplier_alternatives '
        + N'WHERE is_preferred = 1 AND is_active = 1 '
        + N'AND last_calculated_at IS NOT NULL AND lead_time_days_real_avg IS NULL',
        'MEDIUM', 1, SYSUTCDATETIME()
    );
    PRINT '  [F9] INV-SUPPLIER-LT-REAL-CALCULATED registrado (compliance)';
END
ELSE PRINT '  [F9] INV-SUPPLIER-LT-REAL-CALCULATED ya existía';
GO

-- ─── Registro migration_history ──────────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '615')
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
    VALUES (
        '615', 'V615_supplier_lead_time_real.sql', '__V615_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME()
    );
GO

PRINT '════ V615 DONE — lead_time_real + moq_units + incoterm + IX + INV ════';
GO
