-- =============================================================================
-- V411 — Crear engineering.visi_full_import_log
-- =============================================================================
-- Causa raíz:
--   El endpoint POST /api/v1/visi/full-import (visi_integration.py:2807)
--   inserta a engineering.visi_full_import_log al final del proceso para
--   auditar cada import agregado (1 fila por troquel+import, no por
--   componente como visi_sync_log).
--
--   La tabla NUNCA se creó vía migración. El endpoint lleva tiempo fallando
--   silenciosamente en producción cualquier vez que se invocó con datos
--   reales (cierto que pocos call paths llegaban aquí porque otros bugs
--   abortaban antes).
--
-- Schema (alineado con la query INSERT existente):
--   die_id, die_number, source_wkf_path,
--   components_detected, components_imported,
--   images_captured, perimeters_calculated,
--   import_method, duration_seconds, imported_by.
-- =============================================================================

GO

IF OBJECT_ID('engineering.visi_full_import_log', 'U') IS NULL
BEGIN
    CREATE TABLE engineering.visi_full_import_log (
        id                     UNIQUEIDENTIFIER  NOT NULL CONSTRAINT df_visi_full_import_log_id DEFAULT (NEWSEQUENTIALID()),
        die_id                 UNIQUEIDENTIFIER  NOT NULL,
        die_number             VARCHAR(50)       NOT NULL,
        source_wkf_path        NVARCHAR(500)     NULL,
        components_detected    INT               NOT NULL CONSTRAINT df_visi_full_components_detected DEFAULT (0),
        components_imported    INT               NOT NULL CONSTRAINT df_visi_full_components_imported DEFAULT (0),
        images_captured        INT               NOT NULL CONSTRAINT df_visi_full_images_captured DEFAULT (0),
        perimeters_calculated  INT               NOT NULL CONSTRAINT df_visi_full_perimeters_calc DEFAULT (0),
        import_method          VARCHAR(30)       NOT NULL,
        duration_seconds       DECIMAL(10, 2)    NULL,
        imported_by            UNIQUEIDENTIFIER  NULL,
        imported_at            DATETIME2         NOT NULL CONSTRAINT df_visi_full_imported_at DEFAULT SYSDATETIME(),
        company_id             UNIQUEIDENTIFIER  NULL,
        created_at             DATETIME2         NOT NULL CONSTRAINT df_visi_full_created_at DEFAULT SYSDATETIME(),
        CONSTRAINT pk_visi_full_import_log PRIMARY KEY CLUSTERED (id),
        CONSTRAINT fk_visi_full_import_log_die FOREIGN KEY (die_id) REFERENCES engineering.dies(id),
        CONSTRAINT ck_visi_full_import_method CHECK (import_method IN ('vba_com', 'python_com', 'rest_api', 'manual')),
        CONSTRAINT ck_visi_full_counts_nonneg CHECK (
            components_detected >= 0 AND components_imported >= 0
            AND images_captured >= 0 AND perimeters_calculated >= 0
        )
    );

    CREATE INDEX ix_visi_full_import_log_die ON engineering.visi_full_import_log(die_id, imported_at DESC);
    CREATE INDEX ix_visi_full_import_log_die_number ON engineering.visi_full_import_log(die_number);

    PRINT 'V411 OK: engineering.visi_full_import_log creada con FKs+indexes+checks.';
END
ELSE
    PRINT 'V411 SKIP: engineering.visi_full_import_log ya existe.';
GO

INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success)
VALUES (411, 'V411_create_visi_full_import_log.sql', 'sha256:pending', SYSTEM_USER, SYSDATETIME(), 1);
GO
