-- V599 — engineering.dies.stamping_material_id FK (Director 2026-05-30)
-- Director: "cuando estás definiendo el troquel tienes que elegir el tipo de
-- material que va a estampar, esto condiciona el material y el recubrimiento
-- de los componentes del troquel".
--
-- Existe ya engineering.stamping_material_library (50+ aceros/inox/al/cu/mg/ti).
-- Esta migración: añade FK + invariante futura INV-DIE-STAMPED-MATERIAL.
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON; SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
GO

-- Detectar tipo PK de stamping_material_library (puede ser id UUID o code NVARCHAR)
DECLARE @pk_col NVARCHAR(128);
SELECT TOP 1 @pk_col = c.name
FROM sys.tables t
INNER JOIN sys.indexes i ON i.object_id = t.object_id AND i.is_primary_key = 1
INNER JOIN sys.index_columns ic ON ic.object_id = i.object_id AND ic.index_id = i.index_id
INNER JOIN sys.columns c ON c.object_id = ic.object_id AND c.column_id = ic.column_id
WHERE t.name = 'stamping_material_library' AND SCHEMA_NAME(t.schema_id) = 'engineering';

PRINT 'PK stamping_material_library detected: ' + ISNULL(@pk_col, '<not_found>');
GO

-- Añadir columna stamping_material_id si no existe (UNIQUEIDENTIFIER si PK es id GUID)
IF NOT EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('engineering.dies') AND name = 'stamping_material_id'
)
BEGIN
    -- Detectar tipo de columna id de la library
    IF EXISTS (
        SELECT 1 FROM sys.columns c
        INNER JOIN sys.types t ON t.user_type_id = c.user_type_id
        WHERE c.object_id = OBJECT_ID('engineering.stamping_material_library')
          AND c.name = 'id' AND t.name = 'uniqueidentifier'
    )
    BEGIN
        ALTER TABLE engineering.dies ADD stamping_material_id UNIQUEIDENTIFIER NULL;
        PRINT 'V599 — engineering.dies.stamping_material_id UNIQUEIDENTIFIER añadida.';
    END
    ELSE
    BEGIN
        ALTER TABLE engineering.dies ADD stamping_material_id NVARCHAR(50) NULL;
        PRINT 'V599 — engineering.dies.stamping_material_id NVARCHAR(50) añadida (PK library es code).';
    END
END
GO

-- FK con NOCHECK (compatibilidad rows históricas) + intento CHECK CHECK CONSTRAINT
IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_keys
    WHERE name = 'FK_dies_stamping_material' AND parent_object_id = OBJECT_ID('engineering.dies')
)
BEGIN
    -- Determinar columna referenciada según tipo
    DECLARE @sql NVARCHAR(MAX);
    IF EXISTS (
        SELECT 1 FROM sys.columns c
        INNER JOIN sys.types t ON t.user_type_id = c.user_type_id
        WHERE c.object_id = OBJECT_ID('engineering.dies')
          AND c.name = 'stamping_material_id' AND t.name = 'uniqueidentifier'
    )
        SET @sql = N'ALTER TABLE engineering.dies WITH NOCHECK
                    ADD CONSTRAINT FK_dies_stamping_material
                    FOREIGN KEY (stamping_material_id)
                    REFERENCES engineering.stamping_material_library(id)';
    ELSE
        SET @sql = N'ALTER TABLE engineering.dies WITH NOCHECK
                    ADD CONSTRAINT FK_dies_stamping_material
                    FOREIGN KEY (stamping_material_id)
                    REFERENCES engineering.stamping_material_library(code)';

    EXEC sp_executesql @sql;
    PRINT 'V599 — FK_dies_stamping_material creado (NOCHECK).';

    -- Intentar promover a CHECKED (puede fallar si hay rows incompatibles)
    BEGIN TRY
        ALTER TABLE engineering.dies WITH CHECK CHECK CONSTRAINT FK_dies_stamping_material;
        PRINT 'V599 — FK promovida a CHECKED (trusted).';
    END TRY
    BEGIN CATCH
        PRINT 'V599 — FK queda is_not_trusted=1. Backfill manual requerido futuro.';
    END CATCH
END
GO

-- Índice para queries "todos dies con material X"
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'IX_dies_stamping_material'
      AND object_id = OBJECT_ID('engineering.dies')
)
    CREATE NONCLUSTERED INDEX IX_dies_stamping_material
    ON engineering.dies(stamping_material_id) WHERE is_active = 1;
GO

-- Registrar invariante INV-DIE-STAMPED-MATERIAL (pendiente apply Director sqlcmd)
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-DIE-STAMPED-MATERIAL')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-DIE-STAMPED-MATERIAL',
        'engineering.dies activos producción NORMAL deben declarar stamping_material_id',
        N'Director 2026-05-30: troquel sin material a estampar declarado no puede entrar a producción.'
        + N' Material a estampar condiciona steel grade + coating de los componentes (IATF §8.3).'
        + N' Permitido NULL solo en dies en diseño (is_active=0) o sandbox (is_demo_data=1).',
        'engineering',
        'BD',
        N'Director 2026-05-30 + IATF 16949 §8.3 design knowledge of final application',
        N'En SYSTEM_MODE=NORMAL ningún die activo con is_demo_data=0 puede tener stamping_material_id NULL.',
        N'SELECT COUNT(*) AS violations FROM engineering.dies '
        + N'WHERE is_active = 1 AND is_demo_data = 0 AND stamping_material_id IS NULL '
        + N'  AND EXISTS (SELECT 1 FROM dbo.system_state WHERE mode = ''NORMAL'')',
        'HIGH', 1, SYSUTCDATETIME()
    );
    PRINT 'V599 — INV-DIE-STAMPED-MATERIAL registrada.';
END
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='599')
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
VALUES ('599', 'V599_dies_stamping_material_fk.sql', '__V599_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT 'V599 — Material estampado FK + invariante aplicado.';
GO
