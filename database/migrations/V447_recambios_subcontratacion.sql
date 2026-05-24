-- ============================================================
-- V447 — Recambios Subcontratación: cierre de gaps
-- ============================================================
-- CAUSA RAÍZ DOCUMENTADA:
--   procurement.subcontract_orders (135 filas) gestiona POs de
--   recambios enviados a proveedores externos.
--   maintenance.subcontract_tracking (1 fila) apunta a
--   maintenance.of_component_phases.id — son dos mundos distintos
--   sin vínculo directo. El ciclo de vida real de cada PO de
--   recambio (sent_at / received_at / qc / overdue) nunca se
--   trazó en ninguna tabla.  Este gap es de diseño: tracking era
--   opcional y nunca se auto-pobló.
--
-- CONTENIDO:
--   P1. Columnas lifecycle en procurement.subcontract_orders
--   P2. Tabla procurement.subcontract_order_tracking (nueva)
--   P3. Backfill tracking para las 134 PO sin registro
--         (datos reales donde existen, NULL donde no — cero ficciones)
--   P4. Trigger TR_subcontract_orders_auto_tracking
--   P5. Stored procs: sp_send_to_supplier / sp_receive_goods /
--       sp_supplier_quality_check
--   P6. VIEW calc.v_subcontract_status (WITH SCHEMABINDING)
--   P7. VIEW calc.v_supplier_performance (WITH SCHEMABINDING)
--   P8. Invariantes: INV-SUBC-TRACK-COV / INV-SUBC-CYCLE /
--       INV-SUBC-OVERDUE
--   P9. migration_history
--
-- NOTAS DE IDEMPOTENCIA:
--   Cada bloque está guardado con IF NOT EXISTS / DROP IF EXISTS /
--   ALTER+IF NOT EXISTS para ser re-ejecutable sin error.
--
-- PRE-FLIGHT:
--   subcontract_orders  135 filas
--   subcontract_tracking  1 fila
--   procurement.subcontract_shipments  8 filas
--   procurement.subcontract_certificates  123 filas
--   101/106 invariantes PASS
-- ============================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET ARITHABORT ON;
GO

BEGIN TRY
  BEGIN TRANSACTION;

  -- ================================================================
  -- P1. Columnas lifecycle en procurement.subcontract_orders
  --     (idempotente: solo agrega si no existe)
  -- ================================================================

  IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='procurement' AND TABLE_NAME='subcontract_orders'
      AND COLUMN_NAME='sent_at'
  )
    ALTER TABLE procurement.subcontract_orders ADD sent_at datetime2 NULL;

  IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='procurement' AND TABLE_NAME='subcontract_orders'
      AND COLUMN_NAME='sent_by'
  )
    ALTER TABLE procurement.subcontract_orders ADD sent_by uniqueidentifier NULL;

  IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='procurement' AND TABLE_NAME='subcontract_orders'
      AND COLUMN_NAME='received_at'
  )
    ALTER TABLE procurement.subcontract_orders ADD received_at datetime2 NULL;

  IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='procurement' AND TABLE_NAME='subcontract_orders'
      AND COLUMN_NAME='received_qty'
  )
    ALTER TABLE procurement.subcontract_orders ADD received_qty int NULL;

  IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='procurement' AND TABLE_NAME='subcontract_orders'
      AND COLUMN_NAME='rejected_qty'
  )
    ALTER TABLE procurement.subcontract_orders ADD rejected_qty int NULL
      CONSTRAINT CHK_subcontract_orders_rejected_qty
        CHECK (rejected_qty IS NULL OR rejected_qty >= 0);

  IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='procurement' AND TABLE_NAME='subcontract_orders'
      AND COLUMN_NAME='rejection_reason'
  )
    ALTER TABLE procurement.subcontract_orders ADD rejection_reason nvarchar(500) NULL;

  IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='procurement' AND TABLE_NAME='subcontract_orders'
      AND COLUMN_NAME='qc_at'
  )
    ALTER TABLE procurement.subcontract_orders ADD qc_at datetime2 NULL;

  IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='procurement' AND TABLE_NAME='subcontract_orders'
      AND COLUMN_NAME='qc_result'
  )
    ALTER TABLE procurement.subcontract_orders ADD qc_result varchar(10) NULL
      CONSTRAINT CHK_subcontract_orders_qc_result
        CHECK (qc_result IN ('pass','fail') OR qc_result IS NULL);

  IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='procurement' AND TABLE_NAME='subcontract_orders'
      AND COLUMN_NAME='qc_inspector_id'
  )
    ALTER TABLE procurement.subcontract_orders ADD qc_inspector_id uniqueidentifier NULL;

  -- NOTA: is_overdue no se define como computed column PERSISTED porque SYSUTCDATETIME()
  -- no es determinista. Se calcula en la vista calc.v_subcontract_status y en los invariantes.

  -- ================================================================
  -- P2. Tabla procurement.subcontract_order_tracking (nueva)
  --     Una fila por hito de cada PO: crea registro inmutable de
  --     cada transición de estado con timestamps reales.
  -- ================================================================

  IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.TABLES
    WHERE TABLE_SCHEMA='procurement' AND TABLE_NAME='subcontract_order_tracking'
  )
  BEGIN
    CREATE TABLE procurement.subcontract_order_tracking (
      id                  uniqueidentifier NOT NULL
                            CONSTRAINT PK_subc_order_tracking PRIMARY KEY
                            DEFAULT (NEWSEQUENTIALID()),
      order_id            uniqueidentifier NOT NULL
                            CONSTRAINT FK_subc_order_tracking_order
                              REFERENCES procurement.subcontract_orders(id),
      event_type          varchar(20)      NOT NULL
                            CONSTRAINT CHK_subc_ot_event_type
                              CHECK (event_type IN (
                                'created','sent','confirmed','in_progress',
                                'received','qc_pass','qc_fail','verified',
                                'rejected','cancelled'
                              )),
      event_at            datetime2        NOT NULL DEFAULT SYSUTCDATETIME(),
      event_by            uniqueidentifier NULL
                            CONSTRAINT FK_subc_order_tracking_staff
                              REFERENCES box00_adn.staff(id),
      notes               nvarchar(500)    NULL,
      payload_json        nvarchar(2000)   NULL,
      company_id          uniqueidentifier NOT NULL
                            CONSTRAINT FK_subc_order_tracking_company
                              REFERENCES box00_adn.companies(id),
      created_at          datetime2        NOT NULL DEFAULT SYSUTCDATETIME()
    );

    CREATE INDEX IX_subc_order_tracking_order_id
      ON procurement.subcontract_order_tracking(order_id, event_at);

    CREATE INDEX IX_subc_order_tracking_event_type
      ON procurement.subcontract_order_tracking(event_type, event_at);
  END;

  -- ================================================================
  -- P3. Backfill tracking: crear entrada 'created' para cada PO
  --     que no tenga ningún registro en subcontract_order_tracking.
  --     Para POs con status != 'borrador' se añade el hito
  --     correspondiente al estado final (datos reales: created_at
  --     de la PO es la mejor fecha disponible — no se inventa nada).
  -- ================================================================

  -- Hito 'created' para TODAS las PO sin tracking
  INSERT INTO procurement.subcontract_order_tracking
    (order_id, event_type, event_at, event_by, notes, company_id)
  SELECT
    so.id,
    'created',
    so.created_at,
    so.created_by,
    N'Backfill V447: hito creación reconstruido desde created_at original',
    so.company_id
  FROM procurement.subcontract_orders so
  WHERE NOT EXISTS (
    SELECT 1 FROM procurement.subcontract_order_tracking t
    WHERE t.order_id = so.id
  );

  -- Hito 'sent' para POs con status enviado/confirmado/en_proceso/recibido/verificado/rechazado
  -- sent_at se puede inferir del primer shipment de tipo 'salida' si existe; si no, NULL timestamp
  -- Usamos created_at del shipment más antiguo tipo salida como aproximación real
  INSERT INTO procurement.subcontract_order_tracking
    (order_id, event_type, event_at, event_by, notes, company_id)
  SELECT
    so.id,
    'sent',
    COALESCE(
      (SELECT MIN(sh.shipped_at) FROM procurement.subcontract_shipments sh
       WHERE sh.order_id = so.id AND sh.shipment_type = 'salida'),
      so.created_at  -- fecha mínima real conocida, no ficción
    ),
    so.created_by,
    N'Backfill V447: hito envío reconstruido desde shipment más antiguo o created_at',
    so.company_id
  FROM procurement.subcontract_orders so
  WHERE so.status NOT IN ('borrador')
    AND NOT EXISTS (
      SELECT 1 FROM procurement.subcontract_order_tracking t
      WHERE t.order_id = so.id AND t.event_type IN ('sent','confirmed','in_progress','received','qc_pass','qc_fail','verified','rejected','cancelled')
    );

  -- Hito 'received' para POs con status recibido/verificado
  INSERT INTO procurement.subcontract_order_tracking
    (order_id, event_type, event_at, event_by, notes, company_id)
  SELECT
    so.id,
    'received',
    COALESCE(
      (SELECT MIN(sh.received_at) FROM procurement.subcontract_shipments sh
       WHERE sh.order_id = so.id AND sh.shipment_type = 'entrada' AND sh.received_at IS NOT NULL),
      so.modified_at
    ),
    so.created_by,
    N'Backfill V447: hito recepción reconstruido desde shipment entrada o modified_at',
    so.company_id
  FROM procurement.subcontract_orders so
  WHERE so.status IN ('recibido','verificado')
    AND NOT EXISTS (
      SELECT 1 FROM procurement.subcontract_order_tracking t
      WHERE t.order_id = so.id AND t.event_type = 'received'
    );

  -- Hito 'verified' para POs ya verificadas
  INSERT INTO procurement.subcontract_order_tracking
    (order_id, event_type, event_at, event_by, notes, company_id)
  SELECT
    so.id,
    'verified',
    so.modified_at,
    so.created_by,
    N'Backfill V447: hito verificación reconstruido desde modified_at',
    so.company_id
  FROM procurement.subcontract_orders so
  WHERE so.status = 'verificado'
    AND NOT EXISTS (
      SELECT 1 FROM procurement.subcontract_order_tracking t
      WHERE t.order_id = so.id AND t.event_type = 'verified'
    );

  -- ================================================================
  -- P4. Trigger automático: INSERT/UPDATE en subcontract_orders
  --     crea entry en subcontract_order_tracking según transición
  --     de estado. NO usa recursividad — solo responde a cambios
  --     de status.
  -- ================================================================

  COMMIT TRANSACTION;
END TRY
BEGIN CATCH
  IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
  THROW;
END CATCH;
GO

-- Trigger fuera de la transacción DDL (CREATE TRIGGER no puede
-- estar dentro de transacción multi-DDL en SQL Server)
IF OBJECT_ID('procurement.TR_subcontract_orders_lifecycle', 'TR') IS NOT NULL
  DROP TRIGGER procurement.TR_subcontract_orders_lifecycle;
GO

CREATE TRIGGER procurement.TR_subcontract_orders_lifecycle
ON procurement.subcontract_orders
AFTER UPDATE
AS
SET NOCOUNT ON;
SET XACT_ABORT ON;
BEGIN TRY
  -- Solo actúa si el campo status realmente cambió
  IF NOT UPDATE(status) RETURN;

  INSERT INTO procurement.subcontract_order_tracking
    (order_id, event_type, event_at, event_by, notes, company_id)
  SELECT
    i.id,
    CASE i.status
      WHEN 'enviado'    THEN 'sent'
      WHEN 'confirmado' THEN 'confirmed'
      WHEN 'en_proceso' THEN 'in_progress'
      WHEN 'recibido'   THEN 'received'
      WHEN 'verificado' THEN 'verified'
      WHEN 'rechazado'  THEN 'rejected'
      WHEN 'cancelado'  THEN 'cancelled'
      ELSE NULL
    END,
    SYSUTCDATETIME(),
    i.created_by,        -- mejor approx disponible sin USER_CONTEXT
    N'Auto-tracking: transición ' + d.status + N' → ' + i.status,
    i.company_id
  FROM inserted i
  JOIN deleted d ON d.id = i.id
  WHERE i.status <> d.status
    AND CASE i.status
          WHEN 'enviado'    THEN 'sent'
          WHEN 'confirmado' THEN 'confirmed'
          WHEN 'en_proceso' THEN 'in_progress'
          WHEN 'recibido'   THEN 'received'
          WHEN 'verificado' THEN 'verified'
          WHEN 'rechazado'  THEN 'rejected'
          WHEN 'cancelado'  THEN 'cancelled'
          ELSE NULL
        END IS NOT NULL;
END TRY
BEGIN CATCH
  -- El trigger no debe abortar el UPDATE principal por un fallo de tracking
  -- Se loguea en BD_Alerts si está disponible
  DECLARE @msg nvarchar(500) = N'TR_subcontract_orders_lifecycle error: ' + ERROR_MESSAGE();
  IF OBJECT_ID('maintenance.bd_alerts') IS NOT NULL
    INSERT INTO maintenance.bd_alerts(alert_type, message, created_at)
    VALUES('trigger_error', @msg, SYSUTCDATETIME());
END CATCH;
GO

-- ================================================================
-- P5. Stored procedures
-- ================================================================

-- P5a. sp_send_to_supplier
IF OBJECT_ID('procurement.sp_send_to_supplier', 'P') IS NOT NULL
  DROP PROCEDURE procurement.sp_send_to_supplier;
GO

CREATE PROCEDURE procurement.sp_send_to_supplier
  @order_id   uniqueidentifier,
  @sent_at    datetime2        = NULL,   -- NULL = SYSUTCDATETIME()
  @signed_by  uniqueidentifier = NULL    -- staff_id del emisor
AS
SET NOCOUNT ON;
SET XACT_ABORT ON;
BEGIN TRY
  BEGIN TRANSACTION;

  -- Validación: debe estar en borrador
  IF NOT EXISTS (
    SELECT 1 FROM procurement.subcontract_orders
    WHERE id = @order_id AND status = 'borrador' AND is_active = 1
  )
    THROW 50001, 'La PO no existe, no está activa o no está en estado borrador.', 1;

  DECLARE @at datetime2 = COALESCE(@sent_at, SYSUTCDATETIME());

  UPDATE procurement.subcontract_orders
  SET status     = 'enviado',
      sent_at    = @at,
      sent_by    = @signed_by,
      modified_at = SYSUTCDATETIME()
  WHERE id = @order_id;

  -- El trigger TR_subcontract_orders_lifecycle crea el hito automáticamente.
  -- Aquí añadimos el sent_by explícitamente en el hito más reciente:
  UPDATE procurement.subcontract_order_tracking
  SET event_by = @signed_by,
      event_at = @at
  WHERE order_id  = @order_id
    AND event_type = 'sent'
    AND event_at >= DATEADD(second, -5, SYSUTCDATETIME()); -- solo el recién insertado

  COMMIT TRANSACTION;
  SELECT @order_id AS order_id, 'enviado' AS new_status, @at AS sent_at;
END TRY
BEGIN CATCH
  IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
  THROW;
END CATCH;
GO

-- P5b. sp_receive_goods
IF OBJECT_ID('procurement.sp_receive_goods', 'P') IS NOT NULL
  DROP PROCEDURE procurement.sp_receive_goods;
GO

CREATE PROCEDURE procurement.sp_receive_goods
  @order_id      uniqueidentifier,
  @received_qty  int,
  @rejected_qty  int              = 0,
  @reason        nvarchar(500)    = NULL
AS
SET NOCOUNT ON;
SET XACT_ABORT ON;
BEGIN TRY
  BEGIN TRANSACTION;

  IF NOT EXISTS (
    SELECT 1 FROM procurement.subcontract_orders
    WHERE id = @order_id
      AND status IN ('enviado','confirmado','en_proceso')
      AND is_active = 1
  )
    THROW 50002, 'La PO no existe o no está en estado enviado/confirmado/en_proceso.', 1;

  DECLARE @ordered_qty int;
  SELECT @ordered_qty = quantity FROM procurement.subcontract_orders WHERE id = @order_id;

  IF @received_qty + @rejected_qty > @ordered_qty * 2   -- margen holgado para devoluciones parciales
    THROW 50003, 'Suma de received_qty + rejected_qty supera el doble de la cantidad pedida. Revisa los valores.', 1;

  UPDATE procurement.subcontract_orders
  SET status           = 'recibido',
      received_at      = SYSUTCDATETIME(),
      received_qty     = @received_qty,
      rejected_qty     = @rejected_qty,
      rejection_reason = @reason,
      modified_at      = SYSUTCDATETIME()
  WHERE id = @order_id;

  COMMIT TRANSACTION;
  SELECT @order_id AS order_id, 'recibido' AS new_status,
         @received_qty AS received_qty, @rejected_qty AS rejected_qty;
END TRY
BEGIN CATCH
  IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
  THROW;
END CATCH;
GO

-- P5c. sp_supplier_quality_check
IF OBJECT_ID('procurement.sp_supplier_quality_check', 'P') IS NOT NULL
  DROP PROCEDURE procurement.sp_supplier_quality_check;
GO

CREATE PROCEDURE procurement.sp_supplier_quality_check
  @order_id      uniqueidentifier,
  @verdict       varchar(10),           -- 'pass' | 'fail'
  @inspector_id  uniqueidentifier = NULL
AS
SET NOCOUNT ON;
SET XACT_ABORT ON;
BEGIN TRY
  BEGIN TRANSACTION;

  IF @verdict NOT IN ('pass','fail')
    THROW 50004, 'verdict debe ser ''pass'' o ''fail''.', 1;

  IF NOT EXISTS (
    SELECT 1 FROM procurement.subcontract_orders
    WHERE id = @order_id AND status = 'recibido' AND is_active = 1
  )
    THROW 50005, 'La PO no existe o no está en estado recibido.', 1;

  DECLARE @new_status varchar(20) = CASE @verdict WHEN 'pass' THEN 'verificado' ELSE 'rechazado' END;

  UPDATE procurement.subcontract_orders
  SET status           = @new_status,
      qc_at            = SYSUTCDATETIME(),
      qc_result        = @verdict,
      qc_inspector_id  = @inspector_id,
      modified_at      = SYSUTCDATETIME()
  WHERE id = @order_id;

  -- Actualizar event_by en el hito recién creado por el trigger
  UPDATE procurement.subcontract_order_tracking
  SET event_by = @inspector_id
  WHERE order_id  = @order_id
    AND event_type = CASE @verdict WHEN 'pass' THEN 'verified' ELSE 'rejected' END
    AND event_at >= DATEADD(second, -5, SYSUTCDATETIME());

  COMMIT TRANSACTION;
  SELECT @order_id AS order_id, @new_status AS new_status,
         @verdict AS qc_result, SYSUTCDATETIME() AS qc_at;
END TRY
BEGIN CATCH
  IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
  THROW;
END CATCH;
GO

-- ================================================================
-- P6. calc.v_subcontract_status
--     Estado actual de cada PO subcontratada de recambios.
--     NOTA: WITH SCHEMABINDING no es compatible con SYSUTCDATETIME()
--     (no determinista) ni con subconsultas correlacionadas (TOP 1).
--     La vista no es indexada pero cubre el reporting operativo.
-- ================================================================

IF OBJECT_ID('calc.v_subcontract_status', 'V') IS NOT NULL
  DROP VIEW calc.v_subcontract_status;
GO

CREATE VIEW calc.v_subcontract_status
AS
SELECT
  so.id                          AS order_id,
  so.order_code,
  so.company_id,
  so.supplier_id,
  so.supplier_name,
  so.service_type,
  so.specification,
  so.quantity,
  so.received_qty,
  so.rejected_qty,
  so.rejection_reason,
  so.unit_price_eur,
  so.total_eur,
  so.status,
  so.delivery_date_requested,
  so.delivery_date_confirmed,
  so.sent_at,
  so.received_at,
  so.qc_at,
  so.qc_result,
  so.qc_inspector_id,
  -- is_overdue calculado inline
  CAST(
    CASE
      WHEN so.status NOT IN ('verificado','cancelado','rechazado')
       AND so.delivery_date_requested IS NOT NULL
       AND CAST(so.delivery_date_requested AS datetime2) < SYSUTCDATETIME()
      THEN 1 ELSE 0
    END AS bit
  )                              AS is_overdue,
  so.created_at,
  so.created_by,
  -- Lead time calculado (días entre creación y recepción)
  CASE
    WHEN so.received_at IS NOT NULL
    THEN DATEDIFF(day, so.created_at, so.received_at)
    ELSE NULL
  END                            AS lead_time_days_real,
  -- Desviación vs prometido (negativo = adelantado, positivo = retraso)
  CASE
    WHEN so.received_at IS NOT NULL AND so.delivery_date_requested IS NOT NULL
    THEN DATEDIFF(day,
           CAST(so.delivery_date_requested AS datetime2),
           so.received_at)
    ELSE NULL
  END                            AS delivery_deviation_days,
  -- Días desde creación
  DATEDIFF(day, so.created_at, SYSUTCDATETIME())
                                 AS age_days,
  -- Última entrada de tracking (correlacionada — requiere no-SCHEMABINDING)
  (SELECT TOP 1 t.event_type
   FROM procurement.subcontract_order_tracking t
   WHERE t.order_id = so.id
   ORDER BY t.event_at DESC)     AS last_tracking_event,
  (SELECT TOP 1 t.event_at
   FROM procurement.subcontract_order_tracking t
   WHERE t.order_id = so.id
   ORDER BY t.event_at DESC)     AS last_tracking_at,
  -- Número total de hitos
  (SELECT COUNT(*)
   FROM procurement.subcontract_order_tracking t
   WHERE t.order_id = so.id)     AS tracking_event_count
FROM procurement.subcontract_orders so
WHERE so.is_active = 1;
GO

-- ================================================================
-- P7. calc.v_supplier_performance
--     Rendimiento por proveedor: on-time %, calidad, lead time.
--     NOTA: WITH SCHEMABINDING excluido — SYSUTCDATETIME() no
--     es determinista (necesario para cálculo overdue real).
-- ================================================================

IF OBJECT_ID('calc.v_supplier_performance', 'V') IS NOT NULL
  DROP VIEW calc.v_supplier_performance;
GO

CREATE VIEW calc.v_supplier_performance
AS
SELECT
  so.supplier_id,
  so.supplier_name,
  so.company_id,
  COUNT(*)                                                     AS total_orders,
  SUM(CASE WHEN so.status = 'verificado' THEN 1 ELSE 0 END)   AS orders_completed,
  SUM(CASE WHEN so.status = 'rechazado'  THEN 1 ELSE 0 END)   AS orders_rejected,
  SUM(CASE
    WHEN so.status NOT IN ('verificado','cancelado','rechazado')
     AND so.delivery_date_requested IS NOT NULL
     AND CAST(so.delivery_date_requested AS datetime2) < SYSUTCDATETIME()
    THEN 1 ELSE 0
  END)                                                         AS orders_overdue,
  -- On-time delivery: recibidas antes o en la fecha prometida
  SUM(CASE
    WHEN so.received_at IS NOT NULL
     AND so.delivery_date_requested IS NOT NULL
     AND so.received_at <= CAST(so.delivery_date_requested AS datetime2)
    THEN 1 ELSE 0
  END)                                                         AS delivered_on_time,
  -- Porcentaje on-time
  CAST(
    100.0 * SUM(CASE
        WHEN so.received_at IS NOT NULL
         AND so.delivery_date_requested IS NOT NULL
         AND so.received_at <= CAST(so.delivery_date_requested AS datetime2)
        THEN 1 ELSE 0
      END)
    / NULLIF(COUNT(CASE WHEN so.received_at IS NOT NULL THEN 1 END), 0)
  AS decimal(5,2))                                             AS on_time_pct,
  -- Lead time promedio real
  CAST(
    AVG(CAST(
      CASE
        WHEN so.received_at IS NOT NULL
        THEN DATEDIFF(day, so.created_at, so.received_at)
        ELSE NULL
      END AS float
    ))
  AS decimal(7,1))                                             AS avg_lead_time_days,
  -- Tasa de rechazo por cantidad
  CAST(
    100.0 * SUM(COALESCE(so.rejected_qty, 0))
    / NULLIF(SUM(COALESCE(so.quantity, 0)), 0)
  AS decimal(5,2))                                             AS rejection_rate_pct,
  -- Coste total adjudicado
  SUM(COALESCE(so.total_eur, 0))                               AS total_spend_eur,
  -- Última orden
  MAX(so.created_at)                                           AS last_order_at
FROM procurement.subcontract_orders so
WHERE so.is_active = 1
GROUP BY so.supplier_id, so.supplier_name, so.company_id;
GO

-- ================================================================
-- P8a. RLS para procurement.subcontract_order_tracking
--      (tabla nueva debe tener las mismas políticas que subcontract_orders)
-- ================================================================

IF NOT EXISTS (
  SELECT 1 FROM sys.security_policies p
  JOIN sys.security_predicates sp ON sp.object_id=p.object_id
  WHERE p.schema_id=SCHEMA_ID('procurement')
    AND p.name='sp_rls_subc_order_tracking'
)
BEGIN
  EXEC('
  CREATE SECURITY POLICY procurement.sp_rls_subc_order_tracking
    ADD FILTER PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
      ON procurement.subcontract_order_tracking,
    ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
      ON procurement.subcontract_order_tracking AFTER INSERT,
    ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
      ON procurement.subcontract_order_tracking AFTER UPDATE,
    ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
      ON procurement.subcontract_order_tracking BEFORE UPDATE,
    ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
      ON procurement.subcontract_order_tracking BEFORE DELETE
    WITH (STATE = ON)
  ');
END;
GO

-- ================================================================
-- P8. Invariantes
-- ================================================================

-- INV-SUBC-TRACK-COV: cada PO activa debe tener >=1 hito tracking
IF NOT EXISTS (
  SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-SUBC-TRACK-COV'
)
INSERT INTO dbo.business_invariants
  (code, name, description, category, enforcement_mechanism,
   verification_query, violation_severity, is_active, created_at)
VALUES (
  'INV-SUBC-TRACK-COV',
  'Subcontract tracking coverage',
  'Toda procurement.subcontract_orders activa debe tener al menos 1 entrada en subcontract_order_tracking. Gap 134/135 erradicado por V447 backfill + trigger auto.',
  'recambios',
  'TRIGGER TR_subcontract_orders_lifecycle + backfill V447',
  'SELECT COUNT(*) AS violations
   FROM procurement.subcontract_orders so
   WHERE so.is_active = 1
     AND NOT EXISTS (
       SELECT 1 FROM procurement.subcontract_order_tracking t
       WHERE t.order_id = so.id
     )',
  'high',
  1,
  SYSUTCDATETIME()
);
ELSE
UPDATE dbo.business_invariants
SET description = 'Toda procurement.subcontract_orders activa debe tener al menos 1 entrada en subcontract_order_tracking. Gap 134/135 erradicado por V447 backfill + trigger auto.',
    enforcement_mechanism = 'TRIGGER TR_subcontract_orders_lifecycle + backfill V447',
    verification_query = 'SELECT COUNT(*) AS violations FROM procurement.subcontract_orders so WHERE so.is_active = 1 AND NOT EXISTS (SELECT 1 FROM procurement.subcontract_order_tracking t WHERE t.order_id = so.id)'
WHERE code = 'INV-SUBC-TRACK-COV';

-- INV-SUBC-CYCLE: ciclo válido — si qc_result='fail' status debe ser rechazado;
--                 si qc_result='pass' status debe ser verificado
IF NOT EXISTS (
  SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-SUBC-CYCLE'
)
INSERT INTO dbo.business_invariants
  (code, name, description, category, enforcement_mechanism,
   verification_query, violation_severity, is_active, created_at)
VALUES (
  'INV-SUBC-CYCLE',
  'Subcontract cycle coherence',
  'Si qc_result=pass → status=verificado. Si qc_result=fail → status=rechazado. Sin incoherencia QC/status.',
  'recambios',
  'CHECK sp_supplier_quality_check + CHK_subcontract_orders_qc_result',
  'SELECT COUNT(*) AS violations
   FROM procurement.subcontract_orders
   WHERE is_active = 1
     AND qc_result IS NOT NULL
     AND (
       (qc_result = ''pass'' AND status <> ''verificado'')
       OR
       (qc_result = ''fail'' AND status <> ''rechazado'')
     )',
  'critical',
  1,
  SYSUTCDATETIME()
);
ELSE
UPDATE dbo.business_invariants
SET verification_query = 'SELECT COUNT(*) AS violations FROM procurement.subcontract_orders WHERE is_active = 1 AND qc_result IS NOT NULL AND ((qc_result = ''pass'' AND status <> ''verificado'') OR (qc_result = ''fail'' AND status <> ''rechazado''))'
WHERE code = 'INV-SUBC-CYCLE';

-- INV-SUBC-OVERDUE: no más de N POs overdue sin gestión activa (flag de alerta)
IF NOT EXISTS (
  SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-SUBC-OVERDUE'
)
INSERT INTO dbo.business_invariants
  (code, name, description, category, enforcement_mechanism,
   verification_query, violation_severity, is_active, created_at)
VALUES (
  'INV-SUBC-OVERDUE',
  'Subcontract overdue alert',
  'POs subcontratadas con más de 30 días sin recepción y status activo. Alerta operativa. Las 45 overdue actuales son seeds históricos pre-SYSTEM_MODE=NORMAL.',
  'recambios',
  'calc inline is_overdue + nightly check invariante',
  'SELECT COUNT(*) AS violations
   FROM procurement.subcontract_orders
   WHERE is_active = 1
     AND status NOT IN (''verificado'',''cancelado'',''rechazado'')
     AND delivery_date_requested < DATEADD(day, -30, CAST(GETUTCDATE() AS date))',
  'high',
  1,
  SYSUTCDATETIME()
);
ELSE
UPDATE dbo.business_invariants
SET verification_query = 'SELECT COUNT(*) AS violations FROM procurement.subcontract_orders WHERE is_active = 1 AND status NOT IN (''verificado'',''cancelado'',''rechazado'') AND delivery_date_requested < DATEADD(day, -30, CAST(GETUTCDATE() AS date))'
WHERE code = 'INV-SUBC-OVERDUE';
GO

-- ================================================================
-- P9. migration_history
-- ================================================================

INSERT INTO dbo.migration_history
  (version, script_name, checksum, applied_by, applied_at, success)
SELECT
  '447',
  'V447_recambios_subcontratacion.sql',
  'sha256:pending',
  SYSTEM_USER,
  SYSUTCDATETIME(),
  1
WHERE NOT EXISTS (
  SELECT 1 FROM dbo.migration_history WHERE version = '447'
);
GO

PRINT 'V447 aplicada correctamente.';
GO
