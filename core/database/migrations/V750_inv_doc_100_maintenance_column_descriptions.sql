-- =============================================================================
-- V750_inv_doc_100_maintenance_column_descriptions.sql
-- INV-DOC-100 (lote piloto: esquema maintenance) — añade MS_Description a 72 columnas.
-- Redacción: Haiku · Revisión/aplicación: Opus · 2026-06-06
-- Aditivo · idempotente (IF NOT EXISTS) · reversible (sp_dropextendedproperty).
-- Doctrina: cero parches (migración nueva), SSMS puro, no-regresión verificada.
-- Respaldo previo: PaverBD_before_V735_V739_20260605 (red de seguridad).
-- 3 textos corregidos por Opus sobre el borrador Haiku (no inventar): mdct_code_v64
-- (acrónimo no expandido), production_lot ("de origen"), ship_address_country (sin
-- asumir formato ISO).
-- =============================================================================
SET NOCOUNT ON;
SET XACT_ABORT ON;
BEGIN TRAN;

DECLARE @props TABLE (tbl sysname, col sysname, descr nvarchar(400));
INSERT INTO @props (tbl,col,descr) VALUES
('component_regrind_log','is_demo_data',N'Indica si la fila es dato de demostración (true) frente a dato real (false)'),
('maintenance_order_disputes_outbox','id',N'Identificador único (clave primaria) de la fila'),
('maintenance_order_disputes_outbox','dispute_uuid',N'UUID único de la disputa; garantiza idempotencia exactly-once en la sincronización'),
('maintenance_order_disputes_outbox','maintenance_order_dispute_id',N'Identificador de la disputa de orden de mantenimiento originada en caja'),
('maintenance_order_disputes_outbox','disputed_by',N'UUID del usuario que levantó la disputa'),
('maintenance_order_disputes_outbox','dispute_reason',N'Razón o descripción textual de la disputa de orden de mantenimiento'),
('maintenance_order_disputes_outbox','disputed_at_caja_utc',N'Marca temporal UTC en que la disputa fue registrada en la caja originante'),
('maintenance_order_disputes_outbox','caja_id',N'Caja (nodo del enjambre) en la que se originó la disputa'),
('maintenance_order_disputes_outbox','cosign_signature',N'Firma criptográfica co-firmada que garantiza integridad y no repudio de la disputa'),
('maintenance_order_disputes_outbox','sync_status',N'Estado de sincronización con el Hub (p. ej. PENDING, SYNCED)'),
('maintenance_order_disputes_outbox','synced_at_hub_utc',N'Instante UTC en que el Hub confirmó la sincronización de la disputa'),
('maintenance_order_disputes_outbox','hub_maintenance_order_dispute_id',N'Identificador asignado por el Hub para la disputa sincronizada'),
('maintenance_order_disputes_outbox','company_id',N'Empresa propietaria del registro; aplica aislamiento RLS multiempresa'),
('maintenance_order_disputes_outbox','is_demo_data',N'Indica si la fila es dato de demostración (true) frente a dato real (false)'),
('maintenance_order_disputes_outbox','created_at_utc',N'Marca temporal UTC de creación del registro en outbox'),
('medical_history_access_log','id',N'Identificador único (clave primaria) de la fila'),
('medical_history_access_log','access_uuid',N'UUID único del acceso; garantiza idempotencia exactly-once en la sincronización'),
('medical_history_access_log','accessor_user_id',N'UUID del usuario que accedió al historial médico (GDPR Art.9)'),
('medical_history_access_log','accessed_staff_id',N'UUID del personal cuyo historial médico fue consultado'),
('medical_history_access_log','accessed_medical_profile_id',N'UUID del perfil médico específico accedido (puede ser nulo para tipos de acceso genéricos)'),
('medical_history_access_log','data_category',N'Categoría de datos médicos accedidos (p. ej. ergonomía, restricciones, antecedentes)'),
('medical_history_access_log','access_reason',N'Justificación del acceso (p. ej. asignación de tarea con riesgo ergonómico)'),
('medical_history_access_log','accessed_at_utc',N'Marca temporal UTC del acceso al historial médico en el Hub'),
('medical_history_access_log','caja_id',N'Caja (nodo del enjambre) desde la que se originó la consulta'),
('medical_history_access_log','cosign_signature',N'Firma criptográfica co-firmada que garantiza integridad y no repudio del acceso'),
('medical_history_access_log','company_id',N'Empresa propietaria del registro; aplica aislamiento RLS multiempresa'),
('medical_history_access_log','is_demo_data',N'Indica si la fila es dato de demostración (true) frente a dato real (false)'),
('medical_history_access_log','created_at_utc',N'Marca temporal UTC de registro canónico del acceso en el Hub'),
('medical_history_access_log_outbox','id',N'Identificador único (clave primaria) de la fila'),
('medical_history_access_log_outbox','access_uuid',N'UUID único del acceso; garantiza idempotencia exactly-once en la sincronización'),
('medical_history_access_log_outbox','accessor_user_id',N'UUID del usuario que accedió al historial médico (GDPR Art.9)'),
('medical_history_access_log_outbox','accessed_staff_id',N'UUID del personal cuyo historial médico fue consultado'),
('medical_history_access_log_outbox','accessed_medical_profile_id',N'UUID del perfil médico específico accedido (puede ser nulo para tipos de acceso genéricos)'),
('medical_history_access_log_outbox','data_category',N'Categoría de datos médicos accedidos (p. ej. ergonomía, restricciones, antecedentes)'),
('medical_history_access_log_outbox','access_reason',N'Justificación del acceso (p. ej. asignación de tarea con riesgo ergonómico)'),
('medical_history_access_log_outbox','accessed_at_utc',N'Marca temporal UTC del acceso consultado en la caja'),
('medical_history_access_log_outbox','caja_id',N'Caja (nodo del enjambre) consultante que originó el acceso'),
('medical_history_access_log_outbox','cosign_signature',N'Firma criptográfica co-firmada que garantiza integridad y no repudio del acceso'),
('medical_history_access_log_outbox','sync_status',N'Estado de sincronización con el Hub (p. ej. PENDING, SYNCED)'),
('medical_history_access_log_outbox','synced_at_hub_utc',N'Instante UTC en que el Hub confirmó la sincronización del acceso'),
('medical_history_access_log_outbox','hub_access_id',N'Identificador asignado por el Hub para el acceso sincronizado'),
('medical_history_access_log_outbox','company_id',N'Empresa propietaria del registro; aplica aislamiento RLS multiempresa'),
('medical_history_access_log_outbox','is_demo_data',N'Indica si la fila es dato de demostración (true) frente a dato real (false)'),
('medical_history_access_log_outbox','created_at_utc',N'Marca temporal UTC de creación del registro en outbox de caja'),
('spare_part_inventory','mdct_code_v64',N'Código MDCT del recambio (esquema de codificación v6.4)'),
('spare_part_lot_traceability','lot_trace_id',N'Identificador único de la trazabilidad de lote (cradle-to-grave IATF 16949 8.5.5)'),
('spare_part_lot_traceability','fifo_position',N'Posición ordinal FIFO del lote en cola de consumo (retención 5+ años)'),
('spare_part_lot_traceability','spare_part_id',N'Referencia (clave foránea) a spare_part_inventory'),
('spare_part_lot_traceability','customer_id',N'UUID del cliente destinatario del lote (nulo si venta interna)'),
('spare_part_lot_traceability','production_lot',N'Identificador del lote de producción de origen'),
('spare_part_lot_traceability','customer_po_number',N'Número de orden de compra del cliente (nulo si sin PO)'),
('spare_part_lot_traceability','shipped_at',N'Marca temporal UTC del envío del lote al cliente'),
('spare_part_lot_traceability','quantity_shipped',N'Cantidad de unidades enviadas en este lote'),
('spare_part_lot_traceability','ship_doc_id',N'UUID del documento de envío/albarán asociado (nulo si no documentado)'),
('spare_part_lot_traceability','hash_chain',N'Hash encadenado para integridad forense (cadena de auditoría IATF)'),
('spare_part_lot_traceability','audit_ledger_id',N'Referencia a la entrada correspondiente del libro mayor de auditoría'),
('spare_part_lot_traceability','ship_address_country',N'País de destino del envío'),
('spare_part_lot_traceability','ship_carrier',N'Nombre del transportista o proveedor logístico'),
('spare_part_lot_traceability','ship_tracking_ref',N'Número de seguimiento proporcionado por el transportista'),
('spare_part_lot_traceability','returned_at',N'Marca temporal UTC de devolución del lote (nulo si no retornado)'),
('spare_part_lot_traceability','returned_reason',N'Motivo de la devolución (defecto, exceso, rechazo cliente, etc.)'),
('spare_part_lot_traceability','rma_id',N'UUID de la autorización de devolución (RMA) asociada'),
('spare_part_lot_traceability','company_id',N'Empresa propietaria del registro; aplica aislamiento RLS multiempresa'),
('spare_part_lot_traceability','department_id',N'Departamento propietario del registro (RLS)'),
('spare_part_lot_traceability','is_demo_data',N'Indica si la fila es dato de demostración (true) frente a dato real (false)'),
('spare_part_lot_traceability','created_at',N'Marca temporal UTC de creación del registro de trazabilidad'),
('spare_part_lot_traceability','created_by',N'Usuario que creó el registro de trazabilidad de lote'),
('spare_part_lot_traceability','modified_at',N'Marca temporal UTC de la última modificación del registro'),
('spare_part_lot_traceability','modified_by',N'Usuario que modificó por última vez el registro'),
('stock_reservations','is_demo_data',N'Indica si la fila es dato de demostración (true) frente a dato real (false)'),
('work_order_cost_summary','is_demo_data',N'Indica si la fila es dato de demostración (true) frente a dato real (false)'),
('work_order_spare_parts','is_demo_data',N'Indica si la fila es dato de demostración (true) frente a dato real (false)');

DECLARE @t sysname, @c sysname, @d nvarchar(400), @obj int;
DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT tbl,col,descr FROM @props;
OPEN cur; FETCH NEXT FROM cur INTO @t,@c,@d;
WHILE @@FETCH_STATUS=0
BEGIN
  SET @obj = OBJECT_ID('maintenance.'+@t);
  IF @obj IS NOT NULL AND COLUMNPROPERTY(@obj,@c,'ColumnId') IS NOT NULL
     AND NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id=@obj AND minor_id=COLUMNPROPERTY(@obj,@c,'ColumnId') AND name='MS_Description')
    EXEC sys.sp_addextendedproperty @name=N'MS_Description', @value=@d,
      @level0type=N'SCHEMA',@level0name=N'maintenance',
      @level1type=N'TABLE', @level1name=@t,
      @level2type=N'COLUMN',@level2name=@c;
  FETCH NEXT FROM cur INTO @t,@c,@d;
END
CLOSE cur; DEALLOCATE cur;

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='750')
  INSERT INTO dbo.migration_history (version,script_name,checksum,applied_by,applied_at,success,created_at,created_by)
  VALUES ('750',N'V750_inv_doc_100_maintenance_column_descriptions.sql','V750-INV-DOC-100-MAINTENANCE-72COLS',SUSER_SNAME(),SYSUTCDATETIME(),1,SYSUTCDATETIME(),SUSER_SNAME());

COMMIT;
