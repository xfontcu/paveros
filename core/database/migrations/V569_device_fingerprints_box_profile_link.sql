-- ============================================================================
-- V569 — dome_iam.device_fingerprints FK → nexus.boxes + ui.device_profiles
-- ============================================================================
-- Hito 1 Sprint 4 paso 1/7 — Cierre DT-ADR025-05 corregida.
--
-- CONTEXTO:
--   Sonnet detectó al redactar ADR-025 que "ui.device_profiles carece de FK
--   a nexus.boxes para mapear device a caja departamental". Inspección
--   minuciosa post-Sprint 3 revela que la afirmación es parcialmente
--   incorrecta:
--
--     - ui.device_profiles (4 filas) son PLANTILLAS GLOBALES de TIPO de
--       dispositivo: industrial_press, mobile_tablet, office_desk,
--       plc_terminal. NO son instancias.
--
--     - dome_iam.device_fingerprints (77 filas) son las INSTANCIAS reales
--       de dispositivos vistos por el sistema (fingerprint_hash unique
--       por device físico).
--
--     - nexus.boxes (38 filas) son las cajas constitucionales del enjambre
--       (BOX-COM-* empresas, BOX-DEP-* departamentos).
--
--   Lo correcto NO es FK device_profiles→boxes (perfiles son globales sin
--   contexto de caja). Lo correcto es: enriquecer device_fingerprints con
--     box_id           → caja departamental donde se usa el device
--     device_profile_code → tipo de device (UI adapter ADR-015)
--
-- ALINEACIÓN ARQUITECTURA OBJETIVO:
--   Memoria [[paveros-arquitectura-enjambre-objetivo]] del 2026-05-29
--   firma directiva permanente: "usuarios cuelgan de su caja departamental
--   (con tablet/portátil/sobremesa)". V569 implementa el modelo de datos
--   que sustenta ese diagrama:
--
--     nexus.boxes (caja departamental)
--           │
--           │ ON 1:N
--           ▼
--     dome_iam.device_fingerprints (instancia física)
--           │
--           │ tiene tipo
--           ▼
--     ui.device_profiles (plantilla UI/ergonomía ADR-015)
--
-- DECISIÓN — regla 10×opciones aplicada:
--   O1  Solo box_id FK                          — 8/10
--   O2  Solo en operator_machine_sessions       — 5/10 (cobertura parcial)
--   O3  Tabla nueva dome_iam.device_box_assigns — 7/10 (over-eng)
--   O4  ALTER device_profiles añadir box_id     — 2/10 (modelo incorrecto)
--   O5  Nueva tabla nexus.box_devices           — 6/10
--   O6  Vista materializada                     — 5/10 (no resuelve modelo)
--   O7  JSON en sessions                        — 3/10 (anti-pattern)
--   O8  Auto-discovery por IP subnet            — 4/10 (no fiable LAN)
--   O9  Push a user_sessions box_id             — 6/10 (session ≠ device)
--   O10 box_id + device_profile_code en device_fingerprints + vista nexus.v_box_devices — 10/10 ★
--
--   ELEGIDA O10. Datos donde corresponden, FKs propias, vista de navegación
--   inversa para queries Hub/Caja.
--
-- SOLO ADITIVO:
--   ADD COLUMN nullable (cero rows afectadas, idempotente con check),
--   ADD FK con ON DELETE SET NULL (caja eliminada → device huérfano, no
--   borrado; histórico preservado),
--   ADD FILTERED INDEX,
--   CREATE VIEW nexus.v_box_devices.
--
-- INVARIANTE NUEVO:
--   INV-DEVICE-BOX-COV — % devices trusted que tienen box_id asignado.
--   Esperado: 0% hoy (devices históricos sin box), creciente conforme
--   ADR-025 H3 POC empiece a registrar devices por caja.
--
-- LECCIONES APLICADAS:
--   - feedback_verificar_todo_nunca_inventar: inspección de 4 schemas
--     (device_profiles, boxes, device_fingerprints, operator_sessions)
--     antes de decidir.
--   - feedback_10_opciones_perfeccion: 10 opciones evaluadas explícitas.
--   - feedback_alinear_con_enjambre_arquitectura: V569 construye HACIA
--     la arquitectura objetivo, no contra ella.
-- ============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET NUMERIC_ROUNDABORT OFF;
SET XACT_ABORT ON;
SET NOCOUNT ON;
GO

PRINT '';
PRINT '═══════════════════════════════════════════════════════════════';
PRINT '  V569 — device_fingerprints FK → boxes + profiles';
PRINT '═══════════════════════════════════════════════════════════════';
PRINT '';

-- ============================================================
-- FASE 0 — DROP vista + filtered index si dependen de device_profile_code
-- ============================================================
IF OBJECT_ID('nexus.v_box_devices') IS NOT NULL
BEGIN
    DROP VIEW nexus.v_box_devices;
    PRINT '   = DROP nexus.v_box_devices temporal (será recreada en FASE 6).';
END

IF EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('dome_iam.device_fingerprints')
      AND name = 'IX_device_fingerprints_box'
)
BEGIN
    DROP INDEX IX_device_fingerprints_box ON dome_iam.device_fingerprints;
    PRINT '   = DROP IX_device_fingerprints_box temporal (será recreado en FASE 5).';
END
GO

-- ============================================================
-- FASE 1 — ADD COLUMN box_id
-- ============================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('dome_iam.device_fingerprints')
      AND name = 'box_id'
)
BEGIN
    ALTER TABLE dome_iam.device_fingerprints ADD box_id UNIQUEIDENTIFIER NULL;
    PRINT '   + dome_iam.device_fingerprints.box_id añadida (NULL).';
END
ELSE PRINT '   = dome_iam.device_fingerprints.box_id ya existe — skip.';
GO

-- ============================================================
-- FASE 2 — ADD COLUMN device_profile_code
-- ============================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('dome_iam.device_fingerprints')
      AND name = 'device_profile_code'
)
BEGIN
    -- VARCHAR(20) para alinear con ui.device_profiles.profile_code (requisito FK).
    ALTER TABLE dome_iam.device_fingerprints ADD device_profile_code VARCHAR(20) NULL;
    PRINT '   + dome_iam.device_fingerprints.device_profile_code añadida (VARCHAR(20) NULL).';
END
ELSE
BEGIN
    -- Idempotente: si ya existe pero con longitud incorrecta, alinear.
    DECLARE @current_len INT;
    SELECT @current_len = CHARACTER_MAXIMUM_LENGTH FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA='dome_iam' AND TABLE_NAME='device_fingerprints' AND COLUMN_NAME='device_profile_code';
    IF @current_len <> 20
    BEGIN
        ALTER TABLE dome_iam.device_fingerprints ALTER COLUMN device_profile_code VARCHAR(20) NULL;
        PRINT '   + ALTER COLUMN device_profile_code VARCHAR(' + CAST(@current_len AS varchar) + ')→VARCHAR(20) para alinear FK.';
    END
    ELSE PRINT '   = dome_iam.device_fingerprints.device_profile_code ya es VARCHAR(20) — skip.';
END
GO

-- ============================================================
-- FASE 3 — FK box_id → nexus.boxes
-- ============================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_device_fingerprints_box_id'
)
BEGIN
    ALTER TABLE dome_iam.device_fingerprints
        ADD CONSTRAINT FK_device_fingerprints_box_id
            FOREIGN KEY (box_id) REFERENCES nexus.boxes(id)
            ON DELETE SET NULL;
    PRINT '   + FK_device_fingerprints_box_id creada (ON DELETE SET NULL).';
END
ELSE PRINT '   = FK_device_fingerprints_box_id ya existe — skip.';
GO

-- ============================================================
-- FASE 4 — FK device_profile_code → ui.device_profiles
-- ============================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_device_fingerprints_profile_code'
)
BEGIN
    ALTER TABLE dome_iam.device_fingerprints
        ADD CONSTRAINT FK_device_fingerprints_profile_code
            FOREIGN KEY (device_profile_code) REFERENCES ui.device_profiles(profile_code)
            ON DELETE SET NULL;
    PRINT '   + FK_device_fingerprints_profile_code creada (ON DELETE SET NULL).';
END
ELSE PRINT '   = FK_device_fingerprints_profile_code ya existe — skip.';
GO

-- ============================================================
-- FASE 5 — Filtered index (solo devices con box asignada)
-- ============================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('dome_iam.device_fingerprints')
      AND name = 'IX_device_fingerprints_box'
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_device_fingerprints_box
        ON dome_iam.device_fingerprints (box_id)
        INCLUDE (device_profile_code, is_trusted, last_seen_at)
        WHERE box_id IS NOT NULL;
    PRINT '   + IX_device_fingerprints_box creado (filtered NOT NULL).';
END
ELSE PRINT '   = IX_device_fingerprints_box ya existe — skip.';
GO

-- ============================================================
-- FASE 6 — Vista nexus.v_box_devices (navegación caja → devices)
-- ============================================================
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

CREATE VIEW nexus.v_box_devices
WITH SCHEMABINDING
AS
SELECT
    b.id                       AS box_id,
    b.box_code                 AS box_code,
    b.box_name                 AS box_name,
    b.scope_type               AS box_scope_type,
    df.fingerprint_id          AS device_fingerprint_id,
    df.device_profile_code     AS device_profile_code,
    p.display_name             AS device_profile_display,
    df.is_trusted              AS is_trusted,
    df.first_seen_at           AS device_first_seen,
    df.last_seen_at            AS device_last_seen,
    df.user_id                 AS device_owner_user_id
FROM nexus.boxes               b
INNER JOIN dome_iam.device_fingerprints df ON df.box_id = b.id
LEFT  JOIN ui.device_profiles  p          ON p.profile_code = df.device_profile_code;
GO

PRINT '   + nexus.v_box_devices ALTER aplicado (SCHEMABINDING).';
GO

-- ============================================================
-- FASE 7 — INV-DEVICE-BOX-COV preventivo
-- ============================================================
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-DEVICE-BOX-COV')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-DEVICE-BOX-COV',
        'Devices trusted deben tener box_id asignado',
        N'Forense H3 enjambre — todo device trusted debe estar mapeado a su caja departamental. '
        + N'Hoy: 0% cobertura (devices históricos sin box). Esperado: crecimiento conforme '
        + N'ADR-025 H3 POC empiece a registrar devices por caja. NO bloqueante hasta H3.',
        'arquitectura',
        'BD',
        N'DT-ADR025-05 cierre V569',
        N'Devices trusted con box_id IS NULL son tolerados hasta H3.',
        N'SELECT COUNT_BIG(*) AS violations FROM dome_iam.device_fingerprints '
        + N'WHERE is_trusted = 1 AND box_id IS NULL '
        + N'  AND last_seen_at > DATEADD(DAY, -90, GETDATE())',
        'LOW',
        0,  -- DESACTIVADO hasta H3 POC enjambre arranca
        SYSUTCDATETIME()
    );
    PRINT '   + INV-DEVICE-BOX-COV creado (is_active=0 hasta H3 POC).';
END
ELSE PRINT '   = INV-DEVICE-BOX-COV ya existe — skip.';
GO

-- ============================================================
-- FASE 8 — Verificación
-- ============================================================
DECLARE @cols INT, @fks INT, @idxs INT, @views INT, @invs INT;

SELECT @cols = COUNT(*) FROM sys.columns
WHERE object_id = OBJECT_ID('dome_iam.device_fingerprints')
  AND name IN ('box_id', 'device_profile_code');

SELECT @fks = COUNT(*) FROM sys.foreign_keys
WHERE name IN ('FK_device_fingerprints_box_id', 'FK_device_fingerprints_profile_code');

SELECT @idxs = COUNT(*) FROM sys.indexes
WHERE object_id = OBJECT_ID('dome_iam.device_fingerprints')
  AND name = 'IX_device_fingerprints_box';

SELECT @views = COUNT(*) FROM sys.views
WHERE object_id = OBJECT_ID('nexus.v_box_devices');

SELECT @invs = COUNT(*) FROM dbo.business_invariants
WHERE code = 'INV-DEVICE-BOX-COV';

PRINT '';
PRINT '   FASE 8 — Verificación:';
PRINT '     Columnas añadidas:  ' + CAST(@cols AS varchar) + '/2';
PRINT '     FKs creadas:        ' + CAST(@fks AS varchar) + '/2';
PRINT '     Filtered index:     ' + CAST(@idxs AS varchar) + '/1';
PRINT '     Vista creada:       ' + CAST(@views AS varchar) + '/1';
PRINT '     INV creado:         ' + CAST(@invs AS varchar) + '/1';
IF @cols=2 AND @fks=2 AND @idxs=1 AND @views=1 AND @invs=1
    PRINT '     ✅ PASS — DT-ADR025-05 cerrada al 100%.';
ELSE
    PRINT '     ⚠ WARN — revisar componentes faltantes.';
GO

-- ============================================================
-- FASE 9 — migration_history
-- ============================================================
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='569')
INSERT INTO dbo.migration_history
       (version, script_name, checksum, applied_by, applied_at, success,
        created_at, created_by, modified_at, modified_by)
VALUES ('569', 'V569_device_fingerprints_box_profile_link.sql', '__V569_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT '';
PRINT 'V569 COMPLETADA — DT-ADR025-05 cerrada raíz, puerta H3 enjambre abierta.';
GO
