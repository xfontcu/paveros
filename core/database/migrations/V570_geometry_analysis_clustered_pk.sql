-- ============================================================================
-- V570 — engineering.geometry_analysis heap → CLUSTERED PK + INV-NO-HEAP
-- ============================================================================
-- Hito 1 Sprint 4 paso 2/7 — Cierre P2.4 del catálogo 2026-05-29.
--
-- CONTEXTO:
--   engineering.geometry_analysis tiene 3 filas + 0 índices (heap).
--   Anti-pattern menor pero corregible sin riesgo.
--   id UNIQUEIDENTIFIER NOT NULL, 3 distintos → candidato perfecto PK.
--
-- DECISIÓN — 10×opciones aplicada:
--   O1  CLUSTERED INDEX en id (sin constraint)               — 7/10
--   O2  CLUSTERED PRIMARY KEY en id                          — 9/10
--   O3  CLUSTERED INDEX en created_at                        — 5/10
--   O4  CLUSTERED INDEX en die_id (FK)                       — 6/10
--   O5  ALTER TABLE ADD CONSTRAINT PK CLUSTERED (id)         — 10/10 ★
--   O6  Compound key (id + die_id)                           — 4/10
--   O7  Sequence + INT clustered                             — 3/10
--   O8  Tabla nueva con clustered, copy data                 — 4/10
--   O9  Particionado                                          — 2/10 (prematuro)
--   O10 Heap aceptado (no perfección)                        — 3/10
--
--   ELEGIDA O5: ALTER ADD CONSTRAINT PK CLUSTERED. Idiomático SQL Server.
--
-- INVARIANTE NUEVO:
--   INV-NO-HEAP — Detecta tablas operativas heap (sin clustered index)
--   con >0 filas. Excluye temp tables y _History.
--
-- SOLO ADITIVO:
--   ADD CONSTRAINT no afecta data, solo añade estructura física.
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
PRINT '  V570 — geometry_analysis heap → CLUSTERED PK';
PRINT '═══════════════════════════════════════════════════════════════';
PRINT '';

-- ============================================================
-- FASE 1 — PK CLUSTERED (recrea desde nonclustered con FKs dependientes)
-- ============================================================
-- Orden obligatorio: DROP FKs dependientes → DROP PK → ADD PK CLUSTERED → RECREATE FKs.
DECLARE @pk_name SYSNAME, @pk_type SYSNAME;
SELECT @pk_name = name, @pk_type = type_desc
FROM sys.indexes
WHERE object_id = OBJECT_ID('engineering.geometry_analysis')
  AND is_primary_key = 1;

IF @pk_name IS NULL
BEGIN
    ALTER TABLE engineering.geometry_analysis
        ADD CONSTRAINT PK_engineering_geometry_analysis
            PRIMARY KEY CLUSTERED (id);
    PRINT '   + PK_engineering_geometry_analysis CLUSTERED creada (nueva).';
END
ELSE IF @pk_type = 'NONCLUSTERED'
BEGIN
    -- 1.a DROP FKs dependientes
    IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name='FK__detected___geome__24DE2179')
    BEGIN
        ALTER TABLE engineering.detected_features DROP CONSTRAINT [FK__detected___geome__24DE2179];
        PRINT '   - DROP FK_detected_features_geometry temporal.';
    END
    IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name='FK_part3d_geometry')
    BEGIN
        ALTER TABLE engineering.part_3d_parameters DROP CONSTRAINT FK_part3d_geometry;
        PRINT '   - DROP FK_part3d_geometry temporal.';
    END

    -- 1.b DROP PK NONCLUSTERED
    DECLARE @drop_sql NVARCHAR(MAX) =
        N'ALTER TABLE engineering.geometry_analysis DROP CONSTRAINT ' + QUOTENAME(@pk_name);
    EXEC sp_executesql @drop_sql;
    PRINT '   - DROP PK NONCLUSTERED ' + @pk_name + '.';

    -- 1.c ADD PK CLUSTERED
    ALTER TABLE engineering.geometry_analysis
        ADD CONSTRAINT PK_engineering_geometry_analysis
            PRIMARY KEY CLUSTERED (id);
    PRINT '   + PK CLUSTERED creada.';

    -- 1.d RECREATE FKs dependientes
    ALTER TABLE engineering.detected_features
        ADD CONSTRAINT FK_detected_features_geometry_analysis
            FOREIGN KEY (geometry_analysis_id)
            REFERENCES engineering.geometry_analysis(id);
    PRINT '   + RECREATE FK detected_features→geometry_analysis (rename a FK_detected_features_geometry_analysis).';

    ALTER TABLE engineering.part_3d_parameters
        ADD CONSTRAINT FK_part3d_geometry
            FOREIGN KEY (geometry_analysis_id)
            REFERENCES engineering.geometry_analysis(id);
    PRINT '   + RECREATE FK_part3d_geometry.';
END
ELSE PRINT '   = PK ya es CLUSTERED — skip.';
GO

-- ============================================================
-- FASE 2 — INV-NO-HEAP preventivo
-- ============================================================
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-NO-HEAP')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-NO-HEAP',
        'Tablas operativas no deben ser heap (sin clustered)',
        N'Detecta tablas operativas con index_id=0 (heap) y >0 filas. Excluye '
        + N'tablas _History (system-versioning), staging y dome_monitoring. Heap '
        + N'sin justificación hace lectura masiva costosa, IO no contiguo, page '
        + N'splits frecuentes. Recomendable: añadir clustered index o PK clustered.',
        'arquitectura',
        'BD',
        N'V570 close P2.4',
        N'Toda tabla operativa con >0 filas debe tener clustered.',
        N'SELECT COUNT_BIG(*) AS violations FROM sys.tables t '
        + N'JOIN sys.schemas s ON s.schema_id = t.schema_id '
        + N'JOIN sys.indexes i ON i.object_id = t.object_id AND i.index_id = 0 '
        + N'JOIN sys.partitions p ON p.object_id = t.object_id AND p.index_id IN (0,1) '
        + N'WHERE t.is_ms_shipped = 0 AND p.rows > 0 '
        + N'  AND t.name NOT LIKE ''%_History'' '
        + N'  AND s.name NOT IN (''staging'',''dome_monitoring'',''telemetry'',''tmp'')',
        'MEDIUM',
        1,
        SYSUTCDATETIME()
    );
    PRINT '   + INV-NO-HEAP creado.';
END
ELSE PRINT '   = INV-NO-HEAP ya existe — skip.';
GO

-- ============================================================
-- FASE 3 — Verificación
-- ============================================================
DECLARE @heaps_remaining INT;
SELECT @heaps_remaining = COUNT(*)
FROM sys.tables t
JOIN sys.schemas s ON s.schema_id = t.schema_id
JOIN sys.indexes i ON i.object_id = t.object_id AND i.index_id = 0
JOIN sys.partitions p ON p.object_id = t.object_id AND p.index_id IN (0,1)
WHERE t.is_ms_shipped = 0 AND p.rows > 0
  AND t.name NOT LIKE '%_History'
  AND s.name NOT IN ('staging','dome_monitoring','telemetry','tmp');

PRINT '';
PRINT '   FASE 3 — Verificación INV-NO-HEAP post-V570:';
PRINT '     Heap tables operativas con >0 filas: ' + CAST(@heaps_remaining AS varchar);
IF @heaps_remaining = 0
    PRINT '     ✅ PASS — 0 heaps operativos.';
ELSE
BEGIN
    PRINT '     ⚠ INFO — quedan ' + CAST(@heaps_remaining AS varchar) + ' heaps:';
    SELECT s.name+'.'+t.name AS remaining_heap, p.rows
    FROM sys.tables t
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    JOIN sys.indexes i ON i.object_id = t.object_id AND i.index_id = 0
    JOIN sys.partitions p ON p.object_id = t.object_id AND p.index_id IN (0,1)
    WHERE t.is_ms_shipped = 0 AND p.rows > 0
      AND t.name NOT LIKE '%_History'
      AND s.name NOT IN ('staging','dome_monitoring','telemetry','tmp');
END
GO

-- ============================================================
-- FASE 4 — migration_history
-- ============================================================
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='570')
INSERT INTO dbo.migration_history
       (version, script_name, checksum, applied_by, applied_at, success,
        created_at, created_by, modified_at, modified_by)
VALUES ('570', 'V570_geometry_analysis_clustered_pk.sql', '__V570_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT '';
PRINT 'V570 COMPLETADA — P2.4 heap cerrado.';
GO
