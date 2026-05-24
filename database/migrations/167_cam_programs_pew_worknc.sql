/*
 * Migration 167 — CAM Programs (PEW/WorkNC) & Tool Libraries
 * PaverBD — Grupo Paver
 * 2026-04-06
 *
 * Creates:
 *   - engineering.cam_programs_pew: programas CAM generados desde PEW/WorkNC
 *   - engineering.cam_tool_libraries: biblioteca de herramientas de corte
 *   - engineering.v_cam_program_summary: vista resumen con troquel y herramientas
 *
 * Experto #33: "Traduccion CAD->BD sin errores."
 * Experto #45: "El mecanizador recibe plantilla perfecta."
 */

SET NOCOUNT ON;
SET XACT_ABORT ON;
BEGIN TRANSACTION;

-- ============================================================
-- 1. engineering.cam_tool_libraries
-- ============================================================
IF NOT EXISTS (SELECT 1 FROM sys.tables t
    JOIN sys.schemas s ON t.schema_id = s.schema_id
    WHERE s.name = 'engineering' AND t.name = 'cam_tool_libraries')
BEGIN
    CREATE TABLE engineering.cam_tool_libraries (
        id              UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        tool_code       VARCHAR(50)      NOT NULL,
        tool_type       VARCHAR(30)      NOT NULL,
        diameter_mm     DECIMAL(8,3)     NULL,
        length_mm       DECIMAL(8,2)     NULL,
        material        VARCHAR(50)      NULL,
        manufacturer    VARCHAR(100)     NULL,
        cost_eur        DECIMAL(10,2)    NULL,
        avg_life_minutes INT             NULL,
        is_active       BIT              NOT NULL DEFAULT 1,
        created_at      DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
        updated_at      DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),

        CONSTRAINT PK_cam_tool_libraries PRIMARY KEY CLUSTERED (id),
        CONSTRAINT UQ_cam_tool_libraries_code UNIQUE (tool_code),
        CONSTRAINT CK_cam_tool_type CHECK (tool_type IN (
            'end_mill', 'ball_nose', 'drill', 'tap', 'reamer',
            'edm_wire', 'edm_electrode', 'insert', 'form_tool'
        )),
        CONSTRAINT CK_cam_tool_diameter CHECK (diameter_mm IS NULL OR diameter_mm > 0),
        CONSTRAINT CK_cam_tool_length CHECK (length_mm IS NULL OR length_mm > 0),
        CONSTRAINT CK_cam_tool_cost CHECK (cost_eur IS NULL OR cost_eur >= 0),
        CONSTRAINT CK_cam_tool_life CHECK (avg_life_minutes IS NULL OR avg_life_minutes > 0)
    );

    PRINT 'Created engineering.cam_tool_libraries';
END;
GO

-- ============================================================
-- 2. engineering.cam_programs_pew
-- ============================================================
IF NOT EXISTS (SELECT 1 FROM sys.tables t
    JOIN sys.schemas s ON t.schema_id = s.schema_id
    WHERE s.name = 'engineering' AND t.name = 'cam_programs_pew')
BEGIN
    CREATE TABLE engineering.cam_programs_pew (
        id                    UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        die_id                UNIQUEIDENTIFIER NOT NULL,
        component_def_id      UNIQUEIDENTIFIER NULL,
        program_name          NVARCHAR(200)    NOT NULL,
        program_type          VARCHAR(30)      NOT NULL,
        machine_category      VARCHAR(50)      NULL,
        estimated_time_minutes DECIMAL(10,2)   NULL,
        tool_list_json        NVARCHAR(MAX)    NULL,
        file_path             NVARCHAR(500)    NULL,
        worknc_project_id     VARCHAR(100)     NULL,
        cam_source            VARCHAR(30)      NOT NULL DEFAULT 'manual',
        status                VARCHAR(20)      NOT NULL DEFAULT 'draft',
        notes                 NVARCHAR(1000)   NULL,
        company_id            INT              NOT NULL DEFAULT 1,
        created_by            UNIQUEIDENTIFIER NULL,
        created_at            DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
        updated_at            DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
        validated_by          UNIQUEIDENTIFIER NULL,
        validated_at          DATETIME2        NULL,
        released_by           UNIQUEIDENTIFIER NULL,
        released_at           DATETIME2        NULL,
        is_active             BIT              NOT NULL DEFAULT 1,

        CONSTRAINT PK_cam_programs_pew PRIMARY KEY CLUSTERED (id),
        CONSTRAINT FK_cam_programs_die FOREIGN KEY (die_id)
            REFERENCES engineering.dies(id),
        CONSTRAINT FK_cam_programs_component FOREIGN KEY (component_def_id)
            REFERENCES engineering.die_components(id),
        CONSTRAINT FK_cam_programs_created_by FOREIGN KEY (created_by)
            REFERENCES rrhh.staff(id),
        CONSTRAINT FK_cam_programs_validated_by FOREIGN KEY (validated_by)
            REFERENCES rrhh.staff(id),
        CONSTRAINT FK_cam_programs_released_by FOREIGN KEY (released_by)
            REFERENCES rrhh.staff(id),
        CONSTRAINT CK_cam_program_type CHECK (program_type IN (
            'roughing', 'finishing', 'drilling', 'edm_wire', 'edm_sinker',
            'grinding', 'turning', 'multi_axis'
        )),
        CONSTRAINT CK_cam_program_status CHECK (status IN (
            'draft', 'validated', 'released', 'obsolete'
        )),
        CONSTRAINT CK_cam_program_source CHECK (cam_source IN (
            'manual', 'pew', 'worknc', 'visi_cam', 'import'
        )),
        CONSTRAINT CK_cam_program_time CHECK (estimated_time_minutes IS NULL OR estimated_time_minutes >= 0)
    );

    -- Indices de rendimiento
    CREATE NONCLUSTERED INDEX IX_cam_programs_die
        ON engineering.cam_programs_pew(die_id) WHERE is_active = 1;
    CREATE NONCLUSTERED INDEX IX_cam_programs_status
        ON engineering.cam_programs_pew(status) WHERE is_active = 1;
    CREATE NONCLUSTERED INDEX IX_cam_programs_machine_cat
        ON engineering.cam_programs_pew(machine_category) WHERE is_active = 1;
    CREATE NONCLUSTERED INDEX IX_cam_programs_component
        ON engineering.cam_programs_pew(component_def_id) WHERE is_active = 1 AND component_def_id IS NOT NULL;

    PRINT 'Created engineering.cam_programs_pew';
END;
GO

-- ============================================================
-- 3. Vista resumen: engineering.v_cam_program_summary
-- ============================================================
IF EXISTS (SELECT 1 FROM sys.views v
    JOIN sys.schemas s ON v.schema_id = s.schema_id
    WHERE s.name = 'engineering' AND v.name = 'v_cam_program_summary')
    DROP VIEW engineering.v_cam_program_summary;
GO

CREATE VIEW engineering.v_cam_program_summary
AS
SELECT
    cp.id,
    cp.die_id,
    d.die_number,
    d.description AS die_description,
    cp.component_def_id,
    dc.position_code AS component_position,
    dc.component_category,
    cp.program_name,
    cp.program_type,
    cp.machine_category,
    cp.cam_source,
    cp.estimated_time_minutes,
    cp.worknc_project_id,
    cp.file_path,
    cp.status,
    cp.notes,
    cp.company_id,
    s_created.full_name AS created_by_name,
    cp.created_at,
    s_val.full_name AS validated_by_name,
    cp.validated_at,
    s_rel.full_name AS released_by_name,
    cp.released_at,
    -- Contar herramientas del JSON
    CASE
        WHEN cp.tool_list_json IS NOT NULL AND ISJSON(cp.tool_list_json) = 1
        THEN (SELECT COUNT(*) FROM OPENJSON(cp.tool_list_json))
        ELSE 0
    END AS tool_count
FROM engineering.cam_programs_pew cp
INNER JOIN engineering.dies d ON d.id = cp.die_id
LEFT JOIN engineering.die_components dc ON dc.id = cp.component_def_id
LEFT JOIN rrhh.staff s_created ON s_created.id = cp.created_by
LEFT JOIN rrhh.staff s_val ON s_val.id = cp.validated_by
LEFT JOIN rrhh.staff s_rel ON s_rel.id = cp.released_by
WHERE cp.is_active = 1;
GO

PRINT 'Created engineering.v_cam_program_summary';

COMMIT TRANSACTION;
PRINT '=== Migration 167 complete: CAM Programs PEW/WorkNC + Tool Libraries ===';
