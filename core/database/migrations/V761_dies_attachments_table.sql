/*
  ============================================================================
  Migración: V761 – Create engineering.dies_attachments table
  Propósito: Agregar tabla para almacenar referencias a archivos adjuntos en troqueles
  Archivos se guardan en disco; BD solo almacena ruta

  Tabla:
    - engineering.dies_attachments (id, die_id, file_path, file_type, original_filename, uploaded_by, uploaded_at, company_id)

  RLS: company_id filter
  Auditoría: trigger a dome_audit.audit_log
  Índices: (die_id, company_id), (company_id)

  Aplica: sqlcmd -S localhost -E -d PaverBD -i V761_dies_attachments_table.sql
  ============================================================================
*/
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

-- ##### TABLE: engineering.dies_attachments #####
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO

IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[engineering].[dies_attachments]') AND type in (N'U'))
BEGIN
CREATE TABLE [engineering].[dies_attachments](
	[id] [uniqueidentifier] NOT NULL,
	[die_id] [uniqueidentifier] NOT NULL,
	[file_path] [varchar](500) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[file_type] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[original_filename] [varchar](255) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[uploaded_by] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[uploaded_at] [datetime2](7) NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[is_active] [bit] NOT NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [PK_dies_attachments] PRIMARY KEY CLUSTERED
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO

SET ANSI_PADDING OFF
GO

-- ##### INDEXES #####
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[engineering].[dies_attachments]') AND name = N'IX_dies_attachments_die_id_company_id')
CREATE NONCLUSTERED INDEX [IX_dies_attachments_die_id_company_id] ON [engineering].[dies_attachments]
(
	[die_id] ASC,
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO

IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[engineering].[dies_attachments]') AND name = N'IX_dies_attachments_company_id')
CREATE NONCLUSTERED INDEX [IX_dies_attachments_company_id] ON [engineering].[dies_attachments]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO

-- ##### DEFAULTS #####
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[engineering].[DF_dies_attachments_id]') AND type = 'D')
BEGIN
ALTER TABLE [engineering].[dies_attachments] ADD  DEFAULT (newsequentialid()) FOR [id]
END
GO

IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[engineering].[DF_dies_attachments_uploaded_at]') AND type = 'D')
BEGIN
ALTER TABLE [engineering].[dies_attachments] ADD  DEFAULT (sysutcdatetime()) FOR [uploaded_at]
END
GO

IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[engineering].[DF_dies_attachments_is_active]') AND type = 'D')
BEGIN
ALTER TABLE [engineering].[dies_attachments] ADD  DEFAULT ((1)) FOR [is_active]
END
GO

IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[engineering].[DF_dies_attachments_is_demo_data]') AND type = 'D')
BEGIN
ALTER TABLE [engineering].[dies_attachments] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END
GO

-- ##### FOREIGN KEYS #####
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[engineering].[FK_dies_attachments_die_id]') AND parent_object_id = OBJECT_ID(N'[engineering].[dies_attachments]'))
ALTER TABLE [engineering].[dies_attachments]  WITH CHECK ADD  CONSTRAINT [FK_dies_attachments_die_id] FOREIGN KEY([die_id])
REFERENCES [engineering].[dies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[engineering].[FK_dies_attachments_die_id]') AND parent_object_id = OBJECT_ID(N'[engineering].[dies_attachments]'))
ALTER TABLE [engineering].[dies_attachments] CHECK CONSTRAINT [FK_dies_attachments_die_id]
GO

IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[engineering].[FK_dies_attachments_company_id]') AND parent_object_id = OBJECT_ID(N'[engineering].[dies_attachments]'))
ALTER TABLE [engineering].[dies_attachments]  WITH CHECK ADD  CONSTRAINT [FK_dies_attachments_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[engineering].[FK_dies_attachments_company_id]') AND parent_object_id = OBJECT_ID(N'[engineering].[dies_attachments]'))
ALTER TABLE [engineering].[dies_attachments] CHECK CONSTRAINT [FK_dies_attachments_company_id]
GO

-- ##### CHECK CONSTRAINTS #####
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[engineering].[CK_dies_attachments_file_type]') AND parent_object_id = OBJECT_ID(N'[engineering].[dies_attachments]'))
ALTER TABLE [engineering].[dies_attachments]  WITH CHECK ADD  CHECK  (([file_type] IN ('pdf','dwg','dxf','jpg','jpeg','png','step','stp')))
GO

-- ##### AUDIT TRIGGER #####
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[engineering].[trg_audit_dies_attachments]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [engineering].[trg_audit_dies_attachments] ON [engineering].[dies_attachments]
            AFTER INSERT, UPDATE, DELETE
            AS
            BEGIN
                IF @@ROWCOUNT = 0 RETURN;
                SET NOCOUNT ON;

                DECLARE @Operation NVARCHAR(10);

                IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
                    SET @Operation = ''UPDATE'';
                ELSE IF EXISTS(SELECT 1 FROM inserted)
                    SET @Operation = ''INSERT'';
                ELSE
                    SET @Operation = ''DELETE'';

                INSERT INTO dome_audit.audit_log
                    (table_name, operation, operation_timestamp, affected_row_count, audit_user)
                SELECT
                    ''engineering.dies_attachments'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            '
GO
ALTER TABLE [engineering].[dies_attachments] ENABLE TRIGGER [trg_audit_dies_attachments]
GO

-- ##### RLS POLICY #####
IF NOT EXISTS (
    SELECT 1 FROM sys.security_policies
    WHERE name = N'rls_dies_attachments_company'
)
BEGIN
    CREATE SECURITY POLICY rls_dies_attachments_company
        ADD FILTER PREDICATE dbo.fn_rls_filter_by_company_guid([company_id]) ON [engineering].[dies_attachments],
        ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid([company_id]) ON [engineering].[dies_attachments] AFTER INSERT,
        ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid([company_id]) ON [engineering].[dies_attachments] AFTER UPDATE,
        ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid([company_id]) ON [engineering].[dies_attachments] AFTER DELETE
    WITH (STATE = ON)
END
GO

-- ##### MIGRATION RECORD #####
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE migration_number = 761)
BEGIN
    INSERT INTO dbo.migration_history (migration_number, migration_name, applied_at)
    VALUES (761, 'V761_dies_attachments_table', GETUTCDATE())
END
GO

PRINT 'V761: engineering.dies_attachments table created successfully'
GO
