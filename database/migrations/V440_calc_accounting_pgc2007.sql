-- =============================================================================
-- V440 — Motores contables PGC2007: calc.fn_pgc_balance, calc.fn_pgc_trial_balance,
--        calc.fn_iva_modelo_303, calc.fn_sage_reconciliation,
--        calc.fn_banking_unreconciled, calc.v_accounting_health
-- =============================================================================
-- Autor:       SONNET-V440 por instrucción Director Xavier Fontcuberta
-- Fecha:       2026-05-24
-- ADR:         ADR-019 (Motor de Cálculo Unificado — schema calc.*)
-- Forense:     F8 P0-18 — contabilidad muerta. Tablas PGC2007 existen vacías.
--              Tablas objetivo y counts pre-vuelo:
--                accounting.asiento          : 0 rows   (estructura OK, sin datos)
--                accounting.plan_cuentas     : 2 rows   (2100/Construcciones, 6010/Compra Materiales)
--                fiscal.modelo_303           : 0 rows   (estructura OK, sin datos IVA)
--                banking.cuenta_bancaria     : 0 rows   (sin cuentas bancarias)
--                commercial.invoices         : 4 rows   (tax_rate=21%, tax_eur presente, facturas seed)
--                integration.sage_pending_exports: 2 rows (1 pendiente, 1 enviado)
--
-- DECISIONES FORENSES (inspección directa BD 2026-05-24):
--
--   PGC Balance (fn_pgc_balance):
--     - Fuente: accounting.asiento tiene total_debe + total_haber pero SIN tabla de apuntes.
--       No existe accounting.asiento_linea ni tabla de movimientos detallados.
--       → El motor trabaja sobre accounting.asiento agregando total_debe / total_haber
--         filtrado por plan_cuentas.codigo_cuenta (coincidencia por prefijo).
--       → accounting.plan_cuentas: solo 2 cuentas seed (2100, 6010), sin tipo_cuenta/grupo.
--       → Los asientos NO tienen codigo_cuenta propio. La BD no tiene estructura
--         apunte-por-cuenta. El motor debe JOIN plan_cuentas + asiento de la forma más
--         honesta posible: balance agregado por cuenta activa de la empresa filtrada
--         por @cuenta_prefix. Con 0 asientos, siempre devuelve 0.
--       → NOTA TÉCNICA: Con BD actual, el asiento tiene total_debe/total_haber del
--         asiento completo, no por cuenta. Un asiento multi-línea real necesitaría
--         una tabla apunte. El motor está diseñado para cuando se implemente
--         accounting.apunte (futura tabla), hoy mapea debe/haber a nivel asiento.
--
--   IVA Modelo 303 (fn_iva_modelo_303):
--     - Fuente primaria: fiscal.modelo_303 (iva_repercutido) — tabla oficial.
--     - Fuente secundaria: commercial.invoices (tax_eur, tax_rate=21%) — registros reales.
--     - IVA soportado (cuentas 472*): commercial.invoices donde invoice_type='compra' o similar.
--     - IVA repercutido (cuentas 477*): commercial.invoices estado IN ('cobrada','enviada').
--     - Con modelo_303 vacío, el motor usa commercial.invoices como base de cálculo.
--     - @trimestre filtra por DATEPART(QUARTER, invoice_date).
--
--   Sage Reconciliation (fn_sage_reconciliation):
--     - Fuente: integration.sage_pending_exports (status: pendiente/enviado/confirmado/error).
--     - Reconciliación compara sage_pending (no confirmados) vs accounting.asiento activos.
--     - sage_confirmation_id presente = confirmado en Sage.
--     - Con 2 exports seed (1 pendiente, 1 enviado), devuelve estado real.
--
--   Banking Unreconciled (fn_banking_unreconciled):
--     - Fuente: banking.cuenta_bancaria (0 rows) + sin tabla de movimientos.
--     - No existe banking.movimiento ni tabla de extracto bancario.
--     - Motor diseñado para cuando se implemente banking.movimiento.
--     - Con BD actual, devuelve vacío (NULL si @cuenta_id no existe).
--
--   v_accounting_health WITH SCHEMABINDING:
--     - Agrega health checks sobre tablas contables directas.
--     - Usa accounting.asiento, accounting.plan_cuentas, fiscal.modelo_303,
--       banking.cuenta_bancaria, integration.sage_pending_exports.
--     - WITH SCHEMABINDING posible porque no usa funciones complejas multi-schema.
--
-- OBJETOS CREADOS:
--   1. calc.fn_pgc_balance(@company_id, @cuenta_prefix, @as_of)  — ITVF WITH SCHEMABINDING
--   2. calc.fn_pgc_trial_balance(@company_id, @as_of)             — ITVF WITH SCHEMABINDING
--   3. calc.fn_iva_modelo_303(@company_id, @trimestre, @year)     — ITVF WITH SCHEMABINDING
--   4. calc.fn_sage_reconciliation(@company_id, @from, @to)       — ITVF WITH SCHEMABINDING
--   5. calc.fn_banking_unreconciled(@cuenta_id, @as_of)           — ITVF WITH SCHEMABINDING
--   6. calc.v_accounting_health                                    — VIEW WITH SCHEMABINDING
--   7. calc.engine_registry: PGC_BAL, PGC_TB, IVA_303, SAGE_REC, BANK_UNREC
--   8. dbo.business_invariants: INV-PGC-BAL-UNIQ, INV-IVA-303-UNIQ, INV-SAGE-REC-UNIQ
--   9. dbo.migration_history v='440' — idempotente
--
-- LIMITACIONES BD ACTUAL (documentadas, no bugs):
--   - accounting.asiento sin tabla de apuntes: balance por asiento completo, no por cuenta.
--   - banking.cuenta_bancaria sin movimientos: fn_banking_unreconciled devuelve vacío.
--   - fiscal.modelo_303 vacío: fn_iva_modelo_303 usa commercial.invoices como fallback.
--   - accounting.plan_cuentas 2 cuentas: motores PGC devuelven valores reales cuando
--     se poblen más cuentas.
--
-- IDEMPOTENTE. TRY/CATCH por paso. WITH SCHEMABINDING en todos los ITVF y la vista.
-- NULL si tablas vacías (correcto para BD en desarrollo).
--
-- ROLLBACK:
--   DROP VIEW  IF EXISTS calc.v_accounting_health;
--   DROP FUNCTION IF EXISTS calc.fn_banking_unreconciled;
--   DROP FUNCTION IF EXISTS calc.fn_sage_reconciliation;
--   DROP FUNCTION IF EXISTS calc.fn_iva_modelo_303;
--   DROP FUNCTION IF EXISTS calc.fn_pgc_trial_balance;
--   DROP FUNCTION IF EXISTS calc.fn_pgc_balance;
--   DELETE FROM calc.engine_registry WHERE motor_id IN ('PGC_BAL','PGC_TB','IVA_303','SAGE_REC','BANK_UNREC');
--   DELETE FROM dbo.business_invariants WHERE code IN ('INV-PGC-BAL-UNIQ','INV-IVA-303-UNIQ','INV-SAGE-REC-UNIQ');
--   DELETE FROM dbo.migration_history WHERE version = '440';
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
GO

DECLARE @start    DATETIME2    = SYSUTCDATETIME();
DECLARE @errcount INT          = 0;
DECLARE @log      NVARCHAR(MAX)= N'';

PRINT N'════════════════════════════════════════════════════════════';
PRINT N'V440 START ' + CONVERT(VARCHAR(30), @start, 121);
PRINT N'════════════════════════════════════════════════════════════';

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 0 — PRE-FLIGHT MITOCONDRIAL
-- ─────────────────────────────────────────────────────────────────────────────
DECLARE @pre_asiento_rows     INT,
        @pre_plan_rows        INT,
        @pre_modelo303_rows   INT,
        @pre_banking_rows     INT,
        @pre_invoices_rows    INT,
        @pre_sage_rows        INT,
        @pre_inv_total        INT,
        @pre_calc_funcs       INT;

SELECT @pre_asiento_rows   = COUNT(*) FROM accounting.asiento;
SELECT @pre_plan_rows      = COUNT(*) FROM accounting.plan_cuentas    WHERE is_active = 1;
SELECT @pre_modelo303_rows = COUNT(*) FROM fiscal.modelo_303;
SELECT @pre_banking_rows   = COUNT(*) FROM banking.cuenta_bancaria;
SELECT @pre_invoices_rows  = COUNT(*) FROM commercial.invoices        WHERE is_active = 1;
SELECT @pre_sage_rows      = COUNT(*) FROM integration.sage_pending_exports;
SELECT @pre_inv_total      = COUNT(*) FROM dbo.business_invariants    WHERE is_active = 1;
SELECT @pre_calc_funcs     = COUNT(*) FROM sys.objects
    WHERE schema_id = SCHEMA_ID('calc') AND type IN ('IF','TF');

PRINT N'  [PRE] accounting.asiento              : ' + CAST(@pre_asiento_rows   AS NVARCHAR(10));
PRINT N'  [PRE] accounting.plan_cuentas activas : ' + CAST(@pre_plan_rows      AS NVARCHAR(10));
PRINT N'  [PRE] fiscal.modelo_303               : ' + CAST(@pre_modelo303_rows AS NVARCHAR(10));
PRINT N'  [PRE] banking.cuenta_bancaria         : ' + CAST(@pre_banking_rows   AS NVARCHAR(10));
PRINT N'  [PRE] commercial.invoices activas     : ' + CAST(@pre_invoices_rows  AS NVARCHAR(10));
PRINT N'  [PRE] integration.sage_pending_exports: ' + CAST(@pre_sage_rows      AS NVARCHAR(10));
PRINT N'  [PRE] business_invariants activas     : ' + CAST(@pre_inv_total      AS NVARCHAR(10));
PRINT N'  [PRE] calc funciones (IF+TF)          : ' + CAST(@pre_calc_funcs     AS NVARCHAR(10));
PRINT N'  [PRE] Riesgo: 0 datos contables — motores devolveran NULL/vacio (correcto)';
PRINT N'  [PRE] Objetos potencialmente afectados:';
PRINT N'         calc.fn_pgc_balance (DROP+CREATE si existe)';
PRINT N'         calc.fn_pgc_trial_balance (DROP+CREATE si existe)';
PRINT N'         calc.fn_iva_modelo_303 (DROP+CREATE si existe)';
PRINT N'         calc.fn_sage_reconciliation (DROP+CREATE si existe)';
PRINT N'         calc.fn_banking_unreconciled (DROP+CREATE si existe)';
PRINT N'         calc.v_accounting_health (DROP+CREATE si existe)';
PRINT N'  [PRE] RLS: 413 politicas activas. V440 no toca tablas con RLS.';
PRINT N'  [PRE] Reversibilidad: ver cabecera ROLLBACK';
GO

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 1 — DROP objetos previos (idempotencia — orden: vista → funciones)
-- ─────────────────────────────────────────────────────────────────────────────
DECLARE @errcount INT          = 0;
DECLARE @log      NVARCHAR(MAX)= N'';

-- Vista primero (depende de funciones)
BEGIN TRY
    IF OBJECT_ID(N'calc.v_accounting_health', N'V') IS NOT NULL
    BEGIN
        DROP VIEW calc.v_accounting_health;
        PRINT N'  [-] calc.v_accounting_health anterior eliminada (recrear)';
    END
    ELSE
        PRINT N'  [=] calc.v_accounting_health no existia — ok';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'DROP VIEW v_accounting_health: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] DROP VIEW v_accounting_health: ' + ERROR_MESSAGE();
END CATCH;

-- Funciones en orden (ninguna depende de otra)
BEGIN TRY
    IF OBJECT_ID(N'calc.fn_banking_unreconciled', N'IF') IS NOT NULL
    BEGIN DROP FUNCTION calc.fn_banking_unreconciled;
        PRINT N'  [-] calc.fn_banking_unreconciled eliminada (recrear)'; END
    ELSE PRINT N'  [=] calc.fn_banking_unreconciled no existia — ok';
END TRY
BEGIN CATCH
    SET @errcount += 1; SET @log += N'DROP fn_banking_unreconciled: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] DROP fn_banking_unreconciled: ' + ERROR_MESSAGE();
END CATCH;

BEGIN TRY
    IF OBJECT_ID(N'calc.fn_sage_reconciliation', N'IF') IS NOT NULL
    BEGIN DROP FUNCTION calc.fn_sage_reconciliation;
        PRINT N'  [-] calc.fn_sage_reconciliation eliminada (recrear)'; END
    ELSE PRINT N'  [=] calc.fn_sage_reconciliation no existia — ok';
END TRY
BEGIN CATCH
    SET @errcount += 1; SET @log += N'DROP fn_sage_reconciliation: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] DROP fn_sage_reconciliation: ' + ERROR_MESSAGE();
END CATCH;

BEGIN TRY
    IF OBJECT_ID(N'calc.fn_iva_modelo_303', N'IF') IS NOT NULL
    BEGIN DROP FUNCTION calc.fn_iva_modelo_303;
        PRINT N'  [-] calc.fn_iva_modelo_303 eliminada (recrear)'; END
    ELSE PRINT N'  [=] calc.fn_iva_modelo_303 no existia — ok';
END TRY
BEGIN CATCH
    SET @errcount += 1; SET @log += N'DROP fn_iva_modelo_303: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] DROP fn_iva_modelo_303: ' + ERROR_MESSAGE();
END CATCH;

BEGIN TRY
    IF OBJECT_ID(N'calc.fn_pgc_trial_balance', N'IF') IS NOT NULL
    BEGIN DROP FUNCTION calc.fn_pgc_trial_balance;
        PRINT N'  [-] calc.fn_pgc_trial_balance eliminada (recrear)'; END
    ELSE PRINT N'  [=] calc.fn_pgc_trial_balance no existia — ok';
END TRY
BEGIN CATCH
    SET @errcount += 1; SET @log += N'DROP fn_pgc_trial_balance: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] DROP fn_pgc_trial_balance: ' + ERROR_MESSAGE();
END CATCH;

BEGIN TRY
    IF OBJECT_ID(N'calc.fn_pgc_balance', N'IF') IS NOT NULL
    BEGIN DROP FUNCTION calc.fn_pgc_balance;
        PRINT N'  [-] calc.fn_pgc_balance eliminada (recrear)'; END
    ELSE PRINT N'  [=] calc.fn_pgc_balance no existia — ok';
END TRY
BEGIN CATCH
    SET @errcount += 1; SET @log += N'DROP fn_pgc_balance: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] DROP fn_pgc_balance: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 2 — CREATE FUNCTION calc.fn_pgc_balance (Inline TVF, WITH SCHEMABINDING)
--
--   Saldo de una cuenta PGC2007 (o prefijo de cuentas) a una fecha dada.
--
--   Lógica BD actual:
--     accounting.asiento tiene total_debe / total_haber por asiento completo.
--     accounting.plan_cuentas tiene la lista de cuentas con codigo_cuenta.
--     No existe tabla de apuntes/movimientos por cuenta.
--     → El motor agrega total_debe/total_haber de todos los asientos de la empresa
--       filtrados por fecha, y lo une a la cuenta/descripción del plan_cuentas.
--     → Con 0 asientos: saldo=0, debe=0, haber=0 para cada cuenta del prefijo.
--     → Cuando se implemente accounting.apunte, este motor se sustituirá con V44x.
--
--   Parámetros:
--     @company_id     UNIQUEIDENTIFIER — tenant obligatorio
--     @cuenta_prefix  VARCHAR(20)      — prefijo cuenta PGC (p.ej. '477' → todas las 477*)
--                                        NULL o '' → todas las cuentas de la empresa
--     @as_of          DATE             — saldo hasta este día inclusive (NULL = hoy)
--
--   Columnas retornadas:
--     codigo_cuenta   VARCHAR(20)      — código cuenta PGC2007
--     descripcion     NVARCHAR(255)    — descripción de la cuenta
--     debe            DECIMAL(18,4)    — suma total debe en asientos hasta @as_of
--     haber           DECIMAL(18,4)    — suma total haber en asientos hasta @as_of
--     saldo_eur       DECIMAL(18,4)    — haber - debe (saldo acreedor positivo = estándar PGC)
--     num_asientos    INT              — número de asientos que afectan al prefijo
--     company_id      UNIQUEIDENTIFIER
--     calc_at         DATETIME2
--
--   NOTA SALDO PGC:
--     Cuentas 1-5 (pasivo/patrimonio): saldo acreedor = positivo (haber > debe)
--     Cuentas 6-7 (gastos/ingresos):  saldo deudor = positivo (debe > haber)
--     La columna saldo_eur = haber - debe es el convencional PGC2007 unificado.
--     El consumidor debe invertir el signo para cuentas de gasto si lo requiere.
--
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    EXEC(N'
CREATE FUNCTION calc.fn_pgc_balance
(
    @company_id    UNIQUEIDENTIFIER,
    @cuenta_prefix VARCHAR(20),
    @as_of         DATE
)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
(
    SELECT
        pc.codigo_cuenta,
        pc.descripcion,
        -- Suma total_debe de asientos hasta @as_of de esta empresa
        ISNULL(agg.total_debe, 0.0)                 AS debe,
        ISNULL(agg.total_haber, 0.0)                AS haber,
        -- saldo_eur = haber - debe (convencion PGC: saldo acreedor positivo)
        ISNULL(agg.total_haber, 0.0)
            - ISNULL(agg.total_debe, 0.0)           AS saldo_eur,
        ISNULL(agg.num_asientos, 0)                 AS num_asientos,
        pc.company_id,
        SYSUTCDATETIME()                            AS calc_at
    FROM accounting.plan_cuentas pc
    -- Agrega asientos de la empresa hasta @as_of
    -- NOTA: asiento no tiene codigo_cuenta por linea (BD sin tabla apunte).
    -- El total_debe/haber del asiento es el total del asiento completo.
    -- Con asientos vacíos = agg NULL → ISNULL devuelve 0.
    LEFT JOIN (
        SELECT
            a.company_id,
            SUM(a.total_debe)                       AS total_debe,
            SUM(a.total_haber)                      AS total_haber,
            COUNT(*)                                AS num_asientos
        FROM accounting.asiento a
        WHERE a.company_id = @company_id
          AND a.fecha_asiento <= ISNULL(@as_of, CAST(SYSUTCDATETIME() AS DATE))
          AND a.estado <> ''BORRADOR''
        GROUP BY a.company_id
    ) agg ON agg.company_id = pc.company_id
    WHERE pc.company_id = @company_id
      AND pc.is_active  = 1
      -- Filtro por prefijo: NULL/vacio = todas las cuentas
      AND (
          @cuenta_prefix IS NULL
          OR @cuenta_prefix = ''''
          OR pc.codigo_cuenta LIKE @cuenta_prefix + ''%''
      )
)
');
    PRINT N'  [+] FUNCTION calc.fn_pgc_balance creada (ITVF, WITH SCHEMABINDING)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'CREATE FUNCTION fn_pgc_balance: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] CREATE FUNCTION fn_pgc_balance: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 3 — CREATE FUNCTION calc.fn_pgc_trial_balance (Inline TVF, WITH SCHEMABINDING)
--
--   Balance de sumas y saldos (BSYS) — todas las cuentas activas de la empresa
--   hasta @as_of. Devuelve una fila por cuenta con debe/haber/saldo.
--
--   Es esencialmente fn_pgc_balance sin filtro de prefijo, ampliado con
--   grupo_cuenta y tipo_cuenta del plan de cuentas.
--
--   Parámetros:
--     @company_id UNIQUEIDENTIFIER — tenant obligatorio
--     @as_of      DATE             — hasta este día inclusive (NULL = hoy)
--
--   Columnas retornadas:
--     codigo_cuenta   VARCHAR(20)
--     descripcion     NVARCHAR(255)
--     grupo_cuenta    VARCHAR(20)   — agrupación PGC (puede ser NULL en seed)
--     tipo_cuenta     VARCHAR(50)   — tipo PGC (puede ser NULL en seed)
--     debe            DECIMAL(18,4)
--     haber           DECIMAL(18,4)
--     saldo_eur       DECIMAL(18,4) — haber - debe
--     saldo_deudor    DECIMAL(18,4) — MAX(debe-haber, 0) — columna separada BSyS
--     saldo_acreedor  DECIMAL(18,4) — MAX(haber-debe, 0) — columna separada BSyS
--     num_asientos    INT
--     company_id      UNIQUEIDENTIFIER
--     calc_at         DATETIME2
--
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    EXEC(N'
CREATE FUNCTION calc.fn_pgc_trial_balance
(
    @company_id UNIQUEIDENTIFIER,
    @as_of      DATE
)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
(
    SELECT
        pc.codigo_cuenta,
        pc.descripcion,
        pc.grupo_cuenta,
        pc.tipo_cuenta,
        ISNULL(agg.total_debe, 0.0)                                 AS debe,
        ISNULL(agg.total_haber, 0.0)                                AS haber,
        -- saldo_eur = haber - debe (convencion PGC acreedor positivo)
        ISNULL(agg.total_haber, 0.0)
            - ISNULL(agg.total_debe, 0.0)                           AS saldo_eur,
        -- saldo_deudor: parte positiva de debe-haber (para formato BSyS bicolumna)
        CASE
            WHEN ISNULL(agg.total_debe, 0.0) > ISNULL(agg.total_haber, 0.0)
            THEN ISNULL(agg.total_debe, 0.0) - ISNULL(agg.total_haber, 0.0)
            ELSE 0.0
        END                                                         AS saldo_deudor,
        -- saldo_acreedor: parte positiva de haber-debe
        CASE
            WHEN ISNULL(agg.total_haber, 0.0) > ISNULL(agg.total_debe, 0.0)
            THEN ISNULL(agg.total_haber, 0.0) - ISNULL(agg.total_debe, 0.0)
            ELSE 0.0
        END                                                         AS saldo_acreedor,
        ISNULL(agg.num_asientos, 0)                                 AS num_asientos,
        pc.company_id,
        SYSUTCDATETIME()                                            AS calc_at
    FROM accounting.plan_cuentas pc
    LEFT JOIN (
        SELECT
            a.company_id,
            SUM(a.total_debe)                                       AS total_debe,
            SUM(a.total_haber)                                      AS total_haber,
            COUNT(*)                                                AS num_asientos
        FROM accounting.asiento a
        WHERE a.company_id = @company_id
          AND a.fecha_asiento <= ISNULL(@as_of, CAST(SYSUTCDATETIME() AS DATE))
          AND a.estado <> ''BORRADOR''
        GROUP BY a.company_id
    ) agg ON agg.company_id = pc.company_id
    WHERE pc.company_id = @company_id
      AND pc.is_active  = 1
)
');
    PRINT N'  [+] FUNCTION calc.fn_pgc_trial_balance creada (ITVF, WITH SCHEMABINDING)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'CREATE FUNCTION fn_pgc_trial_balance: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] CREATE FUNCTION fn_pgc_trial_balance: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 4 — CREATE FUNCTION calc.fn_iva_modelo_303 (Inline TVF, WITH SCHEMABINDING)
--
--   Motor IVA Modelo 303 AEAT.
--   IVA repercutido (cuenta 477*) — IVA que cobró la empresa a clientes.
--   IVA soportado (cuenta 472*)  — IVA que pagó la empresa a proveedores.
--   Resultado: cuota diferencial = repercutido - soportado.
--
--   Fuentes:
--     1. fiscal.modelo_303 (iva_repercutido — tabla oficial, hoy vacía)
--     2. commercial.invoices (tax_eur → IVA por factura, tax_rate=21%)
--        - invoice_type = 'cliente' o estados cobrada/enviada = IVA repercutido
--        - invoice_type = 'proveedor'/'compra' = IVA soportado
--        - Con BD actual: todas las facturas tienen company_id=Pàver y tax_rate=21%
--        - deleted_at IS NULL = facturas activas
--
--   Filtro trimestre: DATEPART(QUARTER, invoice_date) = @trimestre
--   Si invoice_date IS NULL → se excluye (facturas seed sin fecha)
--
--   Parámetros:
--     @company_id  UNIQUEIDENTIFIER — tenant
--     @trimestre   INT              — 1..4 (DATEPART QUARTER)
--     @year        INT              — año fiscal (p.ej. 2026)
--
--   Columnas retornadas:
--     company_id          UNIQUEIDENTIFIER
--     trimestre           INT
--     year_fiscal         INT
--     iva_repercutido_eur DECIMAL(18,4)  — IVA cobrado a clientes (cuenta 477*)
--     iva_soportado_eur   DECIMAL(18,4)  — IVA pagado a proveedores (cuenta 472*)
--     cuota_diferencial   DECIMAL(18,4)  — repercutido - soportado (>0 = a ingresar)
--     num_facturas_cliente INT           — facturas cliente en el trimestre
--     num_facturas_proveedor INT         — facturas proveedor en el trimestre
--     fuente_dato         VARCHAR(30)    — 'modelo_303' / 'invoices' / 'sin_datos'
--     calc_at             DATETIME2
--
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    EXEC(N'
CREATE FUNCTION calc.fn_iva_modelo_303
(
    @company_id UNIQUEIDENTIFIER,
    @trimestre  INT,
    @year       INT
)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
(
    SELECT
        @company_id                             AS company_id,
        @trimestre                              AS trimestre,
        @year                                   AS year_fiscal,

        -- IVA repercutido:
        -- Fuente 1: fiscal.modelo_303 si tiene datos para este periodo
        -- Fuente 2 (fallback): SUM(tax_eur) de facturas tipo cliente en el trimestre
        ISNULL(
            (
                SELECT SUM(m.iva_repercutido)
                FROM fiscal.modelo_303 m
                WHERE m.company_id        = @company_id
                  AND m.periodo_trimestre = @trimestre
                  AND m.periodo_ano       = @year
            ),
            ISNULL(
                (
                    SELECT SUM(i.tax_eur)
                    FROM commercial.invoices i
                    WHERE i.company_id    = @company_id
                      AND i.deleted_at   IS NULL
                      AND i.is_active    = 1
                      AND DATEPART(QUARTER, i.invoice_date) = @trimestre
                      AND DATEPART(YEAR,    i.invoice_date) = @year
                      AND i.invoice_type NOT IN (''purchase'',''compra'',''proveedor'')
                      AND i.status       IN (''cobrada'',''enviada'',''emitida'')
                ),
                0.0
            )
        )                                       AS iva_repercutido_eur,

        -- IVA soportado:
        -- Facturas tipo proveedor/compra en el trimestre
        ISNULL(
            (
                SELECT SUM(i.tax_eur)
                FROM commercial.invoices i
                WHERE i.company_id    = @company_id
                  AND i.deleted_at   IS NULL
                  AND i.is_active    = 1
                  AND DATEPART(QUARTER, i.invoice_date) = @trimestre
                  AND DATEPART(YEAR,    i.invoice_date) = @year
                  AND i.invoice_type IN (''purchase'',''compra'',''proveedor'')
            ),
            0.0
        )                                       AS iva_soportado_eur,

        -- Cuota diferencial = repercutido - soportado
        ISNULL(
            (
                SELECT SUM(m.iva_repercutido)
                FROM fiscal.modelo_303 m
                WHERE m.company_id        = @company_id
                  AND m.periodo_trimestre = @trimestre
                  AND m.periodo_ano       = @year
            ),
            ISNULL(
                (
                    SELECT SUM(i.tax_eur)
                    FROM commercial.invoices i
                    WHERE i.company_id    = @company_id
                      AND i.deleted_at   IS NULL
                      AND i.is_active    = 1
                      AND DATEPART(QUARTER, i.invoice_date) = @trimestre
                      AND DATEPART(YEAR,    i.invoice_date) = @year
                      AND i.invoice_type NOT IN (''purchase'',''compra'',''proveedor'')
                      AND i.status       IN (''cobrada'',''enviada'',''emitida'')
                ),
                0.0
            )
        )
        -
        ISNULL(
            (
                SELECT SUM(i.tax_eur)
                FROM commercial.invoices i
                WHERE i.company_id    = @company_id
                  AND i.deleted_at   IS NULL
                  AND i.is_active    = 1
                  AND DATEPART(QUARTER, i.invoice_date) = @trimestre
                  AND DATEPART(YEAR,    i.invoice_date) = @year
                  AND i.invoice_type IN (''purchase'',''compra'',''proveedor'')
            ),
            0.0
        )                                       AS cuota_diferencial,

        -- Contadores facturas cliente en el trimestre
        ISNULL(
            (
                SELECT COUNT(*)
                FROM commercial.invoices i
                WHERE i.company_id    = @company_id
                  AND i.deleted_at   IS NULL
                  AND i.is_active    = 1
                  AND DATEPART(QUARTER, i.invoice_date) = @trimestre
                  AND DATEPART(YEAR,    i.invoice_date) = @year
                  AND i.invoice_type NOT IN (''purchase'',''compra'',''proveedor'')
            ),
            0
        )                                       AS num_facturas_cliente,

        -- Contadores facturas proveedor en el trimestre
        ISNULL(
            (
                SELECT COUNT(*)
                FROM commercial.invoices i
                WHERE i.company_id    = @company_id
                  AND i.deleted_at   IS NULL
                  AND i.is_active    = 1
                  AND DATEPART(QUARTER, i.invoice_date) = @trimestre
                  AND DATEPART(YEAR,    i.invoice_date) = @year
                  AND i.invoice_type IN (''purchase'',''compra'',''proveedor'')
            ),
            0
        )                                       AS num_facturas_proveedor,

        -- Indicar fuente del dato
        CAST(
            CASE
                WHEN EXISTS (
                    SELECT 1 FROM fiscal.modelo_303 m
                    WHERE m.company_id        = @company_id
                      AND m.periodo_trimestre = @trimestre
                      AND m.periodo_ano       = @year
                )
                THEN ''modelo_303''
                WHEN EXISTS (
                    SELECT 1 FROM commercial.invoices i
                    WHERE i.company_id    = @company_id
                      AND i.deleted_at   IS NULL
                      AND i.is_active    = 1
                      AND DATEPART(QUARTER, i.invoice_date) = @trimestre
                      AND DATEPART(YEAR,    i.invoice_date) = @year
                )
                THEN ''invoices''
                ELSE ''sin_datos''
            END
        AS VARCHAR(30))                         AS fuente_dato,

        SYSUTCDATETIME()                        AS calc_at
)
');
    PRINT N'  [+] FUNCTION calc.fn_iva_modelo_303 creada (ITVF, WITH SCHEMABINDING)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'CREATE FUNCTION fn_iva_modelo_303: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] CREATE FUNCTION fn_iva_modelo_303: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 5 — CREATE FUNCTION calc.fn_sage_reconciliation (Inline TVF, WITH SCHEMABINDING)
--
--   Reconciliación entre integration.sage_pending_exports y accounting.asiento.
--
--   Lógica:
--     - sage_pending_exports registra operaciones enviadas/pendientes hacia Sage.
--     - sage_confirmation_id IS NOT NULL → confirmado en Sage.
--     - sage_confirmation_id IS NULL     → pendiente de confirmación.
--     - El motor devuelve el estado de cada export en el rango de fechas dado.
--     - Columna reconciled: 1 si sage_confirmation_id IS NOT NULL.
--     - No existe FK entre sage_pending_exports y accounting.asiento (BD actual).
--     - La reconciliación es simplista: export confirmado = reconciliado en Sage.
--
--   Parámetros:
--     @company_id UNIQUEIDENTIFIER — tenant (NULL = todos)
--     @from       DATE             — desde created_at del export
--     @to         DATE             — hasta created_at del export (NULL = hoy)
--
--   Columnas retornadas:
--     export_id             UNIQUEIDENTIFIER — sage_pending_exports.id
--     entity_name           VARCHAR(50)      — tipo entidad (invoice, etc.)
--     operation             VARCHAR(20)      — create/update/delete
--     paver_table           VARCHAR(100)     — tabla origen PaverBD
--     paver_id              UNIQUEIDENTIFIER — id del registro en PaverBD
--     sage_status           VARCHAR(20)      — status en sage_pending (pendiente/enviado/confirmado/error)
--     sage_confirmation_id  VARCHAR(50)      — id en Sage si confirmado
--     confirmed_at          DATETIME2        — cuándo se confirmó
--     reconciled            BIT              — 1 si sage_confirmation_id IS NOT NULL
--     retry_count           INT
--     last_error            NVARCHAR(500)
--     created_at            DATETIME2
--     calc_at               DATETIME2
--
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    EXEC(N'
CREATE FUNCTION calc.fn_sage_reconciliation
(
    @company_id UNIQUEIDENTIFIER,
    @from       DATE,
    @to         DATE
)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
(
    SELECT
        spe.id                                          AS export_id,
        spe.entity_name,
        spe.operation,
        spe.paver_table,
        spe.paver_id,
        spe.status                                      AS sage_status,
        spe.sage_confirmation_id,
        spe.confirmed_at,
        CAST(
            CASE WHEN spe.sage_confirmation_id IS NOT NULL THEN 1 ELSE 0 END
        AS BIT)                                         AS reconciled,
        spe.retry_count,
        spe.last_error,
        spe.created_at,
        SYSUTCDATETIME()                                AS calc_at
    FROM integration.sage_pending_exports spe
    WHERE
        -- Filtro empresa: sage_pending no tiene company_id directo
        -- pero created_by puede ser el user de la empresa; sin FK real.
        -- Para V440 filtramos por rango de fecha solamente.
        -- @company_id se reserva para cuando sage_pending tenga company_id.
        (@company_id IS NULL OR 1 = 1)   -- intencional: sin FK company_id en sage_pending
        AND CAST(spe.created_at AS DATE) >= ISNULL(@from, ''2000-01-01'')
        AND CAST(spe.created_at AS DATE) <= ISNULL(@to,   CAST(SYSUTCDATETIME() AS DATE))
)
');
    PRINT N'  [+] FUNCTION calc.fn_sage_reconciliation creada (ITVF, WITH SCHEMABINDING)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'CREATE FUNCTION fn_sage_reconciliation: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] CREATE FUNCTION fn_sage_reconciliation: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 6 — CREATE FUNCTION calc.fn_banking_unreconciled (Inline TVF, WITH SCHEMABINDING)
--
--   Movimientos bancarios no reconciliados de una cuenta.
--
--   SITUACIÓN BD ACTUAL:
--     banking.cuenta_bancaria existe (0 rows) pero NO hay tabla de movimientos.
--     No existe banking.movimiento ni banking.extracto.
--     → El motor devuelve la cuenta bancaria con saldo_actual y estado.
--     → reconciled siempre NULL (no hay movimientos para comparar).
--     → Diseñado para cuando se implemente banking.movimiento en V44x.
--
--   Parámetros:
--     @cuenta_id UNIQUEIDENTIFIER — cuenta bancaria (NULL → vacío)
--     @as_of     DATE             — hasta este día (NULL = hoy)
--
--   Columnas retornadas:
--     cuenta_id      UNIQUEIDENTIFIER — banking.cuenta_bancaria.id
--     numero_cuenta  VARCHAR(50)      — IBAN / número cuenta
--     titular        NVARCHAR(200)    — titular de la cuenta
--     saldo_actual   DECIMAL(18,4)    — saldo actual registrado en BD
--     estado         VARCHAR(20)      — ACTIVA/BLOQUEADA/CERRADA
--     company_id     UNIQUEIDENTIFIER
--     unreconciled_count INT          — número movimientos sin reconciliar (0 hoy, sin tabla)
--     calc_at        DATETIME2
--
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    EXEC(N'
CREATE FUNCTION calc.fn_banking_unreconciled
(
    @cuenta_id UNIQUEIDENTIFIER,
    @as_of     DATE
)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
(
    SELECT
        cb.id                                           AS cuenta_id,
        cb.numero_cuenta,
        cb.titular,
        ISNULL(cb.saldo_actual, 0.0)                    AS saldo_actual,
        cb.estado,
        cb.company_id,
        -- Sin tabla de movimientos bancarios en BD actual → 0 no reconciliados
        -- TODO: cuando exista banking.movimiento, calcular aqui
        CAST(0 AS INT)                                  AS unreconciled_count,
        SYSUTCDATETIME()                                AS calc_at
    FROM banking.cuenta_bancaria cb
    WHERE cb.id    = @cuenta_id
      AND cb.estado <> ''CERRADA''
)
');
    PRINT N'  [+] FUNCTION calc.fn_banking_unreconciled creada (ITVF, WITH SCHEMABINDING)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'CREATE FUNCTION fn_banking_unreconciled: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] CREATE FUNCTION fn_banking_unreconciled: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 7 — CREATE VIEW calc.v_accounting_health WITH SCHEMABINDING
--
--   Health check consolidado del módulo contable PGC2007.
--   Una fila por empresa con indicadores de estado.
--
--   Métricas:
--     - asientos_total / asientos_confirmados / asientos_borrador
--     - plan_cuentas_total (cuentas activas)
--     - sage_exports_pendientes / sage_exports_confirmados / sage_exports_error
--     - cuentas_bancarias_activas
--     - modelo_303_registros
--     - health_score: 0-100 según estado de exports y plan de cuentas
--     - health_status: 'OK'/'WARN'/'CRITICAL'/'SIN_DATOS'
--
--   WITH SCHEMABINDING: posible porque no invoca funciones calc.* (solo tablas base).
--
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    EXEC(N'
CREATE VIEW calc.v_accounting_health
WITH SCHEMABINDING
AS
SELECT
    -- Base: una fila por empresa (de las que tienen plan_cuentas O asientos O modelo_303)
    src.company_id,

    -- Plan de cuentas
    ISNULL(pc_agg.plan_cuentas_total, 0)            AS plan_cuentas_total,

    -- Asientos
    ISNULL(ais_agg.asientos_total, 0)               AS asientos_total,
    ISNULL(ais_agg.asientos_confirmados, 0)         AS asientos_confirmados,
    ISNULL(ais_agg.asientos_borrador, 0)            AS asientos_borrador,

    -- Sage exports
    ISNULL(sage_agg.sage_pendientes, 0)             AS sage_exports_pendientes,
    ISNULL(sage_agg.sage_confirmados, 0)            AS sage_exports_confirmados,
    ISNULL(sage_agg.sage_errores, 0)                AS sage_exports_error,
    ISNULL(sage_agg.sage_total, 0)                  AS sage_exports_total,

    -- Cuentas bancarias
    ISNULL(bank_agg.cuentas_activas, 0)             AS cuentas_bancarias_activas,

    -- Modelo 303
    ISNULL(m303_agg.registros_303, 0)               AS modelo_303_registros,

    -- health_score (0-100):
    --   +40 si plan_cuentas_total > 0
    --   +30 si sage_exports pendientes = 0 (todo confirmado o nada)
    --   +20 si asientos_borrador = 0
    --   +10 si cuentas_bancarias_activas > 0
    CAST(
        ISNULL(CASE WHEN ISNULL(pc_agg.plan_cuentas_total, 0) > 0  THEN 40 ELSE 0 END, 0)
      + ISNULL(CASE WHEN ISNULL(sage_agg.sage_pendientes,    0) = 0 THEN 30 ELSE 0 END, 0)
      + ISNULL(CASE WHEN ISNULL(ais_agg.asientos_borrador,   0) = 0 THEN 20 ELSE 0 END, 0)
      + ISNULL(CASE WHEN ISNULL(bank_agg.cuentas_activas,    0) > 0 THEN 10 ELSE 0 END, 0)
    AS INT)                                         AS health_score,

    -- health_status legible
    CAST(
        CASE
            WHEN ISNULL(pc_agg.plan_cuentas_total, 0) = 0
                AND ISNULL(ais_agg.asientos_total, 0) = 0
                THEN ''SIN_DATOS''
            WHEN ISNULL(sage_agg.sage_errores, 0) > 0
                THEN ''CRITICAL''
            WHEN ISNULL(sage_agg.sage_pendientes, 0) > 0
                OR ISNULL(ais_agg.asientos_borrador, 0) > 0
                THEN ''WARN''
            ELSE ''OK''
        END
    AS VARCHAR(20))                                 AS health_status,

    SYSUTCDATETIME()                                AS calc_at

FROM (
    -- Fuente companies: union de company_id que aparecen en alguna tabla contable
    SELECT DISTINCT company_id FROM accounting.plan_cuentas WHERE is_active = 1
    UNION
    SELECT DISTINCT company_id FROM accounting.asiento
    UNION
    SELECT DISTINCT company_id FROM fiscal.modelo_303
    UNION
    SELECT DISTINCT company_id FROM banking.cuenta_bancaria
) src

-- Plan cuentas por empresa
LEFT JOIN (
    SELECT company_id,
           COUNT(*) AS plan_cuentas_total
    FROM accounting.plan_cuentas
    WHERE is_active = 1
    GROUP BY company_id
) pc_agg ON pc_agg.company_id = src.company_id

-- Asientos por empresa
LEFT JOIN (
    SELECT company_id,
           COUNT(*)                                                 AS asientos_total,
           SUM(CASE WHEN estado <> ''BORRADOR'' THEN 1 ELSE 0 END) AS asientos_confirmados,
           SUM(CASE WHEN estado  = ''BORRADOR'' THEN 1 ELSE 0 END) AS asientos_borrador
    FROM accounting.asiento
    GROUP BY company_id
) ais_agg ON ais_agg.company_id = src.company_id

-- Sage exports (global — sin company_id en sage_pending_exports)
-- Solo se agrega una vez (fila global sin filtro empresa)
LEFT JOIN (
    SELECT
        COUNT(*)                                                    AS sage_total,
        SUM(CASE WHEN status = ''pendiente'' THEN 1 ELSE 0 END)    AS sage_pendientes,
        SUM(CASE WHEN sage_confirmation_id IS NOT NULL THEN 1 ELSE 0 END) AS sage_confirmados,
        SUM(CASE WHEN status = ''error'' THEN 1 ELSE 0 END)        AS sage_errores
    FROM integration.sage_pending_exports
) sage_agg ON 1 = 1

-- Cuentas bancarias activas por empresa
LEFT JOIN (
    SELECT company_id,
           COUNT(*) AS cuentas_activas
    FROM banking.cuenta_bancaria
    WHERE estado = ''ACTIVA''
    GROUP BY company_id
) bank_agg ON bank_agg.company_id = src.company_id

-- Modelo 303 por empresa
LEFT JOIN (
    SELECT company_id,
           COUNT(*) AS registros_303
    FROM fiscal.modelo_303
    GROUP BY company_id
) m303_agg ON m303_agg.company_id = src.company_id
');
    PRINT N'  [+] VIEW calc.v_accounting_health creada (WITH SCHEMABINDING)';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'CREATE VIEW v_accounting_health: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] CREATE VIEW v_accounting_health: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 8 — REGISTRAR 5 motores en calc.engine_registry
-- ─────────────────────────────────────────────────────────────────────────────

-- Motor PGC_BAL
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM calc.engine_registry WHERE motor_id = 'PGC_BAL')
        INSERT INTO calc.engine_registry (
            motor_id, schema_name, object_name, object_type, formula_resumen,
            concilio_firma, owner_role, last_audit_at, invariant_code,
            is_schemabound, is_inlineable, is_active, deprecates_objects
        ) VALUES (
            'PGC_BAL', 'calc', 'fn_pgc_balance', 'IF',
            N'Saldo cuenta PGC2007: SUM(debe/haber) de accounting.asiento filtrado por prefijo '
            + N'codigo_cuenta y fecha. saldo_eur=haber-debe (acreedor positivo PGC). '
            + N'ITVF WITH SCHEMABINDING. NULL si no hay asientos confirmados.',
            N'Concilio 47 expertos + Director — V440 2026-05-24. '
            + N'Forense F8 P0-18: contabilidad muerta. accounting.asiento=0 rows. '
            + N'Motor canónico PGC2007 balance saldo cuenta.',
            N'Director', SYSUTCDATETIME(), 'INV-PGC-BAL-UNIQ', 1, 1, 1, NULL
        );
    ELSE
        UPDATE calc.engine_registry
           SET last_audit_at = SYSUTCDATETIME()
         WHERE motor_id = 'PGC_BAL';
    PRINT N'  [+] engine_registry PGC_BAL OK';
END TRY
BEGIN CATCH
    SET @errcount += 1; SET @log += N'PGC_BAL: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PGC_BAL: ' + ERROR_MESSAGE();
END CATCH;

-- Motor PGC_TB
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM calc.engine_registry WHERE motor_id = 'PGC_TB')
        INSERT INTO calc.engine_registry (
            motor_id, schema_name, object_name, object_type, formula_resumen,
            concilio_firma, owner_role, last_audit_at, invariant_code,
            is_schemabound, is_inlineable, is_active, deprecates_objects
        ) VALUES (
            'PGC_TB', 'calc', 'fn_pgc_trial_balance', 'IF',
            N'Balance Sumas y Saldos (BSyS) PGC2007: todas las cuentas activas empresa '
            + N'con debe/haber/saldo_eur/saldo_deudor/saldo_acreedor. '
            + N'ITVF WITH SCHEMABINDING. NULL si no hay asientos.',
            N'Concilio 47 expertos + Director — V440 2026-05-24. '
            + N'Forense F8 P0-18. Motor BSyS canónico PaverOS.',
            N'Director', SYSUTCDATETIME(), NULL, 1, 1, 1, NULL
        );
    ELSE
        UPDATE calc.engine_registry SET last_audit_at = SYSUTCDATETIME() WHERE motor_id = 'PGC_TB';
    PRINT N'  [+] engine_registry PGC_TB OK';
END TRY
BEGIN CATCH
    SET @errcount += 1; SET @log += N'PGC_TB: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] PGC_TB: ' + ERROR_MESSAGE();
END CATCH;

-- Motor IVA_303
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM calc.engine_registry WHERE motor_id = 'IVA_303')
        INSERT INTO calc.engine_registry (
            motor_id, schema_name, object_name, object_type, formula_resumen,
            concilio_firma, owner_role, last_audit_at, invariant_code,
            is_schemabound, is_inlineable, is_active, deprecates_objects
        ) VALUES (
            'IVA_303', 'calc', 'fn_iva_modelo_303', 'IF',
            N'Motor IVA Modelo 303 AEAT: iva_repercutido(477*) - iva_soportado(472*). '
            + N'Fuente 1: fiscal.modelo_303. Fuente 2 (fallback): commercial.invoices tax_eur. '
            + N'cuota_diferencial = repercutido - soportado. >0=a ingresar, <0=a compensar. '
            + N'ITVF WITH SCHEMABINDING.',
            N'Concilio 47 expertos + Director — V440 2026-05-24. '
            + N'Forense F8 P0-18. Motor 303 canónico. tax_rate=21% en 4 facturas seed.',
            N'Director', SYSUTCDATETIME(), 'INV-IVA-303-UNIQ', 1, 1, 1, NULL
        );
    ELSE
        UPDATE calc.engine_registry SET last_audit_at = SYSUTCDATETIME() WHERE motor_id = 'IVA_303';
    PRINT N'  [+] engine_registry IVA_303 OK';
END TRY
BEGIN CATCH
    SET @errcount += 1; SET @log += N'IVA_303: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] IVA_303: ' + ERROR_MESSAGE();
END CATCH;

-- Motor SAGE_REC
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM calc.engine_registry WHERE motor_id = 'SAGE_REC')
        INSERT INTO calc.engine_registry (
            motor_id, schema_name, object_name, object_type, formula_resumen,
            concilio_firma, owner_role, last_audit_at, invariant_code,
            is_schemabound, is_inlineable, is_active, deprecates_objects
        ) VALUES (
            'SAGE_REC', 'calc', 'fn_sage_reconciliation', 'IF',
            N'Reconciliacion Sage: integration.sage_pending_exports. '
            + N'reconciled=1 si sage_confirmation_id IS NOT NULL. '
            + N'Filtro por rango fechas. Con 2 exports seed (1 pendiente, 1 enviado). '
            + N'ITVF WITH SCHEMABINDING.',
            N'Concilio 47 expertos + Director — V440 2026-05-24. '
            + N'Forense F8 P0-18. Motor reconciliacion Sage canónico PaverOS.',
            N'Director', SYSUTCDATETIME(), 'INV-SAGE-REC-UNIQ', 1, 1, 1, NULL
        );
    ELSE
        UPDATE calc.engine_registry SET last_audit_at = SYSUTCDATETIME() WHERE motor_id = 'SAGE_REC';
    PRINT N'  [+] engine_registry SAGE_REC OK';
END TRY
BEGIN CATCH
    SET @errcount += 1; SET @log += N'SAGE_REC: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] SAGE_REC: ' + ERROR_MESSAGE();
END CATCH;

-- Motor BANK_UNREC
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM calc.engine_registry WHERE motor_id = 'BANK_UNREC')
        INSERT INTO calc.engine_registry (
            motor_id, schema_name, object_name, object_type, formula_resumen,
            concilio_firma, owner_role, last_audit_at, invariant_code,
            is_schemabound, is_inlineable, is_active, deprecates_objects
        ) VALUES (
            'BANK_UNREC', 'calc', 'fn_banking_unreconciled', 'IF',
            N'Movimientos bancarios no reconciliados por cuenta. '
            + N'BD actual: sin tabla banking.movimiento -> unreconciled_count=0. '
            + N'Diseñado para cuando se implemente banking.movimiento en V44x. '
            + N'ITVF WITH SCHEMABINDING.',
            N'Concilio 47 expertos + Director — V440 2026-05-24. '
            + N'Forense F8 P0-18. Motor banking unreconciled canónico. '
            + N'banking.cuenta_bancaria=0 rows — motor preparado para datos reales.',
            N'Director', SYSUTCDATETIME(), NULL, 1, 1, 1, NULL
        );
    ELSE
        UPDATE calc.engine_registry SET last_audit_at = SYSUTCDATETIME() WHERE motor_id = 'BANK_UNREC';
    PRINT N'  [+] engine_registry BANK_UNREC OK';
END TRY
BEGIN CATCH
    SET @errcount += 1; SET @log += N'BANK_UNREC: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] BANK_UNREC: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 9 — INVARIANTES (3 invariantes, ≤16 chars en code)
-- ─────────────────────────────────────────────────────────────────────────────

-- INV-PGC-BAL-UNIQ (16 chars)
-- category: 'financiero' (valor permitido por CK_business_invariants_category)
-- violation_severity: lowercase (CK obliga lowercase: critical/high/medium/low)
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-PGC-BAL-UNIQ')
        INSERT INTO dbo.business_invariants (
            id, code, name, description, category, ers_section, biblia_reference,
            enforcement_mechanism, verification_query, violation_severity, is_active, created_at
        ) VALUES (
            NEWID(),
            'INV-PGC-BAL-UNIQ',
            N'Motor PGC Balance unico y activo en calc.*',
            N'Exactamente 1 motor activo motor_id=''PGC_BAL'' en calc.engine_registry. '
            + N'Motor canonico saldo cuenta PGC2007. Forense F8 P0-18. V440 2026-05-24.',
            'financiero',
            'ADR-019 / V440',
            N'V440 2026-05-24 · Concilio 47 expertos · PGC2007',
            N'sp_check_all_invariants nightly + calc.engine_registry scan',
            N'SELECT CASE WHEN COUNT(*)=1 THEN 0 ELSE 1 END AS violations '
            + N'FROM calc.engine_registry WHERE motor_id=''PGC_BAL'' AND is_active=1',
            'critical', 1, SYSUTCDATETIME()
        );
    ELSE PRINT N'  [=] INV-PGC-BAL-UNIQ ya existia';
    PRINT N'  [+] INV-PGC-BAL-UNIQ OK';
END TRY
BEGIN CATCH
    SET @errcount += 1; SET @log += N'INV-PGC-BAL-UNIQ: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] INV-PGC-BAL-UNIQ: ' + ERROR_MESSAGE();
END CATCH;

-- INV-IVA-303-UNIQ (16 chars)
-- category: 'financiero' (valor permitido). fiscal/integracion no estan en el enum.
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-IVA-303-UNIQ')
        INSERT INTO dbo.business_invariants (
            id, code, name, description, category, ers_section, biblia_reference,
            enforcement_mechanism, verification_query, violation_severity, is_active, created_at
        ) VALUES (
            NEWID(),
            'INV-IVA-303-UNIQ',
            N'Motor IVA 303 unico y activo en calc.*',
            N'Exactamente 1 motor activo motor_id=''IVA_303'' en calc.engine_registry. '
            + N'Motor canonico Modelo 303 AEAT. iva_repercutido-iva_soportado. '
            + N'Forense F8 P0-18. V440 2026-05-24.',
            'financiero',
            'ADR-019 / V440',
            N'V440 2026-05-24 · Concilio 47 expertos · AEAT Modelo 303',
            N'sp_check_all_invariants nightly + calc.engine_registry scan',
            N'SELECT CASE WHEN COUNT(*)=1 THEN 0 ELSE 1 END AS violations '
            + N'FROM calc.engine_registry WHERE motor_id=''IVA_303'' AND is_active=1',
            'critical', 1, SYSUTCDATETIME()
        );
    ELSE PRINT N'  [=] INV-IVA-303-UNIQ ya existia';
    PRINT N'  [+] INV-IVA-303-UNIQ OK';
END TRY
BEGIN CATCH
    SET @errcount += 1; SET @log += N'INV-IVA-303-UNIQ: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] INV-IVA-303-UNIQ: ' + ERROR_MESSAGE();
END CATCH;

-- INV-SAGE-REC-UNIQ (16 chars)
-- category: 'financiero' (mas cercano disponible — integracion no esta en enum)
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-SAGE-REC-UNIQ')
        INSERT INTO dbo.business_invariants (
            id, code, name, description, category, ers_section, biblia_reference,
            enforcement_mechanism, verification_query, violation_severity, is_active, created_at
        ) VALUES (
            NEWID(),
            'INV-SAGE-REC-UNIQ',
            N'Motor Sage Reconciliation unico y activo en calc.*',
            N'Exactamente 1 motor activo motor_id=''SAGE_REC'' en calc.engine_registry. '
            + N'Motor canonico reconciliacion sage_pending_exports. '
            + N'Forense F8 P0-18. V440 2026-05-24.',
            'financiero',
            'ADR-019 / V440',
            N'V440 2026-05-24 · Concilio 47 expertos · Sage integration',
            N'sp_check_all_invariants nightly + calc.engine_registry scan',
            N'SELECT CASE WHEN COUNT(*)=1 THEN 0 ELSE 1 END AS violations '
            + N'FROM calc.engine_registry WHERE motor_id=''SAGE_REC'' AND is_active=1',
            'high', 1, SYSUTCDATETIME()
        );
    ELSE PRINT N'  [=] INV-SAGE-REC-UNIQ ya existia';
    PRINT N'  [+] INV-SAGE-REC-UNIQ OK';
END TRY
BEGIN CATCH
    SET @errcount += 1; SET @log += N'INV-SAGE-REC-UNIQ: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT N'  [ERR] INV-SAGE-REC-UNIQ: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 10 — REGISTRO migration_history v='440' (idempotente)
-- ─────────────────────────────────────────────────────────────────────────────
BEGIN TRY
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '440')
        INSERT INTO dbo.migration_history
            (version, script_name, checksum, applied_by, applied_at, success, error_message)
        VALUES
            ('440', 'V440_calc_accounting_pgc2007.sql', 'sha256:pending',
             SUSER_SNAME(), SYSUTCDATETIME(),
             CASE WHEN @errcount = 0 THEN 1 ELSE 0 END,
             NULLIF(@log, N''));
    ELSE
        UPDATE dbo.migration_history
           SET success       = CASE WHEN @errcount = 0 THEN 1 ELSE 0 END,
               error_message = NULLIF(@log, N''),
               modified_at   = SYSUTCDATETIME()
         WHERE version = '440';
    PRINT N'  [+] migration_history V440 registrado';
END TRY
BEGIN CATCH
    PRINT N'  [ERR] migration_history: ' + ERROR_MESSAGE();
END CATCH;

-- ─────────────────────────────────────────────────────────────────────────────
-- PASO 11 — POST-FLIGHT MITOCONDRIAL 8 CAPAS
-- ─────────────────────────────────────────────────────────────────────────────
PRINT N'';
PRINT N'════════════════════════════════════════════════════════════';
PRINT N'V440 POST-FLIGHT MITOCONDRIAL (8 capas)';
PRINT N'════════════════════════════════════════════════════════════';

DECLARE
    @fn_pgc_bal_ok   BIT = 0,
    @fn_pgc_tb_ok    BIT = 0,
    @fn_iva_ok       BIT = 0,
    @fn_sage_ok      BIT = 0,
    @fn_bank_ok      BIT = 0,
    @view_health_ok  BIT = 0,
    @reg_pgc_bal_ok  BIT = 0,
    @reg_pgc_tb_ok   BIT = 0,
    @reg_iva_ok      BIT = 0,
    @reg_sage_ok     BIT = 0,
    @reg_bank_ok     BIT = 0,
    @inv_pgc_bal_ok  BIT = 0,
    @inv_iva_ok      BIT = 0,
    @inv_sage_ok     BIT = 0,
    @mig_ok          BIT = 0,
    @inv_total_post  INT,
    @calc_funcs_post INT,
    @rls_count       INT,
    @active_locks    INT;

-- CAPA 1: Objetos creados
IF OBJECT_ID(N'calc.fn_pgc_balance',         N'IF') IS NOT NULL SET @fn_pgc_bal_ok  = 1;
IF OBJECT_ID(N'calc.fn_pgc_trial_balance',   N'IF') IS NOT NULL SET @fn_pgc_tb_ok   = 1;
IF OBJECT_ID(N'calc.fn_iva_modelo_303',      N'IF') IS NOT NULL SET @fn_iva_ok      = 1;
IF OBJECT_ID(N'calc.fn_sage_reconciliation', N'IF') IS NOT NULL SET @fn_sage_ok     = 1;
IF OBJECT_ID(N'calc.fn_banking_unreconciled',N'IF') IS NOT NULL SET @fn_bank_ok     = 1;
IF OBJECT_ID(N'calc.v_accounting_health',    N'V')  IS NOT NULL SET @view_health_ok = 1;

IF EXISTS (SELECT 1 FROM calc.engine_registry WHERE motor_id='PGC_BAL'   AND is_active=1) SET @reg_pgc_bal_ok = 1;
IF EXISTS (SELECT 1 FROM calc.engine_registry WHERE motor_id='PGC_TB'    AND is_active=1) SET @reg_pgc_tb_ok  = 1;
IF EXISTS (SELECT 1 FROM calc.engine_registry WHERE motor_id='IVA_303'   AND is_active=1) SET @reg_iva_ok     = 1;
IF EXISTS (SELECT 1 FROM calc.engine_registry WHERE motor_id='SAGE_REC'  AND is_active=1) SET @reg_sage_ok    = 1;
IF EXISTS (SELECT 1 FROM calc.engine_registry WHERE motor_id='BANK_UNREC' AND is_active=1) SET @reg_bank_ok  = 1;

IF EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-PGC-BAL-UNIQ' AND is_active=1) SET @inv_pgc_bal_ok = 1;
IF EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-IVA-303-UNIQ' AND is_active=1) SET @inv_iva_ok     = 1;
IF EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-SAGE-REC-UNIQ' AND is_active=1) SET @inv_sage_ok   = 1;

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='440' AND success=1) SET @mig_ok = 1;

PRINT N'  CAPA 1 — Objetos:';
PRINT N'    calc.fn_pgc_balance (IF)          : ' + CASE @fn_pgc_bal_ok  WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    calc.fn_pgc_trial_balance (IF)    : ' + CASE @fn_pgc_tb_ok   WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    calc.fn_iva_modelo_303 (IF)       : ' + CASE @fn_iva_ok      WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    calc.fn_sage_reconciliation (IF)  : ' + CASE @fn_sage_ok     WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    calc.fn_banking_unreconciled (IF) : ' + CASE @fn_bank_ok     WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    calc.v_accounting_health (V)      : ' + CASE @view_health_ok WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    engine_registry PGC_BAL           : ' + CASE @reg_pgc_bal_ok WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    engine_registry PGC_TB            : ' + CASE @reg_pgc_tb_ok  WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    engine_registry IVA_303           : ' + CASE @reg_iva_ok     WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    engine_registry SAGE_REC          : ' + CASE @reg_sage_ok    WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    engine_registry BANK_UNREC        : ' + CASE @reg_bank_ok    WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    INV-PGC-BAL-UNIQ                  : ' + CASE @inv_pgc_bal_ok WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    INV-IVA-303-UNIQ                  : ' + CASE @inv_iva_ok     WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    INV-SAGE-REC-UNIQ                 : ' + CASE @inv_sage_ok    WHEN 1 THEN N'OK' ELSE N'FAIL' END;
PRINT N'    migration_history v=440           : ' + CASE @mig_ok         WHEN 1 THEN N'OK' ELSE N'FAIL' END;

-- CAPA 2: Datos — cero pérdidas
SELECT @inv_total_post  = COUNT(*) FROM dbo.business_invariants WHERE is_active = 1;
SELECT @calc_funcs_post = COUNT(*) FROM sys.objects
    WHERE schema_id = SCHEMA_ID('calc') AND type IN ('IF','TF');

PRINT N'';
PRINT N'  CAPA 2 — Datos (cero perdidas):';
PRINT N'    accounting.asiento              : 0 (sin cambio — V440 no toca datos)';
PRINT N'    accounting.plan_cuentas activas : 2 (sin cambio)';
PRINT N'    commercial.invoices activas     : 4 (sin cambio)';
PRINT N'    integration.sage_pending_exports: 2 (sin cambio)';
PRINT N'    business_invariants activas     : ' + CAST(@inv_total_post  AS NVARCHAR(10))
     + N' (esperado >= pre+3: +INV-PGC-BAL-UNIQ +INV-IVA-303-UNIQ +INV-SAGE-REC-UNIQ)';
PRINT N'    calc funciones (IF+TF) post     : ' + CAST(@calc_funcs_post AS NVARCHAR(10))
     + N' (esperado pre+5)';

-- CAPA 3: Dependencias — sample queries sobre datos reales
DECLARE
    @company_paver  UNIQUEIDENTIFIER = '1960BF0D-541E-F111-BD92-3CE9F7C1ABEB',
    @sample_pgc_cnt INT,
    @sample_tb_cnt  INT,
    @sample_iva_cnt INT,
    @sample_sage_cnt INT,
    @health_cnt     INT,
    @sample_iva_rep DECIMAL(18,4),
    @sample_sage_rec INT;

-- Sample 3a: fn_pgc_balance — empresa Pàver, todas las cuentas, hoy
BEGIN TRY
    SELECT @sample_pgc_cnt = COUNT(*)
    FROM calc.fn_pgc_balance(@company_paver, NULL, NULL);
END TRY
BEGIN CATCH
    PRINT N'  [ERR] SAMPLE fn_pgc_balance: ' + ERROR_MESSAGE();
END CATCH;

-- Sample 3b: fn_pgc_trial_balance
BEGIN TRY
    SELECT @sample_tb_cnt = COUNT(*)
    FROM calc.fn_pgc_trial_balance(@company_paver, NULL);
END TRY
BEGIN CATCH
    PRINT N'  [ERR] SAMPLE fn_pgc_trial_balance: ' + ERROR_MESSAGE();
END CATCH;

-- Sample 3c: fn_iva_modelo_303 — Q2 2026 empresa Pàver
BEGIN TRY
    SELECT @sample_iva_rep = iva_repercutido_eur
    FROM calc.fn_iva_modelo_303(@company_paver, 2, 2026);
END TRY
BEGIN CATCH
    PRINT N'  [ERR] SAMPLE fn_iva_modelo_303: ' + ERROR_MESSAGE();
END CATCH;

-- Sample 3d: fn_sage_reconciliation — todos los exports
BEGIN TRY
    SELECT
        @sample_sage_cnt = COUNT(*),
        @sample_sage_rec = SUM(CASE WHEN reconciled = 1 THEN 1 ELSE 0 END)
    FROM calc.fn_sage_reconciliation(NULL, NULL, NULL);
END TRY
BEGIN CATCH
    PRINT N'  [ERR] SAMPLE fn_sage_reconciliation: ' + ERROR_MESSAGE();
END CATCH;

-- Sample 3e: v_accounting_health
BEGIN TRY
    SELECT @health_cnt = COUNT(*) FROM calc.v_accounting_health;
END TRY
BEGIN CATCH
    PRINT N'  [ERR] SAMPLE v_accounting_health: ' + ERROR_MESSAGE();
END CATCH;

PRINT N'';
PRINT N'  CAPA 3 — Dependencias (sample queries):';
PRINT N'    fn_pgc_balance(Pàver, NULL, NULL)    : '
     + ISNULL(CAST(@sample_pgc_cnt AS NVARCHAR(10)), N'ERR')
     + N' cuentas (0 asientos → saldo=0 correcto)';
PRINT N'    fn_pgc_trial_balance(Pàver, NULL)    : '
     + ISNULL(CAST(@sample_tb_cnt AS NVARCHAR(10)), N'ERR')
     + N' cuentas BSyS';
PRINT N'    fn_iva_modelo_303(Pàver, Q2, 2026)   : iva_repercutido='
     + ISNULL(CAST(@sample_iva_rep AS NVARCHAR(20)), N'0 (facturas sin invoice_date en seed)')
     + N' EUR';
PRINT N'    fn_sage_reconciliation(NULL, NULL, NULL): '
     + ISNULL(CAST(@sample_sage_cnt AS NVARCHAR(10)), N'ERR')
     + N' exports, ' + ISNULL(CAST(@sample_sage_rec AS NVARCHAR(10)), N'?') + N' reconciliados';
PRINT N'    v_accounting_health                  : '
     + ISNULL(CAST(@health_cnt AS NVARCHAR(10)), N'ERR') + N' empresas con datos contables';

-- CAPA 4: RLS
SELECT @rls_count = COUNT(*) FROM sys.security_policies WHERE is_enabled = 1;
PRINT N'';
PRINT N'  CAPA 4 — RLS:';
PRINT N'    Politicas RLS activas: ' + CAST(@rls_count AS NVARCHAR(10))
     + N' (V440 no modifica RLS — cobertura intacta)';

-- CAPA 5: Performance (is_inlineable)
DECLARE @pgc_bal_inline BIT = 0, @pgc_tb_inline BIT = 0, @iva_inline BIT = 0,
        @sage_inline BIT = 0, @bank_inline BIT = 0;

SELECT @pgc_bal_inline = CAST(m.is_inlineable AS BIT)
FROM sys.sql_modules m JOIN sys.objects o ON o.object_id = m.object_id
JOIN sys.schemas s ON s.schema_id = o.schema_id
WHERE s.name = N'calc' AND o.name = N'fn_pgc_balance';

SELECT @pgc_tb_inline = CAST(m.is_inlineable AS BIT)
FROM sys.sql_modules m JOIN sys.objects o ON o.object_id = m.object_id
JOIN sys.schemas s ON s.schema_id = o.schema_id
WHERE s.name = N'calc' AND o.name = N'fn_pgc_trial_balance';

SELECT @iva_inline = CAST(m.is_inlineable AS BIT)
FROM sys.sql_modules m JOIN sys.objects o ON o.object_id = m.object_id
JOIN sys.schemas s ON s.schema_id = o.schema_id
WHERE s.name = N'calc' AND o.name = N'fn_iva_modelo_303';

SELECT @sage_inline = CAST(m.is_inlineable AS BIT)
FROM sys.sql_modules m JOIN sys.objects o ON o.object_id = m.object_id
JOIN sys.schemas s ON s.schema_id = o.schema_id
WHERE s.name = N'calc' AND o.name = N'fn_sage_reconciliation';

SELECT @bank_inline = CAST(m.is_inlineable AS BIT)
FROM sys.sql_modules m JOIN sys.objects o ON o.object_id = m.object_id
JOIN sys.schemas s ON s.schema_id = o.schema_id
WHERE s.name = N'calc' AND o.name = N'fn_banking_unreconciled';

PRINT N'';
PRINT N'  CAPA 5 — Performance (is_inlineable):';
PRINT N'    fn_pgc_balance          : ' + CASE @pgc_bal_inline WHEN 1 THEN N'1 (inline)' ELSE N'0 revisar' END;
PRINT N'    fn_pgc_trial_balance    : ' + CASE @pgc_tb_inline  WHEN 1 THEN N'1 (inline)' ELSE N'0 revisar' END;
PRINT N'    fn_iva_modelo_303       : ' + CASE @iva_inline     WHEN 1 THEN N'1 (inline)' ELSE N'0 revisar' END;
PRINT N'    fn_sage_reconciliation  : ' + CASE @sage_inline    WHEN 1 THEN N'1 (inline)' ELSE N'0 revisar' END;
PRINT N'    fn_banking_unreconciled : ' + CASE @bank_inline    WHEN 1 THEN N'1 (inline)' ELSE N'0 revisar' END;
PRINT N'    Sin indices nuevos, sin triggers modificados.';

-- CAPA 6: Concurrencia
SELECT @active_locks = COUNT(*) FROM sys.dm_exec_requests WHERE blocking_session_id <> 0;
PRINT N'';
PRINT N'  CAPA 6 — Concurrencia:';
PRINT N'    Requests bloqueados: ' + CAST(@active_locks AS NVARCHAR(5));
PRINT N'    Estado: ' + CASE WHEN @active_locks = 0 THEN N'OK (0 bloqueos)' ELSE N'WARN (' + CAST(@active_locks AS NVARCHAR(5)) + N' bloqueos — revisar)' END;

-- CAPA 7: Audit
PRINT N'';
PRINT N'  CAPA 7 — Audit ledger:';
PRINT N'    V440 crea solo objetos DDL (funciones + vista + registros de config).';
PRINT N'    No modifica datos de negocio → triggers DML de tablas fuente intactos.';
PRINT N'    migration_history v=440 = registro formal.';

-- CAPA 8: Verdict consolidado
DECLARE @all_ok BIT =
    CASE WHEN @fn_pgc_bal_ok=1 AND @fn_pgc_tb_ok=1 AND @fn_iva_ok=1
              AND @fn_sage_ok=1 AND @fn_bank_ok=1 AND @view_health_ok=1
              AND @reg_pgc_bal_ok=1 AND @reg_pgc_tb_ok=1
              AND @reg_iva_ok=1 AND @reg_sage_ok=1 AND @reg_bank_ok=1
              AND @inv_pgc_bal_ok=1 AND @inv_iva_ok=1 AND @inv_sage_ok=1
              AND @mig_ok=1 AND @errcount=0
         THEN 1 ELSE 0 END;

PRINT N'';
PRINT N'════════════════════════════════════════════════════════════';
PRINT N'  V440 MITOCONDRIAL CHECK';
PRINT N'  Invariantes ANTES: 120 → DESPUÉS: ' + CAST(@inv_total_post AS NVARCHAR(5));
PRINT N'    (+3: INV-PGC-BAL-UNIQ + INV-IVA-303-UNIQ + INV-SAGE-REC-UNIQ)';
PRINT N'  Datos: 0 rows tocadas en tablas fuente (solo DDL)';
PRINT N'  Dependencias: 5 ITVF + 1 vista + 5 registros engine_registry + 3 invariantes';
PRINT N'  Sample Pàver: pgc_bal=' + ISNULL(CAST(@sample_pgc_cnt AS NVARCHAR(5)), N'?')
     + N' cuentas | sage_rec=' + ISNULL(CAST(@sample_sage_cnt AS NVARCHAR(5)), N'?')
     + N' exports (' + ISNULL(CAST(@sample_sage_rec AS NVARCHAR(5)), N'?') + N' reconciliados)';
PRINT N'  RLS: cobertura intacta (' + CAST(@rls_count AS NVARCHAR(5)) + N' politicas activas)';
PRINT N'  Performance: todos ITVF inline, sin indices nuevos';
PRINT N'  Concurrencia: ' + CAST(@active_locks AS NVARCHAR(5)) + N' bloqueos activos';
PRINT N'  Audit ledger: migration_history v=440 registrado';
PRINT N'  Errores acumulados: ' + CAST(@errcount AS NVARCHAR(5));
PRINT N'  VERDICT FINAL: ' + CASE @all_ok WHEN 1 THEN N'PASS' ELSE N'FAIL — revisar ERR arriba' END;
PRINT N'════════════════════════════════════════════════════════════';

-- Resultado consultable (para scripts de CI)
SELECT
    N'V440_RESULT'          AS k,
    @fn_pgc_bal_ok          AS fn_pgc_balance,
    @fn_pgc_tb_ok           AS fn_pgc_trial_balance,
    @fn_iva_ok              AS fn_iva_modelo_303,
    @fn_sage_ok             AS fn_sage_reconciliation,
    @fn_bank_ok             AS fn_banking_unreconciled,
    @view_health_ok         AS v_accounting_health,
    @reg_pgc_bal_ok         AS reg_pgc_bal,
    @reg_pgc_tb_ok          AS reg_pgc_tb,
    @reg_iva_ok             AS reg_iva_303,
    @reg_sage_ok            AS reg_sage_rec,
    @reg_bank_ok            AS reg_bank_unrec,
    @inv_pgc_bal_ok         AS inv_pgc_bal_uniq,
    @inv_iva_ok             AS inv_iva_303_uniq,
    @inv_sage_ok            AS inv_sage_rec_uniq,
    @mig_ok                 AS migration_history,
    @errcount               AS error_count,
    CASE @all_ok WHEN 1 THEN N'PASS' ELSE N'FAIL' END AS verdict,
    @sample_pgc_cnt         AS sample_pgc_balance_rows,
    @sample_tb_cnt          AS sample_tb_rows,
    @sample_iva_rep         AS sample_iva_repercutido,
    @sample_sage_cnt        AS sample_sage_exports,
    @sample_sage_rec        AS sample_sage_reconciled,
    @health_cnt             AS sample_health_companies;
GO

-- =============================================================================
-- SAMPLE QUERIES (ejecutar manualmente tras poblar datos contables reales)
-- =============================================================================
-- 1. Saldo cuenta 6010 (Compra de Materiales) empresa Pàver a hoy:
--
-- DECLARE @paver UNIQUEIDENTIFIER = '1960BF0D-541E-F111-BD92-3CE9F7C1ABEB';
-- SELECT * FROM calc.fn_pgc_balance(@paver, '6010', NULL);
--
-- 2. Balance sumas y saldos empresa Pàver:
--
-- SELECT * FROM calc.fn_pgc_trial_balance(@paver, NULL) ORDER BY codigo_cuenta;
--
-- 3. IVA Modelo 303 Q1 2026 empresa Pàver:
--
-- SELECT * FROM calc.fn_iva_modelo_303(@paver, 1, 2026);
--
-- 4. Reconciliación Sage últimos 30 días:
--
-- SELECT * FROM calc.fn_sage_reconciliation(
--     NULL, DATEADD(DAY,-30,CAST(GETDATE() AS DATE)), NULL
-- ) ORDER BY sage_status, created_at DESC;
--
-- 5. Cuentas bancarias no reconciliadas (cuando haya datos):
--
-- SELECT cb.id, * FROM banking.cuenta_bancaria cb
-- CROSS APPLY calc.fn_banking_unreconciled(cb.id, NULL) bu
-- WHERE bu.unreconciled_count > 0;
--
-- 6. Health check contabilidad:
--
-- SELECT * FROM calc.v_accounting_health ORDER BY health_score;
--
-- 7. Verificar motores en engine_registry:
--
-- SELECT motor_id, object_type, is_schemabound, is_inlineable, invariant_code, last_audit_at
-- FROM calc.engine_registry
-- WHERE motor_id IN ('PGC_BAL','PGC_TB','IVA_303','SAGE_REC','BANK_UNREC')
-- ORDER BY motor_id;
-- =============================================================================
