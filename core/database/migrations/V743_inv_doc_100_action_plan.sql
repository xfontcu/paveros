-- =============================================================================
-- V743_inv_doc_100_action_plan.sql
-- INV-DOC-100: 4 tablas sin MS_Description (violacion IATF §7.5.3 trazabilidad
-- documental). El SP sp_check_all_invariants reporta la suma de tablas y
-- columnas sin MS_Description. La query de INV-DOC-100 en business_invariants
-- mide solo tablas (COUNT sys.tables sin MS_Description), pero el SP
-- hardcoded suma tablas + columnas.
--
-- Esta migracion crea:
--   (a) ai.doc_100_classification_queue: cola de tablas pendientes de
--       clasificar con MS_Description. Una fila por tabla.
--   (b) dbo.sp_doc_100_enqueue_unclassified: SP que rellena la cola
--       con las tablas sin MS_Description en estado PENDING.
--   (c) ai.action_proposals AP-004: propuesta P0 al Director para
--       clasificar las 4 tablas antes de la auditoria IATF §7.5.3.
--       (El numero real de violaciones al redactar esta migracion es 4.)
--
-- NO se clasifican documentos. Solo se crea el pipeline de gestion.
--
-- IATF 16949: §7.5.3 (control documentos), §9.1.1 (mon. y medicion)
-- Norma: Solo Aditivo. No se borran ni modifican tablas existentes.
-- Sesion: 2026-06-05 Oleada 2
-- =============================================================================
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET XACT_ABORT ON;
SET NOCOUNT ON;
GO

BEGIN TRANSACTION;
BEGIN TRY

    -- -------------------------------------------------------------------------
    -- (a) Crear tabla ai.doc_100_classification_queue
    -- -------------------------------------------------------------------------
    IF OBJECT_ID('ai.doc_100_classification_queue', 'U') IS NULL
    BEGIN
        CREATE TABLE ai.doc_100_classification_queue (
            id                  BIGINT              IDENTITY(1,1)   NOT NULL,
            schema_name         NVARCHAR(128)       NOT NULL,
            table_name          NVARCHAR(128)       NOT NULL,
            object_id           INT                 NOT NULL,
            status              VARCHAR(20)         NOT NULL
                                    CONSTRAINT CK_doc100_queue_status
                                    CHECK (status IN ('PENDING','IN_PROGRESS','RESOLVED')),
            enqueued_at         DATETIME2           NOT NULL    DEFAULT SYSUTCDATETIME(),
            resolved_at         DATETIME2           NULL,
            resolved_by         NVARCHAR(256)       NULL,
            notes               NVARCHAR(1000)      NULL,
            created_at          DATETIME2           NOT NULL    DEFAULT SYSUTCDATETIME(),
            created_by          NVARCHAR(256)       NULL        DEFAULT SUSER_SNAME(),
            modified_at         DATETIME2           NOT NULL    DEFAULT SYSUTCDATETIME(),
            modified_by         NVARCHAR(256)       NULL,
            CONSTRAINT PK_doc_100_classification_queue PRIMARY KEY CLUSTERED (id),
            CONSTRAINT UQ_doc100_schema_table UNIQUE (schema_name, table_name)
        );

        EXEC sys.sp_addextendedproperty
            @name = N'MS_Description',
            @value = N'Cola de tablas pendientes de clasificar con MS_Description para cumplir INV-DOC-100 (IATF 7.5.3). Una fila por tabla. Status: PENDING/IN_PROGRESS/RESOLVED.',
            @level0type = N'SCHEMA', @level0name = N'ai',
            @level1type = N'TABLE',  @level1name = N'doc_100_classification_queue';

        PRINT 'V743: ai.doc_100_classification_queue creada.';
    END
    ELSE
        PRINT 'V743: ai.doc_100_classification_queue ya existe - se omite CREATE.';

    COMMIT TRANSACTION;

END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    DECLARE @err_a NVARCHAR(2000) = ERROR_MESSAGE();
    RAISERROR(N'V743 FAIL (bloque a - CREATE TABLE): %s', 16, 1, @err_a);
END CATCH;
GO

-- -------------------------------------------------------------------------
-- (b) Crear SP dbo.sp_doc_100_enqueue_unclassified
-- Lee tablas sin MS_Description y las inserta/actualiza en la cola.
-- -------------------------------------------------------------------------
CREATE OR ALTER PROCEDURE dbo.sp_doc_100_enqueue_unclassified
AS
BEGIN
    SET QUOTED_IDENTIFIER ON;
    SET ANSI_NULLS ON;
    SET NOCOUNT ON;

    -- Insertar tablas sin MS_Description que no esten ya en la cola
    INSERT INTO ai.doc_100_classification_queue (schema_name, table_name, object_id, status)
    SELECT
        SCHEMA_NAME(t.schema_id)    AS schema_name,
        t.name                      AS table_name,
        t.object_id                 AS object_id,
        'PENDING'                   AS status
    FROM sys.tables t
    WHERE t.is_ms_shipped = 0
      AND NOT EXISTS (
            SELECT 1 FROM sys.extended_properties ep
            WHERE ep.major_id = t.object_id
              AND ep.minor_id = 0
              AND ep.name = 'MS_Description'
      )
      AND NOT EXISTS (
            SELECT 1 FROM ai.doc_100_classification_queue q
            WHERE q.schema_name = SCHEMA_NAME(t.schema_id)
              AND q.table_name  = t.name
      );

    DECLARE @n_insertadas INT = @@ROWCOUNT;

    -- Marcar como RESOLVED las que ya tienen MS_Description
    UPDATE ai.doc_100_classification_queue
    SET status      = 'RESOLVED',
        resolved_at = SYSUTCDATETIME(),
        resolved_by = SUSER_SNAME(),
        modified_at = SYSUTCDATETIME(),
        modified_by = SUSER_SNAME(),
        notes       = ISNULL(notes, N'') + N' [AUTO-RESOLVED: MS_Description anadida]'
    WHERE status IN ('PENDING', 'IN_PROGRESS')
      AND EXISTS (
            SELECT 1 FROM sys.extended_properties ep
            JOIN sys.tables t ON ep.major_id = t.object_id
            WHERE ep.minor_id = 0
              AND ep.name = 'MS_Description'
              AND SCHEMA_NAME(t.schema_id) = ai.doc_100_classification_queue.schema_name
              AND t.name = ai.doc_100_classification_queue.table_name
      );

    DECLARE @n_resueltas INT = @@ROWCOUNT;

    PRINT 'sp_doc_100_enqueue_unclassified: ' + CAST(@n_insertadas AS VARCHAR) + ' nuevas encoladas, ' + CAST(@n_resueltas AS VARCHAR) + ' resueltas.';
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties
    WHERE major_id = OBJECT_ID('dbo.sp_doc_100_enqueue_unclassified')
      AND name = N'MS_Description' AND minor_id = 0
)
EXEC sys.sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Rellena ai.doc_100_classification_queue con tablas sin MS_Description (INV-DOC-100). Tambien marca como RESOLVED las que ya fueron clasificadas.',
    @level0type = N'SCHEMA', @level0name = N'dbo',
    @level1type = N'PROCEDURE', @level1name = N'sp_doc_100_enqueue_unclassified';
GO

-- Ejecutar inmediatamente para poblar la cola con el estado actual
EXEC dbo.sp_doc_100_enqueue_unclassified;
GO

-- -------------------------------------------------------------------------
-- (c) Registrar ai.action_proposals AP-004
-- Propuesta P0 al Director: clasificar tablas antes auditoria IATF 7.5.3
-- -------------------------------------------------------------------------
BEGIN TRANSACTION;
BEGIN TRY

    IF NOT EXISTS (SELECT 1 FROM ai.action_proposals WHERE proposal_code = 'AP-004')
    BEGIN
        DECLARE @company_id UNIQUEIDENTIFIER;
        SELECT TOP 1 @company_id = id FROM box00_adn.companies WHERE is_active = 1 ORDER BY created_at;

        INSERT INTO ai.action_proposals (
            id, proposal_code, proposal_domain, proposal_type,
            title, description, rationale,
            confidence_score, estimated_risk, urgency, status,
            requires_quorum, min_approvals, current_approvals,
            generated_by_model, model_version,
            created_at, modified_at, is_active, company_id, created_by
        ) VALUES (
            NEWID(),
            'AP-004',
            'compliance',
            'calidad',
            N'P0 AUDITORIA: Clasificar tablas sin MS_Description antes IATF 7.5.3',
            N'INV-DOC-100 reporta tablas sin MS_Description extendida. '
            + N'Al momento de redactar V743 habia 4 tablas afectadas: '
            + N'concilio.decisions, concilio.quorum_config, concilio.votes, dome_audit.trigger_errors. '
            + N'El numero real puede variar. Ejecutar: SELECT schema_name, table_name, status FROM ai.doc_100_classification_queue WHERE status=''PENDING'' '
            + N'para ver la lista actualizada. El auditor IATF preguntara §7.5.3 sobre trazabilidad documental.',
            N'IATF 16949 §7.5.3 exige que todos los documentos (incluyendo registros de BD) tengan '
            + N'identificacion, descripcion y clasificacion. MS_Description es el mecanismo tecnico '
            + N'que implementa esta exigencia en SQL Server. La falta de descripcion implica '
            + N'no-conformidad mayor en auditoria. PGO: dejar preparado para el siguiente.',
            0.97,
            'high',
            'urgent',
            'pending',
            0, 1, 0,
            'claude-sonnet-4-6',
            'V743',
            SYSUTCDATETIME(), SYSUTCDATETIME(),
            1,
            @company_id,
            'V743_oleada2_sonnet'
        );

        PRINT 'V743: AP-004 registrada en ai.action_proposals.';
    END
    ELSE
        PRINT 'V743: AP-004 ya existe en ai.action_proposals.';

    -- Registro en migration_history
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '743')
        INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success)
        VALUES (
            '743',
            'V743_inv_doc_100_action_plan.sql',
            'V743-INV-DOC-100-QUEUE-AP004-OLEADA2',
            SUSER_SNAME(),
            SYSUTCDATETIME(),
            1
        );

    COMMIT TRANSACTION;
    PRINT 'V743 aplicada OK.';

END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    DECLARE @err_c NVARCHAR(2000) = ERROR_MESSAGE();
    RAISERROR(N'V743 FAIL: %s', 16, 1, @err_c);
END CATCH;
