/* ============================================================================
   MODULO: docvault  —  archivo canonico (enjambre mitocondrial: 1 .sql por modulo)
   Generado FIELMENTE desde [PaverBD_STAGING] (la BD es la fuente de verdad) via SMO + RLS.
   Idempotente: tablas/vistas/funcs/triggers IF NOT EXISTS; procs CREATE OR ALTER;
   RLS IF NOT EXISTS + EXEC. APLICAR: sqlcmd -S localhost -E -d [PaverBD_STAGING] -I -f 65001 -b -i <archivo>
   Tras re-aplicar: re-baselinear dome_sentry de los procs cambiados.
   Inventario: 7 tablas, 1 vistas, 0 funcs, 0 procs, 0 RLS.
   Dependencias cruzadas (otros modulos) NO se crean aqui. Histórico = migration_history.
   ============================================================================ */
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO
-- ##### TABLAS (7) — IF NOT EXISTS + DRI/indices/triggers #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[docvault].[approval_workflow]') AND type in (N'U'))
BEGIN
CREATE TABLE [docvault].[approval_workflow](
	[id] [uniqueidentifier] NOT NULL,
	[document_id] [uniqueidentifier] NOT NULL,
	[step_order] [int] NOT NULL,
	[approver_id] [uniqueidentifier] NOT NULL,
	[role_required] [varchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[decision_date] [datetime2](3) NULL,
	[comments] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [pk_approval] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_aw_step] UNIQUE NONCLUSTERED 
(
	[document_id] ASC,
	[step_order] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[docvault].[approval_workflow]') AND name = N'ix_aw_document')
CREATE NONCLUSTERED INDEX [ix_aw_document] ON [docvault].[approval_workflow]
(
	[document_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[docvault].[approval_workflow]') AND name = N'ix_aw_pending')
CREATE NONCLUSTERED INDEX [ix_aw_pending] ON [docvault].[approval_workflow]
(
	[approver_id] ASC
)
WHERE ([status]='pendiente')
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[docvault].[DF__approval_wor__id__0F7824E8]') AND type = 'D')
BEGIN
ALTER TABLE [docvault].[approval_workflow] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[docvault].[DF__approval___statu__106C4921]') AND type = 'D')
BEGIN
ALTER TABLE [docvault].[approval_workflow] ADD  DEFAULT ('pendiente') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[docvault].[DF__approval___creat__2E7278AB]') AND type = 'D')
BEGIN
ALTER TABLE [docvault].[approval_workflow] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[docvault].[DF__approval___modif__629DBED5]') AND type = 'D')
BEGIN
ALTER TABLE [docvault].[approval_workflow] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[docvault].[fk_aw_approver]') AND parent_object_id = OBJECT_ID(N'[docvault].[approval_workflow]'))
ALTER TABLE [docvault].[approval_workflow]  WITH CHECK ADD  CONSTRAINT [fk_aw_approver] FOREIGN KEY([approver_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[docvault].[fk_aw_approver]') AND parent_object_id = OBJECT_ID(N'[docvault].[approval_workflow]'))
ALTER TABLE [docvault].[approval_workflow] CHECK CONSTRAINT [fk_aw_approver]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[docvault].[ck_aw_status]') AND parent_object_id = OBJECT_ID(N'[docvault].[approval_workflow]'))
ALTER TABLE [docvault].[approval_workflow]  WITH CHECK ADD  CONSTRAINT [ck_aw_status] CHECK  (([status]='omitido' OR [status]='rechazado' OR [status]='aprobado' OR [status]='pendiente'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[docvault].[ck_aw_status]') AND parent_object_id = OBJECT_ID(N'[docvault].[approval_workflow]'))
ALTER TABLE [docvault].[approval_workflow] CHECK CONSTRAINT [ck_aw_status]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[docvault].[tr_approval_workflow_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_approval_workflow_audit] ON [docvault].[approval_workflow]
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
        VALUES (''approval_workflow'', ''docvault'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [docvault].[approval_workflow] ENABLE TRIGGER [tr_approval_workflow_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[docvault].[TR_approval_workflow_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [docvault].[TR_approval_workflow_modified_at] ON [docvault].[approval_workflow] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [docvault].[approval_workflow] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [docvault].[approval_workflow] ENABLE TRIGGER [TR_approval_workflow_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[docvault].[trg_audit_docvault_approval_workflow]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_docvault_approval_workflow] ON [docvault].[approval_workflow]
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
                    ''docvault.approval_workflow'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [docvault].[approval_workflow] ENABLE TRIGGER [trg_audit_docvault_approval_workflow]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[docvault].[document_links]') AND type in (N'U'))
BEGIN
CREATE TABLE [docvault].[document_links](
	[id] [uniqueidentifier] NOT NULL,
	[document_id] [uniqueidentifier] NOT NULL,
	[entity_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[entity_id] [uniqueidentifier] NOT NULL,
	[link_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [pk_doc_links] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_dl_unique] UNIQUE NONCLUSTERED 
(
	[document_id] ASC,
	[entity_type] ASC,
	[entity_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[docvault].[document_links]') AND name = N'ix_dl_document')
CREATE NONCLUSTERED INDEX [ix_dl_document] ON [docvault].[document_links]
(
	[document_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[docvault].[document_links]') AND name = N'ix_dl_entity')
CREATE NONCLUSTERED INDEX [ix_dl_entity] ON [docvault].[document_links]
(
	[entity_type] ASC,
	[entity_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[docvault].[document_links]') AND name = N'IX_document_links_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_document_links_created_by_fk] ON [docvault].[document_links]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[docvault].[DF__document_lin__id__06E2DEE7]') AND type = 'D')
BEGIN
ALTER TABLE [docvault].[document_links] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[docvault].[DF__document___link___07D70320]') AND type = 'D')
BEGIN
ALTER TABLE [docvault].[document_links] ADD  DEFAULT ('vinculado') FOR [link_type]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[docvault].[DF__document___creat__08CB2759]') AND type = 'D')
BEGIN
ALTER TABLE [docvault].[document_links] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[docvault].[DF__document___modif__3C7815ED]') AND type = 'D')
BEGIN
ALTER TABLE [docvault].[document_links] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[docvault].[FK_document_links_created_by]') AND parent_object_id = OBJECT_ID(N'[docvault].[document_links]'))
ALTER TABLE [docvault].[document_links]  WITH CHECK ADD  CONSTRAINT [FK_document_links_created_by] FOREIGN KEY([created_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[docvault].[FK_document_links_created_by]') AND parent_object_id = OBJECT_ID(N'[docvault].[document_links]'))
ALTER TABLE [docvault].[document_links] CHECK CONSTRAINT [FK_document_links_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[docvault].[ck_dl_entity]') AND parent_object_id = OBJECT_ID(N'[docvault].[document_links]'))
ALTER TABLE [docvault].[document_links]  WITH CHECK ADD  CONSTRAINT [ck_dl_entity] CHECK  (([entity_type]='otro' OR [entity_type]='reunion' OR [entity_type]='amfe' OR [entity_type]='ncr' OR [entity_type]='pedido' OR [entity_type]='oferta' OR [entity_type]='personal' OR [entity_type]='maquina' OR [entity_type]='lote_material' OR [entity_type]='proyecto_externo' OR [entity_type]='ot' OR [entity_type]='of' OR [entity_type]='proveedor' OR [entity_type]='cliente' OR [entity_type]='pieza' OR [entity_type]='componente' OR [entity_type]='troquel'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[docvault].[ck_dl_entity]') AND parent_object_id = OBJECT_ID(N'[docvault].[document_links]'))
ALTER TABLE [docvault].[document_links] CHECK CONSTRAINT [ck_dl_entity]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[docvault].[ck_dl_link_type]') AND parent_object_id = OBJECT_ID(N'[docvault].[document_links]'))
ALTER TABLE [docvault].[document_links]  WITH CHECK ADD  CONSTRAINT [ck_dl_link_type] CHECK  (([link_type]='referencia' OR [link_type]='adjunto' OR [link_type]='evidencia' OR [link_type]='generado_por' OR [link_type]='vinculado'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[docvault].[ck_dl_link_type]') AND parent_object_id = OBJECT_ID(N'[docvault].[document_links]'))
ALTER TABLE [docvault].[document_links] CHECK CONSTRAINT [ck_dl_link_type]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[docvault].[CK_document_links_entity_id_uuid_or_null]') AND parent_object_id = OBJECT_ID(N'[docvault].[document_links]'))
ALTER TABLE [docvault].[document_links]  WITH CHECK ADD  CONSTRAINT [CK_document_links_entity_id_uuid_or_null] CHECK  (([entity_id] IS NULL OR [entity_id]<>'00000000-0000-0000-0000-000000000000'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[docvault].[CK_document_links_entity_id_uuid_or_null]') AND parent_object_id = OBJECT_ID(N'[docvault].[document_links]'))
ALTER TABLE [docvault].[document_links] CHECK CONSTRAINT [CK_document_links_entity_id_uuid_or_null]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[docvault].[tr_document_links_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_document_links_audit] ON [docvault].[document_links]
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
        VALUES (''document_links'', ''docvault'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [docvault].[document_links] ENABLE TRIGGER [tr_document_links_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[docvault].[TR_document_links_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [docvault].[TR_document_links_modified_at] ON [docvault].[document_links] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [docvault].[document_links] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [docvault].[document_links] ENABLE TRIGGER [TR_document_links_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[docvault].[trg_audit_docvault_document_links]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_docvault_document_links] ON [docvault].[document_links]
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
                    ''docvault.document_links'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [docvault].[document_links] ENABLE TRIGGER [trg_audit_docvault_document_links]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[docvault].[document_tags]') AND type in (N'U'))
BEGIN
CREATE TABLE [docvault].[document_tags](
	[id] [uniqueidentifier] NOT NULL,
	[document_id] [uniqueidentifier] NOT NULL,
	[tag] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [pk_doc_tags] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_dt_tag] UNIQUE NONCLUSTERED 
(
	[document_id] ASC,
	[tag] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[docvault].[document_tags]') AND name = N'ix_dt_document')
CREATE NONCLUSTERED INDEX [ix_dt_document] ON [docvault].[document_tags]
(
	[document_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[docvault].[document_tags]') AND name = N'ix_dt_tag')
CREATE NONCLUSTERED INDEX [ix_dt_tag] ON [docvault].[document_tags]
(
	[tag] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[docvault].[DF__document_tag__id__171946B0]') AND type = 'D')
BEGIN
ALTER TABLE [docvault].[document_tags] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[docvault].[DF__document___creat__2F669CE4]') AND type = 'D')
BEGIN
ALTER TABLE [docvault].[document_tags] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[docvault].[DF__document___modif__0AABB02F]') AND type = 'D')
BEGIN
ALTER TABLE [docvault].[document_tags] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[docvault].[tr_document_tags_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_document_tags_audit] ON [docvault].[document_tags]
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
        VALUES (''document_tags'', ''docvault'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [docvault].[document_tags] ENABLE TRIGGER [tr_document_tags_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[docvault].[TR_document_tags_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [docvault].[TR_document_tags_modified_at] ON [docvault].[document_tags] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [docvault].[document_tags] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [docvault].[document_tags] ENABLE TRIGGER [TR_document_tags_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[docvault].[trg_audit_docvault_document_tags]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_docvault_document_tags] ON [docvault].[document_tags]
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
                    ''docvault.document_tags'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [docvault].[document_tags] ENABLE TRIGGER [trg_audit_docvault_document_tags]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[docvault].[document_versions]') AND type in (N'U'))
BEGIN
CREATE TABLE [docvault].[document_versions](
	[id] [uniqueidentifier] NOT NULL,
	[document_id] [uniqueidentifier] NOT NULL,
	[version_number] [int] NOT NULL,
	[change_description] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[file_path] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[file_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[file_size_bytes] [bigint] NULL,
	[sha256_hash] [char](64) COLLATE Modern_Spanish_CI_AS NULL,
	[uploaded_by] [uniqueidentifier] NOT NULL,
	[uploaded_at] [datetime2](3) NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [pk_doc_versions] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_dv_version] UNIQUE NONCLUSTERED 
(
	[document_id] ASC,
	[version_number] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[docvault].[document_versions]') AND name = N'IX_document_versions_uploaded_by')
CREATE NONCLUSTERED INDEX [IX_document_versions_uploaded_by] ON [docvault].[document_versions]
(
	[uploaded_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[docvault].[document_versions]') AND name = N'ix_dv_document')
CREATE NONCLUSTERED INDEX [ix_dv_document] ON [docvault].[document_versions]
(
	[document_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[docvault].[DF__document_ver__id__0035E158]') AND type = 'D')
BEGIN
ALTER TABLE [docvault].[document_versions] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[docvault].[DF__document___uploa__012A0591]') AND type = 'D')
BEGIN
ALTER TABLE [docvault].[document_versions] ADD  DEFAULT (sysdatetime()) FOR [uploaded_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[docvault].[DF__document___creat__305AC11D]') AND type = 'D')
BEGIN
ALTER TABLE [docvault].[document_versions] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[docvault].[DF__document___modif__72350820]') AND type = 'D')
BEGIN
ALTER TABLE [docvault].[document_versions] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[docvault].[fk_dv_uploaded]') AND parent_object_id = OBJECT_ID(N'[docvault].[document_versions]'))
ALTER TABLE [docvault].[document_versions]  WITH CHECK ADD  CONSTRAINT [fk_dv_uploaded] FOREIGN KEY([uploaded_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[docvault].[fk_dv_uploaded]') AND parent_object_id = OBJECT_ID(N'[docvault].[document_versions]'))
ALTER TABLE [docvault].[document_versions] CHECK CONSTRAINT [fk_dv_uploaded]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[docvault].[CK_document_versions_version_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[docvault].[document_versions]'))
ALTER TABLE [docvault].[document_versions]  WITH CHECK ADD  CONSTRAINT [CK_document_versions_version_number_nonneg] CHECK  (([version_number] IS NULL OR [version_number]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[docvault].[CK_document_versions_version_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[docvault].[document_versions]'))
ALTER TABLE [docvault].[document_versions] CHECK CONSTRAINT [CK_document_versions_version_number_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[docvault].[tr_document_versions_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_document_versions_audit] ON [docvault].[document_versions]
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
        VALUES (''document_versions'', ''docvault'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [docvault].[document_versions] ENABLE TRIGGER [tr_document_versions_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[docvault].[TR_document_versions_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [docvault].[TR_document_versions_modified_at] ON [docvault].[document_versions] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [docvault].[document_versions] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [docvault].[document_versions] ENABLE TRIGGER [TR_document_versions_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[docvault].[trg_audit_docvault_document_versions]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_docvault_document_versions] ON [docvault].[document_versions]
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
                    ''docvault.document_versions'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [docvault].[document_versions] ENABLE TRIGGER [trg_audit_docvault_document_versions]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[docvault].[generated_reports]') AND type in (N'U'))
BEGIN
CREATE TABLE [docvault].[generated_reports](
	[id] [uniqueidentifier] NOT NULL,
	[template_id] [uniqueidentifier] NOT NULL,
	[report_title] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[output_format] [varchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[file_path] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[file_size_bytes] [bigint] NULL,
	[parameters_used] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[generation_status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[generation_time_ms] [int] NULL,
	[error_message] [nvarchar](1000) COLLATE Modern_Spanish_CI_AS NULL,
	[generated_by] [uniqueidentifier] NULL,
	[generated_at] [datetime2](3) NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NULL,
 CONSTRAINT [PK_generated_reports] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[docvault].[generated_reports]') AND name = N'IX_gr_template')
CREATE NONCLUSTERED INDEX [IX_gr_template] ON [docvault].[generated_reports]
(
	[template_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[docvault].[DF__generated_re__id__0D269379]') AND type = 'D')
BEGIN
ALTER TABLE [docvault].[generated_reports] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[docvault].[DF__generated__outpu__0E1AB7B2]') AND type = 'D')
BEGIN
ALTER TABLE [docvault].[generated_reports] ADD  DEFAULT ('docx') FOR [output_format]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[docvault].[DF__generated__gener__0F0EDBEB]') AND type = 'D')
BEGIN
ALTER TABLE [docvault].[generated_reports] ADD  DEFAULT ('pending') FOR [generation_status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[docvault].[DF__generated__gener__10030024]') AND type = 'D')
BEGIN
ALTER TABLE [docvault].[generated_reports] ADD  DEFAULT (sysdatetime()) FOR [generated_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[docvault].[DF__generated__creat__314EE556]') AND type = 'D')
BEGIN
ALTER TABLE [docvault].[generated_reports] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[docvault].[DF__generated__modif__5A0878D4]') AND type = 'D')
BEGIN
ALTER TABLE [docvault].[generated_reports] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[docvault].[FK_generated_reports_company]') AND parent_object_id = OBJECT_ID(N'[docvault].[generated_reports]'))
ALTER TABLE [docvault].[generated_reports]  WITH CHECK ADD  CONSTRAINT [FK_generated_reports_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[docvault].[FK_generated_reports_company]') AND parent_object_id = OBJECT_ID(N'[docvault].[generated_reports]'))
ALTER TABLE [docvault].[generated_reports] CHECK CONSTRAINT [FK_generated_reports_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[docvault].[FK_gr_template]') AND parent_object_id = OBJECT_ID(N'[docvault].[generated_reports]'))
ALTER TABLE [docvault].[generated_reports]  WITH CHECK ADD  CONSTRAINT [FK_gr_template] FOREIGN KEY([template_id])
REFERENCES [docvault].[report_templates] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[docvault].[FK_gr_template]') AND parent_object_id = OBJECT_ID(N'[docvault].[generated_reports]'))
ALTER TABLE [docvault].[generated_reports] CHECK CONSTRAINT [FK_gr_template]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[docvault].[CK_gr_status]') AND parent_object_id = OBJECT_ID(N'[docvault].[generated_reports]'))
ALTER TABLE [docvault].[generated_reports]  WITH CHECK ADD  CONSTRAINT [CK_gr_status] CHECK  (([generation_status]='failed' OR [generation_status]='completed' OR [generation_status]='generating' OR [generation_status]='pending'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[docvault].[CK_gr_status]') AND parent_object_id = OBJECT_ID(N'[docvault].[generated_reports]'))
ALTER TABLE [docvault].[generated_reports] CHECK CONSTRAINT [CK_gr_status]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[docvault].[tr_generated_reports_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_generated_reports_audit] ON [docvault].[generated_reports]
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
        VALUES (''generated_reports'', ''docvault'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [docvault].[generated_reports] ENABLE TRIGGER [tr_generated_reports_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[docvault].[TR_generated_reports_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [docvault].[TR_generated_reports_modified_at] ON [docvault].[generated_reports] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [docvault].[generated_reports] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [docvault].[generated_reports] ENABLE TRIGGER [TR_generated_reports_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[docvault].[trg_audit_docvault_generated_reports]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_docvault_generated_reports] ON [docvault].[generated_reports]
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
                    ''docvault.generated_reports'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [docvault].[generated_reports] ENABLE TRIGGER [trg_audit_docvault_generated_reports]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[docvault].[report_templates]') AND type in (N'U'))
BEGIN
CREATE TABLE [docvault].[report_templates](
	[id] [uniqueidentifier] NOT NULL,
	[template_code] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[template_name] [nvarchar](150) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[category] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[output_format] [varchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[template_file_path] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[sql_query] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[parameters_json] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[header_logo_path] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[created_at] [datetime2](3) NOT NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [PK_report_templates] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_report_template_code] UNIQUE NONCLUSTERED 
(
	[template_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[docvault].[report_templates]') AND name = N'IX_report_templates_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_report_templates_created_by_fk] ON [docvault].[report_templates]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[docvault].[DF__report_templ__id__039D293F]') AND type = 'D')
BEGIN
ALTER TABLE [docvault].[report_templates] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[docvault].[DF__report_te__categ__04914D78]') AND type = 'D')
BEGIN
ALTER TABLE [docvault].[report_templates] ADD  DEFAULT ('general') FOR [category]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[docvault].[DF__report_te__outpu__058571B1]') AND type = 'D')
BEGIN
ALTER TABLE [docvault].[report_templates] ADD  DEFAULT ('docx') FOR [output_format]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[docvault].[DF__report_te__is_ac__067995EA]') AND type = 'D')
BEGIN
ALTER TABLE [docvault].[report_templates] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[docvault].[DF__report_te__creat__076DBA23]') AND type = 'D')
BEGIN
ALTER TABLE [docvault].[report_templates] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[docvault].[DF__report_te__modif__0861DE5C]') AND type = 'D')
BEGIN
ALTER TABLE [docvault].[report_templates] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[docvault].[FK_report_templates_created_by]') AND parent_object_id = OBJECT_ID(N'[docvault].[report_templates]'))
ALTER TABLE [docvault].[report_templates]  WITH CHECK ADD  CONSTRAINT [FK_report_templates_created_by] FOREIGN KEY([created_by])
REFERENCES [dome_iam].[users] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[docvault].[FK_report_templates_created_by]') AND parent_object_id = OBJECT_ID(N'[docvault].[report_templates]'))
ALTER TABLE [docvault].[report_templates] CHECK CONSTRAINT [FK_report_templates_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[docvault].[CK_report_category]') AND parent_object_id = OBJECT_ID(N'[docvault].[report_templates]'))
ALTER TABLE [docvault].[report_templates]  WITH CHECK ADD  CONSTRAINT [CK_report_category] CHECK  (([category]='general' OR [category]='seguridad' OR [category]='financiero' OR [category]='logistica' OR [category]='rrhh' OR [category]='ingenieria' OR [category]='mantenimiento' OR [category]='calidad' OR [category]='produccion'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[docvault].[CK_report_category]') AND parent_object_id = OBJECT_ID(N'[docvault].[report_templates]'))
ALTER TABLE [docvault].[report_templates] CHECK CONSTRAINT [CK_report_category]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[docvault].[CK_report_format]') AND parent_object_id = OBJECT_ID(N'[docvault].[report_templates]'))
ALTER TABLE [docvault].[report_templates]  WITH CHECK ADD  CONSTRAINT [CK_report_format] CHECK  (([output_format]='html' OR [output_format]='xlsx' OR [output_format]='pdf' OR [output_format]='docx'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[docvault].[CK_report_format]') AND parent_object_id = OBJECT_ID(N'[docvault].[report_templates]'))
ALTER TABLE [docvault].[report_templates] CHECK CONSTRAINT [CK_report_format]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[docvault].[tr_report_templates_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_report_templates_audit] ON [docvault].[report_templates]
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
        VALUES (''report_templates'', ''docvault'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [docvault].[report_templates] ENABLE TRIGGER [tr_report_templates_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[docvault].[TR_report_templates_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [docvault].[TR_report_templates_modified_at] ON [docvault].[report_templates] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [docvault].[report_templates] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [docvault].[report_templates] ENABLE TRIGGER [TR_report_templates_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[docvault].[trg_audit_docvault_report_templates]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_docvault_report_templates] ON [docvault].[report_templates]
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
                    ''docvault.report_templates'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [docvault].[report_templates] ENABLE TRIGGER [trg_audit_docvault_report_templates]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[docvault].[repositories]') AND type in (N'U'))
BEGIN
CREATE TABLE [docvault].[repositories](
	[id] [uniqueidentifier] NOT NULL,
	[repo_code] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[repo_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[storage_base_path] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[icon] [varchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[sort_order] [int] NOT NULL,
	[retention_years] [int] NULL,
	[auto_archive_months] [int] NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [pk_repositories] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_repo_code] UNIQUE NONCLUSTERED 
(
	[repo_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[docvault].[DF__repositories__id__685E57C7]') AND type = 'D')
BEGIN
ALTER TABLE [docvault].[repositories] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[docvault].[DF__repositor__sort___69527C00]') AND type = 'D')
BEGIN
ALTER TABLE [docvault].[repositories] ADD  DEFAULT ((0)) FOR [sort_order]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[docvault].[DF__repositor__is_ac__6A46A039]') AND type = 'D')
BEGIN
ALTER TABLE [docvault].[repositories] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[docvault].[DF__repositor__creat__6B3AC472]') AND type = 'D')
BEGIN
ALTER TABLE [docvault].[repositories] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[docvault].[DF__repositor__modif__324F8D35]') AND type = 'D')
BEGIN
ALTER TABLE [docvault].[repositories] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[docvault].[tr_repositories_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_repositories_audit] ON [docvault].[repositories]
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
        VALUES (''repositories'', ''docvault'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [docvault].[repositories] ENABLE TRIGGER [tr_repositories_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[docvault].[TR_repositories_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [docvault].[TR_repositories_modified_at] ON [docvault].[repositories] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [docvault].[repositories] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [docvault].[repositories] ENABLE TRIGGER [TR_repositories_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[docvault].[trg_audit_docvault_repositories]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_docvault_repositories] ON [docvault].[repositories]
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
                    ''docvault.repositories'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [docvault].[repositories] ENABLE TRIGGER [trg_audit_docvault_repositories]
GO

-- ##### VISTAS (1) — IF NOT EXISTS #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[docvault].[v_document_search]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW docvault.v_document_search AS
SELECT
    d.document_number, d.title, d.description,
    d.document_type, d.status, d.confidentiality,
    d.current_version, d.file_name, d.file_extension,
    d.file_size_bytes, d.sha256_hash,
    d.created_at, d.approved_at,
    r.repo_code, r.repo_name,
    CONCAT(u.first_name, '' '', u.last_name) AS subido_por,
    CONCAT(a.first_name, '' '', a.last_name) AS aprobado_por,
    comp.name AS empresa,
    (SELECT STRING_AGG(t.tag, '', '') FROM docvault.document_tags t WHERE t.document_id = d.id) AS tags,
    (SELECT COUNT(*) FROM docvault.document_links dl WHERE dl.document_id = d.id) AS num_vinculos,
    (SELECT COUNT(*) FROM docvault.document_versions dv WHERE dv.document_id = d.id) AS num_versiones
FROM maintenance.documents d
JOIN docvault.repositories r ON r.id = d.repository_id
JOIN box00_adn.companies comp ON comp.id = d.company_id
JOIN box00_adn.staff u ON u.id = d.uploaded_by
LEFT JOIN box00_adn.staff a ON a.id = d.approved_by
WHERE d.is_active = 1;
' 
GO

-- ##### FUNCIONES (0) — IF NOT EXISTS #####
GO

-- ##### PROCEDIMIENTOS (0) — CREATE OR ALTER #####
GO

-- ##### POLITICAS RLS (IF NOT EXISTS + EXEC) #####
GO
