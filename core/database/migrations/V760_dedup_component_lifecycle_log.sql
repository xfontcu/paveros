/* ============================================================================
   V760 - Deduplicacion de component_lifecycle_log - consistencia de esquema
   ----------------------------------------------------------------------------
   Hallazgo (lectura SSMS read-only 2026-06-09):
     Existen DOS tablas con el mismo nombre en esquemas distintos:
       - maintenance.component_lifecycle_log : 1 fila, 22 columnas, CANONICA.
         Tiene la suite completa de triggers de auditoria/append-only/hash:
           TR_lifecycle_hash_on_insert, TR_lifecycle_append_only_update,
           TR_lifecycle_no_delete, tr_component_lifecycle_log_audit,
           trg_audit_maintenance_component_lifecycle_log, integrity_hash, row_id.
         FKs a engineering.component_instances, engineering.dies,
         maintenance.work_orders, master.locations/materials, box00_adn.staff.
       - engineering.component_lifecycle_log : 0 filas, 13 columnas, SIN datos
         y SIN la suite de hash/append-only. Duplicado vestigial.

   Decision: maintenance.component_lifecycle_log es la canonica (datos + hash
   chain + triggers IATF). La copia engineering esta VACIA -> se retira de forma
   segura. No hay datos que migrar (0 filas). Antes de DROP se verifica en tiempo
   de ejecucion que sigue vacia y sin FKs entrantes (fail-safe).

   Convencion: idempotente, ASCII-only, SET NOCOUNT ON, batches GO. NO toca la
   tabla canonica de maintenance. NO borra datos (la tabla retirada esta vacia).
   ============================================================================ */
SET NOCOUNT ON;
GO

/* 1. Retirar engineering.component_lifecycle_log SOLO si: existe, esta vacia y  */
/*    no tiene FKs entrantes apuntando a ella (fail-safe contra dependencias).   */
IF OBJECT_ID('engineering.component_lifecycle_log','U') IS NOT NULL
BEGIN
  DECLARE @rows BIGINT;
  DECLARE @inbound_fks INT;

  SELECT @rows = COUNT_BIG(*) FROM engineering.component_lifecycle_log;

  SELECT @inbound_fks = COUNT(*)
  FROM sys.foreign_keys
  WHERE referenced_object_id = OBJECT_ID('engineering.component_lifecycle_log');

  IF @rows = 0 AND @inbound_fks = 0
  BEGIN
    /* Soltar primero los FKs salientes y triggers propios (idempotente) */
    DECLARE @sql NVARCHAR(MAX) = N'';
    SELECT @sql = @sql + N'ALTER TABLE engineering.component_lifecycle_log DROP CONSTRAINT '
                  + QUOTENAME(name) + N';' + CHAR(10)
    FROM sys.foreign_keys
    WHERE parent_object_id = OBJECT_ID('engineering.component_lifecycle_log');
    IF LEN(@sql) > 0 EXEC sp_executesql @sql;

    DROP TABLE engineering.component_lifecycle_log;
  END
  ELSE
  BEGIN
    /* No-op seguro: si aparecieran datos o dependencias, NO se borra nada. */
    PRINT 'V760: engineering.component_lifecycle_log NO retirada (rows='
          + CAST(@rows AS VARCHAR(20)) + ', inbound_fks='
          + CAST(@inbound_fks AS VARCHAR(10)) + '). Revisar manualmente.';
  END
END
GO

/* 2. Registro en migration_history (formato real: version = entero) ----------- */
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '760')
BEGIN
  INSERT INTO dbo.migration_history (version, script_name, applied_by, applied_at, success)
  VALUES ('760', 'V760_dedup_component_lifecycle_log.sql', SUSER_SNAME(), SYSUTCDATETIME(), 1);
END
GO
