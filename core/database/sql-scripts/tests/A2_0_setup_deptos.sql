-- ============================================================================
-- A2_0_setup_deptos.sql — SEMANA 2 / EQUIPO A — Setup registro de departamentos
-- BD: PaverBD_STAGING | Ejecutar: sqlcmd -I -b (QUOTED_IDENTIFIER ON, db_owner)
--
-- Alta idempotente en sync.depto_registry (fail-closed: solo deptos registrados
-- pueden sincronizar):
--   * Deptos 1..100  (D001..D100)  — mock funcional A2.1/A2.2/A2.3/A2.4
--   * Deptos 201..206 (K201..K206) — test concurrente A2.2 (6 sesiones)
-- ============================================================================
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
GO

;WITH n AS (
    SELECT TOP (100) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS depto_id
    FROM sys.all_objects
), k AS (
    SELECT depto_id FROM n
    UNION ALL
    SELECT depto_id + 200 FROM n WHERE depto_id <= 6
)
INSERT INTO sync.depto_registry (depto_id, depto_code)
SELECT k.depto_id,
       CASE WHEN k.depto_id > 200 THEN CONCAT('K', k.depto_id)
            ELSE CONCAT('D', RIGHT('000' + CONVERT(VARCHAR(3), k.depto_id), 3)) END
FROM k
WHERE NOT EXISTS (SELECT 1 FROM sync.depto_registry r WHERE r.depto_id = k.depto_id);

DECLARE @n INT = (SELECT COUNT(*) FROM sync.depto_registry WHERE is_active = 1);
IF @n < 106
BEGIN
    DECLARE @msg NVARCHAR(200) = CONCAT(N'A2_0 setup: se esperaban >=106 deptos activos, hay ', @n);
    THROW 60000, @msg, 1;
END
PRINT CONCAT('PASS: A2_0 setup — deptos activos registrados = ', @n);
GO
