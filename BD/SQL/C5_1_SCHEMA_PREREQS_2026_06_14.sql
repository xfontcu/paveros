-- ============================================================================
-- FASE C5.1 — Prerrequisitos de esquema para el worker offline
-- Aditivos, idempotentes, reversibles. No tocan datos de negocio.
-- (El worker en sí = código backend, requiere firma del Director.)
-- Ejecutar con sqlcmd -I o SSMS.
-- ============================================================================
USE PaverBD_STAGING;
GO
SET NOCOUNT ON; SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

-- 1. cupula_local_replica: anti-manipulación (replica_tamper) + anti-replay (snapshot_version)
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('dome_core.cupula_local_replica') AND name='replica_tamper')
  ALTER TABLE dome_core.cupula_local_replica ADD replica_tamper BIT NOT NULL CONSTRAINT DF_clr_tamper DEFAULT(0);
GO
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('dome_core.cupula_local_replica') AND name='snapshot_version')
  ALTER TABLE dome_core.cupula_local_replica ADD snapshot_version BIGINT NOT NULL CONSTRAINT DF_clr_ver DEFAULT(1);
GO

-- 2. cupula_health_log: desfase de reloj entre nodos (clock_skew_ms)
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('dome_core.cupula_health_log') AND name='clock_skew_ms')
  ALTER TABLE dome_core.cupula_health_log ADD clock_skew_ms INT NULL;
GO

-- 3. nexus.identity_ranges (NUEVA): gobierno de rangos de ID por nodo para los 3 append-logs bigint
IF OBJECT_ID('nexus.identity_ranges') IS NULL
BEGIN
  CREATE TABLE nexus.identity_ranges (
    id              UNIQUEIDENTIFIER NOT NULL CONSTRAINT PK_identity_ranges PRIMARY KEY DEFAULT NEWID(),
    box_id          UNIQUEIDENTIFIER NOT NULL,           -- caja (FK lógica a nexus.boxes.id)
    node_id         INT NOT NULL,                        -- entero estable por nodo (1..1.000.000)
    table_name      VARCHAR(128) NOT NULL,               -- spc_readings / telemetry.data_points / iot.telemetry_raw
    range_start     BIGINT NOT NULL,
    range_end       BIGINT NOT NULL,
    current_high_water BIGINT NOT NULL DEFAULT(0),
    assigned_at     DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
    assigned_by     NVARCHAR(128) NULL,
    CONSTRAINT UQ_identity_ranges_node_table UNIQUE (node_id, table_name),
    CONSTRAINT CK_identity_ranges_order CHECK (range_end > range_start)
  );
END
GO

-- VERIFICACIÓN (FORMA real)
SELECT
  CASE WHEN COL_LENGTH('dome_core.cupula_local_replica','replica_tamper') IS NOT NULL THEN 'SI' ELSE 'NO' END AS clr_tamper,
  CASE WHEN COL_LENGTH('dome_core.cupula_local_replica','snapshot_version') IS NOT NULL THEN 'SI' ELSE 'NO' END AS clr_version,
  CASE WHEN COL_LENGTH('dome_core.cupula_health_log','clock_skew_ms') IS NOT NULL THEN 'SI' ELSE 'NO' END AS health_skew,
  CASE WHEN OBJECT_ID('nexus.identity_ranges') IS NOT NULL THEN 'SI' ELSE 'NO' END AS tabla_identity_ranges,
  (SELECT COUNT(*) FROM dome_core.cupula_local_replica) AS snapshots_intactos;
GO

/* ROLLBACK:
   ALTER TABLE dome_core.cupula_local_replica DROP CONSTRAINT DF_clr_tamper; ALTER TABLE dome_core.cupula_local_replica DROP COLUMN replica_tamper;
   ALTER TABLE dome_core.cupula_local_replica DROP CONSTRAINT DF_clr_ver;    ALTER TABLE dome_core.cupula_local_replica DROP COLUMN snapshot_version;
   ALTER TABLE dome_core.cupula_health_log DROP COLUMN clock_skew_ms;
   DROP TABLE nexus.identity_ranges;
*/
