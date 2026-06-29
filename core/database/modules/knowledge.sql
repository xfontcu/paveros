/* ============================================================================
   MODULO: knowledge  —  archivo canonico (enjambre mitocondrial: 1 .sql por modulo)
   Generado FIELMENTE desde [PaverBD_STAGING] (la BD es la fuente de verdad) via SMO + RLS.
   Idempotente: tablas/vistas/funcs/triggers IF NOT EXISTS; procs CREATE OR ALTER;
   RLS IF NOT EXISTS + EXEC. APLICAR: sqlcmd -S localhost -E -d [PaverBD_STAGING] -I -f 65001 -b -i <archivo>
   Tras re-aplicar: re-baselinear dome_sentry de los procs cambiados.
   Inventario: 15 tablas, 3 vistas, 0 funcs, 0 procs, 4 RLS.
   Dependencias cruzadas (otros modulos) NO se crean aqui. Histórico = migration_history.
   ============================================================================ */
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO
-- ##### TABLAS (15) — IF NOT EXISTS + DRI/indices/triggers #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[acta_decisions]') AND type in (N'U'))
BEGIN
CREATE TABLE [knowledge].[acta_decisions](
	[id] [uniqueidentifier] NOT NULL,
	[meeting_id] [uniqueidentifier] NOT NULL,
	[decision_text] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[decision_domain] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[generated_entry_id] [uniqueidentifier] NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [uniqueidentifier] NOT NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [pk_acta_decisions] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[knowledge].[acta_decisions]') AND name = N'ix_acd_meeting')
CREATE NONCLUSTERED INDEX [ix_acd_meeting] ON [knowledge].[acta_decisions]
(
	[meeting_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[knowledge].[acta_decisions]') AND name = N'IX_acta_decisions_created_by')
CREATE NONCLUSTERED INDEX [IX_acta_decisions_created_by] ON [knowledge].[acta_decisions]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[knowledge].[acta_decisions]') AND name = N'IX_acta_decisions_generated_entry_id')
CREATE NONCLUSTERED INDEX [IX_acta_decisions_generated_entry_id] ON [knowledge].[acta_decisions]
(
	[generated_entry_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__acta_decisio__id__272FB2E8]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[acta_decisions] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__acta_deci__creat__2823D721]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[acta_decisions] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__acta_deci__modif__42F00952]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[acta_decisions] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[fk_acd_created_by]') AND parent_object_id = OBJECT_ID(N'[knowledge].[acta_decisions]'))
ALTER TABLE [knowledge].[acta_decisions]  WITH CHECK ADD  CONSTRAINT [fk_acd_created_by] FOREIGN KEY([created_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[fk_acd_created_by]') AND parent_object_id = OBJECT_ID(N'[knowledge].[acta_decisions]'))
ALTER TABLE [knowledge].[acta_decisions] CHECK CONSTRAINT [fk_acd_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[fk_acd_entry]') AND parent_object_id = OBJECT_ID(N'[knowledge].[acta_decisions]'))
ALTER TABLE [knowledge].[acta_decisions]  WITH CHECK ADD  CONSTRAINT [fk_acd_entry] FOREIGN KEY([generated_entry_id])
REFERENCES [knowledge].[entries] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[fk_acd_entry]') AND parent_object_id = OBJECT_ID(N'[knowledge].[acta_decisions]'))
ALTER TABLE [knowledge].[acta_decisions] CHECK CONSTRAINT [fk_acd_entry]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[fk_acd_meeting]') AND parent_object_id = OBJECT_ID(N'[knowledge].[acta_decisions]'))
ALTER TABLE [knowledge].[acta_decisions]  WITH CHECK ADD  CONSTRAINT [fk_acd_meeting] FOREIGN KEY([meeting_id])
REFERENCES [knowledge].[meetings] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[fk_acd_meeting]') AND parent_object_id = OBJECT_ID(N'[knowledge].[acta_decisions]'))
ALTER TABLE [knowledge].[acta_decisions] CHECK CONSTRAINT [fk_acd_meeting]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[ck_acd_domain]') AND parent_object_id = OBJECT_ID(N'[knowledge].[acta_decisions]'))
ALTER TABLE [knowledge].[acta_decisions]  WITH CHECK ADD  CONSTRAINT [ck_acd_domain] CHECK  (([decision_domain]='general' OR [decision_domain]='logistica' OR [decision_domain]='produccion' OR [decision_domain]='calidad' OR [decision_domain]='comercial' OR [decision_domain]='mantenimiento' OR [decision_domain]='mecanizado' OR [decision_domain]='fabricacion' OR [decision_domain]='diseno'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[ck_acd_domain]') AND parent_object_id = OBJECT_ID(N'[knowledge].[acta_decisions]'))
ALTER TABLE [knowledge].[acta_decisions] CHECK CONSTRAINT [ck_acd_domain]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[knowledge].[tr_acta_decisions_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_acta_decisions_audit] ON [knowledge].[acta_decisions]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = ''UPDATE''
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = ''INSERT''
        ELSE
            SET @operation = ''DELETE''

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES (''acta_decisions'', ''knowledge'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [knowledge].[acta_decisions] ENABLE TRIGGER [tr_acta_decisions_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[knowledge].[TR_acta_decisions_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [knowledge].[TR_acta_decisions_modified_at] ON [knowledge].[acta_decisions] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [knowledge].[acta_decisions] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [knowledge].[acta_decisions] ENABLE TRIGGER [TR_acta_decisions_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[knowledge].[trg_audit_knowledge_acta_decisions]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_knowledge_acta_decisions] ON [knowledge].[acta_decisions]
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
                    ''knowledge.acta_decisions'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [knowledge].[acta_decisions] ENABLE TRIGGER [trg_audit_knowledge_acta_decisions]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[action_items]') AND type in (N'U'))
BEGIN
CREATE TABLE [knowledge].[action_items](
	[id] [uniqueidentifier] NOT NULL,
	[title] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[priority] [nvarchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[status] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[source_table] [nvarchar](128) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[source_id] [nvarchar](64) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[assigned_to_staff_id] [uniqueidentifier] NULL,
	[metadata_json] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[is_demo_data] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](128) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[modified_by] [nvarchar](128) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [PK_knowledge_action_items] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[knowledge].[action_items]') AND name = N'IX_kai_assigned')
CREATE NONCLUSTERED INDEX [IX_kai_assigned] ON [knowledge].[action_items]
(
	[assigned_to_staff_id] ASC,
	[status] ASC
)
WHERE ([assigned_to_staff_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[knowledge].[action_items]') AND name = N'IX_kai_company')
CREATE NONCLUSTERED INDEX [IX_kai_company] ON [knowledge].[action_items]
(
	[company_id] ASC,
	[status] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[knowledge].[action_items]') AND name = N'IX_kai_dashboard')
CREATE NONCLUSTERED INDEX [IX_kai_dashboard] ON [knowledge].[action_items]
(
	[status] ASC,
	[priority] ASC,
	[created_at] DESC
)
INCLUDE([title],[assigned_to_staff_id]) 
WHERE ([status] IN (N'open', N'in_progress'))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[knowledge].[action_items]') AND name = N'IX_kai_source_lookup')
CREATE NONCLUSTERED INDEX [IX_kai_source_lookup] ON [knowledge].[action_items]
(
	[source_id] ASC,
	[source_table] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[knowledge].[action_items]') AND name = N'IX_kai_source_status')
CREATE NONCLUSTERED INDEX [IX_kai_source_status] ON [knowledge].[action_items]
(
	[source_table] ASC,
	[status] ASC
)
INCLUDE([priority],[source_id]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF_kai_id]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[action_items] ADD  CONSTRAINT [DF_kai_id]  DEFAULT (newid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF_kai_status]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[action_items] ADD  CONSTRAINT [DF_kai_status]  DEFAULT (N'open') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF_kai_is_active]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[action_items] ADD  CONSTRAINT [DF_kai_is_active]  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF_kai_is_demo]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[action_items] ADD  CONSTRAINT [DF_kai_is_demo]  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF_kai_created_at]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[action_items] ADD  CONSTRAINT [DF_kai_created_at]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF_kai_modified_at]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[action_items] ADD  CONSTRAINT [DF_kai_modified_at]  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[CK_kai_metadata_isjson]') AND parent_object_id = OBJECT_ID(N'[knowledge].[action_items]'))
ALTER TABLE [knowledge].[action_items]  WITH CHECK ADD  CONSTRAINT [CK_kai_metadata_isjson] CHECK  (([metadata_json] IS NULL OR isjson([metadata_json])=(1)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[CK_kai_metadata_isjson]') AND parent_object_id = OBJECT_ID(N'[knowledge].[action_items]'))
ALTER TABLE [knowledge].[action_items] CHECK CONSTRAINT [CK_kai_metadata_isjson]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[CK_kai_priority]') AND parent_object_id = OBJECT_ID(N'[knowledge].[action_items]'))
ALTER TABLE [knowledge].[action_items]  WITH CHECK ADD  CONSTRAINT [CK_kai_priority] CHECK  (([priority]=N'P4' OR [priority]=N'P3' OR [priority]=N'P2' OR [priority]=N'P1' OR [priority]=N'P0'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[CK_kai_priority]') AND parent_object_id = OBJECT_ID(N'[knowledge].[action_items]'))
ALTER TABLE [knowledge].[action_items] CHECK CONSTRAINT [CK_kai_priority]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[CK_kai_resolved_status]') AND parent_object_id = OBJECT_ID(N'[knowledge].[action_items]'))
ALTER TABLE [knowledge].[action_items]  WITH CHECK ADD  CONSTRAINT [CK_kai_resolved_status] CHECK  (([status]=N'dismissed' OR [status]=N'closed' OR [status]=N'resolved' OR ([status]=N'in_progress' OR [status]=N'open')))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[CK_kai_resolved_status]') AND parent_object_id = OBJECT_ID(N'[knowledge].[action_items]'))
ALTER TABLE [knowledge].[action_items] CHECK CONSTRAINT [CK_kai_resolved_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[CK_kai_status]') AND parent_object_id = OBJECT_ID(N'[knowledge].[action_items]'))
ALTER TABLE [knowledge].[action_items]  WITH CHECK ADD  CONSTRAINT [CK_kai_status] CHECK  (([status]=N'dismissed' OR [status]=N'closed' OR [status]=N'resolved' OR [status]=N'in_progress' OR [status]=N'open'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[CK_kai_status]') AND parent_object_id = OBJECT_ID(N'[knowledge].[action_items]'))
ALTER TABLE [knowledge].[action_items] CHECK CONSTRAINT [CK_kai_status]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[knowledge].[trg_audit_knowledge_action_items]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [knowledge].[trg_audit_knowledge_action_items] ON [knowledge].[action_items]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''knowledge.action_items'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [knowledge].[action_items] ENABLE TRIGGER [trg_audit_knowledge_action_items]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[entries]') AND type in (N'U'))
BEGIN
CREATE TABLE [knowledge].[entries](
	[id] [uniqueidentifier] NOT NULL,
	[title] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[content] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[domain] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[category] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[severity] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[source_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[source_id] [uniqueidentifier] NULL,
	[verified_by] [uniqueidentifier] NULL,
	[verified_at] [datetime2](3) NULL,
	[is_verified] [bit] NOT NULL,
	[view_count] [int] NOT NULL,
	[usefulness_score] [decimal](3, 1) NULL,
	[rating_count] [int] NOT NULL,
	[search_tags] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [uniqueidentifier] NOT NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[modified_by] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
 CONSTRAINT [pk_knowledge_entries] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[knowledge].[entries]') AND name = N'IX_entries_created_by')
CREATE NONCLUSTERED INDEX [IX_entries_created_by] ON [knowledge].[entries]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[knowledge].[entries]') AND name = N'IX_entries_verified_by')
CREATE NONCLUSTERED INDEX [IX_entries_verified_by] ON [knowledge].[entries]
(
	[verified_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[knowledge].[entries]') AND name = N'ix_ke_category')
CREATE NONCLUSTERED INDEX [ix_ke_category] ON [knowledge].[entries]
(
	[category] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[knowledge].[entries]') AND name = N'ix_ke_company')
CREATE NONCLUSTERED INDEX [ix_ke_company] ON [knowledge].[entries]
(
	[company_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[knowledge].[entries]') AND name = N'ix_ke_domain')
CREATE NONCLUSTERED INDEX [ix_ke_domain] ON [knowledge].[entries]
(
	[domain] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[knowledge].[entries]') AND name = N'ix_ke_score')
CREATE NONCLUSTERED INDEX [ix_ke_score] ON [knowledge].[entries]
(
	[usefulness_score] DESC
)
WHERE ([is_active]=(1) AND [usefulness_score] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[knowledge].[entries]') AND name = N'ix_ke_source')
CREATE NONCLUSTERED INDEX [ix_ke_source] ON [knowledge].[entries]
(
	[source_type] ASC,
	[source_id] ASC
)
WHERE ([source_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[knowledge].[entries]') AND name = N'ix_ke_verified')
CREATE NONCLUSTERED INDEX [ix_ke_verified] ON [knowledge].[entries]
(
	[is_verified] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__entries__id__44F51FF9]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[entries] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__entries__severit__45E94432]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[entries] ADD  DEFAULT ('informativa') FOR [severity]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__entries__source___46DD686B]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[entries] ADD  DEFAULT ('manual') FOR [source_type]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__entries__is_veri__47D18CA4]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[entries] ADD  DEFAULT ((0)) FOR [is_verified]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__entries__view_co__48C5B0DD]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[entries] ADD  DEFAULT ((0)) FOR [view_count]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__entries__rating___49B9D516]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[entries] ADD  DEFAULT ((0)) FOR [rating_count]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__entries__created__4AADF94F]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[entries] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__entries__modifie__4BA21D88]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[entries] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__entries__is_acti__4C9641C1]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[entries] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[fk_ke_created_by]') AND parent_object_id = OBJECT_ID(N'[knowledge].[entries]'))
ALTER TABLE [knowledge].[entries]  WITH CHECK ADD  CONSTRAINT [fk_ke_created_by] FOREIGN KEY([created_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[fk_ke_created_by]') AND parent_object_id = OBJECT_ID(N'[knowledge].[entries]'))
ALTER TABLE [knowledge].[entries] CHECK CONSTRAINT [fk_ke_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[fk_ke_verified_by]') AND parent_object_id = OBJECT_ID(N'[knowledge].[entries]'))
ALTER TABLE [knowledge].[entries]  WITH CHECK ADD  CONSTRAINT [fk_ke_verified_by] FOREIGN KEY([verified_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[fk_ke_verified_by]') AND parent_object_id = OBJECT_ID(N'[knowledge].[entries]'))
ALTER TABLE [knowledge].[entries] CHECK CONSTRAINT [fk_ke_verified_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[FK_knowledge_entries_company]') AND parent_object_id = OBJECT_ID(N'[knowledge].[entries]'))
ALTER TABLE [knowledge].[entries]  WITH CHECK ADD  CONSTRAINT [FK_knowledge_entries_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[FK_knowledge_entries_company]') AND parent_object_id = OBJECT_ID(N'[knowledge].[entries]'))
ALTER TABLE [knowledge].[entries] CHECK CONSTRAINT [FK_knowledge_entries_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[CK_entries_rating_count_nonneg]') AND parent_object_id = OBJECT_ID(N'[knowledge].[entries]'))
ALTER TABLE [knowledge].[entries]  WITH CHECK ADD  CONSTRAINT [CK_entries_rating_count_nonneg] CHECK  (([rating_count] IS NULL OR [rating_count]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[CK_entries_rating_count_nonneg]') AND parent_object_id = OBJECT_ID(N'[knowledge].[entries]'))
ALTER TABLE [knowledge].[entries] CHECK CONSTRAINT [CK_entries_rating_count_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[CK_entries_view_count_nonneg]') AND parent_object_id = OBJECT_ID(N'[knowledge].[entries]'))
ALTER TABLE [knowledge].[entries]  WITH CHECK ADD  CONSTRAINT [CK_entries_view_count_nonneg] CHECK  (([view_count] IS NULL OR [view_count]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[CK_entries_view_count_nonneg]') AND parent_object_id = OBJECT_ID(N'[knowledge].[entries]'))
ALTER TABLE [knowledge].[entries] CHECK CONSTRAINT [CK_entries_view_count_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[ck_ke_category]') AND parent_object_id = OBJECT_ID(N'[knowledge].[entries]'))
ALTER TABLE [knowledge].[entries]  WITH CHECK ADD  CONSTRAINT [ck_ke_category] CHECK  (([category]='leccion_aprendida' OR [category]='mejora' OR [category]='advertencia' OR [category]='procedimiento' OR [category]='decision' OR [category]='truco' OR [category]='error_recurrente' OR [category]='solucion'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[ck_ke_category]') AND parent_object_id = OBJECT_ID(N'[knowledge].[entries]'))
ALTER TABLE [knowledge].[entries] CHECK CONSTRAINT [ck_ke_category]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[ck_ke_domain]') AND parent_object_id = OBJECT_ID(N'[knowledge].[entries]'))
ALTER TABLE [knowledge].[entries]  WITH CHECK ADD  CONSTRAINT [ck_ke_domain] CHECK  (([domain]='general' OR [domain]='logistica' OR [domain]='produccion' OR [domain]='calidad' OR [domain]='comercial' OR [domain]='mantenimiento' OR [domain]='mecanizado' OR [domain]='fabricacion' OR [domain]='diseno'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[ck_ke_domain]') AND parent_object_id = OBJECT_ID(N'[knowledge].[entries]'))
ALTER TABLE [knowledge].[entries] CHECK CONSTRAINT [ck_ke_domain]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[ck_ke_score]') AND parent_object_id = OBJECT_ID(N'[knowledge].[entries]'))
ALTER TABLE [knowledge].[entries]  WITH CHECK ADD  CONSTRAINT [ck_ke_score] CHECK  (([usefulness_score] IS NULL OR [usefulness_score]>=(1.0) AND [usefulness_score]<=(5.0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[ck_ke_score]') AND parent_object_id = OBJECT_ID(N'[knowledge].[entries]'))
ALTER TABLE [knowledge].[entries] CHECK CONSTRAINT [ck_ke_score]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[ck_ke_severity]') AND parent_object_id = OBJECT_ID(N'[knowledge].[entries]'))
ALTER TABLE [knowledge].[entries]  WITH CHECK ADD  CONSTRAINT [ck_ke_severity] CHECK  (([severity]='critica' OR [severity]='importante' OR [severity]='informativa'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[ck_ke_severity]') AND parent_object_id = OBJECT_ID(N'[knowledge].[entries]'))
ALTER TABLE [knowledge].[entries] CHECK CONSTRAINT [ck_ke_severity]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[ck_ke_source]') AND parent_object_id = OBJECT_ID(N'[knowledge].[entries]'))
ALTER TABLE [knowledge].[entries]  WITH CHECK ADD  CONSTRAINT [ck_ke_source] CHECK  (([source_type]='importacion' OR [source_type]='ia' OR [source_type]='cambio_diseno' OR [source_type]='reunion' OR [source_type]='cierre_incidencia' OR [source_type]='cierre_ot' OR [source_type]='manual'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[ck_ke_source]') AND parent_object_id = OBJECT_ID(N'[knowledge].[entries]'))
ALTER TABLE [knowledge].[entries] CHECK CONSTRAINT [ck_ke_source]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[knowledge].[tr_entries_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_entries_audit] ON [knowledge].[entries]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = ''UPDATE''
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = ''INSERT''
        ELSE
            SET @operation = ''DELETE''

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES (''entries'', ''knowledge'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [knowledge].[entries] ENABLE TRIGGER [tr_entries_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[knowledge].[TR_entries_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [knowledge].[TR_entries_modified_at] ON [knowledge].[entries] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [knowledge].[entries] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [knowledge].[entries] ENABLE TRIGGER [TR_entries_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[knowledge].[trg_audit_knowledge_entries]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_knowledge_entries] ON [knowledge].[entries]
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
                    ''knowledge.entries'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [knowledge].[entries] ENABLE TRIGGER [trg_audit_knowledge_entries]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[entry_attachments]') AND type in (N'U'))
BEGIN
CREATE TABLE [knowledge].[entry_attachments](
	[id] [uniqueidentifier] NOT NULL,
	[entry_id] [uniqueidentifier] NOT NULL,
	[file_path] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[file_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[file_extension] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[file_size_bytes] [bigint] NULL,
	[mime_type] [varchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[sha256_hash] [char](64) COLLATE Modern_Spanish_CI_AS NULL,
	[attachment_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NULL,
	[uploaded_by] [uniqueidentifier] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [pk_ke_attachments] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[knowledge].[entry_attachments]') AND name = N'IX_entry_attachments_uploaded_by')
CREATE NONCLUSTERED INDEX [IX_entry_attachments_uploaded_by] ON [knowledge].[entry_attachments]
(
	[uploaded_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[knowledge].[entry_attachments]') AND name = N'ix_kea_entry')
CREATE NONCLUSTERED INDEX [ix_kea_entry] ON [knowledge].[entry_attachments]
(
	[entry_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__entry_attach__id__646DCB52]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[entry_attachments] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__entry_att__attac__6561EF8B]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[entry_attachments] ADD  DEFAULT ('documento') FOR [attachment_type]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__entry_att__creat__665613C4]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[entry_attachments] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__entry_att__is_ac__674A37FD]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[entry_attachments] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__entry_att__modif__24016DDE]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[entry_attachments] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[fk_kea_entry]') AND parent_object_id = OBJECT_ID(N'[knowledge].[entry_attachments]'))
ALTER TABLE [knowledge].[entry_attachments]  WITH CHECK ADD  CONSTRAINT [fk_kea_entry] FOREIGN KEY([entry_id])
REFERENCES [knowledge].[entries] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[fk_kea_entry]') AND parent_object_id = OBJECT_ID(N'[knowledge].[entry_attachments]'))
ALTER TABLE [knowledge].[entry_attachments] CHECK CONSTRAINT [fk_kea_entry]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[fk_kea_uploaded_by]') AND parent_object_id = OBJECT_ID(N'[knowledge].[entry_attachments]'))
ALTER TABLE [knowledge].[entry_attachments]  WITH CHECK ADD  CONSTRAINT [fk_kea_uploaded_by] FOREIGN KEY([uploaded_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[fk_kea_uploaded_by]') AND parent_object_id = OBJECT_ID(N'[knowledge].[entry_attachments]'))
ALTER TABLE [knowledge].[entry_attachments] CHECK CONSTRAINT [fk_kea_uploaded_by]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[ck_kea_size]') AND parent_object_id = OBJECT_ID(N'[knowledge].[entry_attachments]'))
ALTER TABLE [knowledge].[entry_attachments]  WITH CHECK ADD  CONSTRAINT [ck_kea_size] CHECK  (([file_size_bytes] IS NULL OR [file_size_bytes]>(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[ck_kea_size]') AND parent_object_id = OBJECT_ID(N'[knowledge].[entry_attachments]'))
ALTER TABLE [knowledge].[entry_attachments] CHECK CONSTRAINT [ck_kea_size]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[ck_kea_type]') AND parent_object_id = OBJECT_ID(N'[knowledge].[entry_attachments]'))
ALTER TABLE [knowledge].[entry_attachments]  WITH CHECK ADD  CONSTRAINT [ck_kea_type] CHECK  (([attachment_type]='otro' OR [attachment_type]='presentacion' OR [attachment_type]='hoja_calculo' OR [attachment_type]='foto' OR [attachment_type]='informe' OR [attachment_type]='programa_cnc' OR [attachment_type]='archivo_visi' OR [attachment_type]='plano_cad' OR [attachment_type]='video' OR [attachment_type]='documento'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[ck_kea_type]') AND parent_object_id = OBJECT_ID(N'[knowledge].[entry_attachments]'))
ALTER TABLE [knowledge].[entry_attachments] CHECK CONSTRAINT [ck_kea_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[knowledge].[tr_entry_attachments_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_entry_attachments_audit] ON [knowledge].[entry_attachments]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = ''UPDATE''
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = ''INSERT''
        ELSE
            SET @operation = ''DELETE''

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES (''entry_attachments'', ''knowledge'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [knowledge].[entry_attachments] ENABLE TRIGGER [tr_entry_attachments_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[knowledge].[TR_entry_attachments_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [knowledge].[TR_entry_attachments_modified_at] ON [knowledge].[entry_attachments] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [knowledge].[entry_attachments] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [knowledge].[entry_attachments] ENABLE TRIGGER [TR_entry_attachments_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[knowledge].[trg_audit_knowledge_entry_attachments]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_knowledge_entry_attachments] ON [knowledge].[entry_attachments]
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
                    ''knowledge.entry_attachments'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [knowledge].[entry_attachments] ENABLE TRIGGER [trg_audit_knowledge_entry_attachments]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[entry_links]') AND type in (N'U'))
BEGIN
CREATE TABLE [knowledge].[entry_links](
	[id] [uniqueidentifier] NOT NULL,
	[entry_id] [uniqueidentifier] NOT NULL,
	[entity_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[entity_id] [uniqueidentifier] NOT NULL,
	[relevance] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [pk_ke_links] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_kel_unique_link] UNIQUE NONCLUSTERED 
(
	[entry_id] ASC,
	[entity_type] ASC,
	[entity_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[knowledge].[entry_links]') AND name = N'ix_kel_entity')
CREATE NONCLUSTERED INDEX [ix_kel_entity] ON [knowledge].[entry_links]
(
	[entity_type] ASC,
	[entity_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[knowledge].[entry_links]') AND name = N'ix_kel_entry')
CREATE NONCLUSTERED INDEX [ix_kel_entry] ON [knowledge].[entry_links]
(
	[entry_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__entry_links__id__5CCCA98A]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[entry_links] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__entry_lin__relev__5DC0CDC3]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[entry_links] ADD  DEFAULT ('directa') FOR [relevance]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__entry_lin__creat__5EB4F1FC]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[entry_links] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__entry_lin__modif__094D77A2]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[entry_links] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[fk_kel_entry]') AND parent_object_id = OBJECT_ID(N'[knowledge].[entry_links]'))
ALTER TABLE [knowledge].[entry_links]  WITH CHECK ADD  CONSTRAINT [fk_kel_entry] FOREIGN KEY([entry_id])
REFERENCES [knowledge].[entries] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[fk_kel_entry]') AND parent_object_id = OBJECT_ID(N'[knowledge].[entry_links]'))
ALTER TABLE [knowledge].[entry_links] CHECK CONSTRAINT [fk_kel_entry]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[CK_entry_links_entity_id_uuid_or_null]') AND parent_object_id = OBJECT_ID(N'[knowledge].[entry_links]'))
ALTER TABLE [knowledge].[entry_links]  WITH CHECK ADD  CONSTRAINT [CK_entry_links_entity_id_uuid_or_null] CHECK  (([entity_id] IS NULL OR [entity_id]<>'00000000-0000-0000-0000-000000000000'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[CK_entry_links_entity_id_uuid_or_null]') AND parent_object_id = OBJECT_ID(N'[knowledge].[entry_links]'))
ALTER TABLE [knowledge].[entry_links] CHECK CONSTRAINT [CK_entry_links_entity_id_uuid_or_null]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[ck_kel_entity_type]') AND parent_object_id = OBJECT_ID(N'[knowledge].[entry_links]'))
ALTER TABLE [knowledge].[entry_links]  WITH CHECK ADD  CONSTRAINT [ck_kel_entity_type] CHECK  (([entity_type]='proceso' OR [entity_type]='fase' OR [entity_type]='ot' OR [entity_type]='of' OR [entity_type]='proveedor' OR [entity_type]='pieza' OR [entity_type]='material' OR [entity_type]='cliente' OR [entity_type]='maquina' OR [entity_type]='instancia' OR [entity_type]='componente' OR [entity_type]='troquel'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[ck_kel_entity_type]') AND parent_object_id = OBJECT_ID(N'[knowledge].[entry_links]'))
ALTER TABLE [knowledge].[entry_links] CHECK CONSTRAINT [ck_kel_entity_type]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[ck_kel_relevance]') AND parent_object_id = OBJECT_ID(N'[knowledge].[entry_links]'))
ALTER TABLE [knowledge].[entry_links]  WITH CHECK ADD  CONSTRAINT [ck_kel_relevance] CHECK  (([relevance]='contexto' OR [relevance]='relacionada' OR [relevance]='directa'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[ck_kel_relevance]') AND parent_object_id = OBJECT_ID(N'[knowledge].[entry_links]'))
ALTER TABLE [knowledge].[entry_links] CHECK CONSTRAINT [ck_kel_relevance]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[knowledge].[tr_entry_links_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_entry_links_audit] ON [knowledge].[entry_links]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = ''UPDATE''
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = ''INSERT''
        ELSE
            SET @operation = ''DELETE''

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES (''entry_links'', ''knowledge'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [knowledge].[entry_links] ENABLE TRIGGER [tr_entry_links_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[knowledge].[TR_entry_links_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [knowledge].[TR_entry_links_modified_at] ON [knowledge].[entry_links] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [knowledge].[entry_links] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [knowledge].[entry_links] ENABLE TRIGGER [TR_entry_links_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[knowledge].[trg_audit_knowledge_entry_links]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_knowledge_entry_links] ON [knowledge].[entry_links]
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
                    ''knowledge.entry_links'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [knowledge].[entry_links] ENABLE TRIGGER [trg_audit_knowledge_entry_links]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[entry_ratings]') AND type in (N'U'))
BEGIN
CREATE TABLE [knowledge].[entry_ratings](
	[id] [uniqueidentifier] NOT NULL,
	[entry_id] [uniqueidentifier] NOT NULL,
	[staff_id] [uniqueidentifier] NOT NULL,
	[score] [tinyint] NOT NULL,
	[comment] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [pk_ke_ratings] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_ker_one_per_user] UNIQUE NONCLUSTERED 
(
	[entry_id] ASC,
	[staff_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[knowledge].[entry_ratings]') AND name = N'IX_entry_ratings_staff_id')
CREATE NONCLUSTERED INDEX [IX_entry_ratings_staff_id] ON [knowledge].[entry_ratings]
(
	[staff_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__entry_rating__id__6EEB59C5]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[entry_ratings] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__entry_rat__creat__6FDF7DFE]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[entry_ratings] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__entry_rat__modif__4191D0C5]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[entry_ratings] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[fk_ker_entry]') AND parent_object_id = OBJECT_ID(N'[knowledge].[entry_ratings]'))
ALTER TABLE [knowledge].[entry_ratings]  WITH CHECK ADD  CONSTRAINT [fk_ker_entry] FOREIGN KEY([entry_id])
REFERENCES [knowledge].[entries] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[fk_ker_entry]') AND parent_object_id = OBJECT_ID(N'[knowledge].[entry_ratings]'))
ALTER TABLE [knowledge].[entry_ratings] CHECK CONSTRAINT [fk_ker_entry]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[fk_ker_staff]') AND parent_object_id = OBJECT_ID(N'[knowledge].[entry_ratings]'))
ALTER TABLE [knowledge].[entry_ratings]  WITH CHECK ADD  CONSTRAINT [fk_ker_staff] FOREIGN KEY([staff_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[fk_ker_staff]') AND parent_object_id = OBJECT_ID(N'[knowledge].[entry_ratings]'))
ALTER TABLE [knowledge].[entry_ratings] CHECK CONSTRAINT [fk_ker_staff]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[ck_ker_score]') AND parent_object_id = OBJECT_ID(N'[knowledge].[entry_ratings]'))
ALTER TABLE [knowledge].[entry_ratings]  WITH CHECK ADD  CONSTRAINT [ck_ker_score] CHECK  (([score]>=(1) AND [score]<=(5)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[ck_ker_score]') AND parent_object_id = OBJECT_ID(N'[knowledge].[entry_ratings]'))
ALTER TABLE [knowledge].[entry_ratings] CHECK CONSTRAINT [ck_ker_score]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[knowledge].[tr_entry_ratings_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_entry_ratings_audit] ON [knowledge].[entry_ratings]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = ''UPDATE''
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = ''INSERT''
        ELSE
            SET @operation = ''DELETE''

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES (''entry_ratings'', ''knowledge'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [knowledge].[entry_ratings] ENABLE TRIGGER [tr_entry_ratings_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[knowledge].[TR_entry_ratings_update_score]'))
EXEC dbo.sp_executesql @statement = N'
    CREATE TRIGGER [knowledge].[TR_entry_ratings_update_score]
    ON [knowledge].[entry_ratings]
    AFTER INSERT, UPDATE
    AS
    BEGIN
        SET NOCOUNT ON;

        UPDATE e
        SET e.usefulness_score = sub.avg_score,
            e.rating_count = sub.total_ratings,
            e.modified_at = SYSDATETIME()
        FROM knowledge.entries e
        INNER JOIN (
            SELECT entry_id,
                   CAST(AVG(CAST(score AS DECIMAL(3,1))) AS DECIMAL(3,1)) AS avg_score,
                   COUNT(*) AS total_ratings
            FROM knowledge.entry_ratings
            GROUP BY entry_id
        ) sub ON sub.entry_id = e.id
        WHERE e.id IN (SELECT DISTINCT entry_id FROM inserted);
    END
    ' 
GO
ALTER TABLE [knowledge].[entry_ratings] ENABLE TRIGGER [TR_entry_ratings_update_score]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[knowledge].[trg_audit_knowledge_entry_ratings]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_knowledge_entry_ratings] ON [knowledge].[entry_ratings]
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
                    ''knowledge.entry_ratings'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [knowledge].[entry_ratings] ENABLE TRIGGER [trg_audit_knowledge_entry_ratings]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[meeting_actions]') AND type in (N'U'))
BEGIN
CREATE TABLE [knowledge].[meeting_actions](
	[id] [uniqueidentifier] NOT NULL,
	[meeting_id] [uniqueidentifier] NOT NULL,
	[description] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[detailed_notes] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[assigned_to] [uniqueidentifier] NOT NULL,
	[deadline] [date] NOT NULL,
	[milestone_date] [date] NULL,
	[milestone_description] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NULL,
	[milestone_completed] [bit] NOT NULL,
	[last_reminder_sent] [date] NULL,
	[reminder_count] [int] NOT NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[started_at] [datetime2](3) NULL,
	[completed_at] [datetime2](3) NULL,
	[completion_notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[escalate_to] [uniqueidentifier] NULL,
	[escalated] [bit] NOT NULL,
	[escalated_at] [datetime2](3) NULL,
	[escalation_notes] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NULL,
	[requires_staff_time] [bit] NOT NULL,
	[estimated_hours] [decimal](8, 2) NULL,
	[work_location] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[generated_wo_id] [uniqueidentifier] NULL,
	[generated_knowhow_id] [uniqueidentifier] NULL,
	[priority] [int] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [uniqueidentifier] NOT NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[modified_by] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
 CONSTRAINT [pk_mtg_actions] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[knowledge].[meeting_actions]') AND name = N'ix_mac_assigned')
CREATE NONCLUSTERED INDEX [ix_mac_assigned] ON [knowledge].[meeting_actions]
(
	[assigned_to] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[knowledge].[meeting_actions]') AND name = N'ix_mac_deadline')
CREATE NONCLUSTERED INDEX [ix_mac_deadline] ON [knowledge].[meeting_actions]
(
	[deadline] ASC
)
WHERE ([status] IN ('pendiente', 'en_curso'))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[knowledge].[meeting_actions]') AND name = N'ix_mac_escalate')
CREATE NONCLUSTERED INDEX [ix_mac_escalate] ON [knowledge].[meeting_actions]
(
	[escalate_to] ASC
)
WHERE ([escalate_to] IS NOT NULL AND [escalated]=(0))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[knowledge].[meeting_actions]') AND name = N'ix_mac_meeting')
CREATE NONCLUSTERED INDEX [ix_mac_meeting] ON [knowledge].[meeting_actions]
(
	[meeting_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[knowledge].[meeting_actions]') AND name = N'ix_mac_status')
CREATE NONCLUSTERED INDEX [ix_mac_status] ON [knowledge].[meeting_actions]
(
	[status] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[knowledge].[meeting_actions]') AND name = N'IX_meeting_actions_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_meeting_actions_created_by_fk] ON [knowledge].[meeting_actions]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[knowledge].[meeting_actions]') AND name = N'IX_meeting_actions_generated_knowhow_id')
CREATE NONCLUSTERED INDEX [IX_meeting_actions_generated_knowhow_id] ON [knowledge].[meeting_actions]
(
	[generated_knowhow_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[knowledge].[meeting_actions]') AND name = N'IX_meeting_actions_generated_wo_id')
CREATE NONCLUSTERED INDEX [IX_meeting_actions_generated_wo_id] ON [knowledge].[meeting_actions]
(
	[generated_wo_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__meeting_acti__id__141CDE74]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[meeting_actions] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__meeting_a__miles__151102AD]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[meeting_actions] ADD  DEFAULT ((0)) FOR [milestone_completed]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__meeting_a__remin__160526E6]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[meeting_actions] ADD  DEFAULT ((0)) FOR [reminder_count]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__meeting_a__statu__16F94B1F]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[meeting_actions] ADD  DEFAULT ('pendiente') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__meeting_a__escal__17ED6F58]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[meeting_actions] ADD  DEFAULT ((0)) FOR [escalated]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__meeting_a__requi__18E19391]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[meeting_actions] ADD  DEFAULT ((0)) FOR [requires_staff_time]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__meeting_a__prior__19D5B7CA]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[meeting_actions] ADD  DEFAULT ((3)) FOR [priority]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__meeting_a__creat__1AC9DC03]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[meeting_actions] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__meeting_a__modif__1BBE003C]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[meeting_actions] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__meeting_a__is_ac__1CB22475]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[meeting_actions] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[fk_mac_assigned_to]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_actions]'))
ALTER TABLE [knowledge].[meeting_actions]  WITH CHECK ADD  CONSTRAINT [fk_mac_assigned_to] FOREIGN KEY([assigned_to])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[fk_mac_assigned_to]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_actions]'))
ALTER TABLE [knowledge].[meeting_actions] CHECK CONSTRAINT [fk_mac_assigned_to]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[fk_mac_escalate_to]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_actions]'))
ALTER TABLE [knowledge].[meeting_actions]  WITH CHECK ADD  CONSTRAINT [fk_mac_escalate_to] FOREIGN KEY([escalate_to])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[fk_mac_escalate_to]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_actions]'))
ALTER TABLE [knowledge].[meeting_actions] CHECK CONSTRAINT [fk_mac_escalate_to]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[fk_mac_generated_kh]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_actions]'))
ALTER TABLE [knowledge].[meeting_actions]  WITH CHECK ADD  CONSTRAINT [fk_mac_generated_kh] FOREIGN KEY([generated_knowhow_id])
REFERENCES [knowledge].[entries] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[fk_mac_generated_kh]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_actions]'))
ALTER TABLE [knowledge].[meeting_actions] CHECK CONSTRAINT [fk_mac_generated_kh]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[fk_mac_generated_wo]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_actions]'))
ALTER TABLE [knowledge].[meeting_actions]  WITH CHECK ADD  CONSTRAINT [fk_mac_generated_wo] FOREIGN KEY([generated_wo_id])
REFERENCES [maintenance].[work_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[fk_mac_generated_wo]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_actions]'))
ALTER TABLE [knowledge].[meeting_actions] CHECK CONSTRAINT [fk_mac_generated_wo]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[fk_mac_meeting]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_actions]'))
ALTER TABLE [knowledge].[meeting_actions]  WITH CHECK ADD  CONSTRAINT [fk_mac_meeting] FOREIGN KEY([meeting_id])
REFERENCES [knowledge].[meetings] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[fk_mac_meeting]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_actions]'))
ALTER TABLE [knowledge].[meeting_actions] CHECK CONSTRAINT [fk_mac_meeting]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[FK_meeting_actions_created_by]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_actions]'))
ALTER TABLE [knowledge].[meeting_actions]  WITH CHECK ADD  CONSTRAINT [FK_meeting_actions_created_by] FOREIGN KEY([created_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[FK_meeting_actions_created_by]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_actions]'))
ALTER TABLE [knowledge].[meeting_actions] CHECK CONSTRAINT [FK_meeting_actions_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[ck_mac_priority]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_actions]'))
ALTER TABLE [knowledge].[meeting_actions]  WITH CHECK ADD  CONSTRAINT [ck_mac_priority] CHECK  (([priority]>=(1) AND [priority]<=(5)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[ck_mac_priority]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_actions]'))
ALTER TABLE [knowledge].[meeting_actions] CHECK CONSTRAINT [ck_mac_priority]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[ck_mac_status]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_actions]'))
ALTER TABLE [knowledge].[meeting_actions]  WITH CHECK ADD  CONSTRAINT [ck_mac_status] CHECK  (([status]='cancelada' OR [status]='vencida' OR [status]='completada' OR [status]='en_curso' OR [status]='pendiente'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[ck_mac_status]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_actions]'))
ALTER TABLE [knowledge].[meeting_actions] CHECK CONSTRAINT [ck_mac_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[ck_mac_work_location]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_actions]'))
ALTER TABLE [knowledge].[meeting_actions]  WITH CHECK ADD  CONSTRAINT [ck_mac_work_location] CHECK  (([work_location] IS NULL OR ([work_location]='mixto' OR [work_location]='taller' OR [work_location]='oficina')))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[ck_mac_work_location]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_actions]'))
ALTER TABLE [knowledge].[meeting_actions] CHECK CONSTRAINT [ck_mac_work_location]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[CK_meeting_actions_estimated_hours_nonneg]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_actions]'))
ALTER TABLE [knowledge].[meeting_actions]  WITH CHECK ADD  CONSTRAINT [CK_meeting_actions_estimated_hours_nonneg] CHECK  (([estimated_hours] IS NULL OR [estimated_hours]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[CK_meeting_actions_estimated_hours_nonneg]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_actions]'))
ALTER TABLE [knowledge].[meeting_actions] CHECK CONSTRAINT [CK_meeting_actions_estimated_hours_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[CK_meeting_actions_reminder_count_nonneg]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_actions]'))
ALTER TABLE [knowledge].[meeting_actions]  WITH CHECK ADD  CONSTRAINT [CK_meeting_actions_reminder_count_nonneg] CHECK  (([reminder_count] IS NULL OR [reminder_count]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[CK_meeting_actions_reminder_count_nonneg]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_actions]'))
ALTER TABLE [knowledge].[meeting_actions] CHECK CONSTRAINT [CK_meeting_actions_reminder_count_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[knowledge].[tr_meeting_actions_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_meeting_actions_audit] ON [knowledge].[meeting_actions]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = ''UPDATE''
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = ''INSERT''
        ELSE
            SET @operation = ''DELETE''

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES (''meeting_actions'', ''knowledge'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [knowledge].[meeting_actions] ENABLE TRIGGER [tr_meeting_actions_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[knowledge].[TR_meeting_actions_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [knowledge].[TR_meeting_actions_modified_at] ON [knowledge].[meeting_actions] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [knowledge].[meeting_actions] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [knowledge].[meeting_actions] ENABLE TRIGGER [TR_meeting_actions_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[knowledge].[trg_audit_knowledge_meeting_actions]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_knowledge_meeting_actions] ON [knowledge].[meeting_actions]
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
                    ''knowledge.meeting_actions'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [knowledge].[meeting_actions] ENABLE TRIGGER [trg_audit_knowledge_meeting_actions]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[meeting_agenda_items]') AND type in (N'U'))
BEGIN
CREATE TABLE [knowledge].[meeting_agenda_items](
	[id] [uniqueidentifier] NOT NULL,
	[meeting_id] [uniqueidentifier] NOT NULL,
	[sort_order] [int] NOT NULL,
	[title] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[presenter_id] [uniqueidentifier] NULL,
	[duration_min] [int] NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[outcome] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[ai_notes] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[started_at] [datetime2](3) NULL,
	[completed_at] [datetime2](3) NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [PK_meeting_agenda] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[knowledge].[meeting_agenda_items]') AND name = N'IX_ma_meeting')
CREATE NONCLUSTERED INDEX [IX_ma_meeting] ON [knowledge].[meeting_agenda_items]
(
	[meeting_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__meeting_agen__id__4D8B3151]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[meeting_agenda_items] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__meeting_a__sort___4E7F558A]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[meeting_agenda_items] ADD  DEFAULT ((0)) FOR [sort_order]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__meeting_a__statu__4F7379C3]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[meeting_agenda_items] ADD  DEFAULT ('pendiente') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__meeting_a__is_ac__515BC235]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[meeting_agenda_items] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__meeting_a__creat__524FE66E]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[meeting_agenda_items] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__meeting_a__modif__51091E7F]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[meeting_agenda_items] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[FK_ma_meeting]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_agenda_items]'))
ALTER TABLE [knowledge].[meeting_agenda_items]  WITH CHECK ADD  CONSTRAINT [FK_ma_meeting] FOREIGN KEY([meeting_id])
REFERENCES [knowledge].[meetings] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[FK_ma_meeting]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_agenda_items]'))
ALTER TABLE [knowledge].[meeting_agenda_items] CHECK CONSTRAINT [FK_ma_meeting]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[CK__meeting_a__statu__50679DFC]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_agenda_items]'))
ALTER TABLE [knowledge].[meeting_agenda_items]  WITH CHECK ADD CHECK  (([status]='cancelado' OR [status]='aplazado' OR [status]='completado' OR [status]='en_curso' OR [status]='pendiente'))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[knowledge].[tr_meeting_agenda_items_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_meeting_agenda_items_audit] ON [knowledge].[meeting_agenda_items]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = ''UPDATE''
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = ''INSERT''
        ELSE
            SET @operation = ''DELETE''

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES (''meeting_agenda_items'', ''knowledge'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [knowledge].[meeting_agenda_items] ENABLE TRIGGER [tr_meeting_agenda_items_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[knowledge].[TR_meeting_agenda_items_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [knowledge].[TR_meeting_agenda_items_modified_at] ON [knowledge].[meeting_agenda_items] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [knowledge].[meeting_agenda_items] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [knowledge].[meeting_agenda_items] ENABLE TRIGGER [TR_meeting_agenda_items_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[knowledge].[trg_audit_knowledge_meeting_agenda_items]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_knowledge_meeting_agenda_items] ON [knowledge].[meeting_agenda_items]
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
                    ''knowledge.meeting_agenda_items'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [knowledge].[meeting_agenda_items] ENABLE TRIGGER [trg_audit_knowledge_meeting_agenda_items]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[meeting_agreements]') AND type in (N'U'))
BEGIN
CREATE TABLE [knowledge].[meeting_agreements](
	[id] [uniqueidentifier] NOT NULL,
	[meeting_id] [uniqueidentifier] NOT NULL,
	[agenda_item_id] [uniqueidentifier] NULL,
	[sort_order] [int] NOT NULL,
	[agreement_text] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[responsible_id] [uniqueidentifier] NULL,
	[responsible_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[deadline] [date] NULL,
	[priority] [varchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[completed_at] [datetime2](3) NULL,
	[source] [varchar](15) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[confidence_score] [decimal](3, 2) NULL,
	[transcript_segment] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[linked_action_id] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [PK_meeting_agreements] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[knowledge].[meeting_agreements]') AND name = N'IX_magr_deadline')
CREATE NONCLUSTERED INDEX [IX_magr_deadline] ON [knowledge].[meeting_agreements]
(
	[deadline] ASC
)
WHERE ([status] IN ('pendiente', 'en_curso'))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[knowledge].[meeting_agreements]') AND name = N'IX_magr_meeting')
CREATE NONCLUSTERED INDEX [IX_magr_meeting] ON [knowledge].[meeting_agreements]
(
	[meeting_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[knowledge].[meeting_agreements]') AND name = N'IX_magr_responsible')
CREATE NONCLUSTERED INDEX [IX_magr_responsible] ON [knowledge].[meeting_agreements]
(
	[responsible_id] ASC
)
WHERE ([status]='pendiente')
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__meeting_agre__id__56207752]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[meeting_agreements] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__meeting_a__sort___57149B8B]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[meeting_agreements] ADD  DEFAULT ((0)) FOR [sort_order]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__meeting_a__prior__5808BFC4]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[meeting_agreements] ADD  DEFAULT ('medium') FOR [priority]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__meeting_a__statu__59F10836]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[meeting_agreements] ADD  DEFAULT ('pendiente') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__meeting_a__sourc__5BD950A8]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[meeting_agreements] ADD  DEFAULT ('ai') FOR [source]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__meeting_a__is_ac__5DC1991A]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[meeting_agreements] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__meeting_a__creat__5EB5BD53]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[meeting_agreements] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__meeting_a__modif__726A124A]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[meeting_agreements] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[FK_magr_meeting]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_agreements]'))
ALTER TABLE [knowledge].[meeting_agreements]  WITH CHECK ADD  CONSTRAINT [FK_magr_meeting] FOREIGN KEY([meeting_id])
REFERENCES [knowledge].[meetings] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[FK_magr_meeting]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_agreements]'))
ALTER TABLE [knowledge].[meeting_agreements] CHECK CONSTRAINT [FK_magr_meeting]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[FK_meeting_agreements_responsible_id]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_agreements]'))
ALTER TABLE [knowledge].[meeting_agreements]  WITH CHECK ADD  CONSTRAINT [FK_meeting_agreements_responsible_id] FOREIGN KEY([responsible_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[FK_meeting_agreements_responsible_id]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_agreements]'))
ALTER TABLE [knowledge].[meeting_agreements] CHECK CONSTRAINT [FK_meeting_agreements_responsible_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[CK__meeting_a__prior__58FCE3FD]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_agreements]'))
ALTER TABLE [knowledge].[meeting_agreements]  WITH CHECK ADD CHECK  (([priority]='critical' OR [priority]='high' OR [priority]='medium' OR [priority]='low'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[CK__meeting_a__sourc__5CCD74E1]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_agreements]'))
ALTER TABLE [knowledge].[meeting_agreements]  WITH CHECK ADD CHECK  (([source]='manual' OR [source]='ai'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[CK__meeting_a__statu__5AE52C6F]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_agreements]'))
ALTER TABLE [knowledge].[meeting_agreements]  WITH CHECK ADD CHECK  (([status]='cancelado' OR [status]='vencido' OR [status]='completado' OR [status]='en_curso' OR [status]='pendiente'))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[knowledge].[tr_meeting_agreements_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_meeting_agreements_audit] ON [knowledge].[meeting_agreements]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = ''UPDATE''
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = ''INSERT''
        ELSE
            SET @operation = ''DELETE''

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES (''meeting_agreements'', ''knowledge'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [knowledge].[meeting_agreements] ENABLE TRIGGER [tr_meeting_agreements_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[knowledge].[TR_meeting_agreements_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [knowledge].[TR_meeting_agreements_modified_at] ON [knowledge].[meeting_agreements] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [knowledge].[meeting_agreements] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [knowledge].[meeting_agreements] ENABLE TRIGGER [TR_meeting_agreements_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[knowledge].[trg_audit_knowledge_meeting_agreements]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_knowledge_meeting_agreements] ON [knowledge].[meeting_agreements]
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
                    ''knowledge.meeting_agreements'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [knowledge].[meeting_agreements] ENABLE TRIGGER [trg_audit_knowledge_meeting_agreements]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[meeting_attendees]') AND type in (N'U'))
BEGIN
CREATE TABLE [knowledge].[meeting_attendees](
	[id] [uniqueidentifier] NOT NULL,
	[meeting_id] [uniqueidentifier] NOT NULL,
	[staff_id] [uniqueidentifier] NULL,
	[external_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[external_company] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[role] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[attended] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [pk_mtg_attendees] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[knowledge].[meeting_attendees]') AND name = N'ix_mta_meeting')
CREATE NONCLUSTERED INDEX [ix_mta_meeting] ON [knowledge].[meeting_attendees]
(
	[meeting_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[knowledge].[meeting_attendees]') AND name = N'ix_mta_staff')
CREATE NONCLUSTERED INDEX [ix_mta_staff] ON [knowledge].[meeting_attendees]
(
	[staff_id] ASC
)
WHERE ([staff_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__meeting_atte__id__05CEBF1D]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[meeting_attendees] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__meeting_at__role__06C2E356]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[meeting_attendees] ADD  DEFAULT ('asistente') FOR [role]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__meeting_a__atten__07B7078F]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[meeting_attendees] ADD  DEFAULT ((0)) FOR [attended]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__meeting_a__creat__5A50FAE9]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[meeting_attendees] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__meeting_a__modif__3B83F1B4]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[meeting_attendees] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[fk_mta_meeting]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_attendees]'))
ALTER TABLE [knowledge].[meeting_attendees]  WITH CHECK ADD  CONSTRAINT [fk_mta_meeting] FOREIGN KEY([meeting_id])
REFERENCES [knowledge].[meetings] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[fk_mta_meeting]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_attendees]'))
ALTER TABLE [knowledge].[meeting_attendees] CHECK CONSTRAINT [fk_mta_meeting]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[fk_mta_staff]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_attendees]'))
ALTER TABLE [knowledge].[meeting_attendees]  WITH CHECK ADD  CONSTRAINT [fk_mta_staff] FOREIGN KEY([staff_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[fk_mta_staff]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_attendees]'))
ALTER TABLE [knowledge].[meeting_attendees] CHECK CONSTRAINT [fk_mta_staff]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[ck_mta_identity]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_attendees]'))
ALTER TABLE [knowledge].[meeting_attendees]  WITH CHECK ADD  CONSTRAINT [ck_mta_identity] CHECK  (([staff_id] IS NOT NULL OR [external_name] IS NOT NULL))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[ck_mta_identity]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_attendees]'))
ALTER TABLE [knowledge].[meeting_attendees] CHECK CONSTRAINT [ck_mta_identity]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[ck_mta_role]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_attendees]'))
ALTER TABLE [knowledge].[meeting_attendees]  WITH CHECK ADD  CONSTRAINT [ck_mta_role] CHECK  (([role]='secretario' OR [role]='invitado_externo' OR [role]='asistente' OR [role]='convocante'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[ck_mta_role]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_attendees]'))
ALTER TABLE [knowledge].[meeting_attendees] CHECK CONSTRAINT [ck_mta_role]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[knowledge].[tr_meeting_attendees_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_meeting_attendees_audit] ON [knowledge].[meeting_attendees]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = ''UPDATE''
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = ''INSERT''
        ELSE
            SET @operation = ''DELETE''

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES (''meeting_attendees'', ''knowledge'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [knowledge].[meeting_attendees] ENABLE TRIGGER [tr_meeting_attendees_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[knowledge].[TR_meeting_attendees_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [knowledge].[TR_meeting_attendees_modified_at] ON [knowledge].[meeting_attendees] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [knowledge].[meeting_attendees] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [knowledge].[meeting_attendees] ENABLE TRIGGER [TR_meeting_attendees_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[knowledge].[trg_audit_knowledge_meeting_attendees]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_knowledge_meeting_attendees] ON [knowledge].[meeting_attendees]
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
                    ''knowledge.meeting_attendees'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [knowledge].[meeting_attendees] ENABLE TRIGGER [trg_audit_knowledge_meeting_attendees]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[meeting_links]') AND type in (N'U'))
BEGIN
CREATE TABLE [knowledge].[meeting_links](
	[id] [uniqueidentifier] NOT NULL,
	[meeting_id] [uniqueidentifier] NOT NULL,
	[entity_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[entity_id] [uniqueidentifier] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [pk_mtg_links] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_mtl_unique_link] UNIQUE NONCLUSTERED 
(
	[meeting_id] ASC,
	[entity_type] ASC,
	[entity_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[knowledge].[meeting_links]') AND name = N'ix_mtl_entity')
CREATE NONCLUSTERED INDEX [ix_mtl_entity] ON [knowledge].[meeting_links]
(
	[entity_type] ASC,
	[entity_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__meeting_link__id__0F582957]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[meeting_links] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__meeting_l__creat__5B451F22]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[meeting_links] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__meeting_l__modif__61A99A9C]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[meeting_links] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[fk_mtl_meeting]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_links]'))
ALTER TABLE [knowledge].[meeting_links]  WITH CHECK ADD  CONSTRAINT [fk_mtl_meeting] FOREIGN KEY([meeting_id])
REFERENCES [knowledge].[meetings] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[fk_mtl_meeting]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_links]'))
ALTER TABLE [knowledge].[meeting_links] CHECK CONSTRAINT [fk_mtl_meeting]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[CK_meeting_links_entity_id_uuid_or_null]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_links]'))
ALTER TABLE [knowledge].[meeting_links]  WITH CHECK ADD  CONSTRAINT [CK_meeting_links_entity_id_uuid_or_null] CHECK  (([entity_id] IS NULL OR [entity_id]<>'00000000-0000-0000-0000-000000000000'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[CK_meeting_links_entity_id_uuid_or_null]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_links]'))
ALTER TABLE [knowledge].[meeting_links] CHECK CONSTRAINT [CK_meeting_links_entity_id_uuid_or_null]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[ck_mtl_entity_type]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_links]'))
ALTER TABLE [knowledge].[meeting_links]  WITH CHECK ADD  CONSTRAINT [ck_mtl_entity_type] CHECK  (([entity_type]='otro' OR [entity_type]='fase' OR [entity_type]='maquina' OR [entity_type]='proveedor' OR [entity_type]='proyecto' OR [entity_type]='ot' OR [entity_type]='of' OR [entity_type]='cliente' OR [entity_type]='pieza' OR [entity_type]='componente' OR [entity_type]='troquel'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[ck_mtl_entity_type]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_links]'))
ALTER TABLE [knowledge].[meeting_links] CHECK CONSTRAINT [ck_mtl_entity_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[knowledge].[tr_meeting_links_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_meeting_links_audit] ON [knowledge].[meeting_links]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = ''UPDATE''
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = ''INSERT''
        ELSE
            SET @operation = ''DELETE''

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES (''meeting_links'', ''knowledge'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [knowledge].[meeting_links] ENABLE TRIGGER [tr_meeting_links_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[knowledge].[TR_meeting_links_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [knowledge].[TR_meeting_links_modified_at] ON [knowledge].[meeting_links] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [knowledge].[meeting_links] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [knowledge].[meeting_links] ENABLE TRIGGER [TR_meeting_links_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[knowledge].[trg_audit_knowledge_meeting_links]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_knowledge_meeting_links] ON [knowledge].[meeting_links]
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
                    ''knowledge.meeting_links'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [knowledge].[meeting_links] ENABLE TRIGGER [trg_audit_knowledge_meeting_links]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[meeting_templates]') AND type in (N'U'))
BEGIN
CREATE TABLE [knowledge].[meeting_templates](
	[id] [uniqueidentifier] NOT NULL,
	[template_code] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[template_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[meeting_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[default_duration_min] [int] NOT NULL,
	[default_location] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[objectives_template] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[rules] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[required_roles] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[recurrence] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[created_at] [datetime2](3) NOT NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [PK_meeting_templates] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_mt_code] UNIQUE NONCLUSTERED 
(
	[template_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[knowledge].[meeting_templates]') AND name = N'idx_FK_knowledge_meeting_templates_company')
CREATE NONCLUSTERED INDEX [idx_FK_knowledge_meeting_templates_company] ON [knowledge].[meeting_templates]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[knowledge].[meeting_templates]') AND name = N'IX_meeting_templates_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_meeting_templates_created_by_fk] ON [knowledge].[meeting_templates]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__meeting_temp__id__3D54C988]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[meeting_templates] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__meeting_t__defau__3F3D11FA]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[meeting_templates] ADD  DEFAULT ((60)) FOR [default_duration_min]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__meeting_t__is_ac__41255A6C]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[meeting_templates] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__meeting_t__creat__42197EA5]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[meeting_templates] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__meeting_t__modif__430DA2DE]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[meeting_templates] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[FK_knowledge_meeting_templates_company]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_templates]'))
ALTER TABLE [knowledge].[meeting_templates]  WITH CHECK ADD  CONSTRAINT [FK_knowledge_meeting_templates_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[FK_knowledge_meeting_templates_company]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_templates]'))
ALTER TABLE [knowledge].[meeting_templates] CHECK CONSTRAINT [FK_knowledge_meeting_templates_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[FK_meeting_templates_created_by]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_templates]'))
ALTER TABLE [knowledge].[meeting_templates]  WITH CHECK ADD  CONSTRAINT [FK_meeting_templates_created_by] FOREIGN KEY([created_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[FK_meeting_templates_created_by]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_templates]'))
ALTER TABLE [knowledge].[meeting_templates] CHECK CONSTRAINT [FK_meeting_templates_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[CK__meeting_t__recur__40313633]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meeting_templates]'))
ALTER TABLE [knowledge].[meeting_templates]  WITH CHECK ADD CHECK  (([recurrence] IS NULL OR ([recurrence]='adhoc' OR [recurrence]='quarterly' OR [recurrence]='monthly' OR [recurrence]='biweekly' OR [recurrence]='weekly' OR [recurrence]='daily')))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[knowledge].[tr_meeting_templates_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_meeting_templates_audit] ON [knowledge].[meeting_templates]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = ''UPDATE''
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = ''INSERT''
        ELSE
            SET @operation = ''DELETE''

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES (''meeting_templates'', ''knowledge'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [knowledge].[meeting_templates] ENABLE TRIGGER [tr_meeting_templates_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[knowledge].[TR_meeting_templates_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [knowledge].[TR_meeting_templates_modified_at] ON [knowledge].[meeting_templates] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [knowledge].[meeting_templates] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [knowledge].[meeting_templates] ENABLE TRIGGER [TR_meeting_templates_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[knowledge].[trg_audit_knowledge_meeting_templates]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_knowledge_meeting_templates] ON [knowledge].[meeting_templates]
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
                    ''knowledge.meeting_templates'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [knowledge].[meeting_templates] ENABLE TRIGGER [trg_audit_knowledge_meeting_templates]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[meetings]') AND type in (N'U'))
BEGIN
CREATE TABLE [knowledge].[meetings](
	[id] [uniqueidentifier] NOT NULL,
	[title] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[meeting_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[meeting_date] [datetime2](3) NOT NULL,
	[location] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[duration_minutes] [int] NULL,
	[convener_id] [uniqueidentifier] NOT NULL,
	[recording_file_path] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[recording_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[transcript_text] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[transcript_status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[transcript_model] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[transcribed_at] [datetime2](3) NULL,
	[acta_status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[acta_text] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[acta_approved_by] [uniqueidentifier] NULL,
	[acta_approved_at] [datetime2](3) NULL,
	[acta_document_id] [uniqueidentifier] NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [uniqueidentifier] NOT NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[modified_by] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
	[objectives] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[expected_outcomes] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[template_id] [uniqueidentifier] NULL,
	[ai_summary] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[ai_sentiment] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[ai_participation_score] [decimal](5, 2) NULL,
	[company_id] [uniqueidentifier] NOT NULL,
 CONSTRAINT [pk_meetings] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[knowledge].[meetings]') AND name = N'IX_meetings_acta_approved_by')
CREATE NONCLUSTERED INDEX [IX_meetings_acta_approved_by] ON [knowledge].[meetings]
(
	[acta_approved_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[knowledge].[meetings]') AND name = N'IX_meetings_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_meetings_created_by_fk] ON [knowledge].[meetings]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[knowledge].[meetings]') AND name = N'IX_meetings_template_id_fk')
CREATE NONCLUSTERED INDEX [IX_meetings_template_id_fk] ON [knowledge].[meetings]
(
	[template_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[knowledge].[meetings]') AND name = N'ix_mtg_acta_status')
CREATE NONCLUSTERED INDEX [ix_mtg_acta_status] ON [knowledge].[meetings]
(
	[acta_status] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[knowledge].[meetings]') AND name = N'ix_mtg_company')
CREATE NONCLUSTERED INDEX [ix_mtg_company] ON [knowledge].[meetings]
(
	[company_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[knowledge].[meetings]') AND name = N'ix_mtg_convener')
CREATE NONCLUSTERED INDEX [ix_mtg_convener] ON [knowledge].[meetings]
(
	[convener_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[knowledge].[meetings]') AND name = N'ix_mtg_date')
CREATE NONCLUSTERED INDEX [ix_mtg_date] ON [knowledge].[meetings]
(
	[meeting_date] DESC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[knowledge].[meetings]') AND name = N'ix_mtg_type')
CREATE NONCLUSTERED INDEX [ix_mtg_type] ON [knowledge].[meetings]
(
	[meeting_type] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__meetings__id__768C7B8D]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[meetings] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__meetings__transc__77809FC6]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[meetings] ADD  DEFAULT ('sin_grabacion') FOR [transcript_status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__meetings__acta_s__7874C3FF]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[meetings] ADD  DEFAULT ('sin_acta') FOR [acta_status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__meetings__create__7968E838]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[meetings] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__meetings__modifi__7A5D0C71]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[meetings] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__meetings__is_act__7B5130AA]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[meetings] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[FK_knowledge_meetings_company]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meetings]'))
ALTER TABLE [knowledge].[meetings]  WITH CHECK ADD  CONSTRAINT [FK_knowledge_meetings_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[FK_knowledge_meetings_company]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meetings]'))
ALTER TABLE [knowledge].[meetings] CHECK CONSTRAINT [FK_knowledge_meetings_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[FK_meetings_created_by]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meetings]'))
ALTER TABLE [knowledge].[meetings]  WITH CHECK ADD  CONSTRAINT [FK_meetings_created_by] FOREIGN KEY([created_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[FK_meetings_created_by]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meetings]'))
ALTER TABLE [knowledge].[meetings] CHECK CONSTRAINT [FK_meetings_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[FK_meetings_template_id]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meetings]'))
ALTER TABLE [knowledge].[meetings]  WITH CHECK ADD  CONSTRAINT [FK_meetings_template_id] FOREIGN KEY([template_id])
REFERENCES [docvault].[report_templates] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[FK_meetings_template_id]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meetings]'))
ALTER TABLE [knowledge].[meetings] CHECK CONSTRAINT [FK_meetings_template_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[fk_mtg_approved_by]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meetings]'))
ALTER TABLE [knowledge].[meetings]  WITH CHECK ADD  CONSTRAINT [fk_mtg_approved_by] FOREIGN KEY([acta_approved_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[fk_mtg_approved_by]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meetings]'))
ALTER TABLE [knowledge].[meetings] CHECK CONSTRAINT [fk_mtg_approved_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[fk_mtg_convener]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meetings]'))
ALTER TABLE [knowledge].[meetings]  WITH CHECK ADD  CONSTRAINT [fk_mtg_convener] FOREIGN KEY([convener_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[fk_mtg_convener]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meetings]'))
ALTER TABLE [knowledge].[meetings] CHECK CONSTRAINT [fk_mtg_convener]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[CK_meetings_duration_minutes_nonneg]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meetings]'))
ALTER TABLE [knowledge].[meetings]  WITH CHECK ADD  CONSTRAINT [CK_meetings_duration_minutes_nonneg] CHECK  (([duration_minutes] IS NULL OR [duration_minutes]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[CK_meetings_duration_minutes_nonneg]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meetings]'))
ALTER TABLE [knowledge].[meetings] CHECK CONSTRAINT [CK_meetings_duration_minutes_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[ck_mtg_acta_status]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meetings]'))
ALTER TABLE [knowledge].[meetings]  WITH CHECK ADD  CONSTRAINT [ck_mtg_acta_status] CHECK  (([acta_status]='aprobada' OR [acta_status]='en_revision' OR [acta_status]='borrador_manual' OR [acta_status]='borrador_ia' OR [acta_status]='sin_acta'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[ck_mtg_acta_status]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meetings]'))
ALTER TABLE [knowledge].[meetings] CHECK CONSTRAINT [ck_mtg_acta_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[ck_mtg_duration]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meetings]'))
ALTER TABLE [knowledge].[meetings]  WITH CHECK ADD  CONSTRAINT [ck_mtg_duration] CHECK  (([duration_minutes] IS NULL OR [duration_minutes]>(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[ck_mtg_duration]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meetings]'))
ALTER TABLE [knowledge].[meetings] CHECK CONSTRAINT [ck_mtg_duration]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[ck_mtg_recording_type]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meetings]'))
ALTER TABLE [knowledge].[meetings]  WITH CHECK ADD  CONSTRAINT [ck_mtg_recording_type] CHECK  (([recording_type] IS NULL OR ([recording_type]='teams' OR [recording_type]='video' OR [recording_type]='audio')))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[ck_mtg_recording_type]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meetings]'))
ALTER TABLE [knowledge].[meetings] CHECK CONSTRAINT [ck_mtg_recording_type]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[ck_mtg_transcript_status]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meetings]'))
ALTER TABLE [knowledge].[meetings]  WITH CHECK ADD  CONSTRAINT [ck_mtg_transcript_status] CHECK  (([transcript_status]='error' OR [transcript_status]='completada' OR [transcript_status]='en_proceso' OR [transcript_status]='pendiente' OR [transcript_status]='sin_grabacion'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[ck_mtg_transcript_status]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meetings]'))
ALTER TABLE [knowledge].[meetings] CHECK CONSTRAINT [ck_mtg_transcript_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[ck_mtg_type]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meetings]'))
ALTER TABLE [knowledge].[meetings]  WITH CHECK ADD  CONSTRAINT [ck_mtg_type] CHECK  (([meeting_type]='general' OR [meeting_type]='revision' OR [meeting_type]='produccion' OR [meeting_type]='calidad' OR [meeting_type]='homologacion' OR [meeting_type]='comercial' OR [meeting_type]='mantenimiento' OR [meeting_type]='fabricacion' OR [meeting_type]='diseno'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[ck_mtg_type]') AND parent_object_id = OBJECT_ID(N'[knowledge].[meetings]'))
ALTER TABLE [knowledge].[meetings] CHECK CONSTRAINT [ck_mtg_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[knowledge].[tr_meetings_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_meetings_audit] ON [knowledge].[meetings]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = ''UPDATE''
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = ''INSERT''
        ELSE
            SET @operation = ''DELETE''

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES (''meetings'', ''knowledge'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [knowledge].[meetings] ENABLE TRIGGER [tr_meetings_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[knowledge].[TR_meetings_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [knowledge].[TR_meetings_modified_at] ON [knowledge].[meetings] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [knowledge].[meetings] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [knowledge].[meetings] ENABLE TRIGGER [TR_meetings_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[knowledge].[trg_audit_knowledge_meetings]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_knowledge_meetings] ON [knowledge].[meetings]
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
                    ''knowledge.meetings'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [knowledge].[meetings] ENABLE TRIGGER [trg_audit_knowledge_meetings]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[taxonomy]') AND type in (N'U'))
BEGIN
CREATE TABLE [knowledge].[taxonomy](
	[id] [int] IDENTITY(1,1) NOT NULL,
	[parent_id] [int] NULL,
	[code] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[domain] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[level] [int] NULL,
	[is_active] [bit] NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[knowledge].[taxonomy]') AND name = N'idx_FK__taxonomy__parent__4B249149')
CREATE NONCLUSTERED INDEX [idx_FK__taxonomy__parent__4B249149] ON [knowledge].[taxonomy]
(
	[parent_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__taxonomy__level__4D0CD9BB]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[taxonomy] ADD  DEFAULT ((0)) FOR [level]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__taxonomy__is_act__4E00FDF4]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[taxonomy] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__taxonomy__create__4EF5222D]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[taxonomy] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__taxonomy__modifi__43AF2361]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[taxonomy] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[FK__taxonomy__parent__4B249149]') AND parent_object_id = OBJECT_ID(N'[knowledge].[taxonomy]'))
ALTER TABLE [knowledge].[taxonomy]  WITH CHECK ADD FOREIGN KEY([parent_id])
REFERENCES [knowledge].[taxonomy] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[knowledge].[CK__taxonomy__domain__4C18B582]') AND parent_object_id = OBJECT_ID(N'[knowledge].[taxonomy]'))
ALTER TABLE [knowledge].[taxonomy]  WITH CHECK ADD CHECK  (([domain]='it' OR [domain]='safety' OR [domain]='management' OR [domain]='engineering' OR [domain]='commercial' OR [domain]='logistics' OR [domain]='maintenance' OR [domain]='quality' OR [domain]='machining' OR [domain]='stamping'))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[knowledge].[tr_taxonomy_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_taxonomy_audit] ON [knowledge].[taxonomy]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = ''UPDATE''
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = ''INSERT''
        ELSE
            SET @operation = ''DELETE''

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES (''taxonomy'', ''knowledge'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [knowledge].[taxonomy] ENABLE TRIGGER [tr_taxonomy_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[knowledge].[TR_taxonomy_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [knowledge].[TR_taxonomy_modified_at] ON [knowledge].[taxonomy] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [knowledge].[taxonomy] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [knowledge].[taxonomy] ENABLE TRIGGER [TR_taxonomy_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[knowledge].[trg_audit_knowledge_taxonomy]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_knowledge_taxonomy] ON [knowledge].[taxonomy]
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
                    ''knowledge.taxonomy'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [knowledge].[taxonomy] ENABLE TRIGGER [trg_audit_knowledge_taxonomy]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[template_agenda_items]') AND type in (N'U'))
BEGIN
CREATE TABLE [knowledge].[template_agenda_items](
	[id] [uniqueidentifier] NOT NULL,
	[template_id] [uniqueidentifier] NOT NULL,
	[sort_order] [int] NOT NULL,
	[title] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[duration_min] [int] NULL,
	[responsible_role] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[is_mandatory] [bit] NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [PK_template_agenda] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[knowledge].[template_agenda_items]') AND name = N'IX_ta_template')
CREATE NONCLUSTERED INDEX [IX_ta_template] ON [knowledge].[template_agenda_items]
(
	[template_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__template_age__id__45EA0F89]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[template_agenda_items] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__template___sort___46DE33C2]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[template_agenda_items] ADD  DEFAULT ((0)) FOR [sort_order]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__template___is_ma__47D257FB]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[template_agenda_items] ADD  DEFAULT ((1)) FOR [is_mandatory]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__template___is_ac__48C67C34]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[template_agenda_items] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__template___creat__49BAA06D]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[template_agenda_items] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[knowledge].[DF__template___modif__309C4EED]') AND type = 'D')
BEGIN
ALTER TABLE [knowledge].[template_agenda_items] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[FK_ta_template]') AND parent_object_id = OBJECT_ID(N'[knowledge].[template_agenda_items]'))
ALTER TABLE [knowledge].[template_agenda_items]  WITH CHECK ADD  CONSTRAINT [FK_ta_template] FOREIGN KEY([template_id])
REFERENCES [knowledge].[meeting_templates] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[knowledge].[FK_ta_template]') AND parent_object_id = OBJECT_ID(N'[knowledge].[template_agenda_items]'))
ALTER TABLE [knowledge].[template_agenda_items] CHECK CONSTRAINT [FK_ta_template]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[knowledge].[tr_template_agenda_items_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_template_agenda_items_audit] ON [knowledge].[template_agenda_items]
    AFTER INSERT, UPDATE, DELETE
    AS BEGIN
        DECLARE @operation NVARCHAR(10)
        IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
            SET @operation = ''UPDATE''
        ELSE IF EXISTS(SELECT 1 FROM inserted)
            SET @operation = ''INSERT''
        ELSE
            SET @operation = ''DELETE''

        INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, user_name)
        VALUES (''template_agenda_items'', ''knowledge'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [knowledge].[template_agenda_items] ENABLE TRIGGER [tr_template_agenda_items_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[knowledge].[TR_template_agenda_items_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [knowledge].[TR_template_agenda_items_modified_at] ON [knowledge].[template_agenda_items] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [knowledge].[template_agenda_items] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [knowledge].[template_agenda_items] ENABLE TRIGGER [TR_template_agenda_items_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[knowledge].[trg_audit_knowledge_template_agenda_items]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_knowledge_template_agenda_items] ON [knowledge].[template_agenda_items]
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
                    ''knowledge.template_agenda_items'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [knowledge].[template_agenda_items] ENABLE TRIGGER [trg_audit_knowledge_template_agenda_items]
GO

-- ##### VISTAS (3) — IF NOT EXISTS #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[knowledge].[v_knowhow_search]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW knowledge.v_knowhow_search AS
SELECT
    e.id AS entry_id,
    e.title,
    e.content,
    e.domain,
    e.category,
    e.severity,
    e.source_type,
    e.usefulness_score,
    e.rating_count,
    e.is_verified,
    e.search_tags,
    e.created_at,
    CONCAT(s.first_name, '' '', s.last_name) AS autor,
    comp.name AS empresa,
    -- VÃ­nculos concatenados para bÃºsqueda
    (SELECT STRING_AGG(el.entity_type + '':'' + CAST(el.entity_id AS VARCHAR(36)), ''; '')
     FROM knowledge.entry_links el WHERE el.entry_id = e.id) AS vinculos
FROM knowledge.entries e
JOIN box00_adn.staff s ON s.id = e.created_by
JOIN box00_adn.companies comp ON comp.id = e.company_id
WHERE e.is_active = 1;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[knowledge].[v_pending_actions]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW knowledge.v_pending_actions AS
SELECT
    a.id AS action_id,
    a.description,
    a.deadline,
    a.status,
    a.priority,
    a.escalated,
    a.requires_staff_time,
    a.estimated_hours,
    a.generated_wo_id,
    a.milestone_date,
    a.milestone_completed,
    a.last_reminder_sent,
    a.reminder_count,
    m.title AS meeting_title,
    m.meeting_type,
    m.meeting_date,
    CONCAT(assigned.first_name, '' '', assigned.last_name) AS responsable,
    assigned.email AS responsable_email,
    CONCAT(escalate.first_name, '' '', escalate.last_name) AS escalado_a,
    DATEDIFF(DAY, GETDATE(), a.deadline) AS dias_restantes,

    -- Alerta
    CASE
        WHEN a.status IN (''completada'',''cancelada'') THEN ''cerrada''
        WHEN a.deadline < CAST(GETDATE() AS DATE) THEN ''vencida''
        WHEN DATEDIFF(DAY, GETDATE(), a.deadline) <= 3 THEN ''critica''
        WHEN DATEDIFF(DAY, GETDATE(), a.deadline) <= 15 THEN ''urgente''
        WHEN DATEDIFF(DAY, GETDATE(), a.deadline) <= 20 THEN ''proxima''
        ELSE ''en_plazo''
    END AS alerta,

    -- Â¿Debe enviarse recordatorio hoy?
    -- Recordatorios: a 20 dÃ­as, a 15 dÃ­as, y diario los Ãºltimos 3 dÃ­as
    CASE
        WHEN a.status IN (''completada'',''cancelada'') THEN 0
        WHEN a.last_reminder_sent = CAST(GETDATE() AS DATE) THEN 0  -- ya enviado hoy
        WHEN DATEDIFF(DAY, GETDATE(), a.deadline) = 20 THEN 1
        WHEN DATEDIFF(DAY, GETDATE(), a.deadline) = 15 THEN 1
        WHEN DATEDIFF(DAY, GETDATE(), a.deadline) BETWEEN 0 AND 3 THEN 1
        WHEN a.deadline < CAST(GETDATE() AS DATE) THEN 1  -- vencida: recordatorio diario
        ELSE 0
    END AS debe_recordar_hoy,

    comp.name AS empresa
FROM knowledge.meeting_actions a
JOIN knowledge.meetings m ON m.id = a.meeting_id
JOIN box00_adn.staff assigned ON assigned.id = a.assigned_to
LEFT JOIN box00_adn.staff escalate ON escalate.id = a.escalate_to
JOIN box00_adn.companies comp ON comp.id = m.company_id
WHERE a.is_active = 1
  AND a.status NOT IN (''completada'',''cancelada'');
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[knowledge].[v_pending_agreements]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW knowledge.v_pending_agreements AS
SELECT
    ma.id, ma.meeting_id, m.title AS meeting_title,
    m.meeting_date, ma.agreement_text,
    ma.responsible_id, ma.responsible_name,
    s.first_name + '' '' + s.last_name AS responsible_full_name,
    ma.deadline, ma.priority, ma.status, ma.source,
    ma.confidence_score,
    CASE
        WHEN ma.deadline < CAST(GETDATE() AS DATE) AND ma.status = ''pendiente'' THEN ''VENCIDO''
        WHEN ma.deadline = CAST(GETDATE() AS DATE) THEN ''HOY''
        WHEN DATEDIFF(DAY, GETDATE(), ma.deadline) <= 7 THEN ''ESTA_SEMANA''
        ELSE ''A_TIEMPO''
    END AS urgency
FROM knowledge.meeting_agreements ma
JOIN knowledge.meetings m ON m.id = ma.meeting_id
LEFT JOIN box00_adn.staff s ON s.id = ma.responsible_id
WHERE ma.is_active = 1 AND ma.status IN (''pendiente'',''en_curso'');
' 
GO

-- ##### FUNCIONES (0) — IF NOT EXISTS #####
GO

-- ##### PROCEDIMIENTOS (0) — CREATE OR ALTER #####
GO

-- ##### POLITICAS RLS (IF NOT EXISTS + EXEC) #####
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='rls_knowledge_action_items')
EXEC('CREATE SECURITY POLICY [dbo].[rls_knowledge_action_items] 
ADD FILTER PREDICATE [dbo].[fn_rls_company_and_demo]([company_id],[is_demo_data]) ON [knowledge].[action_items],
ADD BLOCK PREDICATE [dbo].[fn_rls_company_and_demo]([company_id],[is_demo_data]) ON [knowledge].[action_items] AFTER INSERT,
ADD BLOCK PREDICATE [dbo].[fn_rls_company_and_demo]([company_id],[is_demo_data]) ON [knowledge].[action_items] AFTER UPDATE
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_knowledge_entries')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_knowledge_entries] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [knowledge].[entries]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_knowledge_meeting_templates')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_knowledge_meeting_templates] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [knowledge].[meeting_templates]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_knowledge_meetings')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_knowledge_meetings] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [knowledge].[meetings]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
