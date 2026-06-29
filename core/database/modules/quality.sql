/* ============================================================================
   MODULO: quality  —  archivo canonico (enjambre mitocondrial: 1 .sql por modulo)
   Generado FIELMENTE desde [PaverBD_STAGING] (la BD es la fuente de verdad) via SMO + RLS.
   Idempotente: tablas/vistas/funcs/triggers IF NOT EXISTS; procs CREATE OR ALTER;
   RLS IF NOT EXISTS + EXEC. APLICAR: sqlcmd -S localhost -E -d [PaverBD_STAGING] -I -f 65001 -b -i <archivo>
   Tras re-aplicar: re-baselinear dome_sentry de los procs cambiados.
   Inventario: 74 tablas, 33 vistas, 0 funcs, 12 procs, 51 RLS.
   Dependencias cruzadas (otros modulos) NO se crean aqui. Histórico = migration_history.
   ============================================================================ */
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO
-- ##### TABLAS (74) — IF NOT EXISTS + DRI/indices/triggers #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[amfe_documents]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[amfe_documents](
	[id] [uniqueidentifier] NOT NULL,
	[amfe_code] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[amfe_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[title] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[revision] [int] NOT NULL,
	[die_id] [uniqueidentifier] NULL,
	[product_id] [uniqueidentifier] NULL,
	[process_type_id] [uniqueidentifier] NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[responsible_id] [uniqueidentifier] NOT NULL,
	[team_members_json] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[approved_by] [uniqueidentifier] NULL,
	[approved_at] [datetime2](3) NULL,
	[start_date] [date] NULL,
	[target_completion_date] [date] NULL,
	[last_review_date] [date] NULL,
	[notes] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [uniqueidentifier] NOT NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[modified_by] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [pk_amfe_docs] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_amfe_code_rev] UNIQUE NONCLUSTERED 
(
	[amfe_code] ASC,
	[revision] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[amfe_documents]') AND name = N'ix_amfe_die')
CREATE NONCLUSTERED INDEX [ix_amfe_die] ON [quality].[amfe_documents]
(
	[die_id] ASC
)
WHERE ([die_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[amfe_documents]') AND name = N'IX_amfe_documents_approved_by')
CREATE NONCLUSTERED INDEX [IX_amfe_documents_approved_by] ON [quality].[amfe_documents]
(
	[approved_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[amfe_documents]') AND name = N'IX_amfe_documents_company_id')
CREATE NONCLUSTERED INDEX [IX_amfe_documents_company_id] ON [quality].[amfe_documents]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[amfe_documents]') AND name = N'IX_amfe_documents_created_by')
CREATE NONCLUSTERED INDEX [IX_amfe_documents_created_by] ON [quality].[amfe_documents]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[amfe_documents]') AND name = N'IX_amfe_documents_process_type_id_fk')
CREATE NONCLUSTERED INDEX [IX_amfe_documents_process_type_id_fk] ON [quality].[amfe_documents]
(
	[process_type_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[amfe_documents]') AND name = N'IX_amfe_documents_responsible_id')
CREATE NONCLUSTERED INDEX [IX_amfe_documents_responsible_id] ON [quality].[amfe_documents]
(
	[responsible_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[amfe_documents]') AND name = N'ix_amfe_product')
CREATE NONCLUSTERED INDEX [ix_amfe_product] ON [quality].[amfe_documents]
(
	[product_id] ASC
)
WHERE ([product_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[amfe_documents]') AND name = N'ix_amfe_status')
CREATE NONCLUSTERED INDEX [ix_amfe_status] ON [quality].[amfe_documents]
(
	[status] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__amfe_documen__id__2A962F78]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[amfe_documents] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__amfe_docu__revis__2B8A53B1]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[amfe_documents] ADD  DEFAULT ((1)) FOR [revision]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__amfe_docu__statu__2C7E77EA]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[amfe_documents] ADD  DEFAULT ('borrador') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__amfe_docu__creat__2D729C23]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[amfe_documents] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__amfe_docu__modif__2E66C05C]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[amfe_documents] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__amfe_docu__is_ac__2F5AE495]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[amfe_documents] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__amfe_docu__is_de__5CC6809C]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[amfe_documents] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_amfe_approved]') AND parent_object_id = OBJECT_ID(N'[quality].[amfe_documents]'))
ALTER TABLE [quality].[amfe_documents]  WITH CHECK ADD  CONSTRAINT [fk_amfe_approved] FOREIGN KEY([approved_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_amfe_approved]') AND parent_object_id = OBJECT_ID(N'[quality].[amfe_documents]'))
ALTER TABLE [quality].[amfe_documents] CHECK CONSTRAINT [fk_amfe_approved]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_amfe_created]') AND parent_object_id = OBJECT_ID(N'[quality].[amfe_documents]'))
ALTER TABLE [quality].[amfe_documents]  WITH CHECK ADD  CONSTRAINT [fk_amfe_created] FOREIGN KEY([created_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_amfe_created]') AND parent_object_id = OBJECT_ID(N'[quality].[amfe_documents]'))
ALTER TABLE [quality].[amfe_documents] CHECK CONSTRAINT [fk_amfe_created]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_amfe_die]') AND parent_object_id = OBJECT_ID(N'[quality].[amfe_documents]'))
ALTER TABLE [quality].[amfe_documents]  WITH CHECK ADD  CONSTRAINT [fk_amfe_die] FOREIGN KEY([die_id])
REFERENCES [engineering].[dies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_amfe_die]') AND parent_object_id = OBJECT_ID(N'[quality].[amfe_documents]'))
ALTER TABLE [quality].[amfe_documents] CHECK CONSTRAINT [fk_amfe_die]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_amfe_documents_process_type_id]') AND parent_object_id = OBJECT_ID(N'[quality].[amfe_documents]'))
ALTER TABLE [quality].[amfe_documents]  WITH CHECK ADD  CONSTRAINT [FK_amfe_documents_process_type_id] FOREIGN KEY([process_type_id])
REFERENCES [engineering].[process_types] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_amfe_documents_process_type_id]') AND parent_object_id = OBJECT_ID(N'[quality].[amfe_documents]'))
ALTER TABLE [quality].[amfe_documents] CHECK CONSTRAINT [FK_amfe_documents_process_type_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_amfe_product]') AND parent_object_id = OBJECT_ID(N'[quality].[amfe_documents]'))
ALTER TABLE [quality].[amfe_documents]  WITH CHECK ADD  CONSTRAINT [fk_amfe_product] FOREIGN KEY([product_id])
REFERENCES [engineering].[products] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_amfe_product]') AND parent_object_id = OBJECT_ID(N'[quality].[amfe_documents]'))
ALTER TABLE [quality].[amfe_documents] CHECK CONSTRAINT [fk_amfe_product]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_amfe_responsible]') AND parent_object_id = OBJECT_ID(N'[quality].[amfe_documents]'))
ALTER TABLE [quality].[amfe_documents]  WITH CHECK ADD  CONSTRAINT [fk_amfe_responsible] FOREIGN KEY([responsible_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_amfe_responsible]') AND parent_object_id = OBJECT_ID(N'[quality].[amfe_documents]'))
ALTER TABLE [quality].[amfe_documents] CHECK CONSTRAINT [fk_amfe_responsible]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_amfe_documents_company]') AND parent_object_id = OBJECT_ID(N'[quality].[amfe_documents]'))
ALTER TABLE [quality].[amfe_documents]  WITH CHECK ADD  CONSTRAINT [FK_quality_amfe_documents_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_amfe_documents_company]') AND parent_object_id = OBJECT_ID(N'[quality].[amfe_documents]'))
ALTER TABLE [quality].[amfe_documents] CHECK CONSTRAINT [FK_quality_amfe_documents_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_amfe_status]') AND parent_object_id = OBJECT_ID(N'[quality].[amfe_documents]'))
ALTER TABLE [quality].[amfe_documents]  WITH CHECK ADD  CONSTRAINT [ck_amfe_status] CHECK  (([status]='obsoleto' OR [status]='aprobado' OR [status]='en_revision' OR [status]='borrador'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_amfe_status]') AND parent_object_id = OBJECT_ID(N'[quality].[amfe_documents]'))
ALTER TABLE [quality].[amfe_documents] CHECK CONSTRAINT [ck_amfe_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_amfe_team]') AND parent_object_id = OBJECT_ID(N'[quality].[amfe_documents]'))
ALTER TABLE [quality].[amfe_documents]  WITH CHECK ADD  CONSTRAINT [ck_amfe_team] CHECK  (([team_members_json] IS NULL OR isjson([team_members_json])=(1)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_amfe_team]') AND parent_object_id = OBJECT_ID(N'[quality].[amfe_documents]'))
ALTER TABLE [quality].[amfe_documents] CHECK CONSTRAINT [ck_amfe_team]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_amfe_type]') AND parent_object_id = OBJECT_ID(N'[quality].[amfe_documents]'))
ALTER TABLE [quality].[amfe_documents]  WITH CHECK ADD  CONSTRAINT [ck_amfe_type] CHECK  (([amfe_type]='sistema' OR [amfe_type]='proceso' OR [amfe_type]='diseno'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_amfe_type]') AND parent_object_id = OBJECT_ID(N'[quality].[amfe_documents]'))
ALTER TABLE [quality].[amfe_documents] CHECK CONSTRAINT [ck_amfe_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_amfe_documents_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_amfe_documents_audit] ON [quality].[amfe_documents]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''amfe_documents'', @id, @op, SYSTEM_USER, N''quality'')
        END' 
GO
ALTER TABLE [quality].[amfe_documents] ENABLE TRIGGER [tr_amfe_documents_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_amfe_documents_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_amfe_documents_modified_at] ON [quality].[amfe_documents] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[amfe_documents] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [quality].[amfe_documents] ENABLE TRIGGER [TR_amfe_documents_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_amfe_documents]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_amfe_documents] ON [quality].[amfe_documents]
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
                    ''quality.amfe_documents'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[amfe_documents] ENABLE TRIGGER [trg_audit_quality_amfe_documents]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[amfe_lines]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[amfe_lines](
	[id] [uniqueidentifier] NOT NULL,
	[amfe_id] [uniqueidentifier] NOT NULL,
	[line_number] [int] NOT NULL,
	[process_step] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[potential_failure_mode] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[potential_effect] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[potential_cause] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[severity] [int] NOT NULL,
	[occurrence] [int] NOT NULL,
	[detection] [int] NOT NULL,
	[rpn]  AS (([severity]*[occurrence])*[detection]) PERSISTED,
	[current_prevention] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NULL,
	[current_detection] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NULL,
	[recommended_action] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[action_responsible_id] [uniqueidentifier] NULL,
	[action_deadline] [date] NULL,
	[action_status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[new_severity] [int] NULL,
	[new_occurrence] [int] NULL,
	[new_detection] [int] NULL,
	[new_rpn]  AS ((isnull([new_severity],[severity])*isnull([new_occurrence],[occurrence]))*isnull([new_detection],[detection])) PERSISTED,
	[created_at] [datetime2](3) NOT NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
	[potential_failure_mode_id] [uniqueidentifier] NULL,
 CONSTRAINT [pk_amfe_lines] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_al_line] UNIQUE NONCLUSTERED 
(
	[amfe_id] ASC,
	[line_number] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[amfe_lines]') AND name = N'ix_al_amfe')
CREATE NONCLUSTERED INDEX [ix_al_amfe] ON [quality].[amfe_lines]
(
	[amfe_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ARITHABORT ON
SET CONCAT_NULL_YIELDS_NULL ON
SET QUOTED_IDENTIFIER ON
SET ANSI_NULLS ON
SET ANSI_PADDING ON
SET ANSI_WARNINGS ON
SET NUMERIC_ROUNDABORT OFF

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[amfe_lines]') AND name = N'ix_al_rpn')
CREATE NONCLUSTERED INDEX [ix_al_rpn] ON [quality].[amfe_lines]
(
	[rpn] DESC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[amfe_lines]') AND name = N'IX_amfe_lines_action_responsible_id')
CREATE NONCLUSTERED INDEX [IX_amfe_lines_action_responsible_id] ON [quality].[amfe_lines]
(
	[action_responsible_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__amfe_lines__id__3BC0BB7A]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[amfe_lines] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__amfe_line__actio__3CB4DFB3]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[amfe_lines] ADD  DEFAULT ('pendiente') FOR [action_status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__amfe_line__creat__3DA903EC]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[amfe_lines] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__amfe_line__modif__3E9D2825]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[amfe_lines] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__amfe_line__is_ac__3F914C5E]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[amfe_lines] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__amfe_line__is_de__5DBAA4D5]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[amfe_lines] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_al_amfe]') AND parent_object_id = OBJECT_ID(N'[quality].[amfe_lines]'))
ALTER TABLE [quality].[amfe_lines]  WITH CHECK ADD  CONSTRAINT [fk_al_amfe] FOREIGN KEY([amfe_id])
REFERENCES [quality].[amfe_documents] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_al_amfe]') AND parent_object_id = OBJECT_ID(N'[quality].[amfe_lines]'))
ALTER TABLE [quality].[amfe_lines] CHECK CONSTRAINT [fk_al_amfe]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_al_responsible]') AND parent_object_id = OBJECT_ID(N'[quality].[amfe_lines]'))
ALTER TABLE [quality].[amfe_lines]  WITH CHECK ADD  CONSTRAINT [fk_al_responsible] FOREIGN KEY([action_responsible_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_al_responsible]') AND parent_object_id = OBJECT_ID(N'[quality].[amfe_lines]'))
ALTER TABLE [quality].[amfe_lines] CHECK CONSTRAINT [fk_al_responsible]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_al_action_status]') AND parent_object_id = OBJECT_ID(N'[quality].[amfe_lines]'))
ALTER TABLE [quality].[amfe_lines]  WITH CHECK ADD  CONSTRAINT [ck_al_action_status] CHECK  (([action_status]='cancelada' OR [action_status]='completada' OR [action_status]='en_curso' OR [action_status]='pendiente'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_al_action_status]') AND parent_object_id = OBJECT_ID(N'[quality].[amfe_lines]'))
ALTER TABLE [quality].[amfe_lines] CHECK CONSTRAINT [ck_al_action_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_al_detection]') AND parent_object_id = OBJECT_ID(N'[quality].[amfe_lines]'))
ALTER TABLE [quality].[amfe_lines]  WITH CHECK ADD  CONSTRAINT [ck_al_detection] CHECK  (([detection]>=(1) AND [detection]<=(10)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_al_detection]') AND parent_object_id = OBJECT_ID(N'[quality].[amfe_lines]'))
ALTER TABLE [quality].[amfe_lines] CHECK CONSTRAINT [ck_al_detection]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_al_new_det]') AND parent_object_id = OBJECT_ID(N'[quality].[amfe_lines]'))
ALTER TABLE [quality].[amfe_lines]  WITH CHECK ADD  CONSTRAINT [ck_al_new_det] CHECK  (([new_detection] IS NULL OR [new_detection]>=(1) AND [new_detection]<=(10)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_al_new_det]') AND parent_object_id = OBJECT_ID(N'[quality].[amfe_lines]'))
ALTER TABLE [quality].[amfe_lines] CHECK CONSTRAINT [ck_al_new_det]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_al_new_occ]') AND parent_object_id = OBJECT_ID(N'[quality].[amfe_lines]'))
ALTER TABLE [quality].[amfe_lines]  WITH CHECK ADD  CONSTRAINT [ck_al_new_occ] CHECK  (([new_occurrence] IS NULL OR [new_occurrence]>=(1) AND [new_occurrence]<=(10)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_al_new_occ]') AND parent_object_id = OBJECT_ID(N'[quality].[amfe_lines]'))
ALTER TABLE [quality].[amfe_lines] CHECK CONSTRAINT [ck_al_new_occ]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_al_new_sev]') AND parent_object_id = OBJECT_ID(N'[quality].[amfe_lines]'))
ALTER TABLE [quality].[amfe_lines]  WITH CHECK ADD  CONSTRAINT [ck_al_new_sev] CHECK  (([new_severity] IS NULL OR [new_severity]>=(1) AND [new_severity]<=(10)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_al_new_sev]') AND parent_object_id = OBJECT_ID(N'[quality].[amfe_lines]'))
ALTER TABLE [quality].[amfe_lines] CHECK CONSTRAINT [ck_al_new_sev]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_al_occurrence]') AND parent_object_id = OBJECT_ID(N'[quality].[amfe_lines]'))
ALTER TABLE [quality].[amfe_lines]  WITH CHECK ADD  CONSTRAINT [ck_al_occurrence] CHECK  (([occurrence]>=(1) AND [occurrence]<=(10)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_al_occurrence]') AND parent_object_id = OBJECT_ID(N'[quality].[amfe_lines]'))
ALTER TABLE [quality].[amfe_lines] CHECK CONSTRAINT [ck_al_occurrence]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_al_severity]') AND parent_object_id = OBJECT_ID(N'[quality].[amfe_lines]'))
ALTER TABLE [quality].[amfe_lines]  WITH CHECK ADD  CONSTRAINT [ck_al_severity] CHECK  (([severity]>=(1) AND [severity]<=(10)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_al_severity]') AND parent_object_id = OBJECT_ID(N'[quality].[amfe_lines]'))
ALTER TABLE [quality].[amfe_lines] CHECK CONSTRAINT [ck_al_severity]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_amfe_lines_line_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[quality].[amfe_lines]'))
ALTER TABLE [quality].[amfe_lines]  WITH CHECK ADD  CONSTRAINT [CK_amfe_lines_line_number_nonneg] CHECK  (([line_number] IS NULL OR [line_number]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_amfe_lines_line_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[quality].[amfe_lines]'))
ALTER TABLE [quality].[amfe_lines] CHECK CONSTRAINT [CK_amfe_lines_line_number_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_amfe_lines_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_amfe_lines_audit] ON [quality].[amfe_lines]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''amfe_lines'', @id, @op, SYSTEM_USER, N''quality'')
        END' 
GO
ALTER TABLE [quality].[amfe_lines] ENABLE TRIGGER [tr_amfe_lines_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_amfe_lines_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_amfe_lines_modified_at] ON [quality].[amfe_lines] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[amfe_lines] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [quality].[amfe_lines] ENABLE TRIGGER [TR_amfe_lines_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_amfe_lines]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_amfe_lines] ON [quality].[amfe_lines]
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
                    ''quality.amfe_lines'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[amfe_lines] ENABLE TRIGGER [trg_audit_quality_amfe_lines]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[aql_inspections]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[aql_inspections](
	[id] [uniqueidentifier] NOT NULL,
	[inspection_code] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[of_id] [uniqueidentifier] NOT NULL,
	[lot_size] [int] NOT NULL,
	[inspection_level] [varchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[aql_value] [decimal](4, 2) NOT NULL,
	[sample_size] [int] NOT NULL,
	[accept_number] [int] NOT NULL,
	[reject_number] [int] NOT NULL,
	[defects_found] [int] NOT NULL,
	[result] [varchar](15) COLLATE Modern_Spanish_CI_AS NULL,
	[inspection_data] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[inspected_by] [uniqueidentifier] NULL,
	[inspected_at] [datetime2](7) NULL,
	[approved_by] [uniqueidentifier] NULL,
	[approved_at] [datetime2](7) NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[is_active] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_aql_inspections_code] UNIQUE NONCLUSTERED 
(
	[inspection_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[aql_inspections]') AND name = N'idx_FK_aql_inspections_approved_by')
CREATE NONCLUSTERED INDEX [idx_FK_aql_inspections_approved_by] ON [quality].[aql_inspections]
(
	[approved_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[aql_inspections]') AND name = N'idx_FK_quality_aql_inspections_company')
CREATE NONCLUSTERED INDEX [idx_FK_quality_aql_inspections_company] ON [quality].[aql_inspections]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[aql_inspections]') AND name = N'IX_aql_inspections_of')
CREATE NONCLUSTERED INDEX [IX_aql_inspections_of] ON [quality].[aql_inspections]
(
	[of_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[aql_inspections]') AND name = N'IX_aql_inspections_status')
CREATE NONCLUSTERED INDEX [IX_aql_inspections_status] ON [quality].[aql_inspections]
(
	[status] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__aql_inspecti__id__60DDFCE7]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[aql_inspections] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__aql_inspe__inspe__62C64559]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[aql_inspections] ADD  DEFAULT ('II') FOR [inspection_level]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__aql_inspe__aql_v__63BA6992]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[aql_inspections] ADD  DEFAULT ((1.00)) FOR [aql_value]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__aql_inspe__defec__64AE8DCB]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[aql_inspections] ADD  DEFAULT ((0)) FOR [defects_found]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__aql_inspe__statu__65A2B204]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[aql_inspections] ADD  DEFAULT ('pendiente') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__aql_inspe__creat__6696D63D]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[aql_inspections] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__aql_inspe__is_ac__678AFA76]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[aql_inspections] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__aql_inspe__modif__16A772C0]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[aql_inspections] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__aql_inspe__is_de__5EAEC90E]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[aql_inspections] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_aql_inspections_approved_by]') AND parent_object_id = OBJECT_ID(N'[quality].[aql_inspections]'))
ALTER TABLE [quality].[aql_inspections]  WITH CHECK ADD  CONSTRAINT [FK_aql_inspections_approved_by] FOREIGN KEY([approved_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_aql_inspections_approved_by]') AND parent_object_id = OBJECT_ID(N'[quality].[aql_inspections]'))
ALTER TABLE [quality].[aql_inspections] CHECK CONSTRAINT [FK_aql_inspections_approved_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_aql_inspections_of_id_to_manufacturing_orders]') AND parent_object_id = OBJECT_ID(N'[quality].[aql_inspections]'))
ALTER TABLE [quality].[aql_inspections]  WITH CHECK ADD  CONSTRAINT [FK_aql_inspections_of_id_to_manufacturing_orders] FOREIGN KEY([of_id])
REFERENCES [maintenance].[manufacturing_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_aql_inspections_of_id_to_manufacturing_orders]') AND parent_object_id = OBJECT_ID(N'[quality].[aql_inspections]'))
ALTER TABLE [quality].[aql_inspections] CHECK CONSTRAINT [FK_aql_inspections_of_id_to_manufacturing_orders]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_aql_inspections_company]') AND parent_object_id = OBJECT_ID(N'[quality].[aql_inspections]'))
ALTER TABLE [quality].[aql_inspections]  WITH CHECK ADD  CONSTRAINT [FK_quality_aql_inspections_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_aql_inspections_company]') AND parent_object_id = OBJECT_ID(N'[quality].[aql_inspections]'))
ALTER TABLE [quality].[aql_inspections] CHECK CONSTRAINT [FK_quality_aql_inspections_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_aql_acceptance_logic]') AND parent_object_id = OBJECT_ID(N'[quality].[aql_inspections]'))
ALTER TABLE [quality].[aql_inspections]  WITH CHECK ADD  CONSTRAINT [CK_aql_acceptance_logic] CHECK  (([result] IS NULL OR [result]<>'aceptado' OR [defects_found]<=[accept_number]))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_aql_acceptance_logic]') AND parent_object_id = OBJECT_ID(N'[quality].[aql_inspections]'))
ALTER TABLE [quality].[aql_inspections] CHECK CONSTRAINT [CK_aql_acceptance_logic]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_aql_defects_found]') AND parent_object_id = OBJECT_ID(N'[quality].[aql_inspections]'))
ALTER TABLE [quality].[aql_inspections]  WITH CHECK ADD  CONSTRAINT [CK_aql_defects_found] CHECK  (([defects_found]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_aql_defects_found]') AND parent_object_id = OBJECT_ID(N'[quality].[aql_inspections]'))
ALTER TABLE [quality].[aql_inspections] CHECK CONSTRAINT [CK_aql_defects_found]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_aql_inspections_accept_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[quality].[aql_inspections]'))
ALTER TABLE [quality].[aql_inspections]  WITH CHECK ADD  CONSTRAINT [CK_aql_inspections_accept_number_nonneg] CHECK  (([accept_number] IS NULL OR [accept_number]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_aql_inspections_accept_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[quality].[aql_inspections]'))
ALTER TABLE [quality].[aql_inspections] CHECK CONSTRAINT [CK_aql_inspections_accept_number_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_aql_inspections_level]') AND parent_object_id = OBJECT_ID(N'[quality].[aql_inspections]'))
ALTER TABLE [quality].[aql_inspections]  WITH CHECK ADD  CONSTRAINT [CK_aql_inspections_level] CHECK  (([inspection_level]='S4' OR [inspection_level]='S3' OR [inspection_level]='S2' OR [inspection_level]='S1' OR [inspection_level]='III' OR [inspection_level]='II' OR [inspection_level]='I'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_aql_inspections_level]') AND parent_object_id = OBJECT_ID(N'[quality].[aql_inspections]'))
ALTER TABLE [quality].[aql_inspections] CHECK CONSTRAINT [CK_aql_inspections_level]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_aql_inspections_reject_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[quality].[aql_inspections]'))
ALTER TABLE [quality].[aql_inspections]  WITH CHECK ADD  CONSTRAINT [CK_aql_inspections_reject_number_nonneg] CHECK  (([reject_number] IS NULL OR [reject_number]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_aql_inspections_reject_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[quality].[aql_inspections]'))
ALTER TABLE [quality].[aql_inspections] CHECK CONSTRAINT [CK_aql_inspections_reject_number_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_aql_inspections_result]') AND parent_object_id = OBJECT_ID(N'[quality].[aql_inspections]'))
ALTER TABLE [quality].[aql_inspections]  WITH CHECK ADD  CONSTRAINT [CK_aql_inspections_result] CHECK  (([result] IS NULL OR ([result]='rechazado' OR [result]='aceptado')))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_aql_inspections_result]') AND parent_object_id = OBJECT_ID(N'[quality].[aql_inspections]'))
ALTER TABLE [quality].[aql_inspections] CHECK CONSTRAINT [CK_aql_inspections_result]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_aql_inspections_status]') AND parent_object_id = OBJECT_ID(N'[quality].[aql_inspections]'))
ALTER TABLE [quality].[aql_inspections]  WITH CHECK ADD  CONSTRAINT [CK_aql_inspections_status] CHECK  (([status]='seleccion_100' OR [status]='rechazado' OR [status]='aceptado' OR [status]='en_curso' OR [status]='pendiente'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_aql_inspections_status]') AND parent_object_id = OBJECT_ID(N'[quality].[aql_inspections]'))
ALTER TABLE [quality].[aql_inspections] CHECK CONSTRAINT [CK_aql_inspections_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_aql_lot_size]') AND parent_object_id = OBJECT_ID(N'[quality].[aql_inspections]'))
ALTER TABLE [quality].[aql_inspections]  WITH CHECK ADD  CONSTRAINT [CK_aql_lot_size] CHECK  (([lot_size]>(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_aql_lot_size]') AND parent_object_id = OBJECT_ID(N'[quality].[aql_inspections]'))
ALTER TABLE [quality].[aql_inspections] CHECK CONSTRAINT [CK_aql_lot_size]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_aql_sample_size]') AND parent_object_id = OBJECT_ID(N'[quality].[aql_inspections]'))
ALTER TABLE [quality].[aql_inspections]  WITH CHECK ADD  CONSTRAINT [CK_aql_sample_size] CHECK  (([sample_size]>(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_aql_sample_size]') AND parent_object_id = OBJECT_ID(N'[quality].[aql_inspections]'))
ALTER TABLE [quality].[aql_inspections] CHECK CONSTRAINT [CK_aql_sample_size]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_aql_inspections_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_aql_inspections_audit] ON [quality].[aql_inspections]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''aql_inspections'', @id, @op, SYSTEM_USER, N''quality'')
        END' 
GO
ALTER TABLE [quality].[aql_inspections] ENABLE TRIGGER [tr_aql_inspections_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_aql_inspections_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_aql_inspections_modified_at] ON [quality].[aql_inspections] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[aql_inspections] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [quality].[aql_inspections] ENABLE TRIGGER [TR_aql_inspections_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_aql_inspections]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_aql_inspections] ON [quality].[aql_inspections]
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
                    ''quality.aql_inspections'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[aql_inspections] ENABLE TRIGGER [trg_audit_quality_aql_inspections]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[aql_sample_table]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[aql_sample_table](
	[id] [int] IDENTITY(1,1) NOT NULL,
	[inspection_level] [varchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[aql_level] [decimal](4, 2) NOT NULL,
	[lot_min] [int] NOT NULL,
	[lot_max] [int] NULL,
	[sample_size] [int] NOT NULL,
	[acceptance_number] [int] NOT NULL,
	[rejection_number] [int] NOT NULL,
	[norma_referencia] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [PK_quality_aql_sample_table] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_aql_sample_range] UNIQUE NONCLUSTERED 
(
	[inspection_level] ASC,
	[aql_level] ASC,
	[lot_min] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__aql_sampl__accep__6B549715]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[aql_sample_table] ADD  DEFAULT ((0)) FOR [acceptance_number]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__aql_sampl__rejec__6C48BB4E]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[aql_sample_table] ADD  DEFAULT ((1)) FOR [rejection_number]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__aql_sampl__norma__6D3CDF87]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[aql_sample_table] ADD  DEFAULT ('ANSI/ASQ Z1.4 c=0') FOR [norma_referencia]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__aql_sampl__creat__6E3103C0]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[aql_sample_table] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_aql_sample_table_is_demo_data_session]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[aql_sample_table] ADD  CONSTRAINT [DF_aql_sample_table_is_demo_data_session]  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_aql_sample_accept]') AND parent_object_id = OBJECT_ID(N'[quality].[aql_sample_table]'))
ALTER TABLE [quality].[aql_sample_table]  WITH CHECK ADD  CONSTRAINT [CK_aql_sample_accept] CHECK  (([acceptance_number]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_aql_sample_accept]') AND parent_object_id = OBJECT_ID(N'[quality].[aql_sample_table]'))
ALTER TABLE [quality].[aql_sample_table] CHECK CONSTRAINT [CK_aql_sample_accept]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_aql_sample_inspection_level]') AND parent_object_id = OBJECT_ID(N'[quality].[aql_sample_table]'))
ALTER TABLE [quality].[aql_sample_table]  WITH CHECK ADD  CONSTRAINT [CK_aql_sample_inspection_level] CHECK  (([inspection_level]='S4' OR [inspection_level]='S3' OR [inspection_level]='S2' OR [inspection_level]='S1' OR [inspection_level]='III' OR [inspection_level]='II' OR [inspection_level]='I'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_aql_sample_inspection_level]') AND parent_object_id = OBJECT_ID(N'[quality].[aql_sample_table]'))
ALTER TABLE [quality].[aql_sample_table] CHECK CONSTRAINT [CK_aql_sample_inspection_level]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_aql_sample_lot_min]') AND parent_object_id = OBJECT_ID(N'[quality].[aql_sample_table]'))
ALTER TABLE [quality].[aql_sample_table]  WITH CHECK ADD  CONSTRAINT [CK_aql_sample_lot_min] CHECK  (([lot_min]>=(1)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_aql_sample_lot_min]') AND parent_object_id = OBJECT_ID(N'[quality].[aql_sample_table]'))
ALTER TABLE [quality].[aql_sample_table] CHECK CONSTRAINT [CK_aql_sample_lot_min]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_aql_sample_reject]') AND parent_object_id = OBJECT_ID(N'[quality].[aql_sample_table]'))
ALTER TABLE [quality].[aql_sample_table]  WITH CHECK ADD  CONSTRAINT [CK_aql_sample_reject] CHECK  (([rejection_number]>=(1)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_aql_sample_reject]') AND parent_object_id = OBJECT_ID(N'[quality].[aql_sample_table]'))
ALTER TABLE [quality].[aql_sample_table] CHECK CONSTRAINT [CK_aql_sample_reject]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_aql_sample_size_pos]') AND parent_object_id = OBJECT_ID(N'[quality].[aql_sample_table]'))
ALTER TABLE [quality].[aql_sample_table]  WITH CHECK ADD  CONSTRAINT [CK_aql_sample_size_pos] CHECK  (([sample_size]>=(1)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_aql_sample_size_pos]') AND parent_object_id = OBJECT_ID(N'[quality].[aql_sample_table]'))
ALTER TABLE [quality].[aql_sample_table] CHECK CONSTRAINT [CK_aql_sample_size_pos]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[audit_program_lines]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[audit_program_lines](
	[id] [uniqueidentifier] NOT NULL,
	[program_id] [uniqueidentifier] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[area] [nvarchar](150) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[standard_code] [varchar](40) COLLATE Modern_Spanish_CI_AS NULL,
	[frequency] [varchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[planned_date] [date] NULL,
	[auditor_id] [uniqueidentifier] NULL,
	[line_status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[audit_id] [uniqueidentifier] NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
 CONSTRAINT [PK_apline] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[audit_program_lines]') AND name = N'IX_apline_program')
CREATE NONCLUSTERED INDEX [IX_apline_program] ON [quality].[audit_program_lines]
(
	[program_id] ASC,
	[planned_date] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_apline_id]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[audit_program_lines] ADD  CONSTRAINT [DF_apline_id]  DEFAULT (newid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_apline_status]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[audit_program_lines] ADD  CONSTRAINT [DF_apline_status]  DEFAULT ('planned') FOR [line_status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_apline_created]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[audit_program_lines] ADD  CONSTRAINT [DF_apline_created]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_apline_program]') AND parent_object_id = OBJECT_ID(N'[quality].[audit_program_lines]'))
ALTER TABLE [quality].[audit_program_lines]  WITH CHECK ADD  CONSTRAINT [FK_apline_program] FOREIGN KEY([program_id])
REFERENCES [quality].[audit_programs] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_apline_program]') AND parent_object_id = OBJECT_ID(N'[quality].[audit_program_lines]'))
ALTER TABLE [quality].[audit_program_lines] CHECK CONSTRAINT [FK_apline_program]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_apline_status]') AND parent_object_id = OBJECT_ID(N'[quality].[audit_program_lines]'))
ALTER TABLE [quality].[audit_program_lines]  WITH CHECK ADD  CONSTRAINT [CK_apline_status] CHECK  (([line_status]='cancelled' OR [line_status]='executed' OR [line_status]='planned'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_apline_status]') AND parent_object_id = OBJECT_ID(N'[quality].[audit_program_lines]'))
ALTER TABLE [quality].[audit_program_lines] CHECK CONSTRAINT [CK_apline_status]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_audit_program_lines]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[trg_audit_quality_audit_program_lines] ON [quality].[audit_program_lines]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''quality.audit_program_lines'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [quality].[audit_program_lines] ENABLE TRIGGER [trg_audit_quality_audit_program_lines]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[audit_programs]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[audit_programs](
	[id] [uniqueidentifier] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[program_year] [smallint] NOT NULL,
	[title] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[scope] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[objectives] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[approved_by] [uniqueidentifier] NULL,
	[approved_at] [datetime2](7) NULL,
	[is_demo_data] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [uniqueidentifier] NULL,
	[mgmt_system] [varchar](15) COLLATE Modern_Spanish_CI_AS NOT NULL,
 CONSTRAINT [PK_aprog] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_aprog_company_year] UNIQUE NONCLUSTERED 
(
	[company_id] ASC,
	[program_year] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_aprog_id]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[audit_programs] ADD  CONSTRAINT [DF_aprog_id]  DEFAULT (newid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_aprog_status]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[audit_programs] ADD  CONSTRAINT [DF_aprog_status]  DEFAULT ('draft') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_aprog_demo]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[audit_programs] ADD  CONSTRAINT [DF_aprog_demo]  DEFAULT ((0)) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_aprog_created]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[audit_programs] ADD  CONSTRAINT [DF_aprog_created]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_aprog_sys]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[audit_programs] ADD  CONSTRAINT [DF_aprog_sys]  DEFAULT ('CALIDAD') FOR [mgmt_system]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_aprog_status]') AND parent_object_id = OBJECT_ID(N'[quality].[audit_programs]'))
ALTER TABLE [quality].[audit_programs]  WITH CHECK ADD  CONSTRAINT [CK_aprog_status] CHECK  (([status]='closed' OR [status]='approved' OR [status]='draft'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_aprog_status]') AND parent_object_id = OBJECT_ID(N'[quality].[audit_programs]'))
ALTER TABLE [quality].[audit_programs] CHECK CONSTRAINT [CK_aprog_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_aprog_sys]') AND parent_object_id = OBJECT_ID(N'[quality].[audit_programs]'))
ALTER TABLE [quality].[audit_programs]  WITH CHECK ADD  CONSTRAINT [CK_aprog_sys] CHECK  (([mgmt_system]='ENERGIA' OR [mgmt_system]='AMBIENTAL' OR [mgmt_system]='SST' OR [mgmt_system]='SGSI' OR [mgmt_system]='CALIDAD'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_aprog_sys]') AND parent_object_id = OBJECT_ID(N'[quality].[audit_programs]'))
ALTER TABLE [quality].[audit_programs] CHECK CONSTRAINT [CK_aprog_sys]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_audit_programs]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[trg_audit_quality_audit_programs] ON [quality].[audit_programs]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''quality.audit_programs'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [quality].[audit_programs] ENABLE TRIGGER [trg_audit_quality_audit_programs]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[calibration_records]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[calibration_records](
	[id] [uniqueidentifier] NOT NULL,
	[instrument_id] [uniqueidentifier] NOT NULL,
	[calibration_date] [date] NOT NULL,
	[next_calibration_due] [date] NOT NULL,
	[certificate_number] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[calibration_lab_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[calibration_lab_iso17025] [bit] NOT NULL,
	[calibration_lab_enac] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[result] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[uncertainty_declared] [decimal](10, 4) NULL,
	[uncertainty_unit] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[traceability_chain] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[environmental_conditions] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[msa_gage_rr_pct] [decimal](5, 2) NULL,
	[msa_ndc] [int] NULL,
	[msa_verdict] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[certificate_scan_path] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[certificate_scan_sha256] [nvarchar](64) COLLATE Modern_Spanish_CI_AS NULL,
	[performed_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[approved_by_staff_id] [uniqueidentifier] NULL,
	[approved_at] [datetime2](7) NULL,
	[notes] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[calibration_records]') AND name = N'IX_cal_records_company')
CREATE NONCLUSTERED INDEX [IX_cal_records_company] ON [quality].[calibration_records]
(
	[company_id] ASC,
	[next_calibration_due] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[calibration_records]') AND name = N'IX_cal_records_due')
CREATE NONCLUSTERED INDEX [IX_cal_records_due] ON [quality].[calibration_records]
(
	[next_calibration_due] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[calibration_records]') AND name = N'IX_cal_records_instrument')
CREATE NONCLUSTERED INDEX [IX_cal_records_instrument] ON [quality].[calibration_records]
(
	[instrument_id] ASC,
	[calibration_date] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__calibration___id__70194C32]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[calibration_records] ADD  DEFAULT (newid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__calibrati__calib__710D706B]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[calibration_records] ADD  DEFAULT ((0)) FOR [calibration_lab_iso17025]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__calibrati__is_ac__720194A4]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[calibration_records] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__calibrati__creat__72F5B8DD]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[calibration_records] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__calibrati__modif__73E9DD16]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[calibration_records] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__calibrati__is_de__74DE014F]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[calibration_records] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_calibration_records_instrument]') AND parent_object_id = OBJECT_ID(N'[quality].[calibration_records]'))
ALTER TABLE [quality].[calibration_records]  WITH CHECK ADD  CONSTRAINT [FK_calibration_records_instrument] FOREIGN KEY([instrument_id])
REFERENCES [maintenance].[calibration_instruments] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_calibration_records_instrument]') AND parent_object_id = OBJECT_ID(N'[quality].[calibration_records]'))
ALTER TABLE [quality].[calibration_records] CHECK CONSTRAINT [FK_calibration_records_instrument]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK__calibrati__msa_v__734ABE98]') AND parent_object_id = OBJECT_ID(N'[quality].[calibration_records]'))
ALTER TABLE [quality].[calibration_records]  WITH CHECK ADD CHECK  (([msa_verdict]=NULL OR [msa_verdict]='unacceptable' OR [msa_verdict]='marginal' OR [msa_verdict]='acceptable'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK__calibrati__resul__743EE2D1]') AND parent_object_id = OBJECT_ID(N'[quality].[calibration_records]'))
ALTER TABLE [quality].[calibration_records]  WITH CHECK ADD CHECK  (([result]='limited_use' OR [result]='rejected' OR [result]='approved_with_adjustment' OR [result]='approved'))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_calibration_records]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[trg_audit_quality_calibration_records] ON [quality].[calibration_records]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''quality.calibration_records'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [quality].[calibration_records] ENABLE TRIGGER [trg_audit_quality_calibration_records]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[capability_studies]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[capability_studies](
	[id] [uniqueidentifier] NOT NULL,
	[study_code] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[study_type] [varchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[study_date] [date] NOT NULL,
	[machine_id] [uniqueidentifier] NULL,
	[process_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[operation_description] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[characteristic] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[unit_of_measure] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[usl] [decimal](15, 6) NOT NULL,
	[lsl] [decimal](15, 6) NOT NULL,
	[target_value] [decimal](15, 6) NULL,
	[sample_size] [int] NOT NULL,
	[measurement_method] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[msa_study_id] [uniqueidentifier] NULL,
	[mean_value] [decimal](15, 6) NULL,
	[std_deviation] [decimal](15, 6) NULL,
	[cp] [decimal](6, 3) NULL,
	[cpk] [decimal](6, 3) NULL,
	[pp] [decimal](6, 3) NULL,
	[ppk] [decimal](6, 3) NULL,
	[cm] [decimal](6, 3) NULL,
	[cmk] [decimal](6, 3) NULL,
	[ppm_estimated] [decimal](10, 2) NULL,
	[sigma_level] [decimal](4, 2) NULL,
	[min_cpk_required] [decimal](4, 2) NOT NULL,
	[min_cmk_required] [decimal](4, 2) NULL,
	[verdict] [varchar](15) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[corrective_action] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[product_id] [uniqueidentifier] NULL,
	[die_id] [uniqueidentifier] NULL,
	[control_plan_id] [uniqueidentifier] NULL,
	[spc_chart_id] [uniqueidentifier] NULL,
	[performed_by] [uniqueidentifier] NULL,
	[approved_by] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[capability_studies]') AND name = N'idx_FK__capabilit__appro__21F6C7D6')
CREATE NONCLUSTERED INDEX [idx_FK__capabilit__appro__21F6C7D6] ON [quality].[capability_studies]
(
	[approved_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[capability_studies]') AND name = N'idx_FK__capabilit__msa_s__1C3DEE80')
CREATE NONCLUSTERED INDEX [idx_FK__capabilit__msa_s__1C3DEE80] ON [quality].[capability_studies]
(
	[msa_study_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[capability_studies]') AND name = N'idx_FK__capabilit__perfo__2102A39D')
CREATE NONCLUSTERED INDEX [idx_FK__capabilit__perfo__2102A39D] ON [quality].[capability_studies]
(
	[performed_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[capability_studies]') AND name = N'IX_capability_studies_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_capability_studies_company_id_fk] ON [quality].[capability_studies]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[capability_studies]') AND name = N'IX_capability_studies_control_plan_id_fk')
CREATE NONCLUSTERED INDEX [IX_capability_studies_control_plan_id_fk] ON [quality].[capability_studies]
(
	[control_plan_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[capability_studies]') AND name = N'IX_capability_studies_die_id_fk')
CREATE NONCLUSTERED INDEX [IX_capability_studies_die_id_fk] ON [quality].[capability_studies]
(
	[die_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[capability_studies]') AND name = N'IX_capability_studies_product_id_fk')
CREATE NONCLUSTERED INDEX [IX_capability_studies_product_id_fk] ON [quality].[capability_studies]
(
	[product_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[capability_studies]') AND name = N'ix_cs_machine')
CREATE NONCLUSTERED INDEX [ix_cs_machine] ON [quality].[capability_studies]
(
	[machine_id] ASC,
	[study_date] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[capability_studies]') AND name = N'ix_cs_verdict')
CREATE NONCLUSTERED INDEX [ix_cs_verdict] ON [quality].[capability_studies]
(
	[verdict] ASC,
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__capability_s__id__186D5D9C]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[capability_studies] ADD  DEFAULT (newid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__capabilit__min_c__1D3212B9]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[capability_studies] ADD  DEFAULT ((1.67)) FOR [min_cpk_required]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__capabilit__min_c__1E2636F2]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[capability_studies] ADD  DEFAULT ((1.67)) FOR [min_cmk_required]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__capabilit__verdi__1F1A5B2B]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[capability_studies] ADD  DEFAULT ('pending') FOR [verdict]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__capabilit__is_ac__22EAEC0F]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[capability_studies] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__capabilit__creat__23DF1048]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[capability_studies] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__capabilit__modif__24D33481]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[capability_studies] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__capabilit__creat__29CE8A76]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[capability_studies] ADD  DEFAULT (suser_sname()) FOR [created_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__capabilit__modif__2AC2AEAF]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[capability_studies] ADD  DEFAULT (suser_sname()) FOR [modified_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__capabilit__is_de__5FA2ED47]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[capability_studies] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK__capabilit__appro__21F6C7D6]') AND parent_object_id = OBJECT_ID(N'[quality].[capability_studies]'))
ALTER TABLE [quality].[capability_studies]  WITH CHECK ADD FOREIGN KEY([approved_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK__capabilit__machi__1B49CA47]') AND parent_object_id = OBJECT_ID(N'[quality].[capability_studies]'))
ALTER TABLE [quality].[capability_studies]  WITH CHECK ADD FOREIGN KEY([machine_id])
REFERENCES [master].[machines] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK__capabilit__msa_s__1C3DEE80]') AND parent_object_id = OBJECT_ID(N'[quality].[capability_studies]'))
ALTER TABLE [quality].[capability_studies]  WITH CHECK ADD FOREIGN KEY([msa_study_id])
REFERENCES [quality].[msa_studies] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK__capabilit__perfo__2102A39D]') AND parent_object_id = OBJECT_ID(N'[quality].[capability_studies]'))
ALTER TABLE [quality].[capability_studies]  WITH CHECK ADD FOREIGN KEY([performed_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_capability_studies_control_plan_id]') AND parent_object_id = OBJECT_ID(N'[quality].[capability_studies]'))
ALTER TABLE [quality].[capability_studies]  WITH CHECK ADD  CONSTRAINT [FK_capability_studies_control_plan_id] FOREIGN KEY([control_plan_id])
REFERENCES [quality].[control_plans] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_capability_studies_control_plan_id]') AND parent_object_id = OBJECT_ID(N'[quality].[capability_studies]'))
ALTER TABLE [quality].[capability_studies] CHECK CONSTRAINT [FK_capability_studies_control_plan_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_capability_studies_die_id_to_dies]') AND parent_object_id = OBJECT_ID(N'[quality].[capability_studies]'))
ALTER TABLE [quality].[capability_studies]  WITH CHECK ADD  CONSTRAINT [FK_capability_studies_die_id_to_dies] FOREIGN KEY([die_id])
REFERENCES [engineering].[dies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_capability_studies_die_id_to_dies]') AND parent_object_id = OBJECT_ID(N'[quality].[capability_studies]'))
ALTER TABLE [quality].[capability_studies] CHECK CONSTRAINT [FK_capability_studies_die_id_to_dies]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_capability_studies_product_id]') AND parent_object_id = OBJECT_ID(N'[quality].[capability_studies]'))
ALTER TABLE [quality].[capability_studies]  WITH CHECK ADD  CONSTRAINT [FK_capability_studies_product_id] FOREIGN KEY([product_id])
REFERENCES [engineering].[products] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_capability_studies_product_id]') AND parent_object_id = OBJECT_ID(N'[quality].[capability_studies]'))
ALTER TABLE [quality].[capability_studies] CHECK CONSTRAINT [FK_capability_studies_product_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_capability_studies_company]') AND parent_object_id = OBJECT_ID(N'[quality].[capability_studies]'))
ALTER TABLE [quality].[capability_studies]  WITH CHECK ADD  CONSTRAINT [FK_quality_capability_studies_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_capability_studies_company]') AND parent_object_id = OBJECT_ID(N'[quality].[capability_studies]'))
ALTER TABLE [quality].[capability_studies] CHECK CONSTRAINT [FK_quality_capability_studies_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_capability_sample]') AND parent_object_id = OBJECT_ID(N'[quality].[capability_studies]'))
ALTER TABLE [quality].[capability_studies]  WITH CHECK ADD  CONSTRAINT [CK_capability_sample] CHECK  (([sample_size]>(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_capability_sample]') AND parent_object_id = OBJECT_ID(N'[quality].[capability_studies]'))
ALTER TABLE [quality].[capability_studies] CHECK CONSTRAINT [CK_capability_sample]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_cs_type]') AND parent_object_id = OBJECT_ID(N'[quality].[capability_studies]'))
ALTER TABLE [quality].[capability_studies]  WITH CHECK ADD  CONSTRAINT [ck_cs_type] CHECK  (([study_type]='cpk_initial' OR [study_type]='ppk' OR [study_type]='pfu' OR [study_type]='mfu'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_cs_type]') AND parent_object_id = OBJECT_ID(N'[quality].[capability_studies]'))
ALTER TABLE [quality].[capability_studies] CHECK CONSTRAINT [ck_cs_type]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_cs_verdict]') AND parent_object_id = OBJECT_ID(N'[quality].[capability_studies]'))
ALTER TABLE [quality].[capability_studies]  WITH CHECK ADD  CONSTRAINT [ck_cs_verdict] CHECK  (([verdict]='pending' OR [verdict]='not_capable' OR [verdict]='marginal' OR [verdict]='capable'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_cs_verdict]') AND parent_object_id = OBJECT_ID(N'[quality].[capability_studies]'))
ALTER TABLE [quality].[capability_studies] CHECK CONSTRAINT [ck_cs_verdict]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_capability_studies_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_capability_studies_audit] ON [quality].[capability_studies] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''capability_studies'', @op, SYSTEM_USER, ''quality'';
END' 
GO
ALTER TABLE [quality].[capability_studies] ENABLE TRIGGER [tr_capability_studies_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_capability_studies_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_capability_studies_modified_at] ON [quality].[capability_studies] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[capability_studies] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [quality].[capability_studies] ENABLE TRIGGER [TR_capability_studies_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_capability_studies]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_capability_studies] ON [quality].[capability_studies]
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
                    ''quality.capability_studies'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[capability_studies] ENABLE TRIGGER [trg_audit_quality_capability_studies]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[certificates]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[certificates](
	[id] [uniqueidentifier] NOT NULL,
	[certificate_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[certificate_number] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[supplier_id] [uniqueidentifier] NULL,
	[issue_date] [date] NULL,
	[expiry_date] [date] NULL,
	[file_path] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[file_hash] [varchar](64) COLLATE Modern_Spanish_CI_AS NULL,
	[verified_by] [uniqueidentifier] NULL,
	[verified_at] [datetime2](7) NULL,
	[verification_status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[is_active] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[spare_part_id] [uniqueidentifier] NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[applies_to_component_instance_id] [uniqueidentifier] NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [pk_certificates] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[certificates]') AND name = N'ix_cert_supplier')
CREATE NONCLUSTERED INDEX [ix_cert_supplier] ON [quality].[certificates]
(
	[supplier_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[certificates]') AND name = N'ix_cert_type')
CREATE NONCLUSTERED INDEX [ix_cert_type] ON [quality].[certificates]
(
	[certificate_type] ASC,
	[verification_status] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[certificates]') AND name = N'IX_certificates_component_instance')
CREATE NONCLUSTERED INDEX [IX_certificates_component_instance] ON [quality].[certificates]
(
	[applies_to_component_instance_id] ASC
)
WHERE ([applies_to_component_instance_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[certificates]') AND name = N'IX_certificates_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_certificates_created_by_fk] ON [quality].[certificates]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[certificates]') AND name = N'IX_certificates_spare_part')
CREATE NONCLUSTERED INDEX [IX_certificates_spare_part] ON [quality].[certificates]
(
	[spare_part_id] ASC
)
WHERE ([spare_part_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[certificates]') AND name = N'IX_certificates_verification_status')
CREATE NONCLUSTERED INDEX [IX_certificates_verification_status] ON [quality].[certificates]
(
	[verification_status] ASC,
	[applies_to_component_instance_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[certificates]') AND name = N'uq_cert_number')
CREATE UNIQUE NONCLUSTERED INDEX [uq_cert_number] ON [quality].[certificates]
(
	[company_id] ASC,
	[certificate_number] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__certificates__id__70161ED6]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[certificates] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__certifica__verif__71FE6748]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[certificates] ADD  DEFAULT ('pending') FOR [verification_status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__certifica__creat__73E6AFBA]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[certificates] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__certifica__modif__74DAD3F3]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[certificates] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__certifica__is_ac__75CEF82C]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[certificates] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__certifica__is_de__60971180]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[certificates] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_certificates_component_instance]') AND parent_object_id = OBJECT_ID(N'[quality].[certificates]'))
ALTER TABLE [quality].[certificates]  WITH CHECK ADD  CONSTRAINT [FK_certificates_component_instance] FOREIGN KEY([applies_to_component_instance_id])
REFERENCES [engineering].[component_instances] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_certificates_component_instance]') AND parent_object_id = OBJECT_ID(N'[quality].[certificates]'))
ALTER TABLE [quality].[certificates] CHECK CONSTRAINT [FK_certificates_component_instance]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_certificates_created_by]') AND parent_object_id = OBJECT_ID(N'[quality].[certificates]'))
ALTER TABLE [quality].[certificates]  WITH CHECK ADD  CONSTRAINT [FK_certificates_created_by] FOREIGN KEY([created_by])
REFERENCES [dome_iam].[users] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_certificates_created_by]') AND parent_object_id = OBJECT_ID(N'[quality].[certificates]'))
ALTER TABLE [quality].[certificates] CHECK CONSTRAINT [FK_certificates_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_certificates_spare_part]') AND parent_object_id = OBJECT_ID(N'[quality].[certificates]'))
ALTER TABLE [quality].[certificates]  WITH CHECK ADD  CONSTRAINT [FK_certificates_spare_part] FOREIGN KEY([spare_part_id])
REFERENCES [maintenance].[spare_part_inventory] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_certificates_spare_part]') AND parent_object_id = OBJECT_ID(N'[quality].[certificates]'))
ALTER TABLE [quality].[certificates] CHECK CONSTRAINT [FK_certificates_spare_part]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_certificates_supplier_id_to_suppliers]') AND parent_object_id = OBJECT_ID(N'[quality].[certificates]'))
ALTER TABLE [quality].[certificates]  WITH CHECK ADD  CONSTRAINT [FK_certificates_supplier_id_to_suppliers] FOREIGN KEY([supplier_id])
REFERENCES [master].[suppliers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_certificates_supplier_id_to_suppliers]') AND parent_object_id = OBJECT_ID(N'[quality].[certificates]'))
ALTER TABLE [quality].[certificates] CHECK CONSTRAINT [FK_certificates_supplier_id_to_suppliers]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_certificates_company]') AND parent_object_id = OBJECT_ID(N'[quality].[certificates]'))
ALTER TABLE [quality].[certificates]  WITH CHECK ADD  CONSTRAINT [FK_quality_certificates_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_certificates_company]') AND parent_object_id = OBJECT_ID(N'[quality].[certificates]'))
ALTER TABLE [quality].[certificates] CHECK CONSTRAINT [FK_quality_certificates_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_cert_type]') AND parent_object_id = OBJECT_ID(N'[quality].[certificates]'))
ALTER TABLE [quality].[certificates]  WITH CHECK ADD  CONSTRAINT [ck_cert_type] CHECK  (([certificate_type]='other' OR [certificate_type]='test_report' OR [certificate_type]='dimensional' OR [certificate_type]='coating' OR [certificate_type]='heat_treatment' OR [certificate_type]='material_cert' OR [certificate_type]='coa' OR [certificate_type]='coc'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_cert_type]') AND parent_object_id = OBJECT_ID(N'[quality].[certificates]'))
ALTER TABLE [quality].[certificates] CHECK CONSTRAINT [ck_cert_type]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_cert_verif]') AND parent_object_id = OBJECT_ID(N'[quality].[certificates]'))
ALTER TABLE [quality].[certificates]  WITH CHECK ADD  CONSTRAINT [ck_cert_verif] CHECK  (([verification_status]='expired' OR [verification_status]='rejected' OR [verification_status]='verified' OR [verification_status]='pending'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_cert_verif]') AND parent_object_id = OBJECT_ID(N'[quality].[certificates]'))
ALTER TABLE [quality].[certificates] CHECK CONSTRAINT [ck_cert_verif]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_certificates_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_certificates_audit] ON [quality].[certificates]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''certificates'', @id, @op, SYSTEM_USER, N''quality'')
        END' 
GO
ALTER TABLE [quality].[certificates] ENABLE TRIGGER [tr_certificates_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_certificates_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_certificates_modified_at] ON [quality].[certificates] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[certificates] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [quality].[certificates] ENABLE TRIGGER [TR_certificates_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_certificates_paveros_audit]'))
EXEC dbo.sp_executesql @statement = N'
CREATE TRIGGER [quality].[TR_certificates_paveros_audit]
ON [quality].[certificates]
AFTER INSERT, UPDATE, DELETE
AS
/*
  Trigger de auditorÃ­a PaverOS â€” V003 Sprint 1.3.
  Registra cambios en quality.certificates â†’ nexus.change_log.
  PatrÃ³n heredado de MigraciÃ³n 171 PaverBD + V001/V002 PaverOS.

  Columnas auditadas (foco PaverOS V003):
    applies_to_component_instance_id â€” nueva en V003
    certificate_type                 â€” tipo canÃ³nico IATF
    verification_status              â€” estado verificaciÃ³n (valid/pending/rejected)
    is_active                        â€” baja lÃ³gica
    spare_part_id                    â€” vÃ­nculo heredado PaverBD

  PK referenciada: columna `id` (NO certificate_id)
  Usa i.id / d.id (no concatenaciÃ³n + en RAISERROR ni en CONCAT)
*/
BEGIN
    SET NOCOUNT ON;

    -- INSERT de nuevo certificado
    IF EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            ''quality'',
            ''certificates'',
            CAST(i.id AS NVARCHAR(40)),
            ''INSERT_CERT_PAVEROS'',
            ''certificate_type+verification_status+applies_to_component_instance_id'',
            NULL,
            CONCAT(
                ''certificate_type='', ISNULL(i.certificate_type, ''NULL''),
                ''|certificate_number='', ISNULL(i.certificate_number, ''NULL''),
                ''|verification_status='', ISNULL(i.verification_status, ''NULL''),
                ''|is_active='', CAST(i.is_active AS NVARCHAR(1)),
                ''|spare_part_id='', ISNULL(CAST(i.spare_part_id AS NVARCHAR(40)), ''NULL''),
                ''|applies_to_component_instance_id='', ISNULL(CAST(i.applies_to_component_instance_id AS NVARCHAR(40)), ''NULL'')
            ),
            NULL,
            NULL
        FROM inserted i;
    END

    -- UPDATE (solo si cambiÃ³ algo relevante a PaverOS)
    IF EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            ''quality'',
            ''certificates'',
            CAST(i.id AS NVARCHAR(40)),
            ''UPDATE_CERT_PAVEROS'',
            ''certificate_type+verification_status+applies_to_component_instance_id'',
            CONCAT(
                ''certificate_type='', ISNULL(d.certificate_type, ''NULL''),
                ''|verification_status='', ISNULL(d.verification_status, ''NULL''),
                ''|is_active='', CAST(d.is_active AS NVARCHAR(1)),
                ''|spare_part_id='', ISNULL(CAST(d.spare_part_id AS NVARCHAR(40)), ''NULL''),
                ''|applies_to_component_instance_id='', ISNULL(CAST(d.applies_to_component_instance_id AS NVARCHAR(40)), ''NULL'')
            ),
            CONCAT(
                ''certificate_type='', ISNULL(i.certificate_type, ''NULL''),
                ''|verification_status='', ISNULL(i.verification_status, ''NULL''),
                ''|is_active='', CAST(i.is_active AS NVARCHAR(1)),
                ''|spare_part_id='', ISNULL(CAST(i.spare_part_id AS NVARCHAR(40)), ''NULL''),
                ''|applies_to_component_instance_id='', ISNULL(CAST(i.applies_to_component_instance_id AS NVARCHAR(40)), ''NULL'')
            ),
            NULL,
            NULL
        FROM inserted i
        JOIN deleted d ON d.id = i.id
        WHERE
            -- Solo registrar si cambiÃ³ algÃºn campo relevante PaverOS
            ISNULL(i.certificate_type, '''')                != ISNULL(d.certificate_type, '''')
            OR ISNULL(i.verification_status, '''')          != ISNULL(d.verification_status, '''')
            OR i.is_active                                 != d.is_active
            OR ISNULL(i.spare_part_id, 0x00)              != ISNULL(d.spare_part_id, 0x00)
            OR ISNULL(i.applies_to_component_instance_id, 0x00)
               != ISNULL(d.applies_to_component_instance_id, 0x00);
    END

    -- DELETE (hard delete â€” PaverOS prefiere soft delete via is_active=0)
    IF NOT EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            ''quality'',
            ''certificates'',
            CAST(d.id AS NVARCHAR(40)),
            ''DELETE_CERT_PAVEROS'',
            ''certificate_type+certificate_number'',
            CONCAT(
                ''certificate_type='', ISNULL(d.certificate_type, ''NULL''),
                ''|certificate_number='', ISNULL(d.certificate_number, ''NULL''),
                ''|verification_status='', ISNULL(d.verification_status, ''NULL''),
                ''|applies_to_component_instance_id='', ISNULL(CAST(d.applies_to_component_instance_id AS NVARCHAR(40)), ''NULL'')
            ),
            NULL,
            NULL,
            NULL
        FROM deleted d;
    END
END;
' 
GO
ALTER TABLE [quality].[certificates] ENABLE TRIGGER [TR_certificates_paveros_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_certificates]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_certificates] ON [quality].[certificates]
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
                    ''quality.certificates'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[certificates] ENABLE TRIGGER [trg_audit_quality_certificates]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[cmm_feature_mapping]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[cmm_feature_mapping](
	[id] [uniqueidentifier] NOT NULL,
	[plan_item_id] [int] NOT NULL,
	[measurelink_feature_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[measurelink_part_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[sync_enabled] [bit] NOT NULL,
	[last_synced_at] [datetime2](7) NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[cmm_feature_mapping]') AND name = N'IX_cmm_plan_item')
CREATE NONCLUSTERED INDEX [IX_cmm_plan_item] ON [quality].[cmm_feature_mapping]
(
	[plan_item_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__cmm_feature___id__2C6A34A8]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[cmm_feature_mapping] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__cmm_featu__sync___2D5E58E1]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[cmm_feature_mapping] ADD  DEFAULT ((1)) FOR [sync_enabled]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__cmm_featu__creat__2E527D1A]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[cmm_feature_mapping] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__cmm_featu__modif__513E28A9]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[cmm_feature_mapping] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_cmm_mapping_item]') AND parent_object_id = OBJECT_ID(N'[quality].[cmm_feature_mapping]'))
ALTER TABLE [quality].[cmm_feature_mapping]  WITH CHECK ADD  CONSTRAINT [FK_cmm_mapping_item] FOREIGN KEY([plan_item_id])
REFERENCES [quality].[control_plan_items] ([cpi_id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_cmm_mapping_item]') AND parent_object_id = OBJECT_ID(N'[quality].[cmm_feature_mapping]'))
ALTER TABLE [quality].[cmm_feature_mapping] CHECK CONSTRAINT [FK_cmm_mapping_item]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_cmm_feature_mapping_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_cmm_feature_mapping_audit] ON [quality].[cmm_feature_mapping]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''cmm_feature_mapping'', @id, @op, SYSTEM_USER, N''quality'')
        END' 
GO
ALTER TABLE [quality].[cmm_feature_mapping] ENABLE TRIGGER [tr_cmm_feature_mapping_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_cmm_feature_mapping_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_cmm_feature_mapping_modified_at] ON [quality].[cmm_feature_mapping] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[cmm_feature_mapping] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [quality].[cmm_feature_mapping] ENABLE TRIGGER [TR_cmm_feature_mapping_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_cmm_feature_mapping]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_cmm_feature_mapping] ON [quality].[cmm_feature_mapping]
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
                    ''quality.cmm_feature_mapping'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[cmm_feature_mapping] ENABLE TRIGGER [trg_audit_quality_cmm_feature_mapping]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[component_measurements]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[component_measurements](
	[id] [uniqueidentifier] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[die_component_id] [uniqueidentifier] NOT NULL,
	[component_instance_id] [uniqueidentifier] NULL,
	[measurement_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[characteristic_name] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[nominal_value] [decimal](12, 4) NULL,
	[measured_value] [decimal](12, 4) NOT NULL,
	[uncertainty_k2] [decimal](12, 4) NOT NULL,
	[unit] [varchar](15) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[instrument_id] [uniqueidentifier] NULL,
	[measured_by_staff_id] [uniqueidentifier] NOT NULL,
	[measured_at] [datetime2](3) NOT NULL,
	[in_tolerance] [bit] NULL,
	[certificate_id] [uniqueidentifier] NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [PK_component_measurements] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[component_measurements]') AND name = N'IX_component_measurements_component_type')
CREATE NONCLUSTERED INDEX [IX_component_measurements_component_type] ON [quality].[component_measurements]
(
	[die_component_id] ASC,
	[measurement_type] ASC,
	[measured_at] DESC
)
INCLUDE([measured_value],[uncertainty_k2],[in_tolerance],[unit]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[component_measurements]') AND name = N'IX_component_measurements_instance')
CREATE NONCLUSTERED INDEX [IX_component_measurements_instance] ON [quality].[component_measurements]
(
	[component_instance_id] ASC,
	[measured_at] DESC
)
WHERE ([component_instance_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[component_measurements]') AND name = N'IX_component_measurements_oot')
CREATE NONCLUSTERED INDEX [IX_component_measurements_oot] ON [quality].[component_measurements]
(
	[company_id] ASC,
	[measured_at] DESC
)
INCLUDE([die_component_id],[measurement_type],[characteristic_name],[measured_value]) 
WHERE ([in_tolerance]=(0) AND [is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[component_measurements]') AND name = N'IX_quality_component_measurements_measured_by_staff_id_fk')
CREATE NONCLUSTERED INDEX [IX_quality_component_measurements_measured_by_staff_id_fk] ON [quality].[component_measurements]
(
	[measured_by_staff_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__component_me__id__75D22588]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[component_measurements] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__component__measu__76C649C1]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[component_measurements] ADD  DEFAULT (sysutcdatetime()) FOR [measured_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__component__is_ac__77BA6DFA]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[component_measurements] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__component__creat__78AE9233]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[component_measurements] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_componentmeasurements_is_demo]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[component_measurements] ADD  CONSTRAINT [DF_componentmeasurements_is_demo]  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_component_measurements_die_component]') AND parent_object_id = OBJECT_ID(N'[quality].[component_measurements]'))
ALTER TABLE [quality].[component_measurements]  WITH CHECK ADD  CONSTRAINT [FK_component_measurements_die_component] FOREIGN KEY([die_component_id])
REFERENCES [engineering].[die_components] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_component_measurements_die_component]') AND parent_object_id = OBJECT_ID(N'[quality].[component_measurements]'))
ALTER TABLE [quality].[component_measurements] CHECK CONSTRAINT [FK_component_measurements_die_component]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_component_measurements_instance]') AND parent_object_id = OBJECT_ID(N'[quality].[component_measurements]'))
ALTER TABLE [quality].[component_measurements]  WITH CHECK ADD  CONSTRAINT [FK_component_measurements_instance] FOREIGN KEY([component_instance_id])
REFERENCES [engineering].[component_instances] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_component_measurements_instance]') AND parent_object_id = OBJECT_ID(N'[quality].[component_measurements]'))
ALTER TABLE [quality].[component_measurements] CHECK CONSTRAINT [FK_component_measurements_instance]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_component_measurements_staff]') AND parent_object_id = OBJECT_ID(N'[quality].[component_measurements]'))
ALTER TABLE [quality].[component_measurements]  WITH CHECK ADD  CONSTRAINT [FK_component_measurements_staff] FOREIGN KEY([measured_by_staff_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_component_measurements_staff]') AND parent_object_id = OBJECT_ID(N'[quality].[component_measurements]'))
ALTER TABLE [quality].[component_measurements] CHECK CONSTRAINT [FK_component_measurements_staff]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CHK_component_measurements_type]') AND parent_object_id = OBJECT_ID(N'[quality].[component_measurements]'))
ALTER TABLE [quality].[component_measurements]  WITH CHECK ADD  CONSTRAINT [CHK_component_measurements_type] CHECK  (([measurement_type]='other' OR [measurement_type]='coating_thickness' OR [measurement_type]='hardness' OR [measurement_type]='surface_roughness' OR [measurement_type]='dimensional'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CHK_component_measurements_type]') AND parent_object_id = OBJECT_ID(N'[quality].[component_measurements]'))
ALTER TABLE [quality].[component_measurements] CHECK CONSTRAINT [CHK_component_measurements_type]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CHK_component_measurements_uncertainty]') AND parent_object_id = OBJECT_ID(N'[quality].[component_measurements]'))
ALTER TABLE [quality].[component_measurements]  WITH CHECK ADD  CONSTRAINT [CHK_component_measurements_uncertainty] CHECK  (([uncertainty_k2]>(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CHK_component_measurements_uncertainty]') AND parent_object_id = OBJECT_ID(N'[quality].[component_measurements]'))
ALTER TABLE [quality].[component_measurements] CHECK CONSTRAINT [CHK_component_measurements_uncertainty]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_component_measurements]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[trg_audit_quality_component_measurements] ON [quality].[component_measurements]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''quality.component_measurements'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [quality].[component_measurements] ENABLE TRIGGER [trg_audit_quality_component_measurements]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[containment_actions]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[containment_actions](
	[id] [uniqueidentifier] NOT NULL,
	[claim_id] [uniqueidentifier] NOT NULL,
	[action_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[responsible_id] [uniqueidentifier] NULL,
	[deadline] [date] NULL,
	[status] [varchar](15) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[completed_at] [datetime2](7) NULL,
	[parts_sorted] [int] NULL,
	[parts_ok] [int] NULL,
	[parts_nok] [int] NULL,
	[cost_eur] [decimal](10, 2) NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [pk_containment] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[containment_actions]') AND name = N'idx_FK_cont_claim')
CREATE NONCLUSTERED INDEX [idx_FK_cont_claim] ON [quality].[containment_actions]
(
	[claim_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[containment_actions]') AND name = N'IX_containment_actions_responsible_id_fk')
CREATE NONCLUSTERED INDEX [IX_containment_actions_responsible_id_fk] ON [quality].[containment_actions]
(
	[responsible_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__containment___id__41F98314]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[containment_actions] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__containme__statu__42EDA74D]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[containment_actions] ADD  DEFAULT ('pending') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__containme__creat__7504F125]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[containment_actions] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__containme__modif__215A0B5D]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[containment_actions] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__containme__is_de__618B35B9]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[containment_actions] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_cont_claim]') AND parent_object_id = OBJECT_ID(N'[quality].[containment_actions]'))
ALTER TABLE [quality].[containment_actions]  WITH CHECK ADD  CONSTRAINT [fk_cont_claim] FOREIGN KEY([claim_id])
REFERENCES [quality].[customer_claims] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_cont_claim]') AND parent_object_id = OBJECT_ID(N'[quality].[containment_actions]'))
ALTER TABLE [quality].[containment_actions] CHECK CONSTRAINT [fk_cont_claim]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_containment_actions_responsible_id]') AND parent_object_id = OBJECT_ID(N'[quality].[containment_actions]'))
ALTER TABLE [quality].[containment_actions]  WITH CHECK ADD  CONSTRAINT [FK_containment_actions_responsible_id] FOREIGN KEY([responsible_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_containment_actions_responsible_id]') AND parent_object_id = OBJECT_ID(N'[quality].[containment_actions]'))
ALTER TABLE [quality].[containment_actions] CHECK CONSTRAINT [FK_containment_actions_responsible_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CHK_quality_containment_actions_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[quality].[containment_actions]'))
ALTER TABLE [quality].[containment_actions]  WITH CHECK ADD  CONSTRAINT [CHK_quality_containment_actions_cost_eur_nn] CHECK  (([cost_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CHK_quality_containment_actions_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[quality].[containment_actions]'))
ALTER TABLE [quality].[containment_actions] CHECK CONSTRAINT [CHK_quality_containment_actions_cost_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_cont_status]') AND parent_object_id = OBJECT_ID(N'[quality].[containment_actions]'))
ALTER TABLE [quality].[containment_actions]  WITH CHECK ADD  CONSTRAINT [ck_cont_status] CHECK  (([status]='cancelled' OR [status]='completed' OR [status]='in_progress' OR [status]='pending'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_cont_status]') AND parent_object_id = OBJECT_ID(N'[quality].[containment_actions]'))
ALTER TABLE [quality].[containment_actions] CHECK CONSTRAINT [ck_cont_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_cont_type]') AND parent_object_id = OBJECT_ID(N'[quality].[containment_actions]'))
ALTER TABLE [quality].[containment_actions]  WITH CHECK ADD  CONSTRAINT [ck_cont_type] CHECK  (([action_type]='recall' OR [action_type]='quarantine' OR [action_type]='inspect_100pct' OR [action_type]='replace' OR [action_type]='scrap' OR [action_type]='rework' OR [action_type]='sort_customer' OR [action_type]='sort_transit' OR [action_type]='sort_warehouse'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_cont_type]') AND parent_object_id = OBJECT_ID(N'[quality].[containment_actions]'))
ALTER TABLE [quality].[containment_actions] CHECK CONSTRAINT [ck_cont_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_containment_actions_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_containment_actions_audit] ON [quality].[containment_actions]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''containment_actions'', @id, @op, SYSTEM_USER, N''quality'')
        END' 
GO
ALTER TABLE [quality].[containment_actions] ENABLE TRIGGER [tr_containment_actions_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_containment_actions_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_containment_actions_modified_at] ON [quality].[containment_actions] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[containment_actions] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [quality].[containment_actions] ENABLE TRIGGER [TR_containment_actions_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_containment_actions]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_containment_actions] ON [quality].[containment_actions]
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
                    ''quality.containment_actions'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[containment_actions] ENABLE TRIGGER [trg_audit_quality_containment_actions]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[control_measurements]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[control_measurements](
	[id] [uniqueidentifier] NOT NULL,
	[plan_item_id] [int] NOT NULL,
	[of_id] [uniqueidentifier] NULL,
	[wo_id] [uniqueidentifier] NULL,
	[document_chain_id] [uniqueidentifier] NULL,
	[stroke_number] [int] NULL,
	[sample_number] [int] NULL,
	[measured_value] [decimal](12, 4) NULL,
	[result] [varchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[visual_result] [bit] NULL,
	[visual_notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[x_bar] [decimal](12, 4) NULL,
	[r_value] [decimal](12, 4) NULL,
	[cp] [decimal](8, 4) NULL,
	[cpk] [decimal](8, 4) NULL,
	[operator_id] [uniqueidentifier] NULL,
	[measured_at] [datetime2](7) NOT NULL,
	[source] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[control_measurements]') AND name = N'idx_FK_cm_doc_chain')
CREATE NONCLUSTERED INDEX [idx_FK_cm_doc_chain] ON [quality].[control_measurements]
(
	[document_chain_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[control_measurements]') AND name = N'idx_FK_quality_control_measurements_company')
CREATE NONCLUSTERED INDEX [idx_FK_quality_control_measurements_company] ON [quality].[control_measurements]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[control_measurements]') AND name = N'IX_cm_measured_at')
CREATE NONCLUSTERED INDEX [IX_cm_measured_at] ON [quality].[control_measurements]
(
	[measured_at] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[control_measurements]') AND name = N'IX_cm_of')
CREATE NONCLUSTERED INDEX [IX_cm_of] ON [quality].[control_measurements]
(
	[of_id] ASC
)
WHERE ([of_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[control_measurements]') AND name = N'IX_cm_plan_item')
CREATE NONCLUSTERED INDEX [IX_cm_plan_item] ON [quality].[control_measurements]
(
	[plan_item_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[control_measurements]') AND name = N'IX_cm_stroke')
CREATE NONCLUSTERED INDEX [IX_cm_stroke] ON [quality].[control_measurements]
(
	[stroke_number] ASC
)
WHERE ([stroke_number] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[control_measurements]') AND name = N'IX_control_measurements_operator_id_fk')
CREATE NONCLUSTERED INDEX [IX_control_measurements_operator_id_fk] ON [quality].[control_measurements]
(
	[operator_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[control_measurements]') AND name = N'IX_control_measurements_wo_id_fk')
CREATE NONCLUSTERED INDEX [IX_control_measurements_wo_id_fk] ON [quality].[control_measurements]
(
	[wo_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__control_meas__id__21ECA635]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[control_measurements] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__control_m__measu__23D4EEA7]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[control_measurements] ADD  DEFAULT (sysutcdatetime()) FOR [measured_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__control_m__sourc__24C912E0]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[control_measurements] ADD  DEFAULT ('kiosco') FOR [source]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__control_m__is_ac__25BD3719]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[control_measurements] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__control_m__creat__75F9155E]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[control_measurements] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__control_m__modif__2FDD34DE]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[control_measurements] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__control_m__is_de__627F59F2]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[control_measurements] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_cm_doc_chain]') AND parent_object_id = OBJECT_ID(N'[quality].[control_measurements]'))
ALTER TABLE [quality].[control_measurements]  WITH CHECK ADD  CONSTRAINT [FK_cm_doc_chain] FOREIGN KEY([document_chain_id])
REFERENCES [quality].[document_chain] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_cm_doc_chain]') AND parent_object_id = OBJECT_ID(N'[quality].[control_measurements]'))
ALTER TABLE [quality].[control_measurements] CHECK CONSTRAINT [FK_cm_doc_chain]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_cm_plan_item]') AND parent_object_id = OBJECT_ID(N'[quality].[control_measurements]'))
ALTER TABLE [quality].[control_measurements]  WITH CHECK ADD  CONSTRAINT [FK_cm_plan_item] FOREIGN KEY([plan_item_id])
REFERENCES [quality].[control_plan_items] ([cpi_id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_cm_plan_item]') AND parent_object_id = OBJECT_ID(N'[quality].[control_measurements]'))
ALTER TABLE [quality].[control_measurements] CHECK CONSTRAINT [FK_cm_plan_item]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_control_measurements_of_id_to_manufacturing_orders]') AND parent_object_id = OBJECT_ID(N'[quality].[control_measurements]'))
ALTER TABLE [quality].[control_measurements]  WITH CHECK ADD  CONSTRAINT [FK_control_measurements_of_id_to_manufacturing_orders] FOREIGN KEY([of_id])
REFERENCES [maintenance].[manufacturing_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_control_measurements_of_id_to_manufacturing_orders]') AND parent_object_id = OBJECT_ID(N'[quality].[control_measurements]'))
ALTER TABLE [quality].[control_measurements] CHECK CONSTRAINT [FK_control_measurements_of_id_to_manufacturing_orders]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_control_measurements_operator_id]') AND parent_object_id = OBJECT_ID(N'[quality].[control_measurements]'))
ALTER TABLE [quality].[control_measurements]  WITH CHECK ADD  CONSTRAINT [FK_control_measurements_operator_id] FOREIGN KEY([operator_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_control_measurements_operator_id]') AND parent_object_id = OBJECT_ID(N'[quality].[control_measurements]'))
ALTER TABLE [quality].[control_measurements] CHECK CONSTRAINT [FK_control_measurements_operator_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_control_measurements_wo_id]') AND parent_object_id = OBJECT_ID(N'[quality].[control_measurements]'))
ALTER TABLE [quality].[control_measurements]  WITH CHECK ADD  CONSTRAINT [FK_control_measurements_wo_id] FOREIGN KEY([wo_id])
REFERENCES [maintenance].[work_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_control_measurements_wo_id]') AND parent_object_id = OBJECT_ID(N'[quality].[control_measurements]'))
ALTER TABLE [quality].[control_measurements] CHECK CONSTRAINT [FK_control_measurements_wo_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_control_measurements_company]') AND parent_object_id = OBJECT_ID(N'[quality].[control_measurements]'))
ALTER TABLE [quality].[control_measurements]  WITH CHECK ADD  CONSTRAINT [FK_quality_control_measurements_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_control_measurements_company]') AND parent_object_id = OBJECT_ID(N'[quality].[control_measurements]'))
ALTER TABLE [quality].[control_measurements] CHECK CONSTRAINT [FK_quality_control_measurements_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_cm_result]') AND parent_object_id = OBJECT_ID(N'[quality].[control_measurements]'))
ALTER TABLE [quality].[control_measurements]  WITH CHECK ADD  CONSTRAINT [CK_cm_result] CHECK  (([result]='WARNING' OR [result]='NOK' OR [result]='OK'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_cm_result]') AND parent_object_id = OBJECT_ID(N'[quality].[control_measurements]'))
ALTER TABLE [quality].[control_measurements] CHECK CONSTRAINT [CK_cm_result]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_cm_source]') AND parent_object_id = OBJECT_ID(N'[quality].[control_measurements]'))
ALTER TABLE [quality].[control_measurements]  WITH CHECK ADD  CONSTRAINT [CK_cm_source] CHECK  (([source]='measurelink' OR [source]='manual' OR [source]='cmm' OR [source]='kiosco'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_cm_source]') AND parent_object_id = OBJECT_ID(N'[quality].[control_measurements]'))
ALTER TABLE [quality].[control_measurements] CHECK CONSTRAINT [CK_cm_source]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_control_measurements_sample_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[quality].[control_measurements]'))
ALTER TABLE [quality].[control_measurements]  WITH CHECK ADD  CONSTRAINT [CK_control_measurements_sample_number_nonneg] CHECK  (([sample_number] IS NULL OR [sample_number]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_control_measurements_sample_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[quality].[control_measurements]'))
ALTER TABLE [quality].[control_measurements] CHECK CONSTRAINT [CK_control_measurements_sample_number_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_control_measurements_stroke_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[quality].[control_measurements]'))
ALTER TABLE [quality].[control_measurements]  WITH CHECK ADD  CONSTRAINT [CK_control_measurements_stroke_number_nonneg] CHECK  (([stroke_number] IS NULL OR [stroke_number]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_control_measurements_stroke_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[quality].[control_measurements]'))
ALTER TABLE [quality].[control_measurements] CHECK CONSTRAINT [CK_control_measurements_stroke_number_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_control_measurements_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_control_measurements_audit] ON [quality].[control_measurements] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''control_measurements'', @op, SYSTEM_USER, ''quality'';
END' 
GO
ALTER TABLE [quality].[control_measurements] ENABLE TRIGGER [tr_control_measurements_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_control_measurements_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_control_measurements_modified_at] ON [quality].[control_measurements] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[control_measurements] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [quality].[control_measurements] ENABLE TRIGGER [TR_control_measurements_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_measurements_immutable]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_measurements_immutable]
ON [quality].[control_measurements]
INSTEAD OF DELETE
AS
BEGIN
    RAISERROR(''Control measurements are immutable and cannot be deleted. Create correction records instead.'', 16, 1);
END;
' 
GO
ALTER TABLE [quality].[control_measurements] ENABLE TRIGGER [TR_measurements_immutable]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_control_measurements]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_control_measurements] ON [quality].[control_measurements]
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
                    ''quality.control_measurements'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[control_measurements] ENABLE TRIGGER [trg_audit_quality_control_measurements]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[control_plan_characteristics]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[control_plan_characteristics](
	[id] [uniqueidentifier] NOT NULL,
	[control_plan_id] [uniqueidentifier] NOT NULL,
	[char_number] [int] NOT NULL,
	[characteristic_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[characteristic_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[specification] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[tolerance] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[measurement_method] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[gauge_type] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[sample_size] [varchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[sample_frequency] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[reaction_plan] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_special_characteristic] [bit] NOT NULL,
	[sc_designation] [varchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[amfe_line_id] [uniqueidentifier] NULL,
	[created_at] [datetime2](3) NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
	[gauge_type_id] [uniqueidentifier] NULL,
	[die_component_id] [uniqueidentifier] NULL,
	[mdct_component_type_id] [int] NULL,
 CONSTRAINT [pk_cpc] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_cpc_char] UNIQUE NONCLUSTERED 
(
	[control_plan_id] ASC,
	[char_number] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[control_plan_characteristics]') AND name = N'IX_control_plan_characteristics_amfe_line_id')
CREATE NONCLUSTERED INDEX [IX_control_plan_characteristics_amfe_line_id] ON [quality].[control_plan_characteristics]
(
	[amfe_line_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[control_plan_characteristics]') AND name = N'ix_cpc_plan')
CREATE NONCLUSTERED INDEX [ix_cpc_plan] ON [quality].[control_plan_characteristics]
(
	[control_plan_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[control_plan_characteristics]') AND name = N'ix_cpc_special')
CREATE NONCLUSTERED INDEX [ix_cpc_special] ON [quality].[control_plan_characteristics]
(
	[is_special_characteristic] ASC
)
WHERE ([is_special_characteristic]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__control_plan__id__5D21AF45]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[control_plan_characteristics] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__control_p__is_sp__5E15D37E]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[control_plan_characteristics] ADD  DEFAULT ((0)) FOR [is_special_characteristic]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__control_p__creat__5F09F7B7]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[control_plan_characteristics] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__control_p__is_ac__5FFE1BF0]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[control_plan_characteristics] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__control_p__modif__0A419BDB]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[control_plan_characteristics] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__control_p__is_de__63737E2B]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[control_plan_characteristics] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_cpc_amfe_line]') AND parent_object_id = OBJECT_ID(N'[quality].[control_plan_characteristics]'))
ALTER TABLE [quality].[control_plan_characteristics]  WITH CHECK ADD  CONSTRAINT [fk_cpc_amfe_line] FOREIGN KEY([amfe_line_id])
REFERENCES [quality].[amfe_lines] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_cpc_amfe_line]') AND parent_object_id = OBJECT_ID(N'[quality].[control_plan_characteristics]'))
ALTER TABLE [quality].[control_plan_characteristics] CHECK CONSTRAINT [fk_cpc_amfe_line]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_cpc_plan]') AND parent_object_id = OBJECT_ID(N'[quality].[control_plan_characteristics]'))
ALTER TABLE [quality].[control_plan_characteristics]  WITH CHECK ADD  CONSTRAINT [fk_cpc_plan] FOREIGN KEY([control_plan_id])
REFERENCES [quality].[control_plans] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_cpc_plan]') AND parent_object_id = OBJECT_ID(N'[quality].[control_plan_characteristics]'))
ALTER TABLE [quality].[control_plan_characteristics] CHECK CONSTRAINT [fk_cpc_plan]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_control_plan_characteristics_char_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[quality].[control_plan_characteristics]'))
ALTER TABLE [quality].[control_plan_characteristics]  WITH CHECK ADD  CONSTRAINT [CK_control_plan_characteristics_char_number_nonneg] CHECK  (([char_number] IS NULL OR [char_number]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_control_plan_characteristics_char_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[quality].[control_plan_characteristics]'))
ALTER TABLE [quality].[control_plan_characteristics] CHECK CONSTRAINT [CK_control_plan_characteristics_char_number_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_cpc_type]') AND parent_object_id = OBJECT_ID(N'[quality].[control_plan_characteristics]'))
ALTER TABLE [quality].[control_plan_characteristics]  WITH CHECK ADD  CONSTRAINT [ck_cpc_type] CHECK  (([characteristic_type]='otro' OR [characteristic_type]='material' OR [characteristic_type]='funcional' OR [characteristic_type]='visual' OR [characteristic_type]='dimensional'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_cpc_type]') AND parent_object_id = OBJECT_ID(N'[quality].[control_plan_characteristics]'))
ALTER TABLE [quality].[control_plan_characteristics] CHECK CONSTRAINT [ck_cpc_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_control_plan_characteristics_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_control_plan_characteristics_audit] ON [quality].[control_plan_characteristics]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''control_plan_characteristics'', @id, @op, SYSTEM_USER, N''quality'')
        END' 
GO
ALTER TABLE [quality].[control_plan_characteristics] ENABLE TRIGGER [tr_control_plan_characteristics_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_control_plan_characteristics_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_control_plan_characteristics_modified_at] ON [quality].[control_plan_characteristics] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[control_plan_characteristics] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [quality].[control_plan_characteristics] ENABLE TRIGGER [TR_control_plan_characteristics_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_control_plan_characteristics]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_control_plan_characteristics] ON [quality].[control_plan_characteristics]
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
                    ''quality.control_plan_characteristics'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[control_plan_characteristics] ENABLE TRIGGER [trg_audit_quality_control_plan_characteristics]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[control_plan_headers]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[control_plan_headers](
	[cp_id] [int] IDENTITY(1,1) NOT NULL,
	[cp_code] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[title] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[cp_type] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[fmea_id] [int] NULL,
	[revision] [int] NOT NULL,
	[status] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[approved_by] [int] NULL,
	[approved_at] [datetime2](7) NULL,
	[created_at] [datetime2](7) NOT NULL,
	[updated_at] [datetime2](7) NOT NULL,
	[die_id] [uniqueidentifier] NULL,
	[product_id] [uniqueidentifier] NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[cp_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF, DATA_COMPRESSION = PAGE) ON [PRIMARY],
UNIQUE NONCLUSTERED 
(
	[cp_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[control_plan_headers]') AND name = N'idx_FK_cp_fmea')
CREATE NONCLUSTERED INDEX [idx_FK_cp_fmea] ON [quality].[control_plan_headers]
(
	[fmea_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[control_plan_headers]') AND name = N'idx_FK_quality_control_plan_headers_company')
CREATE NONCLUSTERED INDEX [idx_FK_quality_control_plan_headers_company] ON [quality].[control_plan_headers]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[control_plan_headers]') AND name = N'IX_control_plan_headers_die_id_fk')
CREATE NONCLUSTERED INDEX [IX_control_plan_headers_die_id_fk] ON [quality].[control_plan_headers]
(
	[die_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[control_plan_headers]') AND name = N'IX_control_plan_headers_product_id_fk')
CREATE NONCLUSTERED INDEX [IX_control_plan_headers_product_id_fk] ON [quality].[control_plan_headers]
(
	[product_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__control_p__cp_ty__1A00A053]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[control_plan_headers] ADD  DEFAULT ('PRODUCTION') FOR [cp_type]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__control_p__revis__1DD13137]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[control_plan_headers] ADD  DEFAULT ((1)) FOR [revision]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__control_p__statu__1EC55570]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[control_plan_headers] ADD  DEFAULT ('DRAFT') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__control_p__creat__20AD9DE2]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[control_plan_headers] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__control_p__updat__21A1C21B]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[control_plan_headers] ADD  DEFAULT (sysutcdatetime()) FOR [updated_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__control_p__creat__2BB6D2E8]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[control_plan_headers] ADD  DEFAULT (suser_sname()) FOR [created_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__control_p__modif__0E7C4113]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[control_plan_headers] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__control_p__modif__2D9F1B5A]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[control_plan_headers] ADD  DEFAULT (suser_sname()) FOR [modified_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__control_p__is_de__6467A264]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[control_plan_headers] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_control_plan_headers_die_id_to_dies]') AND parent_object_id = OBJECT_ID(N'[quality].[control_plan_headers]'))
ALTER TABLE [quality].[control_plan_headers]  WITH CHECK ADD  CONSTRAINT [FK_control_plan_headers_die_id_to_dies] FOREIGN KEY([die_id])
REFERENCES [engineering].[dies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_control_plan_headers_die_id_to_dies]') AND parent_object_id = OBJECT_ID(N'[quality].[control_plan_headers]'))
ALTER TABLE [quality].[control_plan_headers] CHECK CONSTRAINT [FK_control_plan_headers_die_id_to_dies]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_control_plan_headers_product_id]') AND parent_object_id = OBJECT_ID(N'[quality].[control_plan_headers]'))
ALTER TABLE [quality].[control_plan_headers]  WITH CHECK ADD  CONSTRAINT [FK_control_plan_headers_product_id] FOREIGN KEY([product_id])
REFERENCES [engineering].[products] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_control_plan_headers_product_id]') AND parent_object_id = OBJECT_ID(N'[quality].[control_plan_headers]'))
ALTER TABLE [quality].[control_plan_headers] CHECK CONSTRAINT [FK_control_plan_headers_product_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_cp_fmea]') AND parent_object_id = OBJECT_ID(N'[quality].[control_plan_headers]'))
ALTER TABLE [quality].[control_plan_headers]  WITH CHECK ADD  CONSTRAINT [FK_cp_fmea] FOREIGN KEY([fmea_id])
REFERENCES [quality].[fmea_headers] ([fmea_id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_cp_fmea]') AND parent_object_id = OBJECT_ID(N'[quality].[control_plan_headers]'))
ALTER TABLE [quality].[control_plan_headers] CHECK CONSTRAINT [FK_cp_fmea]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_control_plan_headers_company]') AND parent_object_id = OBJECT_ID(N'[quality].[control_plan_headers]'))
ALTER TABLE [quality].[control_plan_headers]  WITH CHECK ADD  CONSTRAINT [FK_quality_control_plan_headers_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_control_plan_headers_company]') AND parent_object_id = OBJECT_ID(N'[quality].[control_plan_headers]'))
ALTER TABLE [quality].[control_plan_headers] CHECK CONSTRAINT [FK_quality_control_plan_headers_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK__control_p__cp_ty__1AF4C48C]') AND parent_object_id = OBJECT_ID(N'[quality].[control_plan_headers]'))
ALTER TABLE [quality].[control_plan_headers]  WITH CHECK ADD CHECK  (([cp_type]='PRODUCTION' OR [cp_type]='PRE_LAUNCH' OR [cp_type]='PROTOTYPE'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK__control_p__statu__1FB979A9]') AND parent_object_id = OBJECT_ID(N'[quality].[control_plan_headers]'))
ALTER TABLE [quality].[control_plan_headers]  WITH CHECK ADD CHECK  (([status]='SUPERSEDED' OR [status]='APPROVED' OR [status]='REVIEW' OR [status]='DRAFT'))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_control_plan_headers_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_control_plan_headers_audit] ON [quality].[control_plan_headers] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''control_plan_headers'', @op, SYSTEM_USER, ''quality'';
END' 
GO
ALTER TABLE [quality].[control_plan_headers] ENABLE TRIGGER [tr_control_plan_headers_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_control_plan_headers_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_control_plan_headers_modified_at] ON [quality].[control_plan_headers] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[control_plan_headers] t
        INNER JOIN inserted i ON i.[cp_id] = t.[cp_id];
    END
END' 
GO
ALTER TABLE [quality].[control_plan_headers] ENABLE TRIGGER [TR_control_plan_headers_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_control_plan_headers]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_control_plan_headers] ON [quality].[control_plan_headers]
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
                    ''quality.control_plan_headers'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[control_plan_headers] ENABLE TRIGGER [trg_audit_quality_control_plan_headers]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_control_plan_headers_updated_at]'))
EXEC dbo.sp_executesql @statement = N'
-- M-01 fix: Recreate triggers with correct PK column names

-- quality.control_plan_headers (cp_id)
CREATE   TRIGGER [quality].[trg_control_plan_headers_updated_at]
ON [quality].[control_plan_headers] AFTER UPDATE AS
BEGIN SET NOCOUNT ON;
    UPDATE t SET t.updated_at = SYSDATETIME()
    FROM quality.control_plan_headers t INNER JOIN inserted i ON t.cp_id = i.cp_id;
END;
' 
GO
ALTER TABLE [quality].[control_plan_headers] ENABLE TRIGGER [trg_control_plan_headers_updated_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[control_plan_items]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[control_plan_items](
	[cpi_id] [int] IDENTITY(1,1) NOT NULL,
	[cp_id] [int] NOT NULL,
	[item_number] [int] NOT NULL,
	[operation_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[characteristic] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[char_type] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[specification] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[tolerance] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[measurement_method] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[sample_size] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[sample_frequency] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[control_method] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[reaction_plan] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[fmea_item_id] [int] NULL,
	[spc_chart_id] [int] NULL,
	[is_critical] [bit] NOT NULL,
	[is_significant] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[cpi_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF, DATA_COMPRESSION = ROW) ON [PRIMARY]
) ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[control_plan_items]') AND name = N'idx_FK__control_p__fmea___275A9B71')
CREATE NONCLUSTERED INDEX [idx_FK__control_p__fmea___275A9B71] ON [quality].[control_plan_items]
(
	[fmea_item_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[control_plan_items]') AND name = N'idx_FK_cpi_spc_chart')
CREATE NONCLUSTERED INDEX [idx_FK_cpi_spc_chart] ON [quality].[control_plan_items]
(
	[spc_chart_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[control_plan_items]') AND name = N'IX_cpi_cp')
CREATE NONCLUSTERED INDEX [IX_cpi_cp] ON [quality].[control_plan_items]
(
	[cp_id] ASC,
	[item_number] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__control_p__char___257252FF]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[control_plan_items] ADD  DEFAULT ('VARIABLE') FOR [char_type]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__control_p__is_cr__284EBFAA]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[control_plan_items] ADD  DEFAULT ((0)) FOR [is_critical]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__control_p__is_si__2942E3E3]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[control_plan_items] ADD  DEFAULT ((0)) FOR [is_significant]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__control_p__creat__2A37081C]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[control_plan_items] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__control_p__modif__3B4EE78A]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[control_plan_items] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__control_p__is_de__655BC69D]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[control_plan_items] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK__control_p__fmea___275A9B71]') AND parent_object_id = OBJECT_ID(N'[quality].[control_plan_items]'))
ALTER TABLE [quality].[control_plan_items]  WITH CHECK ADD FOREIGN KEY([fmea_item_id])
REFERENCES [quality].[fmea_items] ([item_id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_cpi_cp]') AND parent_object_id = OBJECT_ID(N'[quality].[control_plan_items]'))
ALTER TABLE [quality].[control_plan_items]  WITH CHECK ADD  CONSTRAINT [FK_cpi_cp] FOREIGN KEY([cp_id])
REFERENCES [quality].[control_plan_headers] ([cp_id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_cpi_cp]') AND parent_object_id = OBJECT_ID(N'[quality].[control_plan_items]'))
ALTER TABLE [quality].[control_plan_items] CHECK CONSTRAINT [FK_cpi_cp]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_cpi_spc_chart]') AND parent_object_id = OBJECT_ID(N'[quality].[control_plan_items]'))
ALTER TABLE [quality].[control_plan_items]  WITH CHECK ADD  CONSTRAINT [FK_cpi_spc_chart] FOREIGN KEY([spc_chart_id])
REFERENCES [quality].[spc_charts] ([chart_id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_cpi_spc_chart]') AND parent_object_id = OBJECT_ID(N'[quality].[control_plan_items]'))
ALTER TABLE [quality].[control_plan_items] CHECK CONSTRAINT [FK_cpi_spc_chart]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK__control_p__char___26667738]') AND parent_object_id = OBJECT_ID(N'[quality].[control_plan_items]'))
ALTER TABLE [quality].[control_plan_items]  WITH CHECK ADD CHECK  (([char_type]='VISUAL' OR [char_type]='ATTRIBUTE' OR [char_type]='VARIABLE'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_control_plan_items_item_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[quality].[control_plan_items]'))
ALTER TABLE [quality].[control_plan_items]  WITH CHECK ADD  CONSTRAINT [CK_control_plan_items_item_number_nonneg] CHECK  (([item_number] IS NULL OR [item_number]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_control_plan_items_item_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[quality].[control_plan_items]'))
ALTER TABLE [quality].[control_plan_items] CHECK CONSTRAINT [CK_control_plan_items_item_number_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_cp_items_sample]') AND parent_object_id = OBJECT_ID(N'[quality].[control_plan_items]'))
ALTER TABLE [quality].[control_plan_items]  WITH CHECK ADD  CONSTRAINT [CK_cp_items_sample] CHECK  (([sample_size]>(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_cp_items_sample]') AND parent_object_id = OBJECT_ID(N'[quality].[control_plan_items]'))
ALTER TABLE [quality].[control_plan_items] CHECK CONSTRAINT [CK_cp_items_sample]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_control_plan_items_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_control_plan_items_audit] ON [quality].[control_plan_items] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''control_plan_items'', @op, SYSTEM_USER, ''quality'';
END' 
GO
ALTER TABLE [quality].[control_plan_items] ENABLE TRIGGER [tr_control_plan_items_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_control_plan_items_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_control_plan_items_modified_at] ON [quality].[control_plan_items] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[control_plan_items] t
        INNER JOIN inserted i ON i.[cpi_id] = t.[cpi_id];
    END
END' 
GO
ALTER TABLE [quality].[control_plan_items] ENABLE TRIGGER [TR_control_plan_items_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_control_plan_items]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_control_plan_items] ON [quality].[control_plan_items]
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
                    ''quality.control_plan_items'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[control_plan_items] ENABLE TRIGGER [trg_audit_quality_control_plan_items]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[control_plans]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[control_plans](
	[id] [uniqueidentifier] NOT NULL,
	[plan_code] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[plan_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[title] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[revision] [int] NOT NULL,
	[product_id] [uniqueidentifier] NULL,
	[die_id] [uniqueidentifier] NULL,
	[amfe_id] [uniqueidentifier] NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[approved_by] [uniqueidentifier] NULL,
	[approved_at] [datetime2](3) NULL,
	[customer_approved] [bit] NOT NULL,
	[customer_approved_date] [date] NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [uniqueidentifier] NOT NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[modified_by] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
	[initial_series_count] [int] NOT NULL,
	[requires_supervisor_approval] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [pk_control_plans] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_cp_code_rev] UNIQUE NONCLUSTERED 
(
	[plan_code] ASC,
	[revision] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[control_plans]') AND name = N'IX_control_plans_amfe_id')
CREATE NONCLUSTERED INDEX [IX_control_plans_amfe_id] ON [quality].[control_plans]
(
	[amfe_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[control_plans]') AND name = N'IX_control_plans_approved_by')
CREATE NONCLUSTERED INDEX [IX_control_plans_approved_by] ON [quality].[control_plans]
(
	[approved_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[control_plans]') AND name = N'IX_control_plans_company_id')
CREATE NONCLUSTERED INDEX [IX_control_plans_company_id] ON [quality].[control_plans]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[control_plans]') AND name = N'IX_control_plans_created_by')
CREATE NONCLUSTERED INDEX [IX_control_plans_created_by] ON [quality].[control_plans]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[control_plans]') AND name = N'ix_cp_die')
CREATE NONCLUSTERED INDEX [ix_cp_die] ON [quality].[control_plans]
(
	[die_id] ASC
)
WHERE ([die_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[control_plans]') AND name = N'ix_cp_product')
CREATE NONCLUSTERED INDEX [ix_cp_product] ON [quality].[control_plans]
(
	[product_id] ASC
)
WHERE ([product_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__control_plan__id__4BF72343]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[control_plans] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__control_p__revis__4CEB477C]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[control_plans] ADD  DEFAULT ((1)) FOR [revision]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__control_p__statu__4DDF6BB5]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[control_plans] ADD  DEFAULT ('borrador') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__control_p__custo__4ED38FEE]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[control_plans] ADD  DEFAULT ((0)) FOR [customer_approved]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__control_p__creat__4FC7B427]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[control_plans] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__control_p__modif__50BBD860]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[control_plans] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__control_p__is_ac__51AFFC99]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[control_plans] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__control_p__initi__1E1C1551]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[control_plans] ADD  DEFAULT ((5)) FOR [initial_series_count]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__control_p__requi__1F10398A]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[control_plans] ADD  DEFAULT ((1)) FOR [requires_supervisor_approval]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__control_p__is_de__664FEAD6]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[control_plans] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_cp_amfe]') AND parent_object_id = OBJECT_ID(N'[quality].[control_plans]'))
ALTER TABLE [quality].[control_plans]  WITH CHECK ADD  CONSTRAINT [fk_cp_amfe] FOREIGN KEY([amfe_id])
REFERENCES [quality].[amfe_documents] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_cp_amfe]') AND parent_object_id = OBJECT_ID(N'[quality].[control_plans]'))
ALTER TABLE [quality].[control_plans] CHECK CONSTRAINT [fk_cp_amfe]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_cp_approved]') AND parent_object_id = OBJECT_ID(N'[quality].[control_plans]'))
ALTER TABLE [quality].[control_plans]  WITH CHECK ADD  CONSTRAINT [fk_cp_approved] FOREIGN KEY([approved_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_cp_approved]') AND parent_object_id = OBJECT_ID(N'[quality].[control_plans]'))
ALTER TABLE [quality].[control_plans] CHECK CONSTRAINT [fk_cp_approved]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_cp_created]') AND parent_object_id = OBJECT_ID(N'[quality].[control_plans]'))
ALTER TABLE [quality].[control_plans]  WITH CHECK ADD  CONSTRAINT [fk_cp_created] FOREIGN KEY([created_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_cp_created]') AND parent_object_id = OBJECT_ID(N'[quality].[control_plans]'))
ALTER TABLE [quality].[control_plans] CHECK CONSTRAINT [fk_cp_created]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_cp_die]') AND parent_object_id = OBJECT_ID(N'[quality].[control_plans]'))
ALTER TABLE [quality].[control_plans]  WITH CHECK ADD  CONSTRAINT [fk_cp_die] FOREIGN KEY([die_id])
REFERENCES [engineering].[dies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_cp_die]') AND parent_object_id = OBJECT_ID(N'[quality].[control_plans]'))
ALTER TABLE [quality].[control_plans] CHECK CONSTRAINT [fk_cp_die]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_cp_product]') AND parent_object_id = OBJECT_ID(N'[quality].[control_plans]'))
ALTER TABLE [quality].[control_plans]  WITH CHECK ADD  CONSTRAINT [fk_cp_product] FOREIGN KEY([product_id])
REFERENCES [engineering].[products] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_cp_product]') AND parent_object_id = OBJECT_ID(N'[quality].[control_plans]'))
ALTER TABLE [quality].[control_plans] CHECK CONSTRAINT [fk_cp_product]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_control_plans_company]') AND parent_object_id = OBJECT_ID(N'[quality].[control_plans]'))
ALTER TABLE [quality].[control_plans]  WITH CHECK ADD  CONSTRAINT [FK_quality_control_plans_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_control_plans_company]') AND parent_object_id = OBJECT_ID(N'[quality].[control_plans]'))
ALTER TABLE [quality].[control_plans] CHECK CONSTRAINT [FK_quality_control_plans_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_control_plans_initial_series_count_nonneg]') AND parent_object_id = OBJECT_ID(N'[quality].[control_plans]'))
ALTER TABLE [quality].[control_plans]  WITH CHECK ADD  CONSTRAINT [CK_control_plans_initial_series_count_nonneg] CHECK  (([initial_series_count] IS NULL OR [initial_series_count]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_control_plans_initial_series_count_nonneg]') AND parent_object_id = OBJECT_ID(N'[quality].[control_plans]'))
ALTER TABLE [quality].[control_plans] CHECK CONSTRAINT [CK_control_plans_initial_series_count_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_cp_status]') AND parent_object_id = OBJECT_ID(N'[quality].[control_plans]'))
ALTER TABLE [quality].[control_plans]  WITH CHECK ADD  CONSTRAINT [ck_cp_status] CHECK  (([status]='obsoleto' OR [status]='aprobado' OR [status]='en_revision' OR [status]='borrador'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_cp_status]') AND parent_object_id = OBJECT_ID(N'[quality].[control_plans]'))
ALTER TABLE [quality].[control_plans] CHECK CONSTRAINT [ck_cp_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_cp_type]') AND parent_object_id = OBJECT_ID(N'[quality].[control_plans]'))
ALTER TABLE [quality].[control_plans]  WITH CHECK ADD  CONSTRAINT [ck_cp_type] CHECK  (([plan_type]='produccion' OR [plan_type]='pre_serie' OR [plan_type]='prototipo'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_cp_type]') AND parent_object_id = OBJECT_ID(N'[quality].[control_plans]'))
ALTER TABLE [quality].[control_plans] CHECK CONSTRAINT [ck_cp_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_control_plans_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_control_plans_audit] ON [quality].[control_plans]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''control_plans'', @id, @op, SYSTEM_USER, N''quality'')
        END' 
GO
ALTER TABLE [quality].[control_plans] ENABLE TRIGGER [tr_control_plans_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_control_plans_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_control_plans_modified_at] ON [quality].[control_plans] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[control_plans] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [quality].[control_plans] ENABLE TRIGGER [TR_control_plans_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_control_plans]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_control_plans] ON [quality].[control_plans]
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
                    ''quality.control_plans'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[control_plans] ENABLE TRIGGER [trg_audit_quality_control_plans]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[corrective_actions]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[corrective_actions](
	[capa_id] [int] IDENTITY(1,1) NOT NULL,
	[capa_code] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[capa_type] [nvarchar](15) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[title] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[source_type] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[source_id] [int] NULL,
	[fmea_item_id] [int] NULL,
	[root_cause] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[action_plan] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[target_date] [date] NOT NULL,
	[completed_date] [date] NULL,
	[effectiveness_check] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[effectiveness_date] [date] NULL,
	[is_effective] [bit] NULL,
	[status] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[created_by] [int] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[updated_at] [datetime2](7) NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[responsible_id] [uniqueidentifier] NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[capa_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF, DATA_COMPRESSION = ROW) ON [PRIMARY],
UNIQUE NONCLUSTERED 
(
	[capa_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[corrective_actions]') AND name = N'idx_FK__correctiv__fmea___5244F976')
CREATE NONCLUSTERED INDEX [idx_FK__correctiv__fmea___5244F976] ON [quality].[corrective_actions]
(
	[fmea_item_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[corrective_actions]') AND name = N'idx_FK_quality_corrective_actions_company')
CREATE NONCLUSTERED INDEX [idx_FK_quality_corrective_actions_company] ON [quality].[corrective_actions]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[corrective_actions]') AND name = N'IX_capa_status')
CREATE NONCLUSTERED INDEX [IX_capa_status] ON [quality].[corrective_actions]
(
	[status] ASC,
	[target_date] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[corrective_actions]') AND name = N'IX_corrective_actions_responsible_id_fk')
CREATE NONCLUSTERED INDEX [IX_corrective_actions_responsible_id_fk] ON [quality].[corrective_actions]
(
	[responsible_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__correctiv__sourc__505CB104]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[corrective_actions] ADD  DEFAULT ('8D') FOR [source_type]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__correctiv__statu__53391DAF]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[corrective_actions] ADD  DEFAULT ('OPEN') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__correctiv__creat__56158A5A]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[corrective_actions] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__correctiv__updat__5709AE93]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[corrective_actions] ADD  DEFAULT (sysutcdatetime()) FOR [updated_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__correctiv__modif__56C1F7D5]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[corrective_actions] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__correctiv__is_de__67440F0F]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[corrective_actions] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK__correctiv__fmea___5244F976]') AND parent_object_id = OBJECT_ID(N'[quality].[corrective_actions]'))
ALTER TABLE [quality].[corrective_actions]  WITH CHECK ADD FOREIGN KEY([fmea_item_id])
REFERENCES [quality].[fmea_items] ([item_id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_corrective_actions_responsible_id]') AND parent_object_id = OBJECT_ID(N'[quality].[corrective_actions]'))
ALTER TABLE [quality].[corrective_actions]  WITH CHECK ADD  CONSTRAINT [FK_corrective_actions_responsible_id] FOREIGN KEY([responsible_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_corrective_actions_responsible_id]') AND parent_object_id = OBJECT_ID(N'[quality].[corrective_actions]'))
ALTER TABLE [quality].[corrective_actions] CHECK CONSTRAINT [FK_corrective_actions_responsible_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_corrective_actions_company]') AND parent_object_id = OBJECT_ID(N'[quality].[corrective_actions]'))
ALTER TABLE [quality].[corrective_actions]  WITH CHECK ADD  CONSTRAINT [FK_quality_corrective_actions_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_corrective_actions_company]') AND parent_object_id = OBJECT_ID(N'[quality].[corrective_actions]'))
ALTER TABLE [quality].[corrective_actions] CHECK CONSTRAINT [FK_quality_corrective_actions_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK__correctiv__capa___4F688CCB]') AND parent_object_id = OBJECT_ID(N'[quality].[corrective_actions]'))
ALTER TABLE [quality].[corrective_actions]  WITH CHECK ADD CHECK  (([capa_type]='PREVENTIVE' OR [capa_type]='CORRECTIVE'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK__correctiv__sourc__5150D53D]') AND parent_object_id = OBJECT_ID(N'[quality].[corrective_actions]'))
ALTER TABLE [quality].[corrective_actions]  WITH CHECK ADD CHECK  (([source_type]='OTHER' OR [source_type]='CUSTOMER' OR [source_type]='FMEA' OR [source_type]='SPC' OR [source_type]='AUDIT' OR [source_type]='NCR' OR [source_type]='8D'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK__correctiv__statu__542D41E8]') AND parent_object_id = OBJECT_ID(N'[quality].[corrective_actions]'))
ALTER TABLE [quality].[corrective_actions]  WITH CHECK ADD CHECK  (([status]='CANCELLED' OR [status]='CLOSED' OR [status]='VERIFIED' OR [status]='IMPLEMENTED' OR [status]='IN_PROGRESS' OR [status]='OPEN'))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_corrective_actions_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_corrective_actions_audit] ON [quality].[corrective_actions]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = (SELECT TOP 1 capa_id FROM inserted UNION ALL SELECT TOP 1 capa_id FROM deleted)
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''corrective_actions'', ISNULL(@id, 0), @op, SYSTEM_USER, N''quality'')
        END' 
GO
ALTER TABLE [quality].[corrective_actions] ENABLE TRIGGER [tr_corrective_actions_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_corrective_actions_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_corrective_actions_modified_at] ON [quality].[corrective_actions] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[corrective_actions] t
        INNER JOIN inserted i ON i.[capa_id] = t.[capa_id];
    END
END' 
GO
ALTER TABLE [quality].[corrective_actions] ENABLE TRIGGER [TR_corrective_actions_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_corrective_actions]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_corrective_actions] ON [quality].[corrective_actions]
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
                    ''quality.corrective_actions'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[corrective_actions] ENABLE TRIGGER [trg_audit_quality_corrective_actions]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_corrective_actions_updated_at]'))
EXEC dbo.sp_executesql @statement = N'
-- quality.corrective_actions (capa_id)
CREATE   TRIGGER [quality].[trg_corrective_actions_updated_at]
ON [quality].[corrective_actions] AFTER UPDATE AS
BEGIN SET NOCOUNT ON;
    UPDATE t SET t.updated_at = SYSDATETIME()
    FROM quality.corrective_actions t INNER JOIN inserted i ON t.capa_id = i.capa_id;
END;
' 
GO
ALTER TABLE [quality].[corrective_actions] ENABLE TRIGGER [trg_corrective_actions_updated_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[critical_characteristics]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[critical_characteristics](
	[id] [uniqueidentifier] NOT NULL,
	[project_id] [uniqueidentifier] NOT NULL,
	[product_id] [uniqueidentifier] NULL,
	[die_id] [uniqueidentifier] NULL,
	[char_code] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[char_name] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[char_type] [varchar](15) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[classification] [varchar](5) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[nominal_value] [decimal](10, 4) NULL,
	[tolerance_upper] [decimal](10, 4) NULL,
	[tolerance_lower] [decimal](10, 4) NULL,
	[unit_of_measure] [nvarchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[measurement_method] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[measurement_frequency] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[control_plan_ref] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[station_number] [int] NULL,
	[reaction_plan] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [pk_critical_chars] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[critical_characteristics]') AND name = N'idx_FK_cc_project')
CREATE NONCLUSTERED INDEX [idx_FK_cc_project] ON [quality].[critical_characteristics]
(
	[project_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[critical_characteristics]') AND name = N'IX_critical_characteristics_die_id_fk')
CREATE NONCLUSTERED INDEX [IX_critical_characteristics_die_id_fk] ON [quality].[critical_characteristics]
(
	[die_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[critical_characteristics]') AND name = N'IX_critical_characteristics_product_id_fk')
CREATE NONCLUSTERED INDEX [IX_critical_characteristics_product_id_fk] ON [quality].[critical_characteristics]
(
	[product_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__critical_cha__id__2EE6AEA0]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[critical_characteristics] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__critical___creat__2FDAD2D9]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[critical_characteristics] ADD  DEFAULT (getutcdate()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__critical___modif__58DF4A71]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[critical_characteristics] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__critical___is_de__68383348]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[critical_characteristics] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_cc_project]') AND parent_object_id = OBJECT_ID(N'[quality].[critical_characteristics]'))
ALTER TABLE [quality].[critical_characteristics]  WITH CHECK ADD  CONSTRAINT [fk_cc_project] FOREIGN KEY([project_id])
REFERENCES [commercial].[projects] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_cc_project]') AND parent_object_id = OBJECT_ID(N'[quality].[critical_characteristics]'))
ALTER TABLE [quality].[critical_characteristics] CHECK CONSTRAINT [fk_cc_project]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_critical_characteristics_die_id_to_dies]') AND parent_object_id = OBJECT_ID(N'[quality].[critical_characteristics]'))
ALTER TABLE [quality].[critical_characteristics]  WITH CHECK ADD  CONSTRAINT [FK_critical_characteristics_die_id_to_dies] FOREIGN KEY([die_id])
REFERENCES [engineering].[dies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_critical_characteristics_die_id_to_dies]') AND parent_object_id = OBJECT_ID(N'[quality].[critical_characteristics]'))
ALTER TABLE [quality].[critical_characteristics] CHECK CONSTRAINT [FK_critical_characteristics_die_id_to_dies]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_critical_characteristics_product_id]') AND parent_object_id = OBJECT_ID(N'[quality].[critical_characteristics]'))
ALTER TABLE [quality].[critical_characteristics]  WITH CHECK ADD  CONSTRAINT [FK_critical_characteristics_product_id] FOREIGN KEY([product_id])
REFERENCES [engineering].[products] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_critical_characteristics_product_id]') AND parent_object_id = OBJECT_ID(N'[quality].[critical_characteristics]'))
ALTER TABLE [quality].[critical_characteristics] CHECK CONSTRAINT [FK_critical_characteristics_product_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_cc_class]') AND parent_object_id = OBJECT_ID(N'[quality].[critical_characteristics]'))
ALTER TABLE [quality].[critical_characteristics]  WITH CHECK ADD  CONSTRAINT [ck_cc_class] CHECK  (([classification]='HC' OR [classification]='F' OR [classification]='S' OR [classification]='SC' OR [classification]='CC'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_cc_class]') AND parent_object_id = OBJECT_ID(N'[quality].[critical_characteristics]'))
ALTER TABLE [quality].[critical_characteristics] CHECK CONSTRAINT [ck_cc_class]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_cc_type]') AND parent_object_id = OBJECT_ID(N'[quality].[critical_characteristics]'))
ALTER TABLE [quality].[critical_characteristics]  WITH CHECK ADD  CONSTRAINT [ck_cc_type] CHECK  (([char_type]='visual' OR [char_type]='functional' OR [char_type]='material' OR [char_type]='surface' OR [char_type]='geometric' OR [char_type]='dimensional'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_cc_type]') AND parent_object_id = OBJECT_ID(N'[quality].[critical_characteristics]'))
ALTER TABLE [quality].[critical_characteristics] CHECK CONSTRAINT [ck_cc_type]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_critical_characteristics_station_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[quality].[critical_characteristics]'))
ALTER TABLE [quality].[critical_characteristics]  WITH CHECK ADD  CONSTRAINT [CK_critical_characteristics_station_number_nonneg] CHECK  (([station_number] IS NULL OR [station_number]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_critical_characteristics_station_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[quality].[critical_characteristics]'))
ALTER TABLE [quality].[critical_characteristics] CHECK CONSTRAINT [CK_critical_characteristics_station_number_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_critical_characteristics_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_critical_characteristics_audit] ON [quality].[critical_characteristics]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''critical_characteristics'', @id, @op, SYSTEM_USER, N''quality'')
        END' 
GO
ALTER TABLE [quality].[critical_characteristics] ENABLE TRIGGER [tr_critical_characteristics_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_critical_characteristics_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_critical_characteristics_modified_at] ON [quality].[critical_characteristics] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[critical_characteristics] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [quality].[critical_characteristics] ENABLE TRIGGER [TR_critical_characteristics_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_critical_characteristics]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_critical_characteristics] ON [quality].[critical_characteristics]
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
                    ''quality.critical_characteristics'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[critical_characteristics] ENABLE TRIGGER [trg_audit_quality_critical_characteristics]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[customer_claims]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[customer_claims](
	[id] [uniqueidentifier] NOT NULL,
	[claim_number]  AS ('CLM-'+right('000000'+CONVERT([varchar](6),[claim_seq]),(6))) PERSISTED,
	[claim_seq] [int] IDENTITY(1,1) NOT NULL,
	[project_id] [uniqueidentifier] NULL,
	[customer_id] [uniqueidentifier] NOT NULL,
	[product_id] [uniqueidentifier] NULL,
	[die_id] [uniqueidentifier] NULL,
	[claim_date] [date] NOT NULL,
	[claim_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[severity] [varchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[parts_affected] [int] NULL,
	[parts_in_stock] [int] NULL,
	[parts_in_transit] [int] NULL,
	[customer_line_stop] [bit] NOT NULL,
	[financial_impact_eur] [decimal](12, 2) NULL,
	[root_cause] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[corrective_action] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[preventive_action] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[closed_at] [datetime2](7) NULL,
	[closed_by] [uniqueidentifier] NULL,
	[response_deadline] [date] NULL,
	[days_open]  AS (datediff(day,[claim_date],isnull(CONVERT([date],[closed_at]),CONVERT([date],getutcdate())))),
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
	[ai_model_hash] [nvarchar](64) COLLATE Modern_Spanish_CI_AS NULL,
	[ai_prediction_id] [uniqueidentifier] NULL,
 CONSTRAINT [pk_customer_claims] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[customer_claims]') AND name = N'idx_FK_quality_customer_claims_company')
CREATE NONCLUSTERED INDEX [idx_FK_quality_customer_claims_company] ON [quality].[customer_claims]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[customer_claims]') AND name = N'ix_claims_customer')
CREATE NONCLUSTERED INDEX [ix_claims_customer] ON [quality].[customer_claims]
(
	[customer_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[customer_claims]') AND name = N'ix_claims_status')
CREATE NONCLUSTERED INDEX [ix_claims_status] ON [quality].[customer_claims]
(
	[status] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[customer_claims]') AND name = N'IX_customer_claims_closed_by_fk')
CREATE NONCLUSTERED INDEX [IX_customer_claims_closed_by_fk] ON [quality].[customer_claims]
(
	[closed_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[customer_claims]') AND name = N'IX_customer_claims_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_customer_claims_created_by_fk] ON [quality].[customer_claims]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[customer_claims]') AND name = N'IX_customer_claims_die_id_fk')
CREATE NONCLUSTERED INDEX [IX_customer_claims_die_id_fk] ON [quality].[customer_claims]
(
	[die_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[customer_claims]') AND name = N'IX_customer_claims_product_id_fk')
CREATE NONCLUSTERED INDEX [IX_customer_claims_product_id_fk] ON [quality].[customer_claims]
(
	[product_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[customer_claims]') AND name = N'IX_customer_claims_project_id_fk')
CREATE NONCLUSTERED INDEX [IX_customer_claims_project_id_fk] ON [quality].[customer_claims]
(
	[project_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__customer_cla__id__3593AC2F]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[customer_claims] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__customer___claim__3687D068]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[customer_claims] ADD  DEFAULT (CONVERT([date],getutcdate())) FOR [claim_date]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__customer___sever__377BF4A1]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[customer_claims] ADD  DEFAULT ('minor') FOR [severity]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__customer___statu__387018DA]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[customer_claims] ADD  DEFAULT ('received') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__customer___custo__39643D13]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[customer_claims] ADD  DEFAULT ((0)) FOR [customer_line_stop]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__customer___creat__3A58614C]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[customer_claims] ADD  DEFAULT (getutcdate()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__customer___is_ac__3B4C8585]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[customer_claims] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__customer___modif__6FC2AFC9]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[customer_claims] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__customer___is_de__692C5781]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[customer_claims] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_cc_customer]') AND parent_object_id = OBJECT_ID(N'[quality].[customer_claims]'))
ALTER TABLE [quality].[customer_claims]  WITH CHECK ADD  CONSTRAINT [fk_cc_customer] FOREIGN KEY([customer_id])
REFERENCES [engineering].[customers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_cc_customer]') AND parent_object_id = OBJECT_ID(N'[quality].[customer_claims]'))
ALTER TABLE [quality].[customer_claims] CHECK CONSTRAINT [fk_cc_customer]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_customer_claims_closed_by]') AND parent_object_id = OBJECT_ID(N'[quality].[customer_claims]'))
ALTER TABLE [quality].[customer_claims]  WITH CHECK ADD  CONSTRAINT [FK_customer_claims_closed_by] FOREIGN KEY([closed_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_customer_claims_closed_by]') AND parent_object_id = OBJECT_ID(N'[quality].[customer_claims]'))
ALTER TABLE [quality].[customer_claims] CHECK CONSTRAINT [FK_customer_claims_closed_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_customer_claims_created_by]') AND parent_object_id = OBJECT_ID(N'[quality].[customer_claims]'))
ALTER TABLE [quality].[customer_claims]  WITH CHECK ADD  CONSTRAINT [FK_customer_claims_created_by] FOREIGN KEY([created_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_customer_claims_created_by]') AND parent_object_id = OBJECT_ID(N'[quality].[customer_claims]'))
ALTER TABLE [quality].[customer_claims] CHECK CONSTRAINT [FK_customer_claims_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_customer_claims_die_id_to_dies]') AND parent_object_id = OBJECT_ID(N'[quality].[customer_claims]'))
ALTER TABLE [quality].[customer_claims]  WITH CHECK ADD  CONSTRAINT [FK_customer_claims_die_id_to_dies] FOREIGN KEY([die_id])
REFERENCES [engineering].[dies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_customer_claims_die_id_to_dies]') AND parent_object_id = OBJECT_ID(N'[quality].[customer_claims]'))
ALTER TABLE [quality].[customer_claims] CHECK CONSTRAINT [FK_customer_claims_die_id_to_dies]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_customer_claims_product_id]') AND parent_object_id = OBJECT_ID(N'[quality].[customer_claims]'))
ALTER TABLE [quality].[customer_claims]  WITH CHECK ADD  CONSTRAINT [FK_customer_claims_product_id] FOREIGN KEY([product_id])
REFERENCES [engineering].[products] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_customer_claims_product_id]') AND parent_object_id = OBJECT_ID(N'[quality].[customer_claims]'))
ALTER TABLE [quality].[customer_claims] CHECK CONSTRAINT [FK_customer_claims_product_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_customer_claims_project_id]') AND parent_object_id = OBJECT_ID(N'[quality].[customer_claims]'))
ALTER TABLE [quality].[customer_claims]  WITH CHECK ADD  CONSTRAINT [FK_customer_claims_project_id] FOREIGN KEY([project_id])
REFERENCES [engineering].[design_projects] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_customer_claims_project_id]') AND parent_object_id = OBJECT_ID(N'[quality].[customer_claims]'))
ALTER TABLE [quality].[customer_claims] CHECK CONSTRAINT [FK_customer_claims_project_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_customer_claims_company]') AND parent_object_id = OBJECT_ID(N'[quality].[customer_claims]'))
ALTER TABLE [quality].[customer_claims]  WITH CHECK ADD  CONSTRAINT [FK_quality_customer_claims_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_customer_claims_company]') AND parent_object_id = OBJECT_ID(N'[quality].[customer_claims]'))
ALTER TABLE [quality].[customer_claims] CHECK CONSTRAINT [FK_quality_customer_claims_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_cc_claim_type]') AND parent_object_id = OBJECT_ID(N'[quality].[customer_claims]'))
ALTER TABLE [quality].[customer_claims]  WITH CHECK ADD  CONSTRAINT [ck_cc_claim_type] CHECK  (([claim_type]='documentation' OR [claim_type]='delivery' OR [claim_type]='functional' OR [claim_type]='mixed' OR [claim_type]='labeling' OR [claim_type]='packaging' OR [claim_type]='material' OR [claim_type]='surface' OR [claim_type]='dimensional'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_cc_claim_type]') AND parent_object_id = OBJECT_ID(N'[quality].[customer_claims]'))
ALTER TABLE [quality].[customer_claims] CHECK CONSTRAINT [ck_cc_claim_type]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_cc_severity]') AND parent_object_id = OBJECT_ID(N'[quality].[customer_claims]'))
ALTER TABLE [quality].[customer_claims]  WITH CHECK ADD  CONSTRAINT [ck_cc_severity] CHECK  (([severity]='critical' OR [severity]='major' OR [severity]='minor'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_cc_severity]') AND parent_object_id = OBJECT_ID(N'[quality].[customer_claims]'))
ALTER TABLE [quality].[customer_claims] CHECK CONSTRAINT [ck_cc_severity]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_cc_status]') AND parent_object_id = OBJECT_ID(N'[quality].[customer_claims]'))
ALTER TABLE [quality].[customer_claims]  WITH CHECK ADD  CONSTRAINT [ck_cc_status] CHECK  (([status]='rejected' OR [status]='closed' OR [status]='verification' OR [status]='corrective' OR [status]='containment' OR [status]='analyzing' OR [status]='received'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_cc_status]') AND parent_object_id = OBJECT_ID(N'[quality].[customer_claims]'))
ALTER TABLE [quality].[customer_claims] CHECK CONSTRAINT [ck_cc_status]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_customer_claims_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_customer_claims_audit] ON [quality].[customer_claims]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''customer_claims'', @id, @op, SYSTEM_USER, N''quality'')
        END' 
GO
ALTER TABLE [quality].[customer_claims] ENABLE TRIGGER [tr_customer_claims_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_customer_claims_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_customer_claims_modified_at] ON [quality].[customer_claims] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[customer_claims] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [quality].[customer_claims] ENABLE TRIGGER [TR_customer_claims_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_customer_claims]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_customer_claims] ON [quality].[customer_claims]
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
                    ''quality.customer_claims'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[customer_claims] ENABLE TRIGGER [trg_audit_quality_customer_claims]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[customer_satisfaction]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[customer_satisfaction](
	[id] [uniqueidentifier] NOT NULL,
	[customer_id] [uniqueidentifier] NULL,
	[customer_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[survey_date] [date] NOT NULL,
	[survey_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[overall_score] [decimal](3, 1) NOT NULL,
	[quality_score] [decimal](3, 1) NULL,
	[delivery_score] [decimal](3, 1) NULL,
	[communication_score] [decimal](3, 1) NULL,
	[flexibility_score] [decimal](3, 1) NULL,
	[nps_score] [int] NULL,
	[comments] [nvarchar](2000) COLLATE Modern_Spanish_CI_AS NULL,
	[action_required] [bit] NOT NULL,
	[action_notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[surveyed_by] [uniqueidentifier] NULL,
	[created_at] [datetime2](7) NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[customer_satisfaction]') AND name = N'idx_FK__customer___surve__78359834')
CREATE NONCLUSTERED INDEX [idx_FK__customer___surve__78359834] ON [quality].[customer_satisfaction]
(
	[surveyed_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[customer_satisfaction]') AND name = N'idx_FK_quality_customer_satisfaction_company')
CREATE NONCLUSTERED INDEX [idx_FK_quality_customer_satisfaction_company] ON [quality].[customer_satisfaction]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[customer_satisfaction]') AND name = N'ix_csat_date')
CREATE NONCLUSTERED INDEX [ix_csat_date] ON [quality].[customer_satisfaction]
(
	[survey_date] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[customer_satisfaction]') AND name = N'IX_customer_satisfaction_customer_id_fk')
CREATE NONCLUSTERED INDEX [IX_customer_satisfaction_customer_id_fk] ON [quality].[customer_satisfaction]
(
	[customer_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__customer_sat__id__6EAC2DFA]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[customer_satisfaction] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__customer___surve__6FA05233]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[customer_satisfaction] ADD  DEFAULT ('annual') FOR [survey_type]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__customer___actio__774173FB]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[customer_satisfaction] ADD  DEFAULT ((0)) FOR [action_required]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__customer___creat__7929BC6D]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[customer_satisfaction] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__customer___modif__465685E2]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[customer_satisfaction] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__customer___is_de__6A207BBA]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[customer_satisfaction] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK__customer___surve__78359834]') AND parent_object_id = OBJECT_ID(N'[quality].[customer_satisfaction]'))
ALTER TABLE [quality].[customer_satisfaction]  WITH CHECK ADD FOREIGN KEY([surveyed_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_customer_satisfaction_customer_id]') AND parent_object_id = OBJECT_ID(N'[quality].[customer_satisfaction]'))
ALTER TABLE [quality].[customer_satisfaction]  WITH CHECK ADD  CONSTRAINT [FK_customer_satisfaction_customer_id] FOREIGN KEY([customer_id])
REFERENCES [engineering].[customers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_customer_satisfaction_customer_id]') AND parent_object_id = OBJECT_ID(N'[quality].[customer_satisfaction]'))
ALTER TABLE [quality].[customer_satisfaction] CHECK CONSTRAINT [FK_customer_satisfaction_customer_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_customer_satisfaction_company]') AND parent_object_id = OBJECT_ID(N'[quality].[customer_satisfaction]'))
ALTER TABLE [quality].[customer_satisfaction]  WITH CHECK ADD  CONSTRAINT [FK_quality_customer_satisfaction_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_customer_satisfaction_company]') AND parent_object_id = OBJECT_ID(N'[quality].[customer_satisfaction]'))
ALTER TABLE [quality].[customer_satisfaction] CHECK CONSTRAINT [FK_quality_customer_satisfaction_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK__customer___commu__74650750]') AND parent_object_id = OBJECT_ID(N'[quality].[customer_satisfaction]'))
ALTER TABLE [quality].[customer_satisfaction]  WITH CHECK ADD CHECK  (([communication_score]>=(0) AND [communication_score]<=(10)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK__customer___deliv__7370E317]') AND parent_object_id = OBJECT_ID(N'[quality].[customer_satisfaction]'))
ALTER TABLE [quality].[customer_satisfaction]  WITH CHECK ADD CHECK  (([delivery_score]>=(0) AND [delivery_score]<=(10)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK__customer___flexi__75592B89]') AND parent_object_id = OBJECT_ID(N'[quality].[customer_satisfaction]'))
ALTER TABLE [quality].[customer_satisfaction]  WITH CHECK ADD CHECK  (([flexibility_score]>=(0) AND [flexibility_score]<=(10)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK__customer___nps_s__764D4FC2]') AND parent_object_id = OBJECT_ID(N'[quality].[customer_satisfaction]'))
ALTER TABLE [quality].[customer_satisfaction]  WITH CHECK ADD CHECK  (([nps_score]>=(-100) AND [nps_score]<=(100)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK__customer___overa__71889AA5]') AND parent_object_id = OBJECT_ID(N'[quality].[customer_satisfaction]'))
ALTER TABLE [quality].[customer_satisfaction]  WITH CHECK ADD CHECK  (([overall_score]>=(0) AND [overall_score]<=(10)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK__customer___quali__727CBEDE]') AND parent_object_id = OBJECT_ID(N'[quality].[customer_satisfaction]'))
ALTER TABLE [quality].[customer_satisfaction]  WITH CHECK ADD CHECK  (([quality_score]>=(0) AND [quality_score]<=(10)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK__customer___surve__7094766C]') AND parent_object_id = OBJECT_ID(N'[quality].[customer_satisfaction]'))
ALTER TABLE [quality].[customer_satisfaction]  WITH CHECK ADD CHECK  (([survey_type]='nps' OR [survey_type]='audit' OR [survey_type]='complaint_followup' OR [survey_type]='post_delivery' OR [survey_type]='annual'))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_customer_satisfaction_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_customer_satisfaction_audit] ON [quality].[customer_satisfaction]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''customer_satisfaction'', @id, @op, SYSTEM_USER, N''quality'')
        END' 
GO
ALTER TABLE [quality].[customer_satisfaction] ENABLE TRIGGER [tr_customer_satisfaction_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_customer_satisfaction_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_customer_satisfaction_modified_at] ON [quality].[customer_satisfaction] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[customer_satisfaction] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [quality].[customer_satisfaction] ENABLE TRIGGER [TR_customer_satisfaction_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_customer_satisfaction]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_customer_satisfaction] ON [quality].[customer_satisfaction]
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
                    ''quality.customer_satisfaction'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[customer_satisfaction] ENABLE TRIGGER [trg_audit_quality_customer_satisfaction]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[customer_specific_requirements]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[customer_specific_requirements](
	[id] [uniqueidentifier] NOT NULL,
	[customer_id] [uniqueidentifier] NOT NULL,
	[project_id] [uniqueidentifier] NULL,
	[requirement_code] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[category] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](1000) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[standard_reference] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[is_mandatory] [bit] NOT NULL,
	[compliance_status] [varchar](15) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[evidence_file_path] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [pk_csr] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[customer_specific_requirements]') AND name = N'idx_FK_csr_customer')
CREATE NONCLUSTERED INDEX [idx_FK_csr_customer] ON [quality].[customer_specific_requirements]
(
	[customer_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[customer_specific_requirements]') AND name = N'IX_customer_specific_requirements_project_id_fk')
CREATE NONCLUSTERED INDEX [IX_customer_specific_requirements_project_id_fk] ON [quality].[customer_specific_requirements]
(
	[project_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__customer_spe__id__2651689F]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[customer_specific_requirements] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__customer___is_ma__27458CD8]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[customer_specific_requirements] ADD  DEFAULT ((1)) FOR [is_mandatory]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__customer___compl__2839B111]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[customer_specific_requirements] ADD  DEFAULT ('pending') FOR [compliance_status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__customer___creat__292DD54A]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[customer_specific_requirements] ADD  DEFAULT (getutcdate()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__customer___modif__3F1F786E]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[customer_specific_requirements] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__customer___is_de__6B149FF3]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[customer_specific_requirements] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_csr_customer]') AND parent_object_id = OBJECT_ID(N'[quality].[customer_specific_requirements]'))
ALTER TABLE [quality].[customer_specific_requirements]  WITH CHECK ADD  CONSTRAINT [fk_csr_customer] FOREIGN KEY([customer_id])
REFERENCES [engineering].[customers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_csr_customer]') AND parent_object_id = OBJECT_ID(N'[quality].[customer_specific_requirements]'))
ALTER TABLE [quality].[customer_specific_requirements] CHECK CONSTRAINT [fk_csr_customer]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_customer_specific_requirements_project_id]') AND parent_object_id = OBJECT_ID(N'[quality].[customer_specific_requirements]'))
ALTER TABLE [quality].[customer_specific_requirements]  WITH CHECK ADD  CONSTRAINT [FK_customer_specific_requirements_project_id] FOREIGN KEY([project_id])
REFERENCES [engineering].[design_projects] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_customer_specific_requirements_project_id]') AND parent_object_id = OBJECT_ID(N'[quality].[customer_specific_requirements]'))
ALTER TABLE [quality].[customer_specific_requirements] CHECK CONSTRAINT [FK_customer_specific_requirements_project_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_csr_category]') AND parent_object_id = OBJECT_ID(N'[quality].[customer_specific_requirements]'))
ALTER TABLE [quality].[customer_specific_requirements]  WITH CHECK ADD  CONSTRAINT [ck_csr_category] CHECK  (([category]='other' OR [category]='logistics' OR [category]='environmental' OR [category]='documentation' OR [category]='testing' OR [category]='traceability' OR [category]='labeling' OR [category]='packaging' OR [category]='surface' OR [category]='material' OR [category]='dimensional'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_csr_category]') AND parent_object_id = OBJECT_ID(N'[quality].[customer_specific_requirements]'))
ALTER TABLE [quality].[customer_specific_requirements] CHECK CONSTRAINT [ck_csr_category]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_csr_compliance]') AND parent_object_id = OBJECT_ID(N'[quality].[customer_specific_requirements]'))
ALTER TABLE [quality].[customer_specific_requirements]  WITH CHECK ADD  CONSTRAINT [ck_csr_compliance] CHECK  (([compliance_status]='not_applicable' OR [compliance_status]='waived' OR [compliance_status]='non_compliant' OR [compliance_status]='compliant' OR [compliance_status]='pending'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_csr_compliance]') AND parent_object_id = OBJECT_ID(N'[quality].[customer_specific_requirements]'))
ALTER TABLE [quality].[customer_specific_requirements] CHECK CONSTRAINT [ck_csr_compliance]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_customer_specific_requirements_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_customer_specific_requirements_audit] ON [quality].[customer_specific_requirements] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''customer_specific_requirements'', @op, SYSTEM_USER, ''quality'';
END' 
GO
ALTER TABLE [quality].[customer_specific_requirements] ENABLE TRIGGER [tr_customer_specific_requirements_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_customer_specific_requirements_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_customer_specific_requirements_modified_at] ON [quality].[customer_specific_requirements] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[customer_specific_requirements] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [quality].[customer_specific_requirements] ENABLE TRIGGER [TR_customer_specific_requirements_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_customer_specific_requirements]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_customer_specific_requirements] ON [quality].[customer_specific_requirements]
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
                    ''quality.customer_specific_requirements'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[customer_specific_requirements] ENABLE TRIGGER [trg_audit_quality_customer_specific_requirements]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[die_quality_incidents]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[die_quality_incidents](
	[id] [uniqueidentifier] NOT NULL,
	[die_id] [uniqueidentifier] NOT NULL,
	[project_id] [uniqueidentifier] NULL,
	[manufacturing_order_id] [uniqueidentifier] NULL,
	[incident_code]  AS ('DQI-'+right('000000'+CONVERT([varchar](6),[incident_seq]),(6))) PERSISTED,
	[incident_seq] [int] IDENTITY(1,1) NOT NULL,
	[detected_by] [uniqueidentifier] NULL,
	[detected_at] [datetime2](7) NOT NULL,
	[detection_point] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[incident_type] [varchar](25) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[affected_station] [int] NULL,
	[affected_characteristic] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[severity] [varchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[parts_affected] [int] NULL,
	[parts_scrapped] [int] NULL,
	[production_stopped] [bit] NOT NULL,
	[stop_duration_min] [int] NULL,
	[financial_impact_eur] [decimal](10, 2) NULL,
	[root_cause_category] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[root_cause_detail] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[immediate_action] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[modification_id] [uniqueidentifier] NULL,
	[claim_id] [uniqueidentifier] NULL,
	[nc_id] [uniqueidentifier] NULL,
	[status] [varchar](15) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[closed_at] [datetime2](7) NULL,
	[closed_by] [uniqueidentifier] NULL,
	[lesson_learned] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[company_id] [uniqueidentifier] NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_demo_data] [bit] NOT NULL,
	[ai_model_hash] [nvarchar](64) COLLATE Modern_Spanish_CI_AS NULL,
	[ai_prediction_id] [uniqueidentifier] NULL,
 CONSTRAINT [pk_dqi] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[die_quality_incidents]') AND name = N'idx_FK_quality_die_quality_incidents_company')
CREATE NONCLUSTERED INDEX [idx_FK_quality_die_quality_incidents_company] ON [quality].[die_quality_incidents]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[die_quality_incidents]') AND name = N'IX_die_quality_incidents_claim_id_fk')
CREATE NONCLUSTERED INDEX [IX_die_quality_incidents_claim_id_fk] ON [quality].[die_quality_incidents]
(
	[claim_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[die_quality_incidents]') AND name = N'IX_die_quality_incidents_closed_by_fk')
CREATE NONCLUSTERED INDEX [IX_die_quality_incidents_closed_by_fk] ON [quality].[die_quality_incidents]
(
	[closed_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[die_quality_incidents]') AND name = N'IX_die_quality_incidents_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_die_quality_incidents_created_by_fk] ON [quality].[die_quality_incidents]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[die_quality_incidents]') AND name = N'IX_die_quality_incidents_manufacturing_order_id_fk')
CREATE NONCLUSTERED INDEX [IX_die_quality_incidents_manufacturing_order_id_fk] ON [quality].[die_quality_incidents]
(
	[manufacturing_order_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[die_quality_incidents]') AND name = N'IX_die_quality_incidents_modification_id_fk')
CREATE NONCLUSTERED INDEX [IX_die_quality_incidents_modification_id_fk] ON [quality].[die_quality_incidents]
(
	[modification_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[die_quality_incidents]') AND name = N'IX_die_quality_incidents_nc_id_fk')
CREATE NONCLUSTERED INDEX [IX_die_quality_incidents_nc_id_fk] ON [quality].[die_quality_incidents]
(
	[nc_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[die_quality_incidents]') AND name = N'IX_die_quality_incidents_project_id_fk')
CREATE NONCLUSTERED INDEX [IX_die_quality_incidents_project_id_fk] ON [quality].[die_quality_incidents]
(
	[project_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[die_quality_incidents]') AND name = N'ix_dqi_die')
CREATE NONCLUSTERED INDEX [ix_dqi_die] ON [quality].[die_quality_incidents]
(
	[die_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[die_quality_incidents]') AND name = N'ix_dqi_status')
CREATE NONCLUSTERED INDEX [ix_dqi_status] ON [quality].[die_quality_incidents]
(
	[status] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__die_quality___id__11E05B9E]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[die_quality_incidents] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__die_quali__detec__12D47FD7]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[die_quality_incidents] ADD  DEFAULT (getutcdate()) FOR [detected_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__die_quali__sever__13C8A410]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[die_quality_incidents] ADD  DEFAULT ('minor') FOR [severity]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__die_quali__produ__14BCC849]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[die_quality_incidents] ADD  DEFAULT ((0)) FOR [production_stopped]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__die_quali__statu__15B0EC82]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[die_quality_incidents] ADD  DEFAULT ('open') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__die_quali__creat__16A510BB]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[die_quality_incidents] ADD  DEFAULT (getutcdate()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__die_quali__modif__6E0F7181]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[die_quality_incidents] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__die_quali__modif__23218CE7]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[die_quality_incidents] ADD  DEFAULT (suser_sname()) FOR [modified_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__die_quali__is_de__6C08C42C]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[die_quality_incidents] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_die_quality_incidents_claim_id]') AND parent_object_id = OBJECT_ID(N'[quality].[die_quality_incidents]'))
ALTER TABLE [quality].[die_quality_incidents]  WITH CHECK ADD  CONSTRAINT [FK_die_quality_incidents_claim_id] FOREIGN KEY([claim_id])
REFERENCES [commercial].[client_claims] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_die_quality_incidents_claim_id]') AND parent_object_id = OBJECT_ID(N'[quality].[die_quality_incidents]'))
ALTER TABLE [quality].[die_quality_incidents] CHECK CONSTRAINT [FK_die_quality_incidents_claim_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_die_quality_incidents_closed_by]') AND parent_object_id = OBJECT_ID(N'[quality].[die_quality_incidents]'))
ALTER TABLE [quality].[die_quality_incidents]  WITH CHECK ADD  CONSTRAINT [FK_die_quality_incidents_closed_by] FOREIGN KEY([closed_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_die_quality_incidents_closed_by]') AND parent_object_id = OBJECT_ID(N'[quality].[die_quality_incidents]'))
ALTER TABLE [quality].[die_quality_incidents] CHECK CONSTRAINT [FK_die_quality_incidents_closed_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_die_quality_incidents_created_by]') AND parent_object_id = OBJECT_ID(N'[quality].[die_quality_incidents]'))
ALTER TABLE [quality].[die_quality_incidents]  WITH CHECK ADD  CONSTRAINT [FK_die_quality_incidents_created_by] FOREIGN KEY([created_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_die_quality_incidents_created_by]') AND parent_object_id = OBJECT_ID(N'[quality].[die_quality_incidents]'))
ALTER TABLE [quality].[die_quality_incidents] CHECK CONSTRAINT [FK_die_quality_incidents_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_die_quality_incidents_manufacturing_order_id_to_manufacturing_orders]') AND parent_object_id = OBJECT_ID(N'[quality].[die_quality_incidents]'))
ALTER TABLE [quality].[die_quality_incidents]  WITH CHECK ADD  CONSTRAINT [FK_die_quality_incidents_manufacturing_order_id_to_manufacturing_orders] FOREIGN KEY([manufacturing_order_id])
REFERENCES [maintenance].[manufacturing_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_die_quality_incidents_manufacturing_order_id_to_manufacturing_orders]') AND parent_object_id = OBJECT_ID(N'[quality].[die_quality_incidents]'))
ALTER TABLE [quality].[die_quality_incidents] CHECK CONSTRAINT [FK_die_quality_incidents_manufacturing_order_id_to_manufacturing_orders]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_die_quality_incidents_modification_id]') AND parent_object_id = OBJECT_ID(N'[quality].[die_quality_incidents]'))
ALTER TABLE [quality].[die_quality_incidents]  WITH CHECK ADD  CONSTRAINT [FK_die_quality_incidents_modification_id] FOREIGN KEY([modification_id])
REFERENCES [engineering].[die_modifications] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_die_quality_incidents_modification_id]') AND parent_object_id = OBJECT_ID(N'[quality].[die_quality_incidents]'))
ALTER TABLE [quality].[die_quality_incidents] CHECK CONSTRAINT [FK_die_quality_incidents_modification_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_die_quality_incidents_nc_id]') AND parent_object_id = OBJECT_ID(N'[quality].[die_quality_incidents]'))
ALTER TABLE [quality].[die_quality_incidents]  WITH CHECK ADD  CONSTRAINT [FK_die_quality_incidents_nc_id] FOREIGN KEY([nc_id])
REFERENCES [quality].[non_conformances] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_die_quality_incidents_nc_id]') AND parent_object_id = OBJECT_ID(N'[quality].[die_quality_incidents]'))
ALTER TABLE [quality].[die_quality_incidents] CHECK CONSTRAINT [FK_die_quality_incidents_nc_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_die_quality_incidents_project_id]') AND parent_object_id = OBJECT_ID(N'[quality].[die_quality_incidents]'))
ALTER TABLE [quality].[die_quality_incidents]  WITH CHECK ADD  CONSTRAINT [FK_die_quality_incidents_project_id] FOREIGN KEY([project_id])
REFERENCES [engineering].[design_projects] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_die_quality_incidents_project_id]') AND parent_object_id = OBJECT_ID(N'[quality].[die_quality_incidents]'))
ALTER TABLE [quality].[die_quality_incidents] CHECK CONSTRAINT [FK_die_quality_incidents_project_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_dqi_die]') AND parent_object_id = OBJECT_ID(N'[quality].[die_quality_incidents]'))
ALTER TABLE [quality].[die_quality_incidents]  WITH CHECK ADD  CONSTRAINT [fk_dqi_die] FOREIGN KEY([die_id])
REFERENCES [engineering].[dies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_dqi_die]') AND parent_object_id = OBJECT_ID(N'[quality].[die_quality_incidents]'))
ALTER TABLE [quality].[die_quality_incidents] CHECK CONSTRAINT [fk_dqi_die]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_die_quality_incidents_company]') AND parent_object_id = OBJECT_ID(N'[quality].[die_quality_incidents]'))
ALTER TABLE [quality].[die_quality_incidents]  WITH CHECK ADD  CONSTRAINT [FK_quality_die_quality_incidents_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_die_quality_incidents_company]') AND parent_object_id = OBJECT_ID(N'[quality].[die_quality_incidents]'))
ALTER TABLE [quality].[die_quality_incidents] CHECK CONSTRAINT [FK_quality_die_quality_incidents_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_dqi_detection]') AND parent_object_id = OBJECT_ID(N'[quality].[die_quality_incidents]'))
ALTER TABLE [quality].[die_quality_incidents]  WITH CHECK ADD  CONSTRAINT [ck_dqi_detection] CHECK  (([detection_point]='audit' OR [detection_point]='maintenance' OR [detection_point]='tryout' OR [detection_point]='customer' OR [detection_point]='warehouse' OR [detection_point]='end_of_line' OR [detection_point]='in_process'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_dqi_detection]') AND parent_object_id = OBJECT_ID(N'[quality].[die_quality_incidents]'))
ALTER TABLE [quality].[die_quality_incidents] CHECK CONSTRAINT [ck_dqi_detection]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_dqi_root]') AND parent_object_id = OBJECT_ID(N'[quality].[die_quality_incidents]'))
ALTER TABLE [quality].[die_quality_incidents]  WITH CHECK ADD  CONSTRAINT [ck_dqi_root] CHECK  (([root_cause_category]='unknown' OR [root_cause_category]='environment' OR [root_cause_category]='maintenance' OR [root_cause_category]='machine' OR [root_cause_category]='operator' OR [root_cause_category]='process_param' OR [root_cause_category]='material' OR [root_cause_category]='die_wear' OR [root_cause_category]='die_manufacturing' OR [root_cause_category]='die_design'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_dqi_root]') AND parent_object_id = OBJECT_ID(N'[quality].[die_quality_incidents]'))
ALTER TABLE [quality].[die_quality_incidents] CHECK CONSTRAINT [ck_dqi_root]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_dqi_severity]') AND parent_object_id = OBJECT_ID(N'[quality].[die_quality_incidents]'))
ALTER TABLE [quality].[die_quality_incidents]  WITH CHECK ADD  CONSTRAINT [ck_dqi_severity] CHECK  (([severity]='critical' OR [severity]='major' OR [severity]='minor'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_dqi_severity]') AND parent_object_id = OBJECT_ID(N'[quality].[die_quality_incidents]'))
ALTER TABLE [quality].[die_quality_incidents] CHECK CONSTRAINT [ck_dqi_severity]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_dqi_status]') AND parent_object_id = OBJECT_ID(N'[quality].[die_quality_incidents]'))
ALTER TABLE [quality].[die_quality_incidents]  WITH CHECK ADD  CONSTRAINT [ck_dqi_status] CHECK  (([status]='escalated' OR [status]='closed' OR [status]='verifying' OR [status]='correcting' OR [status]='analyzing' OR [status]='open'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_dqi_status]') AND parent_object_id = OBJECT_ID(N'[quality].[die_quality_incidents]'))
ALTER TABLE [quality].[die_quality_incidents] CHECK CONSTRAINT [ck_dqi_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_dqi_type]') AND parent_object_id = OBJECT_ID(N'[quality].[die_quality_incidents]'))
ALTER TABLE [quality].[die_quality_incidents]  WITH CHECK ADD  CONSTRAINT [ck_dqi_type] CHECK  (([incident_type]='other' OR [incident_type]='feeding' OR [incident_type]='alignment' OR [incident_type]='coating_failure' OR [incident_type]='die_breakage' OR [incident_type]='die_wear' OR [incident_type]='thinning' OR [incident_type]='wrinkle' OR [incident_type]='spring_back' OR [incident_type]='tool_mark' OR [incident_type]='missing_feature' OR [incident_type]='deformation' OR [incident_type]='surface' OR [incident_type]='dimensional' OR [incident_type]='crack' OR [incident_type]='burr'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_dqi_type]') AND parent_object_id = OBJECT_ID(N'[quality].[die_quality_incidents]'))
ALTER TABLE [quality].[die_quality_incidents] CHECK CONSTRAINT [ck_dqi_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_die_quality_incidents_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_die_quality_incidents_audit] ON [quality].[die_quality_incidents] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''die_quality_incidents'', @op, SYSTEM_USER, ''quality'';
END' 
GO
ALTER TABLE [quality].[die_quality_incidents] ENABLE TRIGGER [tr_die_quality_incidents_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_die_quality_incidents_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_die_quality_incidents_modified_at] ON [quality].[die_quality_incidents] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[die_quality_incidents] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [quality].[die_quality_incidents] ENABLE TRIGGER [TR_die_quality_incidents_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_die_quality_incidents]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_die_quality_incidents] ON [quality].[die_quality_incidents]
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
                    ''quality.die_quality_incidents'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[die_quality_incidents] ENABLE TRIGGER [trg_audit_quality_die_quality_incidents]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[dimensional_measurements]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[dimensional_measurements](
	[id] [uniqueidentifier] NOT NULL,
	[report_id] [uniqueidentifier] NOT NULL,
	[sequence_number] [int] NOT NULL,
	[dimension_name] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[nominal_value] [decimal](12, 4) NOT NULL,
	[tolerance_plus] [decimal](8, 4) NOT NULL,
	[tolerance_minus] [decimal](8, 4) NOT NULL,
	[measured_value] [decimal](12, 4) NULL,
	[result] [varchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[measured_by] [uniqueidentifier] NULL,
	[measured_at] [datetime2](3) NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[characteristic_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[unit] [varchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[deviation] [float] NULL,
	[sample_count] [int] NULL,
	[std_deviation] [float] NULL,
	[cpk] [float] NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[dimensional_measurements]') AND name = N'IX_dimensional_measurements_measured_by')
CREATE NONCLUSTERED INDEX [IX_dimensional_measurements_measured_by] ON [quality].[dimensional_measurements]
(
	[measured_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[dimensional_measurements]') AND name = N'IX_dimensional_measurements_report_id')
CREATE NONCLUSTERED INDEX [IX_dimensional_measurements_report_id] ON [quality].[dimensional_measurements]
(
	[report_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__dimensional___id__33008CF0]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[dimensional_measurements] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__dimension__seque__34E8D562]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[dimensional_measurements] ADD  DEFAULT ((1)) FOR [sequence_number]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__dimension__toler__35DCF99B]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[dimensional_measurements] ADD  DEFAULT ((0.02)) FOR [tolerance_plus]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__dimension__toler__36D11DD4]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[dimensional_measurements] ADD  DEFAULT ((0.02)) FOR [tolerance_minus]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__dimension__is_ac__38B96646]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[dimensional_measurements] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__dimension__creat__39AD8A7F]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[dimensional_measurements] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__dimension__modif__3AA1AEB8]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[dimensional_measurements] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__dimension__chara__70210BCE]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[dimensional_measurements] ADD  DEFAULT ('dimensional') FOR [characteristic_type]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__dimensiona__unit__71153007]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[dimensional_measurements] ADD  DEFAULT ('mm') FOR [unit]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__dimension__sampl__72095440]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[dimensional_measurements] ADD  DEFAULT ((1)) FOR [sample_count]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__dimension__is_de__6CFCE865]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[dimensional_measurements] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK__dimension__measu__37C5420D]') AND parent_object_id = OBJECT_ID(N'[quality].[dimensional_measurements]'))
ALTER TABLE [quality].[dimensional_measurements]  WITH CHECK ADD FOREIGN KEY([measured_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK__dimension__repor__33F4B129]') AND parent_object_id = OBJECT_ID(N'[quality].[dimensional_measurements]'))
ALTER TABLE [quality].[dimensional_measurements]  WITH CHECK ADD FOREIGN KEY([report_id])
REFERENCES [quality].[dimensional_reports] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_dimensional_measurements_sample_count_nonneg]') AND parent_object_id = OBJECT_ID(N'[quality].[dimensional_measurements]'))
ALTER TABLE [quality].[dimensional_measurements]  WITH CHECK ADD  CONSTRAINT [CK_dimensional_measurements_sample_count_nonneg] CHECK  (([sample_count] IS NULL OR [sample_count]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_dimensional_measurements_sample_count_nonneg]') AND parent_object_id = OBJECT_ID(N'[quality].[dimensional_measurements]'))
ALTER TABLE [quality].[dimensional_measurements] CHECK CONSTRAINT [CK_dimensional_measurements_sample_count_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_dimensional_measurements_sequence_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[quality].[dimensional_measurements]'))
ALTER TABLE [quality].[dimensional_measurements]  WITH CHECK ADD  CONSTRAINT [CK_dimensional_measurements_sequence_number_nonneg] CHECK  (([sequence_number] IS NULL OR [sequence_number]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_dimensional_measurements_sequence_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[quality].[dimensional_measurements]'))
ALTER TABLE [quality].[dimensional_measurements] CHECK CONSTRAINT [CK_dimensional_measurements_sequence_number_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_dimensional_measurements_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_dimensional_measurements_audit] ON [quality].[dimensional_measurements]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''dimensional_measurements'', @id, @op, SYSTEM_USER, N''quality'')
        END' 
GO
ALTER TABLE [quality].[dimensional_measurements] ENABLE TRIGGER [tr_dimensional_measurements_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_dimensional_measurements_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_dimensional_measurements_modified_at] ON [quality].[dimensional_measurements] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[dimensional_measurements] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [quality].[dimensional_measurements] ENABLE TRIGGER [TR_dimensional_measurements_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_dimensional_measurements]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_dimensional_measurements] ON [quality].[dimensional_measurements]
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
                    ''quality.dimensional_measurements'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[dimensional_measurements] ENABLE TRIGGER [trg_audit_quality_dimensional_measurements]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[dimensional_reports]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[dimensional_reports](
	[id] [uniqueidentifier] NOT NULL,
	[of_component_id] [uniqueidentifier] NOT NULL,
	[report_number] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[inspector_id] [uniqueidentifier] NULL,
	[inspection_date] [datetime2](3) NULL,
	[overall_result] [varchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[notes] [nvarchar](1000) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[created_at] [datetime2](3) NOT NULL,
	[modified_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[spare_id] [uniqueidentifier] NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[smart_code] [varchar](80) COLLATE Modern_Spanish_CI_AS NULL,
	[component_instance_id] [uniqueidentifier] NULL,
	[component_def_id] [uniqueidentifier] NULL,
	[die_id] [uniqueidentifier] NULL,
	[position_code] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[revision_code] [varchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[die_number] [varchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[batch_number] [varchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[report_date] [datetime2](3) NULL,
	[machine_cmm_id] [uniqueidentifier] NULL,
	[result] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[total_measurements] [int] NULL,
	[measurements_ok] [int] NULL,
	[measurements_nok] [int] NULL,
	[measurements_conditional] [int] NULL,
	[source_file_path] [varchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[source_format] [varchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
UNIQUE NONCLUSTERED 
(
	[report_number] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[dimensional_reports]') AND name = N'idx_FK_quality_dimensional_reports_company')
CREATE NONCLUSTERED INDEX [idx_FK_quality_dimensional_reports_company] ON [quality].[dimensional_reports]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[dimensional_reports]') AND name = N'IX_dimensional_reports_component_def_id_fk')
CREATE NONCLUSTERED INDEX [IX_dimensional_reports_component_def_id_fk] ON [quality].[dimensional_reports]
(
	[component_def_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[dimensional_reports]') AND name = N'IX_dimensional_reports_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_dimensional_reports_created_by_fk] ON [quality].[dimensional_reports]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[dimensional_reports]') AND name = N'IX_dimensional_reports_inspector_id')
CREATE NONCLUSTERED INDEX [IX_dimensional_reports_inspector_id] ON [quality].[dimensional_reports]
(
	[inspector_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[dimensional_reports]') AND name = N'IX_dimensional_reports_of_component_id')
CREATE NONCLUSTERED INDEX [IX_dimensional_reports_of_component_id] ON [quality].[dimensional_reports]
(
	[of_component_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[dimensional_reports]') AND name = N'IX_dimensional_reports_spare_id_fk')
CREATE NONCLUSTERED INDEX [IX_dimensional_reports_spare_id_fk] ON [quality].[dimensional_reports]
(
	[spare_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[dimensional_reports]') AND name = N'IX_dimrep_die')
CREATE NONCLUSTERED INDEX [IX_dimrep_die] ON [quality].[dimensional_reports]
(
	[die_id] ASC,
	[position_code] ASC
)
INCLUDE([result],[report_date]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[dimensional_reports]') AND name = N'IX_dimrep_instance')
CREATE NONCLUSTERED INDEX [IX_dimrep_instance] ON [quality].[dimensional_reports]
(
	[component_instance_id] ASC
)
INCLUDE([result],[report_number]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[dimensional_reports]') AND name = N'IX_dimrep_smartcode')
CREATE NONCLUSTERED INDEX [IX_dimrep_smartcode] ON [quality].[dimensional_reports]
(
	[smart_code] ASC
)
WHERE ([smart_code] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__dimensional___id__2882FE7D]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[dimensional_reports] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__dimension__statu__2A6B46EF]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[dimensional_reports] ADD  DEFAULT ('pending') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__dimension__is_ac__2E3BD7D3]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[dimensional_reports] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__dimension__creat__2F2FFC0C]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[dimensional_reports] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__dimension__modif__30242045]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[dimensional_reports] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__dimension__resul__6B5C56B1]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[dimensional_reports] ADD  DEFAULT ('pending') FOR [result]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__dimension__total__6C507AEA]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[dimensional_reports] ADD  DEFAULT ((0)) FOR [total_measurements]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__dimension__measu__6D449F23]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[dimensional_reports] ADD  DEFAULT ((0)) FOR [measurements_ok]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__dimension__measu__6E38C35C]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[dimensional_reports] ADD  DEFAULT ((0)) FOR [measurements_nok]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__dimension__measu__6F2CE795]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[dimensional_reports] ADD  DEFAULT ((0)) FOR [measurements_conditional]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__dimension__is_de__6DF10C9E]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[dimensional_reports] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK__dimension__inspe__2C538F61]') AND parent_object_id = OBJECT_ID(N'[quality].[dimensional_reports]'))
ALTER TABLE [quality].[dimensional_reports]  WITH CHECK ADD FOREIGN KEY([inspector_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK__dimension__of_co__297722B6]') AND parent_object_id = OBJECT_ID(N'[quality].[dimensional_reports]'))
ALTER TABLE [quality].[dimensional_reports]  WITH CHECK ADD FOREIGN KEY([of_component_id])
REFERENCES [maintenance].[of_components] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_dimensional_reports_component_def_id_to_die_components]') AND parent_object_id = OBJECT_ID(N'[quality].[dimensional_reports]'))
ALTER TABLE [quality].[dimensional_reports]  WITH CHECK ADD  CONSTRAINT [FK_dimensional_reports_component_def_id_to_die_components] FOREIGN KEY([component_def_id])
REFERENCES [engineering].[die_components] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_dimensional_reports_component_def_id_to_die_components]') AND parent_object_id = OBJECT_ID(N'[quality].[dimensional_reports]'))
ALTER TABLE [quality].[dimensional_reports] CHECK CONSTRAINT [FK_dimensional_reports_component_def_id_to_die_components]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_dimensional_reports_component_instance_id_to_component_instances]') AND parent_object_id = OBJECT_ID(N'[quality].[dimensional_reports]'))
ALTER TABLE [quality].[dimensional_reports]  WITH CHECK ADD  CONSTRAINT [FK_dimensional_reports_component_instance_id_to_component_instances] FOREIGN KEY([component_instance_id])
REFERENCES [engineering].[component_instances] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_dimensional_reports_component_instance_id_to_component_instances]') AND parent_object_id = OBJECT_ID(N'[quality].[dimensional_reports]'))
ALTER TABLE [quality].[dimensional_reports] CHECK CONSTRAINT [FK_dimensional_reports_component_instance_id_to_component_instances]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_dimensional_reports_created_by]') AND parent_object_id = OBJECT_ID(N'[quality].[dimensional_reports]'))
ALTER TABLE [quality].[dimensional_reports]  WITH CHECK ADD  CONSTRAINT [FK_dimensional_reports_created_by] FOREIGN KEY([created_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_dimensional_reports_created_by]') AND parent_object_id = OBJECT_ID(N'[quality].[dimensional_reports]'))
ALTER TABLE [quality].[dimensional_reports] CHECK CONSTRAINT [FK_dimensional_reports_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_dimensional_reports_die_id_to_dies]') AND parent_object_id = OBJECT_ID(N'[quality].[dimensional_reports]'))
ALTER TABLE [quality].[dimensional_reports]  WITH CHECK ADD  CONSTRAINT [FK_dimensional_reports_die_id_to_dies] FOREIGN KEY([die_id])
REFERENCES [engineering].[dies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_dimensional_reports_die_id_to_dies]') AND parent_object_id = OBJECT_ID(N'[quality].[dimensional_reports]'))
ALTER TABLE [quality].[dimensional_reports] CHECK CONSTRAINT [FK_dimensional_reports_die_id_to_dies]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_dimensional_reports_spare_id]') AND parent_object_id = OBJECT_ID(N'[quality].[dimensional_reports]'))
ALTER TABLE [quality].[dimensional_reports]  WITH CHECK ADD  CONSTRAINT [FK_dimensional_reports_spare_id] FOREIGN KEY([spare_id])
REFERENCES [maintenance].[spare_part_inventory] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_dimensional_reports_spare_id]') AND parent_object_id = OBJECT_ID(N'[quality].[dimensional_reports]'))
ALTER TABLE [quality].[dimensional_reports] CHECK CONSTRAINT [FK_dimensional_reports_spare_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_dimensional_reports_company]') AND parent_object_id = OBJECT_ID(N'[quality].[dimensional_reports]'))
ALTER TABLE [quality].[dimensional_reports]  WITH CHECK ADD  CONSTRAINT [FK_quality_dimensional_reports_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_dimensional_reports_company]') AND parent_object_id = OBJECT_ID(N'[quality].[dimensional_reports]'))
ALTER TABLE [quality].[dimensional_reports] CHECK CONSTRAINT [FK_quality_dimensional_reports_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK__dimension__statu__2B5F6B28]') AND parent_object_id = OBJECT_ID(N'[quality].[dimensional_reports]'))
ALTER TABLE [quality].[dimensional_reports]  WITH CHECK ADD CHECK  (([status]='conditional' OR [status]='failed' OR [status]='passed' OR [status]='in_progress' OR [status]='pending'))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_dimensional_reports_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_dimensional_reports_audit] ON [quality].[dimensional_reports] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''dimensional_reports'', @op, SYSTEM_USER, ''quality'';
END' 
GO
ALTER TABLE [quality].[dimensional_reports] ENABLE TRIGGER [tr_dimensional_reports_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_dimensional_reports_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_dimensional_reports_modified_at] ON [quality].[dimensional_reports] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[dimensional_reports] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [quality].[dimensional_reports] ENABLE TRIGGER [TR_dimensional_reports_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_dimreport_status_guard]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_dimreport_status_guard]
ON [quality].[dimensional_reports]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF UPDATE(status)
    BEGIN
        IF EXISTS (
            SELECT 1
            FROM inserted i
            JOIN deleted d ON i.id = d.id
            WHERE d.status = ''approved'' AND i.status <> ''approved''
        )
        BEGIN
            RAISERROR(''Cannot revert approved dimensional report.'', 16, 1);
            ROLLBACK;
            RETURN;
        END;
    END;
END;
' 
GO
ALTER TABLE [quality].[dimensional_reports] ENABLE TRIGGER [TR_dimreport_status_guard]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_dimensional_reports]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_dimensional_reports] ON [quality].[dimensional_reports]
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
                    ''quality.dimensional_reports'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[dimensional_reports] ENABLE TRIGGER [trg_audit_quality_dimensional_reports]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[document_chain]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[document_chain](
	[id] [uniqueidentifier] NOT NULL,
	[document_code] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[document_type] [varchar](40) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[title] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[parent_id] [uniqueidentifier] NULL,
	[chain_root_id] [uniqueidentifier] NOT NULL,
	[chain_level] [int] NOT NULL,
	[chain_position] [int] NOT NULL,
	[wo_id] [uniqueidentifier] NULL,
	[of_id] [uniqueidentifier] NULL,
	[die_id] [uniqueidentifier] NULL,
	[component_id] [uniqueidentifier] NULL,
	[machine_id] [uniqueidentifier] NULL,
	[product_id] [uniqueidentifier] NULL,
	[customer_id] [uniqueidentifier] NULL,
	[operator_id] [uniqueidentifier] NULL,
	[material_id] [uniqueidentifier] NULL,
	[header_snapshot] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[body_data] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[approved_by] [uniqueidentifier] NULL,
	[approved_at] [datetime2](7) NULL,
	[revision] [int] NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [uniqueidentifier] NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, FILLFACTOR = 90, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF, DATA_COMPRESSION = PAGE) ON [PRIMARY],
 CONSTRAINT [UQ_doc_chain_code] UNIQUE NONCLUSTERED 
(
	[document_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[document_chain]') AND name = N'IX_doc_chain_created')
CREATE NONCLUSTERED INDEX [IX_doc_chain_created] ON [quality].[document_chain]
(
	[created_at] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[document_chain]') AND name = N'IX_doc_chain_die')
CREATE NONCLUSTERED INDEX [IX_doc_chain_die] ON [quality].[document_chain]
(
	[die_id] ASC
)
WHERE ([die_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, FILLFACTOR = 90, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[document_chain]') AND name = N'IX_doc_chain_of')
CREATE NONCLUSTERED INDEX [IX_doc_chain_of] ON [quality].[document_chain]
(
	[of_id] ASC
)
WHERE ([of_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[document_chain]') AND name = N'IX_doc_chain_parent')
CREATE NONCLUSTERED INDEX [IX_doc_chain_parent] ON [quality].[document_chain]
(
	[parent_id] ASC
)
WHERE ([parent_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[document_chain]') AND name = N'IX_doc_chain_root')
CREATE NONCLUSTERED INDEX [IX_doc_chain_root] ON [quality].[document_chain]
(
	[chain_root_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[document_chain]') AND name = N'IX_doc_chain_status')
CREATE NONCLUSTERED INDEX [IX_doc_chain_status] ON [quality].[document_chain]
(
	[status] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[document_chain]') AND name = N'IX_doc_chain_type')
CREATE NONCLUSTERED INDEX [IX_doc_chain_type] ON [quality].[document_chain]
(
	[document_type] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[document_chain]') AND name = N'IX_doc_chain_wo')
CREATE NONCLUSTERED INDEX [IX_doc_chain_wo] ON [quality].[document_chain]
(
	[wo_id] ASC
)
WHERE ([wo_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[document_chain]') AND name = N'IX_document_chain_approved_by_fk')
CREATE NONCLUSTERED INDEX [IX_document_chain_approved_by_fk] ON [quality].[document_chain]
(
	[approved_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[document_chain]') AND name = N'IX_document_chain_company_id')
CREATE NONCLUSTERED INDEX [IX_document_chain_company_id] ON [quality].[document_chain]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[document_chain]') AND name = N'IX_document_chain_component_id')
CREATE NONCLUSTERED INDEX [IX_document_chain_component_id] ON [quality].[document_chain]
(
	[component_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[document_chain]') AND name = N'IX_document_chain_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_document_chain_created_by_fk] ON [quality].[document_chain]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[document_chain]') AND name = N'IX_document_chain_customer_id')
CREATE NONCLUSTERED INDEX [IX_document_chain_customer_id] ON [quality].[document_chain]
(
	[customer_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[document_chain]') AND name = N'IX_document_chain_machine_id')
CREATE NONCLUSTERED INDEX [IX_document_chain_machine_id] ON [quality].[document_chain]
(
	[machine_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[document_chain]') AND name = N'IX_document_chain_material_id')
CREATE NONCLUSTERED INDEX [IX_document_chain_material_id] ON [quality].[document_chain]
(
	[material_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[document_chain]') AND name = N'IX_document_chain_operator_id')
CREATE NONCLUSTERED INDEX [IX_document_chain_operator_id] ON [quality].[document_chain]
(
	[operator_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[document_chain]') AND name = N'IX_document_chain_product_id')
CREATE NONCLUSTERED INDEX [IX_document_chain_product_id] ON [quality].[document_chain]
(
	[product_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__document_cha__id__7519FFBE]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[document_chain] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__document___chain__77024830]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[document_chain] ADD  DEFAULT ((0)) FOR [chain_level]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__document___chain__77F66C69]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[document_chain] ADD  DEFAULT ((1)) FOR [chain_position]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__document___statu__78EA90A2]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[document_chain] ADD  DEFAULT ('borrador') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__document___revis__79DEB4DB]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[document_chain] ADD  DEFAULT ((1)) FOR [revision]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__document___is_ac__7AD2D914]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[document_chain] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__document___creat__7BC6FD4D]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[document_chain] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__document___is_de__6EE530D7]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[document_chain] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_doc_chain_component]') AND parent_object_id = OBJECT_ID(N'[quality].[document_chain]'))
ALTER TABLE [quality].[document_chain]  WITH CHECK ADD  CONSTRAINT [FK_doc_chain_component] FOREIGN KEY([component_id])
REFERENCES [engineering].[die_components] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_doc_chain_component]') AND parent_object_id = OBJECT_ID(N'[quality].[document_chain]'))
ALTER TABLE [quality].[document_chain] CHECK CONSTRAINT [FK_doc_chain_component]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_doc_chain_customer]') AND parent_object_id = OBJECT_ID(N'[quality].[document_chain]'))
ALTER TABLE [quality].[document_chain]  WITH CHECK ADD  CONSTRAINT [FK_doc_chain_customer] FOREIGN KEY([customer_id])
REFERENCES [engineering].[customers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_doc_chain_customer]') AND parent_object_id = OBJECT_ID(N'[quality].[document_chain]'))
ALTER TABLE [quality].[document_chain] CHECK CONSTRAINT [FK_doc_chain_customer]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_doc_chain_die]') AND parent_object_id = OBJECT_ID(N'[quality].[document_chain]'))
ALTER TABLE [quality].[document_chain]  WITH CHECK ADD  CONSTRAINT [FK_doc_chain_die] FOREIGN KEY([die_id])
REFERENCES [engineering].[dies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_doc_chain_die]') AND parent_object_id = OBJECT_ID(N'[quality].[document_chain]'))
ALTER TABLE [quality].[document_chain] CHECK CONSTRAINT [FK_doc_chain_die]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_doc_chain_machine]') AND parent_object_id = OBJECT_ID(N'[quality].[document_chain]'))
ALTER TABLE [quality].[document_chain]  WITH CHECK ADD  CONSTRAINT [FK_doc_chain_machine] FOREIGN KEY([machine_id])
REFERENCES [master].[machines] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_doc_chain_machine]') AND parent_object_id = OBJECT_ID(N'[quality].[document_chain]'))
ALTER TABLE [quality].[document_chain] CHECK CONSTRAINT [FK_doc_chain_machine]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_doc_chain_material]') AND parent_object_id = OBJECT_ID(N'[quality].[document_chain]'))
ALTER TABLE [quality].[document_chain]  WITH CHECK ADD  CONSTRAINT [FK_doc_chain_material] FOREIGN KEY([material_id])
REFERENCES [engineering].[raw_materials] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_doc_chain_material]') AND parent_object_id = OBJECT_ID(N'[quality].[document_chain]'))
ALTER TABLE [quality].[document_chain] CHECK CONSTRAINT [FK_doc_chain_material]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_doc_chain_of]') AND parent_object_id = OBJECT_ID(N'[quality].[document_chain]'))
ALTER TABLE [quality].[document_chain]  WITH CHECK ADD  CONSTRAINT [FK_doc_chain_of] FOREIGN KEY([of_id])
REFERENCES [maintenance].[manufacturing_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_doc_chain_of]') AND parent_object_id = OBJECT_ID(N'[quality].[document_chain]'))
ALTER TABLE [quality].[document_chain] CHECK CONSTRAINT [FK_doc_chain_of]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_doc_chain_operator]') AND parent_object_id = OBJECT_ID(N'[quality].[document_chain]'))
ALTER TABLE [quality].[document_chain]  WITH CHECK ADD  CONSTRAINT [FK_doc_chain_operator] FOREIGN KEY([operator_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_doc_chain_operator]') AND parent_object_id = OBJECT_ID(N'[quality].[document_chain]'))
ALTER TABLE [quality].[document_chain] CHECK CONSTRAINT [FK_doc_chain_operator]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_doc_chain_parent]') AND parent_object_id = OBJECT_ID(N'[quality].[document_chain]'))
ALTER TABLE [quality].[document_chain]  WITH CHECK ADD  CONSTRAINT [FK_doc_chain_parent] FOREIGN KEY([parent_id])
REFERENCES [quality].[document_chain] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_doc_chain_parent]') AND parent_object_id = OBJECT_ID(N'[quality].[document_chain]'))
ALTER TABLE [quality].[document_chain] CHECK CONSTRAINT [FK_doc_chain_parent]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_doc_chain_product]') AND parent_object_id = OBJECT_ID(N'[quality].[document_chain]'))
ALTER TABLE [quality].[document_chain]  WITH CHECK ADD  CONSTRAINT [FK_doc_chain_product] FOREIGN KEY([product_id])
REFERENCES [engineering].[products] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_doc_chain_product]') AND parent_object_id = OBJECT_ID(N'[quality].[document_chain]'))
ALTER TABLE [quality].[document_chain] CHECK CONSTRAINT [FK_doc_chain_product]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_doc_chain_root]') AND parent_object_id = OBJECT_ID(N'[quality].[document_chain]'))
ALTER TABLE [quality].[document_chain]  WITH CHECK ADD  CONSTRAINT [FK_doc_chain_root] FOREIGN KEY([chain_root_id])
REFERENCES [quality].[document_chain] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_doc_chain_root]') AND parent_object_id = OBJECT_ID(N'[quality].[document_chain]'))
ALTER TABLE [quality].[document_chain] CHECK CONSTRAINT [FK_doc_chain_root]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_doc_chain_wo]') AND parent_object_id = OBJECT_ID(N'[quality].[document_chain]'))
ALTER TABLE [quality].[document_chain]  WITH CHECK ADD  CONSTRAINT [FK_doc_chain_wo] FOREIGN KEY([wo_id])
REFERENCES [maintenance].[work_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_doc_chain_wo]') AND parent_object_id = OBJECT_ID(N'[quality].[document_chain]'))
ALTER TABLE [quality].[document_chain] CHECK CONSTRAINT [FK_doc_chain_wo]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_document_chain_approved_by]') AND parent_object_id = OBJECT_ID(N'[quality].[document_chain]'))
ALTER TABLE [quality].[document_chain]  WITH CHECK ADD  CONSTRAINT [FK_document_chain_approved_by] FOREIGN KEY([approved_by])
REFERENCES [dome_iam].[users] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_document_chain_approved_by]') AND parent_object_id = OBJECT_ID(N'[quality].[document_chain]'))
ALTER TABLE [quality].[document_chain] CHECK CONSTRAINT [FK_document_chain_approved_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_document_chain_created_by]') AND parent_object_id = OBJECT_ID(N'[quality].[document_chain]'))
ALTER TABLE [quality].[document_chain]  WITH CHECK ADD  CONSTRAINT [FK_document_chain_created_by] FOREIGN KEY([created_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_document_chain_created_by]') AND parent_object_id = OBJECT_ID(N'[quality].[document_chain]'))
ALTER TABLE [quality].[document_chain] CHECK CONSTRAINT [FK_document_chain_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_document_chain_company]') AND parent_object_id = OBJECT_ID(N'[quality].[document_chain]'))
ALTER TABLE [quality].[document_chain]  WITH CHECK ADD  CONSTRAINT [FK_quality_document_chain_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_document_chain_company]') AND parent_object_id = OBJECT_ID(N'[quality].[document_chain]'))
ALTER TABLE [quality].[document_chain] CHECK CONSTRAINT [FK_quality_document_chain_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_doc_chain_no_self_ref]') AND parent_object_id = OBJECT_ID(N'[quality].[document_chain]'))
ALTER TABLE [quality].[document_chain]  WITH CHECK ADD  CONSTRAINT [CK_doc_chain_no_self_ref] CHECK  (([parent_id] IS NULL OR [parent_id]<>[id]))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_doc_chain_no_self_ref]') AND parent_object_id = OBJECT_ID(N'[quality].[document_chain]'))
ALTER TABLE [quality].[document_chain] CHECK CONSTRAINT [CK_doc_chain_no_self_ref]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_doc_chain_status]') AND parent_object_id = OBJECT_ID(N'[quality].[document_chain]'))
ALTER TABLE [quality].[document_chain]  WITH CHECK ADD  CONSTRAINT [CK_doc_chain_status] CHECK  (([status]='anulado' OR [status]='cerrado' OR [status]='aprobado' OR [status]='activo' OR [status]='borrador'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_doc_chain_status]') AND parent_object_id = OBJECT_ID(N'[quality].[document_chain]'))
ALTER TABLE [quality].[document_chain] CHECK CONSTRAINT [CK_doc_chain_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_doc_chain_type]') AND parent_object_id = OBJECT_ID(N'[quality].[document_chain]'))
ALTER TABLE [quality].[document_chain]  WITH CHECK ADD  CONSTRAINT [CK_doc_chain_type] CHECK  (([document_type]='registro_produccion' OR [document_type]='reclamacion_cliente' OR [document_type]='proyecto_troquel' OR [document_type]='programa_cnc' OR [document_type]='programa_cam' OR [document_type]='presupuesto_troquel' OR [document_type]='ppap_dossier' OR [document_type]='plano_2d' OR [document_type]='plan_control' OR [document_type]='pedido_subcontratacion' OR [document_type]='pedido_material' OR [document_type]='pedido_cliente' OR [document_type]='pauta_control' OR [document_type]='parte_turno' OR [document_type]='parte_trabajo' OR [document_type]='ot_mecanizado' OR [document_type]='ot_mantenimiento' OR [document_type]='orden_compra_mp' OR [document_type]='orden_compra' OR [document_type]='oferta_comercial' OR [document_type]='of_produccion' OR [document_type]='no_conformidad' OR [document_type]='instruccion_afilado' OR [document_type]='informe_rentabilidad' OR [document_type]='informe_oee' OR [document_type]='informe_dimensional_afilado' OR [document_type]='informe_costes_produccion' OR [document_type]='informe_costes_ot' OR [document_type]='informe_costes' OR [document_type]='informe_8d' OR [document_type]='hoja_ruta_afilado' OR [document_type]='hoja_ruta' OR [document_type]='factura' OR [document_type]='estudio_factibilidad' OR [document_type]='estudio_banda' OR [document_type]='dossier_troquel' OR [document_type]='control_inicio_serie' OR [document_type]='control_final_lote' OR [document_type]='control_dimensional_serie' OR [document_type]='control_dimensional' OR [document_type]='checklist_mantenimiento' OR [document_type]='certificado_tt' OR [document_type]='certificado_material' OR [document_type]='certificado_lote' OR [document_type]='certificado_dimensional' OR [document_type]='certificado_calibracion' OR [document_type]='bom_troquel' OR [document_type]='amfe' OR [document_type]='albaran_salida' OR [document_type]='albaran_recepcion' OR [document_type]='albaran_entrega' OR [document_type]='albaran_entrada'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_doc_chain_type]') AND parent_object_id = OBJECT_ID(N'[quality].[document_chain]'))
ALTER TABLE [quality].[document_chain] CHECK CONSTRAINT [CK_doc_chain_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_document_chain_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_document_chain_audit] ON [quality].[document_chain]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''document_chain'', @id, @op, SYSTEM_USER, N''quality'')
        END' 
GO
ALTER TABLE [quality].[document_chain] ENABLE TRIGGER [tr_document_chain_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_document_chain_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_document_chain_modified_at] ON [quality].[document_chain] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[document_chain] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [quality].[document_chain] ENABLE TRIGGER [TR_document_chain_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_document_chain]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_document_chain] ON [quality].[document_chain]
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
                    ''quality.document_chain'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[document_chain] ENABLE TRIGGER [trg_audit_quality_document_chain]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[document_type_definitions]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[document_type_definitions](
	[id] [int] IDENTITY(1,1) NOT NULL,
	[document_type] [varchar](40) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[display_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[category] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[auto_generate_from] [varchar](40) COLLATE Modern_Spanish_CI_AS NULL,
	[cascade_level] [int] NOT NULL,
	[header_fields] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[body_template] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[requires_approval] [bit] NULL,
	[is_gate] [bit] NULL,
	[generates_word] [bit] NULL,
	[is_active] [bit] NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_dtd_document_type] UNIQUE NONCLUSTERED 
(
	[document_type] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[document_type_definitions]') AND name = N'IX_dtd_auto_generate')
CREATE NONCLUSTERED INDEX [IX_dtd_auto_generate] ON [quality].[document_type_definitions]
(
	[auto_generate_from] ASC
)
WHERE ([auto_generate_from] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__document___casca__16CFF944]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[document_type_definitions] ADD  DEFAULT ((0)) FOR [cascade_level]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__document___requi__17C41D7D]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[document_type_definitions] ADD  DEFAULT ((0)) FOR [requires_approval]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__document___is_ga__18B841B6]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[document_type_definitions] ADD  DEFAULT ((0)) FOR [is_gate]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__document___gener__19AC65EF]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[document_type_definitions] ADD  DEFAULT ((0)) FOR [generates_word]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__document___is_ac__1AA08A28]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[document_type_definitions] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__document___creat__1B94AE61]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[document_type_definitions] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__document___creat__26F21DCB]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[document_type_definitions] ADD  DEFAULT (suser_sname()) FOR [created_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__document___modif__07CF4384]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[document_type_definitions] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__document___modif__28DA663D]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[document_type_definitions] ADD  DEFAULT (suser_sname()) FOR [modified_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__document___is_de__6FD95510]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[document_type_definitions] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_dtd_category]') AND parent_object_id = OBJECT_ID(N'[quality].[document_type_definitions]'))
ALTER TABLE [quality].[document_type_definitions]  WITH CHECK ADD  CONSTRAINT [CK_dtd_category] CHECK  (([category]='comercial' OR [category]='calidad' OR [category]='produccion' OR [category]='ingenieria' OR [category]='mantenimiento' OR [category]='mecanizado'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_dtd_category]') AND parent_object_id = OBJECT_ID(N'[quality].[document_type_definitions]'))
ALTER TABLE [quality].[document_type_definitions] CHECK CONSTRAINT [CK_dtd_category]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_document_type_definitions_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_document_type_definitions_audit] ON [quality].[document_type_definitions] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''document_type_definitions'', @op, SYSTEM_USER, ''quality'';
END' 
GO
ALTER TABLE [quality].[document_type_definitions] ENABLE TRIGGER [tr_document_type_definitions_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_document_type_definitions_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_document_type_definitions_modified_at] ON [quality].[document_type_definitions] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[document_type_definitions] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [quality].[document_type_definitions] ENABLE TRIGGER [TR_document_type_definitions_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_document_type_definitions]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_document_type_definitions] ON [quality].[document_type_definitions]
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
                    ''quality.document_type_definitions'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[document_type_definitions] ENABLE TRIGGER [trg_audit_quality_document_type_definitions]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[eight_d_workflow]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[eight_d_workflow](
	[id] [uniqueidentifier] NOT NULL,
	[report_code] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[nc_id] [uniqueidentifier] NOT NULL,
	[title] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[customer_id] [uniqueidentifier] NULL,
	[product_id] [uniqueidentifier] NULL,
	[die_id] [uniqueidentifier] NULL,
	[d1_team] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[d2_problem_description] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[d3_containment_actions] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[d4_root_cause] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[d5_corrective_actions] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[d6_verification] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[d7_preventive_actions] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[d8_closure] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[current_discipline] [int] NOT NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[deadline_containment] [datetime2](7) NULL,
	[deadline_8d] [datetime2](7) NULL,
	[approved_by] [uniqueidentifier] NULL,
	[approved_at] [datetime2](7) NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_eight_d_workflow_code] UNIQUE NONCLUSTERED 
(
	[report_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[eight_d_workflow]') AND name = N'idx_FK_quality_eight_d_workflow_company')
CREATE NONCLUSTERED INDEX [idx_FK_quality_eight_d_workflow_company] ON [quality].[eight_d_workflow]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[eight_d_workflow]') AND name = N'IX_eight_d_workflow_approved_by_fk')
CREATE NONCLUSTERED INDEX [IX_eight_d_workflow_approved_by_fk] ON [quality].[eight_d_workflow]
(
	[approved_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[eight_d_workflow]') AND name = N'IX_eight_d_workflow_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_eight_d_workflow_created_by_fk] ON [quality].[eight_d_workflow]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[eight_d_workflow]') AND name = N'IX_eight_d_workflow_customer_id_fk')
CREATE NONCLUSTERED INDEX [IX_eight_d_workflow_customer_id_fk] ON [quality].[eight_d_workflow]
(
	[customer_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[eight_d_workflow]') AND name = N'IX_eight_d_workflow_die_id_fk')
CREATE NONCLUSTERED INDEX [IX_eight_d_workflow_die_id_fk] ON [quality].[eight_d_workflow]
(
	[die_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[eight_d_workflow]') AND name = N'IX_eight_d_workflow_nc')
CREATE NONCLUSTERED INDEX [IX_eight_d_workflow_nc] ON [quality].[eight_d_workflow]
(
	[nc_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[eight_d_workflow]') AND name = N'IX_eight_d_workflow_product_id_fk')
CREATE NONCLUSTERED INDEX [IX_eight_d_workflow_product_id_fk] ON [quality].[eight_d_workflow]
(
	[product_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[eight_d_workflow]') AND name = N'IX_eight_d_workflow_status')
CREATE NONCLUSTERED INDEX [IX_eight_d_workflow_status] ON [quality].[eight_d_workflow]
(
	[status] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__eight_d_work__id__556C4A3B]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[eight_d_workflow] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__eight_d_w__curre__575492AD]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[eight_d_workflow] ADD  DEFAULT ((1)) FOR [current_discipline]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__eight_d_w__statu__5848B6E6]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[eight_d_workflow] ADD  DEFAULT ('abierto') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__eight_d_w__creat__593CDB1F]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[eight_d_workflow] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__eight_d_w__is_ac__5A30FF58]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[eight_d_workflow] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__eight_d_w__modif__6AC8F082]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[eight_d_workflow] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__eight_d_w__is_de__70CD7949]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[eight_d_workflow] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_eight_d_workflow_approved_by]') AND parent_object_id = OBJECT_ID(N'[quality].[eight_d_workflow]'))
ALTER TABLE [quality].[eight_d_workflow]  WITH CHECK ADD  CONSTRAINT [FK_eight_d_workflow_approved_by] FOREIGN KEY([approved_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_eight_d_workflow_approved_by]') AND parent_object_id = OBJECT_ID(N'[quality].[eight_d_workflow]'))
ALTER TABLE [quality].[eight_d_workflow] CHECK CONSTRAINT [FK_eight_d_workflow_approved_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_eight_d_workflow_created_by]') AND parent_object_id = OBJECT_ID(N'[quality].[eight_d_workflow]'))
ALTER TABLE [quality].[eight_d_workflow]  WITH CHECK ADD  CONSTRAINT [FK_eight_d_workflow_created_by] FOREIGN KEY([created_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_eight_d_workflow_created_by]') AND parent_object_id = OBJECT_ID(N'[quality].[eight_d_workflow]'))
ALTER TABLE [quality].[eight_d_workflow] CHECK CONSTRAINT [FK_eight_d_workflow_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_eight_d_workflow_customer_id]') AND parent_object_id = OBJECT_ID(N'[quality].[eight_d_workflow]'))
ALTER TABLE [quality].[eight_d_workflow]  WITH CHECK ADD  CONSTRAINT [FK_eight_d_workflow_customer_id] FOREIGN KEY([customer_id])
REFERENCES [engineering].[customers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_eight_d_workflow_customer_id]') AND parent_object_id = OBJECT_ID(N'[quality].[eight_d_workflow]'))
ALTER TABLE [quality].[eight_d_workflow] CHECK CONSTRAINT [FK_eight_d_workflow_customer_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_eight_d_workflow_die_id_to_dies]') AND parent_object_id = OBJECT_ID(N'[quality].[eight_d_workflow]'))
ALTER TABLE [quality].[eight_d_workflow]  WITH CHECK ADD  CONSTRAINT [FK_eight_d_workflow_die_id_to_dies] FOREIGN KEY([die_id])
REFERENCES [engineering].[dies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_eight_d_workflow_die_id_to_dies]') AND parent_object_id = OBJECT_ID(N'[quality].[eight_d_workflow]'))
ALTER TABLE [quality].[eight_d_workflow] CHECK CONSTRAINT [FK_eight_d_workflow_die_id_to_dies]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_eight_d_workflow_nc]') AND parent_object_id = OBJECT_ID(N'[quality].[eight_d_workflow]'))
ALTER TABLE [quality].[eight_d_workflow]  WITH CHECK ADD  CONSTRAINT [FK_eight_d_workflow_nc] FOREIGN KEY([nc_id])
REFERENCES [quality].[non_conformities] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_eight_d_workflow_nc]') AND parent_object_id = OBJECT_ID(N'[quality].[eight_d_workflow]'))
ALTER TABLE [quality].[eight_d_workflow] CHECK CONSTRAINT [FK_eight_d_workflow_nc]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_eight_d_workflow_product_id]') AND parent_object_id = OBJECT_ID(N'[quality].[eight_d_workflow]'))
ALTER TABLE [quality].[eight_d_workflow]  WITH CHECK ADD  CONSTRAINT [FK_eight_d_workflow_product_id] FOREIGN KEY([product_id])
REFERENCES [engineering].[products] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_eight_d_workflow_product_id]') AND parent_object_id = OBJECT_ID(N'[quality].[eight_d_workflow]'))
ALTER TABLE [quality].[eight_d_workflow] CHECK CONSTRAINT [FK_eight_d_workflow_product_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_eight_d_workflow_company]') AND parent_object_id = OBJECT_ID(N'[quality].[eight_d_workflow]'))
ALTER TABLE [quality].[eight_d_workflow]  WITH CHECK ADD  CONSTRAINT [FK_quality_eight_d_workflow_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_eight_d_workflow_company]') AND parent_object_id = OBJECT_ID(N'[quality].[eight_d_workflow]'))
ALTER TABLE [quality].[eight_d_workflow] CHECK CONSTRAINT [FK_quality_eight_d_workflow_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_eight_d_workflow_discipline]') AND parent_object_id = OBJECT_ID(N'[quality].[eight_d_workflow]'))
ALTER TABLE [quality].[eight_d_workflow]  WITH CHECK ADD  CONSTRAINT [CK_eight_d_workflow_discipline] CHECK  (([current_discipline]>=(1) AND [current_discipline]<=(8)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_eight_d_workflow_discipline]') AND parent_object_id = OBJECT_ID(N'[quality].[eight_d_workflow]'))
ALTER TABLE [quality].[eight_d_workflow] CHECK CONSTRAINT [CK_eight_d_workflow_discipline]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_eight_d_workflow_status]') AND parent_object_id = OBJECT_ID(N'[quality].[eight_d_workflow]'))
ALTER TABLE [quality].[eight_d_workflow]  WITH CHECK ADD  CONSTRAINT [CK_eight_d_workflow_status] CHECK  (([status]='cerrado' OR [status]='verificacion' OR [status]='en_curso' OR [status]='abierto'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_eight_d_workflow_status]') AND parent_object_id = OBJECT_ID(N'[quality].[eight_d_workflow]'))
ALTER TABLE [quality].[eight_d_workflow] CHECK CONSTRAINT [CK_eight_d_workflow_status]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_eight_d_workflow_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_eight_d_workflow_audit] ON [quality].[eight_d_workflow]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''eight_d_workflow'', @id, @op, SYSTEM_USER, N''quality'')
        END' 
GO
ALTER TABLE [quality].[eight_d_workflow] ENABLE TRIGGER [tr_eight_d_workflow_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_eight_d_workflow_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_eight_d_workflow_modified_at] ON [quality].[eight_d_workflow] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[eight_d_workflow] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [quality].[eight_d_workflow] ENABLE TRIGGER [TR_eight_d_workflow_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_eight_d_workflow]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_eight_d_workflow] ON [quality].[eight_d_workflow]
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
                    ''quality.eight_d_workflow'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[eight_d_workflow] ENABLE TRIGGER [trg_audit_quality_eight_d_workflow]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[fmea_headers]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[fmea_headers](
	[fmea_id] [int] IDENTITY(1,1) NOT NULL,
	[fmea_code] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[fmea_type] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[title] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[process_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[revision] [int] NOT NULL,
	[status] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[approved_by] [int] NULL,
	[approved_at] [datetime2](7) NULL,
	[created_at] [datetime2](7) NOT NULL,
	[updated_at] [datetime2](7) NOT NULL,
	[die_id] [uniqueidentifier] NULL,
	[product_id] [uniqueidentifier] NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[team_leader_id] [uniqueidentifier] NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[fmea_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF, DATA_COMPRESSION = PAGE) ON [PRIMARY],
UNIQUE NONCLUSTERED 
(
	[fmea_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[fmea_headers]') AND name = N'idx_FK_quality_fmea_headers_company')
CREATE NONCLUSTERED INDEX [idx_FK_quality_fmea_headers_company] ON [quality].[fmea_headers]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[fmea_headers]') AND name = N'IX_fmea_headers_die_id_fk')
CREATE NONCLUSTERED INDEX [IX_fmea_headers_die_id_fk] ON [quality].[fmea_headers]
(
	[die_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[fmea_headers]') AND name = N'IX_fmea_headers_product_id_fk')
CREATE NONCLUSTERED INDEX [IX_fmea_headers_product_id_fk] ON [quality].[fmea_headers]
(
	[product_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[fmea_headers]') AND name = N'IX_fmea_headers_team_leader_id_fk')
CREATE NONCLUSTERED INDEX [IX_fmea_headers_team_leader_id_fk] ON [quality].[fmea_headers]
(
	[team_leader_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__fmea_head__revis__06EDCBDF]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[fmea_headers] ADD  DEFAULT ((1)) FOR [revision]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__fmea_head__statu__07E1F018]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[fmea_headers] ADD  DEFAULT ('DRAFT') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__fmea_head__creat__09CA388A]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[fmea_headers] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__fmea_head__updat__0ABE5CC3]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[fmea_headers] ADD  DEFAULT (sysutcdatetime()) FOR [updated_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__fmea_head__creat__16BBB602]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[fmea_headers] ADD  DEFAULT (suser_sname()) FOR [created_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__fmea_head__modif__36BF3C97]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[fmea_headers] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__fmea_head__modif__18A3FE74]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[fmea_headers] ADD  DEFAULT (suser_sname()) FOR [modified_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__fmea_head__is_de__71C19D82]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[fmea_headers] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_fmea_headers_die_id_to_dies]') AND parent_object_id = OBJECT_ID(N'[quality].[fmea_headers]'))
ALTER TABLE [quality].[fmea_headers]  WITH CHECK ADD  CONSTRAINT [FK_fmea_headers_die_id_to_dies] FOREIGN KEY([die_id])
REFERENCES [engineering].[dies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_fmea_headers_die_id_to_dies]') AND parent_object_id = OBJECT_ID(N'[quality].[fmea_headers]'))
ALTER TABLE [quality].[fmea_headers] CHECK CONSTRAINT [FK_fmea_headers_die_id_to_dies]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_fmea_headers_product_id]') AND parent_object_id = OBJECT_ID(N'[quality].[fmea_headers]'))
ALTER TABLE [quality].[fmea_headers]  WITH CHECK ADD  CONSTRAINT [FK_fmea_headers_product_id] FOREIGN KEY([product_id])
REFERENCES [engineering].[products] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_fmea_headers_product_id]') AND parent_object_id = OBJECT_ID(N'[quality].[fmea_headers]'))
ALTER TABLE [quality].[fmea_headers] CHECK CONSTRAINT [FK_fmea_headers_product_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_fmea_headers_team_leader_id]') AND parent_object_id = OBJECT_ID(N'[quality].[fmea_headers]'))
ALTER TABLE [quality].[fmea_headers]  WITH CHECK ADD  CONSTRAINT [FK_fmea_headers_team_leader_id] FOREIGN KEY([team_leader_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_fmea_headers_team_leader_id]') AND parent_object_id = OBJECT_ID(N'[quality].[fmea_headers]'))
ALTER TABLE [quality].[fmea_headers] CHECK CONSTRAINT [FK_fmea_headers_team_leader_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_fmea_headers_company]') AND parent_object_id = OBJECT_ID(N'[quality].[fmea_headers]'))
ALTER TABLE [quality].[fmea_headers]  WITH CHECK ADD  CONSTRAINT [FK_quality_fmea_headers_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_fmea_headers_company]') AND parent_object_id = OBJECT_ID(N'[quality].[fmea_headers]'))
ALTER TABLE [quality].[fmea_headers] CHECK CONSTRAINT [FK_quality_fmea_headers_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK__fmea_head__fmea___0505836D]') AND parent_object_id = OBJECT_ID(N'[quality].[fmea_headers]'))
ALTER TABLE [quality].[fmea_headers]  WITH CHECK ADD CHECK  (([fmea_type]='SYSTEM' OR [fmea_type]='DESIGN' OR [fmea_type]='PROCESS'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK__fmea_head__statu__08D61451]') AND parent_object_id = OBJECT_ID(N'[quality].[fmea_headers]'))
ALTER TABLE [quality].[fmea_headers]  WITH CHECK ADD CHECK  (([status]='SUPERSEDED' OR [status]='APPROVED' OR [status]='REVIEW' OR [status]='DRAFT'))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_fmea_headers_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_fmea_headers_audit] ON [quality].[fmea_headers] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''fmea_headers'', @op, SYSTEM_USER, ''quality'';
END' 
GO
ALTER TABLE [quality].[fmea_headers] ENABLE TRIGGER [tr_fmea_headers_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_fmea_headers_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_fmea_headers_modified_at] ON [quality].[fmea_headers] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[fmea_headers] t
        INNER JOIN inserted i ON i.[fmea_id] = t.[fmea_id];
    END
END' 
GO
ALTER TABLE [quality].[fmea_headers] ENABLE TRIGGER [TR_fmea_headers_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_fmea_headers]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_fmea_headers] ON [quality].[fmea_headers]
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
                    ''quality.fmea_headers'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[fmea_headers] ENABLE TRIGGER [trg_audit_quality_fmea_headers]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_fmea_headers_updated_at]'))
EXEC dbo.sp_executesql @statement = N'
-- quality.fmea_headers (fmea_id)
CREATE   TRIGGER [quality].[trg_fmea_headers_updated_at]
ON [quality].[fmea_headers] AFTER UPDATE AS
BEGIN SET NOCOUNT ON;
    UPDATE t SET t.updated_at = SYSDATETIME()
    FROM quality.fmea_headers t INNER JOIN inserted i ON t.fmea_id = i.fmea_id;
END;
' 
GO
ALTER TABLE [quality].[fmea_headers] ENABLE TRIGGER [trg_fmea_headers_updated_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[fmea_items]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[fmea_items](
	[item_id] [int] IDENTITY(1,1) NOT NULL,
	[fmea_id] [int] NOT NULL,
	[item_number] [int] NOT NULL,
	[process_step] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[function_requirement] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[failure_mode] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[failure_effect] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[failure_cause] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[severity] [tinyint] NOT NULL,
	[occurrence] [tinyint] NOT NULL,
	[detection] [tinyint] NOT NULL,
	[rpn]  AS ((CONVERT([int],[severity])*CONVERT([int],[occurrence]))*CONVERT([int],[detection])) PERSISTED,
	[ap_level] [nvarchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[current_controls_prevention] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[current_controls_detection] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[recommended_action] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[target_date] [date] NULL,
	[action_taken] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[new_severity] [tinyint] NULL,
	[new_occurrence] [tinyint] NULL,
	[new_detection] [tinyint] NULL,
	[new_rpn]  AS ((isnull(CONVERT([int],[new_severity]),(0))*isnull(CONVERT([int],[new_occurrence]),(0)))*isnull(CONVERT([int],[new_detection]),(0))) PERSISTED,
	[action_completed_at] [datetime2](7) NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[responsible_id] [uniqueidentifier] NULL,
	[is_demo_data] [bit] NOT NULL,
	[failure_mode_id] [uniqueidentifier] NULL,
PRIMARY KEY CLUSTERED 
(
	[item_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF, DATA_COMPRESSION = ROW) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[fmea_items]') AND name = N'IX_fmea_items_fmea')
CREATE NONCLUSTERED INDEX [IX_fmea_items_fmea] ON [quality].[fmea_items]
(
	[fmea_id] ASC,
	[item_number] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[fmea_items]') AND name = N'IX_fmea_items_responsible_id_fk')
CREATE NONCLUSTERED INDEX [IX_fmea_items_responsible_id_fk] ON [quality].[fmea_items]
(
	[responsible_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ARITHABORT ON
SET CONCAT_NULL_YIELDS_NULL ON
SET QUOTED_IDENTIFIER ON
SET ANSI_NULLS ON
SET ANSI_PADDING ON
SET ANSI_WARNINGS ON
SET NUMERIC_ROUNDABORT OFF

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[fmea_items]') AND name = N'IX_fmea_items_rpn')
CREATE NONCLUSTERED INDEX [IX_fmea_items_rpn] ON [quality].[fmea_items]
(
	[rpn] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__fmea_item__ap_le__116B5A52]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[fmea_items] ADD  DEFAULT ('L') FOR [ap_level]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__fmea_item__creat__16300F6F]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[fmea_items] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__fmea_item__creat__1C748F58]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[fmea_items] ADD  DEFAULT (suser_sname()) FOR [created_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__fmea_item__modif__5ECD2DF1]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[fmea_items] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__fmea_item__modif__1E5CD7CA]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[fmea_items] ADD  DEFAULT (suser_sname()) FOR [modified_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__fmea_item__is_de__72B5C1BB]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[fmea_items] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_fmea_items_header]') AND parent_object_id = OBJECT_ID(N'[quality].[fmea_items]'))
ALTER TABLE [quality].[fmea_items]  WITH CHECK ADD  CONSTRAINT [FK_fmea_items_header] FOREIGN KEY([fmea_id])
REFERENCES [quality].[fmea_headers] ([fmea_id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_fmea_items_header]') AND parent_object_id = OBJECT_ID(N'[quality].[fmea_items]'))
ALTER TABLE [quality].[fmea_items] CHECK CONSTRAINT [FK_fmea_items_header]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_fmea_items_responsible_id]') AND parent_object_id = OBJECT_ID(N'[quality].[fmea_items]'))
ALTER TABLE [quality].[fmea_items]  WITH CHECK ADD  CONSTRAINT [FK_fmea_items_responsible_id] FOREIGN KEY([responsible_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_fmea_items_responsible_id]') AND parent_object_id = OBJECT_ID(N'[quality].[fmea_items]'))
ALTER TABLE [quality].[fmea_items] CHECK CONSTRAINT [FK_fmea_items_responsible_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK__fmea_item__ap_le__125F7E8B]') AND parent_object_id = OBJECT_ID(N'[quality].[fmea_items]'))
ALTER TABLE [quality].[fmea_items]  WITH CHECK ADD CHECK  (([ap_level]='L' OR [ap_level]='M' OR [ap_level]='H'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK__fmea_item__detec__10773619]') AND parent_object_id = OBJECT_ID(N'[quality].[fmea_items]'))
ALTER TABLE [quality].[fmea_items]  WITH CHECK ADD CHECK  (([detection]>=(1) AND [detection]<=(10)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK__fmea_item__new_d__153BEB36]') AND parent_object_id = OBJECT_ID(N'[quality].[fmea_items]'))
ALTER TABLE [quality].[fmea_items]  WITH CHECK ADD CHECK  (([new_detection]>=(1) AND [new_detection]<=(10)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK__fmea_item__new_o__1447C6FD]') AND parent_object_id = OBJECT_ID(N'[quality].[fmea_items]'))
ALTER TABLE [quality].[fmea_items]  WITH CHECK ADD CHECK  (([new_occurrence]>=(1) AND [new_occurrence]<=(10)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK__fmea_item__new_s__1353A2C4]') AND parent_object_id = OBJECT_ID(N'[quality].[fmea_items]'))
ALTER TABLE [quality].[fmea_items]  WITH CHECK ADD CHECK  (([new_severity]>=(1) AND [new_severity]<=(10)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK__fmea_item__occur__0F8311E0]') AND parent_object_id = OBJECT_ID(N'[quality].[fmea_items]'))
ALTER TABLE [quality].[fmea_items]  WITH CHECK ADD CHECK  (([occurrence]>=(1) AND [occurrence]<=(10)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK__fmea_item__sever__0E8EEDA7]') AND parent_object_id = OBJECT_ID(N'[quality].[fmea_items]'))
ALTER TABLE [quality].[fmea_items]  WITH CHECK ADD CHECK  (([severity]>=(1) AND [severity]<=(10)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_fmea_items_item_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[quality].[fmea_items]'))
ALTER TABLE [quality].[fmea_items]  WITH CHECK ADD  CONSTRAINT [CK_fmea_items_item_number_nonneg] CHECK  (([item_number] IS NULL OR [item_number]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_fmea_items_item_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[quality].[fmea_items]'))
ALTER TABLE [quality].[fmea_items] CHECK CONSTRAINT [CK_fmea_items_item_number_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_fmea_items_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_fmea_items_audit] ON [quality].[fmea_items] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''fmea_items'', @op, SYSTEM_USER, ''quality'';
END' 
GO
ALTER TABLE [quality].[fmea_items] ENABLE TRIGGER [tr_fmea_items_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_fmea_items_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_fmea_items_modified_at] ON [quality].[fmea_items] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[fmea_items] t
        INNER JOIN inserted i ON i.[item_id] = t.[item_id];
    END
END' 
GO
ALTER TABLE [quality].[fmea_items] ENABLE TRIGGER [TR_fmea_items_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_fmea_items]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_fmea_items] ON [quality].[fmea_items]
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
                    ''quality.fmea_items'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[fmea_items] ENABLE TRIGGER [trg_audit_quality_fmea_items]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[gate_definitions]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[gate_definitions](
	[id] [int] IDENTITY(1,1) NOT NULL,
	[gate_code] [varchar](40) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[gate_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[gate_level] [int] NOT NULL,
	[gate_order] [int] NOT NULL,
	[entity_types] [varchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[required_for_production] [bit] NOT NULL,
	[evaluation_source] [varchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_gate_def_code] UNIQUE NONCLUSTERED 
(
	[gate_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__gate_defi__entit__4AAF8FFD]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[gate_definitions] ADD  DEFAULT ('of') FOR [entity_types]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__gate_defi__requi__4BA3B436]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[gate_definitions] ADD  DEFAULT ((1)) FOR [required_for_production]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__gate_defi__is_ac__4C97D86F]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[gate_definitions] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__gate_defi__creat__4D8BFCA8]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[gate_definitions] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__gate_defi__modif__42BAFF28]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[gate_definitions] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__gate_defi__is_de__73A9E5F4]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[gate_definitions] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_gate_definitions_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_gate_definitions_audit] ON [quality].[gate_definitions]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = (SELECT TOP 1 id FROM inserted UNION ALL SELECT TOP 1 id FROM deleted)
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''gate_definitions'', ISNULL(@id, 0), @op, SYSTEM_USER, N''quality'')
        END' 
GO
ALTER TABLE [quality].[gate_definitions] ENABLE TRIGGER [tr_gate_definitions_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_gate_definitions_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_gate_definitions_modified_at] ON [quality].[gate_definitions] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[gate_definitions] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [quality].[gate_definitions] ENABLE TRIGGER [TR_gate_definitions_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_gate_definitions]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_gate_definitions] ON [quality].[gate_definitions]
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
                    ''quality.gate_definitions'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[gate_definitions] ENABLE TRIGGER [trg_audit_quality_gate_definitions]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[homologation_checklists]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[homologation_checklists](
	[id] [uniqueidentifier] NOT NULL,
	[die_id] [uniqueidentifier] NOT NULL,
	[product_id] [uniqueidentifier] NULL,
	[checklist_type] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[status] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[overall_result] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[created_by] [uniqueidentifier] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[approved_by] [uniqueidentifier] NULL,
	[approved_at] [datetime2](7) NULL,
	[notes] [nvarchar](2000) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
	[checklist_type_id] [uniqueidentifier] NULL,
 CONSTRAINT [PK_homologation_checklists] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[homologation_checklists]') AND name = N'idx_FK_quality_homologation_checklists_company')
CREATE NONCLUSTERED INDEX [idx_FK_quality_homologation_checklists_company] ON [quality].[homologation_checklists]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[homologation_checklists]') AND name = N'IX_homologation_checklists_approved_by')
CREATE NONCLUSTERED INDEX [IX_homologation_checklists_approved_by] ON [quality].[homologation_checklists]
(
	[approved_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[homologation_checklists]') AND name = N'IX_homologation_checklists_created_by')
CREATE NONCLUSTERED INDEX [IX_homologation_checklists_created_by] ON [quality].[homologation_checklists]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[homologation_checklists]') AND name = N'IX_homologation_checklists_die')
CREATE NONCLUSTERED INDEX [IX_homologation_checklists_die] ON [quality].[homologation_checklists]
(
	[die_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[homologation_checklists]') AND name = N'IX_homologation_checklists_product')
CREATE NONCLUSTERED INDEX [IX_homologation_checklists_product] ON [quality].[homologation_checklists]
(
	[product_id] ASC
)
WHERE ([is_active]=(1) AND [product_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[homologation_checklists]') AND name = N'IX_homologation_checklists_status')
CREATE NONCLUSTERED INDEX [IX_homologation_checklists_status] ON [quality].[homologation_checklists]
(
	[status] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__homologation__id__69DC8BE5]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[homologation_checklists] ADD  DEFAULT (newid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__homologat__check__6BC4D457]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[homologation_checklists] ADD  DEFAULT ('homologacion_inicial') FOR [checklist_type]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__homologat__statu__6CB8F890]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[homologation_checklists] ADD  DEFAULT ('en_curso') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__homologat__creat__37144252]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[homologation_checklists] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__homologat__is_ac__6EA14102]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[homologation_checklists] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__homologat__modif__3808668B]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[homologation_checklists] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__homologat__is_de__749E0A2D]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[homologation_checklists] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_homologation_checklists_approved_by]') AND parent_object_id = OBJECT_ID(N'[quality].[homologation_checklists]'))
ALTER TABLE [quality].[homologation_checklists]  WITH CHECK ADD  CONSTRAINT [FK_homologation_checklists_approved_by] FOREIGN KEY([approved_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_homologation_checklists_approved_by]') AND parent_object_id = OBJECT_ID(N'[quality].[homologation_checklists]'))
ALTER TABLE [quality].[homologation_checklists] CHECK CONSTRAINT [FK_homologation_checklists_approved_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_homologation_checklists_created_by]') AND parent_object_id = OBJECT_ID(N'[quality].[homologation_checklists]'))
ALTER TABLE [quality].[homologation_checklists]  WITH CHECK ADD  CONSTRAINT [FK_homologation_checklists_created_by] FOREIGN KEY([created_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_homologation_checklists_created_by]') AND parent_object_id = OBJECT_ID(N'[quality].[homologation_checklists]'))
ALTER TABLE [quality].[homologation_checklists] CHECK CONSTRAINT [FK_homologation_checklists_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_homologation_checklists_die]') AND parent_object_id = OBJECT_ID(N'[quality].[homologation_checklists]'))
ALTER TABLE [quality].[homologation_checklists]  WITH CHECK ADD  CONSTRAINT [FK_homologation_checklists_die] FOREIGN KEY([die_id])
REFERENCES [engineering].[dies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_homologation_checklists_die]') AND parent_object_id = OBJECT_ID(N'[quality].[homologation_checklists]'))
ALTER TABLE [quality].[homologation_checklists] CHECK CONSTRAINT [FK_homologation_checklists_die]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_homologation_checklists_product_id]') AND parent_object_id = OBJECT_ID(N'[quality].[homologation_checklists]'))
ALTER TABLE [quality].[homologation_checklists]  WITH CHECK ADD  CONSTRAINT [FK_homologation_checklists_product_id] FOREIGN KEY([product_id])
REFERENCES [engineering].[products] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_homologation_checklists_product_id]') AND parent_object_id = OBJECT_ID(N'[quality].[homologation_checklists]'))
ALTER TABLE [quality].[homologation_checklists] CHECK CONSTRAINT [FK_homologation_checklists_product_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_homologation_checklists_company]') AND parent_object_id = OBJECT_ID(N'[quality].[homologation_checklists]'))
ALTER TABLE [quality].[homologation_checklists]  WITH CHECK ADD  CONSTRAINT [FK_quality_homologation_checklists_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_homologation_checklists_company]') AND parent_object_id = OBJECT_ID(N'[quality].[homologation_checklists]'))
ALTER TABLE [quality].[homologation_checklists] CHECK CONSTRAINT [FK_quality_homologation_checklists_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_homologation_checklists_result]') AND parent_object_id = OBJECT_ID(N'[quality].[homologation_checklists]'))
ALTER TABLE [quality].[homologation_checklists]  WITH CHECK ADD  CONSTRAINT [CK_homologation_checklists_result] CHECK  (([overall_result] IS NULL OR ([overall_result]='condicional' OR [overall_result]='rechazado' OR [overall_result]='aprobado')))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_homologation_checklists_result]') AND parent_object_id = OBJECT_ID(N'[quality].[homologation_checklists]'))
ALTER TABLE [quality].[homologation_checklists] CHECK CONSTRAINT [CK_homologation_checklists_result]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_homologation_checklists_status]') AND parent_object_id = OBJECT_ID(N'[quality].[homologation_checklists]'))
ALTER TABLE [quality].[homologation_checklists]  WITH CHECK ADD  CONSTRAINT [CK_homologation_checklists_status] CHECK  (([status]='cancelado' OR [status]='rechazado' OR [status]='aprobado' OR [status]='pendiente_aprobacion' OR [status]='en_curso'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_homologation_checklists_status]') AND parent_object_id = OBJECT_ID(N'[quality].[homologation_checklists]'))
ALTER TABLE [quality].[homologation_checklists] CHECK CONSTRAINT [CK_homologation_checklists_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_homologation_checklists_type]') AND parent_object_id = OBJECT_ID(N'[quality].[homologation_checklists]'))
ALTER TABLE [quality].[homologation_checklists]  WITH CHECK ADD  CONSTRAINT [CK_homologation_checklists_type] CHECK  (([checklist_type]='cambio_proveedor' OR [checklist_type]='cambio_material' OR [checklist_type]='modificacion' OR [checklist_type]='revalidacion' OR [checklist_type]='homologacion_inicial'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_homologation_checklists_type]') AND parent_object_id = OBJECT_ID(N'[quality].[homologation_checklists]'))
ALTER TABLE [quality].[homologation_checklists] CHECK CONSTRAINT [CK_homologation_checklists_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_homologation_checklists_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_homologation_checklists_audit] ON [quality].[homologation_checklists]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''homologation_checklists'', @id, @op, SYSTEM_USER, N''quality'')
        END' 
GO
ALTER TABLE [quality].[homologation_checklists] ENABLE TRIGGER [tr_homologation_checklists_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_homologation_checklists_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_homologation_checklists_modified_at] ON [quality].[homologation_checklists] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[homologation_checklists] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [quality].[homologation_checklists] ENABLE TRIGGER [TR_homologation_checklists_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_homologation_checklists]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_homologation_checklists] ON [quality].[homologation_checklists]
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
                    ''quality.homologation_checklists'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[homologation_checklists] ENABLE TRIGGER [trg_audit_quality_homologation_checklists]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[homologation_items]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[homologation_items](
	[id] [uniqueidentifier] NOT NULL,
	[checklist_id] [uniqueidentifier] NOT NULL,
	[item_number] [int] NOT NULL,
	[category] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[specification] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[result] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[verified_by] [uniqueidentifier] NULL,
	[verified_at] [datetime2](7) NULL,
	[evidence_file_path] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[notes] [nvarchar](1000) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [PK_homologation_items] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_homologation_items_number] UNIQUE NONCLUSTERED 
(
	[checklist_id] ASC,
	[item_number] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[homologation_items]') AND name = N'IX_homologation_items_category')
CREATE NONCLUSTERED INDEX [IX_homologation_items_category] ON [quality].[homologation_items]
(
	[category] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[homologation_items]') AND name = N'IX_homologation_items_checklist')
CREATE NONCLUSTERED INDEX [IX_homologation_items_checklist] ON [quality].[homologation_items]
(
	[checklist_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[homologation_items]') AND name = N'IX_homologation_items_verified_by')
CREATE NONCLUSTERED INDEX [IX_homologation_items_verified_by] ON [quality].[homologation_items]
(
	[verified_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__homologation__id__782AAB3C]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[homologation_items] ADD  DEFAULT (newid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__homologat__resul__791ECF75]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[homologation_items] ADD  DEFAULT ('pendiente') FOR [result]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__homologat__is_ac__7A12F3AE]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[homologation_items] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__homologat__creat__76ED3997]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[homologation_items] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__homologat__modif__5B51A2C8]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[homologation_items] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__homologat__is_de__75922E66]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[homologation_items] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_homologation_items_checklist]') AND parent_object_id = OBJECT_ID(N'[quality].[homologation_items]'))
ALTER TABLE [quality].[homologation_items]  WITH CHECK ADD  CONSTRAINT [FK_homologation_items_checklist] FOREIGN KEY([checklist_id])
REFERENCES [quality].[homologation_checklists] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_homologation_items_checklist]') AND parent_object_id = OBJECT_ID(N'[quality].[homologation_items]'))
ALTER TABLE [quality].[homologation_items] CHECK CONSTRAINT [FK_homologation_items_checklist]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_homologation_items_verified_by]') AND parent_object_id = OBJECT_ID(N'[quality].[homologation_items]'))
ALTER TABLE [quality].[homologation_items]  WITH CHECK ADD  CONSTRAINT [FK_homologation_items_verified_by] FOREIGN KEY([verified_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_homologation_items_verified_by]') AND parent_object_id = OBJECT_ID(N'[quality].[homologation_items]'))
ALTER TABLE [quality].[homologation_items] CHECK CONSTRAINT [FK_homologation_items_verified_by]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_homologation_items_category]') AND parent_object_id = OBJECT_ID(N'[quality].[homologation_items]'))
ALTER TABLE [quality].[homologation_items]  WITH CHECK ADD  CONSTRAINT [CK_homologation_items_category] CHECK  (([category]='documentacion' OR [category]='calidad_pieza' OR [category]='prueba_estampado' OR [category]='ajuste' OR [category]='material' OR [category]='dimensional'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_homologation_items_category]') AND parent_object_id = OBJECT_ID(N'[quality].[homologation_items]'))
ALTER TABLE [quality].[homologation_items] CHECK CONSTRAINT [CK_homologation_items_category]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_homologation_items_item_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[quality].[homologation_items]'))
ALTER TABLE [quality].[homologation_items]  WITH CHECK ADD  CONSTRAINT [CK_homologation_items_item_number_nonneg] CHECK  (([item_number] IS NULL OR [item_number]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_homologation_items_item_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[quality].[homologation_items]'))
ALTER TABLE [quality].[homologation_items] CHECK CONSTRAINT [CK_homologation_items_item_number_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_homologation_items_result]') AND parent_object_id = OBJECT_ID(N'[quality].[homologation_items]'))
ALTER TABLE [quality].[homologation_items]  WITH CHECK ADD  CONSTRAINT [CK_homologation_items_result] CHECK  (([result]='no_aplica' OR [result]='condicional' OR [result]='rechazado' OR [result]='aprobado' OR [result]='pendiente'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_homologation_items_result]') AND parent_object_id = OBJECT_ID(N'[quality].[homologation_items]'))
ALTER TABLE [quality].[homologation_items] CHECK CONSTRAINT [CK_homologation_items_result]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_homologation_items_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_homologation_items_audit] ON [quality].[homologation_items]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''homologation_items'', @id, @op, SYSTEM_USER, N''quality'')
        END' 
GO
ALTER TABLE [quality].[homologation_items] ENABLE TRIGGER [tr_homologation_items_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_homologation_items_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_homologation_items_modified_at] ON [quality].[homologation_items] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[homologation_items] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [quality].[homologation_items] ENABLE TRIGGER [TR_homologation_items_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_homologation_items]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_homologation_items] ON [quality].[homologation_items]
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
                    ''quality.homologation_items'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[homologation_items] ENABLE TRIGGER [trg_audit_quality_homologation_items]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[homologation_template_items]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[homologation_template_items](
	[id] [uniqueidentifier] NOT NULL,
	[item_number] [int] NOT NULL,
	[category] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[specification] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [PK_homologation_template_items] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__homologation__id__00BFF13D]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[homologation_template_items] ADD  DEFAULT (newid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__homologat__is_ac__01B41576]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[homologation_template_items] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__homologat__creat__77E15DD0]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[homologation_template_items] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__homologat__modif__77EDE176]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[homologation_template_items] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__homologat__is_de__7686529F]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[homologation_template_items] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_homologation_template_category]') AND parent_object_id = OBJECT_ID(N'[quality].[homologation_template_items]'))
ALTER TABLE [quality].[homologation_template_items]  WITH CHECK ADD  CONSTRAINT [CK_homologation_template_category] CHECK  (([category]='documentacion' OR [category]='calidad_pieza' OR [category]='prueba_estampado' OR [category]='ajuste' OR [category]='material' OR [category]='dimensional'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_homologation_template_category]') AND parent_object_id = OBJECT_ID(N'[quality].[homologation_template_items]'))
ALTER TABLE [quality].[homologation_template_items] CHECK CONSTRAINT [CK_homologation_template_category]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_homologation_template_items_item_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[quality].[homologation_template_items]'))
ALTER TABLE [quality].[homologation_template_items]  WITH CHECK ADD  CONSTRAINT [CK_homologation_template_items_item_number_nonneg] CHECK  (([item_number] IS NULL OR [item_number]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_homologation_template_items_item_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[quality].[homologation_template_items]'))
ALTER TABLE [quality].[homologation_template_items] CHECK CONSTRAINT [CK_homologation_template_items_item_number_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_homologation_template_items_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_homologation_template_items_audit] ON [quality].[homologation_template_items]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''homologation_template_items'', @id, @op, SYSTEM_USER, N''quality'')
        END' 
GO
ALTER TABLE [quality].[homologation_template_items] ENABLE TRIGGER [tr_homologation_template_items_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_homologation_template_items_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_homologation_template_items_modified_at] ON [quality].[homologation_template_items] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[homologation_template_items] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [quality].[homologation_template_items] ENABLE TRIGGER [TR_homologation_template_items_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_homologation_template_items]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_homologation_template_items] ON [quality].[homologation_template_items]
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
                    ''quality.homologation_template_items'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[homologation_template_items] ENABLE TRIGGER [trg_audit_quality_homologation_template_items]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[incoming_inspections]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[incoming_inspections](
	[id] [uniqueidentifier] NOT NULL,
	[inspection_code] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[supplier_id] [uniqueidentifier] NULL,
	[purchase_order_id] [uniqueidentifier] NULL,
	[material_type] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[lot_number] [varchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[quantity_received] [int] NULL,
	[quantity_inspected] [int] NULL,
	[quantity_accepted] [int] NULL,
	[quantity_rejected] [int] NULL,
	[inspection_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[result] [varchar](15) COLLATE Modern_Spanish_CI_AS NULL,
	[inspector_id] [uniqueidentifier] NULL,
	[inspected_at] [datetime2](7) NULL,
	[certificate_ok] [bit] NULL,
	[hardness_ok] [bit] NULL,
	[dimensions_ok] [bit] NULL,
	[visual_ok] [bit] NULL,
	[notes] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[nc_id] [uniqueidentifier] NULL,
	[created_at] [datetime2](3) NOT NULL,
	[is_active] [bit] NULL,
	[company_id] [uniqueidentifier] NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_demo_data] [bit] NOT NULL,
	[material_type_id] [uniqueidentifier] NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
UNIQUE NONCLUSTERED 
(
	[inspection_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[incoming_inspections]') AND name = N'idx_FK_quality_incoming_inspections_company')
CREATE NONCLUSTERED INDEX [idx_FK_quality_incoming_inspections_company] ON [quality].[incoming_inspections]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[incoming_inspections]') AND name = N'IX_incoming_inspections_inspector_id_fk')
CREATE NONCLUSTERED INDEX [IX_incoming_inspections_inspector_id_fk] ON [quality].[incoming_inspections]
(
	[inspector_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[incoming_inspections]') AND name = N'IX_incoming_inspections_nc_id_fk')
CREATE NONCLUSTERED INDEX [IX_incoming_inspections_nc_id_fk] ON [quality].[incoming_inspections]
(
	[nc_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[incoming_inspections]') AND name = N'IX_incoming_inspections_purchase_order_id_fk')
CREATE NONCLUSTERED INDEX [IX_incoming_inspections_purchase_order_id_fk] ON [quality].[incoming_inspections]
(
	[purchase_order_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[incoming_inspections]') AND name = N'IX_incoming_inspections_supplier_id_fk')
CREATE NONCLUSTERED INDEX [IX_incoming_inspections_supplier_id_fk] ON [quality].[incoming_inspections]
(
	[supplier_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__incoming_ins__id__1CDDD855]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[incoming_inspections] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__incoming___inspe__2296B1AB]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[incoming_inspections] ADD  DEFAULT ('visual') FOR [inspection_type]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__incoming___certi__25731E56]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[incoming_inspections] ADD  DEFAULT ((0)) FOR [certificate_ok]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__incoming___creat__2667428F]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[incoming_inspections] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__incoming___is_ac__275B66C8]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[incoming_inspections] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__incoming___creat__2E933F93]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[incoming_inspections] ADD  DEFAULT (suser_sname()) FOR [created_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__incoming___modif__1CCA606A]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[incoming_inspections] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__incoming___modif__307B8805]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[incoming_inspections] ADD  DEFAULT (suser_sname()) FOR [modified_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__incoming___is_de__777A76D8]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[incoming_inspections] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_incoming_inspections_inspector_id]') AND parent_object_id = OBJECT_ID(N'[quality].[incoming_inspections]'))
ALTER TABLE [quality].[incoming_inspections]  WITH CHECK ADD  CONSTRAINT [FK_incoming_inspections_inspector_id] FOREIGN KEY([inspector_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_incoming_inspections_inspector_id]') AND parent_object_id = OBJECT_ID(N'[quality].[incoming_inspections]'))
ALTER TABLE [quality].[incoming_inspections] CHECK CONSTRAINT [FK_incoming_inspections_inspector_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_incoming_inspections_nc_id]') AND parent_object_id = OBJECT_ID(N'[quality].[incoming_inspections]'))
ALTER TABLE [quality].[incoming_inspections]  WITH CHECK ADD  CONSTRAINT [FK_incoming_inspections_nc_id] FOREIGN KEY([nc_id])
REFERENCES [quality].[non_conformances] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_incoming_inspections_nc_id]') AND parent_object_id = OBJECT_ID(N'[quality].[incoming_inspections]'))
ALTER TABLE [quality].[incoming_inspections] CHECK CONSTRAINT [FK_incoming_inspections_nc_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_incoming_inspections_purchase_order_id]') AND parent_object_id = OBJECT_ID(N'[quality].[incoming_inspections]'))
ALTER TABLE [quality].[incoming_inspections]  WITH CHECK ADD  CONSTRAINT [FK_incoming_inspections_purchase_order_id] FOREIGN KEY([purchase_order_id])
REFERENCES [procurement].[purchase_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_incoming_inspections_purchase_order_id]') AND parent_object_id = OBJECT_ID(N'[quality].[incoming_inspections]'))
ALTER TABLE [quality].[incoming_inspections] CHECK CONSTRAINT [FK_incoming_inspections_purchase_order_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_incoming_inspections_supplier_id_to_suppliers]') AND parent_object_id = OBJECT_ID(N'[quality].[incoming_inspections]'))
ALTER TABLE [quality].[incoming_inspections]  WITH CHECK ADD  CONSTRAINT [FK_incoming_inspections_supplier_id_to_suppliers] FOREIGN KEY([supplier_id])
REFERENCES [master].[suppliers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_incoming_inspections_supplier_id_to_suppliers]') AND parent_object_id = OBJECT_ID(N'[quality].[incoming_inspections]'))
ALTER TABLE [quality].[incoming_inspections] CHECK CONSTRAINT [FK_incoming_inspections_supplier_id_to_suppliers]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_incoming_inspections_company]') AND parent_object_id = OBJECT_ID(N'[quality].[incoming_inspections]'))
ALTER TABLE [quality].[incoming_inspections]  WITH CHECK ADD  CONSTRAINT [FK_quality_incoming_inspections_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_incoming_inspections_company]') AND parent_object_id = OBJECT_ID(N'[quality].[incoming_inspections]'))
ALTER TABLE [quality].[incoming_inspections] CHECK CONSTRAINT [FK_quality_incoming_inspections_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_ii_qty_accepted]') AND parent_object_id = OBJECT_ID(N'[quality].[incoming_inspections]'))
ALTER TABLE [quality].[incoming_inspections]  WITH CHECK ADD  CONSTRAINT [CK_ii_qty_accepted] CHECK  (([quantity_accepted]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_ii_qty_accepted]') AND parent_object_id = OBJECT_ID(N'[quality].[incoming_inspections]'))
ALTER TABLE [quality].[incoming_inspections] CHECK CONSTRAINT [CK_ii_qty_accepted]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_ii_qty_inspected]') AND parent_object_id = OBJECT_ID(N'[quality].[incoming_inspections]'))
ALTER TABLE [quality].[incoming_inspections]  WITH CHECK ADD  CONSTRAINT [CK_ii_qty_inspected] CHECK  (([quantity_inspected]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_ii_qty_inspected]') AND parent_object_id = OBJECT_ID(N'[quality].[incoming_inspections]'))
ALTER TABLE [quality].[incoming_inspections] CHECK CONSTRAINT [CK_ii_qty_inspected]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_ii_qty_received]') AND parent_object_id = OBJECT_ID(N'[quality].[incoming_inspections]'))
ALTER TABLE [quality].[incoming_inspections]  WITH CHECK ADD  CONSTRAINT [CK_ii_qty_received] CHECK  (([quantity_received]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_ii_qty_received]') AND parent_object_id = OBJECT_ID(N'[quality].[incoming_inspections]'))
ALTER TABLE [quality].[incoming_inspections] CHECK CONSTRAINT [CK_ii_qty_received]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_ii_qty_rejected]') AND parent_object_id = OBJECT_ID(N'[quality].[incoming_inspections]'))
ALTER TABLE [quality].[incoming_inspections]  WITH CHECK ADD  CONSTRAINT [CK_ii_qty_rejected] CHECK  (([quantity_rejected]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_ii_qty_rejected]') AND parent_object_id = OBJECT_ID(N'[quality].[incoming_inspections]'))
ALTER TABLE [quality].[incoming_inspections] CHECK CONSTRAINT [CK_ii_qty_rejected]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_ii_result]') AND parent_object_id = OBJECT_ID(N'[quality].[incoming_inspections]'))
ALTER TABLE [quality].[incoming_inspections]  WITH CHECK ADD  CONSTRAINT [CK_ii_result] CHECK  (([result] IS NULL OR ([result]='condicional' OR [result]='rechazado' OR [result]='aceptado')))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_ii_result]') AND parent_object_id = OBJECT_ID(N'[quality].[incoming_inspections]'))
ALTER TABLE [quality].[incoming_inspections] CHECK CONSTRAINT [CK_ii_result]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_ii_type]') AND parent_object_id = OBJECT_ID(N'[quality].[incoming_inspections]'))
ALTER TABLE [quality].[incoming_inspections]  WITH CHECK ADD  CONSTRAINT [CK_ii_type] CHECK  (([inspection_type]='ensayo' OR [inspection_type]='certificado' OR [inspection_type]='dimensional' OR [inspection_type]='visual'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_ii_type]') AND parent_object_id = OBJECT_ID(N'[quality].[incoming_inspections]'))
ALTER TABLE [quality].[incoming_inspections] CHECK CONSTRAINT [CK_ii_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_incoming_inspections_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_incoming_inspections_audit] ON [quality].[incoming_inspections] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''incoming_inspections'', @op, SYSTEM_USER, ''quality'';
END' 
GO
ALTER TABLE [quality].[incoming_inspections] ENABLE TRIGGER [tr_incoming_inspections_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_incoming_inspections_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_incoming_inspections_modified_at] ON [quality].[incoming_inspections] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[incoming_inspections] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [quality].[incoming_inspections] ENABLE TRIGGER [TR_incoming_inspections_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_incoming_inspections]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_incoming_inspections] ON [quality].[incoming_inspections]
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
                    ''quality.incoming_inspections'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[incoming_inspections] ENABLE TRIGGER [trg_audit_quality_incoming_inspections]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[incoming_parameters]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[incoming_parameters](
	[id] [uniqueidentifier] NOT NULL,
	[inspection_id] [uniqueidentifier] NOT NULL,
	[parameter_name] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[nominal_value] [decimal](12, 4) NULL,
	[tolerance_plus] [decimal](8, 4) NULL,
	[tolerance_minus] [decimal](8, 4) NULL,
	[measured_value] [decimal](12, 4) NULL,
	[unit] [varchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[result] [varchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[incoming_parameters]') AND name = N'IX_ip_inspection')
CREATE NONCLUSTERED INDEX [IX_ip_inspection] ON [quality].[incoming_parameters]
(
	[inspection_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__incoming_par__id__2A37D373]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[incoming_parameters] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__incoming_p__unit__2B2BF7AC]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[incoming_parameters] ADD  DEFAULT ('mm') FOR [unit]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__incoming___creat__4F3F3AF0]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[incoming_parameters] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__incoming___modif__499D06E1]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[incoming_parameters] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_ip_inspection]') AND parent_object_id = OBJECT_ID(N'[quality].[incoming_parameters]'))
ALTER TABLE [quality].[incoming_parameters]  WITH CHECK ADD  CONSTRAINT [FK_ip_inspection] FOREIGN KEY([inspection_id])
REFERENCES [quality].[incoming_inspections] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_ip_inspection]') AND parent_object_id = OBJECT_ID(N'[quality].[incoming_parameters]'))
ALTER TABLE [quality].[incoming_parameters] CHECK CONSTRAINT [FK_ip_inspection]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_ip_result]') AND parent_object_id = OBJECT_ID(N'[quality].[incoming_parameters]'))
ALTER TABLE [quality].[incoming_parameters]  WITH CHECK ADD  CONSTRAINT [CK_ip_result] CHECK  (([result] IS NULL OR ([result]='nok' OR [result]='ok')))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_ip_result]') AND parent_object_id = OBJECT_ID(N'[quality].[incoming_parameters]'))
ALTER TABLE [quality].[incoming_parameters] CHECK CONSTRAINT [CK_ip_result]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_incoming_parameters_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_incoming_parameters_audit] ON [quality].[incoming_parameters]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''incoming_parameters'', @id, @op, SYSTEM_USER, N''quality'')
        END' 
GO
ALTER TABLE [quality].[incoming_parameters] ENABLE TRIGGER [tr_incoming_parameters_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_incoming_parameters_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_incoming_parameters_modified_at] ON [quality].[incoming_parameters] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[incoming_parameters] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [quality].[incoming_parameters] ENABLE TRIGGER [TR_incoming_parameters_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_incoming_parameters]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_incoming_parameters] ON [quality].[incoming_parameters]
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
                    ''quality.incoming_parameters'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[incoming_parameters] ENABLE TRIGGER [trg_audit_quality_incoming_parameters]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[internal_audits]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[internal_audits](
	[id] [uniqueidentifier] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[audit_ref] [varchar](40) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[program_line_id] [uniqueidentifier] NULL,
	[standard_code] [varchar](40) COLLATE Modern_Spanish_CI_AS NULL,
	[area] [nvarchar](150) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[auditor_id] [uniqueidentifier] NULL,
	[auditee_id] [uniqueidentifier] NULL,
	[audit_date] [date] NOT NULL,
	[result] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[findings_count] [int] NULL,
	[summary] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[audit_id] [uniqueidentifier] NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[approved_by] [uniqueidentifier] NULL,
	[approved_at] [datetime2](7) NULL,
	[is_demo_data] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [uniqueidentifier] NULL,
	[mgmt_system] [varchar](15) COLLATE Modern_Spanish_CI_AS NOT NULL,
 CONSTRAINT [PK_iaudit] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[internal_audits]') AND name = N'IX_iaudit_company_date')
CREATE NONCLUSTERED INDEX [IX_iaudit_company_date] ON [quality].[internal_audits]
(
	[company_id] ASC,
	[audit_date] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_iaudit_id]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[internal_audits] ADD  CONSTRAINT [DF_iaudit_id]  DEFAULT (newid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_iaudit_status]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[internal_audits] ADD  CONSTRAINT [DF_iaudit_status]  DEFAULT ('draft') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_iaudit_demo]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[internal_audits] ADD  CONSTRAINT [DF_iaudit_demo]  DEFAULT ((0)) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_iaudit_created]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[internal_audits] ADD  CONSTRAINT [DF_iaudit_created]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_iaudit_sys]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[internal_audits] ADD  CONSTRAINT [DF_iaudit_sys]  DEFAULT ('CALIDAD') FOR [mgmt_system]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_iaudit_progline]') AND parent_object_id = OBJECT_ID(N'[quality].[internal_audits]'))
ALTER TABLE [quality].[internal_audits]  WITH CHECK ADD  CONSTRAINT [FK_iaudit_progline] FOREIGN KEY([program_line_id])
REFERENCES [quality].[audit_program_lines] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_iaudit_progline]') AND parent_object_id = OBJECT_ID(N'[quality].[internal_audits]'))
ALTER TABLE [quality].[internal_audits] CHECK CONSTRAINT [FK_iaudit_progline]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_iaudit_result]') AND parent_object_id = OBJECT_ID(N'[quality].[internal_audits]'))
ALTER TABLE [quality].[internal_audits]  WITH CHECK ADD  CONSTRAINT [CK_iaudit_result] CHECK  (([result] IS NULL OR ([result]='observaciones' OR [result]='no_conforme' OR [result]='conforme')))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_iaudit_result]') AND parent_object_id = OBJECT_ID(N'[quality].[internal_audits]'))
ALTER TABLE [quality].[internal_audits] CHECK CONSTRAINT [CK_iaudit_result]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_iaudit_status]') AND parent_object_id = OBJECT_ID(N'[quality].[internal_audits]'))
ALTER TABLE [quality].[internal_audits]  WITH CHECK ADD  CONSTRAINT [CK_iaudit_status] CHECK  (([status]='closed' OR [status]='approved' OR [status]='draft'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_iaudit_status]') AND parent_object_id = OBJECT_ID(N'[quality].[internal_audits]'))
ALTER TABLE [quality].[internal_audits] CHECK CONSTRAINT [CK_iaudit_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_iaudit_sys]') AND parent_object_id = OBJECT_ID(N'[quality].[internal_audits]'))
ALTER TABLE [quality].[internal_audits]  WITH CHECK ADD  CONSTRAINT [CK_iaudit_sys] CHECK  (([mgmt_system]='ENERGIA' OR [mgmt_system]='AMBIENTAL' OR [mgmt_system]='SST' OR [mgmt_system]='SGSI' OR [mgmt_system]='CALIDAD'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_iaudit_sys]') AND parent_object_id = OBJECT_ID(N'[quality].[internal_audits]'))
ALTER TABLE [quality].[internal_audits] CHECK CONSTRAINT [CK_iaudit_sys]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_internal_audits]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[trg_audit_quality_internal_audits] ON [quality].[internal_audits]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''quality.internal_audits'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [quality].[internal_audits] ENABLE TRIGGER [trg_audit_quality_internal_audits]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[lab_accreditations]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[lab_accreditations](
	[id] [uniqueidentifier] NOT NULL,
	[lab_code] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[lab_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[lab_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[accreditation_body] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[accreditation_number] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[accreditation_scope] [nvarchar](1000) COLLATE Modern_Spanish_CI_AS NULL,
	[accredited] [bit] NULL,
	[accreditation_date] [datetime2](7) NULL,
	[accreditation_expiry] [datetime2](7) NULL,
	[quality_manager] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[technical_manager] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[location] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NULL,
	[is_active] [bit] NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
UNIQUE NONCLUSTERED 
(
	[lab_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[lab_accreditations]') AND name = N'idx_FK_quality_lab_accreditations_company')
CREATE NONCLUSTERED INDEX [idx_FK_quality_lab_accreditations_company] ON [quality].[lab_accreditations]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__lab_accredit__id__4749136D]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[lab_accreditations] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__lab_accre__lab_t__483D37A6]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[lab_accreditations] ADD  DEFAULT ('internal') FOR [lab_type]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__lab_accre__accre__4A258018]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[lab_accreditations] ADD  DEFAULT ((0)) FOR [accredited]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__lab_accre__is_ac__4B19A451]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[lab_accreditations] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__lab_accre__creat__4C0DC88A]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[lab_accreditations] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__lab_accre__modif__3378BB98]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[lab_accreditations] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__lab_accre__is_de__786E9B11]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[lab_accreditations] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_lab_accreditations_company]') AND parent_object_id = OBJECT_ID(N'[quality].[lab_accreditations]'))
ALTER TABLE [quality].[lab_accreditations]  WITH CHECK ADD  CONSTRAINT [FK_quality_lab_accreditations_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_lab_accreditations_company]') AND parent_object_id = OBJECT_ID(N'[quality].[lab_accreditations]'))
ALTER TABLE [quality].[lab_accreditations] CHECK CONSTRAINT [FK_quality_lab_accreditations_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK__lab_accre__lab_t__49315BDF]') AND parent_object_id = OBJECT_ID(N'[quality].[lab_accreditations]'))
ALTER TABLE [quality].[lab_accreditations]  WITH CHECK ADD CHECK  (([lab_type]='subcontracted' OR [lab_type]='external' OR [lab_type]='internal'))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_lab_accreditations_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_lab_accreditations_audit] ON [quality].[lab_accreditations]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''lab_accreditations'', @id, @op, SYSTEM_USER, N''quality'')
        END' 
GO
ALTER TABLE [quality].[lab_accreditations] ENABLE TRIGGER [tr_lab_accreditations_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_lab_accreditations_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_lab_accreditations_modified_at] ON [quality].[lab_accreditations] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[lab_accreditations] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [quality].[lab_accreditations] ENABLE TRIGGER [TR_lab_accreditations_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_lab_accreditations]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_lab_accreditations] ON [quality].[lab_accreditations]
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
                    ''quality.lab_accreditations'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[lab_accreditations] ENABLE TRIGGER [trg_audit_quality_lab_accreditations]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[lab_test_methods]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[lab_test_methods](
	[id] [uniqueidentifier] NOT NULL,
	[lab_id] [uniqueidentifier] NOT NULL,
	[method_code] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[method_name] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[standard_reference] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[measurement_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[equipment_required] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[personnel_qualification] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[measurement_uncertainty] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[validated] [bit] NULL,
	[validated_date] [datetime2](7) NULL,
	[is_active] [bit] NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[lab_test_methods]') AND name = N'IX_lab_methods_lab')
CREATE NONCLUSTERED INDEX [IX_lab_methods_lab] ON [quality].[lab_test_methods]
(
	[lab_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__lab_test_met__id__4EEA3535]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[lab_test_methods] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__lab_test___measu__50D27DA7]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[lab_test_methods] ADD  DEFAULT ('dimensional') FOR [measurement_type]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__lab_test___valid__52BAC619]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[lab_test_methods] ADD  DEFAULT ((0)) FOR [validated]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__lab_test___is_ac__53AEEA52]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[lab_test_methods] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__lab_test___creat__54A30E8B]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[lab_test_methods] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__lab_test___modif__57B61C0E]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[lab_test_methods] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK__lab_test___lab_i__4FDE596E]') AND parent_object_id = OBJECT_ID(N'[quality].[lab_test_methods]'))
ALTER TABLE [quality].[lab_test_methods]  WITH CHECK ADD FOREIGN KEY([lab_id])
REFERENCES [quality].[lab_accreditations] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK__lab_test___measu__51C6A1E0]') AND parent_object_id = OBJECT_ID(N'[quality].[lab_test_methods]'))
ALTER TABLE [quality].[lab_test_methods]  WITH CHECK ADD CHECK  (([measurement_type]='other' OR [measurement_type]='weight' OR [measurement_type]='visual' OR [measurement_type]='coating_thickness' OR [measurement_type]='compression' OR [measurement_type]='tensile' OR [measurement_type]='material_composition' OR [measurement_type]='surface_roughness' OR [measurement_type]='hardness' OR [measurement_type]='dimensional'))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_lab_test_methods_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_lab_test_methods_audit] ON [quality].[lab_test_methods]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''lab_test_methods'', @id, @op, SYSTEM_USER, N''quality'')
        END' 
GO
ALTER TABLE [quality].[lab_test_methods] ENABLE TRIGGER [tr_lab_test_methods_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_lab_test_methods_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_lab_test_methods_modified_at] ON [quality].[lab_test_methods] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[lab_test_methods] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [quality].[lab_test_methods] ENABLE TRIGGER [TR_lab_test_methods_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_lab_test_methods]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_lab_test_methods] ON [quality].[lab_test_methods]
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
                    ''quality.lab_test_methods'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[lab_test_methods] ENABLE TRIGGER [trg_audit_quality_lab_test_methods]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[layered_process_audits]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[layered_process_audits](
	[id] [uniqueidentifier] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[lpa_ref] [varchar](40) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[process_line] [nvarchar](150) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[machine_id] [uniqueidentifier] NULL,
	[layer] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[shift] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[auditor_id] [uniqueidentifier] NULL,
	[audit_date] [date] NOT NULL,
	[items_total] [int] NULL,
	[items_conform] [int] NULL,
	[items_nok] [int] NULL,
	[conformity_pct]  AS (case when [items_total]>(0) then CONVERT([decimal](5,2),((100.0)*[items_conform])/[items_total])  end) PERSISTED,
	[nc_summary] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[approved_by] [uniqueidentifier] NULL,
	[approved_at] [datetime2](7) NULL,
	[is_demo_data] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [uniqueidentifier] NULL,
 CONSTRAINT [PK_lpa] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[layered_process_audits]') AND name = N'IX_lpa_company_date')
CREATE NONCLUSTERED INDEX [IX_lpa_company_date] ON [quality].[layered_process_audits]
(
	[company_id] ASC,
	[audit_date] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_lpa_id]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[layered_process_audits] ADD  CONSTRAINT [DF_lpa_id]  DEFAULT (newid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_lpa_status]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[layered_process_audits] ADD  CONSTRAINT [DF_lpa_status]  DEFAULT ('draft') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_lpa_demo]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[layered_process_audits] ADD  CONSTRAINT [DF_lpa_demo]  DEFAULT ((0)) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_lpa_created]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[layered_process_audits] ADD  CONSTRAINT [DF_lpa_created]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_lpa_status]') AND parent_object_id = OBJECT_ID(N'[quality].[layered_process_audits]'))
ALTER TABLE [quality].[layered_process_audits]  WITH CHECK ADD  CONSTRAINT [CK_lpa_status] CHECK  (([status]='closed' OR [status]='approved' OR [status]='draft'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_lpa_status]') AND parent_object_id = OBJECT_ID(N'[quality].[layered_process_audits]'))
ALTER TABLE [quality].[layered_process_audits] CHECK CONSTRAINT [CK_lpa_status]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_layered_process_audits]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[trg_audit_quality_layered_process_audits] ON [quality].[layered_process_audits]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''quality.layered_process_audits'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [quality].[layered_process_audits] ENABLE TRIGGER [trg_audit_quality_layered_process_audits]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[lot_certificates]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[lot_certificates](
	[id] [uniqueidentifier] NOT NULL,
	[manufacturing_order_id] [uniqueidentifier] NOT NULL,
	[product_id] [uniqueidentifier] NULL,
	[customer_id] [uniqueidentifier] NULL,
	[certificate_number] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[lot_size] [int] NOT NULL,
	[inspected_quantity] [int] NOT NULL,
	[accepted_quantity] [int] NOT NULL,
	[rejected_quantity]  AS ([inspected_quantity]-[accepted_quantity]) PERSISTED,
	[result] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[certificate_file_path] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[certificate_sha256] [char](64) COLLATE Modern_Spanish_CI_AS NULL,
	[inspector_id] [uniqueidentifier] NOT NULL,
	[inspected_at] [datetime2](3) NOT NULL,
	[approved_by] [uniqueidentifier] NULL,
	[approved_at] [datetime2](3) NULL,
	[created_at] [datetime2](3) NOT NULL,
	[is_active] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [pk_lot_certs] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_cert_number] UNIQUE NONCLUSTERED 
(
	[certificate_number] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[lot_certificates]') AND name = N'ix_lc_mo')
CREATE NONCLUSTERED INDEX [ix_lc_mo] ON [quality].[lot_certificates]
(
	[manufacturing_order_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[lot_certificates]') AND name = N'IX_lot_certificates_approved_by')
CREATE NONCLUSTERED INDEX [IX_lot_certificates_approved_by] ON [quality].[lot_certificates]
(
	[approved_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[lot_certificates]') AND name = N'IX_lot_certificates_company_id')
CREATE NONCLUSTERED INDEX [IX_lot_certificates_company_id] ON [quality].[lot_certificates]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[lot_certificates]') AND name = N'IX_lot_certificates_customer_id')
CREATE NONCLUSTERED INDEX [IX_lot_certificates_customer_id] ON [quality].[lot_certificates]
(
	[customer_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[lot_certificates]') AND name = N'IX_lot_certificates_inspector_id')
CREATE NONCLUSTERED INDEX [IX_lot_certificates_inspector_id] ON [quality].[lot_certificates]
(
	[inspector_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[lot_certificates]') AND name = N'IX_lot_certificates_product_id')
CREATE NONCLUSTERED INDEX [IX_lot_certificates_product_id] ON [quality].[lot_certificates]
(
	[product_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[lot_certificates]') AND name = N'IX_quality_lot_certificates_created_at_part')
CREATE NONCLUSTERED INDEX [IX_quality_lot_certificates_created_at_part] ON [quality].[lot_certificates]
(
	[created_at] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PS_monthly_dt23_primary]([created_at])
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__lot_certific__id__09F455BC]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[lot_certificates] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__lot_certi__resul__0AE879F5]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[lot_certificates] ADD  DEFAULT ('pendiente') FOR [result]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__lot_certi__inspe__0BDC9E2E]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[lot_certificates] ADD  DEFAULT (sysdatetime()) FOR [inspected_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__lot_certi__creat__0CD0C267]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[lot_certificates] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__lot_certi__is_ac__0DC4E6A0]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[lot_certificates] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__lot_certi__creat__199822AD]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[lot_certificates] ADD  DEFAULT (suser_sname()) FOR [created_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__lot_certi__modif__450D5BEE]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[lot_certificates] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__lot_certi__modif__1B806B1F]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[lot_certificates] ADD  DEFAULT (suser_sname()) FOR [modified_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__lot_certi__is_de__7962BF4A]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[lot_certificates] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_lc_approved]') AND parent_object_id = OBJECT_ID(N'[quality].[lot_certificates]'))
ALTER TABLE [quality].[lot_certificates]  WITH CHECK ADD  CONSTRAINT [fk_lc_approved] FOREIGN KEY([approved_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_lc_approved]') AND parent_object_id = OBJECT_ID(N'[quality].[lot_certificates]'))
ALTER TABLE [quality].[lot_certificates] CHECK CONSTRAINT [fk_lc_approved]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_lc_customer]') AND parent_object_id = OBJECT_ID(N'[quality].[lot_certificates]'))
ALTER TABLE [quality].[lot_certificates]  WITH CHECK ADD  CONSTRAINT [fk_lc_customer] FOREIGN KEY([customer_id])
REFERENCES [engineering].[customers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_lc_customer]') AND parent_object_id = OBJECT_ID(N'[quality].[lot_certificates]'))
ALTER TABLE [quality].[lot_certificates] CHECK CONSTRAINT [fk_lc_customer]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_lc_inspector]') AND parent_object_id = OBJECT_ID(N'[quality].[lot_certificates]'))
ALTER TABLE [quality].[lot_certificates]  WITH CHECK ADD  CONSTRAINT [fk_lc_inspector] FOREIGN KEY([inspector_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_lc_inspector]') AND parent_object_id = OBJECT_ID(N'[quality].[lot_certificates]'))
ALTER TABLE [quality].[lot_certificates] CHECK CONSTRAINT [fk_lc_inspector]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_lc_mo]') AND parent_object_id = OBJECT_ID(N'[quality].[lot_certificates]'))
ALTER TABLE [quality].[lot_certificates]  WITH CHECK ADD  CONSTRAINT [fk_lc_mo] FOREIGN KEY([manufacturing_order_id])
REFERENCES [maintenance].[manufacturing_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_lc_mo]') AND parent_object_id = OBJECT_ID(N'[quality].[lot_certificates]'))
ALTER TABLE [quality].[lot_certificates] CHECK CONSTRAINT [fk_lc_mo]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_lc_product]') AND parent_object_id = OBJECT_ID(N'[quality].[lot_certificates]'))
ALTER TABLE [quality].[lot_certificates]  WITH CHECK ADD  CONSTRAINT [fk_lc_product] FOREIGN KEY([product_id])
REFERENCES [engineering].[products] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_lc_product]') AND parent_object_id = OBJECT_ID(N'[quality].[lot_certificates]'))
ALTER TABLE [quality].[lot_certificates] CHECK CONSTRAINT [fk_lc_product]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_lot_certificates_company]') AND parent_object_id = OBJECT_ID(N'[quality].[lot_certificates]'))
ALTER TABLE [quality].[lot_certificates]  WITH CHECK ADD  CONSTRAINT [FK_quality_lot_certificates_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_lot_certificates_company]') AND parent_object_id = OBJECT_ID(N'[quality].[lot_certificates]'))
ALTER TABLE [quality].[lot_certificates] CHECK CONSTRAINT [FK_quality_lot_certificates_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CHK_quality_lot_certificates_accepted_quantity_nn]') AND parent_object_id = OBJECT_ID(N'[quality].[lot_certificates]'))
ALTER TABLE [quality].[lot_certificates]  WITH CHECK ADD  CONSTRAINT [CHK_quality_lot_certificates_accepted_quantity_nn] CHECK  (([accepted_quantity]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CHK_quality_lot_certificates_accepted_quantity_nn]') AND parent_object_id = OBJECT_ID(N'[quality].[lot_certificates]'))
ALTER TABLE [quality].[lot_certificates] CHECK CONSTRAINT [CHK_quality_lot_certificates_accepted_quantity_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CHK_quality_lot_certificates_inspected_quantity_nn]') AND parent_object_id = OBJECT_ID(N'[quality].[lot_certificates]'))
ALTER TABLE [quality].[lot_certificates]  WITH CHECK ADD  CONSTRAINT [CHK_quality_lot_certificates_inspected_quantity_nn] CHECK  (([inspected_quantity]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CHK_quality_lot_certificates_inspected_quantity_nn]') AND parent_object_id = OBJECT_ID(N'[quality].[lot_certificates]'))
ALTER TABLE [quality].[lot_certificates] CHECK CONSTRAINT [CHK_quality_lot_certificates_inspected_quantity_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CHK_quality_lot_certificates_rejected_quantity_nn]') AND parent_object_id = OBJECT_ID(N'[quality].[lot_certificates]'))
ALTER TABLE [quality].[lot_certificates]  WITH CHECK ADD  CONSTRAINT [CHK_quality_lot_certificates_rejected_quantity_nn] CHECK  (([rejected_quantity]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CHK_quality_lot_certificates_rejected_quantity_nn]') AND parent_object_id = OBJECT_ID(N'[quality].[lot_certificates]'))
ALTER TABLE [quality].[lot_certificates] CHECK CONSTRAINT [CHK_quality_lot_certificates_rejected_quantity_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_lc_result]') AND parent_object_id = OBJECT_ID(N'[quality].[lot_certificates]'))
ALTER TABLE [quality].[lot_certificates]  WITH CHECK ADD  CONSTRAINT [ck_lc_result] CHECK  (([result]='condicional' OR [result]='rechazado' OR [result]='aprobado' OR [result]='pendiente'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_lc_result]') AND parent_object_id = OBJECT_ID(N'[quality].[lot_certificates]'))
ALTER TABLE [quality].[lot_certificates] CHECK CONSTRAINT [ck_lc_result]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_lot_cert_size]') AND parent_object_id = OBJECT_ID(N'[quality].[lot_certificates]'))
ALTER TABLE [quality].[lot_certificates]  WITH CHECK ADD  CONSTRAINT [CK_lot_cert_size] CHECK  (([lot_size]>(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_lot_cert_size]') AND parent_object_id = OBJECT_ID(N'[quality].[lot_certificates]'))
ALTER TABLE [quality].[lot_certificates] CHECK CONSTRAINT [CK_lot_cert_size]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_lot_certificates_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_lot_certificates_audit] ON [quality].[lot_certificates] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''lot_certificates'', @op, SYSTEM_USER, ''quality'';
END' 
GO
ALTER TABLE [quality].[lot_certificates] ENABLE TRIGGER [tr_lot_certificates_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_lot_certificates_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_lot_certificates_modified_at] ON [quality].[lot_certificates] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[lot_certificates] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [quality].[lot_certificates] ENABLE TRIGGER [TR_lot_certificates_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_lot_certificates]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_lot_certificates] ON [quality].[lot_certificates]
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
                    ''quality.lot_certificates'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[lot_certificates] ENABLE TRIGGER [trg_audit_quality_lot_certificates]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[lpa_items]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[lpa_items](
	[id] [uniqueidentifier] NOT NULL,
	[lpa_id] [uniqueidentifier] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[seq] [int] NOT NULL,
	[question] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[result] [varchar](15) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[observation] [nvarchar](1000) COLLATE Modern_Spanish_CI_AS NULL,
	[nc_id] [uniqueidentifier] NULL,
	[created_at] [datetime2](7) NOT NULL,
 CONSTRAINT [PK_lpaitem] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[lpa_items]') AND name = N'IX_lpaitem_lpa')
CREATE NONCLUSTERED INDEX [IX_lpaitem_lpa] ON [quality].[lpa_items]
(
	[lpa_id] ASC,
	[seq] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_lpaitem_id]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[lpa_items] ADD  CONSTRAINT [DF_lpaitem_id]  DEFAULT (newid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_lpaitem_res]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[lpa_items] ADD  CONSTRAINT [DF_lpaitem_res]  DEFAULT ('na') FOR [result]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_lpaitem_created]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[lpa_items] ADD  CONSTRAINT [DF_lpaitem_created]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_lpaitem_lpa]') AND parent_object_id = OBJECT_ID(N'[quality].[lpa_items]'))
ALTER TABLE [quality].[lpa_items]  WITH CHECK ADD  CONSTRAINT [FK_lpaitem_lpa] FOREIGN KEY([lpa_id])
REFERENCES [quality].[layered_process_audits] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_lpaitem_lpa]') AND parent_object_id = OBJECT_ID(N'[quality].[lpa_items]'))
ALTER TABLE [quality].[lpa_items] CHECK CONSTRAINT [FK_lpaitem_lpa]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_lpaitem_res]') AND parent_object_id = OBJECT_ID(N'[quality].[lpa_items]'))
ALTER TABLE [quality].[lpa_items]  WITH CHECK ADD  CONSTRAINT [CK_lpaitem_res] CHECK  (([result]='na' OR [result]='nok' OR [result]='ok'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_lpaitem_res]') AND parent_object_id = OBJECT_ID(N'[quality].[lpa_items]'))
ALTER TABLE [quality].[lpa_items] CHECK CONSTRAINT [CK_lpaitem_res]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_lpa_items]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[trg_audit_quality_lpa_items] ON [quality].[lpa_items]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''quality.lpa_items'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [quality].[lpa_items] ENABLE TRIGGER [trg_audit_quality_lpa_items]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[management_review_actions]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[management_review_actions](
	[id] [uniqueidentifier] NOT NULL,
	[review_id] [uniqueidentifier] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[description] [nvarchar](1000) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[responsible_id] [uniqueidentifier] NULL,
	[due_date] [date] NULL,
	[action_status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[closed_at] [datetime2](7) NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
 CONSTRAINT [PK_mra] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[management_review_actions]') AND name = N'IX_mra_review')
CREATE NONCLUSTERED INDEX [IX_mra_review] ON [quality].[management_review_actions]
(
	[review_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_mra_id]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[management_review_actions] ADD  CONSTRAINT [DF_mra_id]  DEFAULT (newid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_mra_status]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[management_review_actions] ADD  CONSTRAINT [DF_mra_status]  DEFAULT ('open') FOR [action_status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_mra_created]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[management_review_actions] ADD  CONSTRAINT [DF_mra_created]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_mra_review]') AND parent_object_id = OBJECT_ID(N'[quality].[management_review_actions]'))
ALTER TABLE [quality].[management_review_actions]  WITH CHECK ADD  CONSTRAINT [FK_mra_review] FOREIGN KEY([review_id])
REFERENCES [quality].[management_reviews] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_mra_review]') AND parent_object_id = OBJECT_ID(N'[quality].[management_review_actions]'))
ALTER TABLE [quality].[management_review_actions] CHECK CONSTRAINT [FK_mra_review]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_mra_status]') AND parent_object_id = OBJECT_ID(N'[quality].[management_review_actions]'))
ALTER TABLE [quality].[management_review_actions]  WITH CHECK ADD  CONSTRAINT [CK_mra_status] CHECK  (([action_status]='done' OR [action_status]='in_progress' OR [action_status]='open'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_mra_status]') AND parent_object_id = OBJECT_ID(N'[quality].[management_review_actions]'))
ALTER TABLE [quality].[management_review_actions] CHECK CONSTRAINT [CK_mra_status]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_management_review_actions]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[trg_audit_quality_management_review_actions] ON [quality].[management_review_actions]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''quality.management_review_actions'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [quality].[management_review_actions] ENABLE TRIGGER [trg_audit_quality_management_review_actions]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[management_reviews]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[management_reviews](
	[id] [uniqueidentifier] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[review_ref] [varchar](40) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[review_date] [date] NOT NULL,
	[period_covered] [varchar](60) COLLATE Modern_Spanish_CI_AS NULL,
	[chaired_by] [uniqueidentifier] NULL,
	[attendees] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[inputs_json] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[outputs_json] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[decisions] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[notes] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[approved_by] [uniqueidentifier] NULL,
	[approved_at] [datetime2](7) NULL,
	[is_demo_data] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [uniqueidentifier] NULL,
	[mgmt_system] [varchar](15) COLLATE Modern_Spanish_CI_AS NOT NULL,
 CONSTRAINT [PK_mgmtrev] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[management_reviews]') AND name = N'IX_mgmtrev_company_date')
CREATE NONCLUSTERED INDEX [IX_mgmtrev_company_date] ON [quality].[management_reviews]
(
	[company_id] ASC,
	[review_date] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_mgmtrev_id]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[management_reviews] ADD  CONSTRAINT [DF_mgmtrev_id]  DEFAULT (newid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_mgmtrev_status]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[management_reviews] ADD  CONSTRAINT [DF_mgmtrev_status]  DEFAULT ('draft') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_mgmtrev_demo]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[management_reviews] ADD  CONSTRAINT [DF_mgmtrev_demo]  DEFAULT ((0)) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_mgmtrev_created]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[management_reviews] ADD  CONSTRAINT [DF_mgmtrev_created]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_mgmtrev_sys]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[management_reviews] ADD  CONSTRAINT [DF_mgmtrev_sys]  DEFAULT ('CALIDAD') FOR [mgmt_system]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_mgmtrev_status]') AND parent_object_id = OBJECT_ID(N'[quality].[management_reviews]'))
ALTER TABLE [quality].[management_reviews]  WITH CHECK ADD  CONSTRAINT [CK_mgmtrev_status] CHECK  (([status]='closed' OR [status]='approved' OR [status]='draft'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_mgmtrev_status]') AND parent_object_id = OBJECT_ID(N'[quality].[management_reviews]'))
ALTER TABLE [quality].[management_reviews] CHECK CONSTRAINT [CK_mgmtrev_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_mgmtrev_sys]') AND parent_object_id = OBJECT_ID(N'[quality].[management_reviews]'))
ALTER TABLE [quality].[management_reviews]  WITH CHECK ADD  CONSTRAINT [CK_mgmtrev_sys] CHECK  (([mgmt_system]='ENERGIA' OR [mgmt_system]='AMBIENTAL' OR [mgmt_system]='SST' OR [mgmt_system]='SGSI' OR [mgmt_system]='CALIDAD'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_mgmtrev_sys]') AND parent_object_id = OBJECT_ID(N'[quality].[management_reviews]'))
ALTER TABLE [quality].[management_reviews] CHECK CONSTRAINT [CK_mgmtrev_sys]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_management_reviews]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[trg_audit_quality_management_reviews] ON [quality].[management_reviews]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''quality.management_reviews'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [quality].[management_reviews] ENABLE TRIGGER [trg_audit_quality_management_reviews]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[msa_studies]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[msa_studies](
	[id] [uniqueidentifier] NOT NULL,
	[study_code] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[study_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[study_date] [date] NOT NULL,
	[instrument_id] [uniqueidentifier] NULL,
	[instrument_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[instrument_resolution] [decimal](10, 6) NULL,
	[calibration_due] [date] NULL,
	[characteristic] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[specification] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[usl] [decimal](15, 6) NULL,
	[lsl] [decimal](15, 6) NULL,
	[tolerance]  AS ([usl]-[lsl]) PERSISTED,
	[num_operators] [tinyint] NULL,
	[num_parts] [tinyint] NULL,
	[num_trials] [tinyint] NULL,
	[grr_percent] [decimal](6, 2) NULL,
	[repeatability_pct] [decimal](6, 2) NULL,
	[reproducibility_pct] [decimal](6, 2) NULL,
	[part_variation_pct] [decimal](6, 2) NULL,
	[ndc] [int] NULL,
	[bias_value] [decimal](15, 6) NULL,
	[bias_percent] [decimal](6, 2) NULL,
	[linearity_slope] [decimal](10, 6) NULL,
	[linearity_r_squared] [decimal](5, 4) NULL,
	[kappa_value] [decimal](5, 3) NULL,
	[effectiveness_pct] [decimal](6, 2) NULL,
	[verdict] [varchar](15) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[acceptance_criteria] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[corrective_action] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[control_plan_id] [uniqueidentifier] NULL,
	[fmea_item_id] [uniqueidentifier] NULL,
	[product_id] [uniqueidentifier] NULL,
	[performed_by] [uniqueidentifier] NULL,
	[approved_by] [uniqueidentifier] NULL,
	[next_study_date] [date] NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
	[die_component_id] [uniqueidentifier] NULL,
	[control_plan_characteristic_id] [uniqueidentifier] NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[msa_studies]') AND name = N'idx_FK__msa_studi__appro__63057124')
CREATE NONCLUSTERED INDEX [idx_FK__msa_studi__appro__63057124] ON [quality].[msa_studies]
(
	[approved_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[msa_studies]') AND name = N'idx_FK__msa_studi__perfo__62114CEB')
CREATE NONCLUSTERED INDEX [idx_FK__msa_studi__perfo__62114CEB] ON [quality].[msa_studies]
(
	[performed_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[msa_studies]') AND name = N'ix_msa_instrument')
CREATE NONCLUSTERED INDEX [ix_msa_instrument] ON [quality].[msa_studies]
(
	[instrument_name] ASC,
	[study_date] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[msa_studies]') AND name = N'ix_msa_next')
CREATE NONCLUSTERED INDEX [ix_msa_next] ON [quality].[msa_studies]
(
	[next_study_date] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[msa_studies]') AND name = N'IX_msa_studies_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_msa_studies_company_id_fk] ON [quality].[msa_studies]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[msa_studies]') AND name = N'IX_msa_studies_control_plan_id_fk')
CREATE NONCLUSTERED INDEX [IX_msa_studies_control_plan_id_fk] ON [quality].[msa_studies]
(
	[control_plan_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[msa_studies]') AND name = N'IX_msa_studies_product_id_fk')
CREATE NONCLUSTERED INDEX [IX_msa_studies_product_id_fk] ON [quality].[msa_studies]
(
	[product_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[msa_studies]') AND name = N'ix_msa_verdict')
CREATE NONCLUSTERED INDEX [ix_msa_verdict] ON [quality].[msa_studies]
(
	[verdict] ASC,
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__msa_studies__id__5C587395]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[msa_studies] ADD  DEFAULT (newid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__msa_studi__verdi__5F34E040]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[msa_studies] ADD  DEFAULT ('pending') FOR [verdict]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__msa_studi__accep__611D28B2]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[msa_studies] ADD  DEFAULT ('GRR <= 10% acceptable, 10-30% marginal, >30% unacceptable') FOR [acceptance_criteria]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__msa_studi__is_ac__63F9955D]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[msa_studies] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__msa_studi__creat__64EDB996]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[msa_studies] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__msa_studi__modif__65E1DDCF]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[msa_studies] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__msa_studi__is_de__7A56E383]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[msa_studies] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK__msa_studi__appro__63057124]') AND parent_object_id = OBJECT_ID(N'[quality].[msa_studies]'))
ALTER TABLE [quality].[msa_studies]  WITH CHECK ADD FOREIGN KEY([approved_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK__msa_studi__perfo__62114CEB]') AND parent_object_id = OBJECT_ID(N'[quality].[msa_studies]'))
ALTER TABLE [quality].[msa_studies]  WITH CHECK ADD FOREIGN KEY([performed_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_msa_studies_control_plan_id]') AND parent_object_id = OBJECT_ID(N'[quality].[msa_studies]'))
ALTER TABLE [quality].[msa_studies]  WITH CHECK ADD  CONSTRAINT [FK_msa_studies_control_plan_id] FOREIGN KEY([control_plan_id])
REFERENCES [quality].[control_plans] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_msa_studies_control_plan_id]') AND parent_object_id = OBJECT_ID(N'[quality].[msa_studies]'))
ALTER TABLE [quality].[msa_studies] CHECK CONSTRAINT [FK_msa_studies_control_plan_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_msa_studies_product_id]') AND parent_object_id = OBJECT_ID(N'[quality].[msa_studies]'))
ALTER TABLE [quality].[msa_studies]  WITH CHECK ADD  CONSTRAINT [FK_msa_studies_product_id] FOREIGN KEY([product_id])
REFERENCES [engineering].[products] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_msa_studies_product_id]') AND parent_object_id = OBJECT_ID(N'[quality].[msa_studies]'))
ALTER TABLE [quality].[msa_studies] CHECK CONSTRAINT [FK_msa_studies_product_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_msa_studies_company]') AND parent_object_id = OBJECT_ID(N'[quality].[msa_studies]'))
ALTER TABLE [quality].[msa_studies]  WITH CHECK ADD  CONSTRAINT [FK_quality_msa_studies_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_msa_studies_company]') AND parent_object_id = OBJECT_ID(N'[quality].[msa_studies]'))
ALTER TABLE [quality].[msa_studies] CHECK CONSTRAINT [FK_quality_msa_studies_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_msa_studies_bias_percent_pct]') AND parent_object_id = OBJECT_ID(N'[quality].[msa_studies]'))
ALTER TABLE [quality].[msa_studies]  WITH CHECK ADD  CONSTRAINT [CK_msa_studies_bias_percent_pct] CHECK  (([bias_percent] IS NULL OR [bias_percent]>=(0) AND [bias_percent]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_msa_studies_bias_percent_pct]') AND parent_object_id = OBJECT_ID(N'[quality].[msa_studies]'))
ALTER TABLE [quality].[msa_studies] CHECK CONSTRAINT [CK_msa_studies_bias_percent_pct]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_msa_studies_effectiveness_pct_pct]') AND parent_object_id = OBJECT_ID(N'[quality].[msa_studies]'))
ALTER TABLE [quality].[msa_studies]  WITH CHECK ADD  CONSTRAINT [CK_msa_studies_effectiveness_pct_pct] CHECK  (([effectiveness_pct] IS NULL OR [effectiveness_pct]>=(0) AND [effectiveness_pct]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_msa_studies_effectiveness_pct_pct]') AND parent_object_id = OBJECT_ID(N'[quality].[msa_studies]'))
ALTER TABLE [quality].[msa_studies] CHECK CONSTRAINT [CK_msa_studies_effectiveness_pct_pct]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_msa_studies_grr_percent_pct]') AND parent_object_id = OBJECT_ID(N'[quality].[msa_studies]'))
ALTER TABLE [quality].[msa_studies]  WITH CHECK ADD  CONSTRAINT [CK_msa_studies_grr_percent_pct] CHECK  (([grr_percent] IS NULL OR [grr_percent]>=(0) AND [grr_percent]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_msa_studies_grr_percent_pct]') AND parent_object_id = OBJECT_ID(N'[quality].[msa_studies]'))
ALTER TABLE [quality].[msa_studies] CHECK CONSTRAINT [CK_msa_studies_grr_percent_pct]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_msa_studies_part_variation_pct_pct]') AND parent_object_id = OBJECT_ID(N'[quality].[msa_studies]'))
ALTER TABLE [quality].[msa_studies]  WITH CHECK ADD  CONSTRAINT [CK_msa_studies_part_variation_pct_pct] CHECK  (([part_variation_pct] IS NULL OR [part_variation_pct]>=(0) AND [part_variation_pct]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_msa_studies_part_variation_pct_pct]') AND parent_object_id = OBJECT_ID(N'[quality].[msa_studies]'))
ALTER TABLE [quality].[msa_studies] CHECK CONSTRAINT [CK_msa_studies_part_variation_pct_pct]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_msa_studies_repeatability_pct_pct]') AND parent_object_id = OBJECT_ID(N'[quality].[msa_studies]'))
ALTER TABLE [quality].[msa_studies]  WITH CHECK ADD  CONSTRAINT [CK_msa_studies_repeatability_pct_pct] CHECK  (([repeatability_pct] IS NULL OR [repeatability_pct]>=(0) AND [repeatability_pct]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_msa_studies_repeatability_pct_pct]') AND parent_object_id = OBJECT_ID(N'[quality].[msa_studies]'))
ALTER TABLE [quality].[msa_studies] CHECK CONSTRAINT [CK_msa_studies_repeatability_pct_pct]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_msa_studies_reproducibility_pct_pct]') AND parent_object_id = OBJECT_ID(N'[quality].[msa_studies]'))
ALTER TABLE [quality].[msa_studies]  WITH CHECK ADD  CONSTRAINT [CK_msa_studies_reproducibility_pct_pct] CHECK  (([reproducibility_pct] IS NULL OR [reproducibility_pct]>=(0) AND [reproducibility_pct]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_msa_studies_reproducibility_pct_pct]') AND parent_object_id = OBJECT_ID(N'[quality].[msa_studies]'))
ALTER TABLE [quality].[msa_studies] CHECK CONSTRAINT [CK_msa_studies_reproducibility_pct_pct]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_msa_type]') AND parent_object_id = OBJECT_ID(N'[quality].[msa_studies]'))
ALTER TABLE [quality].[msa_studies]  WITH CHECK ADD  CONSTRAINT [ck_msa_type] CHECK  (([study_type]='attribute_agreement' OR [study_type]='stability' OR [study_type]='linearity' OR [study_type]='bias' OR [study_type]='gage_rr'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_msa_type]') AND parent_object_id = OBJECT_ID(N'[quality].[msa_studies]'))
ALTER TABLE [quality].[msa_studies] CHECK CONSTRAINT [ck_msa_type]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_msa_verdict]') AND parent_object_id = OBJECT_ID(N'[quality].[msa_studies]'))
ALTER TABLE [quality].[msa_studies]  WITH CHECK ADD  CONSTRAINT [ck_msa_verdict] CHECK  (([verdict]='pending' OR [verdict]='unacceptable' OR [verdict]='marginal' OR [verdict]='acceptable'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_msa_verdict]') AND parent_object_id = OBJECT_ID(N'[quality].[msa_studies]'))
ALTER TABLE [quality].[msa_studies] CHECK CONSTRAINT [ck_msa_verdict]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_msa_studies_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_msa_studies_audit] ON [quality].[msa_studies]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''msa_studies'', @id, @op, SYSTEM_USER, N''quality'')
        END' 
GO
ALTER TABLE [quality].[msa_studies] ENABLE TRIGGER [tr_msa_studies_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_msa_studies_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_msa_studies_modified_at] ON [quality].[msa_studies] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[msa_studies] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [quality].[msa_studies] ENABLE TRIGGER [TR_msa_studies_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_msa_studies]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_msa_studies] ON [quality].[msa_studies]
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
                    ''quality.msa_studies'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[msa_studies] ENABLE TRIGGER [trg_audit_quality_msa_studies]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[non_conformances]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[non_conformances](
	[id] [uniqueidentifier] NOT NULL,
	[ncr_number] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[ncr_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[ncr_source] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[severity_level] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[product_id] [uniqueidentifier] NULL,
	[die_id] [uniqueidentifier] NULL,
	[manufacturing_order_id] [uniqueidentifier] NULL,
	[work_order_id] [uniqueidentifier] NULL,
	[raw_material_lot_id] [uniqueidentifier] NULL,
	[customer_id] [uniqueidentifier] NULL,
	[supplier_id] [uniqueidentifier] NULL,
	[description] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[affected_quantity] [int] NULL,
	[total_quantity] [int] NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[d1_team_json] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[d2_problem_description] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[d3_containment_action] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[d4_root_cause] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[d5_corrective_action] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[d6_implementation] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[d7_preventive_action] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[d8_closure_notes] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[scrap_cost_eur] [decimal](12, 4) NULL,
	[rework_cost_eur] [decimal](12, 4) NULL,
	[total_cost_eur] [decimal](12, 4) NULL,
	[responsible_id] [uniqueidentifier] NOT NULL,
	[detected_date] [date] NOT NULL,
	[target_closure_date] [date] NULL,
	[actual_closure_date] [date] NULL,
	[generated_knowhow_id] [uniqueidentifier] NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [uniqueidentifier] NOT NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[modified_by] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
	[claim_id] [uniqueidentifier] NULL,
	[project_id] [uniqueidentifier] NULL,
	[cost_eur] [decimal](10, 2) NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [pk_ncr] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_ncr_number] UNIQUE NONCLUSTERED 
(
	[ncr_number] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[non_conformances]') AND name = N'ix_ncr_die')
CREATE NONCLUSTERED INDEX [ix_ncr_die] ON [quality].[non_conformances]
(
	[die_id] ASC
)
WHERE ([die_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[non_conformances]') AND name = N'ix_ncr_product')
CREATE NONCLUSTERED INDEX [ix_ncr_product] ON [quality].[non_conformances]
(
	[product_id] ASC
)
WHERE ([product_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[non_conformances]') AND name = N'ix_ncr_severity')
CREATE NONCLUSTERED INDEX [ix_ncr_severity] ON [quality].[non_conformances]
(
	[severity_level] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[non_conformances]') AND name = N'ix_ncr_status')
CREATE NONCLUSTERED INDEX [ix_ncr_status] ON [quality].[non_conformances]
(
	[status] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[non_conformances]') AND name = N'IX_ncr_status_company')
CREATE NONCLUSTERED INDEX [IX_ncr_status_company] ON [quality].[non_conformances]
(
	[status] ASC,
	[company_id] ASC
)
INCLUDE([ncr_number],[severity_level],[customer_id],[created_at]) 
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[non_conformances]') AND name = N'IX_non_conformances_claim_id_fk')
CREATE NONCLUSTERED INDEX [IX_non_conformances_claim_id_fk] ON [quality].[non_conformances]
(
	[claim_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[non_conformances]') AND name = N'IX_non_conformances_company_id')
CREATE NONCLUSTERED INDEX [IX_non_conformances_company_id] ON [quality].[non_conformances]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[non_conformances]') AND name = N'IX_non_conformances_created_by')
CREATE NONCLUSTERED INDEX [IX_non_conformances_created_by] ON [quality].[non_conformances]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[non_conformances]') AND name = N'IX_non_conformances_customer_id')
CREATE NONCLUSTERED INDEX [IX_non_conformances_customer_id] ON [quality].[non_conformances]
(
	[customer_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[non_conformances]') AND name = N'IX_non_conformances_generated_knowhow_id')
CREATE NONCLUSTERED INDEX [IX_non_conformances_generated_knowhow_id] ON [quality].[non_conformances]
(
	[generated_knowhow_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[non_conformances]') AND name = N'IX_non_conformances_manufacturing_order_id')
CREATE NONCLUSTERED INDEX [IX_non_conformances_manufacturing_order_id] ON [quality].[non_conformances]
(
	[manufacturing_order_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[non_conformances]') AND name = N'IX_non_conformances_project_id_fk')
CREATE NONCLUSTERED INDEX [IX_non_conformances_project_id_fk] ON [quality].[non_conformances]
(
	[project_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[non_conformances]') AND name = N'IX_non_conformances_raw_material_lot_id')
CREATE NONCLUSTERED INDEX [IX_non_conformances_raw_material_lot_id] ON [quality].[non_conformances]
(
	[raw_material_lot_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[non_conformances]') AND name = N'IX_non_conformances_responsible_id')
CREATE NONCLUSTERED INDEX [IX_non_conformances_responsible_id] ON [quality].[non_conformances]
(
	[responsible_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[non_conformances]') AND name = N'IX_non_conformances_supplier_id')
CREATE NONCLUSTERED INDEX [IX_non_conformances_supplier_id] ON [quality].[non_conformances]
(
	[supplier_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[non_conformances]') AND name = N'IX_non_conformances_work_order_id')
CREATE NONCLUSTERED INDEX [IX_non_conformances_work_order_id] ON [quality].[non_conformances]
(
	[work_order_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__non_conforma__id__679F3DB8]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[non_conformances] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__non_confo__sever__689361F1]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[non_conformances] ADD  DEFAULT ('menor') FOR [severity_level]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__non_confo__statu__6987862A]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[non_conformances] ADD  DEFAULT ('abierta') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__non_confo__detec__6A7BAA63]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[non_conformances] ADD  DEFAULT (CONVERT([date],sysdatetime())) FOR [detected_date]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__non_confo__creat__6B6FCE9C]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[non_conformances] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__non_confo__modif__6C63F2D5]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[non_conformances] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__non_confo__is_ac__6D58170E]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[non_conformances] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__non_confo__is_de__7B4B07BC]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[non_conformances] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_ncr_created]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformances]'))
ALTER TABLE [quality].[non_conformances]  WITH CHECK ADD  CONSTRAINT [fk_ncr_created] FOREIGN KEY([created_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_ncr_created]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformances]'))
ALTER TABLE [quality].[non_conformances] CHECK CONSTRAINT [fk_ncr_created]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_ncr_customer]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformances]'))
ALTER TABLE [quality].[non_conformances]  WITH CHECK ADD  CONSTRAINT [fk_ncr_customer] FOREIGN KEY([customer_id])
REFERENCES [engineering].[customers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_ncr_customer]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformances]'))
ALTER TABLE [quality].[non_conformances] CHECK CONSTRAINT [fk_ncr_customer]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_ncr_die]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformances]'))
ALTER TABLE [quality].[non_conformances]  WITH CHECK ADD  CONSTRAINT [fk_ncr_die] FOREIGN KEY([die_id])
REFERENCES [engineering].[dies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_ncr_die]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformances]'))
ALTER TABLE [quality].[non_conformances] CHECK CONSTRAINT [fk_ncr_die]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_ncr_knowhow]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformances]'))
ALTER TABLE [quality].[non_conformances]  WITH CHECK ADD  CONSTRAINT [fk_ncr_knowhow] FOREIGN KEY([generated_knowhow_id])
REFERENCES [knowledge].[entries] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_ncr_knowhow]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformances]'))
ALTER TABLE [quality].[non_conformances] CHECK CONSTRAINT [fk_ncr_knowhow]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_ncr_mo]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformances]'))
ALTER TABLE [quality].[non_conformances]  WITH CHECK ADD  CONSTRAINT [fk_ncr_mo] FOREIGN KEY([manufacturing_order_id])
REFERENCES [maintenance].[manufacturing_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_ncr_mo]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformances]'))
ALTER TABLE [quality].[non_conformances] CHECK CONSTRAINT [fk_ncr_mo]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_ncr_product]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformances]'))
ALTER TABLE [quality].[non_conformances]  WITH CHECK ADD  CONSTRAINT [fk_ncr_product] FOREIGN KEY([product_id])
REFERENCES [engineering].[products] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_ncr_product]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformances]'))
ALTER TABLE [quality].[non_conformances] CHECK CONSTRAINT [fk_ncr_product]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_ncr_responsible]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformances]'))
ALTER TABLE [quality].[non_conformances]  WITH CHECK ADD  CONSTRAINT [fk_ncr_responsible] FOREIGN KEY([responsible_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_ncr_responsible]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformances]'))
ALTER TABLE [quality].[non_conformances] CHECK CONSTRAINT [fk_ncr_responsible]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_ncr_rml]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformances]'))
ALTER TABLE [quality].[non_conformances]  WITH CHECK ADD  CONSTRAINT [fk_ncr_rml] FOREIGN KEY([raw_material_lot_id])
REFERENCES [engineering].[raw_material_lots] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_ncr_rml]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformances]'))
ALTER TABLE [quality].[non_conformances] CHECK CONSTRAINT [fk_ncr_rml]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_ncr_supplier]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformances]'))
ALTER TABLE [quality].[non_conformances]  WITH CHECK ADD  CONSTRAINT [fk_ncr_supplier] FOREIGN KEY([supplier_id])
REFERENCES [master].[suppliers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_ncr_supplier]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformances]'))
ALTER TABLE [quality].[non_conformances] CHECK CONSTRAINT [fk_ncr_supplier]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_ncr_wo]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformances]'))
ALTER TABLE [quality].[non_conformances]  WITH CHECK ADD  CONSTRAINT [fk_ncr_wo] FOREIGN KEY([work_order_id])
REFERENCES [maintenance].[work_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_ncr_wo]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformances]'))
ALTER TABLE [quality].[non_conformances] CHECK CONSTRAINT [fk_ncr_wo]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_non_conformances_claim_id]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformances]'))
ALTER TABLE [quality].[non_conformances]  WITH CHECK ADD  CONSTRAINT [FK_non_conformances_claim_id] FOREIGN KEY([claim_id])
REFERENCES [commercial].[client_claims] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_non_conformances_claim_id]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformances]'))
ALTER TABLE [quality].[non_conformances] CHECK CONSTRAINT [FK_non_conformances_claim_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_non_conformances_project_id]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformances]'))
ALTER TABLE [quality].[non_conformances]  WITH CHECK ADD  CONSTRAINT [FK_non_conformances_project_id] FOREIGN KEY([project_id])
REFERENCES [engineering].[design_projects] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_non_conformances_project_id]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformances]'))
ALTER TABLE [quality].[non_conformances] CHECK CONSTRAINT [FK_non_conformances_project_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_non_conformances_company]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformances]'))
ALTER TABLE [quality].[non_conformances]  WITH CHECK ADD  CONSTRAINT [FK_quality_non_conformances_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_non_conformances_company]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformances]'))
ALTER TABLE [quality].[non_conformances] CHECK CONSTRAINT [FK_quality_non_conformances_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CHK_quality_non_conformances_affected_quantity_nn]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformances]'))
ALTER TABLE [quality].[non_conformances]  WITH CHECK ADD  CONSTRAINT [CHK_quality_non_conformances_affected_quantity_nn] CHECK  (([affected_quantity]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CHK_quality_non_conformances_affected_quantity_nn]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformances]'))
ALTER TABLE [quality].[non_conformances] CHECK CONSTRAINT [CHK_quality_non_conformances_affected_quantity_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CHK_quality_non_conformances_total_quantity_nn]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformances]'))
ALTER TABLE [quality].[non_conformances]  WITH CHECK ADD  CONSTRAINT [CHK_quality_non_conformances_total_quantity_nn] CHECK  (([total_quantity]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CHK_quality_non_conformances_total_quantity_nn]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformances]'))
ALTER TABLE [quality].[non_conformances] CHECK CONSTRAINT [CHK_quality_non_conformances_total_quantity_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_ncr_severity]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformances]'))
ALTER TABLE [quality].[non_conformances]  WITH CHECK ADD  CONSTRAINT [ck_ncr_severity] CHECK  (([severity_level]='critica' OR [severity_level]='mayor' OR [severity_level]='menor'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_ncr_severity]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformances]'))
ALTER TABLE [quality].[non_conformances] CHECK CONSTRAINT [ck_ncr_severity]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_ncr_source]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformances]'))
ALTER TABLE [quality].[non_conformances]  WITH CHECK ADD  CONSTRAINT [ck_ncr_source] CHECK  (([ncr_source]='inspeccion' OR [ncr_source]='auditoria' OR [ncr_source]='cliente' OR [ncr_source]='recepcion' OR [ncr_source]='produccion'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_ncr_source]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformances]'))
ALTER TABLE [quality].[non_conformances] CHECK CONSTRAINT [ck_ncr_source]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_ncr_status]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformances]'))
ALTER TABLE [quality].[non_conformances]  WITH CHECK ADD  CONSTRAINT [ck_ncr_status] CHECK  (([status]='cancelada' OR [status]='cerrada' OR [status]='verificacion' OR [status]='correccion' OR [status]='analisis' OR [status]='contencion' OR [status]='abierta'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_ncr_status]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformances]'))
ALTER TABLE [quality].[non_conformances] CHECK CONSTRAINT [ck_ncr_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_ncr_type]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformances]'))
ALTER TABLE [quality].[non_conformances]  WITH CHECK ADD  CONSTRAINT [ck_ncr_type] CHECK  (([ncr_type]='proceso' OR [ncr_type]='cliente' OR [ncr_type]='proveedor' OR [ncr_type]='interna'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_ncr_type]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformances]'))
ALTER TABLE [quality].[non_conformances] CHECK CONSTRAINT [ck_ncr_type]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_qnc_cost_nonneg]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformances]'))
ALTER TABLE [quality].[non_conformances]  WITH CHECK ADD  CONSTRAINT [CK_qnc_cost_nonneg] CHECK  (([cost_eur] IS NULL OR [cost_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_qnc_cost_nonneg]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformances]'))
ALTER TABLE [quality].[non_conformances] CHECK CONSTRAINT [CK_qnc_cost_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_qnc_rework_cost_nonneg]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformances]'))
ALTER TABLE [quality].[non_conformances]  WITH CHECK ADD  CONSTRAINT [CK_qnc_rework_cost_nonneg] CHECK  (([rework_cost_eur] IS NULL OR [rework_cost_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_qnc_rework_cost_nonneg]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformances]'))
ALTER TABLE [quality].[non_conformances] CHECK CONSTRAINT [CK_qnc_rework_cost_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_qnc_scrap_cost_nonneg]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformances]'))
ALTER TABLE [quality].[non_conformances]  WITH CHECK ADD  CONSTRAINT [CK_qnc_scrap_cost_nonneg] CHECK  (([scrap_cost_eur] IS NULL OR [scrap_cost_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_qnc_scrap_cost_nonneg]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformances]'))
ALTER TABLE [quality].[non_conformances] CHECK CONSTRAINT [CK_qnc_scrap_cost_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_qnc_total_cost_nonneg]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformances]'))
ALTER TABLE [quality].[non_conformances]  WITH CHECK ADD  CONSTRAINT [CK_qnc_total_cost_nonneg] CHECK  (([total_cost_eur] IS NULL OR [total_cost_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_qnc_total_cost_nonneg]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformances]'))
ALTER TABLE [quality].[non_conformances] CHECK CONSTRAINT [CK_qnc_total_cost_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_nc_status_machine]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_nc_status_machine]
ON [quality].[non_conformances]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF UPDATE(status)
    BEGIN
        IF EXISTS (
            SELECT 1
            FROM inserted i
            JOIN deleted d ON i.id = d.id
            WHERE i.status <> d.status
            AND NOT (
                (d.status = ''open'' AND i.status IN (''investigation'', ''containment'', ''cancelled''))
                OR (d.status = ''investigation'' AND i.status IN (''containment'', ''corrective_action'', ''cancelled''))
                OR (d.status = ''containment'' AND i.status IN (''corrective_action'', ''closed'', ''cancelled''))
                OR (d.status = ''corrective_action'' AND i.status IN (''verification'', ''closed''))
                OR (d.status = ''verification'' AND i.status = ''closed'')
            )
        )
        BEGIN
            RAISERROR(''Invalid NC status transition. Cannot skip investigation/containment.'', 16, 1);
            ROLLBACK;
            RETURN;
        END;
    END;
END;
' 
GO
ALTER TABLE [quality].[non_conformances] ENABLE TRIGGER [TR_nc_status_machine]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_non_conformances_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_non_conformances_audit] ON [quality].[non_conformances]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''non_conformances'', @id, @op, SYSTEM_USER, N''quality'')
        END' 
GO
ALTER TABLE [quality].[non_conformances] ENABLE TRIGGER [tr_non_conformances_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_non_conformances_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_non_conformances_modified_at] ON [quality].[non_conformances] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[non_conformances] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [quality].[non_conformances] ENABLE TRIGGER [TR_non_conformances_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_non_conformances]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_non_conformances] ON [quality].[non_conformances]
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
                    ''quality.non_conformances'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[non_conformances] ENABLE TRIGGER [trg_audit_quality_non_conformances]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[non_conformities]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[non_conformities](
	[id] [uniqueidentifier] NOT NULL,
	[nc_code] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[source_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[source_measurement_id] [uniqueidentifier] NULL,
	[source_of_id] [uniqueidentifier] NULL,
	[source_wo_id] [uniqueidentifier] NULL,
	[title] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[defect_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[severity] [varchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[die_id] [uniqueidentifier] NULL,
	[product_id] [uniqueidentifier] NULL,
	[machine_id] [uniqueidentifier] NULL,
	[operator_id] [uniqueidentifier] NULL,
	[customer_id] [uniqueidentifier] NULL,
	[stroke_number] [int] NULL,
	[quantity_affected] [int] NULL,
	[quantity_quarantined] [int] NULL,
	[quantity_scrapped] [int] NULL,
	[quantity_reworked] [int] NULL,
	[cost_scrap_eur] [decimal](12, 2) NULL,
	[cost_rework_eur] [decimal](12, 2) NULL,
	[cost_sorting_eur] [decimal](12, 2) NULL,
	[cost_total_eur]  AS ((isnull([cost_scrap_eur],(0))+isnull([cost_rework_eur],(0)))+isnull([cost_sorting_eur],(0))),
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[containment_action] [nvarchar](1000) COLLATE Modern_Spanish_CI_AS NULL,
	[containment_by] [uniqueidentifier] NULL,
	[containment_at] [datetime2](7) NULL,
	[eight_d_id] [uniqueidentifier] NULL,
	[document_chain_id] [uniqueidentifier] NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[closed_at] [datetime2](7) NULL,
	[closed_by] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_non_conformities_nc_code] UNIQUE NONCLUSTERED 
(
	[nc_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[non_conformities]') AND name = N'idx_FK_quality_non_conformities_company')
CREATE NONCLUSTERED INDEX [idx_FK_quality_non_conformities_company] ON [quality].[non_conformities]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[non_conformities]') AND name = N'IX_non_conformities_closed_by_fk')
CREATE NONCLUSTERED INDEX [IX_non_conformities_closed_by_fk] ON [quality].[non_conformities]
(
	[closed_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[non_conformities]') AND name = N'IX_non_conformities_created')
CREATE NONCLUSTERED INDEX [IX_non_conformities_created] ON [quality].[non_conformities]
(
	[created_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[non_conformities]') AND name = N'IX_non_conformities_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_non_conformities_created_by_fk] ON [quality].[non_conformities]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[non_conformities]') AND name = N'IX_non_conformities_customer_id_fk')
CREATE NONCLUSTERED INDEX [IX_non_conformities_customer_id_fk] ON [quality].[non_conformities]
(
	[customer_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[non_conformities]') AND name = N'IX_non_conformities_die')
CREATE NONCLUSTERED INDEX [IX_non_conformities_die] ON [quality].[non_conformities]
(
	[die_id] ASC
)
WHERE ([die_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[non_conformities]') AND name = N'IX_non_conformities_document_chain_id_fk')
CREATE NONCLUSTERED INDEX [IX_non_conformities_document_chain_id_fk] ON [quality].[non_conformities]
(
	[document_chain_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[non_conformities]') AND name = N'IX_non_conformities_eight_d_id_fk')
CREATE NONCLUSTERED INDEX [IX_non_conformities_eight_d_id_fk] ON [quality].[non_conformities]
(
	[eight_d_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[non_conformities]') AND name = N'IX_non_conformities_machine_id_fk')
CREATE NONCLUSTERED INDEX [IX_non_conformities_machine_id_fk] ON [quality].[non_conformities]
(
	[machine_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[non_conformities]') AND name = N'IX_non_conformities_operator_id_fk')
CREATE NONCLUSTERED INDEX [IX_non_conformities_operator_id_fk] ON [quality].[non_conformities]
(
	[operator_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[non_conformities]') AND name = N'IX_non_conformities_product')
CREATE NONCLUSTERED INDEX [IX_non_conformities_product] ON [quality].[non_conformities]
(
	[product_id] ASC
)
WHERE ([product_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[non_conformities]') AND name = N'IX_non_conformities_severity')
CREATE NONCLUSTERED INDEX [IX_non_conformities_severity] ON [quality].[non_conformities]
(
	[severity] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[non_conformities]') AND name = N'IX_non_conformities_source_wo_id_fk')
CREATE NONCLUSTERED INDEX [IX_non_conformities_source_wo_id_fk] ON [quality].[non_conformities]
(
	[source_wo_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[non_conformities]') AND name = N'IX_non_conformities_status')
CREATE NONCLUSTERED INDEX [IX_non_conformities_status] ON [quality].[non_conformities]
(
	[status] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__non_conformi__id__49067356]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[non_conformities] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__non_confo__sever__4AEEBBC8]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[non_conformities] ADD  DEFAULT ('menor') FOR [severity]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__non_confo__statu__4BE2E001]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[non_conformities] ADD  DEFAULT ('abierta') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__non_confo__creat__4CD7043A]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[non_conformities] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__non_confo__is_ac__4DCB2873]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[non_conformities] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__non_confo__modif__393194EE]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[non_conformities] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__non_confo__is_de__7C3F2BF5]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[non_conformities] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_non_conformities_closed_by]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformities]'))
ALTER TABLE [quality].[non_conformities]  WITH CHECK ADD  CONSTRAINT [FK_non_conformities_closed_by] FOREIGN KEY([closed_by])
REFERENCES [dome_iam].[users] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_non_conformities_closed_by]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformities]'))
ALTER TABLE [quality].[non_conformities] CHECK CONSTRAINT [FK_non_conformities_closed_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_non_conformities_created_by]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformities]'))
ALTER TABLE [quality].[non_conformities]  WITH CHECK ADD  CONSTRAINT [FK_non_conformities_created_by] FOREIGN KEY([created_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_non_conformities_created_by]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformities]'))
ALTER TABLE [quality].[non_conformities] CHECK CONSTRAINT [FK_non_conformities_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_non_conformities_customer_id]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformities]'))
ALTER TABLE [quality].[non_conformities]  WITH CHECK ADD  CONSTRAINT [FK_non_conformities_customer_id] FOREIGN KEY([customer_id])
REFERENCES [engineering].[customers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_non_conformities_customer_id]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformities]'))
ALTER TABLE [quality].[non_conformities] CHECK CONSTRAINT [FK_non_conformities_customer_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_non_conformities_die_id_to_dies]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformities]'))
ALTER TABLE [quality].[non_conformities]  WITH CHECK ADD  CONSTRAINT [FK_non_conformities_die_id_to_dies] FOREIGN KEY([die_id])
REFERENCES [engineering].[dies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_non_conformities_die_id_to_dies]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformities]'))
ALTER TABLE [quality].[non_conformities] CHECK CONSTRAINT [FK_non_conformities_die_id_to_dies]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_non_conformities_document_chain_id]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformities]'))
ALTER TABLE [quality].[non_conformities]  WITH CHECK ADD  CONSTRAINT [FK_non_conformities_document_chain_id] FOREIGN KEY([document_chain_id])
REFERENCES [quality].[document_chain] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_non_conformities_document_chain_id]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformities]'))
ALTER TABLE [quality].[non_conformities] CHECK CONSTRAINT [FK_non_conformities_document_chain_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_non_conformities_eight_d_id]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformities]'))
ALTER TABLE [quality].[non_conformities]  WITH CHECK ADD  CONSTRAINT [FK_non_conformities_eight_d_id] FOREIGN KEY([eight_d_id])
REFERENCES [quality].[eight_d_workflow] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_non_conformities_eight_d_id]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformities]'))
ALTER TABLE [quality].[non_conformities] CHECK CONSTRAINT [FK_non_conformities_eight_d_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_non_conformities_machine_id_to_machines]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformities]'))
ALTER TABLE [quality].[non_conformities]  WITH CHECK ADD  CONSTRAINT [FK_non_conformities_machine_id_to_machines] FOREIGN KEY([machine_id])
REFERENCES [master].[machines] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_non_conformities_machine_id_to_machines]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformities]'))
ALTER TABLE [quality].[non_conformities] CHECK CONSTRAINT [FK_non_conformities_machine_id_to_machines]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_non_conformities_operator_id]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformities]'))
ALTER TABLE [quality].[non_conformities]  WITH CHECK ADD  CONSTRAINT [FK_non_conformities_operator_id] FOREIGN KEY([operator_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_non_conformities_operator_id]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformities]'))
ALTER TABLE [quality].[non_conformities] CHECK CONSTRAINT [FK_non_conformities_operator_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_non_conformities_product_id]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformities]'))
ALTER TABLE [quality].[non_conformities]  WITH CHECK ADD  CONSTRAINT [FK_non_conformities_product_id] FOREIGN KEY([product_id])
REFERENCES [engineering].[products] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_non_conformities_product_id]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformities]'))
ALTER TABLE [quality].[non_conformities] CHECK CONSTRAINT [FK_non_conformities_product_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_non_conformities_source_wo_id]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformities]'))
ALTER TABLE [quality].[non_conformities]  WITH CHECK ADD  CONSTRAINT [FK_non_conformities_source_wo_id] FOREIGN KEY([source_wo_id])
REFERENCES [maintenance].[work_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_non_conformities_source_wo_id]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformities]'))
ALTER TABLE [quality].[non_conformities] CHECK CONSTRAINT [FK_non_conformities_source_wo_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_non_conformities_company]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformities]'))
ALTER TABLE [quality].[non_conformities]  WITH CHECK ADD  CONSTRAINT [FK_quality_non_conformities_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_non_conformities_company]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformities]'))
ALTER TABLE [quality].[non_conformities] CHECK CONSTRAINT [FK_quality_non_conformities_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CHK_quality_non_conformities_cost_rework_eur_nn]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformities]'))
ALTER TABLE [quality].[non_conformities]  WITH CHECK ADD  CONSTRAINT [CHK_quality_non_conformities_cost_rework_eur_nn] CHECK  (([cost_rework_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CHK_quality_non_conformities_cost_rework_eur_nn]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformities]'))
ALTER TABLE [quality].[non_conformities] CHECK CONSTRAINT [CHK_quality_non_conformities_cost_rework_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CHK_quality_non_conformities_cost_scrap_eur_nn]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformities]'))
ALTER TABLE [quality].[non_conformities]  WITH CHECK ADD  CONSTRAINT [CHK_quality_non_conformities_cost_scrap_eur_nn] CHECK  (([cost_scrap_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CHK_quality_non_conformities_cost_scrap_eur_nn]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformities]'))
ALTER TABLE [quality].[non_conformities] CHECK CONSTRAINT [CHK_quality_non_conformities_cost_scrap_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CHK_quality_non_conformities_cost_sorting_eur_nn]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformities]'))
ALTER TABLE [quality].[non_conformities]  WITH CHECK ADD  CONSTRAINT [CHK_quality_non_conformities_cost_sorting_eur_nn] CHECK  (([cost_sorting_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CHK_quality_non_conformities_cost_sorting_eur_nn]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformities]'))
ALTER TABLE [quality].[non_conformities] CHECK CONSTRAINT [CHK_quality_non_conformities_cost_sorting_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CHK_quality_non_conformities_quantity_affected_nn]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformities]'))
ALTER TABLE [quality].[non_conformities]  WITH CHECK ADD  CONSTRAINT [CHK_quality_non_conformities_quantity_affected_nn] CHECK  (([quantity_affected]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CHK_quality_non_conformities_quantity_affected_nn]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformities]'))
ALTER TABLE [quality].[non_conformities] CHECK CONSTRAINT [CHK_quality_non_conformities_quantity_affected_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CHK_quality_non_conformities_quantity_quarantined_nn]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformities]'))
ALTER TABLE [quality].[non_conformities]  WITH CHECK ADD  CONSTRAINT [CHK_quality_non_conformities_quantity_quarantined_nn] CHECK  (([quantity_quarantined]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CHK_quality_non_conformities_quantity_quarantined_nn]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformities]'))
ALTER TABLE [quality].[non_conformities] CHECK CONSTRAINT [CHK_quality_non_conformities_quantity_quarantined_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CHK_quality_non_conformities_quantity_reworked_nn]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformities]'))
ALTER TABLE [quality].[non_conformities]  WITH CHECK ADD  CONSTRAINT [CHK_quality_non_conformities_quantity_reworked_nn] CHECK  (([quantity_reworked]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CHK_quality_non_conformities_quantity_reworked_nn]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformities]'))
ALTER TABLE [quality].[non_conformities] CHECK CONSTRAINT [CHK_quality_non_conformities_quantity_reworked_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CHK_quality_non_conformities_quantity_scrapped_nn]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformities]'))
ALTER TABLE [quality].[non_conformities]  WITH CHECK ADD  CONSTRAINT [CHK_quality_non_conformities_quantity_scrapped_nn] CHECK  (([quantity_scrapped]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CHK_quality_non_conformities_quantity_scrapped_nn]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformities]'))
ALTER TABLE [quality].[non_conformities] CHECK CONSTRAINT [CHK_quality_non_conformities_quantity_scrapped_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_non_conformities_defect_type]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformities]'))
ALTER TABLE [quality].[non_conformities]  WITH CHECK ADD  CONSTRAINT [CK_non_conformities_defect_type] CHECK  (([defect_type] IS NULL OR ([defect_type]='proceso' OR [defect_type]='material' OR [defect_type]='funcional' OR [defect_type]='visual' OR [defect_type]='dimensional')))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_non_conformities_defect_type]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformities]'))
ALTER TABLE [quality].[non_conformities] CHECK CONSTRAINT [CK_non_conformities_defect_type]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_non_conformities_severity]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformities]'))
ALTER TABLE [quality].[non_conformities]  WITH CHECK ADD  CONSTRAINT [CK_non_conformities_severity] CHECK  (([severity]='critica' OR [severity]='mayor' OR [severity]='menor'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_non_conformities_severity]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformities]'))
ALTER TABLE [quality].[non_conformities] CHECK CONSTRAINT [CK_non_conformities_severity]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_non_conformities_source_type]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformities]'))
ALTER TABLE [quality].[non_conformities]  WITH CHECK ADD  CONSTRAINT [CK_non_conformities_source_type] CHECK  (([source_type]='interno' OR [source_type]='proveedor' OR [source_type]='cliente' OR [source_type]='auditoria' OR [source_type]='control_funcional' OR [source_type]='control_visual' OR [source_type]='medicion_nok'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_non_conformities_source_type]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformities]'))
ALTER TABLE [quality].[non_conformities] CHECK CONSTRAINT [CK_non_conformities_source_type]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_non_conformities_status]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformities]'))
ALTER TABLE [quality].[non_conformities]  WITH CHECK ADD  CONSTRAINT [CK_non_conformities_status] CHECK  (([status]='cerrada' OR [status]='verificacion' OR [status]='accion_correctiva' OR [status]='analisis' OR [status]='contencion' OR [status]='abierta'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_non_conformities_status]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformities]'))
ALTER TABLE [quality].[non_conformities] CHECK CONSTRAINT [CK_non_conformities_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_non_conformities_stroke_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformities]'))
ALTER TABLE [quality].[non_conformities]  WITH CHECK ADD  CONSTRAINT [CK_non_conformities_stroke_number_nonneg] CHECK  (([stroke_number] IS NULL OR [stroke_number]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_non_conformities_stroke_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[quality].[non_conformities]'))
ALTER TABLE [quality].[non_conformities] CHECK CONSTRAINT [CK_non_conformities_stroke_number_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_non_conformities_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_non_conformities_audit] ON [quality].[non_conformities]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''non_conformities'', @id, @op, SYSTEM_USER, N''quality'')
        END' 
GO
ALTER TABLE [quality].[non_conformities] ENABLE TRIGGER [tr_non_conformities_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_non_conformities_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_non_conformities_modified_at] ON [quality].[non_conformities] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[non_conformities] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [quality].[non_conformities] ENABLE TRIGGER [TR_non_conformities_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_non_conformities]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_non_conformities] ON [quality].[non_conformities]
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
                    ''quality.non_conformities'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[non_conformities] ENABLE TRIGGER [trg_audit_quality_non_conformities]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[ppap_elements]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[ppap_elements](
	[id] [uniqueidentifier] NOT NULL,
	[ppap_id] [uniqueidentifier] NOT NULL,
	[element_number] [int] NOT NULL,
	[element_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[source_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[source_document_chain_id] [uniqueidentifier] NULL,
	[source_file_path] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[notes] [nvarchar](1000) COLLATE Modern_Spanish_CI_AS NULL,
	[reviewed_by] [uniqueidentifier] NULL,
	[reviewed_at] [datetime2](7) NULL,
	[is_required] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_ppap_elem_number] UNIQUE NONCLUSTERED 
(
	[ppap_id] ASC,
	[element_number] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[ppap_elements]') AND name = N'IX_ppap_elements_ppap_id')
CREATE NONCLUSTERED INDEX [IX_ppap_elements_ppap_id] ON [quality].[ppap_elements]
(
	[ppap_id] ASC
)
INCLUDE([element_number],[status],[is_required]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[ppap_elements]') AND name = N'IX_ppap_elements_reviewed_by_fk')
CREATE NONCLUSTERED INDEX [IX_ppap_elements_reviewed_by_fk] ON [quality].[ppap_elements]
(
	[reviewed_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__ppap_element__id__2E1D72F0]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[ppap_elements] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__ppap_elem__sourc__2F119729]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[ppap_elements] ADD  DEFAULT ('manual') FOR [source_type]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__ppap_elem__statu__30F9DF9B]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[ppap_elements] ADD  DEFAULT ('pendiente') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__ppap_elem__is_re__32E2280D]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[ppap_elements] ADD  DEFAULT ((1)) FOR [is_required]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__ppap_elem__creat__33D64C46]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[ppap_elements] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__ppap_elem__modif__34CA707F]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[ppap_elements] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__ppap_elem__is_de__7D33502E]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[ppap_elements] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_ppap_elem_ppap]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_elements]'))
ALTER TABLE [quality].[ppap_elements]  WITH CHECK ADD  CONSTRAINT [FK_ppap_elem_ppap] FOREIGN KEY([ppap_id])
REFERENCES [quality].[ppap_submissions] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_ppap_elem_ppap]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_elements]'))
ALTER TABLE [quality].[ppap_elements] CHECK CONSTRAINT [FK_ppap_elem_ppap]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_ppap_elements_reviewed_by]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_elements]'))
ALTER TABLE [quality].[ppap_elements]  WITH CHECK ADD  CONSTRAINT [FK_ppap_elements_reviewed_by] FOREIGN KEY([reviewed_by])
REFERENCES [dome_iam].[users] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_ppap_elements_reviewed_by]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_elements]'))
ALTER TABLE [quality].[ppap_elements] CHECK CONSTRAINT [FK_ppap_elements_reviewed_by]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_ppap_elem_num_range]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_elements]'))
ALTER TABLE [quality].[ppap_elements]  WITH CHECK ADD  CONSTRAINT [CK_ppap_elem_num_range] CHECK  (([element_number]>=(1) AND [element_number]<=(18)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_ppap_elem_num_range]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_elements]'))
ALTER TABLE [quality].[ppap_elements] CHECK CONSTRAINT [CK_ppap_elem_num_range]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_ppap_elem_source]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_elements]'))
ALTER TABLE [quality].[ppap_elements]  WITH CHECK ADD  CONSTRAINT [CK_ppap_elem_source] CHECK  (([source_type]='externo' OR [source_type]='manual' OR [source_type]='auto'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_ppap_elem_source]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_elements]'))
ALTER TABLE [quality].[ppap_elements] CHECK CONSTRAINT [CK_ppap_elem_source]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_ppap_elem_status]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_elements]'))
ALTER TABLE [quality].[ppap_elements]  WITH CHECK ADD  CONSTRAINT [CK_ppap_elem_status] CHECK  (([status]='aprobado' OR [status]='no_aplica' OR [status]='disponible' OR [status]='pendiente'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_ppap_elem_status]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_elements]'))
ALTER TABLE [quality].[ppap_elements] CHECK CONSTRAINT [CK_ppap_elem_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_ppap_elements_element_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_elements]'))
ALTER TABLE [quality].[ppap_elements]  WITH CHECK ADD  CONSTRAINT [CK_ppap_elements_element_number_nonneg] CHECK  (([element_number] IS NULL OR [element_number]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_ppap_elements_element_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_elements]'))
ALTER TABLE [quality].[ppap_elements] CHECK CONSTRAINT [CK_ppap_elements_element_number_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_ppap_elements_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_ppap_elements_audit] ON [quality].[ppap_elements]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''ppap_elements'', @id, @op, SYSTEM_USER, N''quality'')
        END' 
GO
ALTER TABLE [quality].[ppap_elements] ENABLE TRIGGER [tr_ppap_elements_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_ppap_elements_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_ppap_elements_modified_at] ON [quality].[ppap_elements] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[ppap_elements] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [quality].[ppap_elements] ENABLE TRIGGER [TR_ppap_elements_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_ppap_elements]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_ppap_elements] ON [quality].[ppap_elements]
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
                    ''quality.ppap_elements'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[ppap_elements] ENABLE TRIGGER [trg_audit_quality_ppap_elements]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[ppap_retention_overrides]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[ppap_retention_overrides](
	[override_id] [uniqueidentifier] NOT NULL,
	[table_name] [nvarchar](120) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[row_pk] [nvarchar](80) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[reason] [nvarchar](800) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[authorized_by] [uniqueidentifier] NOT NULL,
	[authorized_at] [datetime2](7) NOT NULL,
	[expires_at] [datetime2](7) NULL,
	[is_active] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[department_id] [uniqueidentifier] NULL,
	[is_demo_data] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](128) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](128) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [PK_quality_ppap_retention_overrides] PRIMARY KEY CLUSTERED 
(
	[override_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[ppap_retention_overrides]') AND name = N'IX_pro_active')
CREATE NONCLUSTERED INDEX [IX_pro_active] ON [quality].[ppap_retention_overrides]
(
	[is_active] ASC,
	[expires_at] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[ppap_retention_overrides]') AND name = N'IX_pro_table_row')
CREATE NONCLUSTERED INDEX [IX_pro_table_row] ON [quality].[ppap_retention_overrides]
(
	[table_name] ASC,
	[row_pk] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_pro_id]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[ppap_retention_overrides] ADD  CONSTRAINT [DF_pro_id]  DEFAULT (newsequentialid()) FOR [override_id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_pro_auth]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[ppap_retention_overrides] ADD  CONSTRAINT [DF_pro_auth]  DEFAULT (sysutcdatetime()) FOR [authorized_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_pro_active]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[ppap_retention_overrides] ADD  CONSTRAINT [DF_pro_active]  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_ppap_retention_overrides_is_demo_data_udf]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[ppap_retention_overrides] ADD  CONSTRAINT [DF_ppap_retention_overrides_is_demo_data_udf]  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_pro_created_at]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[ppap_retention_overrides] ADD  CONSTRAINT [DF_pro_created_at]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_pro_created_by]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[ppap_retention_overrides] ADD  CONSTRAINT [DF_pro_created_by]  DEFAULT (suser_sname()) FOR [created_by]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_ppap_retention_overrides]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[trg_audit_quality_ppap_retention_overrides] ON [quality].[ppap_retention_overrides]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''quality.ppap_retention_overrides'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [quality].[ppap_retention_overrides] ENABLE TRIGGER [trg_audit_quality_ppap_retention_overrides]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[ppap_spc_evidence]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[ppap_spc_evidence](
	[id] [uniqueidentifier] NOT NULL,
	[ppap_submission_id] [uniqueidentifier] NOT NULL,
	[spc_chart_id] [uniqueidentifier] NOT NULL,
	[evidence_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[cpk_value] [decimal](6, 3) NULL,
	[ppk_value] [decimal](6, 3) NULL,
	[sample_size] [int] NULL,
	[verdict] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[linked_at] [datetime2](7) NOT NULL,
	[linked_by] [uniqueidentifier] NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [PK_ppap_spc_evidence] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[ppap_spc_evidence]') AND name = N'IX_ppap_spc_chart')
CREATE NONCLUSTERED INDEX [IX_ppap_spc_chart] ON [quality].[ppap_spc_evidence]
(
	[spc_chart_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[ppap_spc_evidence]') AND name = N'IX_ppap_spc_ppap')
CREATE NONCLUSTERED INDEX [IX_ppap_spc_ppap] ON [quality].[ppap_spc_evidence]
(
	[ppap_submission_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__ppap_spc_evi__id__7465D2A7]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[ppap_spc_evidence] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__ppap_spc___evide__7559F6E0]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[ppap_spc_evidence] ADD  DEFAULT ('INITIAL_STUDY') FOR [evidence_type]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__ppap_spc___verdi__77423F52]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[ppap_spc_evidence] ADD  DEFAULT ('PENDING') FOR [verdict]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__ppap_spc___linke__792A87C4]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[ppap_spc_evidence] ADD  DEFAULT (sysutcdatetime()) FOR [linked_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__ppap_spc___creat__50335F29]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[ppap_spc_evidence] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__ppap_spc___modif__53B08100]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[ppap_spc_evidence] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_ppap_spc_evidence_ppap_submission_id]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_spc_evidence]'))
ALTER TABLE [quality].[ppap_spc_evidence]  WITH CHECK ADD  CONSTRAINT [FK_ppap_spc_evidence_ppap_submission_id] FOREIGN KEY([ppap_submission_id])
REFERENCES [quality].[ppap_submissions] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_ppap_spc_evidence_ppap_submission_id]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_spc_evidence]'))
ALTER TABLE [quality].[ppap_spc_evidence] CHECK CONSTRAINT [FK_ppap_spc_evidence_ppap_submission_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK__ppap_spc___evide__764E1B19]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_spc_evidence]'))
ALTER TABLE [quality].[ppap_spc_evidence]  WITH CHECK ADD CHECK  (([evidence_type]='HISTOGRAM' OR [evidence_type]='RUN_CHART' OR [evidence_type]='CAPABILITY' OR [evidence_type]='ONGOING' OR [evidence_type]='INITIAL_STUDY'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK__ppap_spc___verdi__7836638B]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_spc_evidence]'))
ALTER TABLE [quality].[ppap_spc_evidence]  WITH CHECK ADD CHECK  (([verdict]='FAIL' OR [verdict]='CONDITIONAL' OR [verdict]='PASS' OR [verdict]='PENDING'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_ppap_spc_sample]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_spc_evidence]'))
ALTER TABLE [quality].[ppap_spc_evidence]  WITH CHECK ADD  CONSTRAINT [CK_ppap_spc_sample] CHECK  (([sample_size]>(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_ppap_spc_sample]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_spc_evidence]'))
ALTER TABLE [quality].[ppap_spc_evidence] CHECK CONSTRAINT [CK_ppap_spc_sample]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_ppap_spc_evidence_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_ppap_spc_evidence_audit] ON [quality].[ppap_spc_evidence]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''ppap_spc_evidence'', @id, @op, SYSTEM_USER, N''quality'')
        END' 
GO
ALTER TABLE [quality].[ppap_spc_evidence] ENABLE TRIGGER [tr_ppap_spc_evidence_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_ppap_spc_evidence_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_ppap_spc_evidence_modified_at] ON [quality].[ppap_spc_evidence] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[ppap_spc_evidence] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [quality].[ppap_spc_evidence] ENABLE TRIGGER [TR_ppap_spc_evidence_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_ppap_spc_evidence]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_ppap_spc_evidence] ON [quality].[ppap_spc_evidence]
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
                    ''quality.ppap_spc_evidence'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[ppap_spc_evidence] ENABLE TRIGGER [trg_audit_quality_ppap_spc_evidence]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[ppap_submissions]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[ppap_submissions](
	[id] [uniqueidentifier] NOT NULL,
	[ppap_code] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[submission_level] [tinyint] NOT NULL,
	[submission_date] [date] NOT NULL,
	[product_id] [uniqueidentifier] NULL,
	[product_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[part_number] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[revision] [nvarchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[customer_id] [uniqueidentifier] NULL,
	[customer_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[e01_design_records] [varchar](3) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[e02_eng_change_docs] [varchar](3) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[e03_customer_approval] [varchar](3) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[e04_dfmea] [varchar](3) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[e05_process_flow] [varchar](3) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[e06_pfmea] [varchar](3) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[e07_control_plan] [varchar](3) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[e08_msa_studies] [varchar](3) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[e09_dimensional_results] [varchar](3) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[e10_material_test_results] [varchar](3) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[e11_initial_process_studies] [varchar](3) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[e12_qualified_lab_docs] [varchar](3) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[e13_appearance_approval] [varchar](3) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[e14_sample_parts] [varchar](3) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[e15_master_sample] [varchar](3) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[e16_checking_aids] [varchar](3) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[e17_customer_specific_reqs] [varchar](3) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[e18_psw] [varchar](3) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[psw_number] [varchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[psw_weight] [decimal](10, 3) NULL,
	[psw_material] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[status] [varchar](15) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[customer_decision] [varchar](15) COLLATE Modern_Spanish_CI_AS NULL,
	[customer_decision_date] [date] NULL,
	[customer_comments] [nvarchar](1000) COLLATE Modern_Spanish_CI_AS NULL,
	[responsible_id] [uniqueidentifier] NULL,
	[approved_by] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[die_id] [uniqueidentifier] NULL,
	[ppap_level] [int] NOT NULL,
	[customer_response] [varchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[customer_response_date] [datetime2](7) NULL,
	[customer_response_notes] [nvarchar](2000) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
	[ai_model_hash] [nvarchar](64) COLLATE Modern_Spanish_CI_AS NULL,
	[ai_prediction_id] [uniqueidentifier] NULL,
	[die_component_id] [uniqueidentifier] NULL,
	[mdct_component_type_id] [int] NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[ppap_submissions]') AND name = N'idx_FK__ppap_subm__appro__12B48446')
CREATE NONCLUSTERED INDEX [idx_FK__ppap_subm__appro__12B48446] ON [quality].[ppap_submissions]
(
	[approved_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[ppap_submissions]') AND name = N'idx_FK__ppap_subm__respo__11C0600D')
CREATE NONCLUSTERED INDEX [idx_FK__ppap_subm__respo__11C0600D] ON [quality].[ppap_submissions]
(
	[responsible_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[ppap_submissions]') AND name = N'ix_ppap_customer')
CREATE NONCLUSTERED INDEX [ix_ppap_customer] ON [quality].[ppap_submissions]
(
	[customer_name] ASC,
	[submission_date] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[ppap_submissions]') AND name = N'ix_ppap_product')
CREATE NONCLUSTERED INDEX [ix_ppap_product] ON [quality].[ppap_submissions]
(
	[part_number] ASC,
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[ppap_submissions]') AND name = N'ix_ppap_status')
CREATE NONCLUSTERED INDEX [ix_ppap_status] ON [quality].[ppap_submissions]
(
	[status] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[ppap_submissions]') AND name = N'IX_ppap_submissions_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_ppap_submissions_company_id_fk] ON [quality].[ppap_submissions]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[ppap_submissions]') AND name = N'IX_ppap_submissions_customer_id_fk')
CREATE NONCLUSTERED INDEX [IX_ppap_submissions_customer_id_fk] ON [quality].[ppap_submissions]
(
	[customer_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[ppap_submissions]') AND name = N'IX_ppap_submissions_die_id_fk')
CREATE NONCLUSTERED INDEX [IX_ppap_submissions_die_id_fk] ON [quality].[ppap_submissions]
(
	[die_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[ppap_submissions]') AND name = N'IX_ppap_submissions_product_id_fk')
CREATE NONCLUSTERED INDEX [IX_ppap_submissions_product_id_fk] ON [quality].[ppap_submissions]
(
	[product_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__ppap_submiss__id__68BE4A7A]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[ppap_submissions] ADD  DEFAULT (newid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__ppap_subm__submi__6AA692EC]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[ppap_submissions] ADD  DEFAULT ((3)) FOR [submission_level]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__ppap_subm__e01_d__6C8EDB5E]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[ppap_submissions] ADD  DEFAULT ('N/A') FOR [e01_design_records]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__ppap_subm__e02_e__6E7723D0]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[ppap_submissions] ADD  DEFAULT ('N/A') FOR [e02_eng_change_docs]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__ppap_subm__e03_c__705F6C42]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[ppap_submissions] ADD  DEFAULT ('N/A') FOR [e03_customer_approval]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__ppap_subm__e04_d__7247B4B4]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[ppap_submissions] ADD  DEFAULT ('N/A') FOR [e04_dfmea]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__ppap_subm__e05_p__742FFD26]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[ppap_submissions] ADD  DEFAULT ('PND') FOR [e05_process_flow]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__ppap_subm__e06_p__76184598]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[ppap_submissions] ADD  DEFAULT ('PND') FOR [e06_pfmea]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__ppap_subm__e07_c__78008E0A]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[ppap_submissions] ADD  DEFAULT ('PND') FOR [e07_control_plan]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__ppap_subm__e08_m__79E8D67C]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[ppap_submissions] ADD  DEFAULT ('PND') FOR [e08_msa_studies]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__ppap_subm__e09_d__7BD11EEE]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[ppap_submissions] ADD  DEFAULT ('PND') FOR [e09_dimensional_results]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__ppap_subm__e10_m__7DB96760]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[ppap_submissions] ADD  DEFAULT ('PND') FOR [e10_material_test_results]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__ppap_subm__e11_i__7FA1AFD2]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[ppap_submissions] ADD  DEFAULT ('PND') FOR [e11_initial_process_studies]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__ppap_subm__e12_q__0189F844]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[ppap_submissions] ADD  DEFAULT ('N/A') FOR [e12_qualified_lab_docs]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__ppap_subm__e13_a__037240B6]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[ppap_submissions] ADD  DEFAULT ('N/A') FOR [e13_appearance_approval]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__ppap_subm__e14_s__055A8928]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[ppap_submissions] ADD  DEFAULT ('PND') FOR [e14_sample_parts]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__ppap_subm__e15_m__0742D19A]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[ppap_submissions] ADD  DEFAULT ('N/A') FOR [e15_master_sample]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__ppap_subm__e16_c__092B1A0C]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[ppap_submissions] ADD  DEFAULT ('N/A') FOR [e16_checking_aids]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__ppap_subm__e17_c__0B13627E]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[ppap_submissions] ADD  DEFAULT ('N/A') FOR [e17_customer_specific_reqs]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__ppap_subm__e18_p__0CFBAAF0]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[ppap_submissions] ADD  DEFAULT ('PND') FOR [e18_psw]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__ppap_subm__statu__0EE3F362]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[ppap_submissions] ADD  DEFAULT ('in_preparation') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__ppap_subm__is_ac__13A8A87F]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[ppap_submissions] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__ppap_subm__creat__149CCCB8]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[ppap_submissions] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__ppap_subm__modif__1590F0F1]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[ppap_submissions] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__ppap_subm__ppap___37A6DD2A]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[ppap_submissions] ADD  DEFAULT ((3)) FOR [ppap_level]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__ppap_subm__is_de__7E277467]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[ppap_submissions] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK__ppap_subm__appro__12B48446]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions]  WITH CHECK ADD FOREIGN KEY([approved_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK__ppap_subm__respo__11C0600D]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions]  WITH CHECK ADD FOREIGN KEY([responsible_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_ppap_submissions_customer_id]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions]  WITH CHECK ADD  CONSTRAINT [FK_ppap_submissions_customer_id] FOREIGN KEY([customer_id])
REFERENCES [engineering].[customers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_ppap_submissions_customer_id]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions] CHECK CONSTRAINT [FK_ppap_submissions_customer_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_ppap_submissions_die_id_to_dies]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions]  WITH CHECK ADD  CONSTRAINT [FK_ppap_submissions_die_id_to_dies] FOREIGN KEY([die_id])
REFERENCES [engineering].[dies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_ppap_submissions_die_id_to_dies]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions] CHECK CONSTRAINT [FK_ppap_submissions_die_id_to_dies]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_ppap_submissions_product_id]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions]  WITH CHECK ADD  CONSTRAINT [FK_ppap_submissions_product_id] FOREIGN KEY([product_id])
REFERENCES [engineering].[products] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_ppap_submissions_product_id]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions] CHECK CONSTRAINT [FK_ppap_submissions_product_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_ppap_submissions_company]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions]  WITH CHECK ADD  CONSTRAINT [FK_quality_ppap_submissions_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_ppap_submissions_company]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions] CHECK CONSTRAINT [FK_quality_ppap_submissions_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_pp01]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions]  WITH CHECK ADD  CONSTRAINT [ck_pp01] CHECK  (([e01_design_records]='PND' OR [e01_design_records]='N/A' OR [e01_design_records]='NOK' OR [e01_design_records]='OK'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_pp01]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions] CHECK CONSTRAINT [ck_pp01]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_pp02]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions]  WITH CHECK ADD  CONSTRAINT [ck_pp02] CHECK  (([e02_eng_change_docs]='PND' OR [e02_eng_change_docs]='N/A' OR [e02_eng_change_docs]='NOK' OR [e02_eng_change_docs]='OK'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_pp02]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions] CHECK CONSTRAINT [ck_pp02]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_pp03]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions]  WITH CHECK ADD  CONSTRAINT [ck_pp03] CHECK  (([e03_customer_approval]='PND' OR [e03_customer_approval]='N/A' OR [e03_customer_approval]='NOK' OR [e03_customer_approval]='OK'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_pp03]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions] CHECK CONSTRAINT [ck_pp03]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_pp04]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions]  WITH CHECK ADD  CONSTRAINT [ck_pp04] CHECK  (([e04_dfmea]='PND' OR [e04_dfmea]='N/A' OR [e04_dfmea]='NOK' OR [e04_dfmea]='OK'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_pp04]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions] CHECK CONSTRAINT [ck_pp04]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_pp05]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions]  WITH CHECK ADD  CONSTRAINT [ck_pp05] CHECK  (([e05_process_flow]='PND' OR [e05_process_flow]='N/A' OR [e05_process_flow]='NOK' OR [e05_process_flow]='OK'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_pp05]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions] CHECK CONSTRAINT [ck_pp05]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_pp06]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions]  WITH CHECK ADD  CONSTRAINT [ck_pp06] CHECK  (([e06_pfmea]='PND' OR [e06_pfmea]='N/A' OR [e06_pfmea]='NOK' OR [e06_pfmea]='OK'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_pp06]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions] CHECK CONSTRAINT [ck_pp06]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_pp07]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions]  WITH CHECK ADD  CONSTRAINT [ck_pp07] CHECK  (([e07_control_plan]='PND' OR [e07_control_plan]='N/A' OR [e07_control_plan]='NOK' OR [e07_control_plan]='OK'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_pp07]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions] CHECK CONSTRAINT [ck_pp07]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_pp08]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions]  WITH CHECK ADD  CONSTRAINT [ck_pp08] CHECK  (([e08_msa_studies]='PND' OR [e08_msa_studies]='N/A' OR [e08_msa_studies]='NOK' OR [e08_msa_studies]='OK'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_pp08]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions] CHECK CONSTRAINT [ck_pp08]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_pp09]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions]  WITH CHECK ADD  CONSTRAINT [ck_pp09] CHECK  (([e09_dimensional_results]='PND' OR [e09_dimensional_results]='N/A' OR [e09_dimensional_results]='NOK' OR [e09_dimensional_results]='OK'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_pp09]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions] CHECK CONSTRAINT [ck_pp09]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_pp10]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions]  WITH CHECK ADD  CONSTRAINT [ck_pp10] CHECK  (([e10_material_test_results]='PND' OR [e10_material_test_results]='N/A' OR [e10_material_test_results]='NOK' OR [e10_material_test_results]='OK'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_pp10]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions] CHECK CONSTRAINT [ck_pp10]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_pp11]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions]  WITH CHECK ADD  CONSTRAINT [ck_pp11] CHECK  (([e11_initial_process_studies]='PND' OR [e11_initial_process_studies]='N/A' OR [e11_initial_process_studies]='NOK' OR [e11_initial_process_studies]='OK'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_pp11]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions] CHECK CONSTRAINT [ck_pp11]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_pp12]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions]  WITH CHECK ADD  CONSTRAINT [ck_pp12] CHECK  (([e12_qualified_lab_docs]='PND' OR [e12_qualified_lab_docs]='N/A' OR [e12_qualified_lab_docs]='NOK' OR [e12_qualified_lab_docs]='OK'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_pp12]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions] CHECK CONSTRAINT [ck_pp12]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_pp13]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions]  WITH CHECK ADD  CONSTRAINT [ck_pp13] CHECK  (([e13_appearance_approval]='PND' OR [e13_appearance_approval]='N/A' OR [e13_appearance_approval]='NOK' OR [e13_appearance_approval]='OK'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_pp13]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions] CHECK CONSTRAINT [ck_pp13]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_pp14]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions]  WITH CHECK ADD  CONSTRAINT [ck_pp14] CHECK  (([e14_sample_parts]='PND' OR [e14_sample_parts]='N/A' OR [e14_sample_parts]='NOK' OR [e14_sample_parts]='OK'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_pp14]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions] CHECK CONSTRAINT [ck_pp14]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_pp15]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions]  WITH CHECK ADD  CONSTRAINT [ck_pp15] CHECK  (([e15_master_sample]='PND' OR [e15_master_sample]='N/A' OR [e15_master_sample]='NOK' OR [e15_master_sample]='OK'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_pp15]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions] CHECK CONSTRAINT [ck_pp15]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_pp16]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions]  WITH CHECK ADD  CONSTRAINT [ck_pp16] CHECK  (([e16_checking_aids]='PND' OR [e16_checking_aids]='N/A' OR [e16_checking_aids]='NOK' OR [e16_checking_aids]='OK'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_pp16]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions] CHECK CONSTRAINT [ck_pp16]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_pp17]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions]  WITH CHECK ADD  CONSTRAINT [ck_pp17] CHECK  (([e17_customer_specific_reqs]='PND' OR [e17_customer_specific_reqs]='N/A' OR [e17_customer_specific_reqs]='NOK' OR [e17_customer_specific_reqs]='OK'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_pp17]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions] CHECK CONSTRAINT [ck_pp17]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_pp18]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions]  WITH CHECK ADD  CONSTRAINT [ck_pp18] CHECK  (([e18_psw]='PND' OR [e18_psw]='N/A' OR [e18_psw]='NOK' OR [e18_psw]='OK'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_pp18]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions] CHECK CONSTRAINT [ck_pp18]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_ppap_cust_resp]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions]  WITH CHECK ADD  CONSTRAINT [CK_ppap_cust_resp] CHECK  (([customer_response]='rechazado' OR [customer_response]='aprobado_condicional' OR [customer_response]='aprobado' OR [customer_response]='pendiente'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_ppap_cust_resp]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions] CHECK CONSTRAINT [CK_ppap_cust_resp]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_ppap_dec]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions]  WITH CHECK ADD  CONSTRAINT [ck_ppap_dec] CHECK  (([customer_decision]='rejected' OR [customer_decision]='interim' OR [customer_decision]='approved'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_ppap_dec]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions] CHECK CONSTRAINT [ck_ppap_dec]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_ppap_level]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions]  WITH CHECK ADD  CONSTRAINT [ck_ppap_level] CHECK  (([submission_level]>=(1) AND [submission_level]<=(5)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_ppap_level]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions] CHECK CONSTRAINT [ck_ppap_level]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_ppap_st]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions]  WITH CHECK ADD  CONSTRAINT [ck_ppap_st] CHECK  (([status]='resubmission' OR [status]='rejected' OR [status]='interim_approval' OR [status]='approved' OR [status]='submitted' OR [status]='in_preparation'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_ppap_st]') AND parent_object_id = OBJECT_ID(N'[quality].[ppap_submissions]'))
ALTER TABLE [quality].[ppap_submissions] CHECK CONSTRAINT [ck_ppap_st]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_ppap_submissions_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_ppap_submissions_audit] ON [quality].[ppap_submissions]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''ppap_submissions'', @id, @op, SYSTEM_USER, N''quality'')
        END' 
GO
ALTER TABLE [quality].[ppap_submissions] ENABLE TRIGGER [tr_ppap_submissions_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_ppap_submissions_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_ppap_submissions_modified_at] ON [quality].[ppap_submissions] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[ppap_submissions] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [quality].[ppap_submissions] ENABLE TRIGGER [TR_ppap_submissions_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_ppap_submissions]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_ppap_submissions] ON [quality].[ppap_submissions]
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
                    ''quality.ppap_submissions'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[ppap_submissions] ENABLE TRIGGER [trg_audit_quality_ppap_submissions]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[problem_reports_8d]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[problem_reports_8d](
	[report_id] [int] IDENTITY(1,1) NOT NULL,
	[report_code] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[title] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[priority] [nvarchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[source] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[d0_awareness] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[d0_date] [datetime2](7) NULL,
	[d1_team_members] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[d2_description] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[d2_is_what] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[d2_is_not_what] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[d2_is_where] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[d2_is_when] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[d2_is_extent] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[d3_containment] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[d3_containment_date] [datetime2](7) NULL,
	[d3_qty_contained] [int] NULL,
	[d4_root_cause] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[d4_method] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[d4_verification] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[d5_corrective] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[d5_target_date] [date] NULL,
	[d6_implementation] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[d6_validation] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[d6_effective_date] [datetime2](7) NULL,
	[d7_prevention] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[d7_fmea_updated] [bit] NULL,
	[d7_fmea_id] [int] NULL,
	[d8_recognition] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[d8_closed_by] [int] NULL,
	[d8_closed_at] [datetime2](7) NULL,
	[current_step] [tinyint] NOT NULL,
	[created_by] [int] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[updated_at] [datetime2](7) NOT NULL,
	[die_id] [uniqueidentifier] NULL,
	[product_id] [uniqueidentifier] NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[customer_id] [uniqueidentifier] NULL,
	[d1_team_leader_id] [uniqueidentifier] NULL,
	[related_ncr_id] [uniqueidentifier] NULL,
	[is_demo_data] [bit] NOT NULL,
	[ai_model_hash] [nvarchar](64) COLLATE Modern_Spanish_CI_AS NULL,
	[ai_prediction_id] [uniqueidentifier] NULL,
	[spare_part_id] [uniqueidentifier] NULL,
	[lot_trace_id] [uniqueidentifier] NULL,
PRIMARY KEY CLUSTERED 
(
	[report_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF, DATA_COMPRESSION = ROW) ON [PRIMARY],
UNIQUE NONCLUSTERED 
(
	[report_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[problem_reports_8d]') AND name = N'idx_FK_8d_fmea')
CREATE NONCLUSTERED INDEX [idx_FK_8d_fmea] ON [quality].[problem_reports_8d]
(
	[d7_fmea_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[problem_reports_8d]') AND name = N'idx_FK_quality_problem_reports_8d_company')
CREATE NONCLUSTERED INDEX [idx_FK_quality_problem_reports_8d_company] ON [quality].[problem_reports_8d]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[problem_reports_8d]') AND name = N'IX_8d_status')
CREATE NONCLUSTERED INDEX [IX_8d_status] ON [quality].[problem_reports_8d]
(
	[current_step] ASC,
	[priority] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[problem_reports_8d]') AND name = N'IX_problem_reports_8d_customer_id_fk')
CREATE NONCLUSTERED INDEX [IX_problem_reports_8d_customer_id_fk] ON [quality].[problem_reports_8d]
(
	[customer_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[problem_reports_8d]') AND name = N'IX_problem_reports_8d_d1_team_leader_id_fk')
CREATE NONCLUSTERED INDEX [IX_problem_reports_8d_d1_team_leader_id_fk] ON [quality].[problem_reports_8d]
(
	[d1_team_leader_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[problem_reports_8d]') AND name = N'IX_problem_reports_8d_die_id_fk')
CREATE NONCLUSTERED INDEX [IX_problem_reports_8d_die_id_fk] ON [quality].[problem_reports_8d]
(
	[die_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[problem_reports_8d]') AND name = N'IX_problem_reports_8d_product_id_fk')
CREATE NONCLUSTERED INDEX [IX_problem_reports_8d_product_id_fk] ON [quality].[problem_reports_8d]
(
	[product_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[problem_reports_8d]') AND name = N'IX_problem_reports_8d_related_ncr_id_fk')
CREATE NONCLUSTERED INDEX [IX_problem_reports_8d_related_ncr_id_fk] ON [quality].[problem_reports_8d]
(
	[related_ncr_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__problem_r__prior__420E91AD]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[problem_reports_8d] ADD  DEFAULT ('MEDIUM') FOR [priority]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__problem_r__sourc__43F6DA1F]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[problem_reports_8d] ADD  DEFAULT ('INTERNAL') FOR [source]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__problem_r__d7_fm__45DF2291]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[problem_reports_8d] ADD  DEFAULT ((0)) FOR [d7_fmea_updated]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__problem_r__curre__47C76B03]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[problem_reports_8d] ADD  DEFAULT ((0)) FOR [current_step]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__problem_r__creat__4AA3D7AE]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[problem_reports_8d] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__problem_r__updat__4B97FBE7]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[problem_reports_8d] ADD  DEFAULT (sysutcdatetime()) FOR [updated_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__problem_r__modif__1E7D9EB2]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[problem_reports_8d] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__problem_r__is_de__7F1B98A0]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[problem_reports_8d] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_8d_fmea]') AND parent_object_id = OBJECT_ID(N'[quality].[problem_reports_8d]'))
ALTER TABLE [quality].[problem_reports_8d]  WITH CHECK ADD  CONSTRAINT [FK_8d_fmea] FOREIGN KEY([d7_fmea_id])
REFERENCES [quality].[fmea_headers] ([fmea_id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_8d_fmea]') AND parent_object_id = OBJECT_ID(N'[quality].[problem_reports_8d]'))
ALTER TABLE [quality].[problem_reports_8d] CHECK CONSTRAINT [FK_8d_fmea]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_problem_reports_8d_customer_id]') AND parent_object_id = OBJECT_ID(N'[quality].[problem_reports_8d]'))
ALTER TABLE [quality].[problem_reports_8d]  WITH CHECK ADD  CONSTRAINT [FK_problem_reports_8d_customer_id] FOREIGN KEY([customer_id])
REFERENCES [engineering].[customers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_problem_reports_8d_customer_id]') AND parent_object_id = OBJECT_ID(N'[quality].[problem_reports_8d]'))
ALTER TABLE [quality].[problem_reports_8d] CHECK CONSTRAINT [FK_problem_reports_8d_customer_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_problem_reports_8d_d1_team_leader_id]') AND parent_object_id = OBJECT_ID(N'[quality].[problem_reports_8d]'))
ALTER TABLE [quality].[problem_reports_8d]  WITH CHECK ADD  CONSTRAINT [FK_problem_reports_8d_d1_team_leader_id] FOREIGN KEY([d1_team_leader_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_problem_reports_8d_d1_team_leader_id]') AND parent_object_id = OBJECT_ID(N'[quality].[problem_reports_8d]'))
ALTER TABLE [quality].[problem_reports_8d] CHECK CONSTRAINT [FK_problem_reports_8d_d1_team_leader_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_problem_reports_8d_die_id_to_dies]') AND parent_object_id = OBJECT_ID(N'[quality].[problem_reports_8d]'))
ALTER TABLE [quality].[problem_reports_8d]  WITH CHECK ADD  CONSTRAINT [FK_problem_reports_8d_die_id_to_dies] FOREIGN KEY([die_id])
REFERENCES [engineering].[dies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_problem_reports_8d_die_id_to_dies]') AND parent_object_id = OBJECT_ID(N'[quality].[problem_reports_8d]'))
ALTER TABLE [quality].[problem_reports_8d] CHECK CONSTRAINT [FK_problem_reports_8d_die_id_to_dies]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_problem_reports_8d_product_id]') AND parent_object_id = OBJECT_ID(N'[quality].[problem_reports_8d]'))
ALTER TABLE [quality].[problem_reports_8d]  WITH CHECK ADD  CONSTRAINT [FK_problem_reports_8d_product_id] FOREIGN KEY([product_id])
REFERENCES [engineering].[products] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_problem_reports_8d_product_id]') AND parent_object_id = OBJECT_ID(N'[quality].[problem_reports_8d]'))
ALTER TABLE [quality].[problem_reports_8d] CHECK CONSTRAINT [FK_problem_reports_8d_product_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_problem_reports_8d_related_ncr_id]') AND parent_object_id = OBJECT_ID(N'[quality].[problem_reports_8d]'))
ALTER TABLE [quality].[problem_reports_8d]  WITH CHECK ADD  CONSTRAINT [FK_problem_reports_8d_related_ncr_id] FOREIGN KEY([related_ncr_id])
REFERENCES [quality].[non_conformances] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_problem_reports_8d_related_ncr_id]') AND parent_object_id = OBJECT_ID(N'[quality].[problem_reports_8d]'))
ALTER TABLE [quality].[problem_reports_8d] CHECK CONSTRAINT [FK_problem_reports_8d_related_ncr_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_problem_reports_8d_company]') AND parent_object_id = OBJECT_ID(N'[quality].[problem_reports_8d]'))
ALTER TABLE [quality].[problem_reports_8d]  WITH CHECK ADD  CONSTRAINT [FK_quality_problem_reports_8d_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_problem_reports_8d_company]') AND parent_object_id = OBJECT_ID(N'[quality].[problem_reports_8d]'))
ALTER TABLE [quality].[problem_reports_8d] CHECK CONSTRAINT [FK_quality_problem_reports_8d_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK__problem_r__curre__48BB8F3C]') AND parent_object_id = OBJECT_ID(N'[quality].[problem_reports_8d]'))
ALTER TABLE [quality].[problem_reports_8d]  WITH CHECK ADD CHECK  (([current_step]>=(0) AND [current_step]<=(8)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK__problem_r__prior__4302B5E6]') AND parent_object_id = OBJECT_ID(N'[quality].[problem_reports_8d]'))
ALTER TABLE [quality].[problem_reports_8d]  WITH CHECK ADD CHECK  (([priority]='CRITICAL' OR [priority]='HIGH' OR [priority]='MEDIUM' OR [priority]='LOW'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK__problem_r__sourc__44EAFE58]') AND parent_object_id = OBJECT_ID(N'[quality].[problem_reports_8d]'))
ALTER TABLE [quality].[problem_reports_8d]  WITH CHECK ADD CHECK  (([source]='SPC_ALARM' OR [source]='AUDIT' OR [source]='SUPPLIER' OR [source]='CUSTOMER' OR [source]='INTERNAL'))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_problem_reports_8d_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_problem_reports_8d_audit] ON [quality].[problem_reports_8d]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = (SELECT TOP 1 report_id FROM inserted UNION ALL SELECT TOP 1 report_id FROM deleted)
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''problem_reports_8d'', ISNULL(@id, 0), @op, SYSTEM_USER, N''quality'')
        END' 
GO
ALTER TABLE [quality].[problem_reports_8d] ENABLE TRIGGER [tr_problem_reports_8d_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_problem_reports_8d_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_problem_reports_8d_modified_at] ON [quality].[problem_reports_8d] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[problem_reports_8d] t
        INNER JOIN inserted i ON i.[report_id] = t.[report_id];
    END
END' 
GO
ALTER TABLE [quality].[problem_reports_8d] ENABLE TRIGGER [TR_problem_reports_8d_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_problem_reports_8d]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_problem_reports_8d] ON [quality].[problem_reports_8d]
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
                    ''quality.problem_reports_8d'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[problem_reports_8d] ENABLE TRIGGER [trg_audit_quality_problem_reports_8d]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_problem_reports_8d_updated_at]'))
EXEC dbo.sp_executesql @statement = N'
-- quality.problem_reports_8d (report_id)
CREATE   TRIGGER [quality].[trg_problem_reports_8d_updated_at]
ON [quality].[problem_reports_8d] AFTER UPDATE AS
BEGIN SET NOCOUNT ON;
    UPDATE t SET t.updated_at = SYSDATETIME()
    FROM quality.problem_reports_8d t INNER JOIN inserted i ON t.report_id = i.report_id;
END;
' 
GO
ALTER TABLE [quality].[problem_reports_8d] ENABLE TRIGGER [trg_problem_reports_8d_updated_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[product_audit_characteristics]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[product_audit_characteristics](
	[id] [uniqueidentifier] NOT NULL,
	[product_audit_id] [uniqueidentifier] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[seq] [int] NOT NULL,
	[characteristic] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[spec_nominal] [decimal](18, 5) NULL,
	[spec_tol_low] [decimal](18, 5) NULL,
	[spec_tol_high] [decimal](18, 5) NULL,
	[measured_value] [decimal](18, 5) NULL,
	[is_special] [bit] NOT NULL,
	[result] [varchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[observation] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
 CONSTRAINT [PK_pchar] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[product_audit_characteristics]') AND name = N'IX_pchar_audit')
CREATE NONCLUSTERED INDEX [IX_pchar_audit] ON [quality].[product_audit_characteristics]
(
	[product_audit_id] ASC,
	[seq] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_pchar_id]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[product_audit_characteristics] ADD  CONSTRAINT [DF_pchar_id]  DEFAULT (newid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_pchar_special]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[product_audit_characteristics] ADD  CONSTRAINT [DF_pchar_special]  DEFAULT ((0)) FOR [is_special]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_pchar_res]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[product_audit_characteristics] ADD  CONSTRAINT [DF_pchar_res]  DEFAULT ('ok') FOR [result]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_pchar_created]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[product_audit_characteristics] ADD  CONSTRAINT [DF_pchar_created]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_pchar_audit]') AND parent_object_id = OBJECT_ID(N'[quality].[product_audit_characteristics]'))
ALTER TABLE [quality].[product_audit_characteristics]  WITH CHECK ADD  CONSTRAINT [FK_pchar_audit] FOREIGN KEY([product_audit_id])
REFERENCES [quality].[product_audits] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_pchar_audit]') AND parent_object_id = OBJECT_ID(N'[quality].[product_audit_characteristics]'))
ALTER TABLE [quality].[product_audit_characteristics] CHECK CONSTRAINT [FK_pchar_audit]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_pchar_res]') AND parent_object_id = OBJECT_ID(N'[quality].[product_audit_characteristics]'))
ALTER TABLE [quality].[product_audit_characteristics]  WITH CHECK ADD  CONSTRAINT [CK_pchar_res] CHECK  (([result]='nok' OR [result]='ok'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_pchar_res]') AND parent_object_id = OBJECT_ID(N'[quality].[product_audit_characteristics]'))
ALTER TABLE [quality].[product_audit_characteristics] CHECK CONSTRAINT [CK_pchar_res]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_product_audit_characteristics]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[trg_audit_quality_product_audit_characteristics] ON [quality].[product_audit_characteristics]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''quality.product_audit_characteristics'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [quality].[product_audit_characteristics] ENABLE TRIGGER [trg_audit_quality_product_audit_characteristics]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[product_audits]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[product_audits](
	[id] [uniqueidentifier] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[audit_ref] [varchar](40) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[product_ref] [nvarchar](150) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[die_id] [uniqueidentifier] NULL,
	[lot_ref] [varchar](60) COLLATE Modern_Spanish_CI_AS NULL,
	[sample_size] [int] NULL,
	[sampling_plan] [varchar](40) COLLATE Modern_Spanish_CI_AS NULL,
	[auditor_id] [uniqueidentifier] NULL,
	[audit_date] [date] NOT NULL,
	[result] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[score_pct] [decimal](5, 2) NULL,
	[summary] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[approved_by] [uniqueidentifier] NULL,
	[approved_at] [datetime2](7) NULL,
	[is_demo_data] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [uniqueidentifier] NULL,
 CONSTRAINT [PK_paudit] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[product_audits]') AND name = N'IX_paudit_company_date')
CREATE NONCLUSTERED INDEX [IX_paudit_company_date] ON [quality].[product_audits]
(
	[company_id] ASC,
	[audit_date] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_paudit_id]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[product_audits] ADD  CONSTRAINT [DF_paudit_id]  DEFAULT (newid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_paudit_status]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[product_audits] ADD  CONSTRAINT [DF_paudit_status]  DEFAULT ('draft') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_paudit_demo]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[product_audits] ADD  CONSTRAINT [DF_paudit_demo]  DEFAULT ((0)) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_paudit_created]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[product_audits] ADD  CONSTRAINT [DF_paudit_created]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_paudit_result]') AND parent_object_id = OBJECT_ID(N'[quality].[product_audits]'))
ALTER TABLE [quality].[product_audits]  WITH CHECK ADD  CONSTRAINT [CK_paudit_result] CHECK  (([result] IS NULL OR ([result]='condicional' OR [result]='no_conforme' OR [result]='conforme')))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_paudit_result]') AND parent_object_id = OBJECT_ID(N'[quality].[product_audits]'))
ALTER TABLE [quality].[product_audits] CHECK CONSTRAINT [CK_paudit_result]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_paudit_status]') AND parent_object_id = OBJECT_ID(N'[quality].[product_audits]'))
ALTER TABLE [quality].[product_audits]  WITH CHECK ADD  CONSTRAINT [CK_paudit_status] CHECK  (([status]='closed' OR [status]='approved' OR [status]='draft'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_paudit_status]') AND parent_object_id = OBJECT_ID(N'[quality].[product_audits]'))
ALTER TABLE [quality].[product_audits] CHECK CONSTRAINT [CK_paudit_status]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_product_audits]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[trg_audit_quality_product_audits] ON [quality].[product_audits]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''quality.product_audits'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [quality].[product_audits] ENABLE TRIGGER [trg_audit_quality_product_audits]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[production_registers]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[production_registers](
	[id] [uniqueidentifier] NOT NULL,
	[of_id] [uniqueidentifier] NOT NULL,
	[register_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[stroke_number] [int] NULL,
	[operator_id] [uniqueidentifier] NULL,
	[machine_id] [uniqueidentifier] NULL,
	[shift] [varchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[register_data] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[result] [varchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[approved_by] [uniqueidentifier] NULL,
	[approved_at] [datetime2](7) NULL,
	[notes] [nvarchar](1000) COLLATE Modern_Spanish_CI_AS NULL,
	[registered_at] [datetime2](7) NOT NULL,
	[registered_by] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[production_registers]') AND name = N'IX_pr_of')
CREATE NONCLUSTERED INDEX [IX_pr_of] ON [quality].[production_registers]
(
	[of_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[production_registers]') AND name = N'IX_pr_registered')
CREATE NONCLUSTERED INDEX [IX_pr_registered] ON [quality].[production_registers]
(
	[registered_at] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[production_registers]') AND name = N'IX_pr_type')
CREATE NONCLUSTERED INDEX [IX_pr_type] ON [quality].[production_registers]
(
	[register_type] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[production_registers]') AND name = N'IX_production_registers_approved_by')
CREATE NONCLUSTERED INDEX [IX_production_registers_approved_by] ON [quality].[production_registers]
(
	[approved_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[production_registers]') AND name = N'IX_production_registers_company_id')
CREATE NONCLUSTERED INDEX [IX_production_registers_company_id] ON [quality].[production_registers]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[production_registers]') AND name = N'IX_production_registers_machine_id')
CREATE NONCLUSTERED INDEX [IX_production_registers_machine_id] ON [quality].[production_registers]
(
	[machine_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[production_registers]') AND name = N'IX_production_registers_operator_id')
CREATE NONCLUSTERED INDEX [IX_production_registers_operator_id] ON [quality].[production_registers]
(
	[operator_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__production_r__id__12AA62A5]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[production_registers] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__productio__regis__1492AB17]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[production_registers] ADD  DEFAULT (sysutcdatetime()) FOR [registered_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__productio__is_ac__1586CF50]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[production_registers] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__productio__creat__78D58209]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[production_registers] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__productio__creat__2415B120]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[production_registers] ADD  DEFAULT (suser_sname()) FOR [created_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__productio__modif__73C84AD7]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[production_registers] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__productio__modif__25FDF992]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[production_registers] ADD  DEFAULT (suser_sname()) FOR [modified_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__productio__is_de__000FBCD9]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[production_registers] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_production_registers_approved_by]') AND parent_object_id = OBJECT_ID(N'[quality].[production_registers]'))
ALTER TABLE [quality].[production_registers]  WITH CHECK ADD  CONSTRAINT [FK_production_registers_approved_by] FOREIGN KEY([approved_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_production_registers_approved_by]') AND parent_object_id = OBJECT_ID(N'[quality].[production_registers]'))
ALTER TABLE [quality].[production_registers] CHECK CONSTRAINT [FK_production_registers_approved_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_production_registers_machine_id]') AND parent_object_id = OBJECT_ID(N'[quality].[production_registers]'))
ALTER TABLE [quality].[production_registers]  WITH CHECK ADD  CONSTRAINT [FK_production_registers_machine_id] FOREIGN KEY([machine_id])
REFERENCES [master].[machines] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_production_registers_machine_id]') AND parent_object_id = OBJECT_ID(N'[quality].[production_registers]'))
ALTER TABLE [quality].[production_registers] CHECK CONSTRAINT [FK_production_registers_machine_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_production_registers_of_id_to_manufacturing_orders]') AND parent_object_id = OBJECT_ID(N'[quality].[production_registers]'))
ALTER TABLE [quality].[production_registers]  WITH CHECK ADD  CONSTRAINT [FK_production_registers_of_id_to_manufacturing_orders] FOREIGN KEY([of_id])
REFERENCES [maintenance].[manufacturing_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_production_registers_of_id_to_manufacturing_orders]') AND parent_object_id = OBJECT_ID(N'[quality].[production_registers]'))
ALTER TABLE [quality].[production_registers] CHECK CONSTRAINT [FK_production_registers_of_id_to_manufacturing_orders]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_production_registers_operator_id]') AND parent_object_id = OBJECT_ID(N'[quality].[production_registers]'))
ALTER TABLE [quality].[production_registers]  WITH CHECK ADD  CONSTRAINT [FK_production_registers_operator_id] FOREIGN KEY([operator_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_production_registers_operator_id]') AND parent_object_id = OBJECT_ID(N'[quality].[production_registers]'))
ALTER TABLE [quality].[production_registers] CHECK CONSTRAINT [FK_production_registers_operator_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_production_registers_company]') AND parent_object_id = OBJECT_ID(N'[quality].[production_registers]'))
ALTER TABLE [quality].[production_registers]  WITH CHECK ADD  CONSTRAINT [FK_quality_production_registers_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_production_registers_company]') AND parent_object_id = OBJECT_ID(N'[quality].[production_registers]'))
ALTER TABLE [quality].[production_registers] CHECK CONSTRAINT [FK_quality_production_registers_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_pr_result]') AND parent_object_id = OBJECT_ID(N'[quality].[production_registers]'))
ALTER TABLE [quality].[production_registers]  WITH CHECK ADD  CONSTRAINT [CK_pr_result] CHECK  (([result] IS NULL OR ([result]='WARNING' OR [result]='NOK' OR [result]='OK')))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_pr_result]') AND parent_object_id = OBJECT_ID(N'[quality].[production_registers]'))
ALTER TABLE [quality].[production_registers] CHECK CONSTRAINT [CK_pr_result]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_pr_type]') AND parent_object_id = OBJECT_ID(N'[quality].[production_registers]'))
ALTER TABLE [quality].[production_registers]  WITH CHECK ADD  CONSTRAINT [CK_pr_type] CHECK  (([register_type]='cuarentena' OR [register_type]='no_conformidad' OR [register_type]='aprobacion_lote' OR [register_type]='aprobacion_serie' OR [register_type]='ajuste_maquina' OR [register_type]='incidencia' OR [register_type]='cambio_turno' OR [register_type]='cambio_operario' OR [register_type]='parada' OR [register_type]='control_funcional' OR [register_type]='control_visual' OR [register_type]='control_dimensional' OR [register_type]='fin_serie' OR [register_type]='inicio_serie'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_pr_type]') AND parent_object_id = OBJECT_ID(N'[quality].[production_registers]'))
ALTER TABLE [quality].[production_registers] CHECK CONSTRAINT [CK_pr_type]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_production_registers_stroke_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[quality].[production_registers]'))
ALTER TABLE [quality].[production_registers]  WITH CHECK ADD  CONSTRAINT [CK_production_registers_stroke_number_nonneg] CHECK  (([stroke_number] IS NULL OR [stroke_number]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_production_registers_stroke_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[quality].[production_registers]'))
ALTER TABLE [quality].[production_registers] CHECK CONSTRAINT [CK_production_registers_stroke_number_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_production_registers_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_production_registers_audit] ON [quality].[production_registers] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''production_registers'', @op, SYSTEM_USER, ''quality'';
END' 
GO
ALTER TABLE [quality].[production_registers] ENABLE TRIGGER [tr_production_registers_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_production_registers_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_production_registers_modified_at] ON [quality].[production_registers] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[production_registers] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [quality].[production_registers] ENABLE TRIGGER [TR_production_registers_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_production_registers]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_production_registers] ON [quality].[production_registers]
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
                    ''quality.production_registers'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[production_registers] ENABLE TRIGGER [trg_audit_quality_production_registers]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[production_runs]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[production_runs](
	[id] [uniqueidentifier] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[of_id] [uniqueidentifier] NULL,
	[die_id] [uniqueidentifier] NULL,
	[machine_id] [uniqueidentifier] NULL,
	[control_plan_id] [uniqueidentifier] NULL,
	[status] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[current_operator_id] [uniqueidentifier] NULL,
	[shift] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[started_at] [datetime2](7) NOT NULL,
	[finalized_at] [datetime2](7) NULL,
	[pieces_good] [int] NOT NULL,
	[pieces_reject] [int] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [PK_quality_production_runs] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[production_runs]') AND name = N'IX_quality_production_runs_control_plan_id_fk')
CREATE NONCLUSTERED INDEX [IX_quality_production_runs_control_plan_id_fk] ON [quality].[production_runs]
(
	[control_plan_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[production_runs]') AND name = N'IX_quality_production_runs_die_id_fk')
CREATE NONCLUSTERED INDEX [IX_quality_production_runs_die_id_fk] ON [quality].[production_runs]
(
	[die_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[production_runs]') AND name = N'IX_quality_production_runs_machine_id_fk')
CREATE NONCLUSTERED INDEX [IX_quality_production_runs_machine_id_fk] ON [quality].[production_runs]
(
	[machine_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[production_runs]') AND name = N'IX_quality_production_runs_of_id')
CREATE NONCLUSTERED INDEX [IX_quality_production_runs_of_id] ON [quality].[production_runs]
(
	[of_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[production_runs]') AND name = N'IX_quality_production_runs_started_at')
CREATE NONCLUSTERED INDEX [IX_quality_production_runs_started_at] ON [quality].[production_runs]
(
	[started_at] DESC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[production_runs]') AND name = N'IX_quality_production_runs_status_active')
CREATE NONCLUSTERED INDEX [IX_quality_production_runs_status_active] ON [quality].[production_runs]
(
	[status] ASC,
	[is_active] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_quality_production_runs_id]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[production_runs] ADD  CONSTRAINT [DF_quality_production_runs_id]  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_quality_production_runs_status]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[production_runs] ADD  CONSTRAINT [DF_quality_production_runs_status]  DEFAULT ('setup') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_quality_production_runs_started_at]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[production_runs] ADD  CONSTRAINT [DF_quality_production_runs_started_at]  DEFAULT (sysutcdatetime()) FOR [started_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_quality_production_runs_pieces_good]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[production_runs] ADD  CONSTRAINT [DF_quality_production_runs_pieces_good]  DEFAULT ((0)) FOR [pieces_good]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_quality_production_runs_pieces_reject]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[production_runs] ADD  CONSTRAINT [DF_quality_production_runs_pieces_reject]  DEFAULT ((0)) FOR [pieces_reject]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_quality_production_runs_created_at]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[production_runs] ADD  CONSTRAINT [DF_quality_production_runs_created_at]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_quality_production_runs_is_active]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[production_runs] ADD  CONSTRAINT [DF_quality_production_runs_is_active]  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_productionruns_is_demo]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[production_runs] ADD  CONSTRAINT [DF_productionruns_is_demo]  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_production_runs_control_plan]') AND parent_object_id = OBJECT_ID(N'[quality].[production_runs]'))
ALTER TABLE [quality].[production_runs]  WITH CHECK ADD  CONSTRAINT [FK_quality_production_runs_control_plan] FOREIGN KEY([control_plan_id])
REFERENCES [quality].[control_plans] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_production_runs_control_plan]') AND parent_object_id = OBJECT_ID(N'[quality].[production_runs]'))
ALTER TABLE [quality].[production_runs] CHECK CONSTRAINT [FK_quality_production_runs_control_plan]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_production_runs_die]') AND parent_object_id = OBJECT_ID(N'[quality].[production_runs]'))
ALTER TABLE [quality].[production_runs]  WITH CHECK ADD  CONSTRAINT [FK_quality_production_runs_die] FOREIGN KEY([die_id])
REFERENCES [engineering].[dies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_production_runs_die]') AND parent_object_id = OBJECT_ID(N'[quality].[production_runs]'))
ALTER TABLE [quality].[production_runs] CHECK CONSTRAINT [FK_quality_production_runs_die]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_production_runs_machine]') AND parent_object_id = OBJECT_ID(N'[quality].[production_runs]'))
ALTER TABLE [quality].[production_runs]  WITH CHECK ADD  CONSTRAINT [FK_quality_production_runs_machine] FOREIGN KEY([machine_id])
REFERENCES [master].[machines] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_production_runs_machine]') AND parent_object_id = OBJECT_ID(N'[quality].[production_runs]'))
ALTER TABLE [quality].[production_runs] CHECK CONSTRAINT [FK_quality_production_runs_machine]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_quality_production_runs_status]') AND parent_object_id = OBJECT_ID(N'[quality].[production_runs]'))
ALTER TABLE [quality].[production_runs]  WITH CHECK ADD  CONSTRAINT [CK_quality_production_runs_status] CHECK  (([status]='aborted' OR [status]='finalizado' OR [status]='paused' OR [status]='production' OR [status]='inicio_serie' OR [status]='setup'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_quality_production_runs_status]') AND parent_object_id = OBJECT_ID(N'[quality].[production_runs]'))
ALTER TABLE [quality].[production_runs] CHECK CONSTRAINT [CK_quality_production_runs_status]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_production_runs]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[trg_audit_quality_production_runs] ON [quality].[production_runs]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''quality.production_runs'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [quality].[production_runs] ENABLE TRIGGER [trg_audit_quality_production_runs]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[production_stops]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[production_stops](
	[id] [uniqueidentifier] NOT NULL,
	[run_id] [uniqueidentifier] NOT NULL,
	[stop_code] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[stop_reason] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[stop_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[reported_by] [uniqueidentifier] NULL,
	[started_at] [datetime2](7) NOT NULL,
	[ended_at] [datetime2](7) NULL,
	[duration_minutes]  AS (case when [ended_at] IS NOT NULL then datediff(minute,[started_at],[ended_at])  end) PERSISTED,
	[company_id] [uniqueidentifier] NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [PK_quality_production_stops] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[production_stops]') AND name = N'IX_quality_production_stops_run_id')
CREATE NONCLUSTERED INDEX [IX_quality_production_stops_run_id] ON [quality].[production_stops]
(
	[run_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[production_stops]') AND name = N'IX_quality_production_stops_started_at')
CREATE NONCLUSTERED INDEX [IX_quality_production_stops_started_at] ON [quality].[production_stops]
(
	[started_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_quality_production_stops_id]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[production_stops] ADD  CONSTRAINT [DF_quality_production_stops_id]  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_quality_production_stops_started_at]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[production_stops] ADD  CONSTRAINT [DF_quality_production_stops_started_at]  DEFAULT (sysutcdatetime()) FOR [started_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_quality_production_stops_created_at]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[production_stops] ADD  CONSTRAINT [DF_quality_production_stops_created_at]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_quality_production_stops_is_active]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[production_stops] ADD  CONSTRAINT [DF_quality_production_stops_is_active]  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_productionstops_is_demo]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[production_stops] ADD  CONSTRAINT [DF_productionstops_is_demo]  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_production_stops_run]') AND parent_object_id = OBJECT_ID(N'[quality].[production_stops]'))
ALTER TABLE [quality].[production_stops]  WITH CHECK ADD  CONSTRAINT [FK_quality_production_stops_run] FOREIGN KEY([run_id])
REFERENCES [quality].[production_runs] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_production_stops_run]') AND parent_object_id = OBJECT_ID(N'[quality].[production_stops]'))
ALTER TABLE [quality].[production_stops] CHECK CONSTRAINT [FK_quality_production_stops_run]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_quality_production_stops_type]') AND parent_object_id = OBJECT_ID(N'[quality].[production_stops]'))
ALTER TABLE [quality].[production_stops]  WITH CHECK ADD  CONSTRAINT [CK_quality_production_stops_type] CHECK  (([stop_type]='other' OR [stop_type]='planned' OR [stop_type]='operator' OR [stop_type]='quality' OR [stop_type]='setup' OR [stop_type]='breakdown' OR [stop_type]='control'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_quality_production_stops_type]') AND parent_object_id = OBJECT_ID(N'[quality].[production_stops]'))
ALTER TABLE [quality].[production_stops] CHECK CONSTRAINT [CK_quality_production_stops_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_production_stops]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[trg_audit_quality_production_stops] ON [quality].[production_stops]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''quality.production_stops'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [quality].[production_stops] ENABLE TRIGGER [trg_audit_quality_production_stops]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[quality_gates]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[quality_gates](
	[id] [uniqueidentifier] NOT NULL,
	[entity_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[entity_id] [uniqueidentifier] NOT NULL,
	[gate_code] [varchar](40) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[gate_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[gate_level] [int] NOT NULL,
	[gate_order] [int] NOT NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[required_for_production] [bit] NOT NULL,
	[evaluated_at] [datetime2](7) NULL,
	[evaluated_by] [uniqueidentifier] NULL,
	[override_reason] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[override_by] [uniqueidentifier] NULL,
	[evidence_doc_id] [uniqueidentifier] NULL,
	[notes] [nvarchar](1000) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF, DATA_COMPRESSION = PAGE) ON [PRIMARY],
 CONSTRAINT [UQ_qg_entity_gate] UNIQUE NONCLUSTERED 
(
	[entity_id] ASC,
	[gate_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF, DATA_COMPRESSION = PAGE) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[quality_gates]') AND name = N'IX_qg_company')
CREATE NONCLUSTERED INDEX [IX_qg_company] ON [quality].[quality_gates]
(
	[company_id] ASC
)
INCLUDE([entity_type],[status]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF, DATA_COMPRESSION = PAGE) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[quality_gates]') AND name = N'IX_qg_entity_type_id')
CREATE NONCLUSTERED INDEX [IX_qg_entity_type_id] ON [quality].[quality_gates]
(
	[entity_type] ASC,
	[entity_id] ASC
)
INCLUDE([status],[gate_code]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF, DATA_COMPRESSION = PAGE) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[quality_gates]') AND name = N'IX_qg_status')
CREATE NONCLUSTERED INDEX [IX_qg_status] ON [quality].[quality_gates]
(
	[status] ASC
)
INCLUDE([entity_id],[gate_code],[required_for_production]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF, DATA_COMPRESSION = PAGE) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[quality_gates]') AND name = N'IX_quality_gates_evidence_doc_id')
CREATE NONCLUSTERED INDEX [IX_quality_gates_evidence_doc_id] ON [quality].[quality_gates]
(
	[evidence_doc_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF, DATA_COMPRESSION = PAGE) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[quality_gates]') AND name = N'IX_quality_quality_gates_created_at_part')
CREATE NONCLUSTERED INDEX [IX_quality_quality_gates_created_at_part] ON [quality].[quality_gates]
(
	[created_at] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PS_monthly_primary]([created_at])
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__quality_gate__id__515C8D8C]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[quality_gates] ADD  DEFAULT (newid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__quality_g__statu__5250B1C5]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[quality_gates] ADD  DEFAULT ('pending') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__quality_g__requi__5344D5FE]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[quality_gates] ADD  DEFAULT ((1)) FOR [required_for_production]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__quality_g__is_ac__5438FA37]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[quality_gates] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__quality_g__creat__552D1E70]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[quality_gates] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__quality_g__modif__5B86ACF2]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[quality_gates] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__quality_g__is_de__0103E112]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[quality_gates] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_qg_evidence]') AND parent_object_id = OBJECT_ID(N'[quality].[quality_gates]'))
ALTER TABLE [quality].[quality_gates]  WITH CHECK ADD  CONSTRAINT [FK_qg_evidence] FOREIGN KEY([evidence_doc_id])
REFERENCES [quality].[document_chain] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_qg_evidence]') AND parent_object_id = OBJECT_ID(N'[quality].[quality_gates]'))
ALTER TABLE [quality].[quality_gates] CHECK CONSTRAINT [FK_qg_evidence]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_quality_gates_company]') AND parent_object_id = OBJECT_ID(N'[quality].[quality_gates]'))
ALTER TABLE [quality].[quality_gates]  WITH CHECK ADD  CONSTRAINT [FK_quality_quality_gates_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_quality_gates_company]') AND parent_object_id = OBJECT_ID(N'[quality].[quality_gates]'))
ALTER TABLE [quality].[quality_gates] CHECK CONSTRAINT [FK_quality_quality_gates_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_qg_entity_type]') AND parent_object_id = OBJECT_ID(N'[quality].[quality_gates]'))
ALTER TABLE [quality].[quality_gates]  WITH CHECK ADD  CONSTRAINT [CK_qg_entity_type] CHECK  (([entity_type]='lot' OR [entity_type]='die' OR [entity_type]='wo' OR [entity_type]='of'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_qg_entity_type]') AND parent_object_id = OBJECT_ID(N'[quality].[quality_gates]'))
ALTER TABLE [quality].[quality_gates] CHECK CONSTRAINT [CK_qg_entity_type]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_qg_level]') AND parent_object_id = OBJECT_ID(N'[quality].[quality_gates]'))
ALTER TABLE [quality].[quality_gates]  WITH CHECK ADD  CONSTRAINT [CK_qg_level] CHECK  (([gate_level]>=(1) AND [gate_level]<=(5)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_qg_level]') AND parent_object_id = OBJECT_ID(N'[quality].[quality_gates]'))
ALTER TABLE [quality].[quality_gates] CHECK CONSTRAINT [CK_qg_level]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_qg_status]') AND parent_object_id = OBJECT_ID(N'[quality].[quality_gates]'))
ALTER TABLE [quality].[quality_gates]  WITH CHECK ADD  CONSTRAINT [CK_qg_status] CHECK  (([status]='not_applicable' OR [status]='overridden' OR [status]='blocked' OR [status]='passed' OR [status]='pending'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_qg_status]') AND parent_object_id = OBJECT_ID(N'[quality].[quality_gates]'))
ALTER TABLE [quality].[quality_gates] CHECK CONSTRAINT [CK_qg_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_quality_gates_entity_id_uuid_or_null]') AND parent_object_id = OBJECT_ID(N'[quality].[quality_gates]'))
ALTER TABLE [quality].[quality_gates]  WITH CHECK ADD  CONSTRAINT [CK_quality_gates_entity_id_uuid_or_null] CHECK  (([entity_id] IS NULL OR [entity_id]<>'00000000-0000-0000-0000-000000000000'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_quality_gates_entity_id_uuid_or_null]') AND parent_object_id = OBJECT_ID(N'[quality].[quality_gates]'))
ALTER TABLE [quality].[quality_gates] CHECK CONSTRAINT [CK_quality_gates_entity_id_uuid_or_null]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_quality_gates_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_quality_gates_audit] ON [quality].[quality_gates]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''quality_gates'', @id, @op, SYSTEM_USER, N''quality'')
        END' 
GO
ALTER TABLE [quality].[quality_gates] ENABLE TRIGGER [tr_quality_gates_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_quality_gates_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_quality_gates_modified_at] ON [quality].[quality_gates] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[quality_gates] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [quality].[quality_gates] ENABLE TRIGGER [TR_quality_gates_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_quality_gates]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_quality_gates] ON [quality].[quality_gates]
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
                    ''quality.quality_gates'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[quality_gates] ENABLE TRIGGER [trg_audit_quality_quality_gates]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[quality_holds]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[quality_holds](
	[id] [uniqueidentifier] NOT NULL,
	[hold_id] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[hold_reason] [varchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[severity] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[date_applied] [datetime2](7) NOT NULL,
	[date_released] [datetime2](7) NULL,
	[created_at] [datetime2](7) NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
UNIQUE NONCLUSTERED 
(
	[hold_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__quality_hold__id__1362886F]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[quality_holds] ADD  DEFAULT (newid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__quality_h__creat__1456ACA8]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[quality_holds] ADD  DEFAULT (getdate()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__quality_h__is_de__154AD0E1]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[quality_holds] ADD  DEFAULT ((1)) FOR [is_demo_data]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_quality_holds]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[trg_audit_quality_quality_holds] ON [quality].[quality_holds]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''quality.quality_holds'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [quality].[quality_holds] ENABLE TRIGGER [trg_audit_quality_quality_holds]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[quality_objectives]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[quality_objectives](
	[id] [uniqueidentifier] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[objective_code] [varchar](40) COLLATE Modern_Spanish_CI_AS NULL,
	[objective] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[process_area] [varchar](80) COLLATE Modern_Spanish_CI_AS NULL,
	[indicator] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[unit] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[target_value] [decimal](18, 4) NOT NULL,
	[current_value] [decimal](18, 4) NULL,
	[baseline_value] [decimal](18, 4) NULL,
	[direction] [varchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[due_date] [date] NULL,
	[responsible_id] [uniqueidentifier] NULL,
	[objective_state] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[approved_by] [uniqueidentifier] NULL,
	[approved_at] [datetime2](7) NULL,
	[is_demo_data] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [uniqueidentifier] NULL,
	[mgmt_system] [varchar](15) COLLATE Modern_Spanish_CI_AS NOT NULL,
 CONSTRAINT [PK_qobj] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[quality_objectives]') AND name = N'IX_qobj_company')
CREATE NONCLUSTERED INDEX [IX_qobj_company] ON [quality].[quality_objectives]
(
	[company_id] ASC,
	[due_date] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_qobj_id]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[quality_objectives] ADD  CONSTRAINT [DF_qobj_id]  DEFAULT (newid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_qobj_dir]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[quality_objectives] ADD  CONSTRAINT [DF_qobj_dir]  DEFAULT ('up') FOR [direction]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_qobj_ostate]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[quality_objectives] ADD  CONSTRAINT [DF_qobj_ostate]  DEFAULT ('on_track') FOR [objective_state]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_qobj_status]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[quality_objectives] ADD  CONSTRAINT [DF_qobj_status]  DEFAULT ('draft') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_qobj_demo]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[quality_objectives] ADD  CONSTRAINT [DF_qobj_demo]  DEFAULT ((0)) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_qobj_created]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[quality_objectives] ADD  CONSTRAINT [DF_qobj_created]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_qobj_sys]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[quality_objectives] ADD  CONSTRAINT [DF_qobj_sys]  DEFAULT ('CALIDAD') FOR [mgmt_system]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_qobj_dir]') AND parent_object_id = OBJECT_ID(N'[quality].[quality_objectives]'))
ALTER TABLE [quality].[quality_objectives]  WITH CHECK ADD  CONSTRAINT [CK_qobj_dir] CHECK  (([direction]='down' OR [direction]='up'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_qobj_dir]') AND parent_object_id = OBJECT_ID(N'[quality].[quality_objectives]'))
ALTER TABLE [quality].[quality_objectives] CHECK CONSTRAINT [CK_qobj_dir]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_qobj_ostate]') AND parent_object_id = OBJECT_ID(N'[quality].[quality_objectives]'))
ALTER TABLE [quality].[quality_objectives]  WITH CHECK ADD  CONSTRAINT [CK_qobj_ostate] CHECK  (([objective_state]='missed' OR [objective_state]='achieved' OR [objective_state]='at_risk' OR [objective_state]='on_track'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_qobj_ostate]') AND parent_object_id = OBJECT_ID(N'[quality].[quality_objectives]'))
ALTER TABLE [quality].[quality_objectives] CHECK CONSTRAINT [CK_qobj_ostate]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_qobj_status]') AND parent_object_id = OBJECT_ID(N'[quality].[quality_objectives]'))
ALTER TABLE [quality].[quality_objectives]  WITH CHECK ADD  CONSTRAINT [CK_qobj_status] CHECK  (([status]='closed' OR [status]='approved' OR [status]='draft'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_qobj_status]') AND parent_object_id = OBJECT_ID(N'[quality].[quality_objectives]'))
ALTER TABLE [quality].[quality_objectives] CHECK CONSTRAINT [CK_qobj_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_qobj_sys]') AND parent_object_id = OBJECT_ID(N'[quality].[quality_objectives]'))
ALTER TABLE [quality].[quality_objectives]  WITH CHECK ADD  CONSTRAINT [CK_qobj_sys] CHECK  (([mgmt_system]='ENERGIA' OR [mgmt_system]='AMBIENTAL' OR [mgmt_system]='SST' OR [mgmt_system]='SGSI' OR [mgmt_system]='CALIDAD'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_qobj_sys]') AND parent_object_id = OBJECT_ID(N'[quality].[quality_objectives]'))
ALTER TABLE [quality].[quality_objectives] CHECK CONSTRAINT [CK_qobj_sys]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_quality_objectives]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[trg_audit_quality_quality_objectives] ON [quality].[quality_objectives]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''quality.quality_objectives'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [quality].[quality_objectives] ENABLE TRIGGER [trg_audit_quality_quality_objectives]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[run_at_rate_cards]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[run_at_rate_cards](
	[rar_id] [uniqueidentifier] NOT NULL,
	[rar_code] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[spare_part_id] [uniqueidentifier] NOT NULL,
	[die_id] [uniqueidentifier] NULL,
	[machine_id] [uniqueidentifier] NULL,
	[operator_id] [uniqueidentifier] NULL,
	[shift_id] [uniqueidentifier] NULL,
	[run_started_at] [datetime2](7) NOT NULL,
	[run_ended_at] [datetime2](7) NULL,
	[cavities] [int] NOT NULL,
	[cycle_time_seconds] [decimal](10, 3) NOT NULL,
	[parts_per_run] [bigint] NOT NULL,
	[good_parts] [bigint] NOT NULL,
	[scrap_parts] [bigint] NOT NULL,
	[yield_pct] [decimal](5, 2) NULL,
	[cpk] [decimal](6, 3) NULL,
	[ftr_pct] [decimal](5, 2) NULL,
	[target_yield_pct] [decimal](5, 2) NOT NULL,
	[target_cpk] [decimal](6, 3) NOT NULL,
	[target_ftr_pct] [decimal](5, 2) NOT NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[approved_by] [uniqueidentifier] NULL,
	[approved_at] [datetime2](7) NULL,
	[rejected_reason] [nvarchar](800) COLLATE Modern_Spanish_CI_AS NULL,
	[ppap_submission_id] [uniqueidentifier] NULL,
	[notes] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[department_id] [uniqueidentifier] NULL,
	[is_demo_data] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](128) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](128) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [PK_quality_run_at_rate_cards] PRIMARY KEY CLUSTERED 
(
	[rar_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_rar_code] UNIQUE NONCLUSTERED 
(
	[rar_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[run_at_rate_cards]') AND name = N'IX_rar_company_dept')
CREATE NONCLUSTERED INDEX [IX_rar_company_dept] ON [quality].[run_at_rate_cards]
(
	[company_id] ASC,
	[department_id] ASC
)
INCLUDE([is_demo_data]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[run_at_rate_cards]') AND name = N'IX_rar_passed')
CREATE NONCLUSTERED INDEX [IX_rar_passed] ON [quality].[run_at_rate_cards]
(
	[approved_at] DESC
)
WHERE ([status]='PASSED')
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[run_at_rate_cards]') AND name = N'IX_rar_ppap_link')
CREATE NONCLUSTERED INDEX [IX_rar_ppap_link] ON [quality].[run_at_rate_cards]
(
	[ppap_submission_id] ASC
)
WHERE ([ppap_submission_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[run_at_rate_cards]') AND name = N'IX_rar_spare_status')
CREATE NONCLUSTERED INDEX [IX_rar_spare_status] ON [quality].[run_at_rate_cards]
(
	[spare_part_id] ASC,
	[status] ASC,
	[run_started_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[run_at_rate_cards]') AND name = N'IX_rar_status_running')
CREATE NONCLUSTERED INDEX [IX_rar_status_running] ON [quality].[run_at_rate_cards]
(
	[status] ASC,
	[run_started_at] DESC
)
WHERE ([status] IN ('DRAFT', 'RUNNING'))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_rar_id]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[run_at_rate_cards] ADD  CONSTRAINT [DF_rar_id]  DEFAULT (newsequentialid()) FOR [rar_id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_rar_good]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[run_at_rate_cards] ADD  CONSTRAINT [DF_rar_good]  DEFAULT ((0)) FOR [good_parts]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_rar_scrap]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[run_at_rate_cards] ADD  CONSTRAINT [DF_rar_scrap]  DEFAULT ((0)) FOR [scrap_parts]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_rar_target_yield]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[run_at_rate_cards] ADD  CONSTRAINT [DF_rar_target_yield]  DEFAULT ((95.00)) FOR [target_yield_pct]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_rar_target_cpk]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[run_at_rate_cards] ADD  CONSTRAINT [DF_rar_target_cpk]  DEFAULT ((1.330)) FOR [target_cpk]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_rar_target_ftr]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[run_at_rate_cards] ADD  CONSTRAINT [DF_rar_target_ftr]  DEFAULT ((90.00)) FOR [target_ftr_pct]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_rar_status]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[run_at_rate_cards] ADD  CONSTRAINT [DF_rar_status]  DEFAULT ('DRAFT') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_run_at_rate_cards_is_demo_data_udf]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[run_at_rate_cards] ADD  CONSTRAINT [DF_run_at_rate_cards_is_demo_data_udf]  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_rar_created_at]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[run_at_rate_cards] ADD  CONSTRAINT [DF_rar_created_at]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_rar_created_by]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[run_at_rate_cards] ADD  CONSTRAINT [DF_rar_created_by]  DEFAULT (suser_sname()) FOR [created_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_rar_spare_part]') AND parent_object_id = OBJECT_ID(N'[quality].[run_at_rate_cards]'))
ALTER TABLE [quality].[run_at_rate_cards]  WITH CHECK ADD  CONSTRAINT [FK_rar_spare_part] FOREIGN KEY([spare_part_id])
REFERENCES [maintenance].[spare_part_inventory] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_rar_spare_part]') AND parent_object_id = OBJECT_ID(N'[quality].[run_at_rate_cards]'))
ALTER TABLE [quality].[run_at_rate_cards] CHECK CONSTRAINT [FK_rar_spare_part]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_rar_cavities]') AND parent_object_id = OBJECT_ID(N'[quality].[run_at_rate_cards]'))
ALTER TABLE [quality].[run_at_rate_cards]  WITH CHECK ADD  CONSTRAINT [CK_rar_cavities] CHECK  (([cavities]>(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_rar_cavities]') AND parent_object_id = OBJECT_ID(N'[quality].[run_at_rate_cards]'))
ALTER TABLE [quality].[run_at_rate_cards] CHECK CONSTRAINT [CK_rar_cavities]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_rar_cycle]') AND parent_object_id = OBJECT_ID(N'[quality].[run_at_rate_cards]'))
ALTER TABLE [quality].[run_at_rate_cards]  WITH CHECK ADD  CONSTRAINT [CK_rar_cycle] CHECK  (([cycle_time_seconds]>(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_rar_cycle]') AND parent_object_id = OBJECT_ID(N'[quality].[run_at_rate_cards]'))
ALTER TABLE [quality].[run_at_rate_cards] CHECK CONSTRAINT [CK_rar_cycle]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_rar_parts]') AND parent_object_id = OBJECT_ID(N'[quality].[run_at_rate_cards]'))
ALTER TABLE [quality].[run_at_rate_cards]  WITH CHECK ADD  CONSTRAINT [CK_rar_parts] CHECK  (([parts_per_run]>(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_rar_parts]') AND parent_object_id = OBJECT_ID(N'[quality].[run_at_rate_cards]'))
ALTER TABLE [quality].[run_at_rate_cards] CHECK CONSTRAINT [CK_rar_parts]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_rar_status]') AND parent_object_id = OBJECT_ID(N'[quality].[run_at_rate_cards]'))
ALTER TABLE [quality].[run_at_rate_cards]  WITH CHECK ADD  CONSTRAINT [CK_rar_status] CHECK  (([status]='ABORTED' OR [status]='FAILED' OR [status]='PASSED' OR [status]='RUNNING' OR [status]='DRAFT'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_rar_status]') AND parent_object_id = OBJECT_ID(N'[quality].[run_at_rate_cards]'))
ALTER TABLE [quality].[run_at_rate_cards] CHECK CONSTRAINT [CK_rar_status]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_run_at_rate_cards]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[trg_audit_quality_run_at_rate_cards] ON [quality].[run_at_rate_cards]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''quality.run_at_rate_cards'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [quality].[run_at_rate_cards] ENABLE TRIGGER [trg_audit_quality_run_at_rate_cards]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[sgc_risk_register]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[sgc_risk_register](
	[id] [uniqueidentifier] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[risk_code] [varchar](40) COLLATE Modern_Spanish_CI_AS NULL,
	[item_type] [varchar](15) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](1000) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[process_area] [nvarchar](150) COLLATE Modern_Spanish_CI_AS NULL,
	[probability] [tinyint] NULL,
	[impact] [tinyint] NULL,
	[risk_score]  AS (case when [probability] IS NOT NULL AND [impact] IS NOT NULL then [probability]*[impact]  end) PERSISTED,
	[action_plan] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[responsible_id] [uniqueidentifier] NULL,
	[due_date] [date] NULL,
	[item_state] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[approved_by] [uniqueidentifier] NULL,
	[approved_at] [datetime2](7) NULL,
	[is_demo_data] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [uniqueidentifier] NULL,
	[mgmt_system] [varchar](15) COLLATE Modern_Spanish_CI_AS NOT NULL,
 CONSTRAINT [PK_sgcrisk] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[sgc_risk_register]') AND name = N'IX_sgcrisk_company')
CREATE NONCLUSTERED INDEX [IX_sgcrisk_company] ON [quality].[sgc_risk_register]
(
	[company_id] ASC,
	[item_type] ASC,
	[item_state] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_sgcrisk_id]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[sgc_risk_register] ADD  CONSTRAINT [DF_sgcrisk_id]  DEFAULT (newid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_sgcrisk_type]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[sgc_risk_register] ADD  CONSTRAINT [DF_sgcrisk_type]  DEFAULT ('risk') FOR [item_type]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_sgcrisk_state]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[sgc_risk_register] ADD  CONSTRAINT [DF_sgcrisk_state]  DEFAULT ('open') FOR [item_state]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_sgcrisk_status]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[sgc_risk_register] ADD  CONSTRAINT [DF_sgcrisk_status]  DEFAULT ('draft') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_sgcrisk_demo]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[sgc_risk_register] ADD  CONSTRAINT [DF_sgcrisk_demo]  DEFAULT ((0)) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_sgcrisk_created]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[sgc_risk_register] ADD  CONSTRAINT [DF_sgcrisk_created]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_sgcrisk_sys]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[sgc_risk_register] ADD  CONSTRAINT [DF_sgcrisk_sys]  DEFAULT ('CALIDAD') FOR [mgmt_system]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_sgcrisk_impact]') AND parent_object_id = OBJECT_ID(N'[quality].[sgc_risk_register]'))
ALTER TABLE [quality].[sgc_risk_register]  WITH CHECK ADD  CONSTRAINT [CK_sgcrisk_impact] CHECK  (([impact] IS NULL OR [impact]>=(1) AND [impact]<=(5)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_sgcrisk_impact]') AND parent_object_id = OBJECT_ID(N'[quality].[sgc_risk_register]'))
ALTER TABLE [quality].[sgc_risk_register] CHECK CONSTRAINT [CK_sgcrisk_impact]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_sgcrisk_prob]') AND parent_object_id = OBJECT_ID(N'[quality].[sgc_risk_register]'))
ALTER TABLE [quality].[sgc_risk_register]  WITH CHECK ADD  CONSTRAINT [CK_sgcrisk_prob] CHECK  (([probability] IS NULL OR [probability]>=(1) AND [probability]<=(5)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_sgcrisk_prob]') AND parent_object_id = OBJECT_ID(N'[quality].[sgc_risk_register]'))
ALTER TABLE [quality].[sgc_risk_register] CHECK CONSTRAINT [CK_sgcrisk_prob]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_sgcrisk_state]') AND parent_object_id = OBJECT_ID(N'[quality].[sgc_risk_register]'))
ALTER TABLE [quality].[sgc_risk_register]  WITH CHECK ADD  CONSTRAINT [CK_sgcrisk_state] CHECK  (([item_state]='closed' OR [item_state]='mitigating' OR [item_state]='open'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_sgcrisk_state]') AND parent_object_id = OBJECT_ID(N'[quality].[sgc_risk_register]'))
ALTER TABLE [quality].[sgc_risk_register] CHECK CONSTRAINT [CK_sgcrisk_state]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_sgcrisk_status]') AND parent_object_id = OBJECT_ID(N'[quality].[sgc_risk_register]'))
ALTER TABLE [quality].[sgc_risk_register]  WITH CHECK ADD  CONSTRAINT [CK_sgcrisk_status] CHECK  (([status]='closed' OR [status]='approved' OR [status]='draft'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_sgcrisk_status]') AND parent_object_id = OBJECT_ID(N'[quality].[sgc_risk_register]'))
ALTER TABLE [quality].[sgc_risk_register] CHECK CONSTRAINT [CK_sgcrisk_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_sgcrisk_sys]') AND parent_object_id = OBJECT_ID(N'[quality].[sgc_risk_register]'))
ALTER TABLE [quality].[sgc_risk_register]  WITH CHECK ADD  CONSTRAINT [CK_sgcrisk_sys] CHECK  (([mgmt_system]='ENERGIA' OR [mgmt_system]='AMBIENTAL' OR [mgmt_system]='SST' OR [mgmt_system]='SGSI' OR [mgmt_system]='CALIDAD'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_sgcrisk_sys]') AND parent_object_id = OBJECT_ID(N'[quality].[sgc_risk_register]'))
ALTER TABLE [quality].[sgc_risk_register] CHECK CONSTRAINT [CK_sgcrisk_sys]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_sgcrisk_type]') AND parent_object_id = OBJECT_ID(N'[quality].[sgc_risk_register]'))
ALTER TABLE [quality].[sgc_risk_register]  WITH CHECK ADD  CONSTRAINT [CK_sgcrisk_type] CHECK  (([item_type]='opportunity' OR [item_type]='risk'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_sgcrisk_type]') AND parent_object_id = OBJECT_ID(N'[quality].[sgc_risk_register]'))
ALTER TABLE [quality].[sgc_risk_register] CHECK CONSTRAINT [CK_sgcrisk_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_sgc_risk_register]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[trg_audit_quality_sgc_risk_register] ON [quality].[sgc_risk_register]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''quality.sgc_risk_register'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [quality].[sgc_risk_register] ENABLE TRIGGER [trg_audit_quality_sgc_risk_register]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[spc_capability]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[spc_capability](
	[capability_id] [int] IDENTITY(1,1) NOT NULL,
	[chart_id] [int] NOT NULL,
	[period_start] [date] NOT NULL,
	[period_end] [date] NOT NULL,
	[sample_count] [int] NOT NULL,
	[process_mean] [decimal](18, 6) NOT NULL,
	[process_stddev] [decimal](18, 6) NOT NULL,
	[cp] [decimal](8, 4) NULL,
	[cpk] [decimal](8, 4) NULL,
	[pp] [decimal](8, 4) NULL,
	[ppk] [decimal](8, 4) NULL,
	[ppm_total] [decimal](12, 2) NULL,
	[sigma_level] [decimal](4, 2) NULL,
	[capability_status] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[calculated_at] [datetime2](7) NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[capability_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF, DATA_COMPRESSION = PAGE) ON [PRIMARY]
) ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[spc_capability]') AND name = N'IX_spc_capability_chart')
CREATE NONCLUSTERED INDEX [IX_spc_capability_chart] ON [quality].[spc_capability]
(
	[chart_id] ASC,
	[period_end] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__spc_capab__capab__3C55B857]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[spc_capability] ADD  DEFAULT ('CAPABLE') FOR [capability_status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__spc_capab__calcu__3E3E00C9]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[spc_capability] ADD  DEFAULT (sysutcdatetime()) FOR [calculated_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__spc_capab__creat__79C9A642]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[spc_capability] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__spc_capab__modif__098281CC]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[spc_capability] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__spc_capab__is_de__01F8054B]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[spc_capability] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_spc_capability_chart]') AND parent_object_id = OBJECT_ID(N'[quality].[spc_capability]'))
ALTER TABLE [quality].[spc_capability]  WITH CHECK ADD  CONSTRAINT [FK_spc_capability_chart] FOREIGN KEY([chart_id])
REFERENCES [quality].[spc_charts] ([chart_id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_spc_capability_chart]') AND parent_object_id = OBJECT_ID(N'[quality].[spc_capability]'))
ALTER TABLE [quality].[spc_capability] CHECK CONSTRAINT [FK_spc_capability_chart]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CHK_quality_spc_capability_ppm_total_nn]') AND parent_object_id = OBJECT_ID(N'[quality].[spc_capability]'))
ALTER TABLE [quality].[spc_capability]  WITH CHECK ADD  CONSTRAINT [CHK_quality_spc_capability_ppm_total_nn] CHECK  (([ppm_total]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CHK_quality_spc_capability_ppm_total_nn]') AND parent_object_id = OBJECT_ID(N'[quality].[spc_capability]'))
ALTER TABLE [quality].[spc_capability] CHECK CONSTRAINT [CHK_quality_spc_capability_ppm_total_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK__spc_capab__capab__3D49DC90]') AND parent_object_id = OBJECT_ID(N'[quality].[spc_capability]'))
ALTER TABLE [quality].[spc_capability]  WITH CHECK ADD CHECK  (([capability_status]='EXCELLENT' OR [capability_status]='CAPABLE' OR [capability_status]='MARGINAL' OR [capability_status]='INCAPABLE'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_spc_capability_sample_count_nonneg]') AND parent_object_id = OBJECT_ID(N'[quality].[spc_capability]'))
ALTER TABLE [quality].[spc_capability]  WITH CHECK ADD  CONSTRAINT [CK_spc_capability_sample_count_nonneg] CHECK  (([sample_count] IS NULL OR [sample_count]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_spc_capability_sample_count_nonneg]') AND parent_object_id = OBJECT_ID(N'[quality].[spc_capability]'))
ALTER TABLE [quality].[spc_capability] CHECK CONSTRAINT [CK_spc_capability_sample_count_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_spc_capability_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_spc_capability_audit] ON [quality].[spc_capability]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = (SELECT TOP 1 capability_id FROM inserted UNION ALL SELECT TOP 1 capability_id FROM deleted)
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''spc_capability'', ISNULL(@id, 0), @op, SYSTEM_USER, N''quality'')
        END' 
GO
ALTER TABLE [quality].[spc_capability] ENABLE TRIGGER [tr_spc_capability_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_spc_capability_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_spc_capability_modified_at] ON [quality].[spc_capability] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[spc_capability] t
        INNER JOIN inserted i ON i.[capability_id] = t.[capability_id];
    END
END' 
GO
ALTER TABLE [quality].[spc_capability] ENABLE TRIGGER [TR_spc_capability_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_spc_capability]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_spc_capability] ON [quality].[spc_capability]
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
                    ''quality.spc_capability'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[spc_capability] ENABLE TRIGGER [trg_audit_quality_spc_capability]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[spc_charts]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[spc_charts](
	[chart_id] [int] IDENTITY(1,1) NOT NULL,
	[chart_code] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[chart_type] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[characteristic_name] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[usl] [decimal](18, 6) NULL,
	[lsl] [decimal](18, 6) NULL,
	[target_value] [decimal](18, 6) NULL,
	[ucl] [decimal](18, 6) NULL,
	[lcl] [decimal](18, 6) NULL,
	[center_line] [decimal](18, 6) NULL,
	[subgroup_size] [int] NOT NULL,
	[unit_of_measure] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[updated_at] [datetime2](7) NOT NULL,
	[machine_id] [uniqueidentifier] NULL,
	[die_id] [uniqueidentifier] NULL,
	[product_id] [uniqueidentifier] NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[chart_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF, DATA_COMPRESSION = PAGE) ON [PRIMARY],
UNIQUE NONCLUSTERED 
(
	[chart_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[spc_charts]') AND name = N'idx_FK_quality_spc_charts_company')
CREATE NONCLUSTERED INDEX [idx_FK_quality_spc_charts_company] ON [quality].[spc_charts]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[spc_charts]') AND name = N'IX_spc_charts_die')
CREATE NONCLUSTERED INDEX [IX_spc_charts_die] ON [quality].[spc_charts]
(
	[die_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[spc_charts]') AND name = N'IX_spc_charts_machine')
CREATE NONCLUSTERED INDEX [IX_spc_charts_machine] ON [quality].[spc_charts]
(
	[machine_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[spc_charts]') AND name = N'IX_spc_charts_product_id_fk')
CREATE NONCLUSTERED INDEX [IX_spc_charts_product_id_fk] ON [quality].[spc_charts]
(
	[product_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__spc_chart__subgr__2EFBBD39]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[spc_charts] ADD  DEFAULT ((5)) FOR [subgroup_size]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__spc_chart__is_ac__30E405AB]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[spc_charts] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__spc_chart__creat__31D829E4]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[spc_charts] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__spc_chart__updat__32CC4E1D]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[spc_charts] ADD  DEFAULT (sysutcdatetime()) FOR [updated_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__spc_chart__modif__541A9554]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[spc_charts] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__spc_chart__is_de__02EC2984]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[spc_charts] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_spc_charts_company]') AND parent_object_id = OBJECT_ID(N'[quality].[spc_charts]'))
ALTER TABLE [quality].[spc_charts]  WITH CHECK ADD  CONSTRAINT [FK_quality_spc_charts_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_spc_charts_company]') AND parent_object_id = OBJECT_ID(N'[quality].[spc_charts]'))
ALTER TABLE [quality].[spc_charts] CHECK CONSTRAINT [FK_quality_spc_charts_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_spc_charts_die_id_to_dies]') AND parent_object_id = OBJECT_ID(N'[quality].[spc_charts]'))
ALTER TABLE [quality].[spc_charts]  WITH CHECK ADD  CONSTRAINT [FK_spc_charts_die_id_to_dies] FOREIGN KEY([die_id])
REFERENCES [engineering].[dies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_spc_charts_die_id_to_dies]') AND parent_object_id = OBJECT_ID(N'[quality].[spc_charts]'))
ALTER TABLE [quality].[spc_charts] CHECK CONSTRAINT [FK_spc_charts_die_id_to_dies]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_spc_charts_machine_id_to_machines]') AND parent_object_id = OBJECT_ID(N'[quality].[spc_charts]'))
ALTER TABLE [quality].[spc_charts]  WITH CHECK ADD  CONSTRAINT [FK_spc_charts_machine_id_to_machines] FOREIGN KEY([machine_id])
REFERENCES [master].[machines] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_spc_charts_machine_id_to_machines]') AND parent_object_id = OBJECT_ID(N'[quality].[spc_charts]'))
ALTER TABLE [quality].[spc_charts] CHECK CONSTRAINT [FK_spc_charts_machine_id_to_machines]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_spc_charts_product_id]') AND parent_object_id = OBJECT_ID(N'[quality].[spc_charts]'))
ALTER TABLE [quality].[spc_charts]  WITH CHECK ADD  CONSTRAINT [FK_spc_charts_product_id] FOREIGN KEY([product_id])
REFERENCES [engineering].[products] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_spc_charts_product_id]') AND parent_object_id = OBJECT_ID(N'[quality].[spc_charts]'))
ALTER TABLE [quality].[spc_charts] CHECK CONSTRAINT [FK_spc_charts_product_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK__spc_chart__chart__2E079900]') AND parent_object_id = OBJECT_ID(N'[quality].[spc_charts]'))
ALTER TABLE [quality].[spc_charts]  WITH CHECK ADD CHECK  (([chart_type]='U' OR [chart_type]='C' OR [chart_type]='NP' OR [chart_type]='P' OR [chart_type]='I_MR' OR [chart_type]='XBAR_S' OR [chart_type]='XBAR_R'))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_spc_charts_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_spc_charts_audit] ON [quality].[spc_charts]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = (SELECT TOP 1 chart_id FROM inserted UNION ALL SELECT TOP 1 chart_id FROM deleted)
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''spc_charts'', ISNULL(@id, 0), @op, SYSTEM_USER, N''quality'')
        END' 
GO
ALTER TABLE [quality].[spc_charts] ENABLE TRIGGER [tr_spc_charts_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_spc_charts_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_spc_charts_modified_at] ON [quality].[spc_charts] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[spc_charts] t
        INNER JOIN inserted i ON i.[chart_id] = t.[chart_id];
    END
END' 
GO
ALTER TABLE [quality].[spc_charts] ENABLE TRIGGER [TR_spc_charts_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_spc_charts]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_spc_charts] ON [quality].[spc_charts]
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
                    ''quality.spc_charts'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[spc_charts] ENABLE TRIGGER [trg_audit_quality_spc_charts]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_spc_charts_updated_at]'))
EXEC dbo.sp_executesql @statement = N'
-- quality.spc_charts (chart_id)
CREATE   TRIGGER [quality].[trg_spc_charts_updated_at]
ON [quality].[spc_charts] AFTER UPDATE AS
BEGIN SET NOCOUNT ON;
    UPDATE t SET t.updated_at = SYSDATETIME()
    FROM quality.spc_charts t INNER JOIN inserted i ON t.chart_id = i.chart_id;
END;
' 
GO
ALTER TABLE [quality].[spc_charts] ENABLE TRIGGER [trg_spc_charts_updated_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[spc_measurements]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[spc_measurements](
	[id] [uniqueidentifier] NOT NULL,
	[control_plan_char_id] [uniqueidentifier] NULL,
	[die_id] [uniqueidentifier] NULL,
	[manufacturing_order_id] [uniqueidentifier] NULL,
	[characteristic_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[nominal_value] [decimal](15, 6) NOT NULL,
	[upper_limit] [decimal](15, 6) NOT NULL,
	[lower_limit] [decimal](15, 6) NOT NULL,
	[measured_value] [decimal](15, 6) NOT NULL,
	[is_in_spec]  AS (case when [measured_value]>=[lower_limit] AND [measured_value]<=[upper_limit] then (1) else (0) end) PERSISTED NOT NULL,
	[deviation_from_nominal]  AS ([measured_value]-[nominal_value]) PERSISTED,
	[sample_number] [int] NULL,
	[measurement_date] [datetime2](3) NOT NULL,
	[measured_by] [uniqueidentifier] NOT NULL,
	[instrument_id] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](3) NOT NULL,
	[is_active] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [pk_spc] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[spc_measurements]') AND name = N'ix_spc_char')
CREATE NONCLUSTERED INDEX [ix_spc_char] ON [quality].[spc_measurements]
(
	[control_plan_char_id] ASC
)
WHERE ([control_plan_char_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[spc_measurements]') AND name = N'ix_spc_date')
CREATE NONCLUSTERED INDEX [ix_spc_date] ON [quality].[spc_measurements]
(
	[measurement_date] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[spc_measurements]') AND name = N'ix_spc_die')
CREATE NONCLUSTERED INDEX [ix_spc_die] ON [quality].[spc_measurements]
(
	[die_id] ASC
)
WHERE ([die_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[spc_measurements]') AND name = N'IX_spc_measurements_company_id')
CREATE NONCLUSTERED INDEX [IX_spc_measurements_company_id] ON [quality].[spc_measurements]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[spc_measurements]') AND name = N'IX_spc_measurements_manufacturing_order_id')
CREATE NONCLUSTERED INDEX [IX_spc_measurements_manufacturing_order_id] ON [quality].[spc_measurements]
(
	[manufacturing_order_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[spc_measurements]') AND name = N'IX_spc_measurements_measured_by')
CREATE NONCLUSTERED INDEX [IX_spc_measurements_measured_by] ON [quality].[spc_measurements]
(
	[measured_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__spc_measurem__id__7E82A310]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[spc_measurements] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__spc_measu__measu__7F76C749]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[spc_measurements] ADD  DEFAULT (sysdatetime()) FOR [measurement_date]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__spc_measu__creat__006AEB82]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[spc_measurements] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__spc_measu__is_ac__015F0FBB]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[spc_measurements] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__spc_measu__modif__6C7C2ECA]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[spc_measurements] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__spc_measu__is_de__03E04DBD]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[spc_measurements] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_spc_measurements_company]') AND parent_object_id = OBJECT_ID(N'[quality].[spc_measurements]'))
ALTER TABLE [quality].[spc_measurements]  WITH CHECK ADD  CONSTRAINT [FK_quality_spc_measurements_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_spc_measurements_company]') AND parent_object_id = OBJECT_ID(N'[quality].[spc_measurements]'))
ALTER TABLE [quality].[spc_measurements] CHECK CONSTRAINT [FK_quality_spc_measurements_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_spc_char]') AND parent_object_id = OBJECT_ID(N'[quality].[spc_measurements]'))
ALTER TABLE [quality].[spc_measurements]  WITH CHECK ADD  CONSTRAINT [fk_spc_char] FOREIGN KEY([control_plan_char_id])
REFERENCES [quality].[control_plan_characteristics] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_spc_char]') AND parent_object_id = OBJECT_ID(N'[quality].[spc_measurements]'))
ALTER TABLE [quality].[spc_measurements] CHECK CONSTRAINT [fk_spc_char]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_spc_die]') AND parent_object_id = OBJECT_ID(N'[quality].[spc_measurements]'))
ALTER TABLE [quality].[spc_measurements]  WITH CHECK ADD  CONSTRAINT [fk_spc_die] FOREIGN KEY([die_id])
REFERENCES [engineering].[dies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_spc_die]') AND parent_object_id = OBJECT_ID(N'[quality].[spc_measurements]'))
ALTER TABLE [quality].[spc_measurements] CHECK CONSTRAINT [fk_spc_die]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_spc_measured]') AND parent_object_id = OBJECT_ID(N'[quality].[spc_measurements]'))
ALTER TABLE [quality].[spc_measurements]  WITH CHECK ADD  CONSTRAINT [fk_spc_measured] FOREIGN KEY([measured_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_spc_measured]') AND parent_object_id = OBJECT_ID(N'[quality].[spc_measurements]'))
ALTER TABLE [quality].[spc_measurements] CHECK CONSTRAINT [fk_spc_measured]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_spc_mo]') AND parent_object_id = OBJECT_ID(N'[quality].[spc_measurements]'))
ALTER TABLE [quality].[spc_measurements]  WITH CHECK ADD  CONSTRAINT [fk_spc_mo] FOREIGN KEY([manufacturing_order_id])
REFERENCES [maintenance].[manufacturing_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_spc_mo]') AND parent_object_id = OBJECT_ID(N'[quality].[spc_measurements]'))
ALTER TABLE [quality].[spc_measurements] CHECK CONSTRAINT [fk_spc_mo]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_spc_measurements_sample_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[quality].[spc_measurements]'))
ALTER TABLE [quality].[spc_measurements]  WITH CHECK ADD  CONSTRAINT [CK_spc_measurements_sample_number_nonneg] CHECK  (([sample_number] IS NULL OR [sample_number]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_spc_measurements_sample_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[quality].[spc_measurements]'))
ALTER TABLE [quality].[spc_measurements] CHECK CONSTRAINT [CK_spc_measurements_sample_number_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_spc_measurements_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_spc_measurements_audit] ON [quality].[spc_measurements]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''spc_measurements'', @id, @op, SYSTEM_USER, N''quality'')
        END' 
GO
ALTER TABLE [quality].[spc_measurements] ENABLE TRIGGER [tr_spc_measurements_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_spc_measurements_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_spc_measurements_modified_at] ON [quality].[spc_measurements] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[spc_measurements] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [quality].[spc_measurements] ENABLE TRIGGER [TR_spc_measurements_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_spc_measurements]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_spc_measurements] ON [quality].[spc_measurements]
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
                    ''quality.spc_measurements'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[spc_measurements] ENABLE TRIGGER [trg_audit_quality_spc_measurements]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[spc_readings]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[spc_readings](
	[reading_id] [bigint] IDENTITY(1,1) NOT NULL,
	[chart_id] [int] NOT NULL,
	[subgroup_number] [int] NOT NULL,
	[reading_values] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[subgroup_mean] [decimal](18, 6) NULL,
	[subgroup_range] [decimal](18, 6) NULL,
	[subgroup_stddev] [decimal](18, 6) NULL,
	[phase_time_log_id] [int] NULL,
	[is_out_of_control] [bit] NOT NULL,
	[violation_rules] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[measured_at] [datetime2](7) NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[operator_id] [uniqueidentifier] NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[reading_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF, DATA_COMPRESSION = ROW) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[spc_readings]') AND name = N'IX_spc_readings_chart')
CREATE NONCLUSTERED INDEX [IX_spc_readings_chart] ON [quality].[spc_readings]
(
	[chart_id] ASC,
	[measured_at] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[spc_readings]') AND name = N'IX_spc_readings_created')
CREATE NONCLUSTERED INDEX [IX_spc_readings_created] ON [quality].[spc_readings]
(
	[measured_at] DESC
)
INCLUDE([chart_id],[is_out_of_control]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[spc_readings]') AND name = N'IX_spc_readings_ooc')
CREATE NONCLUSTERED INDEX [IX_spc_readings_ooc] ON [quality].[spc_readings]
(
	[is_out_of_control] ASC
)
WHERE ([is_out_of_control]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[spc_readings]') AND name = N'IX_spc_readings_operator_id_fk')
CREATE NONCLUSTERED INDEX [IX_spc_readings_operator_id_fk] ON [quality].[spc_readings]
(
	[operator_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__spc_readi__is_ou__3791033A]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[spc_readings] ADD  DEFAULT ((0)) FOR [is_out_of_control]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__spc_readi__measu__38852773]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[spc_readings] ADD  DEFAULT (sysutcdatetime()) FOR [measured_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__spc_readi__creat__7ABDCA7B]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[spc_readings] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__spc_readi__modif__748764E6]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[spc_readings] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__spc_readi__is_de__04D471F6]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[spc_readings] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_spc_readings_chart]') AND parent_object_id = OBJECT_ID(N'[quality].[spc_readings]'))
ALTER TABLE [quality].[spc_readings]  WITH CHECK ADD  CONSTRAINT [FK_spc_readings_chart] FOREIGN KEY([chart_id])
REFERENCES [quality].[spc_charts] ([chart_id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_spc_readings_chart]') AND parent_object_id = OBJECT_ID(N'[quality].[spc_readings]'))
ALTER TABLE [quality].[spc_readings] CHECK CONSTRAINT [FK_spc_readings_chart]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_spc_readings_operator_id]') AND parent_object_id = OBJECT_ID(N'[quality].[spc_readings]'))
ALTER TABLE [quality].[spc_readings]  WITH CHECK ADD  CONSTRAINT [FK_spc_readings_operator_id] FOREIGN KEY([operator_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_spc_readings_operator_id]') AND parent_object_id = OBJECT_ID(N'[quality].[spc_readings]'))
ALTER TABLE [quality].[spc_readings] CHECK CONSTRAINT [FK_spc_readings_operator_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_spc_readings_subgroup_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[quality].[spc_readings]'))
ALTER TABLE [quality].[spc_readings]  WITH CHECK ADD  CONSTRAINT [CK_spc_readings_subgroup_number_nonneg] CHECK  (([subgroup_number] IS NULL OR [subgroup_number]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_spc_readings_subgroup_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[quality].[spc_readings]'))
ALTER TABLE [quality].[spc_readings] CHECK CONSTRAINT [CK_spc_readings_subgroup_number_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_spc_readings_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_spc_readings_audit] ON [quality].[spc_readings]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = (SELECT TOP 1 reading_id FROM inserted UNION ALL SELECT TOP 1 reading_id FROM deleted)
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''spc_readings'', ISNULL(@id, 0), @op, SYSTEM_USER, N''quality'')
        END' 
GO
ALTER TABLE [quality].[spc_readings] ENABLE TRIGGER [tr_spc_readings_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_spc_readings_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_spc_readings_modified_at] ON [quality].[spc_readings] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[spc_readings] t
        INNER JOIN inserted i ON i.[reading_id] = t.[reading_id];
    END
END' 
GO
ALTER TABLE [quality].[spc_readings] ENABLE TRIGGER [TR_spc_readings_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_spc_readings]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_spc_readings] ON [quality].[spc_readings]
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
                    ''quality.spc_readings'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[spc_readings] ENABLE TRIGGER [trg_audit_quality_spc_readings]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[vda_audit_scores]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[vda_audit_scores](
	[id] [uniqueidentifier] NOT NULL,
	[audit_id] [uniqueidentifier] NOT NULL,
	[process_element_id] [uniqueidentifier] NOT NULL,
	[score] [int] NULL,
	[evidence] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[findings] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[corrective_actions] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
 CONSTRAINT [PK_vda_audit_scores] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_vda_audit_scores_id]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vda_audit_scores] ADD  CONSTRAINT [DF_vda_audit_scores_id]  DEFAULT (newid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_vda_audit_scores_created_at]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vda_audit_scores] ADD  CONSTRAINT [DF_vda_audit_scores_created_at]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[vda_audit_summary]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[vda_audit_summary](
	[id] [uniqueidentifier] NOT NULL,
	[audit_date] [date] NOT NULL,
	[audit_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[auditor_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[auditee_process] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[overall_score] [decimal](5, 1) NULL,
	[grade] [varchar](2) COLLATE Modern_Spanish_CI_AS NULL,
	[major_ncs] [int] NOT NULL,
	[minor_ncs] [int] NOT NULL,
	[observations] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[company_id] [uniqueidentifier] NULL,
	[created_by] [uniqueidentifier] NULL,
	[created_at] [datetime2](7) NOT NULL,
 CONSTRAINT [PK_vda_audit_summary] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_vda_audit_summary_id]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vda_audit_summary] ADD  CONSTRAINT [DF_vda_audit_summary_id]  DEFAULT (newid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_vda_audit_summary_type]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vda_audit_summary] ADD  CONSTRAINT [DF_vda_audit_summary_type]  DEFAULT ('process') FOR [audit_type]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_vda_audit_summary_major]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vda_audit_summary] ADD  CONSTRAINT [DF_vda_audit_summary_major]  DEFAULT ((0)) FOR [major_ncs]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_vda_audit_summary_minor]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vda_audit_summary] ADD  CONSTRAINT [DF_vda_audit_summary_minor]  DEFAULT ((0)) FOR [minor_ncs]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_vda_audit_summary_status]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vda_audit_summary] ADD  CONSTRAINT [DF_vda_audit_summary_status]  DEFAULT ('completed') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF_vda_audit_summary_created_at]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vda_audit_summary] ADD  CONSTRAINT [DF_vda_audit_summary_created_at]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_vda_audit_summary]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[trg_audit_quality_vda_audit_summary] ON [quality].[vda_audit_summary]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''quality.vda_audit_summary'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [quality].[vda_audit_summary] ENABLE TRIGGER [trg_audit_quality_vda_audit_summary]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[vda_process_elements]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[vda_process_elements](
	[id] [int] IDENTITY(1,1) NOT NULL,
	[element_code] [varchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[element_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](1000) COLLATE Modern_Spanish_CI_AS NULL,
	[weight_factor] [decimal](3, 2) NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__vda_proce__weigh__0F99B727]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vda_process_elements] ADD  DEFAULT ((1.0)) FOR [weight_factor]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__vda_proce__is_ac__108DDB60]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vda_process_elements] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__vda_proce__creat__1181FF99]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vda_process_elements] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__vda_proce__creat__1F50FC03]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vda_process_elements] ADD  DEFAULT (suser_sname()) FOR [created_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__vda_proce__modif__676273F2]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vda_process_elements] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__vda_proce__modif__21394475]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vda_process_elements] ADD  DEFAULT (suser_sname()) FOR [modified_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__vda_proce__is_de__05C8962F]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vda_process_elements] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_vda_process_elements_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_vda_process_elements_audit] ON [quality].[vda_process_elements] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''vda_process_elements'', @op, SYSTEM_USER, ''quality'';
END' 
GO
ALTER TABLE [quality].[vda_process_elements] ENABLE TRIGGER [tr_vda_process_elements_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_vda_process_elements_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_vda_process_elements_modified_at] ON [quality].[vda_process_elements] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[vda_process_elements] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [quality].[vda_process_elements] ENABLE TRIGGER [TR_vda_process_elements_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_vda_process_elements]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_vda_process_elements] ON [quality].[vda_process_elements]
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
                    ''quality.vda_process_elements'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[vda_process_elements] ENABLE TRIGGER [trg_audit_quality_vda_process_elements]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[vda65_audit_items]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[vda65_audit_items](
	[id] [uniqueidentifier] NOT NULL,
	[audit_id] [uniqueidentifier] NOT NULL,
	[characteristic_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[characteristic_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[specification] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[nominal_value] [decimal](12, 4) NULL,
	[tolerance_plus] [decimal](8, 4) NULL,
	[tolerance_minus] [decimal](8, 4) NULL,
	[measured_value] [decimal](12, 4) NULL,
	[defect_class] [varchar](5) COLLATE Modern_Spanish_CI_AS NULL,
	[result] [varchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[vda65_audit_items]') AND name = N'IX_vda65_items_audit')
CREATE NONCLUSTERED INDEX [IX_vda65_items_audit] ON [quality].[vda65_audit_items]
(
	[audit_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__vda65_audit___id__34363EF9]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vda65_audit_items] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__vda65_aud__chara__361E876B]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vda65_audit_items] ADD  DEFAULT ('dimensional') FOR [characteristic_type]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__vda65_aud__resul__38FAF416]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vda65_audit_items] ADD  DEFAULT ('pending') FOR [result]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__vda65_aud__is_ac__3AE33C88]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vda65_audit_items] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__vda65_aud__creat__3BD760C1]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vda65_audit_items] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__vda65_aud__modif__6BF21EE5]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vda65_audit_items] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__vda65_aud__is_de__06BCBA68]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vda65_audit_items] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK__vda65_aud__audit__352A6332]') AND parent_object_id = OBJECT_ID(N'[quality].[vda65_audit_items]'))
ALTER TABLE [quality].[vda65_audit_items]  WITH CHECK ADD FOREIGN KEY([audit_id])
REFERENCES [quality].[vda65_product_audits] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK__vda65_aud__chara__3712ABA4]') AND parent_object_id = OBJECT_ID(N'[quality].[vda65_audit_items]'))
ALTER TABLE [quality].[vda65_audit_items]  WITH CHECK ADD CHECK  (([characteristic_type]='other' OR [characteristic_type]='hardness' OR [characteristic_type]='weight' OR [characteristic_type]='surface' OR [characteristic_type]='material' OR [characteristic_type]='functional' OR [characteristic_type]='visual' OR [characteristic_type]='dimensional'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK__vda65_aud__defec__3806CFDD]') AND parent_object_id = OBJECT_ID(N'[quality].[vda65_audit_items]'))
ALTER TABLE [quality].[vda65_audit_items]  WITH CHECK ADD CHECK  (([defect_class]='C' OR [defect_class]='B' OR [defect_class]='A' OR [defect_class]=NULL))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK__vda65_aud__resul__39EF184F]') AND parent_object_id = OBJECT_ID(N'[quality].[vda65_audit_items]'))
ALTER TABLE [quality].[vda65_audit_items]  WITH CHECK ADD CHECK  (([result]='conditionally_ok' OR [result]='nok' OR [result]='ok' OR [result]='pending'))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_vda65_audit_items_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_vda65_audit_items_audit] ON [quality].[vda65_audit_items]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''vda65_audit_items'', @id, @op, SYSTEM_USER, N''quality'')
        END' 
GO
ALTER TABLE [quality].[vda65_audit_items] ENABLE TRIGGER [tr_vda65_audit_items_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_vda65_audit_items_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_vda65_audit_items_modified_at] ON [quality].[vda65_audit_items] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[vda65_audit_items] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [quality].[vda65_audit_items] ENABLE TRIGGER [TR_vda65_audit_items_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_vda65_audit_items]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_vda65_audit_items] ON [quality].[vda65_audit_items]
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
                    ''quality.vda65_audit_items'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[vda65_audit_items] ENABLE TRIGGER [trg_audit_quality_vda65_audit_items]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[vda65_product_audits]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[vda65_product_audits](
	[id] [uniqueidentifier] NOT NULL,
	[audit_code] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[product_id] [uniqueidentifier] NULL,
	[die_id] [uniqueidentifier] NULL,
	[audit_date] [datetime2](7) NOT NULL,
	[auditor_id] [uniqueidentifier] NULL,
	[sample_size] [int] NULL,
	[audit_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[overall_classification] [varchar](5) COLLATE Modern_Spanish_CI_AS NULL,
	[total_a_defects] [int] NULL,
	[total_b_defects] [int] NULL,
	[total_c_defects] [int] NULL,
	[quality_score] [decimal](5, 2) NULL,
	[corrective_action_required] [bit] NULL,
	[customer_notification_required] [bit] NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[notes] [nvarchar](1000) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NULL,
	[is_active] [bit] NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
UNIQUE NONCLUSTERED 
(
	[audit_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[vda65_product_audits]') AND name = N'IX_vda65_company')
CREATE NONCLUSTERED INDEX [IX_vda65_company] ON [quality].[vda65_product_audits]
(
	[company_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[vda65_product_audits]') AND name = N'IX_vda65_die')
CREATE NONCLUSTERED INDEX [IX_vda65_die] ON [quality].[vda65_product_audits]
(
	[die_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[vda65_product_audits]') AND name = N'IX_vda65_product')
CREATE NONCLUSTERED INDEX [IX_vda65_product] ON [quality].[vda65_product_audits]
(
	[product_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[vda65_product_audits]') AND name = N'IX_vda65_status')
CREATE NONCLUSTERED INDEX [IX_vda65_status] ON [quality].[vda65_product_audits]
(
	[status] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__vda65_produc__id__23FFD730]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vda65_product_audits] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__vda65_pro__sampl__24F3FB69]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vda65_product_audits] ADD  DEFAULT ((5)) FOR [sample_size]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__vda65_pro__audit__25E81FA2]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vda65_product_audits] ADD  DEFAULT ('standard') FOR [audit_type]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__vda65_pro__overa__27D06814]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vda65_product_audits] ADD  DEFAULT ('C') FOR [overall_classification]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__vda65_pro__total__29B8B086]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vda65_product_audits] ADD  DEFAULT ((0)) FOR [total_a_defects]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__vda65_pro__total__2AACD4BF]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vda65_product_audits] ADD  DEFAULT ((0)) FOR [total_b_defects]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__vda65_pro__total__2BA0F8F8]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vda65_product_audits] ADD  DEFAULT ((0)) FOR [total_c_defects]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__vda65_pro__corre__2C951D31]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vda65_product_audits] ADD  DEFAULT ((0)) FOR [corrective_action_required]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__vda65_pro__custo__2D89416A]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vda65_product_audits] ADD  DEFAULT ((0)) FOR [customer_notification_required]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__vda65_pro__statu__2E7D65A3]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vda65_product_audits] ADD  DEFAULT ('planned') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__vda65_pro__is_ac__3065AE15]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vda65_product_audits] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__vda65_pro__creat__3159D24E]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vda65_product_audits] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__vda65_pro__modif__35960E34]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vda65_product_audits] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__vda65_pro__is_de__07B0DEA1]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vda65_product_audits] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_vda65_product_audits_company]') AND parent_object_id = OBJECT_ID(N'[quality].[vda65_product_audits]'))
ALTER TABLE [quality].[vda65_product_audits]  WITH CHECK ADD  CONSTRAINT [FK_quality_vda65_product_audits_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_vda65_product_audits_company]') AND parent_object_id = OBJECT_ID(N'[quality].[vda65_product_audits]'))
ALTER TABLE [quality].[vda65_product_audits] CHECK CONSTRAINT [FK_quality_vda65_product_audits_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_vda65_product_audits_die_id_to_dies]') AND parent_object_id = OBJECT_ID(N'[quality].[vda65_product_audits]'))
ALTER TABLE [quality].[vda65_product_audits]  WITH CHECK ADD  CONSTRAINT [FK_vda65_product_audits_die_id_to_dies] FOREIGN KEY([die_id])
REFERENCES [engineering].[dies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_vda65_product_audits_die_id_to_dies]') AND parent_object_id = OBJECT_ID(N'[quality].[vda65_product_audits]'))
ALTER TABLE [quality].[vda65_product_audits] CHECK CONSTRAINT [FK_vda65_product_audits_die_id_to_dies]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_vda65_product_audits_product_id]') AND parent_object_id = OBJECT_ID(N'[quality].[vda65_product_audits]'))
ALTER TABLE [quality].[vda65_product_audits]  WITH CHECK ADD  CONSTRAINT [FK_vda65_product_audits_product_id] FOREIGN KEY([product_id])
REFERENCES [engineering].[products] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_vda65_product_audits_product_id]') AND parent_object_id = OBJECT_ID(N'[quality].[vda65_product_audits]'))
ALTER TABLE [quality].[vda65_product_audits] CHECK CONSTRAINT [FK_vda65_product_audits_product_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CHK_quality_vda65_product_audits_total_a_defects_nn]') AND parent_object_id = OBJECT_ID(N'[quality].[vda65_product_audits]'))
ALTER TABLE [quality].[vda65_product_audits]  WITH CHECK ADD  CONSTRAINT [CHK_quality_vda65_product_audits_total_a_defects_nn] CHECK  (([total_a_defects]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CHK_quality_vda65_product_audits_total_a_defects_nn]') AND parent_object_id = OBJECT_ID(N'[quality].[vda65_product_audits]'))
ALTER TABLE [quality].[vda65_product_audits] CHECK CONSTRAINT [CHK_quality_vda65_product_audits_total_a_defects_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CHK_quality_vda65_product_audits_total_b_defects_nn]') AND parent_object_id = OBJECT_ID(N'[quality].[vda65_product_audits]'))
ALTER TABLE [quality].[vda65_product_audits]  WITH CHECK ADD  CONSTRAINT [CHK_quality_vda65_product_audits_total_b_defects_nn] CHECK  (([total_b_defects]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CHK_quality_vda65_product_audits_total_b_defects_nn]') AND parent_object_id = OBJECT_ID(N'[quality].[vda65_product_audits]'))
ALTER TABLE [quality].[vda65_product_audits] CHECK CONSTRAINT [CHK_quality_vda65_product_audits_total_b_defects_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CHK_quality_vda65_product_audits_total_c_defects_nn]') AND parent_object_id = OBJECT_ID(N'[quality].[vda65_product_audits]'))
ALTER TABLE [quality].[vda65_product_audits]  WITH CHECK ADD  CONSTRAINT [CHK_quality_vda65_product_audits_total_c_defects_nn] CHECK  (([total_c_defects]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CHK_quality_vda65_product_audits_total_c_defects_nn]') AND parent_object_id = OBJECT_ID(N'[quality].[vda65_product_audits]'))
ALTER TABLE [quality].[vda65_product_audits] CHECK CONSTRAINT [CHK_quality_vda65_product_audits_total_c_defects_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK__vda65_pro__audit__26DC43DB]') AND parent_object_id = OBJECT_ID(N'[quality].[vda65_product_audits]'))
ALTER TABLE [quality].[vda65_product_audits]  WITH CHECK ADD CHECK  (([audit_type]='re_audit' OR [audit_type]='customer_complaint' OR [audit_type]='special' OR [audit_type]='standard'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK__vda65_pro__overa__28C48C4D]') AND parent_object_id = OBJECT_ID(N'[quality].[vda65_product_audits]'))
ALTER TABLE [quality].[vda65_product_audits]  WITH CHECK ADD CHECK  (([overall_classification]='C' OR [overall_classification]='B' OR [overall_classification]='A'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK__vda65_pro__statu__2F7189DC]') AND parent_object_id = OBJECT_ID(N'[quality].[vda65_product_audits]'))
ALTER TABLE [quality].[vda65_product_audits]  WITH CHECK ADD CHECK  (([status]='closed' OR [status]='completed' OR [status]='in_progress' OR [status]='planned'))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_vda65_product_audits_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_vda65_product_audits_audit] ON [quality].[vda65_product_audits] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''vda65_product_audits'', @op, SYSTEM_USER, ''quality'';
END' 
GO
ALTER TABLE [quality].[vda65_product_audits] ENABLE TRIGGER [tr_vda65_product_audits_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_vda65_product_audits_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_vda65_product_audits_modified_at] ON [quality].[vda65_product_audits] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[vda65_product_audits] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [quality].[vda65_product_audits] ENABLE TRIGGER [TR_vda65_product_audits_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_vda65_product_audits]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_vda65_product_audits] ON [quality].[vda65_product_audits]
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
                    ''quality.vda65_product_audits'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[vda65_product_audits] ENABLE TRIGGER [trg_audit_quality_vda65_product_audits]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[vision_inspections]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[vision_inspections](
	[id] [uniqueidentifier] NOT NULL,
	[component_instance_id] [uniqueidentifier] NULL,
	[component_def_id] [uniqueidentifier] NULL,
	[die_id] [uniqueidentifier] NULL,
	[work_order_id] [uniqueidentifier] NULL,
	[station_id] [uniqueidentifier] NOT NULL,
	[genoma_file_path] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[result] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[total_points_checked] [int] NULL,
	[points_in_tolerance] [int] NULL,
	[points_out_tolerance] [int] NULL,
	[max_deviation_mm] [decimal](10, 6) NULL,
	[avg_deviation_mm] [decimal](10, 6) NULL,
	[image_before_path] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[image_result_path] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[report_file_path] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[disposition] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[inspected_by] [uniqueidentifier] NOT NULL,
	[inspected_at] [datetime2](3) NOT NULL,
	[reviewed_by] [uniqueidentifier] NULL,
	[reviewed_at] [datetime2](3) NULL,
	[notes] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](3) NOT NULL,
	[is_active] [bit] NOT NULL,
	[image_path] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[model_used] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[confidence_pct] [decimal](5, 2) NULL,
	[defects_found] [int] NULL,
	[defect_details] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[analysis_text] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[verdict] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[action_taken] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[inspection_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[latency_ms] [int] NULL,
	[image_width] [int] NULL,
	[image_height] [int] NULL,
	[target_schema] [varchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[target_table] [varchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[target_id] [uniqueidentifier] NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [pk_vision_insp] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[vision_inspections]') AND name = N'ix_vi_date')
CREATE NONCLUSTERED INDEX [ix_vi_date] ON [quality].[vision_inspections]
(
	[inspected_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[vision_inspections]') AND name = N'ix_vi_die')
CREATE NONCLUSTERED INDEX [ix_vi_die] ON [quality].[vision_inspections]
(
	[die_id] ASC
)
WHERE ([die_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[vision_inspections]') AND name = N'ix_vi_instance')
CREATE NONCLUSTERED INDEX [ix_vi_instance] ON [quality].[vision_inspections]
(
	[component_instance_id] ASC
)
WHERE ([component_instance_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[vision_inspections]') AND name = N'ix_vi_result')
CREATE NONCLUSTERED INDEX [ix_vi_result] ON [quality].[vision_inspections]
(
	[result] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[vision_inspections]') AND name = N'IX_vision_inspections_company_id')
CREATE NONCLUSTERED INDEX [IX_vision_inspections_company_id] ON [quality].[vision_inspections]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[vision_inspections]') AND name = N'IX_vision_inspections_component_def_id')
CREATE NONCLUSTERED INDEX [IX_vision_inspections_component_def_id] ON [quality].[vision_inspections]
(
	[component_def_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[vision_inspections]') AND name = N'IX_vision_inspections_inspected_by')
CREATE NONCLUSTERED INDEX [IX_vision_inspections_inspected_by] ON [quality].[vision_inspections]
(
	[inspected_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[vision_inspections]') AND name = N'IX_vision_inspections_reviewed_by')
CREATE NONCLUSTERED INDEX [IX_vision_inspections_reviewed_by] ON [quality].[vision_inspections]
(
	[reviewed_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[vision_inspections]') AND name = N'IX_vision_inspections_station_id')
CREATE NONCLUSTERED INDEX [IX_vision_inspections_station_id] ON [quality].[vision_inspections]
(
	[station_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[vision_inspections]') AND name = N'IX_vision_inspections_work_order_id')
CREATE NONCLUSTERED INDEX [IX_vision_inspections_work_order_id] ON [quality].[vision_inspections]
(
	[work_order_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__vision_inspe__id__5BC376B8]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vision_inspections] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__vision_in__resul__5CB79AF1]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vision_inspections] ADD  DEFAULT ('pendiente') FOR [result]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__vision_in__inspe__5DABBF2A]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vision_inspections] ADD  DEFAULT (sysdatetime()) FOR [inspected_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__vision_in__creat__5E9FE363]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vision_inspections] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__vision_in__is_ac__5F94079C]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vision_inspections] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__vision_in__defec__2B6BEECE]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vision_inspections] ADD  DEFAULT ((0)) FOR [defects_found]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__vision_in__modif__08595369]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vision_inspections] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__vision_in__is_de__08A502DA]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vision_inspections] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_vision_inspections_company]') AND parent_object_id = OBJECT_ID(N'[quality].[vision_inspections]'))
ALTER TABLE [quality].[vision_inspections]  WITH CHECK ADD  CONSTRAINT [FK_quality_vision_inspections_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_vision_inspections_company]') AND parent_object_id = OBJECT_ID(N'[quality].[vision_inspections]'))
ALTER TABLE [quality].[vision_inspections] CHECK CONSTRAINT [FK_quality_vision_inspections_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_vi_def]') AND parent_object_id = OBJECT_ID(N'[quality].[vision_inspections]'))
ALTER TABLE [quality].[vision_inspections]  WITH CHECK ADD  CONSTRAINT [fk_vi_def] FOREIGN KEY([component_def_id])
REFERENCES [engineering].[die_components] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_vi_def]') AND parent_object_id = OBJECT_ID(N'[quality].[vision_inspections]'))
ALTER TABLE [quality].[vision_inspections] CHECK CONSTRAINT [fk_vi_def]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_vi_die]') AND parent_object_id = OBJECT_ID(N'[quality].[vision_inspections]'))
ALTER TABLE [quality].[vision_inspections]  WITH CHECK ADD  CONSTRAINT [fk_vi_die] FOREIGN KEY([die_id])
REFERENCES [engineering].[dies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_vi_die]') AND parent_object_id = OBJECT_ID(N'[quality].[vision_inspections]'))
ALTER TABLE [quality].[vision_inspections] CHECK CONSTRAINT [fk_vi_die]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_vi_inspector]') AND parent_object_id = OBJECT_ID(N'[quality].[vision_inspections]'))
ALTER TABLE [quality].[vision_inspections]  WITH CHECK ADD  CONSTRAINT [fk_vi_inspector] FOREIGN KEY([inspected_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_vi_inspector]') AND parent_object_id = OBJECT_ID(N'[quality].[vision_inspections]'))
ALTER TABLE [quality].[vision_inspections] CHECK CONSTRAINT [fk_vi_inspector]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_vi_instance]') AND parent_object_id = OBJECT_ID(N'[quality].[vision_inspections]'))
ALTER TABLE [quality].[vision_inspections]  WITH CHECK ADD  CONSTRAINT [fk_vi_instance] FOREIGN KEY([component_instance_id])
REFERENCES [engineering].[component_instances] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_vi_instance]') AND parent_object_id = OBJECT_ID(N'[quality].[vision_inspections]'))
ALTER TABLE [quality].[vision_inspections] CHECK CONSTRAINT [fk_vi_instance]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_vi_reviewer]') AND parent_object_id = OBJECT_ID(N'[quality].[vision_inspections]'))
ALTER TABLE [quality].[vision_inspections]  WITH CHECK ADD  CONSTRAINT [fk_vi_reviewer] FOREIGN KEY([reviewed_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_vi_reviewer]') AND parent_object_id = OBJECT_ID(N'[quality].[vision_inspections]'))
ALTER TABLE [quality].[vision_inspections] CHECK CONSTRAINT [fk_vi_reviewer]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_vi_station]') AND parent_object_id = OBJECT_ID(N'[quality].[vision_inspections]'))
ALTER TABLE [quality].[vision_inspections]  WITH CHECK ADD  CONSTRAINT [fk_vi_station] FOREIGN KEY([station_id])
REFERENCES [quality].[vision_stations] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_vi_station]') AND parent_object_id = OBJECT_ID(N'[quality].[vision_inspections]'))
ALTER TABLE [quality].[vision_inspections] CHECK CONSTRAINT [fk_vi_station]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_vi_wo]') AND parent_object_id = OBJECT_ID(N'[quality].[vision_inspections]'))
ALTER TABLE [quality].[vision_inspections]  WITH CHECK ADD  CONSTRAINT [fk_vi_wo] FOREIGN KEY([work_order_id])
REFERENCES [maintenance].[work_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_vi_wo]') AND parent_object_id = OBJECT_ID(N'[quality].[vision_inspections]'))
ALTER TABLE [quality].[vision_inspections] CHECK CONSTRAINT [fk_vi_wo]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CHK_quality_vision_inspections_total_points_checked_nn]') AND parent_object_id = OBJECT_ID(N'[quality].[vision_inspections]'))
ALTER TABLE [quality].[vision_inspections]  WITH CHECK ADD  CONSTRAINT [CHK_quality_vision_inspections_total_points_checked_nn] CHECK  (([total_points_checked]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CHK_quality_vision_inspections_total_points_checked_nn]') AND parent_object_id = OBJECT_ID(N'[quality].[vision_inspections]'))
ALTER TABLE [quality].[vision_inspections] CHECK CONSTRAINT [CHK_quality_vision_inspections_total_points_checked_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_vi_disposition]') AND parent_object_id = OBJECT_ID(N'[quality].[vision_inspections]'))
ALTER TABLE [quality].[vision_inspections]  WITH CHECK ADD  CONSTRAINT [ck_vi_disposition] CHECK  (([disposition] IS NULL OR ([disposition]='medir_manual' OR [disposition]='consultar_ingenieria' OR [disposition]='retrabajar' OR [disposition]='rechazar' OR [disposition]='aceptar')))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_vi_disposition]') AND parent_object_id = OBJECT_ID(N'[quality].[vision_inspections]'))
ALTER TABLE [quality].[vision_inspections] CHECK CONSTRAINT [ck_vi_disposition]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_vi_result]') AND parent_object_id = OBJECT_ID(N'[quality].[vision_inspections]'))
ALTER TABLE [quality].[vision_inspections]  WITH CHECK ADD  CONSTRAINT [ck_vi_result] CHECK  (([result]='condicional' OR [result]='rechazado' OR [result]='aprobado' OR [result]='pendiente'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_vi_result]') AND parent_object_id = OBJECT_ID(N'[quality].[vision_inspections]'))
ALTER TABLE [quality].[vision_inspections] CHECK CONSTRAINT [ck_vi_result]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_vision_inspections_confidence_pct_pct]') AND parent_object_id = OBJECT_ID(N'[quality].[vision_inspections]'))
ALTER TABLE [quality].[vision_inspections]  WITH CHECK ADD  CONSTRAINT [CK_vision_inspections_confidence_pct_pct] CHECK  (([confidence_pct] IS NULL OR [confidence_pct]>=(0) AND [confidence_pct]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_vision_inspections_confidence_pct_pct]') AND parent_object_id = OBJECT_ID(N'[quality].[vision_inspections]'))
ALTER TABLE [quality].[vision_inspections] CHECK CONSTRAINT [CK_vision_inspections_confidence_pct_pct]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_vision_inspections_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_vision_inspections_audit] ON [quality].[vision_inspections]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''vision_inspections'', @id, @op, SYSTEM_USER, N''quality'')
        END' 
GO
ALTER TABLE [quality].[vision_inspections] ENABLE TRIGGER [tr_vision_inspections_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_vision_inspections_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_vision_inspections_modified_at] ON [quality].[vision_inspections] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[vision_inspections] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [quality].[vision_inspections] ENABLE TRIGGER [TR_vision_inspections_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_vision_inspections]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_vision_inspections] ON [quality].[vision_inspections]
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
                    ''quality.vision_inspections'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[vision_inspections] ENABLE TRIGGER [trg_audit_quality_vision_inspections]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[vision_measurement_points]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[vision_measurement_points](
	[id] [uniqueidentifier] NOT NULL,
	[inspection_id] [uniqueidentifier] NOT NULL,
	[point_number] [int] NOT NULL,
	[point_name] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[characteristic_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[nominal_value] [decimal](15, 6) NOT NULL,
	[upper_tolerance] [decimal](15, 6) NOT NULL,
	[lower_tolerance] [decimal](15, 6) NOT NULL,
	[measured_value] [decimal](15, 6) NOT NULL,
	[deviation]  AS ([measured_value]-[nominal_value]) PERSISTED,
	[is_in_tolerance]  AS (case when [measured_value]>=[lower_tolerance] AND [measured_value]<=[upper_tolerance] then (1) else (0) end) PERSISTED NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [pk_vmp] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_vmp_point] UNIQUE NONCLUSTERED 
(
	[inspection_id] ASC,
	[point_number] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[quality].[vision_measurement_points]') AND name = N'ix_vmp_inspection')
CREATE NONCLUSTERED INDEX [ix_vmp_inspection] ON [quality].[vision_measurement_points]
(
	[inspection_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__vision_measu__id__6CEE02BA]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vision_measurement_points] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__vision_me__creat__7BB1EEB4]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vision_measurement_points] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__vision_me__modif__3BD8F76F]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vision_measurement_points] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__vision_me__is_de__09992713]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vision_measurement_points] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_vmp_inspection]') AND parent_object_id = OBJECT_ID(N'[quality].[vision_measurement_points]'))
ALTER TABLE [quality].[vision_measurement_points]  WITH CHECK ADD  CONSTRAINT [fk_vmp_inspection] FOREIGN KEY([inspection_id])
REFERENCES [quality].[vision_inspections] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[fk_vmp_inspection]') AND parent_object_id = OBJECT_ID(N'[quality].[vision_measurement_points]'))
ALTER TABLE [quality].[vision_measurement_points] CHECK CONSTRAINT [fk_vmp_inspection]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_vision_measurement_points_point_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[quality].[vision_measurement_points]'))
ALTER TABLE [quality].[vision_measurement_points]  WITH CHECK ADD  CONSTRAINT [CK_vision_measurement_points_point_number_nonneg] CHECK  (([point_number] IS NULL OR [point_number]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[CK_vision_measurement_points_point_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[quality].[vision_measurement_points]'))
ALTER TABLE [quality].[vision_measurement_points] CHECK CONSTRAINT [CK_vision_measurement_points_point_number_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_vmp_type]') AND parent_object_id = OBJECT_ID(N'[quality].[vision_measurement_points]'))
ALTER TABLE [quality].[vision_measurement_points]  WITH CHECK ADD  CONSTRAINT [ck_vmp_type] CHECK  (([characteristic_type]='otro' OR [characteristic_type]='planitud' OR [characteristic_type]='radio' OR [characteristic_type]='angulo' OR [characteristic_type]='diametro' OR [characteristic_type]='espesor' OR [characteristic_type]='ancho' OR [characteristic_type]='longitud'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[quality].[ck_vmp_type]') AND parent_object_id = OBJECT_ID(N'[quality].[vision_measurement_points]'))
ALTER TABLE [quality].[vision_measurement_points] CHECK CONSTRAINT [ck_vmp_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_vision_measurement_points_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_vision_measurement_points_audit] ON [quality].[vision_measurement_points]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''vision_measurement_points'', @id, @op, SYSTEM_USER, N''quality'')
        END' 
GO
ALTER TABLE [quality].[vision_measurement_points] ENABLE TRIGGER [tr_vision_measurement_points_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_vision_measurement_points_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_vision_measurement_points_modified_at] ON [quality].[vision_measurement_points] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[vision_measurement_points] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [quality].[vision_measurement_points] ENABLE TRIGGER [TR_vision_measurement_points_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_vision_measurement_points]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_vision_measurement_points] ON [quality].[vision_measurement_points]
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
                    ''quality.vision_measurement_points'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[vision_measurement_points] ENABLE TRIGGER [trg_audit_quality_vision_measurement_points]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[vision_stations]') AND type in (N'U'))
BEGIN
CREATE TABLE [quality].[vision_stations](
	[id] [uniqueidentifier] NOT NULL,
	[station_code] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[station_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[location] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[camera_model] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[resolution_px] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[calibration_date] [date] NULL,
	[calibration_due_date] [date] NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [pk_vision_stations] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_vs_code] UNIQUE NONCLUSTERED 
(
	[company_id] ASC,
	[station_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__vision_stati__id__560A9D62]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vision_stations] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__vision_st__is_ac__56FEC19B]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vision_stations] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__vision_st__creat__57F2E5D4]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vision_stations] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__vision_st__modif__6DA55D2D]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vision_stations] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[quality].[DF__vision_st__is_de__0A8D4B4C]') AND type = 'D')
BEGIN
ALTER TABLE [quality].[vision_stations] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_vision_stations_company]') AND parent_object_id = OBJECT_ID(N'[quality].[vision_stations]'))
ALTER TABLE [quality].[vision_stations]  WITH CHECK ADD  CONSTRAINT [FK_quality_vision_stations_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[quality].[FK_quality_vision_stations_company]') AND parent_object_id = OBJECT_ID(N'[quality].[vision_stations]'))
ALTER TABLE [quality].[vision_stations] CHECK CONSTRAINT [FK_quality_vision_stations_company]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[tr_vision_stations_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[tr_vision_stations_audit] ON [quality].[vision_stations]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''vision_stations'', @id, @op, SYSTEM_USER, N''quality'')
        END' 
GO
ALTER TABLE [quality].[vision_stations] ENABLE TRIGGER [tr_vision_stations_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[TR_vision_stations_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [quality].[TR_vision_stations_modified_at] ON [quality].[vision_stations] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [quality].[vision_stations] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [quality].[vision_stations] ENABLE TRIGGER [TR_vision_stations_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[quality].[trg_audit_quality_vision_stations]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_quality_vision_stations] ON [quality].[vision_stations]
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
                    ''quality.vision_stations'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [quality].[vision_stations] ENABLE TRIGGER [trg_audit_quality_vision_stations]
GO

-- ##### VISTAS (33) — IF NOT EXISTS #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[quality].[eight_d_reports]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW [quality].[eight_d_reports] AS
SELECT
    report_id           AS id,
    report_code,
    title,
    CASE WHEN d8_closed_at IS NOT NULL THEN ''closed'' ELSE ''open'' END AS status,
    d0_date             AS created_at,
    d8_closed_at,
    d8_closed_by,
    company_id,
    CAST(1 AS BIT) AS is_active     -- problem_reports_8d no soft-delete
FROM quality.problem_reports_8d;

' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[quality].[nonconformity_reports]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW [quality].[nonconformity_reports] AS
SELECT
    id,
    severity,
    status,
    created_at,
    company_id,
    description,
    CAST(1 AS BIT) AS is_active     -- die_quality_incidents no soft-delete
FROM quality.die_quality_incidents;

' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[quality].[v_8d_dashboard]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW quality.v_8d_dashboard AS
SELECT
    r.report_id,
    r.report_code,
    r.title,
    r.priority,
    r.source,
    r.current_step,
    CASE r.current_step
        WHEN 0 THEN ''D0-Awareness''
        WHEN 1 THEN ''D1-Team''
        WHEN 2 THEN ''D2-Problem''
        WHEN 3 THEN ''D3-Containment''
        WHEN 4 THEN ''D4-Root Cause''
        WHEN 5 THEN ''D5-Corrective''
        WHEN 6 THEN ''D6-Validation''
        WHEN 7 THEN ''D7-Prevention''
        WHEN 8 THEN ''D8-Closed''
    END AS step_name,
    r.company_id,
    r.created_at,
    r.d8_closed_at,
    DATEDIFF(DAY, r.created_at, ISNULL(r.d8_closed_at, GETUTCDATE())) AS days_open,
    r.d1_team_leader_id
FROM quality.problem_reports_8d r;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[quality].[v_amfe_risk_matrix]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW quality.v_amfe_risk_matrix AS
SELECT
    ad.amfe_code, ad.title AS amfe_title, ad.amfe_type,
    al.line_number, al.process_step,
    al.potential_failure_mode, al.potential_effect, al.potential_cause,
    al.severity, al.occurrence, al.detection, al.rpn,
    al.new_severity, al.new_occurrence, al.new_detection, al.new_rpn,
    al.recommended_action, al.action_status,
    d.die_number, p.internal_code AS product_code,
    CONCAT(r.first_name, '' '', r.last_name) AS accion_responsable,
    CASE
        WHEN al.rpn >= 200 THEN ''critico''
        WHEN al.rpn >= 100 THEN ''alto''
        WHEN al.rpn >= 50 THEN ''medio''
        ELSE ''bajo''
    END AS risk_level
FROM quality.amfe_lines al
JOIN quality.amfe_documents ad ON ad.id = al.amfe_id
LEFT JOIN engineering.dies d ON d.id = ad.die_id
LEFT JOIN engineering.products p ON p.id = ad.product_id
LEFT JOIN box00_adn.staff r ON r.id = al.action_responsible_id
WHERE al.is_active = 1 AND ad.is_active = 1;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[quality].[v_automotive_readiness]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW quality.v_automotive_readiness AS
SELECT
  ''PPAP'' as area,
  (SELECT COUNT(*) FROM quality.ppap_submissions WHERE status=''approved'' AND is_active=1) as completed,
  (SELECT COUNT(*) FROM quality.ppap_submissions WHERE status IN (''in_preparation'',''submitted'') AND is_active=1) as in_progress,
  (SELECT COUNT(*) FROM quality.ppap_submissions WHERE status=''rejected'' AND is_active=1) as issues
UNION ALL SELECT
  ''MSA'',
  (SELECT COUNT(*) FROM quality.msa_studies WHERE verdict=''acceptable'' AND is_active=1),
  (SELECT COUNT(*) FROM quality.msa_studies WHERE verdict=''pending'' AND is_active=1),
  (SELECT COUNT(*) FROM quality.msa_studies WHERE verdict=''unacceptable'' AND is_active=1)
UNION ALL SELECT
  ''Capability'',
  (SELECT COUNT(*) FROM quality.capability_studies WHERE verdict=''capable'' AND is_active=1),
  (SELECT COUNT(*) FROM quality.capability_studies WHERE verdict=''pending'' AND is_active=1),
  (SELECT COUNT(*) FROM quality.capability_studies WHERE verdict=''not_capable'' AND is_active=1);
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[quality].[v_calibration_status]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW [quality].[v_calibration_status] AS
SELECT
    i.id                            AS instrument_id,
    i.instrument_code,
    i.description,
    i.instrument_type,
    i.manufacturer,
    i.model,
    i.serial_number,
    i.calibration_status            AS current_status,
    i.calibration_interval_days,
    i.company_id,
    i.is_demo_data,
    -- ÃƒÅ¡ltimo record si existe
    latest.calibration_date         AS last_calibration_date,
    latest.next_calibration_due,
    latest.certificate_number,
    latest.calibration_lab_name,
    latest.result                   AS last_result,
    latest.msa_gage_rr_pct,
    latest.msa_verdict,
    latest.certificate_scan_path,
    -- Verdict ISO 17025
    CASE
        WHEN latest.id IS NULL THEN ''NEVER_CALIBRATED''
        WHEN latest.next_calibration_due IS NULL THEN ''INTERVAL_UNDEFINED''
        WHEN latest.next_calibration_due < CAST(GETDATE() AS DATE) THEN ''OVERDUE''
        WHEN DATEDIFF(DAY, GETDATE(), latest.next_calibration_due) <= 7 THEN ''DUE_7D''
        WHEN DATEDIFF(DAY, GETDATE(), latest.next_calibration_due) <= 30 THEN ''DUE_30D''
        ELSE ''OK''
    END                             AS iso17025_status,
    DATEDIFF(DAY, GETDATE(), latest.next_calibration_due) AS days_to_due
FROM maintenance.calibration_instruments i
OUTER APPLY (
    SELECT TOP 1 *
    FROM quality.calibration_records r
    WHERE r.instrument_id = i.id AND r.is_active = 1
    ORDER BY r.calibration_date DESC
) latest
WHERE i.is_active = 1;

' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[quality].[v_capa_status]'))
EXEC dbo.sp_executesql @statement = N'
/* ---------------------------------------------------------------------------
   [10] quality.v_capa_status â€” add company_id to grain so handler RLS works
   Original aggregates preserved; company_id added to SELECT + GROUP BY.
   --------------------------------------------------------------------------- */
CREATE   VIEW quality.v_capa_status AS
SELECT
    company_id,                                     -- ADDED (RLS key)
    capa_type,
    status,
    COUNT(*) AS total,
    SUM(CASE WHEN target_date < CAST(GETUTCDATE() AS DATE) AND status NOT IN (''CLOSED'',''CANCELLED'',''VERIFIED'') THEN 1 ELSE 0 END) AS overdue,
    AVG(DATEDIFF(DAY, created_at, ISNULL(completed_date, GETUTCDATE()))) AS avg_days_to_complete,
    SUM(CASE WHEN is_effective = 1 THEN 1 ELSE 0 END) AS effective_count,
    SUM(CASE WHEN is_effective = 0 THEN 1 ELSE 0 END) AS not_effective_count
FROM quality.corrective_actions
GROUP BY company_id, capa_type, status;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[quality].[v_cascade_progress]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW quality.v_cascade_progress AS
SELECT
    dc.chain_root_id,
    root.document_code AS root_code,
    root.document_type AS root_type,
    root.title AS root_title,
    root.wo_id,
    root.of_id,
    root.die_id,
    COUNT(*) AS total_documents,
    SUM(CASE WHEN dc.status IN (''aprobado'',''cerrado'') THEN 1 ELSE 0 END) AS completed_documents,
    SUM(CASE WHEN dc.status = ''activo'' THEN 1 ELSE 0 END) AS active_documents,
    SUM(CASE WHEN dc.status = ''borrador'' THEN 1 ELSE 0 END) AS draft_documents,
    SUM(CASE WHEN dtd.is_gate = 1 AND dc.status NOT IN (''aprobado'',''cerrado'') THEN 1 ELSE 0 END) AS pending_gates,
    SUM(CASE WHEN dtd.generates_word = 1 THEN 1 ELSE 0 END) AS word_documents,
    CAST(
        CASE WHEN COUNT(*) > 0
        THEN (100.0 * SUM(CASE WHEN dc.status IN (''aprobado'',''cerrado'') THEN 1 ELSE 0 END)) / COUNT(*)
        ELSE 0 END
    AS DECIMAL(5,1)) AS progress_pct,
    MIN(dc.created_at) AS cascade_started_at,
    MAX(dc.modified_at) AS last_activity_at
FROM quality.document_chain dc
INNER JOIN quality.document_chain root ON root.id = dc.chain_root_id
LEFT JOIN quality.document_type_definitions dtd ON dtd.document_type = dc.document_type
WHERE dc.is_active = 1 AND root.is_active = 1
GROUP BY dc.chain_root_id, root.document_code, root.document_type, root.title,
         root.wo_id, root.of_id, root.die_id;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[quality].[v_control_plan_summary_cascade]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW quality.v_control_plan_summary_cascade AS
SELECT
    cp.id AS plan_id,
    cp.plan_code,
    cp.title AS plan_title,
    cp.revision,
    cp.status,
    cp.initial_series_count,
    cp.requires_supervisor_approval,
    cp.approved_at,
    cp.created_at,
    p.name AS product_name,
    d.die_number AS die_code,
    CONCAT(approver.first_name, '' '', approver.last_name) AS approved_by_name
FROM quality.control_plans cp
LEFT JOIN engineering.products p ON p.id = cp.product_id
LEFT JOIN engineering.dies d ON d.id = cp.die_id
LEFT JOIN box00_adn.staff approver ON approver.id = cp.approved_by
WHERE cp.is_active = 1;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[quality].[v_cost_of_quality_summary]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW quality.v_cost_of_quality_summary AS
WITH nc_costs AS (
    SELECT
        nc.company_id,
        YEAR(nc.detected_date) AS yr,
        MONTH(nc.detected_date) AS mo,
        COUNT(*) AS nc_count,
        SUM(ISNULL(nc.total_cost_eur, 0)) AS nc_cost_eur,
        SUM(ISNULL(nc.scrap_cost_eur, 0)) AS scrap_cost_eur,
        SUM(ISNULL(nc.rework_cost_eur, 0)) AS rework_cost_eur
    FROM quality.non_conformances nc
    WHERE nc.is_active = 1
    GROUP BY nc.company_id, YEAR(nc.detected_date), MONTH(nc.detected_date)
),
inspection_costs AS (
    SELECT
        ii.company_id,
        YEAR(ii.inspected_at) AS yr,
        MONTH(ii.inspected_at) AS mo,
        COUNT(*) AS inspection_count,
        SUM(CASE WHEN ii.result = ''REJECTED'' THEN 1 ELSE 0 END) AS rejected_count
    FROM quality.incoming_inspections ii
    WHERE ii.is_active = 1
    GROUP BY ii.company_id, YEAR(ii.inspected_at), MONTH(ii.inspected_at)
),
claim_costs AS (
    SELECT
        cc.company_id,
        YEAR(cc.claim_date) AS yr,
        MONTH(cc.claim_date) AS mo,
        COUNT(*) AS claim_count,
        SUM(ISNULL(cc.financial_impact_eur, 0)) AS claim_cost_eur
    FROM quality.customer_claims cc
    WHERE cc.is_active = 1
    GROUP BY cc.company_id, YEAR(cc.claim_date), MONTH(cc.claim_date)
)
SELECT
    COALESCE(n.company_id, i.company_id, c.company_id) AS company_id,
    COALESCE(n.yr, i.yr, c.yr) AS [year],
    COALESCE(n.mo, i.mo, c.mo) AS [month],
    ISNULL(n.nc_count, 0) AS non_conformance_count,
    ISNULL(n.nc_cost_eur, 0) AS non_conformance_cost_eur,
    ISNULL(n.scrap_cost_eur, 0) AS scrap_cost_eur,
    ISNULL(n.rework_cost_eur, 0) AS rework_cost_eur,
    ISNULL(i.inspection_count, 0) AS inspection_count,
    ISNULL(i.rejected_count, 0) AS inspection_rejected_count,
    ISNULL(c.claim_count, 0) AS customer_claim_count,
    ISNULL(c.claim_cost_eur, 0) AS customer_claim_cost_eur,
    (ISNULL(n.nc_cost_eur, 0) + ISNULL(c.claim_cost_eur, 0)) AS total_failure_cost_eur
FROM nc_costs n
FULL OUTER JOIN inspection_costs i ON n.company_id = i.company_id AND n.yr = i.yr AND n.mo = i.mo
FULL OUTER JOIN claim_costs c ON COALESCE(n.company_id, i.company_id) = c.company_id
    AND COALESCE(n.yr, i.yr) = c.yr AND COALESCE(n.mo, i.mo) = c.mo;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[quality].[v_die_quality_open]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW quality.v_die_quality_open AS
SELECT
    dqi.id,
    dqi.incident_code,
    dqi.incident_type,
    dqi.severity,
    dqi.description,
    dqi.detection_point,
    dqi.production_stopped,
    dqi.parts_affected,
    dqi.parts_scrapped,
    dqi.financial_impact_eur,
    dqi.root_cause_category,
    dqi.status,
    d.die_number,
    dqi.created_at,
    DATEDIFF(DAY, dqi.created_at, GETUTCDATE()) AS days_open
FROM quality.die_quality_incidents dqi
JOIN engineering.dies d ON dqi.die_id = d.id
WHERE dqi.status NOT IN (''closed'');
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[quality].[v_dimensional_reports_summary]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW quality.v_dimensional_reports_summary AS
SELECT
    dr.id AS report_id, dr.report_number, dr.smart_code, dr.position_code,
    dr.die_number, dr.batch_number,
    COALESCE(dr.report_date, dr.inspection_date) AS report_date,
    COALESCE(dr.result, dr.overall_result) AS result,
    dr.total_measurements, dr.measurements_ok, dr.measurements_nok,
    CASE WHEN dr.total_measurements > 0
        THEN CAST(dr.measurements_ok * 100.0 / dr.total_measurements AS DECIMAL(5,1))
        ELSE 0 END AS pass_rate_pct,
    s.first_name + '' '' + s.last_name AS inspector_name,
    m.name AS cmm_name,
    d.die_number AS die_ref,
    ci.barcode_id AS instance_barcode,
    dc.position_code AS comp_position,
    dr.source_format, dr.created_at
FROM quality.dimensional_reports dr
LEFT JOIN box00_adn.staff s ON s.id = dr.inspector_id
LEFT JOIN master.machines m ON m.id = dr.machine_cmm_id
LEFT JOIN engineering.dies d ON d.id = dr.die_id
LEFT JOIN engineering.component_instances ci ON ci.id = dr.component_instance_id
LEFT JOIN engineering.die_components dc ON dc.id = dr.component_def_id
WHERE dr.is_active = 1;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[quality].[v_document_traceability]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW quality.v_document_traceability AS
WITH chain_cte AS (
    -- Anchor: each document is itself
    SELECT
        dc.id AS doc_id,
        dc.document_code AS doc_code,
        dc.document_type AS doc_type,
        dc.title AS doc_title,
        dc.status AS doc_status,
        dc.parent_id,
        dc.chain_root_id,
        dc.chain_level AS doc_level,
        CAST(dc.document_code AS NVARCHAR(4000)) AS full_path,
        dc.id AS origin_doc_id
    FROM quality.document_chain dc
    WHERE dc.is_active = 1

    UNION ALL

    -- Walk up to parent
    SELECT
        p.id,
        p.document_code,
        p.document_type,
        p.title,
        p.status,
        p.parent_id,
        p.chain_root_id,
        p.chain_level,
        CAST(p.document_code + N'' > '' + c.full_path AS NVARCHAR(4000)),
        c.origin_doc_id
    FROM quality.document_chain p
    INNER JOIN chain_cte c ON c.parent_id = p.id
    WHERE p.is_active = 1
)
SELECT
    cte.origin_doc_id,
    cte.doc_id,
    cte.doc_code,
    cte.doc_type,
    cte.doc_title,
    cte.doc_status,
    cte.doc_level,
    cte.full_path,
    cte.chain_root_id,
    root_doc.document_code AS root_code,
    root_doc.title AS root_title,
    par_doc.document_code AS parent_code,
    par_doc.title AS parent_title
FROM chain_cte cte
LEFT JOIN quality.document_chain root_doc ON root_doc.id = cte.chain_root_id
LEFT JOIN quality.document_chain par_doc ON par_doc.id = cte.parent_id;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[quality].[v_fmea_risk_summary]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW quality.v_fmea_risk_summary AS
SELECT
    h.fmea_id,
    h.fmea_code,
    h.title,
    h.fmea_type,
    h.status,
    COUNT(i.item_id) AS total_items,
    SUM(CASE WHEN i.ap_level = ''H'' THEN 1 ELSE 0 END) AS high_priority,
    SUM(CASE WHEN i.ap_level = ''M'' THEN 1 ELSE 0 END) AS medium_priority,
    SUM(CASE WHEN i.ap_level = ''L'' THEN 1 ELSE 0 END) AS low_priority,
    AVG(CAST(i.rpn AS DECIMAL(10,2))) AS avg_rpn,
    MAX(i.rpn) AS max_rpn,
    SUM(CASE WHEN i.action_completed_at IS NOT NULL THEN 1 ELSE 0 END) AS actions_completed,
    SUM(CASE WHEN i.recommended_action IS NOT NULL AND i.action_completed_at IS NULL THEN 1 ELSE 0 END) AS actions_pending
FROM quality.fmea_headers h
LEFT JOIN quality.fmea_items i ON h.fmea_id = i.fmea_id
GROUP BY h.fmea_id, h.fmea_code, h.title, h.fmea_type, h.status;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[quality].[v_full_traceability]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW quality.v_full_traceability AS
SELECT
    co.order_code       AS pedido,
    co.customer_id,
    co.id               AS order_id,
    mo.of_number,
    mo.id               AS of_id,
    mo.status           AS of_status,
    po.id               AS production_order_id,
    po.po_number,
    po.quantity_ordered,
    po.quantity_good,
    po.quantity_scrap,
    pr.id               AS run_id,
    pr.strokes          AS total_strokes,
    pr.pieces_good      AS good_pieces,
    pr.pieces_scrap     AS bad_pieces,
    cm.id               AS measurement_id,
    cm.measured_value,
    cm.result           AS measurement_result,
    nc.nc_code,
    nc.severity         AS nc_severity,
    nc.cost_total_eur   AS nc_cost,
    dn.delivery_code    AS albaran,
    inv.invoice_code    AS factura
FROM commercial.client_orders co
LEFT JOIN maintenance.manufacturing_orders mo ON mo.id = co.of_id
LEFT JOIN production.production_orders po ON po.commercial_order_id = co.id
LEFT JOIN production.production_runs pr ON pr.production_order_id = po.id
LEFT JOIN quality.control_measurements cm ON cm.of_id = mo.id
LEFT JOIN quality.non_conformities nc ON nc.source_of_id = mo.id
LEFT JOIN commercial.delivery_notes dn ON dn.order_id = co.id
LEFT JOIN commercial.invoices inv ON inv.order_id = co.id
WHERE co.is_active = 1
    ' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[quality].[v_homologation_summary]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW quality.v_homologation_summary AS
SELECT
    hc.id,
    hc.die_id,
    hc.product_id,
    hc.company_id,
    hc.checklist_type,
    hc.status,
    hc.overall_result,
    hc.created_at,
    hc.approved_at,
    d.die_number AS die_code,
    d.notes AS die_description,
    (creator.first_name + '' '' + creator.last_name) AS created_by_name,
    (approver.first_name + '' '' + approver.last_name) AS approved_by_name,
    COUNT(hi.id) AS total_items,
    SUM(CASE WHEN hi.result = ''aprobado'' THEN 1 ELSE 0 END) AS items_aprobados,
    SUM(CASE WHEN hi.result = ''rechazado'' THEN 1 ELSE 0 END) AS items_rechazados,
    SUM(CASE WHEN hi.result = ''condicional'' THEN 1 ELSE 0 END) AS items_condicionales,
    SUM(CASE WHEN hi.result = ''pendiente'' THEN 1 ELSE 0 END) AS items_pendientes,
    SUM(CASE WHEN hi.result = ''no_aplica'' THEN 1 ELSE 0 END) AS items_no_aplica,
    CASE
        WHEN COUNT(hi.id) = 0 THEN 0.0
        ELSE CAST(SUM(CASE WHEN hi.result IN (''aprobado'', ''no_aplica'') THEN 1 ELSE 0 END) AS DECIMAL(18,6))
             / COUNT(hi.id) * 100
    END AS completion_pct
FROM quality.homologation_checklists hc
LEFT JOIN quality.homologation_items hi ON hi.checklist_id = hc.id AND hi.is_active = 1
LEFT JOIN engineering.dies d ON d.id = hc.die_id
LEFT JOIN box00_adn.staff creator ON creator.id = hc.created_by
LEFT JOIN box00_adn.staff approver ON approver.id = hc.approved_by
WHERE hc.is_active = 1
GROUP BY
    hc.id, hc.die_id, hc.product_id, hc.company_id, hc.checklist_type,
    hc.status, hc.overall_result, hc.created_at, hc.approved_at,
    d.die_number, d.notes,
    creator.first_name, creator.last_name,
    approver.first_name, approver.last_name
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[quality].[v_incoming_monthly_summary]'))
EXEC dbo.sp_executesql @statement = N'
-- 5) Vista resumen mensual
CREATE   VIEW quality.v_incoming_monthly_summary AS
SELECT
    YEAR(inspected_at) AS yr,
    MONTH(inspected_at) AS mo,
    COUNT(*) AS total_inspections,
    SUM(CASE WHEN result = ''aceptado'' THEN 1 ELSE 0 END) AS accepted,
    SUM(CASE WHEN result = ''rechazado'' THEN 1 ELSE 0 END) AS rejected,
    SUM(CASE WHEN result = ''condicional'' THEN 1 ELSE 0 END) AS conditional,
    SUM(ISNULL(quantity_received, 0)) AS total_qty_received,
    SUM(ISNULL(quantity_rejected, 0)) AS total_qty_rejected,
    CASE WHEN SUM(ISNULL(quantity_received, 0)) > 0
        THEN (1.0 - CAST(SUM(ISNULL(quantity_rejected, 0)) AS FLOAT) / SUM(ISNULL(quantity_received, 0))) * 100
        ELSE 100
    END AS acceptance_rate_pct
FROM quality.incoming_inspections
WHERE is_active = 1 AND inspected_at IS NOT NULL
GROUP BY YEAR(inspected_at), MONTH(inspected_at);
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[quality].[v_incoming_quality_dashboard]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW quality.v_incoming_quality_dashboard AS SELECT * FROM quality.incoming_inspections WHERE is_active = 1' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[quality].[v_nc_reactive_dashboard]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW quality.v_nc_reactive_dashboard AS
SELECT
  nc.id,
  nc.nc_code,
  nc.title,
  nc.source_type,
  nc.defect_type,
  nc.severity,
  nc.status,
  nc.quantity_affected,
  nc.quantity_quarantined,
  nc.quantity_scrapped,
  nc.quantity_reworked,
  nc.cost_total_eur,
  nc.containment_action,
  nc.containment_at,
  nc.eight_d_id,
  nc.die_id,
  nc.product_id,
  nc.machine_id,
  nc.operator_id,
  nc.customer_id,
  nc.created_at,
  nc.closed_at,
  nc.company_id,
  -- Counts for dashboard
  CASE WHEN nc.status <> ''cerrada'' THEN 1 ELSE 0 END AS is_open,
  CASE WHEN nc.severity = ''critica'' AND nc.status <> ''cerrada'' THEN 1 ELSE 0 END AS is_critical_open,
  DATEDIFF(DAY, nc.created_at, ISNULL(nc.closed_at, SYSUTCDATETIME())) AS days_open
FROM quality.non_conformities nc
WHERE nc.is_active = 1;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[quality].[v_ncr_dashboard]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW quality.v_ncr_dashboard AS
SELECT
    n.ncr_number, n.ncr_type, n.ncr_source, n.severity_level,
    n.status, n.description, n.detected_date,
    n.target_closure_date, n.actual_closure_date,
    n.scrap_cost_eur, n.rework_cost_eur, n.total_cost_eur,
    n.affected_quantity, n.total_quantity,
    d.die_number, p.internal_code AS product_code,
    c.customer_name, s.name AS supplier_name,
    CONCAT(r.first_name, '' '', r.last_name) AS responsable,
    DATEDIFF(DAY, n.detected_date, ISNULL(n.actual_closure_date, GETDATE())) AS dias_abierta,
    comp.name AS empresa
FROM quality.non_conformances n
JOIN box00_adn.companies comp ON comp.id = n.company_id
LEFT JOIN engineering.dies d ON d.id = n.die_id
LEFT JOIN engineering.products p ON p.id = n.product_id
LEFT JOIN engineering.customers c ON c.id = n.customer_id
LEFT JOIN master.suppliers s ON s.id = n.supplier_id
JOIN box00_adn.staff r ON r.id = n.responsible_id
WHERE n.is_active = 1;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[quality].[v_ppap_completeness]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW quality.v_ppap_completeness AS
SELECT
  p.id               AS ppap_id,
  p.ppap_code,
  p.product_name,
  p.customer_name,
  p.status,
  p.ppap_level,
  p.customer_response,
  COUNT(e.id)        AS total_elements,
  SUM(CASE WHEN e.is_required = 1 THEN 1 ELSE 0 END) AS required_elements,
  SUM(CASE WHEN e.status IN (''disponible'',''aprobado'') THEN 1 ELSE 0 END) AS complete_elements,
  SUM(CASE WHEN e.status IN (''disponible'',''aprobado'') AND e.is_required = 1 THEN 1 ELSE 0 END) AS required_complete,
  SUM(CASE WHEN e.status = ''no_aplica'' THEN 1 ELSE 0 END) AS na_elements,
  SUM(CASE WHEN e.source_type = ''auto'' AND e.status IN (''disponible'',''aprobado'') THEN 1 ELSE 0 END) AS auto_found,
  SUM(CASE WHEN e.status = ''pendiente'' AND e.is_required = 1 THEN 1 ELSE 0 END) AS manual_needed,
  CAST(
    CASE
      WHEN SUM(CASE WHEN e.is_required = 1 THEN 1 ELSE 0 END) - SUM(CASE WHEN e.status = ''no_aplica'' AND e.is_required = 1 THEN 1 ELSE 0 END) = 0 THEN 100.0
      ELSE 100.0 * SUM(CASE WHEN e.status IN (''disponible'',''aprobado'') AND e.is_required = 1 THEN 1 ELSE 0 END)
           / NULLIF(SUM(CASE WHEN e.is_required = 1 THEN 1 ELSE 0 END) - SUM(CASE WHEN e.status = ''no_aplica'' AND e.is_required = 1 THEN 1 ELSE 0 END), 0)
    END AS DECIMAL(5,1)
  ) AS complete_pct,
  p.created_at,
  p.modified_at
FROM quality.ppap_submissions p
LEFT JOIN quality.ppap_elements e ON e.ppap_id = p.id
WHERE p.is_active = 1
GROUP BY p.id, p.ppap_code, p.product_name, p.customer_name, p.status,
         p.ppap_level, p.customer_response, p.created_at, p.modified_at;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[quality].[v_production_run_status]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW [quality].[v_production_run_status]
AS
SELECT
    pr.id              AS run_id,
    pr.company_id,
    pr.of_id,
    pr.die_id,
    pr.machine_id,
    pr.control_plan_id,
    pr.status,
    pr.current_operator_id,
    pr.shift,
    pr.started_at,
    pr.finalized_at,
    pr.pieces_good,
    pr.pieces_reject,
    pr.is_active,
    (pr.pieces_good + pr.pieces_reject)      AS pieces_total,
    CASE WHEN (pr.pieces_good + pr.pieces_reject) > 0
         THEN CAST(pr.pieces_reject AS FLOAT) * 100.0 / (pr.pieces_good + pr.pieces_reject)
         ELSE 0 END                          AS scrap_pct,
    (SELECT COUNT(*) FROM quality.production_stops ps WHERE ps.run_id = pr.id AND ps.is_active=1) AS stops_count,
    (SELECT ISNULL(SUM(duration_minutes),0) FROM quality.production_stops ps WHERE ps.run_id = pr.id AND ps.is_active=1 AND duration_minutes IS NOT NULL) AS stops_total_minutes,
    d.die_number,
    m.name             AS machine_name,
    cp.title           AS control_plan_name
FROM quality.production_runs pr
LEFT JOIN engineering.dies d ON d.id = pr.die_id
LEFT JOIN master.machines m ON m.id = pr.machine_id
LEFT JOIN quality.control_plans cp ON cp.id = pr.control_plan_id;

' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[quality].[v_quality_cost_summary]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW quality.v_quality_cost_summary AS
SELECT
  nc.company_id,
  YEAR(nc.created_at)  AS year_num,
  MONTH(nc.created_at) AS month_num,
  nc.product_id,
  nc.customer_id,
  nc.die_id,
  COUNT(*)                       AS nc_count,
  SUM(ISNULL(nc.cost_scrap_eur, 0))   AS total_scrap_eur,
  SUM(ISNULL(nc.cost_rework_eur, 0))  AS total_rework_eur,
  SUM(ISNULL(nc.cost_sorting_eur, 0)) AS total_sorting_eur,
  SUM(nc.cost_total_eur)              AS total_cost_eur,
  SUM(ISNULL(nc.quantity_scrapped, 0)) AS total_scrapped,
  SUM(ISNULL(nc.quantity_reworked, 0)) AS total_reworked,
  SUM(ISNULL(nc.quantity_affected, 0)) AS total_affected
FROM quality.non_conformities nc
WHERE nc.is_active = 1
GROUP BY nc.company_id, YEAR(nc.created_at), MONTH(nc.created_at),
         nc.product_id, nc.customer_id, nc.die_id;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[quality].[v_quality_gates_dashboard]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW quality.v_quality_gates_dashboard
AS
SELECT
    qg.entity_type,
    qg.entity_id,
    qg.company_id,
    CASE qg.entity_type
        WHEN ''of'' THEN po.po_number
        ELSE CAST(qg.entity_id AS VARCHAR(36))
    END AS entity_reference,
    COUNT(*) AS total_gates,
    SUM(CASE WHEN qg.status = ''passed'' THEN 1 ELSE 0 END) AS gates_passed,
    SUM(CASE WHEN qg.status = ''blocked'' THEN 1 ELSE 0 END) AS gates_blocked,
    SUM(CASE WHEN qg.status = ''pending'' THEN 1 ELSE 0 END) AS gates_pending,
    SUM(CASE WHEN qg.status = ''overridden'' THEN 1 ELSE 0 END) AS gates_overridden,
    SUM(CASE WHEN qg.status = ''not_applicable'' THEN 1 ELSE 0 END) AS gates_na,
    CASE
        WHEN SUM(CASE WHEN qg.required_for_production = 1
                      AND qg.status NOT IN (''passed'',''overridden'',''not_applicable'') THEN 1 ELSE 0 END) = 0
        THEN ''GO''
        ELSE ''NO_GO''
    END AS press_clearance,
    MAX(qg.evaluated_at) AS last_evaluation
FROM quality.quality_gates qg
LEFT JOIN production.production_orders po ON po.id = qg.entity_id AND qg.entity_type = ''of''
WHERE qg.is_active = 1
GROUP BY qg.entity_type, qg.entity_id, qg.company_id,
         CASE qg.entity_type WHEN ''of'' THEN po.po_number ELSE CAST(qg.entity_id AS VARCHAR(36)) END;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[quality].[v_scrap_by_die]'))
EXEC dbo.sp_executesql @statement = N'
CREATE   VIEW quality.v_scrap_by_die AS
SELECT
    o.die_id,
    d.die_number,
    COUNT(*) AS total_shifts,
    SUM(o.total_parts_produced) AS total_parts,
    SUM(o.scrap_parts) AS total_scrap,
    CASE WHEN SUM(o.total_parts_produced) > 0
        THEN CAST(100.0 * SUM(o.scrap_parts) / SUM(o.total_parts_produced) AS DECIMAL(5,2))
        ELSE 0 END AS scrap_rate_pct,
    AVG(o.oee_pct) AS avg_oee_pct,
    MIN(o.shift_date) AS first_shift,
    MAX(o.shift_date) AS last_shift
FROM telemetry.oee_shifts o
LEFT JOIN engineering.dies d ON d.id = o.die_id
WHERE o.die_id IS NOT NULL AND o.total_parts_produced > 0
GROUP BY o.die_id, d.die_number' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[quality].[v_scrap_by_machine]'))
EXEC dbo.sp_executesql @statement = N'
CREATE   VIEW quality.v_scrap_by_machine AS
SELECT
    o.machine_id,
    m.asset_code,
    m.name AS machine_name,
    COUNT(*) AS total_shifts,
    SUM(o.total_parts_produced) AS total_parts,
    SUM(o.scrap_parts) AS total_scrap,
    CASE WHEN SUM(o.total_parts_produced) > 0
        THEN CAST(100.0 * SUM(o.scrap_parts) / SUM(o.total_parts_produced) AS DECIMAL(5,2))
        ELSE 0 END AS scrap_rate_pct,
    AVG(o.oee_pct) AS avg_oee_pct,
    MIN(o.shift_date) AS first_shift,
    MAX(o.shift_date) AS last_shift
FROM telemetry.oee_shifts o
LEFT JOIN master.machines m ON m.id = o.machine_id
WHERE o.total_parts_produced > 0
GROUP BY o.machine_id, m.asset_code, m.name' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[quality].[v_shift_report]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW [quality].[v_shift_report]
AS
SELECT
    pr.id               AS run_id,
    pr.company_id,
    pr.shift,
    pr.started_at,
    pr.finalized_at,
    pr.status,
    pr.pieces_good,
    pr.pieces_reject,
    DATEDIFF(MINUTE, pr.started_at, ISNULL(pr.finalized_at, SYSUTCDATETIME())) AS run_minutes,
    (SELECT COUNT(*) FROM quality.production_stops ps WHERE ps.run_id = pr.id AND ps.is_active=1) AS stops_count,
    (SELECT ISNULL(SUM(duration_minutes),0) FROM quality.production_stops ps WHERE ps.run_id = pr.id AND ps.is_active=1 AND duration_minutes IS NOT NULL) AS stops_total_minutes,
    d.die_number,
    m.name              AS machine_name,
    s.first_name + N'' '' + s.last_name AS operator_name
FROM quality.production_runs pr
LEFT JOIN engineering.dies d ON d.id = pr.die_id
LEFT JOIN master.machines m ON m.id = pr.machine_id
LEFT JOIN box00_adn.staff s ON s.id = pr.current_operator_id;

' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[quality].[v_spc_control_chart]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW quality.v_spc_control_chart AS
WITH ranked AS (
  SELECT
    sr.chart_id,
    sc.chart_code,
    sc.characteristic_name,
    sc.usl,
    sc.lsl,
    sc.target_value,
    sc.ucl,
    sc.lcl,
    sc.center_line,
    sc.subgroup_size,
    sr.subgroup_number,
    sr.subgroup_mean,
    sr.subgroup_range,
    sr.is_out_of_control,
    sr.violation_rules,
    sr.measured_at,
    sr.operator_id,
    ROW_NUMBER() OVER (PARTITION BY sr.chart_id ORDER BY sr.measured_at DESC) AS rn
  FROM quality.spc_readings sr
  INNER JOIN quality.spc_charts sc ON sc.chart_id = sr.chart_id AND sc.is_active = 1
)
SELECT
  chart_id,
  chart_code,
  characteristic_name,
  usl, lsl, target_value,
  ucl, lcl, center_line,
  subgroup_size,
  subgroup_number,
  subgroup_mean,
  subgroup_range,
  is_out_of_control,
  violation_rules,
  measured_at,
  operator_id
FROM ranked
WHERE rn <= 25;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[quality].[v_spc_realtime]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW quality.v_spc_realtime AS
WITH latest_measurements AS (
    SELECT
        cm.plan_item_id,
        cm.measured_value,
        cm.cp,
        cm.cpk,
        cm.result,
        cm.measured_at,
        ROW_NUMBER() OVER (PARTITION BY cm.plan_item_id ORDER BY cm.measured_at DESC) AS rn
    FROM quality.control_measurements cm
    WHERE cm.is_active = 1
),
last_10 AS (
    SELECT
        plan_item_id,
        STRING_AGG(CAST(measured_value AS VARCHAR(20)), '','') WITHIN GROUP (ORDER BY measured_at DESC) AS last_10_values,
        COUNT(*) AS sample_count,
        AVG(measured_value) AS avg_value,
        STDEV(measured_value) AS stdev_value,
        MIN(measured_value) AS min_value,
        MAX(measured_value) AS max_value
    FROM latest_measurements
    WHERE rn <= 10 AND measured_value IS NOT NULL
    GROUP BY plan_item_id
)
SELECT
    cpi.cpi_id AS item_id,
    cpi.item_number AS item_code,
    cpi.characteristic AS item_name,
    cpi.char_type AS control_type,
    cpi.specification AS nominal_spec,
    cpi.tolerance,
    cpi.is_critical,
    cph.cp_code AS plan_code,
    cph.cp_id AS plan_id,
    l10.last_10_values,
    l10.sample_count,
    l10.avg_value,
    l10.stdev_value,
    l10.min_value,
    l10.max_value,
    latest.cp AS current_cp,
    latest.cpk AS current_cpk,
    latest.measured_at AS last_measured_at,
    latest.result AS last_result,
    CASE
        WHEN l10.sample_count < 5 THEN ''insufficient_data''
        WHEN l10.stdev_value IS NULL OR l10.stdev_value = 0 THEN ''stable''
        ELSE ''stable''
    END AS trend_direction,
    CASE
        WHEN latest.cpk IS NOT NULL AND latest.cpk < 1.0 THEN ''critical''
        WHEN latest.cpk IS NOT NULL AND latest.cpk < 1.33 THEN ''warning''
        WHEN latest.result = ''NOK'' THEN ''critical''
        WHEN latest.result = ''WARNING'' THEN ''warning''
        ELSE ''ok''
    END AS alert_level
FROM quality.control_plan_items cpi
INNER JOIN quality.control_plan_headers cph ON cph.cp_id = cpi.cp_id
LEFT JOIN last_10 l10 ON l10.plan_item_id = cpi.cpi_id
LEFT JOIN latest_measurements latest ON latest.plan_item_id = cpi.cpi_id AND latest.rn = 1;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[quality].[v_spc_status]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW quality.v_spc_status AS
SELECT
    c.chart_id,
    c.chart_code,
    c.characteristic_name,
    c.chart_type,
    c.machine_id,
    c.is_active,
    cap.cpk AS latest_cpk,
    cap.ppk AS latest_ppk,
    cap.capability_status,
    cap.sigma_level,
    (SELECT COUNT(*) FROM quality.spc_readings r WHERE r.chart_id = c.chart_id AND r.is_out_of_control = 1
     AND r.measured_at >= DATEADD(DAY, -30, GETUTCDATE())) AS ooc_last_30d,
    (SELECT COUNT(*) FROM quality.spc_readings r WHERE r.chart_id = c.chart_id
     AND r.measured_at >= DATEADD(DAY, -30, GETUTCDATE())) AS readings_last_30d
FROM quality.spc_charts c
OUTER APPLY (
    SELECT TOP 1 cpk, ppk, capability_status, sigma_level
    FROM quality.spc_capability cap
    WHERE cap.chart_id = c.chart_id
    ORDER BY cap.period_end DESC
) cap;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[quality].[v_spc_western_electric_violations]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW quality.v_spc_western_electric_violations AS
WITH numbered AS (
    SELECT
        m.id, m.control_plan_char_id, m.measured_value, m.created_at,
        m.nominal_value AS nominal,
        m.upper_limit AS usl,
        m.lower_limit AS lsl,
        (m.upper_limit - m.lower_limit) / 6.0 AS sigma,
        m.nominal_value + (m.upper_limit - m.lower_limit) / 6.0 AS plus_1s,
        m.nominal_value - (m.upper_limit - m.lower_limit) / 6.0 AS minus_1s,
        m.nominal_value + 2.0 * (m.upper_limit - m.lower_limit) / 6.0 AS plus_2s,
        m.nominal_value - 2.0 * (m.upper_limit - m.lower_limit) / 6.0 AS minus_2s,
        ROW_NUMBER() OVER (PARTITION BY m.control_plan_char_id ORDER BY m.created_at DESC) AS rn,
        CASE WHEN m.measured_value > m.nominal_value THEN 1 ELSE -1 END AS side
    FROM quality.spc_measurements m
    WHERE m.upper_limit IS NOT NULL AND m.lower_limit IS NOT NULL
      AND m.nominal_value IS NOT NULL AND m.upper_limit > m.lower_limit
),
rules AS (
    SELECT n.control_plan_char_id, n.id AS measurement_id, n.created_at,
        -- Rule 1: Beyond 3Ïƒ (USL/LSL)
        CASE WHEN n.measured_value > n.usl OR n.measured_value < n.lsl THEN 1 ELSE 0 END AS rule1_beyond_3sigma,
        -- Rule 2: 9 consecutive same side of center
        CASE WHEN n.rn >= 9 AND (
            SELECT COUNT(DISTINCT n2.side) FROM numbered n2
            WHERE n2.control_plan_char_id = n.control_plan_char_id AND n2.rn BETWEEN n.rn - 8 AND n.rn
        ) = 1 THEN 1 ELSE 0 END AS rule2_9_same_side,
        -- Rule 5: 2 of 3 beyond 2Ïƒ
        CASE WHEN n.rn >= 3 AND (
            SELECT COUNT(*) FROM numbered n2
            WHERE n2.control_plan_char_id = n.control_plan_char_id AND n2.rn BETWEEN n.rn - 2 AND n.rn
              AND (n2.measured_value > n2.plus_2s OR n2.measured_value < n2.minus_2s)
        ) >= 2 THEN 1 ELSE 0 END AS rule5_2of3_beyond_2sigma,
        -- Rule 6: 4 of 5 beyond 1Ïƒ
        CASE WHEN n.rn >= 5 AND (
            SELECT COUNT(*) FROM numbered n2
            WHERE n2.control_plan_char_id = n.control_plan_char_id AND n2.rn BETWEEN n.rn - 4 AND n.rn
              AND (n2.measured_value > n2.plus_1s OR n2.measured_value < n2.minus_1s)
        ) >= 4 THEN 1 ELSE 0 END AS rule6_4of5_beyond_1sigma,
        -- Rule 7: 15 within 1Ïƒ (stratification)
        CASE WHEN n.rn >= 15 AND (
            SELECT COUNT(*) FROM numbered n2
            WHERE n2.control_plan_char_id = n.control_plan_char_id AND n2.rn BETWEEN n.rn - 14 AND n.rn
              AND n2.measured_value BETWEEN n2.minus_1s AND n2.plus_1s
        ) = 15 THEN 1 ELSE 0 END AS rule7_15_within_1sigma,
        -- Rule 8: 8 beyond 1Ïƒ both sides (mixture)
        CASE WHEN n.rn >= 8 AND (
            SELECT COUNT(*) FROM numbered n2
            WHERE n2.control_plan_char_id = n.control_plan_char_id AND n2.rn BETWEEN n.rn - 7 AND n.rn
              AND (n2.measured_value > n2.plus_1s OR n2.measured_value < n2.minus_1s)
        ) = 8 THEN 1 ELSE 0 END AS rule8_8_beyond_1sigma
    FROM numbered n WHERE n.rn <= 100
)
SELECT r.control_plan_char_id, r.measurement_id, r.created_at,
    r.rule1_beyond_3sigma, r.rule2_9_same_side,
    r.rule5_2of3_beyond_2sigma, r.rule6_4of5_beyond_1sigma,
    r.rule7_15_within_1sigma, r.rule8_8_beyond_1sigma,
    r.rule1_beyond_3sigma + r.rule2_9_same_side + r.rule5_2of3_beyond_2sigma +
    r.rule6_4of5_beyond_1sigma + r.rule7_15_within_1sigma + r.rule8_8_beyond_1sigma AS total_violations
FROM rules r
WHERE r.rule1_beyond_3sigma = 1 OR r.rule2_9_same_side = 1 OR r.rule5_2of3_beyond_2sigma = 1
   OR r.rule6_4of5_beyond_1sigma = 1 OR r.rule7_15_within_1sigma = 1 OR r.rule8_8_beyond_1sigma = 1;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[quality].[v_supplier_quality_performance]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW quality.v_supplier_quality_performance AS
SELECT
    ii.supplier_id,
    s.name                                                 AS supplier_name,
    COUNT(*)                                               AS total_inspections,
    SUM(CASE WHEN ii.result = ''accepted'' THEN 1 ELSE 0 END) AS accepted,
    SUM(CASE WHEN ii.result = ''rejected'' THEN 1 ELSE 0 END) AS rejected,
    SUM(CASE WHEN ii.result = ''conditional'' THEN 1 ELSE 0 END) AS conditional,
    CAST(
        SUM(CASE WHEN ii.result = ''accepted'' THEN 1.0 ELSE 0 END)
        / NULLIF(COUNT(*), 0) * 100
        AS DECIMAL(5,2)
    )                                                      AS acceptance_rate_pct,
    SUM(ii.quantity_inspected)                              AS total_qty_inspected,
    SUM(ii.quantity_rejected)                               AS total_qty_rejected,
    MAX(ii.created_at)                                     AS last_inspection_at
FROM quality.incoming_inspections ii
LEFT JOIN master.suppliers s ON s.id = ii.supplier_id
WHERE ii.is_active = 1
GROUP BY ii.supplier_id, s.name;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[quality].[v_vision_summary]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW quality.v_vision_summary AS
SELECT
    vi.id AS inspection_id,
    vi.result, vi.disposition,
    vi.total_points_checked, vi.points_in_tolerance, vi.points_out_tolerance,
    vi.max_deviation_mm, vi.avg_deviation_mm,
    vi.inspected_at,
    vs.station_name,
    d.die_number,
    dc.position_code, dc.smart_code_base,
    ci.barcode_id AS instance_barcode,
    CONCAT(s.first_name, '' '', s.last_name) AS inspector,
    comp.name AS empresa
FROM quality.vision_inspections vi
JOIN quality.vision_stations vs ON vs.id = vi.station_id
JOIN box00_adn.companies comp ON comp.id = vi.company_id
JOIN box00_adn.staff s ON s.id = vi.inspected_by
LEFT JOIN engineering.dies d ON d.id = vi.die_id
LEFT JOIN engineering.die_components dc ON dc.id = vi.component_def_id
LEFT JOIN engineering.component_instances ci ON ci.id = vi.component_instance_id
WHERE vi.is_active = 1;
' 
GO

-- ##### FUNCIONES (0) — IF NOT EXISTS #####
GO

-- ##### PROCEDIMIENTOS (12) — CREATE OR ALTER #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE OR ALTER PROCEDURE quality.sp_auto_generate_cascade_docs
    @entity_type    VARCHAR(20),
    @entity_id      UNIQUEIDENTIFIER,
    @company_id     UNIQUEIDENTIFIER,
    @created_by     UNIQUEIDENTIFIER = NULL,
    @docs_created   INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        
    SET NOCOUNT ON;
    SET @docs_created = 0;

    DECLARE @root_id UNIQUEIDENTIFIER = NULL, @of_id UNIQUEIDENTIFIER = NULL;
    DECLARE @wo_id UNIQUEIDENTIFIER = NULL, @die_id UNIQUEIDENTIFIER = NULL;

    IF @entity_type = 'of'
    BEGIN
        SET @of_id = @entity_id;
        SELECT @die_id = die_id FROM production.production_orders WHERE id = @entity_id;
    END

    SELECT TOP 1 @root_id = id FROM quality.document_chain
    WHERE of_id = @of_id AND chain_root_id IS NULL AND chain_level = 0 AND is_active = 1;

    IF @root_id IS NULL AND @of_id IS NOT NULL
    BEGIN
        DECLARE @po_number VARCHAR(50);
        SELECT @po_number = po_number FROM production.production_orders WHERE id = @of_id;

        SET @root_id = NEWID();
        INSERT INTO quality.document_chain (id, company_id, document_code, document_type, title,
            chain_level, chain_position, of_id, die_id, status, revision, is_active, created_at, created_by)
        VALUES (@root_id, @company_id,
            'ROOT-' + ISNULL(@po_number, CAST(@of_id AS VARCHAR(36))),
            'ROOT_CASCADA', N'Raiz cascada documental',
            0, 0, @of_id, @die_id, 'draft', 1, 1, SYSUTCDATETIME(), @created_by);
        SET @docs_created = @docs_created + 1;
    END

    DECLARE @dtype_id INT, @doc_type VARCHAR(100), @display_name NVARCHAR(200),
            @cascade_level INT, @auto_from VARCHAR(100);

    DECLARE doc_cursor CURSOR LOCAL FAST_FORWARD FOR
        SELECT id, document_type, display_name, cascade_level, auto_generate_from
        FROM quality.document_type_definitions
        WHERE is_active = 1 AND auto_generate_from IS NOT NULL
          AND ((@entity_type = 'of' AND auto_generate_from IN ('of_created', 'production_order'))
              OR (@entity_type = 'wo' AND auto_generate_from IN ('wo_created', 'work_order'))
              OR (@entity_type = 'die' AND auto_generate_from IN ('die_created', 'die')));

    OPEN doc_cursor;
    FETCH NEXT FROM doc_cursor INTO @dtype_id, @doc_type, @display_name, @cascade_level, @auto_from;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        IF NOT EXISTS (SELECT 1 FROM quality.document_chain
            WHERE document_type = @doc_type
              AND ((of_id = @of_id AND @of_id IS NOT NULL) OR (die_id = @die_id AND @die_id IS NOT NULL AND @of_id IS NULL))
              AND is_active = 1)
        BEGIN
            DECLARE @new_doc_id UNIQUEIDENTIFIER = NEWID();
            DECLARE @doc_code VARCHAR(100) = @doc_type + '-' + LEFT(CAST(@entity_id AS VARCHAR(36)), 8);

            INSERT INTO quality.document_chain (id, company_id, document_code, document_type, title,
                parent_id, chain_root_id, chain_level, chain_position,
                of_id, die_id, status, revision, is_active, created_at, created_by)
            VALUES (@new_doc_id, @company_id, @doc_code, @doc_type, @display_name,
                @root_id, @root_id, @cascade_level,
                (SELECT ISNULL(MAX(chain_position), 0) + 1 FROM quality.document_chain WHERE chain_root_id = @root_id),
                @of_id, @die_id, 'draft', 1, 1, SYSUTCDATETIME(), @created_by);
            SET @docs_created = @docs_created + 1;
        END

        FETCH NEXT FROM doc_cursor INTO @dtype_id, @doc_type, @display_name, @cascade_level, @auto_from;
    END

    CLOSE doc_cursor;
    DEALLOCATE doc_cursor;

    END TRY
    BEGIN CATCH
        INSERT INTO dbo.sp_error_log (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message)
        VALUES ('quality', 'sp_auto_generate_cascade_docs', ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE());
        THROW;
    END CATCH
END
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

-- =============================================================================
-- SP quality.sp_cascade_generate_children (FIXED: THROW instead of RAISERROR)
-- =============================================================================
CREATE OR ALTER PROCEDURE quality.sp_cascade_generate_children
    @parent_chain_id UNIQUEIDENTIFIER,
    @created_by UNIQUEIDENTIFIER = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @parent_type VARCHAR(40), @parent_root_id UNIQUEIDENTIFIER,
            @parent_level INT, @parent_wo_id UNIQUEIDENTIFIER,
            @parent_of_id UNIQUEIDENTIFIER, @parent_die_id UNIQUEIDENTIFIER,
            @parent_component_id UNIQUEIDENTIFIER, @parent_machine_id UNIQUEIDENTIFIER,
            @parent_product_id UNIQUEIDENTIFIER, @parent_customer_id UNIQUEIDENTIFIER,
            @parent_material_id UNIQUEIDENTIFIER, @parent_operator_id UNIQUEIDENTIFIER,
            @parent_header NVARCHAR(MAX), @parent_code VARCHAR(30);

    SELECT @parent_type = document_type, @parent_root_id = chain_root_id,
           @parent_level = chain_level, @parent_wo_id = wo_id,
           @parent_of_id = of_id, @parent_die_id = die_id,
           @parent_component_id = component_id, @parent_machine_id = machine_id,
           @parent_product_id = product_id, @parent_customer_id = customer_id,
           @parent_material_id = material_id, @parent_operator_id = operator_id,
           @parent_header = header_snapshot, @parent_code = document_code
    FROM quality.document_chain
    WHERE id = @parent_chain_id AND is_active = 1;

    IF @parent_type IS NULL
    BEGIN
        DECLARE @err_msg1 NVARCHAR(200) = N'Parent document not found: ' + CAST(@parent_chain_id AS NVARCHAR(50));
        THROW 50001, @err_msg1, 1;
    END

    -- Find child types
    DECLARE @child_types TABLE (
        document_type VARCHAR(40), display_name NVARCHAR(200),
        cascade_level INT, header_fields NVARCHAR(MAX),
        body_template NVARCHAR(MAX), requires_approval BIT,
        is_gate BIT, generates_word BIT
    );

    INSERT INTO @child_types
    SELECT document_type, display_name, cascade_level, header_fields,
           body_template, requires_approval, is_gate, generates_word
    FROM quality.document_type_definitions
    WHERE auto_generate_from = @parent_type AND is_active = 1;

    IF NOT EXISTS (SELECT 1 FROM @child_types)
    BEGIN
        SELECT 0 AS children_created;
        RETURN;
    END

    DECLARE @results TABLE (doc_type VARCHAR(40), doc_code VARCHAR(30), doc_id UNIQUEIDENTIFIER);

    DECLARE @child_type VARCHAR(40), @child_name NVARCHAR(200), @child_level INT,
            @child_header_fields NVARCHAR(MAX), @child_body NVARCHAR(MAX),
            @child_req_approval BIT, @child_is_gate BIT, @child_gen_word BIT;
    DECLARE @seq_val INT, @new_code VARCHAR(30), @new_id UNIQUEIDENTIFIER;
    DECLARE @position INT = 1;

    DECLARE child_cursor CURSOR LOCAL FAST_FORWARD FOR
        SELECT document_type, display_name, cascade_level, header_fields,
               body_template, requires_approval, is_gate, generates_word
        FROM @child_types;

    OPEN child_cursor;
    FETCH NEXT FROM child_cursor INTO @child_type, @child_name, @child_level,
          @child_header_fields, @child_body, @child_req_approval, @child_is_gate, @child_gen_word;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        -- === SPECIAL CASE: hoja_ruta â€” one per component ===
        IF @child_type = 'hoja_ruta' AND @parent_wo_id IS NOT NULL AND @parent_die_id IS NOT NULL
        BEGIN
            DECLARE @comp_id UNIQUEIDENTIFIER, @comp_pos CHAR(4), @comp_cat VARCHAR(50);
            DECLARE @tmpl_id UNIQUEIDENTIFIER;

            DECLARE comp_cursor CURSOR LOCAL FAST_FORWARD FOR
                SELECT dc.id, dc.position_code, dc.component_category
                FROM engineering.die_components dc
                WHERE dc.die_id = @parent_die_id AND dc.is_active = 1;

            OPEN comp_cursor;
            FETCH NEXT FROM comp_cursor INTO @comp_id, @comp_pos, @comp_cat;

            WHILE @@FETCH_STATUS = 0
            BEGIN
                SET @seq_val = NEXT VALUE FOR quality.seq_document_code;
                SET @new_code = 'HR-' + CAST(@seq_val AS VARCHAR(10));

                SET @tmpl_id = NULL;
                SELECT TOP 1 @tmpl_id = id FROM engineering.machining_templates
                WHERE component_category = @comp_cat AND is_active = 1;

                DECLARE @hr_header NVARCHAR(MAX) = JSON_MODIFY(
                    JSON_MODIFY(
                        JSON_MODIFY(ISNULL(@parent_header, '{}'), '$.componente', @comp_pos),
                        '$.componente_id', CAST(@comp_id AS NVARCHAR(50))
                    ),
                    '$.template_id', CAST(ISNULL(@tmpl_id, '00000000-0000-0000-0000-000000000000') AS NVARCHAR(50))
                );

                DECLARE @phases_json NVARCHAR(MAX) = '{"phases":[]}';
                IF @tmpl_id IS NOT NULL
                BEGIN
                    DECLARE @phases_raw NVARCHAR(MAX);
                    SELECT @phases_raw = (
                        SELECT phase_order, phase_name, phase_type, machine_category,
                               estimated_minutes, CAST(is_subcontracted AS INT) AS is_subcontracted,
                               CAST(is_mandatory AS INT) AS is_mandatory
                        FROM engineering.machining_template_phases
                        WHERE template_id = @tmpl_id AND is_active = 1
                        ORDER BY phase_order
                        FOR JSON PATH
                    );
                    IF @phases_raw IS NOT NULL
                        SET @phases_json = '{"phases":' + @phases_raw + '}';
                END

                INSERT INTO quality.document_chain (
                    document_code, document_type, title, parent_id, chain_root_id,
                    chain_level, chain_position, wo_id, of_id, die_id, component_id,
                    machine_id, product_id, customer_id, operator_id, material_id,
                    header_snapshot, body_data, status, created_by
                )
                VALUES (
                    @new_code, 'hoja_ruta',
                    @child_name + N' - ' + ISNULL(RTRIM(@comp_pos), 'COMP'),
                    @parent_chain_id, @parent_root_id, @child_level, @position,
                    @parent_wo_id, @parent_of_id, @parent_die_id, @comp_id,
                    @parent_machine_id, @parent_product_id, @parent_customer_id,
                    @parent_operator_id, @parent_material_id,
                    @hr_header, @phases_json, 'borrador', @created_by
                );

                INSERT INTO @results (doc_type, doc_code, doc_id)
                SELECT 'hoja_ruta', @new_code, id FROM quality.document_chain WHERE document_code = @new_code AND parent_id = @parent_chain_id;

                SET @position = @position + 1;
                FETCH NEXT FROM comp_cursor INTO @comp_id, @comp_pos, @comp_cat;
            END

            CLOSE comp_cursor;
            DEALLOCATE comp_cursor;
        END
        -- === SPECIAL CASE: pedido_subcontratacion ===
        ELSE IF @child_type = 'pedido_subcontratacion' AND @parent_type = 'hoja_ruta'
        BEGIN
            DECLARE @has_sub BIT = 0;
            DECLARE @parent_body NVARCHAR(MAX);
            SELECT @parent_body = body_data FROM quality.document_chain WHERE id = @parent_chain_id;
            IF @parent_body LIKE '%"is_subcontracted":1%'
                SET @has_sub = 1;

            IF @has_sub = 1
            BEGIN
                SET @seq_val = NEXT VALUE FOR quality.seq_document_code;
                SET @new_code = 'PSUB-' + CAST(@seq_val AS VARCHAR(10));

                INSERT INTO quality.document_chain (
                    document_code, document_type, title, parent_id, chain_root_id,
                    chain_level, chain_position, wo_id, of_id, die_id, component_id,
                    header_snapshot, body_data, status, created_by
                )
                VALUES (
                    @new_code, @child_type, @child_name,
                    @parent_chain_id, @parent_root_id, @child_level, @position,
                    @parent_wo_id, @parent_of_id, @parent_die_id, @parent_component_id,
                    @parent_header, ISNULL(@child_body, '{}'), 'borrador', @created_by
                );

                INSERT INTO @results (doc_type, doc_code, doc_id)
                SELECT @child_type, @new_code, id FROM quality.document_chain WHERE document_code = @new_code AND parent_id = @parent_chain_id;
                SET @position = @position + 1;
            END
        END
        -- === SPECIAL CASE: programa_cnc ===
        ELSE IF @child_type = 'programa_cnc' AND @parent_type = 'hoja_ruta'
        BEGIN
            DECLARE @parent_body2 NVARCHAR(MAX);
            SELECT @parent_body2 = body_data FROM quality.document_chain WHERE id = @parent_chain_id;
            IF @parent_body2 LIKE '%"phase_type":"cnc"%'
               OR @parent_body2 LIKE '%"phase_type":"fresado"%'
               OR @parent_body2 LIKE '%"phase_type":"erosion"%'
               OR @parent_body2 LIKE '%"machine_category":"cnc%'
            BEGIN
                SET @seq_val = NEXT VALUE FOR quality.seq_document_code;
                SET @new_code = 'CNC-' + CAST(@seq_val AS VARCHAR(10));

                INSERT INTO quality.document_chain (
                    document_code, document_type, title, parent_id, chain_root_id,
                    chain_level, chain_position, wo_id, of_id, die_id, component_id,
                    header_snapshot, body_data, status, created_by
                )
                VALUES (
                    @new_code, 'programa_cnc', @child_name,
                    @parent_chain_id, @parent_root_id, @child_level, @position,
                    @parent_wo_id, @parent_of_id, @parent_die_id, @parent_component_id,
                    @parent_header, ISNULL(@child_body, '{}'), 'borrador', @created_by
                );

                INSERT INTO @results (doc_type, doc_code, doc_id)
                SELECT 'programa_cnc', @new_code, id FROM quality.document_chain WHERE document_code = @new_code AND parent_id = @parent_chain_id;
                SET @position = @position + 1;
            END
        END
        -- === GENERAL CASE ===
        ELSE
        BEGIN
            DECLARE @prefix VARCHAR(10) = UPPER(LEFT(@child_type, 3));
            IF @child_type = 'control_dimensional' SET @prefix = 'CD';
            ELSE IF @child_type = 'control_inicio_serie' SET @prefix = 'CIS';
            ELSE IF @child_type = 'control_final_lote' SET @prefix = 'CFL';
            ELSE IF @child_type = 'certificado_lote' SET @prefix = 'CLOT';
            ELSE IF @child_type = 'registro_produccion' SET @prefix = 'RP';
            ELSE IF @child_type = 'parte_turno' SET @prefix = 'PT';
            ELSE IF @child_type = 'informe_oee' SET @prefix = 'OEE';
            ELSE IF @child_type = 'informe_costes_ot' SET @prefix = 'ICO';
            ELSE IF @child_type = 'informe_costes_produccion' SET @prefix = 'ICP';
            ELSE IF @child_type = 'albaran_salida' SET @prefix = 'AS';
            ELSE IF @child_type = 'albaran_entrada' SET @prefix = 'AE';
            ELSE IF @child_type = 'certificado_tt' SET @prefix = 'CTT';
            ELSE IF @child_type = 'certificado_material' SET @prefix = 'CMAT';
            ELSE IF @child_type = 'certificado_dimensional' SET @prefix = 'CDIM';
            ELSE IF @child_type = 'dossier_troquel' SET @prefix = 'DT';
            ELSE IF @child_type = 'informe_8d' SET @prefix = '8D';
            ELSE IF @child_type = 'albaran_entrega' SET @prefix = 'ALE';
            ELSE IF @child_type = 'informe_rentabilidad' SET @prefix = 'RENT';
            ELSE IF @child_type = 'orden_compra_mp' SET @prefix = 'OCMP';
            ELSE IF @child_type = 'control_dimensional_serie' SET @prefix = 'CDS';
            ELSE IF @child_type = 'parte_trabajo' SET @prefix = 'PTR';
            ELSE IF @child_type = 'checklist_mantenimiento' SET @prefix = 'CHK';
            ELSE IF @child_type = 'instruccion_afilado' SET @prefix = 'IAF';
            ELSE IF @child_type = 'hoja_ruta_afilado' SET @prefix = 'HRA';
            ELSE IF @child_type = 'informe_dimensional_afilado' SET @prefix = 'IDA';
            ELSE IF @child_type = 'estudio_factibilidad' SET @prefix = 'EF';
            ELSE IF @child_type = 'estudio_banda' SET @prefix = 'EB';
            ELSE IF @child_type = 'bom_troquel' SET @prefix = 'BOM';
            ELSE IF @child_type = 'plano_2d' SET @prefix = 'P2D';
            ELSE IF @child_type = 'programa_cam' SET @prefix = 'CAM';
            ELSE IF @child_type = 'plan_control' SET @prefix = 'PC';
            ELSE IF @child_type = 'presupuesto_troquel' SET @prefix = 'PRE';
            ELSE IF @child_type = 'pedido_cliente' SET @prefix = 'PED';

            SET @seq_val = NEXT VALUE FOR quality.seq_document_code;
            SET @new_code = @prefix + '-' + CAST(@seq_val AS VARCHAR(10));

            INSERT INTO quality.document_chain (
                document_code, document_type, title, parent_id, chain_root_id,
                chain_level, chain_position, wo_id, of_id, die_id, component_id,
                machine_id, product_id, customer_id, operator_id, material_id,
                header_snapshot, body_data, status, created_by
            )
            VALUES (
                @new_code, @child_type, @child_name,
                @parent_chain_id, @parent_root_id, @child_level, @position,
                @parent_wo_id, @parent_of_id, @parent_die_id, @parent_component_id,
                @parent_machine_id, @parent_product_id, @parent_customer_id,
                @parent_operator_id, @parent_material_id,
                @parent_header, ISNULL(@child_body, '{}'), 'borrador', @created_by
            );

            INSERT INTO @results (doc_type, doc_code, doc_id)
            SELECT @child_type, @new_code, id FROM quality.document_chain WHERE document_code = @new_code AND parent_id = @parent_chain_id;
            SET @position = @position + 1;
        END

        FETCH NEXT FROM child_cursor INTO @child_type, @child_name, @child_level,
              @child_header_fields, @child_body, @child_req_approval, @child_is_gate, @child_gen_word;
    END

    CLOSE child_cursor;
    DEALLOCATE child_cursor;

    SELECT COUNT(*) AS children_created FROM @results;
    SELECT doc_type, doc_code, doc_id FROM @results;
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE OR ALTER PROCEDURE quality.sp_check_press_clearance
    @of_id          UNIQUEIDENTIFIER,
    @result         VARCHAR(10) OUTPUT,  -- 'GO' or 'NO_GO'
    @pending_gates  NVARCHAR(MAX) OUTPUT -- JSON array of pending/blocked gates
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @blocked_count INT = 0;

    -- Count required gates that are NOT passed/overridden/not_applicable
    SELECT @blocked_count = COUNT(*)
    FROM quality.quality_gates
    WHERE entity_id = @of_id
      AND entity_type = 'of'
      AND is_active = 1
      AND required_for_production = 1
      AND status NOT IN ('passed', 'overridden', 'not_applicable');

    -- Build JSON of pending gates
    SET @pending_gates = (
        SELECT gate_code, gate_name, status, gate_level, gate_order,
               CAST(evaluated_at AS VARCHAR(30)) AS evaluated_at,
               override_reason
        FROM quality.quality_gates
        WHERE entity_id = @of_id
          AND entity_type = 'of'
          AND is_active = 1
          AND required_for_production = 1
          AND status NOT IN ('passed', 'overridden', 'not_applicable')
        ORDER BY gate_order
        FOR JSON PATH
    );

    IF @blocked_count = 0
    BEGIN
        SET @result = 'GO';
        IF @pending_gates IS NULL
            SET @pending_gates = '[]';
    END
    ELSE
    BEGIN
        SET @result = 'NO_GO';
    END
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE OR ALTER PROCEDURE quality.sp_compile_ppap
  @ppap_id UNIQUEIDENTIFIER
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        
  SET NOCOUNT ON;
  DECLARE @product_id UNIQUEIDENTIFIER, @company_id UNIQUEIDENTIFIER;

  SELECT @product_id = product_id, @company_id = company_id
  FROM quality.ppap_submissions WHERE id = @ppap_id;

  IF @product_id IS NULL BEGIN RAISERROR('PPAP not found or no product_id', 16, 1); RETURN; END

  IF EXISTS (SELECT 1 FROM engineering.products WHERE id = @product_id)
    UPDATE quality.ppap_elements SET source_type='auto', status='disponible', modified_at=SYSUTCDATETIME()
    WHERE ppap_id = @ppap_id AND element_number = 1 AND status = 'pendiente';

  IF EXISTS (SELECT 1 FROM engineering.product_versions WHERE product_id = @product_id)
    UPDATE quality.ppap_elements SET source_type='auto', status='disponible', modified_at=SYSUTCDATETIME()
    WHERE ppap_id = @ppap_id AND element_number = 2 AND status = 'pendiente';

  IF EXISTS (SELECT 1 FROM quality.control_plans WHERE product_id = @product_id AND company_id = @company_id)
  BEGIN
    DECLARE @doc_id UNIQUEIDENTIFIER;
    SELECT TOP 1 @doc_id = id FROM quality.control_plans WHERE product_id = @product_id AND company_id = @company_id ORDER BY created_at DESC;
    UPDATE quality.ppap_elements SET source_type='auto', status='disponible', source_document_chain_id = @doc_id, modified_at=SYSUTCDATETIME()
    WHERE ppap_id = @ppap_id AND element_number = 7 AND status = 'pendiente';
  END

  IF EXISTS (SELECT 1 FROM quality.control_measurements WHERE company_id = @company_id AND measured_value IS NOT NULL)
    UPDATE quality.ppap_elements SET source_type='auto', status='disponible', modified_at=SYSUTCDATETIME()
    WHERE ppap_id = @ppap_id AND element_number = 9 AND status = 'pendiente';

  IF EXISTS (SELECT 1 FROM quality.control_measurements WHERE company_id = @company_id AND cpk IS NOT NULL)
    UPDATE quality.ppap_elements SET source_type='auto', status='disponible', modified_at=SYSUTCDATETIME()
    WHERE ppap_id = @ppap_id AND element_number = 11 AND status = 'pendiente';

  SELECT COUNT(*) AS total,
    SUM(CASE WHEN source_type='auto' AND status IN ('disponible','aprobado') THEN 1 ELSE 0 END) AS auto_found,
    SUM(CASE WHEN status='pendiente' AND is_required=1 THEN 1 ELSE 0 END) AS manual_needed,
    CAST(100.0 * SUM(CASE WHEN status IN ('disponible','aprobado') THEN 1 ELSE 0 END) / NULLIF(COUNT(*), 0) AS DECIMAL(5,1)) AS complete_pct
  FROM quality.ppap_elements WHERE ppap_id = @ppap_id;

    END TRY
    BEGIN CATCH
        INSERT INTO dbo.sp_error_log (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message)
        VALUES ('quality', 'sp_compile_ppap', ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE());
        THROW;
    END CATCH
END
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE OR ALTER PROCEDURE quality.sp_cpk_rolling_evaluation
    @window_size INT = 25,
    @cpk_warning DECIMAL(4,2) = 1.33,
    @cpk_critical DECIMAL(4,2) = 1.00,
    @auto_block BIT = 1
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @engine_start DATETIME2 = SYSUTCDATETIME();
    DECLARE @violations INT = 0, @blocks INT = 0;

    CREATE TABLE #cpk_results (
        char_id UNIQUEIDENTIFIER,
        die_id UNIQUEIDENTIFIER,
        characteristic_name NVARCHAR(200),
        sample_count INT,
        process_mean DECIMAL(18,6),
        process_stddev DECIMAL(18,6),
        cpk DECIMAL(8,4),
        cp DECIMAL(8,4),
        we_rule_violated VARCHAR(50) NULL,
        severity VARCHAR(20)
    );

    -- Cpk rolling por caracteristica
    INSERT INTO #cpk_results (char_id, die_id, characteristic_name, sample_count, process_mean, process_stddev, cpk, cp, severity)
    SELECT
        sm.control_plan_char_id,
        sm.die_id,
        sm.characteristic_name,
        COUNT(*),
        AVG(sm.measured_value),
        CASE WHEN COUNT(*) > 1 THEN STDEV(sm.measured_value) ELSE 0 END,
        CASE WHEN COUNT(*) > 1 AND STDEV(sm.measured_value) > 0
            THEN ROUND(
                CASE
                    WHEN (sm.upper_limit - AVG(sm.measured_value)) / (3 * STDEV(sm.measured_value))
                         < (AVG(sm.measured_value) - sm.lower_limit) / (3 * STDEV(sm.measured_value))
                    THEN (sm.upper_limit - AVG(sm.measured_value)) / (3 * STDEV(sm.measured_value))
                    ELSE (AVG(sm.measured_value) - sm.lower_limit) / (3 * STDEV(sm.measured_value))
                END, 4)
            ELSE 999 END,
        CASE WHEN COUNT(*) > 1 AND STDEV(sm.measured_value) > 0
            THEN ROUND((sm.upper_limit - sm.lower_limit) / (6 * STDEV(sm.measured_value)), 4)
            ELSE 999 END,
        CASE
            WHEN COUNT(*) > 1 AND STDEV(sm.measured_value) > 0
                AND CASE
                    WHEN (sm.upper_limit - AVG(sm.measured_value)) / (3 * STDEV(sm.measured_value))
                         < (AVG(sm.measured_value) - sm.lower_limit) / (3 * STDEV(sm.measured_value))
                    THEN (sm.upper_limit - AVG(sm.measured_value)) / (3 * STDEV(sm.measured_value))
                    ELSE (AVG(sm.measured_value) - sm.lower_limit) / (3 * STDEV(sm.measured_value))
                END < @cpk_critical THEN 'critical'
            WHEN COUNT(*) > 1 AND STDEV(sm.measured_value) > 0
                AND CASE
                    WHEN (sm.upper_limit - AVG(sm.measured_value)) / (3 * STDEV(sm.measured_value))
                         < (AVG(sm.measured_value) - sm.lower_limit) / (3 * STDEV(sm.measured_value))
                    THEN (sm.upper_limit - AVG(sm.measured_value)) / (3 * STDEV(sm.measured_value))
                    ELSE (AVG(sm.measured_value) - sm.lower_limit) / (3 * STDEV(sm.measured_value))
                END < @cpk_warning THEN 'warning'
            ELSE 'ok'
        END
    FROM quality.spc_measurements sm
    WHERE sm.measurement_date >= DATEADD(DAY, -7, GETDATE())
        AND sm.upper_limit IS NOT NULL AND sm.lower_limit IS NOT NULL
    GROUP BY sm.control_plan_char_id, sm.die_id, sm.characteristic_name, sm.upper_limit, sm.lower_limit
    HAVING COUNT(*) >= @window_size;

    -- WE Rule 1: 1 punto fuera 3sigma
    UPDATE cr
    SET we_rule_violated = 'WE_RULE_1_3SIGMA'
    FROM #cpk_results cr
    WHERE EXISTS (
        SELECT 1 FROM quality.spc_measurements sm
        WHERE sm.control_plan_char_id = cr.char_id
            AND sm.measurement_date >= DATEADD(DAY, -1, GETDATE())
            AND ABS(sm.measured_value - cr.process_mean) > 3 * cr.process_stddev
            AND cr.process_stddev > 0
    );

    SELECT @violations = COUNT(*) FROM #cpk_results WHERE severity IN ('critical', 'warning') OR we_rule_violated IS NOT NULL;

    -- Auto-block: emit events via event_bus (using payload_json for details)
    IF @auto_block = 1
    BEGIN
        INSERT INTO nexus.event_bus (event_type, event_category, source_entity_type, source_entity_id, payload_json, emitted_by)
        SELECT
            'SPC_OUT_OF_CONTROL',
            'quality',
            'die',
            CAST(cr.die_id AS VARCHAR(36)),
            CONCAT('{"severity":"', CASE WHEN cr.severity = 'critical' THEN 'critical' ELSE 'high' END,
                   '","cpk":', cr.cpk,
                   ',"characteristic":"', cr.characteristic_name,
                   '","we_rules":"', ISNULL(cr.we_rule_violated, 'none'),
                   '","samples":', cr.sample_count, '}'),
            'sp_cpk_rolling_evaluation'
        FROM #cpk_results cr
        WHERE cr.severity = 'critical' OR cr.we_rule_violated LIKE '%RULE_1%';

        SET @blocks = @@ROWCOUNT;
    END

    -- Log
    INSERT INTO dome_core.engine_execution_log
        (engine_id, execution_ms, output_summary, rows_affected, triggered_by)
    SELECT id, DATEDIFF(MILLISECOND, @engine_start, SYSUTCDATETIME()),
           CONCAT(@violations, ' violations, ', @blocks, ' blocks. Window=', @window_size),
           @violations, 'automation'
    FROM dome_core.calculation_engines WHERE engine_code = 'CPK_ROLLING';

    SELECT * FROM #cpk_results ORDER BY severity DESC, cpk ASC;
    DROP TABLE #cpk_results;
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE OR ALTER PROCEDURE quality.sp_create_nc_from_measurement
  @measurement_id UNIQUEIDENTIFIER,
  @created_by     UNIQUEIDENTIFIER = NULL
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        
  SET NOCOUNT ON;
  DECLARE @nc_id UNIQUEIDENTIFIER = NEWID();
  DECLARE @nc_code VARCHAR(20), @next_val INT;

  SET @next_val = NEXT VALUE FOR quality.seq_nc_reactive_code;
  SET @nc_code = 'NC-R-' + RIGHT('00000' + CAST(@next_val AS VARCHAR), 5);

  DECLARE @plan_item_id INT, @of_id UNIQUEIDENTIFIER, @operator_id UNIQUEIDENTIFIER,
          @stroke INT, @measured_value DECIMAL(18,6), @mresult VARCHAR(20);

  SELECT @plan_item_id = cm.plan_item_id, @of_id = cm.of_id, @operator_id = cm.operator_id,
         @stroke = cm.stroke_number, @measured_value = cm.measured_value, @mresult = cm.result
  FROM quality.control_measurements cm WHERE cm.id = @measurement_id;

  IF @plan_item_id IS NULL BEGIN RAISERROR('Measurement not found', 16, 1); RETURN; END

  DECLARE @char_name NVARCHAR(200), @spec NVARCHAR(200), @die_id UNIQUEIDENTIFIER, @product_id UNIQUEIDENTIFIER;
  DECLARE @company_id UNIQUEIDENTIFIER;

  SELECT @char_name = cpi.characteristic, @spec = cpi.specification
  FROM quality.control_plan_items cpi WHERE cpi.cpi_id = @plan_item_id;

  IF @of_id IS NOT NULL
  BEGIN
    SELECT TOP 1 @die_id = mo.die_id, @product_id = mo.product_id, @company_id = mo.company_id
    FROM maintenance.manufacturing_orders mo WHERE mo.id = @of_id;
  END

  IF @company_id IS NULL
    SELECT TOP 1 @company_id = id FROM box00_adn.companies WHERE is_active = 1;

  INSERT INTO quality.non_conformities (
    id, company_id, nc_code, source_type, source_measurement_id,
    source_of_id, title, description, defect_type, severity,
    die_id, product_id, operator_id, stroke_number,
    quantity_affected, status, created_by
  )
  VALUES (
    @nc_id, @company_id, @nc_code, 'medicion_nok', @measurement_id,
    @of_id,
    N'NC Auto: ' + ISNULL(@char_name, N'Medicion') + N' fuera de tolerancia',
    N'Valor medido: ' + CAST(@measured_value AS NVARCHAR(30))
      + N' | Especificacion: ' + ISNULL(@spec, N'N/A')
      + N' | Golpe: ' + ISNULL(CAST(@stroke AS NVARCHAR(10)), N'N/A'),
    'dimensional', 'mayor',
    @die_id, @product_id, @operator_id, @stroke,
    1, 'abierta', @created_by
  );

  SELECT @nc_id AS nc_id, @nc_code AS nc_code;

    END TRY
    BEGIN CATCH
        INSERT INTO dbo.sp_error_log (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message)
        VALUES ('quality', 'sp_create_nc_from_measurement', ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE());
        THROW;
    END CATCH
END
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE OR ALTER PROCEDURE quality.sp_evaluate_quality_gate
    @gate_id        UNIQUEIDENTIFIER,
    @evaluated_by   UNIQUEIDENTIFIER = NULL,
    @force_override BIT = 0,
    @override_reason NVARCHAR(500) = NULL,
    @result         VARCHAR(20) OUTPUT,
    @message        NVARCHAR(500) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @gate_code VARCHAR(40), @entity_type VARCHAR(20), @entity_id UNIQUEIDENTIFIER;
    DECLARE @company_id UNIQUEIDENTIFIER, @current_status VARCHAR(20);
    DECLARE @evidence_ok BIT = 0, @evidence_doc UNIQUEIDENTIFIER = NULL;

    SELECT @gate_code = gate_code, @entity_type = entity_type, @entity_id = entity_id,
           @company_id = company_id, @current_status = status
    FROM quality.quality_gates WHERE id = @gate_id AND is_active = 1;

    IF @gate_code IS NULL BEGIN SET @result = 'error'; SET @message = N'Gate not found'; RETURN; END
    IF @current_status = 'passed' BEGIN SET @result = 'passed'; SET @message = N'Already passed'; RETURN; END

    IF @gate_code = 'PAUTA_APROBADA'
    BEGIN
        IF EXISTS (SELECT 1 FROM quality.control_plans cp INNER JOIN production.production_orders po ON po.id = @entity_id
            WHERE cp.is_active = 1 AND cp.status = 'aprobada' AND (cp.product_id = po.product_id OR cp.die_id = po.die_id))
            SET @evidence_ok = 1;
        SELECT TOP 1 @evidence_doc = dc.id FROM quality.document_chain dc
        WHERE dc.of_id = @entity_id AND dc.document_type = 'PAUTA_CONTROL' AND dc.status = 'approved' AND dc.is_active = 1;
    END
    ELSE IF @gate_code = 'INICIO_SERIE'
    BEGIN
        IF EXISTS (SELECT 1 FROM quality.production_registers pr WHERE pr.of_id = @entity_id AND pr.register_type = 'inicio_serie' AND pr.result = 'ok' AND pr.is_active = 1)
            SET @evidence_ok = 1;
    END
    ELSE IF @gate_code = 'MATERIAL_CONFORME'
    BEGIN
        IF EXISTS (SELECT 1 FROM quality.incoming_inspections ii INNER JOIN production.production_orders po ON po.id = @entity_id
            WHERE ii.lot_number = CAST(po.raw_material_lot_id AS VARCHAR(100)) AND ii.result = 'accepted' AND ii.is_active = 1)
        OR EXISTS (SELECT 1 FROM production.production_orders po WHERE po.id = @entity_id AND po.raw_material_lot_id IS NULL)
            SET @evidence_ok = 1;
        IF EXISTS (SELECT 1 FROM production.production_orders WHERE id = @entity_id AND raw_material_lot_id IS NULL)
        BEGIN
            UPDATE quality.quality_gates SET status = 'not_applicable', evaluated_at = SYSUTCDATETIME(), evaluated_by = @evaluated_by WHERE id = @gate_id;
            SET @result = 'not_applicable'; SET @message = N'No raw material lot'; RETURN;
        END
    END
    ELSE IF @gate_code = 'SUBCONTRATACION_CONFORME'
    BEGIN
        DECLARE @total_sub INT = 0, @certs_ok INT = 0;
        SELECT @total_sub = COUNT(DISTINCT so.id) FROM procurement.subcontract_orders so
        INNER JOIN maintenance.work_orders mwo ON mwo.id = so.wo_id WHERE mwo.of_id = @entity_id;
        IF @total_sub = 0
        BEGIN
            UPDATE quality.quality_gates SET status = 'not_applicable', evaluated_at = SYSUTCDATETIME(), evaluated_by = @evaluated_by WHERE id = @gate_id;
            SET @result = 'not_applicable'; SET @message = N'No subcontracted work'; RETURN;
        END
        SELECT @certs_ok = COUNT(DISTINCT sc.order_id) FROM procurement.subcontract_certificates sc
        INNER JOIN procurement.subcontract_orders so ON so.id = sc.order_id
        INNER JOIN maintenance.work_orders mwo ON mwo.id = so.wo_id WHERE mwo.of_id = @entity_id AND sc.result_ok = 1;
        IF @certs_ok >= @total_sub SET @evidence_ok = 1;
    END
    ELSE IF @gate_code = 'LOTE_LIBERADO'
    BEGIN
        IF EXISTS (SELECT 1 FROM quality.aql_inspections ai WHERE ai.of_id = @entity_id AND ai.result = 'accepted' AND ai.is_active = 1)
            SET @evidence_ok = 1;
    END
    ELSE IF @gate_code = 'TROQUEL_VALIDADO'
    BEGIN
        DECLARE @die_id UNIQUEIDENTIFIER;
        SELECT @die_id = die_id FROM production.production_orders WHERE id = @entity_id;
        IF @die_id IS NOT NULL AND EXISTS (
            SELECT 1 FROM maintenance.work_orders mwo WHERE mwo.die_id = @die_id AND mwo.status = 'completed' AND mwo.is_active = 1
              AND EXISTS (SELECT 1 FROM quality.dimensional_reports dr WHERE dr.of_component_id = mwo.id AND dr.overall_result = 'pass' AND dr.is_active = 1))
            SET @evidence_ok = 1;
        IF @evidence_ok = 0 AND @die_id IS NOT NULL
            AND NOT EXISTS (SELECT 1 FROM maintenance.work_orders WHERE die_id = @die_id AND is_active = 1)
            SET @evidence_ok = 1;
    END

    IF @evidence_ok = 1
    BEGIN
        UPDATE quality.quality_gates SET status = 'passed', evaluated_at = SYSUTCDATETIME(), evaluated_by = @evaluated_by, evidence_doc_id = @evidence_doc WHERE id = @gate_id;
        SET @result = 'passed'; SET @message = N'Gate passed';
    END
    ELSE IF @force_override = 1 AND @override_reason IS NOT NULL
    BEGIN
        UPDATE quality.quality_gates SET status = 'overridden', evaluated_at = SYSUTCDATETIME(), evaluated_by = @evaluated_by, override_reason = @override_reason, override_by = @evaluated_by WHERE id = @gate_id;
        SET @result = 'overridden'; SET @message = N'Gate overridden';
    END
    ELSE
    BEGIN
        UPDATE quality.quality_gates SET status = 'blocked', evaluated_at = SYSUTCDATETIME(), evaluated_by = @evaluated_by WHERE id = @gate_id;
        SET @result = 'blocked'; SET @message = N'Gate blocked';
    END
END
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

-- ===========================================================================
-- BATCH 7 Ã¢â‚¬â€ PROC quality.sp_generate_iatf_doc_package
-- ===========================================================================
CREATE OR ALTER PROCEDURE [quality].[sp_generate_iatf_doc_package]
    @die_id        UNIQUEIDENTIFIER,
    @position_code VARCHAR(20) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    BEGIN TRY

        SELECT
            dc.id                 AS component_def_id,
            dc.position_code,
            dc.revision_code,
            dc.component_category,
            dc.wear_class,
            d.die_number,

            -- Plano aprobado mÃƒÂ¡s reciente
            dd.id                 AS drawing_id,
            dd.drawing_code,
            dd.revision           AS drawing_revision,
            dd.status             AS drawing_status,
            dd.file_path          AS drawing_file,
            dd.engineer_id        AS drawing_signed_by,
            dd.engineer_signed_at AS drawing_signed_at,
            dd.approved_at        AS drawing_approved_at,

            -- Certificado material
            mc.id                 AS mat_cert_id,
            mc.certificate_number AS mat_cert_number,
            mc.certificate_type   AS mat_cert_type,
            mc.certificate_date   AS mat_cert_date,
            mc.compliant          AS mat_cert_compliant,
            mc.file_path          AS mat_cert_file,

            -- Informe dimensional
            dr.id                 AS dim_report_id,
            dr.report_number      AS dim_report_number,
            dr.overall_result     AS dim_report_result,
            dr.inspection_date    AS dim_report_date,

            -- Certificado de lote
            lc.id                 AS lot_cert_id,
            lc.certificate_number AS lot_cert_number,
            lc.result             AS lot_cert_result,

            -- SemÃƒÂ¡foro IATF
            CASE
                WHEN dd.id IS NOT NULL
                 AND dd.status IN ('aprobado','approved')
                 AND dd.engineer_id IS NOT NULL
                 AND mc.id IS NOT NULL AND mc.compliant = 1
                 AND dr.id IS NOT NULL
                 AND dr.overall_result IN ('OK','conforme','PASS')
                THEN 'COMPLIANT'
                WHEN dd.id IS NOT NULL AND dd.status IN ('aprobado','approved')
                THEN 'PARTIAL'
                ELSE 'NON_COMPLIANT'
            END                   AS iatf_status

        FROM engineering.die_components dc
        INNER JOIN engineering.dies d ON d.id = dc.die_id
        LEFT JOIN engineering.die_drawings dd
            ON dd.component_def_id = dc.id
           AND dd.is_active = 1
           AND dd.status IN ('aprobado','approved')
           AND dd.superseded_by IS NULL
        LEFT JOIN engineering.material_certificates mc
            ON mc.raw_material_lot_id IN (
                   SELECT id FROM engineering.raw_material_lots
                   WHERE material_id = dc.material_id AND is_active = 1
               )
           AND mc.is_active = 1
        LEFT JOIN quality.dimensional_reports dr
            ON dr.component_def_id = dc.id
           AND dr.is_active = 1
        LEFT JOIN quality.lot_certificates lc
            ON lc.manufacturing_order_id IN (
                   SELECT DISTINCT mo.id
                   FROM maintenance.manufacturing_orders mo
                   WHERE mo.die_id = dc.die_id
               )
           AND lc.is_active = 1
        WHERE dc.die_id    = @die_id
          AND dc.is_active = 1
          AND (@position_code IS NULL OR dc.position_code = @position_code)
        ORDER BY dc.position_code, dc.revision_code;

    END TRY
    BEGIN CATCH
        INSERT INTO dbo.sp_error_log
            (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message)
        VALUES
            ('quality','sp_generate_iatf_doc_package',
             ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE());
        THROW;
    END CATCH
END;


GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE OR ALTER PROCEDURE quality.sp_generate_of_cascade
    @of_id UNIQUEIDENTIFIER,
    @created_by UNIQUEIDENTIFIER = NULL
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        
    SET NOCOUNT ON;

    DECLARE @of_number VARCHAR(30), @die_id UNIQUEIDENTIFIER,
            @press_line_id UNIQUEIDENTIFIER, @product_id UNIQUEIDENTIFIER,
            @customer_id UNIQUEIDENTIFIER;

    -- Read from manufacturing_orders (FK target)
    SELECT @of_number = of_number, @die_id = die_id,
           @press_line_id = press_line_id, @product_id = product_id,
           @customer_id = customer_id
    FROM maintenance.manufacturing_orders
    WHERE id = @of_id AND is_active = 1;

    IF @of_number IS NULL
    BEGIN
        DECLARE @err_msg3 NVARCHAR(200) = N'Manufacturing order not found: ' + CAST(@of_id AS NVARCHAR(50));
        THROW 50003, @err_msg3, 1;
    END

    DECLARE @header NVARCHAR(MAX) = (
        SELECT @of_number AS of_number,
               CAST(@die_id AS NVARCHAR(50)) AS die_id,
               CAST(@press_line_id AS NVARCHAR(50)) AS press_line_id,
               CAST(@product_id AS NVARCHAR(50)) AS product_id
        FOR JSON PATH, WITHOUT_ARRAY_WRAPPER
    );

    DECLARE @seq_val INT = NEXT VALUE FOR quality.seq_document_code;
    DECLARE @root_code VARCHAR(30) = 'OF-' + CAST(@seq_val AS VARCHAR(10));
    DECLARE @root_id UNIQUEIDENTIFIER = NEWID();

    INSERT INTO quality.document_chain (
        id, document_code, document_type, title, chain_level, chain_position,
        chain_root_id,
        of_id, die_id, machine_id, product_id, customer_id,
        header_snapshot, body_data, status, created_by
    )
    VALUES (
        @root_id, @root_code, 'of_produccion',
        N'OF Produccion - ' + @of_number,
        0, 1, @root_id, @of_id, @die_id, @press_line_id, @product_id, @customer_id,
        @header, '{"golpes_objetivo":0,"velocidad_gpm":0}',
        'activo', @created_by
    );

    EXEC quality.sp_cascade_generate_children @root_id, @created_by;

    SELECT dc.id, dc.document_code, dc.document_type, dc.title, dc.status,
           dc.chain_level, dc.chain_position, dc.parent_id, dc.chain_root_id
    FROM quality.document_chain dc
    WHERE (dc.chain_root_id = @root_id OR dc.id = @root_id) AND dc.is_active = 1
    ORDER BY dc.chain_level, dc.chain_position;

    END TRY
    BEGIN CATCH
        INSERT INTO dbo.sp_error_log (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message)
        VALUES ('quality', 'sp_generate_of_cascade', ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE());
        THROW;
    END CATCH
END
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE OR ALTER PROCEDURE quality.sp_generate_of_gates
    @of_id      UNIQUEIDENTIFIER,
    @company_id UNIQUEIDENTIFIER
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        INSERT INTO quality.quality_gates (company_id, entity_type, entity_id, gate_code, gate_name,
            gate_level, gate_order, status, required_for_production)
        SELECT @company_id, 'of', @of_id, gd.gate_code, gd.gate_name,
               gd.gate_level, gd.gate_order, 'pending', gd.required_for_production
        FROM quality.gate_definitions gd
        WHERE gd.is_active = 1 AND gd.entity_types LIKE '%of%'
          AND NOT EXISTS (SELECT 1 FROM quality.quality_gates qg
                          WHERE qg.entity_id = @of_id AND qg.gate_code = gd.gate_code);
    END TRY
    BEGIN CATCH
        INSERT INTO dbo.sp_error_log (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message, params_json, company_id)
        VALUES ('quality', 'sp_generate_of_gates', ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE(),
                CONCAT(N'{"of_id":"', CAST(@of_id AS NVARCHAR(36)), N'"}'), @company_id);
        THROW;
    END CATCH
END;

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

-- Fix sp_generate_ot_cascade: pre-generate root_id to avoid NULL chain_root_id
CREATE OR ALTER PROCEDURE quality.sp_generate_ot_cascade
    @wo_id UNIQUEIDENTIFIER,
    @created_by UNIQUEIDENTIFIER = NULL
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        
    SET NOCOUNT ON;

    DECLARE @die_id UNIQUEIDENTIFIER, @wo_number VARCHAR(30),
            @assigned_to UNIQUEIDENTIFIER, @machine_id UNIQUEIDENTIFIER,
            @maintenance_type VARCHAR(50), @scheduled_date DATETIME2;

    SELECT @die_id = die_id, @wo_number = wo_number,
           @assigned_to = assigned_to, @machine_id = machine_id,
           @maintenance_type = maintenance_type, @scheduled_date = scheduled_date
    FROM maintenance.work_orders
    WHERE id = @wo_id AND is_active = 1;

    IF @wo_number IS NULL
    BEGIN
        DECLARE @err_msg2 NVARCHAR(200) = N'Work order not found: ' + CAST(@wo_id AS NVARCHAR(50));
        THROW 50002, @err_msg2, 1;
    END

    DECLARE @root_type VARCHAR(40) = 'ot_mecanizado';
    IF @maintenance_type NOT IN ('mecanizado', 'fabricacion', 'nuevo')
        SET @root_type = 'ot_mantenimiento';

    DECLARE @header NVARCHAR(MAX) = (
        SELECT @wo_number AS wo_number,
               CAST(@die_id AS NVARCHAR(50)) AS die_id,
               CAST(@assigned_to AS NVARCHAR(50)) AS assigned_to,
               CAST(@machine_id AS NVARCHAR(50)) AS machine_id,
               @maintenance_type AS maintenance_type,
               FORMAT(@scheduled_date, 'yyyy-MM-dd') AS scheduled_date
        FOR JSON PATH, WITHOUT_ARRAY_WRAPPER
    );

    DECLARE @seq_val INT = NEXT VALUE FOR quality.seq_document_code;
    DECLARE @root_code VARCHAR(30) = CASE WHEN @root_type = 'ot_mecanizado' THEN 'OT-' ELSE 'OTM-' END + CAST(@seq_val AS VARCHAR(10));
    DECLARE @root_id UNIQUEIDENTIFIER = NEWID();

    INSERT INTO quality.document_chain (
        id, document_code, document_type, title, chain_level, chain_position,
        chain_root_id,
        wo_id, die_id, machine_id, operator_id,
        header_snapshot, body_data, status, created_by
    )
    VALUES (
        @root_id, @root_code, @root_type,
        CASE WHEN @root_type = 'ot_mecanizado' THEN N'OT Mecanizado' ELSE N'OT Mantenimiento' END + N' - ' + @wo_number,
        0, 1, @root_id, @wo_id, @die_id, @machine_id, @assigned_to,
        @header, '{"sections":["datos_generales","componentes","planificacion"]}',
        'activo', @created_by
    );

    EXEC quality.sp_cascade_generate_children @root_id, @created_by;

    DECLARE @hr_id UNIQUEIDENTIFIER;
    DECLARE hr_cursor CURSOR LOCAL FAST_FORWARD FOR
        SELECT id FROM quality.document_chain
        WHERE parent_id = @root_id AND document_type = 'hoja_ruta' AND is_active = 1;

    OPEN hr_cursor;
    FETCH NEXT FROM hr_cursor INTO @hr_id;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        EXEC quality.sp_cascade_generate_children @hr_id, @created_by;
        FETCH NEXT FROM hr_cursor INTO @hr_id;
    END
    CLOSE hr_cursor;
    DEALLOCATE hr_cursor;

    SELECT dc.id, dc.document_code, dc.document_type, dc.title, dc.status,
           dc.chain_level, dc.chain_position, dc.parent_id, dc.chain_root_id
    FROM quality.document_chain dc
    WHERE (dc.chain_root_id = @root_id OR dc.id = @root_id) AND dc.is_active = 1
    ORDER BY dc.chain_level, dc.chain_position;

    END TRY
    BEGIN CATCH
        INSERT INTO dbo.sp_error_log (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message)
        VALUES ('quality', 'sp_generate_ot_cascade', ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE());
        THROW;
    END CATCH
END
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

-- Adaptado al esquema real de quality.vision_inspections (preexistente, distinto de V248)
CREATE OR ALTER PROCEDURE quality.sp_ingest_vision_inspection
    @inspection_code    NVARCHAR(50)     = NULL,
    @session_id         UNIQUEIDENTIFIER = NULL,
    @machine_id         UNIQUEIDENTIFIER = NULL,
    @die_id             UNIQUEIDENTIFIER = NULL,
    @ai_model           NVARCHAR(100)    = NULL,
    @ai_confidence_pct  DECIMAL(5,2)     = NULL,
    @defects_found_json NVARCHAR(MAX)    = NULL,
    @defect_count       INT              = 0,
    @decision           NVARCHAR(20)     = NULL,
    @company_id         UNIQUEIDENTIFIER = NULL
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        
    SET NOCOUNT ON;

    DECLARE @id UNIQUEIDENTIFIER = NEWID();

    -- Map al esquema real existente
    INSERT INTO quality.vision_inspections
        (id, die_id, work_order_id, image_path, model_used, confidence_pct,
         defects_found, defect_details, verdict, inspection_type,
         inspected_at, company_id, created_at, is_active)
    VALUES
        (@id, @die_id, @session_id, NULL, @ai_model, @ai_confidence_pct,
         @defect_count, @defects_found_json, @decision, 'vision_ai',
         SYSUTCDATETIME(), @company_id, SYSUTCDATETIME(), 1);

    IF @decision = 'failed' AND @machine_id IS NOT NULL
    BEGIN
        DECLARE @msg NVARCHAR(500) = CONCAT(N'Vision IA: ', CAST(@defect_count AS NVARCHAR(10)), N' defectos detectados');
        DECLARE @dept_id UNIQUEIDENTIFIER = (SELECT department_id FROM master.machines WHERE id = @machine_id);
        INSERT INTO visual_management.andon_events
            (machine_id, company_id, event_category, urgency, message, related_session_id, department_id)
        VALUES
            (@machine_id, @company_id, 'quality_issue', 'high', @msg, @session_id, @dept_id);
    END

    SELECT @id AS inspection_id;

    END TRY
    BEGIN CATCH
        INSERT INTO dbo.sp_error_log (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message)
        VALUES ('quality', 'sp_ingest_vision_inspection', ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE());
        THROW;
    END CATCH
END
GO

-- ##### POLITICAS RLS (IF NOT EXISTS + EXEC) #####
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_block_calibration_records')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_block_calibration_records] 
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[calibration_records]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_block_component_measurements')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_block_component_measurements] 
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[component_measurements]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_quality_amfe_documents')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_quality_amfe_documents] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[amfe_documents]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_quality_aql_inspections')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_quality_aql_inspections] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[aql_inspections]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_quality_audit_program_lines')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_quality_audit_program_lines] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[audit_program_lines],
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[audit_program_lines] AFTER INSERT,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[audit_program_lines] AFTER UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[audit_program_lines] BEFORE UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[audit_program_lines] BEFORE DELETE
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_quality_audit_programs')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_quality_audit_programs] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[audit_programs],
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[audit_programs] AFTER INSERT,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[audit_programs] AFTER UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[audit_programs] BEFORE UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[audit_programs] BEFORE DELETE
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_quality_capability_studies')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_quality_capability_studies] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[capability_studies]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_quality_certificates')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_quality_certificates] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[certificates]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_quality_control_measurements')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_quality_control_measurements] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[control_measurements]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_quality_control_plan_headers')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_quality_control_plan_headers] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[control_plan_headers]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_quality_control_plans')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_quality_control_plans] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[control_plans]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_quality_corrective_actions')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_quality_corrective_actions] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[corrective_actions]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_quality_customer_claims')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_quality_customer_claims] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[customer_claims]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_quality_customer_satisfaction')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_quality_customer_satisfaction] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[customer_satisfaction]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_quality_die_quality_incidents')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_quality_die_quality_incidents] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[die_quality_incidents]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_quality_dimensional_reports')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_quality_dimensional_reports] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[dimensional_reports]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_quality_document_chain')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_quality_document_chain] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[document_chain]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_quality_eight_d_workflow')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_quality_eight_d_workflow] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[eight_d_workflow]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_quality_fmea_headers')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_quality_fmea_headers] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[fmea_headers]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_quality_homologation_checklists')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_quality_homologation_checklists] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[homologation_checklists]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_quality_incoming_inspections')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_quality_incoming_inspections] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[incoming_inspections]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_quality_internal_audits')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_quality_internal_audits] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[internal_audits],
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[internal_audits] AFTER INSERT,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[internal_audits] AFTER UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[internal_audits] BEFORE UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[internal_audits] BEFORE DELETE
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_quality_lab_accreditations')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_quality_lab_accreditations] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[lab_accreditations]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_quality_layered_process_audits')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_quality_layered_process_audits] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[layered_process_audits],
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[layered_process_audits] AFTER INSERT,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[layered_process_audits] AFTER UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[layered_process_audits] BEFORE UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[layered_process_audits] BEFORE DELETE
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_quality_lot_certificates')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_quality_lot_certificates] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[lot_certificates]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_quality_lpa_items')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_quality_lpa_items] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[lpa_items],
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[lpa_items] AFTER INSERT,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[lpa_items] AFTER UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[lpa_items] BEFORE UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[lpa_items] BEFORE DELETE
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_quality_management_review_actions')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_quality_management_review_actions] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[management_review_actions],
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[management_review_actions] AFTER INSERT,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[management_review_actions] AFTER UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[management_review_actions] BEFORE UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[management_review_actions] BEFORE DELETE
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_quality_management_reviews')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_quality_management_reviews] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[management_reviews],
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[management_reviews] AFTER INSERT,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[management_reviews] AFTER UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[management_reviews] BEFORE UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[management_reviews] BEFORE DELETE
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_quality_msa_studies')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_quality_msa_studies] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[msa_studies]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_quality_non_conformances')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_quality_non_conformances] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[non_conformances]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_quality_non_conformities')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_quality_non_conformities] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[non_conformities]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_quality_ppap_submissions')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_quality_ppap_submissions] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[ppap_submissions]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_quality_problem_reports_8d')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_quality_problem_reports_8d] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[problem_reports_8d]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_quality_product_audit_characteristics')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_quality_product_audit_characteristics] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[product_audit_characteristics],
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[product_audit_characteristics] AFTER INSERT,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[product_audit_characteristics] AFTER UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[product_audit_characteristics] BEFORE UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[product_audit_characteristics] BEFORE DELETE
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_quality_product_audits')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_quality_product_audits] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[product_audits],
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[product_audits] AFTER INSERT,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[product_audits] AFTER UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[product_audits] BEFORE UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[product_audits] BEFORE DELETE
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_quality_production_registers')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_quality_production_registers] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[production_registers]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_quality_quality_gates')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_quality_quality_gates] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[quality_gates]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_quality_quality_holds')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_quality_quality_holds] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[quality_holds],
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[quality_holds] AFTER INSERT,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[quality_holds] AFTER UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[quality_holds] BEFORE UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[quality_holds] BEFORE DELETE
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_quality_quality_objectives')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_quality_quality_objectives] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[quality_objectives],
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[quality_objectives] AFTER INSERT,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[quality_objectives] AFTER UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[quality_objectives] BEFORE UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[quality_objectives] BEFORE DELETE
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_quality_sgc_risk_register')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_quality_sgc_risk_register] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[sgc_risk_register],
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[sgc_risk_register] AFTER INSERT,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[sgc_risk_register] AFTER UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[sgc_risk_register] BEFORE UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[sgc_risk_register] BEFORE DELETE
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_quality_spc_charts')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_quality_spc_charts] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[spc_charts]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_quality_spc_measurements')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_quality_spc_measurements] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[spc_measurements]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_quality_vda_audit_summary')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_quality_vda_audit_summary] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[vda_audit_summary],
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[vda_audit_summary] AFTER INSERT,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[vda_audit_summary] AFTER UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[vda_audit_summary] BEFORE UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[vda_audit_summary] BEFORE DELETE
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_quality_vda65_product_audits')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_quality_vda65_product_audits] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[vda65_product_audits]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_quality_vision_inspections')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_quality_vision_inspections] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[vision_inspections]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_quality_vision_stations')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_quality_vision_stations] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[vision_stations]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_demo_quality_aql_sample_table')
EXEC('CREATE SECURITY POLICY [quality].[sp_demo_quality_aql_sample_table] 
ADD FILTER PREDICATE [dbo].[fn_demo_filter]([is_demo_data]) ON [quality].[aql_sample_table]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_ppap_retention_overrides')
EXEC('CREATE SECURITY POLICY [quality].[sp_rls_ppap_retention_overrides] 
ADD FILTER PREDICATE [dbo].[fn_rls_dept_company_demo]([department_id],[company_id],[is_demo_data]) ON [quality].[ppap_retention_overrides],
ADD BLOCK PREDICATE [dbo].[fn_rls_dept_company_demo]([department_id],[company_id],[is_demo_data]) ON [quality].[ppap_retention_overrides] AFTER INSERT,
ADD BLOCK PREDICATE [dbo].[fn_rls_dept_company_demo]([department_id],[company_id],[is_demo_data]) ON [quality].[ppap_retention_overrides] AFTER UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_dept_company_demo]([department_id],[company_id],[is_demo_data]) ON [quality].[ppap_retention_overrides] BEFORE UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_dept_company_demo]([department_id],[company_id],[is_demo_data]) ON [quality].[ppap_retention_overrides] BEFORE DELETE
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_quality_production_runs')
EXEC('CREATE SECURITY POLICY [quality].[sp_rls_quality_production_runs] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[production_runs],
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[production_runs] AFTER INSERT,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[production_runs] AFTER UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[production_runs] BEFORE UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[production_runs] BEFORE DELETE
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_quality_production_stops')
EXEC('CREATE SECURITY POLICY [quality].[sp_rls_quality_production_stops] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[production_stops],
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[production_stops] AFTER INSERT,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[production_stops] AFTER UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[production_stops] BEFORE UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [quality].[production_stops] BEFORE DELETE
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_run_at_rate_cards')
EXEC('CREATE SECURITY POLICY [quality].[sp_rls_run_at_rate_cards] 
ADD FILTER PREDICATE [dbo].[fn_rls_dept_company_demo]([department_id],[company_id],[is_demo_data]) ON [quality].[run_at_rate_cards],
ADD BLOCK PREDICATE [dbo].[fn_rls_dept_company_demo]([department_id],[company_id],[is_demo_data]) ON [quality].[run_at_rate_cards] AFTER INSERT,
ADD BLOCK PREDICATE [dbo].[fn_rls_dept_company_demo]([department_id],[company_id],[is_demo_data]) ON [quality].[run_at_rate_cards] AFTER UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_dept_company_demo]([department_id],[company_id],[is_demo_data]) ON [quality].[run_at_rate_cards] BEFORE UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_dept_company_demo]([department_id],[company_id],[is_demo_data]) ON [quality].[run_at_rate_cards] BEFORE DELETE
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
