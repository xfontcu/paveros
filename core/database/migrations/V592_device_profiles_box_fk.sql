-- V592 — DT-ADR025-05: FK ui.device_profiles.box_id → nexus.boxes
-- Concilio Forense Mitocondrial 2026-05-29 Bloque D Experto 33 UX + 8 Comercial:
-- "Sin esta FK, ningún device sabe a qué caja conectar. Es el equivalente UX de
-- construir 15 cajas perfectas y no poner carteles en las puertas."
-- Bloqueante H3 POC enjambre Hub-Cajas air-gapped (ADR-025).
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON; SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
GO

-- Añadir box_id a device_profiles
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('ui.device_profiles') AND name='box_id')
BEGIN
    ALTER TABLE ui.device_profiles ADD box_id UNIQUEIDENTIFIER NULL;
    PRINT 'V592 — ui.device_profiles.box_id añadido (nullable inicial para migración).';
END
GO

-- Añadir failover_behavior: comportamiento si caja no responde
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('ui.device_profiles') AND name='failover_behavior')
BEGIN
    ALTER TABLE ui.device_profiles ADD failover_behavior NVARCHAR(30) NOT NULL
        DEFAULT 'maintenance_screen'
        CONSTRAINT CK_device_profiles_failover CHECK (failover_behavior IN
            ('maintenance_screen', 'connect_to_hub_direct', 'queue_local_offline'));
    PRINT 'V592 — failover_behavior añadido con check constraint.';
END
GO

-- FK constraint
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name='FK_device_profiles_box')
BEGIN
    ALTER TABLE ui.device_profiles WITH NOCHECK ADD CONSTRAINT FK_device_profiles_box
        FOREIGN KEY (box_id) REFERENCES nexus.boxes(id);
    -- Trust constraint si datos consistentes (NULL ok mientras migración)
    BEGIN TRY
        ALTER TABLE ui.device_profiles WITH CHECK CHECK CONSTRAINT FK_device_profiles_box;
        PRINT 'V592 — FK_device_profiles_box CHECK trust activado.';
    END TRY
    BEGIN CATCH
        PRINT 'V592 — FK creada NOCHECK (datos no trustable aún — refrescar tras pobrar box_id).';
    END CATCH
END
GO

-- Índice para resolución rápida device → box
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name='IX_device_profiles_box')
    CREATE INDEX IX_device_profiles_box ON ui.device_profiles(box_id) WHERE box_id IS NOT NULL;
GO

-- Invariante: device profiles activos deben tener box_id en modo enjambre
-- (Por ahora soft warning, NOT NULL será post H3 POC)
-- INV-DEV-PROFILE-BOX-FK pendiente check_invariants.py registration

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='592')
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
VALUES ('592', 'V592_device_profiles_box_fk.sql', '__V592_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT 'V592 — DT-ADR025-05 FK device_profiles → nexus.boxes aplicada.';
PRINT 'Próximo: poblar box_id en device_profiles existentes + activar NOT NULL en H3 POC.';
GO
