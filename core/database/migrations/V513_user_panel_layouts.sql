-- =============================================================================
-- V513 — Panels redimensionables persistentes por usuario
-- =============================================================================
-- Director 2026-05-27: "desbloqueamos el tamaño de las diferentes ventanas
-- que aparecen en la pantalla, para que el usuario puede ajustarlo a su gusto,
-- y que esa configuración queda guardada para futuras sesiones".
--
-- Schema:
--   ui.user_panel_layouts (staff_id × company_id) UNIQUE
--     - layout_json: tamaños JSON (sidebar_width, ai_panel_width, etc.)
--     - updated_at + concurrency_token (ROWVERSION)
--
-- Endpoint REST (V513 backend): GET/PUT /api/v1/ui/layouts
-- Hook React (V513 frontend): usePanelLayout (localStorage caché + BD sync debounce)

USE PaverBD;
GO

SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '════ V513 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

IF OBJECT_ID('ui.user_panel_layouts') IS NULL
BEGIN
    CREATE TABLE ui.user_panel_layouts (
        id UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID() PRIMARY KEY,
        staff_id UNIQUEIDENTIFIER NOT NULL,
        company_id UNIQUEIDENTIFIER NOT NULL,
        layout_json NVARCHAR(MAX) NOT NULL DEFAULT N'{}',
        is_active BIT NOT NULL DEFAULT 1,
        created_at DATETIME2(7) NOT NULL DEFAULT SYSUTCDATETIME(),
        created_by UNIQUEIDENTIFIER NULL,
        modified_at DATETIME2(7) NOT NULL DEFAULT SYSUTCDATETIME(),
        modified_by UNIQUEIDENTIFIER NULL,
        concurrency_token ROWVERSION NOT NULL,
        CONSTRAINT UQ_user_panel_layouts_staff_company UNIQUE (staff_id, company_id),
        CONSTRAINT FK_user_panel_layouts_staff FOREIGN KEY (staff_id) REFERENCES box00_adn.staff(id),
        CONSTRAINT FK_user_panel_layouts_company FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id),
        CONSTRAINT CK_user_panel_layouts_json_valid CHECK (ISJSON(layout_json) = 1)
    );
    PRINT '  [V513 F1] ui.user_panel_layouts creada';
END
ELSE PRINT '  [V513 F1] ui.user_panel_layouts ya existe';
GO

-- Documentación
EXEC sys.sp_addextendedproperty @name=N'MS_Description',
    @value=N'Layout JSON por usuario × empresa para panels redimensionables (sidebar_width, ai_panel_width, etc.). V513 2026-05-27.',
    @level0type=N'SCHEMA', @level0name=N'ui',
    @level1type=N'TABLE',  @level1name=N'user_panel_layouts';
GO

INSERT INTO dbo.migration_history (version, script_name, checksum, applied_at, applied_by, success)
VALUES ('513', 'V513_user_panel_layouts.sql', '__PLACEHOLDER__', SYSUTCDATETIME(), SUSER_SNAME(), 1);

PRINT '════ V513 COMMIT ════';
GO
